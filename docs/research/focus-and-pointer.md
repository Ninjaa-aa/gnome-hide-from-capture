# Other ways a hidden window can show itself during a share

Leaving a window out of the frames is not enough if viewers can still infer it. Checked against Mutter 50.1 source, 15 December 2026.

## Mouse pointer

The monitor stream decides whether the pointer belongs in the stream only from its position on the monitor (`is_cursor_in_stream()`, see [mutter-50-internals.md](mutter-50-internals.md)). Over a hidden window, viewers would see the pointer over seemingly empty content, and its shape changes (for example a text cursor over the hidden window's input field). MR 5466 does not address this.

Option used by this project: when the pointer is over a capture-excluded window, treat it as not in the stream. In `EMBEDDED` mode it is not painted; in `METADATA` mode the metadata is unset, which is what Mutter already does when the pointer leaves the monitor. Viewers see the pointer disappear at the edge of the hidden window and reappear when it leaves. That is less telling than a pointer moving over nothing, but it is not invisible. Freezing the pointer at its last visible position was considered and rejected: it would show a pointer that does not move while the presenter is clearly working.

## Keyboard focus

When the presenter clicks into the hidden window to type, two things change for the window being presented:

1. It is told it is no longer the active window. For Wayland clients Mutter sends this as the `xdg_toplevel` `activated` state, taken from `meta_window_appears_focused()` (`src/wayland/meta-wayland-xdg-shell.c`). Apps then draw an inactive title bar, and some change other UI.
2. It loses keyboard focus (`wl_keyboard.leave`). Apps hide the text caret and stop showing focus rings.

Fullscreen slides have no title bar, so item 1 is often invisible there; item 2 matters only if a caret or focus ring was visible.

Options:

| Option | Effect | Cost and risk |
|---|---|---|
| Keyboard shortcuts only | The hidden window never takes focus. Shortcuts trigger actions; answers appear without typing. | No Mutter change. Typed questions are not possible. |
| Keep the presented window "activated" | Mutter keeps reporting the previous window as active while a hidden window has focus. The title bar stays active. The caret still disappears. | Small Mutter change in focus handling; touches a sensitive area (focus is used by many parts of GNOME). |
| Do not send keyboard leave | Keys go to the hidden window while the previous window believes it still has focus. Caret keeps blinking. | Breaks the meaning of Wayland keyboard focus; apps may misbehave. Rejected. |
| Accept it | Typing changes focus visibly. | None. |
