#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""A red X11 window (through XWayland) with the WM class hfc-x11-probe.

The session test lists this class in the extension's settings and checks
that screen casts leave the window out. Each line "prompt" on stdin opens
the extension's private prompt from this process, which owns the hidden
window, and prints the reply as JSON on stdout.
"""

import ctypes
import json
import os
import sys
import threading

from gi.repository import Gio, GLib

CLASS = b"hfc-x11-probe"
RED = 0xFF0000

x11 = ctypes.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XDefaultRootWindow.restype = ctypes.c_ulong
x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
x11.XCreateSimpleWindow.restype = ctypes.c_ulong
x11.XCreateSimpleWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int,
                                    ctypes.c_uint, ctypes.c_uint, ctypes.c_uint,
                                    ctypes.c_ulong, ctypes.c_ulong]
x11.XInternAtom.restype = ctypes.c_ulong
x11.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
x11.XChangeProperty.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_ulong,
                                ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_int]
x11.XMapWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
x11.XFlush.argtypes = [ctypes.c_void_p]

PROP_MODE_REPLACE = 0
XA_CARDINAL = 6
XA_STRING = 31


def open_window():
    display = x11.XOpenDisplay(None)
    if not display:
        sys.exit("probe-x11: cannot open the X display")
    root = x11.XDefaultRootWindow(display)
    window = x11.XCreateSimpleWindow(display, root, 0, 0, 640, 400, 0, RED, RED)
    wm_class = CLASS + b"\0" + CLASS + b"\0"
    x11.XChangeProperty(display, window, x11.XInternAtom(display, b"WM_CLASS", 0), XA_STRING, 8,
                        PROP_MODE_REPLACE, wm_class, len(wm_class))
    pid = ctypes.c_ulong(os.getpid())
    x11.XChangeProperty(display, window, x11.XInternAtom(display, b"_NET_WM_PID", 0), XA_CARDINAL,
                        32, PROP_MODE_REPLACE, ctypes.byref(pid), 1)
    x11.XMapWindow(display, window)
    x11.XFlush(display)
    return display


def prompt(bus):
    try:
        answered, text = bus.call_sync(
            "org.gnome.Shell", "/io/github/ninjaa_aa/HideFromCapture",
            "io.github.ninjaa_aa.HideFromCapture1", "Prompt",
            GLib.Variant("(ss)", ("Probe", "Type here")), GLib.VariantType("(bs)"),
            Gio.DBusCallFlags.NONE, GLib.MAXINT, None).unpack()
        reply = {"answered": answered, "text": text}
    except GLib.Error as e:
        reply = {"error": e.message}
    print(json.dumps(reply), flush=True)


def main():
    display = open_window()
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    print(json.dumps({"ready": True}), flush=True)
    for line in sys.stdin:
        if line.strip() == "prompt":
            threading.Thread(target=prompt, args=(bus,), daemon=True).start()
    del display


if __name__ == "__main__":
    main()
