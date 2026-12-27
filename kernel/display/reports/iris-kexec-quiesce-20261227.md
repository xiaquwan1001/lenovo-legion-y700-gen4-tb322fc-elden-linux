# iris kexec 暖启 quiesce 补丁落地（主机侧：补丁入库 + 构建 + QEMU 对照）

日期：2026-12-27（CST）｜任务 `t-20261226-3e960c`｜状态：**补丁已入库并编译/QEMU PASS；未上机（真机窗口另批）**

## 0. 数字结论

| 项 | 值 |
|---|---|
| 基线树 | `kernel/cache/wt/lts-74` @ `573185765`（分支 `iris-kexec-quiesce-20261227`，HEAD `881681a1e`） |
| 补丁 | 4 枚：`kernel/display/patches/local/iris-kexec-quiesce-20261227/0001..0004`（上游 v4 1/3+2/3+3/3 + 本仓 `.shutdown`） |
| 改动面 | `iris_vpu_common.c` / `iris_hfi_common.{c,h}` / `iris_probe.c` / `iris_vpu_common.h`（前 3 枚）+ `iris_core.c` / `iris_probe.c`（第 4 枚） |
| 构建 | `build-kernel.sh Image.gz modules` rc=0；符号守卫 OK；iris 相关 warning/error 0 |
| `Image.gz` | 21 492 523 B，sha256 `bf088b712d6514b917226d6586411fc03b943f9caa45192582e7c11cb89f864b`（`Image` sha256 `b745bc35…c68f70f`） |
| `qcom-iris.ko` | 269 576 B，sha256 `d2b26643385d1a073143c11993d4e194fd31f3a1ef6dc72bbfa02cae395534b0`；`nm` 见 `iris_shutdown`（t）+ `iris_core_deinit`（T）+ `iris_hfi_isr_handler`（T），旧符号 `iris_hfi_isr` 已删 |
| QEMU 全链 | `device/scripts/qemu-full-chain-smoke.sh` **PASS 4/4**（12 s）：J1 `Linux version` / J2 EFI-stub / J3 `/init` / J4 ramfb fbcon |
| 未做 | **未上机**、未验证真机 VPU/TZ/PAS 行为与暖启新核 external abort（真机窗口另批） |

## 1. 补丁内容

1. **0001**（上游 v4 1/3）`iris_vpu_power_off()` 的 `disable_irq(core->irq)` → `disable_irq_nosync(core->irq)`：调用者持 `core->lock`，threaded handler 也要该锁，`disable_irq` 等 handler 完成 = 死锁（方案 §0/§2 P1）。
2. **0002**（上游 v4 2/3）`devm_request_threaded_irq(..., NULL, iris_hfi_isr_handler, IRQF_TRIGGER_HIGH|IRQF_NO_AUTOEN|IRQF_ONESHOT, ...)`；删 hard handler `iris_hfi_isr()`；新增 `iris_vpu_mask_watchdog_interrupt()` 在 watchdog 中断时 mask 寄存器；power-off 恒只 disable 一次，消除 disable 深度失衡。
3. **0003**（上游 v4 3/3）threaded handler 拿 `core->lock` 后检查 `irqd_irq_disabled(irq_get_irq_data(irq))`，已 disabled（VPU 已下电）则直接 `IRQ_HANDLED`，不读寄存器。
4. **0004**（本仓 fork-local）`qcom_iris_driver.shutdown = iris_shutdown`：`cancel_delayed_work_sync(sys_error_handler)` + `iris_core_deinit(core)` + `dev_info("iris quiesced for shutdown")`；`iris_core_deinit()` 不再吞 `iris_fw_unload()` 返回值，失败打 `dev_err("failed to shutdown PAS: %d")`。在 `device_shutdown()` 逆序链里 iris 晚于 `qcom_scm` 注册 ⇒ iris 的 `.shutdown` 先跑，`qcom_pas_shutdown` 的 `ops_ptr` 期望有效（需上机实证，方案 §4 #4）。

## 2. 复现/验收命令与读数

```bash
# 树内 4 枚提交已导出到补丁目录（git format-patch -4）
KDIR=$PWD/kernel/cache/wt/lts-74 JOBS=28 kernel/build/scripts/build-kernel.sh Image.gz modules
# rc=0; symbol guard OK; qcom-iris.ko 重新链接

bash device/scripts/qemu-full-chain-smoke.sh --keep \
  kernel/cache/wt/lts-74/arch/arm64/boot/Image device/out/initramfs-slim.cpio.gz
# == FULL-CHAIN PASS (4/4)，用时 12 s
```

证据：
- `kernel/display/reports/artifacts/iris-kexec-quiesce-20261227/qemu-full-chain-serial.log`
- `.../qemu-full-chain-run.log`
- `.../build-and-symbols.txt`

## 3. QEMU 能判 / 不能判

- **已判**：四枚补丁在 7.4-rc6 基线树干净应用；`Image.gz` + 1520 模块构建 0 warning/0 error；符号守卫 OK；QEMU AAVMF→GRUB→EFI-stub→内核→`/init` 全链 PASS；`qcom-iris.ko` 已含 `iris_shutdown` 且 hard handler 符号移除。
- **不能判（需上机）**：QEMU virt 无 `qcom_iris` 设备、无 SCM/PAS/TZ/VPU ⇒ `.shutdown` 回调不会在 QEMU 被调用；`qcom_pas_shutdown` 是否被 TZ 接受、新核 `memset(video@9c300000)` 是否不再 external abort、`rmmod qcom_iris` 是否不再 D 态，均**未验证**，不得写成已修复。

## 4. 真机窗口（另批）要做的判据（不改方案，摘录）

- P1 旧核退出：旧核已 load/open `/dev/video*`，`kexec-boot.sh` 无 `rmmod`/无 blacklist 完成；旧核 dmesg 出现 `iris quiesced for shutdown` 且无 `failed to shutdown PAS`、无 `synchronous external abort`；`__synchronize_irq` D 态不再出现。
- P2 新核暖启：`modprobe qcom_iris` rc=0、显式 `open /dev/video*` rc=0、存活 ≥30 s、`/var/crash` 无新增、无 external abort。
- P3 不回归 rmmod：`rmmod qcom_iris` rc=0 且不卡 D。
- P4 轮次与阴性对照：连续 ≥10（建议 20）轮；N1 同树去掉 0004 必须复现 run9 abort；N2 保留原 `disable_irq` 必须挂 D；N3/N4 必须 PASS（详见 `forensic/reports/kexec-quiesce-plan-20261224.md` §3.2/§3.3）。
- 真机前按硬规则先查 `device/scripts/device-ctl who`、active 槽、部署整套 `/lib/modules/<UTS>`（若换 UTS），禁止无备份写盘。

## 5. 未证实项（继承方案 §4，不得外推）

- 「PAS shutdown 单独足够 / VPU 下电才是关键」未隔离；TZ/XPU 保护层级未定位；`.shutdown` 与 `qcom_scm_shutdown` 相对次序为代码推演未上机；`.shutdown` 语境下 runtime PM/genpd/icc/opp 可用性未实证。
