# #952 kexec 暖启 iris external abort 根因=旧核 iris/PAS 会话未 quiesce；rmmod 或旧核启动禁 iris 后暖启正常

# kexec 暖启 iris external abort 根因：旧核 iris/PAS 会话未 quiesce

**现象（2026-12-22，Y700 / SM8750 / lts-74）**：patched 核（ITS claim `g688cf9119`）kexec 暖启到用户态 ~9 s 后，
`modprobe qcom_iris` 或 udev `aa00000.video-codec` add uevent 拉起首个 `/dev/video*` open（`v4l_id`）时 panic：
`Internal error: synchronous external abort 0x96000010`，栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`，
fault 在 `iris_load_fw_to_memory()` 首次 `memset(memremap(video@9c300000, 8 MiB), 0, 8 MiB)`；冷启同模块/固件正常。

**根因（已证实）**：旧核冷启已让 `iris_fw_load()` 跑过 `qcom_pas_auth_and_reset(9)` + `qcom_scm_mem_protect_video_var(...)`；
kexec 退出链 `kernel_restart_prepare() → device_shutdown()` 只调驱动的 `.shutdown`，而 `qcom_iris` 只有 `.remove`
（`iris_probe.c:463`），没有 `.shutdown`/kexec quiesce ⇒ 旧核 iris/PAS 会话与 `video_mem` 保护残留，
暖启新核 CPU 首次写 `video@9c300000` 被总线拒绝。

**对照实测（2026-12-22 run10a/run11b，commit 6213d63932）**：
- a) 旧核 kexec 前 `rmmod qcom_iris` rc=0（driver=none）→ 暖启 `modprobe qcom_iris` rc=0，`survived_5s uptime=15.13 iris_loaded=1`，无 abort（`run10a-irisprobe.log`）。
- b) 旧核启动 `blacklist qcom_iris`（`NO_IRIS_MODULE`/`DRIVER_NONE`，从未碰 `video_mem`）→ 暖启 `modprobe qcom_iris` rc=0 + 显式 `open /dev/video17` rc=0 @10.48 s，`survived_5s uptime=15.49`，无新 `/var/crash` 条目（`run11b-irisprobe.log`）。
- 阴性对照 run9（旧核 iris 会话未清）：同 patched 核 + 同 probe，`modprobe` 后 11 ms abort（`run9-dmesg-kdump.txt`）。

**操作判据 / 修复方向**
- 暖启取证前若旧核加载过 iris，必须先 `rmmod qcom_iris`（或旧核启动 `blacklist qcom_iris`）；否则 `modprobe qcom_iris`/open 必触发 external abort。
- 真正修复：给 `iris` 平台驱动加 `.shutdown`（执行 `iris_core_deinit → qcom_pas_shutdown`，注意绕过 `disable_irq→__synchronize_irq` 可能卡 D 态的路径）或接入 kexec/reboot 退出链。
- 未证实：被拒层级（TZ/XPU 保护 vs PAS/IOMMU 所有权）未定位；一次旧核 `rmmod` 卡 `disable_irq→__synchronize_irq` D 态（sysrq-b 恢复）。
- 证据：`forensic/reports/kexec-warm-boot-panic-test-20261222.md` §7、§8.5；`device/reports/artifacts/kexec-warm-test-20261222/{run9-dmesg-kdump.txt,run10a-*,run11b-*,run11-irisprobe.sh}`。
