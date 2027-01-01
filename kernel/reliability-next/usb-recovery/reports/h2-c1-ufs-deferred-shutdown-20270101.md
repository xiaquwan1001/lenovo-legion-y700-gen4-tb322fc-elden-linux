# H2-C1 A4.3：不跳过 UFS 存储关机——commit 后补调 shutdown 的主机/QEMU 验证（2027-01-01）

**数字结论：主机 QEMU 5/5 PASS（restart 2/2、command、poweroff、no-time），新增真机 0 次、部署 0 次、设备写入 0 次。** 在 0001 变体上叠加[0002 补丁](../../../usb/patches/h2-ufs-late/0002-h2-ufs-late-replay-deferred-shutdown.patch)：`kernel_restart()` 路径中把 `ufs_device_wlun`/`virtio` 设备记入延迟表，`h2_late_commit()` 之后、`machine_restart()` 之前**补调**原有 `pm_runtime_get_noresume`/`pm_runtime_barrier`/`shutdown_pre`/bus 或 driver `shutdown`，不再永久跳过；非 restart 路径（poweroff/halt/kexec）不置位、不延迟。H2-C1 严格根因仍未证实，A4.C/A4.F/timeout1 仍未放行。

## 改动与边界

- 新变体 UTS `7.4.0-rc7-h2-c1-ufs2+`，构建于 `device/out/h2-ufs-late-v2-k`（未入库）；未压缩 Image SHA-256 `0d62a2a8761a03c460975f0c9856c467be5e9b45734670e451359f43a6d8a547`，`h2_blk_late.ko` SHA-256 `fea26487f9188a5df1e7ee0d7acaa6e257453e0523d44de5832797aecb7f9288`、vermagic `7.4.0-rc7-h2-c1-ufs2+ SMP preempt mod_unload aarch64`。输入摘要见 [inputs.sha256](artifacts/h2-c1-a43-deferred-shutdown-20270101/inputs.sha256)。
- `device_shutdown()` 在 `h2_defer_ufs_shutdown && h2_restart_path` 时对匹配设备 `get_device()` 后暂存（上限 64，超出则原路立即 shutdown），其余设备照常关机。`h2_restart_path` 只在 `kernel_restart()` 置位，`kernel_power_off`/`kernel_halt`/kexec 不经过该置位。`h2_deferred_shutdown_replay()` 按记录顺序逐个取 parent/dev 锁、执行原 shutdown 序列并释放引用，之后才进入 `machine_restart()`。
- 与 0001 相比，存储设备关机回调不再被跳过；但它们在重启序列中的**位置**移到最晚（原来的相对顺序保留），且 `pm_runtime_barrier` 也延到 commit 之后。这是为 late commit 付出的可观察顺序变化，不是等价重构；仍需真机逐轮审批与恢复演练才可评估。
- 只验证 QEMU virt 的 `virtio` 总线替身与原始 `h2_blk_late.ko`；未验证真实 `ufs_device_wlun`、UFS 硬件安全下电、其他 LUN/PM 竞态、掉电持久性或故障轮。不证明 `debug_locks=1`、链路或同轮 held→release 编排。

## QEMU 结果

命令（仓根）：

```sh
python3 -B forensic/scripts/h2-ufs-late-qemu.py \
  device/out/h2-ufs-late-v2-k/arch/arm64/boot/Image \
  device/out/h2-ufs-late-v2/mod/h2_blk_late.ko \
  device/out/h2-ufs-late-v2/qemu restart restart command poweroff no-time
```

结果 5/5 PASS（[qemu-result.txt](artifacts/h2-c1-a43-deferred-shutdown-20270101/qemu-result.txt)）：

| 例 | 结果 | 串口关键行（合并重复行后） |
|---|---|---|
| restart ×2 | PASS，`guest-reset`，独立 PL011 行与块帧一致 | LINE `<0>[ 2.780940][ T1] reboot: Restarting system` 后 `h2_deferred_shutdown_replay: count=2`（另一轮 2.970823 / count=2） |
| command | PASS，`guest-reset`，无 LINE | `Restarting system with command 'h2-test'` 后 `count=2` |
| poweroff | PASS，`guest-shutdown`，无 LINE | 未进入 `kernel_restart`，无 replay 行 |
| no-time | PASS，`guest-reset`，无 LINE | `h2_deferred_shutdown_replay: count=2` |

每个例子的 `run.json`、串口摘录在 [artifacts 目录](artifacts/h2-c1-a43-deferred-shutdown-20270101/)，完整 serial.log 与 `blk.raw` 留在不入库的 `device/out/h2-ufs-late-v2/qemu/`。`count=2` 证明两次 QEMU 的 virtio 设备被暂存并走到补调函数；`restart` 恰在 LINE 之后打印，`poweroff` 不出现该行。未单独测试 64 上限溢出分支与真实 UFS。

[后续 A4.5](h2-c1-ufs-pci-20270101.md) 换用 QEMU UFS-PCI，在同版 Image 上直接检查 WLUN 回调、内部返回值和控制器轨迹；这里的 virtio `count=2` 不作该项证据。

## 下一步（均未放行）

1. 真实 `ufs_device_wlun` 的延迟补调仍需真机逐轮放行、同机 GPT/专用块备份、独立恢复演练与人工救援窗口；本报告不构成 A4.C/A4.F/timeout1 授权。
2. 仍缺 UFS 专用健康编排（held→release 同轮、采样/trace、有效 cmdline、模块清理、生产读回）及独立恢复演练；A4.1 预检仍保持 VETO。
3. 不部署、不外发、不写生产镜像。
