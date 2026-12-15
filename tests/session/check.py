#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""End-to-end checks in a headless GNOME Shell session with the extension.

Runs a red fullscreen probe window from an app listed in the extension's
settings, records the monitor through Mutter's ScreenCast D-Bus API (the
API the screen-sharing portal uses) and checks what a viewer would see.

Usage: check.py patched|stock
  patched: Mutter has the capture exclusion patches. The probe window and
           the pointer over it are left out of the cast and the window is
           hidden from window lists; disabling the extension undoes it.
  stock:   Mutter is unpatched. The extension does nothing.
"""

import json
import subprocess
import sys
import time
from pathlib import Path

import gi

gi.require_version("Gst", "1.0")
gi.require_version("GstVideo", "1.0")
from gi.repository import Gio, GLib, Gst, GstVideo  # noqa: E402

UUID = "hide-from-capture@ninjaa-aa.github.io"
PROBE_CLASS = "org.example.HfcProbe"
CURSOR_MODE_EMBEDDED = 1
HIDDEN = 1
TIMEOUT_S = 30

bus = Gio.bus_get_sync(Gio.BusType.SESSION)


def call(name, path, interface, method, args=None, reply=None):
    result = bus.call_sync(name, path, interface, method, args,
                           GLib.VariantType(reply) if reply else None,
                           Gio.DBusCallFlags.NONE, -1, None)
    return result.unpack() if result else None


def shell_eval(code):
    ok, out = call("org.gnome.Shell", "/org/gnome/Shell", "org.gnome.Shell",
                   "Eval", GLib.Variant("(s)", (code,)), "(bs)")
    if not ok:
        raise RuntimeError(f"Eval failed: {out or 'unsafe mode is off'}")
    return json.loads(out) if out else None


def wait_for(description, predicate):
    deadline = time.monotonic() + TIMEOUT_S
    while time.monotonic() < deadline:
        value = predicate()
        if value:
            return value
        time.sleep(0.2)
    raise TimeoutError(f"timed out waiting for {description}")


def probe_state():
    """Returns [capture exclusion, skip taskbar] of the probe window once it
    is fullscreen and shown, or None before that."""
    return shell_eval(f"""
        global.display.list_all_windows()
            .filter(w => w.get_wm_class() === '{PROBE_CLASS}' && w.is_fullscreen() &&
                w.get_compositor_private()?.visible)
            .map(w => [w.get_capture_exclusion?.() ?? null, w.is_skip_taskbar()])[0]
            ?? null""")


def move_pointer(x, y):
    shell_eval(f"""
        global._hfcPointer ??= global.stage.context.get_backend().get_default_seat()
            .create_virtual_device(0 /* Clutter.InputDeviceType.POINTER_DEVICE */);
        global._hfcPointer.notify_absolute_motion(GLib.get_monotonic_time(), {x}, {y});""")
    time.sleep(0.3)


def monitor_connector():
    state = call("org.gnome.Mutter.DisplayConfig", "/org/gnome/Mutter/DisplayConfig",
                 "org.gnome.Mutter.DisplayConfig", "GetCurrentState")
    return state[1][0][0][0]


def next_frame(sink, timeout_s):
    """Returns the next frame of a stream, or None after timeout_s. A stream
    sends frames only when the screen is painted, and one sent before the
    pipeline was ready is lost, so this asks for repaints while it waits."""
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        shell_eval("global.stage.queue_redraw()")
        sample = sink.emit("try-pull-sample", Gst.SECOND // 2)
        if sample is not None:
            return sample
    return None


def capture(connector):
    """Records one frame of the monitor and returns (width, height, RGB bytes)."""
    sc = "org.gnome.Mutter.ScreenCast"
    session_path = call(sc, "/org/gnome/Mutter/ScreenCast", sc, "CreateSession",
                        GLib.Variant("(a{sv})", ({},)), "(o)")[0]
    stream_path = call(sc, session_path, f"{sc}.Session", "RecordMonitor",
                       GLib.Variant("(sa{sv})", (connector, {
                           "cursor-mode": GLib.Variant("u", CURSOR_MODE_EMBEDDED)})),
                       "(o)")[0]
    loop = GLib.MainLoop()
    node = {}

    def on_signal(_conn, _sender, _path, _iface, _signal, params, _data):
        node["id"] = params.unpack()[0]
        loop.quit()

    sub = bus.signal_subscribe(sc, f"{sc}.Stream", "PipeWireStreamAdded",
                               stream_path, None, Gio.DBusSignalFlags.NONE,
                               on_signal, None)
    pipeline = None
    try:
        call(sc, session_path, f"{sc}.Session", "Start")
        timeout = GLib.timeout_add_seconds(TIMEOUT_S, loop.quit)
        loop.run()
        bus.signal_unsubscribe(sub)
        if "id" not in node:
            raise TimeoutError("no PipeWire stream")
        GLib.source_remove(timeout)

        pipeline = Gst.parse_launch(
            f"pipewiresrc path={node['id']} ! videoconvert ! video/x-raw,format=RGB ! "
            "appsink name=sink max-buffers=1 drop=true sync=false")
        sink = pipeline.get_by_name("sink")
        pipeline.set_state(Gst.State.PLAYING)
        sample = next_frame(sink, TIMEOUT_S)
        if sample is None:
            raise TimeoutError("no frame from the screen cast")
        # The first frame can predate the latest paint; prefer a fresh one.
        sample = next_frame(sink, 2) or sample
        video = GstVideo.VideoInfo.new_from_caps(sample.get_caps())
        width, height, stride = video.width, video.height, video.stride[0]
        buffer = sample.get_buffer()
        ok, info = buffer.map(Gst.MapFlags.READ)
        assert ok
        try:
            rows = [bytes(info.data[y * stride:y * stride + width * 3]) for y in range(height)]
        finally:
            buffer.unmap(info)
    finally:
        if pipeline:
            pipeline.set_state(Gst.State.NULL)
        call(sc, session_path, f"{sc}.Session", "Stop")
    return width, height, b"".join(rows)


def red_fraction(frame):
    width, height, data = frame
    red = sum(1 for i in range(0, len(data), 3 * 7)
              if data[i] > 200 and data[i + 1] < 60 and data[i + 2] < 60)
    return red / (len(data) / (3 * 7))


def differing_fraction(frame, baseline, skip_rows):
    """Returns the fraction of sampled pixels that differ clearly from the
    baseline frame, leaving out the top skip_rows rows."""
    width, _height, data = frame
    samples = range(skip_rows * width * 3, len(data) - 2, 3 * 7)
    differing = sum(1 for i in samples
                    if max(abs(data[i + c] - baseline[2][i + c]) for c in range(3)) > 40)
    return differing / len(samples)


def region(frame, cx, cy, size=48):
    width, _height, data = frame
    return b"".join(data[(y * width + cx - size // 2) * 3:(y * width + cx + size // 2) * 3]
                    for y in range(cy - size // 2, cy + size // 2))


def pointer_shown(connector, frame_size):
    """Records the screen with the pointer at two places and reports whether
    the pointer shows in the cast at either."""
    width, height = frame_size
    a = (width // 2, height // 2)
    b = (width // 4, height // 4)
    move_pointer(*a)
    with_a = capture(connector)
    move_pointer(*b)
    with_b = capture(connector)
    return region(with_a, *a) != region(with_b, *a) or region(with_a, *b) != region(with_b, *b)


def check(name, condition, detail=""):
    print(f"{'ok' if condition else 'FAIL'}: {name}{f' ({detail})' if detail else ''}", flush=True)
    if not condition:
        check.failed = True


check.failed = False


def main(mode):
    Gst.init(None)
    connector = monitor_connector()
    # The desktop without the probe window, to compare the casts with. GNOME
    # Shell hides the top bar over a fullscreen window, so the comparison
    # leaves it out.
    baseline = capture(connector)
    panel_height = shell_eval("Main.panel.height")
    probe = subprocess.Popen(["gjs", "-m", str(Path(__file__).with_name("probe-window.js"))])
    try:
        state = wait_for("the probe window", probe_state)
        time.sleep(0.5)  # let the shown window be painted
        frame = capture(connector)
        size = frame[:2]

        if mode == "stock":
            check("unpatched Mutter has no capture exclusion API", state[0] is None, str(state))
            check("the window stays in window lists", state[1] is False, str(state))
            check("the window shows in the cast", red_fraction(frame) > 0.9,
                  f"{red_fraction(frame):.2f} red")
            return

        check("the window is capture excluded", state[0] == HIDDEN, str(state))
        check("the window is hidden from window lists", state[1] is True, str(state))
        check("the window is left out of the cast", red_fraction(frame) < 0.01,
              f"{red_fraction(frame):.2f} red")
        differing = differing_fraction(frame, baseline, panel_height)
        check("the cast shows the desktop behind the window, with no box",
              differing < 0.005, f"{differing:.3f} of pixels differ")
        check("the pointer over the window is left out of the cast",
              not pointer_shown(connector, size))

        shell_eval(f"Main.extensionManager.disableExtension('{UUID}')")
        state = wait_for("the extension to restore the window",
                         lambda: (s := probe_state()) and s[0] != HIDDEN and s)
        frame = capture(connector)
        check("disabling restores the window lists", state[1] is False, str(state))
        check("disabling brings the window back into the cast", red_fraction(frame) > 0.9,
              f"{red_fraction(frame):.2f} red")
        check("disabling brings the pointer back into the cast",
              pointer_shown(connector, size))
    finally:
        probe.terminate()
        probe.wait()


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("patched", "stock"):
        sys.exit(__doc__)
    main(sys.argv[1])
    sys.exit(1 if check.failed else 0)
