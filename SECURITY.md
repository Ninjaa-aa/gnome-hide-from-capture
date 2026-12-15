# Security

## Reporting a problem

Report security problems privately through GitHub's "Report a vulnerability" button on this repository's Security tab, not in a public issue. Include the Ubuntu and Mutter versions and the steps to reproduce. You should get an answer within a week.

Problems in Mutter itself that also affect stock GNOME belong to the GNOME project: see <https://gitlab.gnome.org/GNOME/mutter/-/blob/main/SECURITY.md>.

## What this project changes

The threat model, with the reasoning behind it, is in [docs/research/security-and-abuse.md](docs/research/security-and-abuse.md). In short:

- **Who can hide a window.** Only code inside the compositor: Mutter and GNOME Shell, including extensions. There is no Wayland protocol, D-Bus method or X11 property an application can use to hide itself. This project adds none.
- **Who can change the list.** The extension reads its list of apps from GSettings. Any program running as your user can write your settings, so such a program could add itself to the list. That is the same trust level as the rest of your desktop settings, and such a program could already read your files. Each window the extension hides is logged; check with `journalctl --user -b -g "Hide from Capture"`.
- **The private prompt.** The extension exports one D-Bus method, `Prompt`, which shows a text box and returns what is typed in it. Only a process that owns a window the extension hides may call it (checked by process id), so an unlisted app can't use the box to read typing. One prompt is open at a time; it closes when the screen locks and is never shown over the lock screen. The text goes only to the caller and is not logged. A program that can add itself to the list (see above) could also open the prompt.
- **Defaults.** The list is empty after installing, so nothing is hidden until you add an app. With the extension disabled, the patched Mutter behaves like stock GNOME.
- **Network.** Nothing in this project listens on the network or sends data anywhere.
- **Updates.** The patched Mutter packages are held, so Ubuntu's Mutter security updates are not installed until you rebuild or roll back. See "Ubuntu updates" in the README.
- **Crashes.** A bug in the patches can crash your session. `sudo scripts/rollback.sh` restores the stock packages from a text console.

## Supported versions

Only the newest commit on `main`, built against the Ubuntu Mutter version set in `scripts/lib.sh`.
