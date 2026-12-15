# Mutter 50.1 internals relevant to this project

Read from the Mutter `50.1` tag (commit `8e9bb80`) and Ubuntu's packaging `import/50.1-0ubuntu2.5` from [git.launchpad.net/ubuntu/+source/mutter](https://git.launchpad.net/ubuntu/+source/mutter), 15 December 2026.

## How a full-screen (monitor) share gets each frame

`src/backends/meta-screen-cast-monitor-stream-src.c` records a frame in one of three ways (`MetaScreenCastPaintPhase`):

- `PRE_PAINT`: when the monitor is showing a client buffer directly (direct scan-out), that buffer is copied.
- `PRE_SWAP_BUFFER`: after the stage paints, the view framebuffer is blitted (`cogl_framebuffer_blit`).
- `DETACHED`: the stage is painted again into the stream's buffer (`clutter_stage_paint_to_framebuffer`).

Consumers using shared memory always get a fresh paint (`record_to_buffer` → `clutter_stage_paint_to_buffer`). Only a fresh paint can leave a window out; the two copy paths copy whatever is on screen. Upstream MR 5466 switches to a fresh paint while excluded actors are on the view.

## Paint flags

`clutter/clutter/clutter-paint-context.h` defines `CLUTTER_PAINT_FLAG_NO_CURSORS`, `FORCE_CURSORS` and `CLEAR`. The monitor stream already uses `NO_CURSORS` / `FORCE_CURSORS` to control the pointer. MR 5466 adds `CLUTTER_PAINT_FLAG_SCREEN_CAPTURE = 1 << 3`.

## Culling

Mutter culls in two passes:

- Once per frame, before painting, `meta_compositor_real_before_paint()` (`src/compositor/compositor.c`) computes for every window and background actor the region not covered by opaque windows above it (`meta_cullable_cull_unobscured`, called with no paint context). Windows use it to decide whether damage queues a redraw (`meta_surface_actor_update_area()`) and whether they count as obscured, which drives frame callbacks (`effective_unobscured_region()` in `src/compositor/meta-surface-actor.c`, disabled only when the actor has mapped clones). The desktop background also clips its paint to it (`meta_background_content` paint, `src/compositor/meta-background-content.c`).
- For each paint, `meta_window_group_paint()` culls again against that paint's redraw clip (`meta_cullable_cull_redraw_clip`), and window surfaces skip painting what this clip excludes.

A paint for a share reuses the first pass. MR 5466 passes the paint context to the second pass so excluded windows cull nothing in capture paints, but leaves the first pass alone. Testing found the result (15 December 2026): in GNOME Shell a share showed black where an opaque excluded window was, as the background had culled that area away. Patch `0003` keeps excluded windows out of the first pass (see [design.md](../design.md)).

## The pointer in shares

`is_cursor_in_stream()` in the same file decides whether the pointer belongs in the stream, by checking whether the cursor rectangle intersects the monitor. It drives both pointer modes:

- `EMBEDDED`: the pointer is painted into the frame (`CLUTTER_PAINT_FLAG_FORCE_CURSORS`).
- `METADATA`: the pointer is sent beside the frame as SPA cursor metadata (position and bitmap); when it is not in the stream, the metadata is unset.

Neither mode looks at which window is under the pointer. Hiding the pointer over an excluded window means extending this one decision point.

## Window lists

`meta_window_hide_from_window_list()` / `meta_window_show_in_window_list()` (public, `src/meta/window.h`) set `skip_from_window_list`, which `meta_window_recalc_features()` folds into `skip_taskbar` and `skip_pager` (`src/core/window.c`). GNOME Shell uses `skip_taskbar` for Alt+Tab, the overview and the dock (see [gnome-shell.md](gnome-shell.md)). No Mutter change is needed for that part.

## Window identity

`meta_window_get_wm_class()`, `meta_window_get_wm_class_instance()`, `meta_window_get_gtk_application_id()` and `meta_window_get_sandboxed_app_id()` are public. Ubuntu's patch `window-Use-snapd-socket-to-get-the-application-ID.patch` adds snap app ids.

## Ubuntu's changes to 50.1

Ubuntu's source is upstream 50.1 plus 37 quilt patches in `debian/patches/series` (5 test workarounds, the rest backports and Ubuntu changes, several touching cursors and pointer tracking: `clutter-Expose-getter-for-global-cursor.patch`, `clutter-sprite-Use-overridden-global-cursor-in-invalidate.patch`, `wayland-Do-not-track-overridden-cursor.patch`, `display-Keep-track-of-pointer-window.patch`). New patches must apply on top of all 37.

## Coding style and tests

- `doc/coding-style.md`: GNU flavour of the GNOME C style; `stdint.h` types instead of GLib ones except `gboolean`; about 80 columns; `g_autofree`/`g_autoptr` encouraged; declarations at the top of blocks; flags or enums instead of boolean arguments. `check-style.py` checks changed code with `tools/uncrustify.cfg`. `doc/git-conventions.md` covers commit messages (`area: Summary`).
- Tests are Meson tests in `src/tests/meson.build`, run with the `default` test setup, which wraps them in Mutter's D-Bus and headless backend runner. `native-screen-cast` exercises monitor streams with `mutter-screen-cast-client`.
