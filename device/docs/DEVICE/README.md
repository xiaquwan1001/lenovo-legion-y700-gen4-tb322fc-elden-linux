# DEVICE — 平板口径（设备 / 分区 / 槽位 / 双系统）

> 本页是设备主题的一页总入口（2026-12-25 重整后重写；旧版全文存
> `device/archive/2026-12-25-docs-older/DEVICE-README-20261221.md`，只作历史追溯）。
> 单一真源分工：踩坑判据看 `device/pitfalls/`；运行记录看 `device/reports/`；
> 原生 Android 侧看 `Android/docs/android-device-layout.md`；UEFI/引导链看 `uefi/`；
> 现行硬断言以仓根 `AGENTS.md` 为准。

## 设备与访问

- 机型：Lenovo Y700 四代（TB322FC / SM8750，UFS 4.x，16 G / 512 G 单元 = `HA2EXB0E`）。
- 现态判据：`device/scripts/device-ctl who`（Linux 侧只看 `ssh 192.168.7.1`；
  `adb` 非空 ≠ 本机在 Android，写操作前先确认归属）。
- [夜间无人值守边界：已验证的常规操作与高风险例外](../../reports/unattended-device-decision-20261231.md)
- [空窗调度：离线预约、隔离与批量收验（无实机执行入口）](../../reports/hw-scheduler-decision-20270102.md)
- 常用入口：`device/scripts/device-ctl`（who/ssh/put/get）、`device/scripts/lib-ssh.sh`、
  `device/scripts/device-lock.sh`、`device/scripts/trial.sh`。
- 服务/权限/端口等操作纪律见 `AGENTS.md` 与 `device/pitfalls/`。

## 分区 / 槽位（UFS LUN 布局）

- LUN0 / LUN4 是双 GPT 单元（写表前必须现 dump：`Android/scripts/linux-gpt-dump.sh`、
  `Android/scripts/gpt-dump.sh`；写表走 `device/scripts/linux-gpt-apply.sh` 或
  `device/scripts/slot-switch.sh`）。
- 现行设备布局（原厂 18 项双轨表：`super` / `userdata` / `linux17` / `boot_a|b` 等）与
  Denial 16 项 canonical 的差异、LUN/GUID/slot 规则见
  `Android/docs/android-device-layout.md`；canonical 表件在 `device/assets/gpt-denial-limbus64/`。
- 槽属性/active 切换：`device/scripts/slot-attr.py`、`device/scripts/gpt-slot-flip-active.py`、
  `device/scripts/gpt-slot-swap-guids.py`、`device/scripts/slot-switch.sh`。
- **`fastboot boot` 的 active 槽铁律（#194/#600，2026-12-26 内核线再确认）**：ABL 只把
  **active 槽** 的 dtbo 合并进内核 DT。现态双系统：
  - active=`a` = stock Android，`dtbo_a` 是原厂 Android overlay（23 MB，magic `D7B7AB1E`）
    ⇒ `fastboot boot <Linux 件>` 必卡 **Lenovo logo** 后回落 fastboot（不是内核/镜像问题）；
  - active=`b` = Linux，`dtbo_b` = 4 KiB 全 0 假件 ⇒ ABL 跳过 overlay，`fastboot boot` 安全。
  ⇒ 统一入口 `device-ctl fb-boot <img>` / `device/scripts/fb-boot.sh <img>`（内部 `fb_boot_guard`
  自动读 `current-slot` 并在 active=a 时拒绝）；要保 a 槽 Android 就 `slot-switch.sh b`；
  确需 a 槽试件则先用 `uefi/slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh` 清零 `dtbo_a`（代价 = Android a 槽不可起）
  再 `FB_ALLOW_ACTIVE_A=1`。现态行（`device-ctl who`）会直接打印 active 槽与风险。
- 禁止：跨容量档复用 GPT 二进制；未备份就写分区/GPT/槽；归档 `.img` 上跑原地改写工具。

## 引导链与双系统

- 日常 Linux：mainline 内核在 `boot_b`（构建/打包走 `kernel/build/scripts/build-kernel.sh`、
  `device/scripts/build-boot.sh`、`device/scripts/iterate.sh`）。
- 引导链：UEFI/GRUB 与 ABL/Android 的交互、双系统菜单见 `uefi/` 与
  `Android/reports/android-native-consolidated-20261225.md`。
- 启动与恢复手册：`device/docs/RUNBOOK-BRINGUP/`（`ZERO-TO-DESKTOP.md`、
  `LINUX-STATE-REPRO.md`、`GPT-MINIMAL-DESIGN.md`）。
- 取证通道：`forensic/scripts/forensic-channel.sh`、`kernel/power/scripts/kexec-boot.sh`、
  `kernel/power/scripts/make-kdump-initrd.sh`、`device/scripts/serial-tap.py`。

## 硬件能力与开发环境

- 硬件能力空表/已确认项：`device/docs/DEVICE/CAPABILITIES.md`。
- 平板开发环境（SSH/工具链/凭据）：`device/docs/DEVICE/dev-terminal.md` 与
  `device/scripts/deploy-tablet-devenv.sh`。

## 资源与台账

- 资源索引：`device/docs/RESOURCES/README.md`。
- 固件/分区/out 台账：`device/versions/*.tsv`；out manifest 在 `device/out/*.manifest`。
- 解锁前基线证据：`device/backup/HA2EXB0E-16+512/`（其余 30 G 为本机未跟踪大件）。
- 上游修复跟进与退役闭环：`upstream/README.md`。
