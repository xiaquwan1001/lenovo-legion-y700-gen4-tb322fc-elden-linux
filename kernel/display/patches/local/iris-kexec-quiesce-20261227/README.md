# iris kexec quiesce 补丁系列（2026-12-27）

基线树：`kernel/cache/wt/lts-74` @ `573185765`（UTS 7.4.0-rc6 血统）。
验证分支：`iris-kexec-quiesce-20261227`（4 枚提交，HEAD `881681a1e`）。

| 文件 | 来源 | 作用 |
|---|---|---|
| 0001 | 上游 v4 1/3 `20261203-fix-disable-irq-safely-v4-1-2774a9e036b2@oss.qualcomm.com` | power-off 的 `disable_irq()` 改 `disable_irq_nosync()`，消除持 `core->lock` 等 threaded handler 的死锁 |
| 0002 | 上游 v4 2/3 `...v4-2...` | 改用 `IRQF_ONESHOT` + 去掉 hard IRQ handler，watchdog 中断在掩码寄存器里 mask；power-off 恒 `disable_irq_nosync` |
| 0003 | 上游 v4 3/3 `...v4-3...` | threaded handler 拿锁后若 IRQ 已 disabled（VPU 已下电）直接返回，不碰寄存器 |
| 0004 | 本仓 fork-local | 给 `qcom_iris_driver` 加 `.shutdown = iris_shutdown`（`cancel_delayed_work_sync` + `iris_core_deinit`），并记录 `iris_fw_unload()` 失败返回码 |

上游系列页：https://patchew.org/linux/20261203-fix-disable-irq-safely-v4-0-2774a9e036b2@oss.qualcomm.com/
方案来源：`forensic/reports/kexec-quiesce-plan-20261224.md`；报告：`kernel/reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md`。
