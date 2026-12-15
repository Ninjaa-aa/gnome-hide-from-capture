# Changelog

## Unreleased

First version, for Ubuntu 26.04 with Mutter `50.1-0ubuntu2.6`.

- Mutter patch `0001`: backport of GNOME/mutter!5466, per-window capture exclusion.
- Mutter patch `0002`: leave the pointer out of screen captures while it is over a capture-excluded window.
- Mutter patch `0003`: show what is behind an opaque capture-excluded window, instead of a black area.
- GNOME Shell extension "Hide from Capture": hides the windows of listed apps from screen captures and window lists.
- Scripts to save the stock packages, build, install, and roll back.
- Extension: a private prompt over D-Bus, so a hidden app can take typed text without moving window focus. The box is left out of captures and never under the pointer.
- Extension: `Hides(id)` over D-Bus (interface version 2), so an app can tell whether it is on the hidden list before its window exists.
- Tests: XWayland windows and the private prompt in the end-to-end checks.
- Tests: Mutter's suite with new tests, extension unit tests, and end-to-end checks in a headless GNOME Shell.
