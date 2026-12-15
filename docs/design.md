# Design

Status: implemented 15 December 2026, based on [docs/research](research/README.md).

## Problem

On GNOME 50 (Wayland), a full-screen share copies everything on the monitor. There is no way to keep a helper window, such as presenter notes or an assistant overlay, visible to the presenter but out of what viewers receive. Applications cannot opt out: Electron's `setContentProtection` does nothing on Linux, and Mutter has no exclusion mechanism.

## Requirements

1. In full-screen shares, windows of apps the user lists are absent, and viewers see what is behind them. No black box, blur or gap.
2. Nothing else gives them away during a share:
   - they do not appear in Alt+Tab, the overview or the dock;
   - the pointer is not shown in the share while it is over them.
3. The user's own screen is unchanged.
4. With nothing listed, behaviour is identical to stock GNOME.
5. One command turns it off; a text-console command restores stock packages.
6. Runs smoothly on integrated graphics.

Out of scope:
- GNOME's own screenshot tool (it needs GNOME Shell changes; see [research/gnome-shell.md](research/gnome-shell.md)).
- Keyboard focus changes when typing into a hidden window: the Presenter Assist overlay uses keyboard shortcuts only, so it never takes focus.
- Other distributions and GNOME versions than Ubuntu 26.04 / GNOME 50.1.
- Interviews, exams, proctoring and assessment software.

## Approaches considered

1. **Backport upstream MR 5466 and add a GNOME Shell extension (chosen).** It reuses the design GNOME is reviewing, keeps its API, and limits original code to the pointer change and the extension.
2. Write a separate, smaller Mutter mechanism (a GSettings list read inside Mutter). It is less code to port, but duplicates upstream work and would be thrown away if the merge request lands.
3. Switch to KWin, niri or Hyprland. niri and Hyprland draw black boxes; KWin means leaving GNOME.

## Components

```
patches/mutter/50.1/
  0001-core-Add-per-window-screen-capture-exclusion.patch       backport of MR 5466 (author: Hans Wakaba)
  0002-screen-cast-Leave-out-the-pointer-over-capture-exclu.patch
  0003-compositor-Let-capture-excluded-windows-not-cover-wh.patch
extension/
  hide-from-capture@ninjaa-aa.github.io/
    extension.js   enable/disable, window tracking
    matching.js    pure matching logic
    prefs.js       list editor
    schemas/       GSettings schema with the app list
  tests/matching.test.js
scripts/
  lib.sh                shared settings and helpers
  save-stock.sh         download the stock packages for rollback
  build.sh              fetch Ubuntu's source, apply the patches, build packages
  install.sh            install and hold the patched packages (sudo)
  rollback.sh           reinstall the stock packages (sudo; --dry-run without)
  install-extension.sh  install the extension for the current user
tests/session/          end-to-end checks in a headless GNOME Shell in a container
ci/Dockerfile           Ubuntu 26.04 build and session images
.github/workflows/ci.yml
```

### 0001: capture exclusion (backport)

A port of MR 5466 (`1dd1cdc`, `3fa4808`, `e1dc815`) to Mutter 50.1 and Ubuntu's patch series. Of the formatting-only commit `a653f43`, only the change to the test driver applies; the other files were ported by hand onto 50.1's code. Adapting the code meant:

- mapping upstream's renamed stream files back to their 50.1 names, for example `meta-stream-source-monitor.c` → `meta-screen-cast-monitor-stream-src.c`, and its stream flag to `META_SCREEN_CAST_FLAG_IS_SCREEN_CAPTURE`;
- keeping the ScreenCast D-Bus API at version 4 and documenting the new `is-screen-capture` option as a backport;
- using 50.1's `clutter_stage_paint_to_framebuffer` and pixel formats in the tests, and a local wait for the next stage paint, because 50.1's `meta_wait_for_paint` can return for a frame painted before the change under test;
- leaving out the X11 client tests (GNOME 50 has no X11 session).

The upstream tests come with it. The patch header keeps Hans Wakaba as author and links the merge request. It is backported whole, not trimmed, so reviewers can compare it with upstream and it can be dropped once a GNOME release includes the feature.

Result: `meta_window_set_capture_exclusion (window, CLUTTER_CAPTURE_EXCLUSION_HIDDEN)` keeps a window and its transient windows out of all screen-capture streams, including over direct-scan-out fullscreen windows. On its own it leaves a black area behind an opaque excluded window in GNOME Shell; `0003` fixes that.

### 0002: pointer over excluded windows

A new compositor helper, `meta_compositor_is_point_in_capture_excluded_window()`, finds the topmost visible window under a point and reports whether it is capture excluded. A stream asks it through `meta_screen_cast_stream_is_cursor_over_excluded_window()`, which answers false straight away for streams that are not screen captures. Two decisions use it:

- `EMBEDDED` cursor mode: the stream's paint flags switch from `FORCE_CURSORS` to `NO_CURSORS`, so the pointer is not painted into the frame.
- `METADATA` cursor mode: the monitor, area and virtual sources send no cursor metadata, so the receiver draws no pointer.

Hardware-cursor handling is unchanged. Window streams are not affected; they only ever contain their own window.

Tests: a client test checks the helper with the pointer inside, outside and over a window covering an excluded one. A reference-image test with the existing cursor screen-cast client checks, for both cursor modes, that the pointer is absent from the cast over an excluded fullscreen window while it stays on the user's own screen.

### 0003: what is behind an excluded window

Once per frame, before painting, Mutter works out which parts of each window and of the desktop background are covered by opaque windows (`meta_cullable_cull_unobscured()`, called from `meta_compositor_real_before_paint()` without a paint context). The result is reused by every paint of that frame, screen captures included. `0001` handles the second culling pass, the per-paint redraw clip, but an excluded window still took part in this first one, with three effects:

- The background actor intersects its paint with its unobscured region, so the desktop behind an opaque excluded window was never painted into the stream. The end-to-end test saw this as a black window-sized area (99% of the frame differed from the bare desktop).
- A window's damage only queues a redraw for its unobscured part, so changes behind the excluded window did not trigger a new frame.
- A window fully behind it counted as obscured, which can stop its frame callbacks.

`0003` adds `meta_window_actor_cull_unobscured_excluded()`, which both the Wayland and X11 window actors call from `cull_unobscured` when the window is capture excluded. It lets the window's children cull against a copy of the region, so the window still learns what covers it (it can still count as obscured, stop frame callbacks and release idle inhibitors when covered), and leaves the region itself unchanged, so nothing behind the window counts as covered by it. It also adds `meta_window_actor_is_capture_excluded()`, which `meta_window_actor_is_hidden_from_capture()` now uses.

The user's own screen normally still paints nothing extra under the window, because `meta_window_group_paint()` clips each paint with the redraw clip. Where that clip is not available (a paint into another framebuffer through a clone, or a non-2D transform), the background is now painted under an excluded window too.

Cost: the first pass has no paint context, so this applies whether or not a share is running. Windows behind an excluded window keep frame callbacks and queue redraws for their damage even when nothing is shared; the redraw clip then keeps the extra painting small. For a small overlay this is little work. An excluded window that covers others keeps them running as if it were not there, for example a video behind it keeps playing at full rate. Limiting this to while a capture runs would need the compositor to know about active streams and re-cull before one-shot screenshots; it was left out to keep the patch small.

Tests:
- `behind`: an opaque excluded window over a smaller window and the background. Before the exclusion the smaller window counts as covered (so the setup really covers it); after, it does not, and a capture shows both it and the background. Without the fix it fails.
- `covered`: an excluded window under an opaque window still counts as covered. It fails if the excluded window's children get no region.
- The `0002` reference image with the pointer over an excluded fullscreen window had recorded the black screen; it now shows the white test background with no pointer.
- Only Wayland windows are tested; the X11 window actor gets the same change.

Whether upstream !5466 has the same gap was not checked: its current code could not be read from here (see `docs/research/upstream-mutter-mr5466.md`). It is worth reporting there.

### Extension

- Settings: `hidden-apps` (`as`, default `[]`). An entry matches a window if it equals the window's app id from `Shell.WindowTracker` (for example `presenter-assist.desktop`, also accepted without `.desktop`) or its WM class.
- On enable: for every existing and new window that matches, call `set_capture_exclusion(HIDDEN)` and `hide_from_window_list()`. Re-evaluate windows when the list changes, when a window's WM class or app changes, and when windows are created. Remember which windows it changed, and stop tracking a window at `unmanaging`, before the window tracker forgets its app, so a closing window is never shown again during its close animation.
- Mutter applies a window's exclusion to its transient windows. When the extension shows a window again, it hides again any listed window that this cleared, such as a listed app's dialog on an unlisted parent.
- It runs in the `user` and `unlock-dialog` session modes. Otherwise GNOME Shell disables it as the screen locks, and the hidden windows would show in a running share before the lock screen covers them.
- On disable: restore exactly those windows (`NONE`, `show_in_window_list()`), disconnect every signal, and drop references.
- If Mutter lacks the API (unpatched), the extension logs one message and does nothing.
- Private prompt (`prompt.js`, `service.js`): a D-Bus method, `Prompt`, exported on GNOME Shell's own connection. It shows a box in `uiGroup`, excluded from capture with `clutter_actor_set_capture_exclusion` (from patch 0001), and moves the stage key focus to its entry. There is no grab: Mutter keeps the Wayland keyboard focus on the focused window (`meta_wayland_compositor_update_focus` follows `display->focus_window` only), and while a Shell actor has key focus, key events go to Clutter instead of the client (`events.c`). The focused window therefore keeps `has_focus`, `appears_focused` and its xdg_toplevel `activated` state, and GNOME Shell's `focus_app` doesn't change. The box overrides `pick` with nothing, so the pointer passes over it to the windows below and never takes the text cursor shape; its entry stays reactive because Clutter delivers key events only to reactive actors. The box takes the keyboard only after the shortcut's modifiers are released, so the focused app sees them released. It closes on Enter, Esc, a window focus change, a lost key focus, a lock, and when the extension is disabled. Callers must own a window the extension hides (checked by PID through `GetConnectionUnixProcessID` and `meta_window_get_pid`). A second method, `Hides(id)`, runs the same matcher on an app id or WM class, so an app can find out before its window exists whether it will be hidden, and tell its user to add itself to the list if not.
- No top-bar indicator: excluding it from the share would leave a visible gap in the shared top bar. The journal records each window it hides or shows again (`journalctl --user -g "Hide from Capture"`).

### Scripts and packaging

Shared code (paths, versions, finding the saved and built packages, messages) lives in `lib.sh`. Every script uses `set -euo pipefail`, quotes all variables and passes shellcheck. `build.sh` runs unprivileged, in the container or on the host. It fetches Ubuntu's source for `STOCK_VERSION` from Launchpad's git mirror, applies Ubuntu's patch series, then this project's patches with `git apply` (quilt cannot apply the binary reference images), and builds with `dpkg-buildpackage -b -uc -us`, which runs Mutter's test suite. The scripts that need root (`install.sh`, `rollback.sh`) are run by the user and refuse to continue unless every saved stock package and every built package is present.

`save-stock.sh`, `install.sh` and `rollback.sh` refuse to run when the installed Mutter is neither `STOCK_VERSION` nor the patched version, so a rollback never silently changes the version and an install never downgrades. The base is Ubuntu's newest Mutter update, `50.1-0ubuntu2.6`, because Ubuntu's archive only offers the newest one for download and the rollback needs those packages. The local version is `50.1-0ubuntu2.6+hfc1`, and installed packages are held. The rollback reinstalls the saved stock packages and unholds them; `--dry-run` uses `apt-get --simulate` and needs no root.

## Testing

- Mutter's suite at the Ubuntu version before patching (baseline) and after, in the container; the same in CI.
- The backported tests and the new pointer tests; the whole suite also built with `-Db_sanitize=address`.
- `gjs -m` unit tests for `matching.js`.
- `shellcheck` on all scripts and `check-style.py` on the patched Mutter code.
- End to end, in a container: a headless GNOME Shell with the built packages and the extension, a fullscreen window from a listed app, and Mutter's ScreenCast D-Bus API (the one the screen-sharing portal uses) to record the monitor. Checks that the window and the pointer over it are absent from the cast and the window is hidden from window lists, and that disabling the extension undoes all of it. An X11 window through XWayland gets the same checks. The private prompt is opened from the X11 probe and typed into with a virtual keyboard: it must be absent from the cast, not under the pointer, return the text or nothing on Esc, leave window focus unchanged, and refuse a process without a hidden window. The same run on stock Mutter checks that the extension does nothing there.
- On the development laptop: install, list the Presenter Assist overlay, share the entire screen in Google Meet and watch from a phone; check the pointer, Alt+Tab and overview; measure load; test the rollback.
