# device/ — 设备主题（设备口径、控制脚本、证据与构建面）

> 2026-12-25 重整：跨主题内容已吸收回各主题目录（Android / phosh / kernel / uefi / waydroid /
> droidloom / ime / gaming），上游跟进闭环抽到顶层 `upstream/`；本目录只保留设备自身内容。

## 目录

- `docs/`：设备口径与手册 —— `docs/DEVICE/README.md`（设备/分区/槽位总入口）、
  `docs/DEVICE/CAPABILITIES.md`、`docs/DEVICE/dev-terminal.md`、
  `docs/RESOURCES/README.md`（资源索引）、`docs/RUNBOOK-BRINGUP/`（解锁到起桌面与复现手册）。
- `scripts/`：设备控制/串口/闪存写读/取证/回归/根镜像构建脚本（`device-ctl`、`device-lock.sh`、
  `device-job.sh`、`trial.sh`、`iterate.sh`、`flash-b.sh`、`forensic-channel.sh`、
  `slot-switch.sh`、`slot-attr.py`、`gpt-slot-*.py`、`linux-gpt-apply.sh`、`serial-*.sh`、
  `qemu-full-chain-smoke.sh`、`device-regression.sh`、`env-build.sh`、`build-boot.sh`…）。
  共享库 `lib-*.sh`；子目录 `tools/`（avbtool、apk-install 等）、`probes/`、`ramoops-forensics/`。
- `pitfalls/`：踩坑条目（`sessions/`，只追加历史档案）；查询 `device/scripts/pitfall query`，
  索引 `device/pitfalls/PITFALLS-INDEX.md`。`pitfalls.db` 为本地可重建索引，不入库。
- `reports/`：现行设备专题报告（`README.md` 索引）+ `artifacts/` 证据 + `trials/` 2026-12 起上机记录。
- `archive/`：历史归档（旧报告/旧轮次/迁移前文档/旧 ledger/旧 rootfs 快照），默认不检索。
- `rootfs/`：现役 Debian/Mobian 根构建面（`rootfs/debian/`、交叉编译 ini、sysroot 钉、tools）。
- `packaging/elden-userland/`：发行版无关用户态固化包（`MANIFEST.tsv` / `files/` / `extra/` /
  `services.tsv` / `out/units/`）；`files/` 为装机快照，主题目录脚本为权威改动源。
- `initramfs/`：`init`（唯一真源）、`busybox`、`usb-gadget`、`probe-device.sh`。
- `versions/`：设备级台账（`firmware-manifest.tsv`、`out-artifacts.tsv`、`lane-scope.tsv`、
  `backup-manifest.tsv`、`local-bins.tsv`、`retired-scripts.tsv` 等）。
- `backup/`：解锁前基线证据（18 件文本，见 `backup/README.md`；其余为本机未跟踪大件）。
- `out/`：`*.manifest` 构建身份账（其余内容不入库）。
- `assets/`：`gpt-denial-limbus64/` canonical GPT 双表（原厂 ROM 资产目录本地 ignore）。
- `reference/`：设备侧上游/厂商对照快照。
- `patches/`：仅剩 `droid-juicer-elden-20261203/`（用户态补丁/备料已归各主题）。
- `drafts/`：跨项目上游跟踪面 `freedesktop-upstream-20261221/`。
- `out/ backup/ wt/ logs/ runs/ external/`：本地产物/备份/工作树/日志/外部软链（**不入库**）。

## 边界

- 原生 Android / GPT / 槽位 / EDL 工具：`Android/`；UEFI/GRUB/引导链：`uefi/`；
  内核构建与子系统脚本：`kernel/`；用户态桌面：`phosh/`；容器：`waydroid/` `droidloom/`；
  IME：`ime/`；游戏/输入：`gaming/` `atl/`；上游修复跟进与退役闭环：`upstream/`。
- 设备现态判据 = `device/scripts/device-ctl who`；写分区/GPT/槽/固件前必须先备份现读。
