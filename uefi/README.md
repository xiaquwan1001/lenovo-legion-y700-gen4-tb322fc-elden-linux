# uefi/ —— UEFI 固件与引导链（Mu/Silicium、ABL 槽/GPT/BCB、ESP/GRUB、双系统菜单）

> **主题边界**：本目录归**固件与引导链**，不是 Linux 内核线。主体是 Project Mu / Mu-Silicium（SM8750 自制 UEFI 固件）
> 的 EDK2/DXE 补丁与配方、UEFI payload 构建、ABL 槽位/GPT/BCB、ESP→GRUB 交棒与双系统菜单。
> 与 Linux 内核对界的只有 EFI-stub 交棒、DTB/dtbo overlay、cmdline 三处；内核侧改动仍在 `kernel/`。
> 2026-12-26 由 `kernel/uefi/` 升为顶层主题目录（同步 `patches/uefi/` → `mu-silicium/patches/`；2026-12-26 再按小节收拢 `mu-silicium/` `grub-esp/` `slot-gpt-bcb/`）。

## 目录索引

| 路径 | 内容 | 权威入口 |
|---|---|---|
| `reports/` | 现行报告（含 2026-12-25 双系统可行性调研）+ `artifacts/`、`trials/` 证据 | `reports/uefi-dual-boot-survey-20261225.md` |
| `archive/20261219-reports-old/` | 2026-10..11 全部 UEFI 历史报告（约 89 篇：p 世代取证、GRUB 菜单、dtbo_a 根因、槽回退等） | 目录内按文件名查 |
| `mu-silicium/patches/` | Mu UEFI 补丁栈（现 116 个目录 / 139 个 `.patch` + p*-recipe 配方；原 `patches/uefi/`；2026-11-06 快照为 75/98） | `mu-silicium/patches/README.md`、`versions/patches-uefi-status.tsv` |
| `mu-silicium/scripts/` | Mu UEFI 构建/repack/logfs 解码/黑匣子/探针脚本（`probes/blackbox/`） | 各脚本头注 |
| `grub-esp/` | ESP 写入、GRUB 造件/嵌入菜单/字体/grubenv 脚本与 `patches/uefi-initrd-probe-20261115/` | 各脚本头注 / 补丁 README |
| `slot-gpt-bcb/scripts/` | a 槽 `dtbo` 清零/槽与 BCB 前置脚本（`uefi-a-slot-prepare.sh`） | 脚本头注 |
| `scripts` 证据与产物 | 脚本 `ROOT` 均按仓库根 `../../..` 解析 | — |
| `pitfalls/sessions/` | UEFI 线踩坑原文（含 76/191/939/304 等；`device/pitfalls/` 索引可查） | `device/scripts/pitfall query <kw>` |
| `reference/upstream-mu-silicium/` | Mu-Silicium 上游快照与 UFSDxe 补丁参考（只留小件，218 MB 仓外按需取） | `reference/upstream-mu-silicium/README.md` |
| `versions/patches-uefi-status.tsv` | 补丁目录逐目录分级（活/已废 + 理由 + 证据；表内 109/116，R71 起 7 个目录未登） | 现查该表 |
| `archive/2026-12-plans-rounds/` | 收尾计划与非 UEFI 遗留项 | 目录内 |

## 按问题找入口

- **GRUB 菜单夹具机检验收（2026-12-31，QEMU/QMP 阳性+阴性臂 PASS，真机 HIL 未执行）** → `reports/uefi-grub-menu-fixture-20261231.md`
- **Mu UEFI 把 initrd 分配进 DTB `ramoops` 保留区真机复现（2026-12-31，p71 + ESP/GRUB）** → `reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md`
- **UEFI 双系统引导可行性与部署路线（最新）** → `reports/uefi-dual-boot-survey-20261225.md`（结论、当前盘面基线、分步 P0–P4、回滚与读回判据）
- **p69/pc1 定版件与补丁栈现状** → `mu-silicium/patches/README.md`（p69 = `38202e12…`，67 194 880 B；pc1 = `40d43397…`）
- **ESP/GRUB/双系统菜单 Android 侧摘要** → `Android/reference/uefi-bslot/README.md`（只留摘要指针，原件在本目录）
- **历史背景/被推翻的结论** → `archive/20261219-reports-old/`，按日期或关键词查

**2026-12-26 删除（重复/过时，不再搬运）**
- 本次无删除：`mu-silicium/patches/` 116 个 p 世代目录 + 72 个配方/顶层补丁全保留（上游序列形状不动），`reference/`、`reports/artifacts/` 结构与 `archive/` 均未动。

## 使用警告（过期/危险脚本，按前先读）

- `grub-esp/scripts/esp-install-grub.sh` / `esp-put-loader.sh` / `esp-apply.sh` 已于 **2026-12-27 适配现盘**：默认 ESP = `/dev/disk/by-partlabel/vendor_boot_b`（LUN4）、拒绝 `/dev/sda18`/`pstoreblk`/`--part eldenesp`、`esp-install-grub.sh`/`esp-put-loader.sh` 加 `--dry-run` 离线干跑；离线自检 `uefi/grub-esp/scripts/selftest-uefi-scripts.sh`。旧文档里仍写 `/dev/sda18`/`eldenesp` 的示例不可照抄。
- `grub-esp/scripts/grubfat-build-uefi-bootimg.sh` 产出 **Android boot header v3**，本机 ABL「接受但不跳」（PITFALLS #387/#497）；写 `recovery_b` 用 p69/pc2 的 67 MB **header v2 / base 0 / text_offset=0 / flags=0xa** 件。
- `slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh` 会把 `dtbo_a` 写 32 MiB 全 0（有备份但不可逆于原生 Android a 槽启动）；2026-12-27 起无 `--yes-wipe-dtbo-a` 直接拒绝，对现盘先 `--check`。
- 写分区/GPT/槽/BCB 前先备份并读回；`fastboot --set-active` 单发 + 读回、禁连调/中断。

## 跨目录资产/证据指针

- 设备备份（不入库）：`device/backup/HA2EXB0E-16+512/redeploy-20261224/`（12-25 pre：`recovery_b`=TWRP、`vendor_boot_b`=空 ESP、`misc`、`dtbo_a` 等）
- 主机构建物（不入库）：`device/out/uefi-bslot-20261121/esp4k.img`、`device/out/uefi-20261104R21-hostdiag-r1.img`、`device/out/denial-step2-20261219/boot_b-rollback-vk212.img`
- Android 侧报告：`Android/android-aslot-redeploy-20261225.md`、`Android/docs/android-device-layout.md`
- 设备/槽位权威口径：`device/docs/DEVICE/README.md`；设备现态：`device/scripts/device-ctl who`
- QEMU 全链烟测（含 GRUB 造件调用）：`device/scripts/qemu-full-chain-smoke.sh`；试飞入口：`device/scripts/trial.sh`
