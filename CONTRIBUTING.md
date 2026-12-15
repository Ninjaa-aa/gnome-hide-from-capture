# Contributing

Thanks for helping. Issues and pull requests are welcome.

## Scope

This project is for presentations and work walkthroughs: keeping your own helper windows out of your own screen shares. Changes aimed at getting around interviews, exams, proctoring or assessment software will not be accepted.

## Layout

| Path | What it is |
|---|---|
| `patches/mutter/<version>/` | Patches for Mutter, made with `git format-patch` against Ubuntu's source with Ubuntu's patches applied |
| `extension/` | The GNOME Shell extension and its unit tests |
| `scripts/` | Build, install and rollback scripts; shared code in `scripts/lib.sh` |
| `tests/session/` | End-to-end checks in a headless GNOME Shell |
| `ci/Dockerfile` | Build and test images |
| `docs/` | The design and the research behind it |

## Changing the Mutter patches

1. Get Ubuntu's source with Ubuntu's patches applied, and apply this project's patches on top as commits:

   ```sh
   git clone --depth 1 --branch import/50.1-0ubuntu2.6 https://git.launchpad.net/ubuntu/+source/mutter
   cd mutter
   dpkg-source --before-build .
   git add -A && git commit -q -m "Ubuntu patches"
   git am ../patches/mutter/50.1/*.patch
   ```

2. Change the code, following Mutter's coding style, and check the lines you changed with Mutter's `check-style.py`.
3. Add or update tests in `src/tests/`. Build and run the suite in the build image:

   ```sh
   meson setup _build -Dtests=enabled && meson test -C _build --no-suite flaky
   ```

4. Export the patches again with `git format-patch --no-signature <Ubuntu patches commit>..HEAD` into `patches/mutter/<version>/`.

Keep patch `0001` as close to the upstream merge request as possible, so it can be compared with upstream and dropped once GNOME ships the feature.

## Changing the extension or scripts

- JavaScript follows GNOME Shell's style (four-space indent, ES modules). Keep logic that can be tested without GNOME Shell in `matching.js`, with tests in `extension/tests/`.
- Shell scripts use `set -euo pipefail`, quote every variable and must pass `shellcheck -x`. Shared code goes in `scripts/lib.sh`.
- Run the checks before opening a pull request:

  ```sh
  gjs -m extension/tests/matching.test.js
  shellcheck -x scripts/*.sh tests/session/*.sh ci/*.sh
  tests/session/run.sh patched
  ```

## Commits

One logical change per commit, and each commit builds and passes the tests. Write the subject in the imperative ("Add …", "Fix …"), and explain why in the body.

By contributing, you agree that your contribution is licensed under the GNU GPL, version 2 or later.
