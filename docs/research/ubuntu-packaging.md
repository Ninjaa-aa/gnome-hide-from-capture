# Rebuilding Ubuntu's Mutter with extra patches

Checked 15 December 2026.

## Facts about the installed package

- Source package `mutter` version `50.1-0ubuntu2.5`. Installed binaries built from it on the development laptop: `libmutter-18-0`, `gir1.2-mutter-18`, `mutter-common`, `mutter-common-bin`. `gnome-shell 50.1-0ubuntu1.5` depends on them.
- Source format `3.0 (quilt)`; Ubuntu's own 37 patches are listed in `debian/patches/series`.
- `deb-src` was not enabled in `/etc/apt/sources.list.d/ubuntu.sources`, so `apt source` and `apt build-dep` need it added first (needs sudo). The same source is also published as git at `https://git.launchpad.net/ubuntu/+source/mutter`, tag `import/50.1-0ubuntu2.5`.

## Which version to build on

Ubuntu's archive keeps only the release version (`50.1-0ubuntu2`) and the newest update (`50.1-0ubuntu2.6`, released 1 October 2026 with a multi-GPU scanout fix, LP: #2169221). The version installed on the development laptop, `2.5`, can no longer be downloaded, so `apt-get download` cannot save it for a rollback. The project therefore builds on `2.6`: `save-stock.sh` downloads the `2.6` packages, and a rollback installs those, which is also the update Ubuntu would install next. `2.6` adds one patch, `onscreen-native-Handle-cross-GPU-buffer-scanout.patch`, which touches none of the files this project's patches change; all three patches apply to it unchanged (checked 15 December 2026).

## Workflow

Based on Ubuntu's contributor docs ([make changes to a package](https://documentation.ubuntu.com/project/contributors/patching/make-changes-to-a-package), [build packages locally](https://documentation.ubuntu.com/project/contributors/bug-fix/build-packages-locally/)) and the [Debian Handbook on packaging](https://www.debian.org/doc/manuals/debian-handbook/debian-packaging.en.html):

1. Save the currently installed binary packages with `apt download <name>=<version>` so they can be reinstalled offline.
2. Get the source (`apt source mutter=<version>`) and the build dependencies (`sudo apt build-dep mutter=<version>`).
3. Add the project's patches after Ubuntu's. This project applies them with `git apply` after `dpkg-source --before-build` has applied Ubuntu's series, because quilt cannot apply the binary reference images in the test changes.
4. Give the build a local version with `dch --local +<suffix>`, for example `50.1-0ubuntu2.5+hfc1`. A local suffix sorts above the Ubuntu version, so apt treats it as an upgrade, and a later Ubuntu update with a higher version would replace it unless the packages are held.
5. Build binaries with `dpkg-buildpackage -b -uc -us`. Ubuntu's `debian/rules` runs the test suite with `meson test --no-suite flaky --no-suite broken` and a timeout multiplier of 6, and on amd64 a failing test fails the build. Flaky tests run separately and may fail. `DEB_BUILD_OPTIONS=nocheck` skips the tests.
   `debian/rules` also exports `DPKG_GENSYMBOLS_CHECK_LEVEL = 4`, so any exported symbol missing from `debian/libmutter-18-0.symbols` or `debian/libmutter-test-18.symbols` fails the build. The backport adds public functions (for example `clutter_actor_set_capture_exclusion`), so `build.sh` sets the level to 1 through `MAKEFLAGS`, which overrides the makefile's own assignment: removed symbols still fail the build, and new ones are recorded with the patched version (checked in a build on 15 December 2026).
6. Install the built packages that correspond to the installed ones, then `apt-mark hold` them.

## Rollback

Reinstall the saved packages with `apt install --allow-downgrades ./saved/*.deb` and `apt-mark unhold` them. This works from a text console (Ctrl+Alt+F3) with no desktop running. Restarting GDM (`systemctl restart gdm`) or rebooting loads the stock Mutter.

## Updates

Held packages are not upgraded and show as held in `apt list --upgradable`. Every Ubuntu Mutter update, including security fixes, must be rebuilt with the patches; until then the machine misses that update. Ubuntu's docs note that local builds can differ slightly from archive builds; `sbuild` gives a clean build environment.
