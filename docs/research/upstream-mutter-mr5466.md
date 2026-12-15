# Upstream: Mutter merge request 5466

Checked 15 December 2026.

## What it is

[GNOME/mutter!5466](https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5466) by Hans Wakaba adds per-window screen-capture exclusion to Mutter. Its first commit says it closes [mutter#2186](https://gitlab.gnome.org/GNOME/mutter/-/issues/2186). The code was read from GNOME's public git (`refs/merge-requests/5466/head`, tip `e1dc8157`). The merge request page itself could not be read during this research, so review comments and maintainer decisions are not covered here.

Commits (oldest first):

| Commit | Date | Summary |
|---|---|---|
| `1dd1cdc` | 8 Nov 2026 | core: Add per-window screen capture exclusion |
| `a653f43` | 13 Nov 2026 | style: Fix screen capture code style checks |
| `3fa4808` | 18 Nov 2026 | Fix code review comments |
| `e1dc815` | 18 Nov 2026 | compositor: Allow capture flags when painting window content |

The branch is based on Mutter `main` at `fda760c` (5 Dec 2026). That commit was still the tip of `main` when checked, and `main` contained no capture-exclusion code, so the change is **not merged**. It targets the GNOME 51 development cycle.

## What it does (from the commit messages and diff)

- New enum `ClutterCaptureExclusion` with `NONE` and `HIDDEN`, and properties `ClutterActor:capture-exclusion` and `MetaWindow:capture-exclusion`. Public API: `clutter_actor_set_capture_exclusion()`, `meta_window_set_capture_exclusion()` and their getters.
- The window property is bound to its actor and propagated to transient windows (menus, dialogs).
- New paint flag `CLUTTER_PAINT_FLAG_SCREEN_CAPTURE`. Excluded actors are skipped in paints with that flag, before their paint effects run, including cached offscreen effects. On-screen rendering is unchanged.
- Stage views count the excluded actors on them, so a capture of that view **redraws** the scene without them instead of copying the scan-out buffer or blitting the framebuffer. What is behind the window is drawn; there is no black box.
- Culling (`meta-cullable.c`, window and background groups) is adjusted so content behind an excluded window is still drawn in capture paints.
- Monitor, area, virtual and window streams all carry the flag, for both shared-memory and DMA-BUF output. A new `is-screen-capture` stream property (D-Bus ScreenCast API version 6) lets callers such as headless remote desktop monitors opt out.
- Window screenshots of excluded windows return nothing; window content snapshots can opt in to capture semantics (`e1dc815`), so GNOME Shell can use it for screenshots.
- No application-facing protocol and no X11 property: only the compositor and GNOME Shell (for example an extension) can set the state. Blur or obfuscation modes are left for later.
- Tests: Wayland and X11 test clients, stage and window capture pixels, cached effects, transient inheritance, per-view lifetime, and monitor stream recording (`src/tests/wayland-screen-capture-visibility-tests.c`, `src/tests/x11-tests.c`).

Size: 53 files changed, 2053 insertions, 182 deletions (`git diff fda760c e1dc815 --stat`).

## What it does not do

- The mouse pointer is still drawn or sent as metadata when it is over an excluded window. Viewers can see it move to an apparently empty spot and change shape.
- Windows stay in Alt+Tab, the overview and the dock; Mutter already has a separate API for that (see [gnome-shell.md](gnome-shell.md)).
- It provides no user setting or list; something must call the API.

## Applying it to Mutter 50.1

Between 50.1 and the branch base, upstream renamed the stream sources, for example `src/backends/meta-screen-cast-monitor-stream-src.c` became `src/backends/meta-stream-source-monitor.c`. `git apply --check` of the full diff against the `50.1` tag finds 17 files that do not exist in 50.1 (renamed stream files, plus test files such as `src/tests/x11-tests.c` that are newer than 50.1) and 12 files where hunks do not apply: `clutter-offscreen-effect.c`, `clutter-stage.c`, `meta-screen-cast-session.c`, `meta-screen-cast-window.c` and `.h`, `meta-screen-cast.c`, `meta-window-actor.c`, `meta/meta-window-actor.h`, `meta/window.h`, `src/tests/meson.build` and `meta-test-utils.c` and `.h`. A backport is therefore a real port: same design and tests, adapted file by file.

## Consequence for this project

Building on this work, not writing a separate mechanism, is the right choice. It avoids duplicating code that may land upstream, keeps the API name GNOME is likely to ship, and means the user-facing part (the extension) can keep working unchanged on a GNOME release that includes the feature. Its author must be credited in the backported patch headers.
