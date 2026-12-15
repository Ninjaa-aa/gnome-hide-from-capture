# gnome-hide-from-capture

Keep chosen apps out of full-screen screen shares on GNOME, while they stay on your own screen.

When you share your entire screen in a video call, viewers see everything on it. This project lets you list apps, such as a presenter-notes window, whose windows are left out of what the call receives. Viewers see whatever is behind those windows: no black box, blur or gap. The windows also stay out of Alt+Tab, the overview and the dock, and the pointer is not shown in the share while it is over them.

It is made for presentations and work walkthroughs. It is not meant for, and must not be used to get around, interviews, exams, proctoring or assessment software.

## Status

- Works with Ubuntu 26.04 and its Mutter `50.1-0ubuntu2.6` (GNOME 50.1, Wayland). Other versions need the patches rebased.
- The Mutter change is a backport of an upstream proposal, [GNOME/mutter!5466](https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5466), which is not merged yet. Once a GNOME release includes it, the backport can be dropped.
- You replace a core part of your desktop with your own build. Read [Risks](#risks) first.

## How it works

Three parts, described in [docs/design.md](docs/design.md):

1. **Mutter patches** (`patches/mutter/50.1/`).
   - `0001` is the upstream backport. A window can be marked "capture excluded", and every screen-capture stream then draws the screen without it.
   - `0002` adds that the pointer is left out of the stream while it is over such a window.
   - `0003` fixes a black area in the stream where an opaque hidden window was: Mutter treated the hidden window as covering the desktop behind it and skipped drawing that.
2. **A GNOME Shell extension** (`extension/`). It keeps the list of apps to hide, marks their windows and keeps them out of window lists. It does nothing on an unpatched Mutter.
3. **Scripts** (`scripts/`) that build Ubuntu's Mutter packages with the patches, install and hold them, and put the stock packages back.

The research behind the design, with sources, is in [docs/research/](docs/research/README.md).

## Install

You need Ubuntu 26.04 with GNOME, and Docker, or Mutter's build dependencies installed with `sudo apt-get build-dep mutter`, which needs `deb-src` enabled in `/etc/apt/sources.list.d/ubuntu.sources`.

1. Update Mutter to the version this project is built on, `50.1-0ubuntu2.6`, and save the stock packages, so you can go back later, also without network access:

   ```sh
   sudo apt-get install --only-upgrade gir1.2-mutter-18 libmutter-18-0 mutter-common mutter-common-bin
   scripts/save-stock.sh
   scripts/rollback.sh --dry-run    # shows what a rollback would do; changes nothing
   ```

2. Build the patched packages. This takes a while, because Mutter's test suite runs as part of the build.

   ```sh
   docker build --target build -t hfc-build:26.04 ci/
   docker run --rm --user root -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
       -v "$PWD":/src -w /src hfc-build:26.04 ci/as-host-user.sh scripts/build.sh
   ```

   `ci/as-host-user.sh` runs the build as your own user, so the files it writes stay yours. Without Docker, run `scripts/build.sh` directly. The packages end up in `work/debs/`.

3. Install and hold them, then log out and back in:

   ```sh
   sudo scripts/install.sh
   ```

4. Install the extension, log out and back in again, and enable it:

   ```sh
   scripts/install-extension.sh
   gnome-extensions enable hide-from-capture@ninjaa-aa.github.io
   ```

## Use

List the apps to hide by app id (with or without `.desktop`) or WM class. Case doesn't matter.

```sh
gsettings --schemadir ~/.local/share/gnome-shell/extensions/hide-from-capture@ninjaa-aa.github.io/schemas \
    set org.gnome.shell.extensions.hide-from-capture hidden-apps "['presenter-assist']"
```

Or use the extension's settings window: `gnome-extensions prefs hide-from-capture@ninjaa-aa.github.io`.

To find an app's WM class, open the app, press Alt+F2, run `lg` and look under "Windows". The journal shows each window the extension hides or shows again:

```sh
journalctl --user -b -g "Hide from Capture"
```

Turn it off and on with one command. Turning it off shows every window it hid again.

```sh
gnome-extensions disable hide-from-capture@ninjaa-aa.github.io
gnome-extensions enable hide-from-capture@ninjaa-aa.github.io
```

With the extension off, or with an empty list, the patched Mutter behaves like stock GNOME.

The extension stays on while the screen is locked, so hidden windows don't appear in a running share as the screen locks. It shows nothing on the lock screen.

Windows that run through XWayland (X11 apps) are hidden the same way, matched by WM class.

### Typing without moving focus

Clicking into a hidden window to type would take keyboard focus from the app you present, and viewers would see it turn inactive. Instead, a hidden app can ask the extension for a private prompt: a text box that GNOME Shell draws above everything and leaves out of screen captures. It takes the keyboard without changing which window has focus, so the presented app keeps its active title bar and its place in the dock. The pointer passes over the box and keeps its shape.

The prompt is a D-Bus method on GNOME Shell's connection:

```
bus name   org.gnome.Shell
object     /io/github/ninjaa_aa/HideFromCapture
interface  io.github.ninjaa_aa.HideFromCapture1
  Version() -> (u version)                      currently 2
  Hides(s id) -> (b hidden)
  Prompt(s title, s placeholder) -> (b answered, s text)
```

`Hides` says whether windows with this app id or WM class are on the hidden list, so an app can tell its user when it isn't. Version 2 added it. The interface is only exported when Mutter has the capture-exclusion patch.

`Prompt` returns when the presenter presses Enter (`answered` true) or Esc (false). It also closes, unanswered, when the window focus changes or the screen locks. Only a process that owns a window the extension hides may call it, and one prompt is open at a time. [Presenter Assist](https://github.com/Ninjaa-aa/presenter-assist-rs) uses it.

While the box is open, the focused app keeps keyboard focus but gets no keys; its text caret may keep blinking.

## What is and isn't hidden

Hidden from full-screen, window and area shares that go through GNOME's screen-sharing portal or Mutter's ScreenCast API, which is what browsers, Zoom, OBS and GNOME's screen recorder use:

- the windows of listed apps, and their dialogs and menus;
- the pointer while it is over them.

Not hidden:

- your own screenshots with GNOME's screenshot tool (they use a different path; see [docs/research/gnome-shell.md](docs/research/gnome-shell.md));
- notifications the app sends;
- keyboard focus: if you click into a hidden window, the app you are presenting looks inactive. Use apps that work through keyboard shortcuts and never take focus, and type through the private prompt (above);
- photos of your screen, or a capture device on the video output;
- a hidden window being fullscreen: GNOME Shell hides the top bar over a fullscreen window, so viewers would see the top bar disappear. Keep hidden windows out of fullscreen.

## Rollback

From a desktop session or a text console (Ctrl+Alt+F3):

```sh
sudo scripts/rollback.sh
```

It reinstalls the saved stock packages and removes the hold. Then reboot, or run `sudo systemctl restart gdm`.

## Ubuntu updates

The patched packages are held, so Ubuntu won't replace them. `apt list --upgradable` shows them as held. When Ubuntu releases a new Mutter, including security fixes, roll back and update, or rebuild: roll back, update Mutter, set `STOCK_VERSION` in `scripts/lib.sh` to the new version, then save the stock packages again, build and install. The scripts refuse to run when the installed Mutter is neither the stock nor the patched version they are set up for. If the patches no longer apply, they need rebasing.

## Risks

- Mutter runs your whole desktop. A bug in the patches can crash the session and log you out. Recovery is the rollback above.
- Until you rebuild, you miss Ubuntu's Mutter updates, including security fixes.
- Windows behind a hidden window are treated as uncovered at all times, not only during a share, so they keep redrawing as if it were not there. For a small overlay this is little extra work.
- While a share runs and a hidden window is on screen, Mutter redraws the screen once more per frame for the stream. On a Radeon 680M at 3072×1920, a share that redraws every frame kept up at about 40 frames per second with the GPU 1 to 17% busy; see [docs/research/measurements.md](docs/research/measurements.md).

See [SECURITY.md](SECURITY.md) for what this changes about who can see your screen.

## Tests

- Mutter's own test suite runs in every package build, with the backported tests and new tests for the pointer and for what is behind a hidden window.
- `gjs -m extension/tests/matching.test.js` tests the extension's matching rules.
- `tests/session/run.sh patched` runs a headless GNOME Shell in a container with the built packages and the extension, records the screen through Mutter's ScreenCast API and checks that a listed window and the pointer over it are absent, that the desktop behind it shows with no box, and that disabling the extension brings both back. `tests/session/run.sh stock` checks that the extension does nothing on stock Mutter. It needs `docker build --target session -t hfc-session:26.04 ci/`.
- `shellcheck -x scripts/*.sh tests/session/*.sh ci/*.sh` checks the scripts.

CI runs all of these on every push; see [.github/workflows/ci.yml](.github/workflows/ci.yml).

## Credits and licence

Patch `0001` is Hans Wakaba's work from GNOME/mutter!5466, backported here; its test file credits Grigory Olshansky. Mutter is by the GNOME project.

This project is licensed under the GNU General Public License, version 2 or later, the same as Mutter. See [LICENSE](LICENSE). Contributions are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md).
