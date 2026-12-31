# B2-F — Iris shutdown before kexec (offline RFC, 2026-12-31)

**1 local draft, 1 file, +12 lines. 0/3 IRQ fixes present on the target.**
[The draft](0001-media-qcom-iris-deinit-on-shutdown.patch) is for review only.
It applies without prerequisites but is **not safe to use on that basis**.
IRQ ordering, lifecycle races and authorship remain open. No build, QEMU run,
device test or submission for this version.

## Scope and provenance

- Target: `f69035c81d74357401522b7e4275fa6d7f482a85`. Compared the Iris
  subtree with daily `69c52fc0380212b626d5ee5d3fe4b1ee96a75790` (12 files,
  +339/-42). No differences in `iris_probe.c`, `iris_core.c`,
  `iris_hfi_common.c` or `iris_vpu_common.c`. The daily response paths do
  differ. This is **not** the daily decoder series; see the
  [vk216 review](../../../upstream/reports/vk216-downstream-review-20261231.md).
  Duplicate check limited to those snapshots, the [archived v4 series and
  message IDs](../../patches/local/iris-kexec-quiesce-20261227/README.md),
  the [earlier investigation](../../../../forensic/reports/kexec-quiesce-plan-20261224.md)
  and the report below. No live list, newer revision or maintainer-tree check.
- The three v4 exports below each name **Vishnu Reddy** as author and
  signatory. The IDs are local export prefixes, not upstream commit claims.
  No external diff, review, test or signature was imported into this RFC.
- [Local 0004](../../patches/local/iris-kexec-quiesce-20261227/0004-media-qcom-iris-add-.shutdown-to-quiesce-PAS-VPU-bef.patch)
  (`881681a1e2b1`) has `From: x <x@x>` and no sign-off. The object was not
  resolvable in the target checkout; provenance here is the tracked export.
  Confirm the real author, their contribution and DCO certification for the
  revised change before any submission. No author identity or trailers inferred.
- Kept only the platform callback and core teardown. Dropped the unconditional
  success log and the separate change to PAS error logging in **all** deinit
  callers. Replaced cancellation with permanent work disable for this terminal
  path. No change to remove, normal recovery or the IRQ implementation.

## Why the prerequisites matter

Normal non-preserving kexec calls `kernel_restart_prepare()` and then, via
`device_shutdown()` and `platform_shutdown()`, the driver's shutdown hook,
not remove. The target has no hook. The next kernel clears the mapped firmware
region during `iris_open()` → `iris_core_init()` → `iris_fw_load()`, not
at platform probe. This is not a crash-kexec or preserve-context fix. The hook
also runs for normal reboot, halt and power-off.

| Archived dependency | Target evidence and required property |
| --- | --- |
| [1/3](../../patches/local/iris-kexec-quiesce-20261227/0001-Revert-media-qcom-iris-use-disable_irq-during-power-.patch) `35e25f1a2fba` | `iris_core.c:20–30` holds `core->lock` through power-off. `iris_vpu_common.c:243` waits in `disable_irq()` for a thread which takes that lock (`iris_hfi_common.c:107`). Avoid that wait under the mutex. |
| [2/3](../../patches/local/iris-kexec-quiesce-20261227/0002-media-qcom-iris-Fix-IRQ-disable-depth-imbalance-on-w.patch) `dea27d9963d8` | `iris_probe.c:314–317` still installs a hard handler without `IRQF_ONESHOT`. Manual disable plus stale watchdog status can leave two disables and only one power-on enable. Use the balanced power transition and watchdog masking before relying on disabled state. |
| [3/3](../../patches/local/iris-kexec-quiesce-20261227/0003-media-qcom-iris-Skip-register-access-in-IRQ-handler-.patch) `d9fbe7cad1f5` | No disabled-state check before `iris_vpu_clear_interrupt()`. With just non-waiting disable, a queued thread can acquire the lock after power-off and touch registers. Check under that lock. |

Require the three properties together or a reviewed equivalent, not just
1/3. None of this establishes that the IRQ thread has finished processing a
response. Do not call `synchronize_irq()` under `core->lock`.

## Remaining review gates

1. **Recovery and in-flight responses.** Both HFI generations schedule
   `sys_error_handler` after dropping the mutex (`iris_hfi_gen1_response.c:235`,
   `iris_hfi_gen2_response.c:290`). The worker deinitializes **then initializes**
   the core (`iris_probe.c:268–275`). A late error can therefore restart it
   after `cancel_delayed_work_sync()` returns. `disable_delayed_work_sync()`
   drains the worker outside `core->lock` and keeps new queues disabled
   (`kernel/workqueue.c:4770–4792,4952–4957`). Wait for recovery before
   teardown: initialization itself can wait for an IRQ completion.
2. **Not a complete barrier.** Even with v4, a thread past the register check
   drops the mutex before dispatch. For example, a Gen2 watchdog response
   can still set `IRIS_CORE_ERROR` after deinit wrote `IRIS_CORE_DEINIT`
   (`iris_hfi_gen2_response.c:1014–1023`). Disabling work does not prevent
   this write. Queue reads check state under the mutex, but dispatch is not
   covered. `iris_open()` can also initiate a new core start. Before testing,
   establish exclusion of new users and a drain point for outstanding responses
   before state/queue teardown, outside locks needed by the thread. Account for
   runtime resume enabling the IRQ again. Simply adding a second IRQ disable
   would change disable depth; waiting after freeing queues is too late.
3. **PM and PAS.** `drivers/base/core.c:4929–4940` removes the device from the
   list, locks parent/device and uses `pm_runtime_get_noresume()` plus a
   barrier, not a forced resume. `iris_core_deinit()` takes its own resume
   reference before locking, puts it after unlocking only on success, and
   attempts PAS shutdown for non-DEINIT even if resume fails. In that case it
   skips VPU power-off but still tears down queues and records DEINIT. It
   ignores PAS failure. Verify suspended/error states, supplier availability
   (genpd, OPP, ICC) and actual device ordering: `qcom_scm_shutdown()`
   unregisters PAS ops; `qcom_pas_shutdown()` then returns `-ENODEV` without
   a provider. Driver initcall order alone does not prove device order.
4. **Re-entry.** In stable DEINIT the body is skipped, not the PM attempt.
   Work disable depth increments on each call. This relies on one terminal
   callback per listed device, not general idempotence, recovery after a
   failed shutdown or a guarantee that PAS stopped. A late state change would
   invalidate the DEINIT guard. Repeated boots are a separate test.

## Checks and evidence limits

Used isolated copies of target files from `git archive`, not checkout HEAD.
Individual reverse checks for v4 failed on the target, consistent with the
source findings above. Forward `git apply --check` **and actual application**
passed sequentially for 1/3 → 2/3 → 3/3 (`iris_hfi_common.h` offset +1),
then `git diff --check` passed. The original 0004 also applied on that stack;
it was removed from the temporary copy before checking its replacement.

| Local RFC input | `git apply --check` → `git apply` → `git diff --check` |
| --- | --- |
| Clean target | All exit 0; +12 in `iris_probe.c` only. Text control, not a deployment path. |
| Clean target plus v4 1–3 | All exit 0; offset +1, same +12 and stable patch ID `cd80d8e45962f7043bf732985029535ffe08aa0b`. |

Target `scripts/checkpatch.pl` with its three data files and
`--no-tree --strict --no-signoff`: 0 errors, 0 warnings, 0 checks (21 lines).
With sign-off checking enabled: **exit 1, missing Signed-off-by**.
[Message style checker](../../../upstream/scripts/msg-style-check.py): GREEN,
exit 0. Neither style check certifies authorship or safety.

[Historical test report](../../../reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md):
**10/10 independent cold → one warm** runs on `32c031c10b69` (7.4-rc6,
v4 trio + original 0004 + ITS test change). Open succeeded and the new kernel
survived five seconds. The [negative trace](../../reports/artifacts/iris-kexec-quiesce-20261227/device-test/negative-dmesg-kdump-19700111T202158Z.txt#L894-L916)
used a different outgoing production kernel `0c176e8fd5eb` and the same
patched destination: external abort, `v4l_id`, LR in `iris_fw_load`.
Not a one-variable comparison. Four chained attempts lacked the third probe;
cause unresolved. No isolated PAS vs VPU result, proof of protection layer,
continuous-warm pass, or test of this revised callback. After review, compare
matched outgoing builds with and without the hook on the same IRQ base,
including recovery, active and suspended cases, and track chained runs separately.
