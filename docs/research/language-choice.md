# Language choice

| Part | Language | Why |
|---|---|---|
| Mutter patches | C (GNU-flavoured GNOME style, `doc/coding-style.md`) | Mutter and Clutter are C with GObject. A patch must match the code it changes, pass `check-style.py`, and be reviewable against upstream MR 5466. |
| GNOME Shell extension | JavaScript (GJS, ES modules) | GNOME Shell extensions are only written in GJS. It calls the new Mutter API through GObject introspection. |
| Build, install and rollback scripts | Bash | Short sequences of `apt`, `dpkg-buildpackage` and `quilt` commands. Checked with `shellcheck`, `set -euo pipefail`. |
| CI | GitHub Actions YAML | Runs the build and tests in an Ubuntu 26.04 container. |

## Why not Rust

- Mutter has no Rust code or Rust build support. Adding a Rust component to a C compositor for a small patch would add a toolchain, an FFI layer and a build-system change that upstream would not accept, and would make every rebuild after an Ubuntu update harder.
- GNOME Shell extensions cannot be written in Rust.
- Rust is a good fit for whole compositors (niri is written in Rust on Smithay), but switching compositors was ruled out because niri draws a black box.
