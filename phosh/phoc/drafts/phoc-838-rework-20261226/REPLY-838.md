Thanks for the review.

- Indent/format churn: you're right, that was unintended. I dropped all unrelated formatting changes: the `handle_surface_commit()` brace change, the field alignment changes in `struct _PhocLayerSurface` and `struct _PhocLayoutTransaction`, and the `int64_t` type change in `layout-transaction.c`. The MR diff now only contains the per-output transaction changes.
- Scope: agreed, the MR should only make layout transactions per output. I moved the "do not wait for configures that never get acked" behavior change (unmapped/destroyed surfaces leaving the transaction, generation guard on abort) out into a separate MR that depends on !838.

The branch is rebased onto current main (01b6fde7, https://gitlab.gnome.org/World/Phosh/phoc/-/commit/01b6fde7da975d08d60f7e920c35ce6c69d3494a) and the single per-output commit is build-tested with embedded wlroots 0.20.2 on aarch64 as before.

On-device (single DSI output, phoc built from current main + this commit): 11 lock-screen rotations → 0 `Timeout (3000ms)`, 0 assertions, 0 critical in `journalctl -b _COMM=phoc`. With a terminal and the on-screen keyboard open, 3 of 11 rotations still log `Timeout (3000ms) expired with 1 configures pending` (a mapped layer surface not acking a second configure); it also reproduces with the split-out behaviour patch, and the trigger is not identified yet. Multi-output and output hotplug were not verified on hardware.

Assisted-by: pi coding agent (LLM)
