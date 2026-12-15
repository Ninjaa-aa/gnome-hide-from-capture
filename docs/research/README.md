# Research notes

Background research for this project, written so someone who was not part of the original work can check every decision. Each file covers one topic and lists its sources with the date they were checked. Facts read directly from source code name the file and the version.

Checked on 15 December 2026, on Ubuntu 26.04 with GNOME 50.1 (Mutter package `50.1-0ubuntu2.5` installed, `50.1-0ubuntu2.6` the newest update; see [ubuntu-packaging.md](ubuntu-packaging.md)).

| File | Topic |
|---|---|
| [upstream-mutter-mr5466.md](upstream-mutter-mr5466.md) | The upstream Mutter proposal for per-window capture exclusion, and how it relates to this project |
| [mutter-50-internals.md](mutter-50-internals.md) | How Mutter 50.1 records screen shares, paints windows, culls hidden parts and sends the pointer |
| [gnome-shell.md](gnome-shell.md) | What decides whether a window shows in Alt+Tab, the overview and the dock; extension rules; screenshots |
| [other-platforms.md](other-platforms.md) | How KWin, niri, Hyprland, Windows and macOS exclude windows from capture |
| [ubuntu-packaging.md](ubuntu-packaging.md) | Rebuilding Ubuntu's Mutter package with extra patches, and rolling back |
| [language-choice.md](language-choice.md) | Why the patch is C, the extension JavaScript and the scripts Bash, and why not Rust |
| [security-and-abuse.md](security-and-abuse.md) | Threat model and abuse risks of hiding windows from capture |
| [licensing.md](licensing.md) | Licences of the code this project changes and reuses |
| [measurements.md](measurements.md) | Load measured on the development laptop |
| [focus-and-pointer.md](focus-and-pointer.md) | Other ways a hidden window can give itself away during a share |
