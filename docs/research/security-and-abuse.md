# Security and abuse

Written 15 December 2026. This feeds `SECURITY.md` at the top of the repository.

## Assets and actors

- The **user** wants their own helper window out of their own screen shares.
- **Viewers** of a share expect to see the user's screen.
- **Local applications** run as the same user. Under Wayland they cannot read other windows or the screen without going through the compositor and the portal.
- **GNOME Shell extensions** run inside the compositor with full access.

## Threats and how the design answers them

| Threat | Answer |
|---|---|
| A malicious app hides itself from screenshots or recordings the user relies on, for example evidence of what it showed | MR 5466 has no application-facing protocol and no X11 property, so an app cannot request exclusion. Only the compositor and GNOME Shell code can set it. This project keeps that: no new Wayland protocol, no D-Bus method for apps. |
| An app adds itself to the extension's list of hidden apps | The list lives in a GSettings key, which any process running as the user can write (dconf). This is the same trust boundary as other user settings. Mitigation: each window the extension hides or shows again is written to the journal, so the user can always check what is hidden. An on-screen indicator was considered and rejected, because leaving it out of the share would leave a visible gap in the shared top bar. |
| The hidden content leaks into a share anyway | Mutter's tests check pixels of capture paints with an excluded window, including with an opaque window behind it, and the screen-cast tests run for monitor and virtual streams. The end-to-end test records a monitor through PipeWire with shared memory and checks the pixels. Not covered by automated tests: DMA-BUF streams, which need a GPU; they are checked by hand with a real meeting app. |
| A bug in the patched compositor crashes the session | Stock packages are saved before installing; rollback works from a text console and is tested with a dry run first. |
| Held packages miss Ubuntu security updates | The README tells users that held Mutter packages do not update, how to check with `apt list --upgradable`, and how to rebuild against the new version. |
| Using the feature to deceive in interviews, exams, proctored tests or assessments | Out of scope. The project is for presentations and work walkthroughs, states so in the README, and adds no features aimed at those settings. |

## Defaults

- Empty list by default: installing the patch changes nothing until the user lists an app.
- No remote control: nothing in this project listens on the network.
