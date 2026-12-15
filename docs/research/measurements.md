# Measurements

Development laptop: AMD Radeon 680M (integrated, `amdgpu`), 16 threads, 13 GB RAM, 3072×1920 internal display, GNOME 50.1 Wayland. Measured 15 December 2026 with stock Mutter.

Method: a small window with a moving test pattern kept the screen changing. GPU busy was sampled from `/sys/class/drm/card1/device/gpu_busy_percent` every 0.25 s, and gnome-shell CPU from `/proc/<pid>/stat`, over 15 s and then 10 s phases. The share used the ScreenCast portal with shared-memory buffers. In that mode Mutter repaints the whole screen for every frame and copies it to the CPU, which is more work than the extra paint the patch adds for DMA-BUF consumers.

| Phase | gnome-shell CPU | GPU busy (average) | Frames received |
|---|---|---|---|
| No share | about 12% | 2 to 7% | n/a |
| Full-resolution share, fresh paint every frame (shared memory) | about 22 to 23% | 1 to 17% (two runs) | about 40 per second |

A DMA-BUF share (the copy path meeting apps normally use) could not be negotiated with the test pipeline ("No supported formats found"), so the stock cost of that path is not measured here. The patched build is measured again in real use.
