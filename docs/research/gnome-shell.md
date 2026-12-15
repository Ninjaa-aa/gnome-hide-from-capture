# GNOME Shell 50

Read from GNOME Shell's `gnome-50` branch, 15 December 2026, plus the extension guidelines linked below.

## What hides a window from Alt+Tab, the overview and the dock

- Alt+Tab: `js/ui/altTab.js` drops windows with `skip_taskbar` (`.filter((w, i, a) => !w.skip_taskbar && ...)`).
- Overview: `js/ui/workspace.js` skips `metaWin.skip_taskbar` windows.
- Dock and running-app state: `src/shell-app.c` ignores `skip_taskbar` windows and follows `notify::skip-taskbar`; `src/shell-window-tracker.c` skips them when choosing the focus app.

So calling `MetaWindow.hide_from_window_list()` (which sets `skip_taskbar`, see [mutter-50-internals.md](mutter-50-internals.md)) removes a window from all three, and `show_in_window_list()` restores it. Electron's `skipTaskbar` option has no effect for native Wayland windows, so the compositor side has to do this.

## Extensions

An extension is the supported way to add behaviour to GNOME Shell without patching it. Rules from the [review guidelines](https://gjs.guide/extensions/review-guidelines/review-guidelines.html) and [best practices](https://gjs.guide/extensions/review-guidelines/best-practices.html):

- GNOME 45 and later use ES modules; the entry point is a default-exported class extending `Extension` from `resource:///org/gnome/shell/extensions/extension.js`.
- Create nothing before `enable()`; create objects, connect signals and add sources in `enable()`; undo all of it in `disable()`. Missing cleanup is the most common reason for rejection.
- Settings use a GSettings schema shipped with the extension.

## Screenshots

GNOME Shell's screenshot UI and keyboard shortcut paint the stage or window content themselves. MR 5466's last commit (`e1dc815`) adds an opt-in for window content snapshots "so GNOME Shell can apply capture exclusion to its window screenshot previews and keyboard shortcut". Leaving windows out of GNOME's own screenshots therefore needs GNOME Shell changes too, not only Mutter.
