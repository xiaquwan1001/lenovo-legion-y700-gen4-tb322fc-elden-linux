A single global layout transaction couples outputs: a pending configure on one output keeps the transaction open for all and the timeout aborts the others too.

Give each `PhocOutput` its own `PhocLayoutTransaction` and let `PhocLayerSurface` join/ack the transaction of the output it is on.

Prep change for #438 (output transform transition animation); the freeze/transition patches will follow on top.

Build-tested with embedded wlroots 0.20.2 on aarch64 (release, gles2, no tests/Xwayland).

On-device (single DSI output): 11 lock-screen rotations → 0 `Timeout (3000ms)`, 0 assertions, 0 critical in `journalctl -b _COMM=phoc`. With a terminal and the OSK open, 3 of 11 rotations still log `Timeout (3000ms) expired with 1 configures pending`: Stevia acked the second configure but did not commit the surface afterwards to apply the serial. Reproduces on stock phoc 0.59.0-1; separate from this change. A local Stevia build committing after the ack had no timeouts or assertions in two runs (6/6 traced second configures acked and committed). Multi-output and hotplug not verified on hardware.

Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>

Assisted-by: pi coding agent (LLM)
