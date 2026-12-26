A single global layout transaction couples unrelated outputs: a configure pending on one output keeps the transaction open for all of them and the timeout aborts the others too.

Give each `PhocOutput` its own `PhocLayoutTransaction` and let `PhocLayerSurface` join/ack the transaction of the output it is on.

This is a prep series for #438 (output transform transition animation); the freeze/transition patches will follow on top.

Build-tested with embedded wlroots 0.20.2 on aarch64 (`-Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled`).

On-device (single DSI output, main 01b6fde7 + this commit): 11 lock-screen rotations → 0 `Timeout (3000ms)`, 0 assertions, 0 critical in `journalctl -b _COMM=phoc`. With a terminal and the on-screen keyboard open, 3 of 11 rotations still log `Timeout (3000ms) expired with 1 configures pending` (mapped layer surface not acking a second configure); same with the split-out behaviour patch, cause not identified yet. Multi-output and output hotplug not verified on hardware.

Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>

Assisted-by: pi coding agent (LLM)
