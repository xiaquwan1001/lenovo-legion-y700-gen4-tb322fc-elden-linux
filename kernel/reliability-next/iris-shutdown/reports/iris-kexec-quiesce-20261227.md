# iris kexec 暖启 quiesce 补丁落地（补丁入库 + QEMU 对照 + 真机 10/10 验证）

日期：2026-12-27（CST）｜任务 `t-20261226-3e960c`｜状态：**已上机验证（独立轮 10/10 PASS、阴性对照复现 external abort、rmmod 不卡 D）；生产 `boot_b` 未写**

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
| 真机测试内核 | 测试分支 `iris-quiesce-test-20261227` = 4 枚 iris 补丁 + 既有 ITS claim 草稿 `688cf9119`（测试载具，不属于补丁系列），HEAD `32c031c10`，UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g32c031c10b69`；`Image` sha `a519b167…b68e1f`，boot 镜像 sha `535aad34…f35650` |
| 真机阳性 | **10/10 独立轮 PASS**：每轮旧核（冷启 patched、iris 已加载且 `/dev/video17` 显式 open rc=0）→ `kexec-boot.sh` 暖启同 Image → 新核 `modprobe qcom_iris` rc=0、显式 open rc=0、存活 5 s；10 份 probe dmesg 中 `synchronous external abort` = **0** |
| 真机阴性对照 | 旧核 = 生产 `g0c176e8fd5eb`（无 `.shutdown`）→ 暖启 patched 目标核：`modprobe_rc=0` 后 `open_start` 立即 `Internal error: synchronous external abort 0x96000010`，栈 `lr iris_fw_load+0x15c/0x4e8 [qcom_iris]`、`Comm: v4l_id`（kdump 落盘） |
| 真机 P3 rmmod | patched 核上 `rmmod qcom_iris` rc=0 用时 0 s，`/proc/modules` 无 qcom_iris、driver=none；重 `modprobe` + open `/dev/video17` rc=0 |
| 真机串口探针 | 串口日志每轮出现 `qcom-iris aa00000.video-codec: iris quiesced for shutdown`（共 10+ 行；见 `device-test/serial-shutdown-lines.txt`） |
| 清理 | 设备已回生产 `g0c176e8fd5eb`（active=b，`phoc=1`，`qcom_iris` 加载）；临时 probe service/script、`/var/tmp/iris-*`、`/var/tmp/kexec-*`、新 UTS modules、阴性轮 `/var/crash` 三件已清（证据已拷回本报告 artifacts）；旧 run9 `/var/crash` 三件保留；`boot_b` 未写 |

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
- **QEMU 不能判（已在 §4 用真机验证）**：QEMU virt 无 `qcom_iris` 设备、无 SCM/PAS/TZ/VPU ⇒ `.shutdown` 回调不会在 QEMU 被调用；`qcom_pas_shutdown` 是否被 TZ 接受、新核 `memset(video@9c300000)` 是否不再 external abort、`rmmod qcom_iris` 是否不再 D 态，QEMU 判不了。

## 4. 真机验证结果（2026-12-27）

### 4.1 方法与读数

- 测试载具：`lts-74` 分支 `iris-quiesce-test-20261227`（4 枚 iris 补丁 + 既有 ITS claim 测试草稿 `688cf9119`；仅测试用，不入补丁系列），UTS `…g32c031c10b69`；测试 boot 镜像 `device/out/test-iris-quiesce-20261227/boot-iris-quiesce-test.img`（sha `535aad34…f35650`）。
- 每轮流程（10 轮独立轮，均由宿主脚本驱动）：`fastboot boot` 零写盘冷启 patched 旧核 → 确认 `qcom_iris` loaded/driver=qcom-iris 且显式 open `/dev/video17` rc=0 → 停 GUI/容器服务、`phoc=0` → `kernel/power/scripts/kexec-boot.sh` 暖启同 Image（cmdline 追加 `iris_kexec_probe=1`）→ 新核 probe（`Before=systemd-udev-trigger`）：`before iris_loaded=0 driver=none`、`modprobe qcom_iris` rc=0、open `/dev/video17` rc=0、存活 5 s → `reboot -f` 回生产 `boot_b`。
- 读数：**10/10 PASS**；每轮 probe 日志均 `modprobe_rc=0`、`open_rc=0`、`survived_5s`，10 份新核 dmesg 中 `synchronous external abort` = **0**；宿主串口日志每轮可见 `qcom-iris aa00000.video-codec: iris quiesced for shutdown`。
- 阴性对照（2026-12-27）：旧核跑生产 `g0c176e8fd5eb`（**无 `.shutdown`**），iris 已加载且 `/dev/video17` open rc=0 → `kexec-boot.sh` 暖启同一 patched 目标核 → `modprobe qcom_iris` rc=0 后 6 ms 即触发 `Internal error: synchronous external abort: 0000000096000010 [#1]`，`Comm: v4l_id`、`lr : iris_fw_load+0x15c/0x4e8 [qcom_iris]`；kdump 产出 `dmesg-kdump-19700111T202158Z.txt`（已拷入 `device-test/negative-dmesg-kdump-19700111T202158Z.txt`）。与阳性对照构成因果：只有带 `.shutdown` 的旧核退出链能让新核 open iris 不再 abort。
- P3 rmmod：patched 核上 `rmmod qcom_iris` **rc=0、elapsed_s=0**，`/proc/modules` 0、driver=none；重 `modprobe qcom_iris` rc=0、open `/dev/video17` rc=0 ⇒ IRQ 同步修复（0001–0003）未再出现 `__synchronize_irq` D 态。
- 设备清理：回生产 `g0c176e8fd5eb`（`active=b`、`phoc=1`、`qcom_iris` 加载、`/var/crash` 恢复仅剩旧 run9 三件、`/var/tmp` 无 iris/kexec 残留）；未写 `boot_b`/GPT/分区。

### 4.2 残留（如实，未归因）

- 附加的「warm→warm→warm 连续串联 kexec」（由 probe service 在早启动阶段自行 `kexec -e` 再入同 Image）在 4 次尝试中都在第 2 个 warm 过渡后落回生产核、第 3 次无 probe 日志；独立冷→暖 10/10 通过，该串联失败未进一步定位（测试核另含 ITS claim 草稿，可能与之相关，不阻塞本轮验收，但不得当作已排除）。
- 被保护层级（TZ/XPU vs PAS/IOMMU 所有权）、`.shutdown` 与 `qcom_scm_shutdown` 设备侧实际次序、`.shutdown` 语境 runtime PM/genpd/ic 可用性仍为未证实/未单独测量（本轮只证明端到端行为）。

## 5. 未证实项（继承方案 §4，不得外推）

- 「PAS shutdown 单独足够 / VPU 下电才是关键」未隔离；TZ/XPU 保护层级未定位；`.shutdown` 与 `qcom_scm_shutdown` 相对次序为代码推演未单独测量；`.shutdown` 语境下 runtime PM/genpd/icc/opp 可用性未单独测量。本轮端到端行为已由 §4 阳性/阴性对照验证。
