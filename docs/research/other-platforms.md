# How other platforms exclude windows from capture

Checked 15 December 2026. The KWin and Hyprland/niri entries come from their documentation and trackers. Their source was not read, so how each draws the area behind a hidden window is only stated where a source says so.

| Platform | Mechanism | What viewers see | Who can set it |
|---|---|---|---|
| KDE Plasma (KWin) 6.6+ | "Hide from Screen Capture" in the window menu (More actions); [kwin!8442](https://invent.kde.org/plasma/kwin/-/merge_requests/8442), screenshots in [kwin!9171](https://invent.kde.org/plasma/kwin/-/merge_requests/9171) | The window is not in the capture; transient windows (menus) are excluded too | The user, per window. A forum reply says window rules arrived in 6.7 (not confirmed from a primary source); [bug 515235](https://bugs.kde.org/show_bug.cgi?id=515235) reports the setting did not persist between sessions |
| niri | `block-out-from "screencast"` or `"screen-capture"` window rule ([docs](https://niri-wm.github.io/niri/Screencasting.html), since v0.1.4) | A solid black rectangle | The user, by rule in the config file |
| Hyprland | `no_screen_share` window rule ([docs 0.54](https://wiki.hypr.land/0.54.0/Configuring/Window-Rules/); `noscreenshare` in older versions) | Black rectangles, drawn even if other windows are above | The user, by rule |
| Windows 10 2004+ | `SetWindowDisplayAffinity(hwnd, WDA_EXCLUDEFROMCAPTURE)` ([Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowdisplayaffinity)); value `0x11`; on older Windows it behaves like `WDA_MONITOR` | The window is absent; content behind shows | The application itself. Electron's `setContentProtection(true)` uses this |
| macOS | `NSWindow.sharingType = .none` | Not reliable for ScreenCaptureKit captures since macOS 15. An Apple DTS engineer said there is no public API to prevent screen capture ([Apple forums thread 792152](https://developer.apple.com/forums/thread/792152)) | The application |
| GNOME 50 (stock) | None | Everything is captured | Nobody |

Related KDE reports: thumbnails in the overview and task manager showed hidden windows ([bug 516184](https://bugs.kde.org/show_bug.cgi?id=516184), fixed by showing the app icon on a plain background) and [bug 515970](https://bugs.kde.org/show_bug.cgi?id=515970). This project avoids that class of problem by also hiding the window from window lists.

## Takeaways

- Two designs exist: the application opts itself out (Windows, macOS) or the user or compositor decides (KWin, niri, Hyprland, Mutter MR 5466). MR 5466 deliberately has no application-facing switch, which this project keeps (see [security-and-abuse.md](security-and-abuse.md)).
- Drawing what is behind the window, as Windows and KWin do, is the behaviour this project needs. The black-box rules of niri and Hyprland fail its main requirement.
