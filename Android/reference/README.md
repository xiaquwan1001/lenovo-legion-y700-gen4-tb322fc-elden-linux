# Android/reference/ — 原生 Android 跨主题参考与边界

> 用途：本目录只放**原生 Android**（a 槽 stock/ZUXOS、super/vbmeta/slot/GPT/EDL/fastboot/adb）相关的
> 跨主题参考、只读索引与指向；不搬运容器内容、不复制大镜像/构建产物。
> 整理日：2026-12-25；所有索引以 `ls`/`cat` 实查与仓内既有报告为准，未复算大文件 sha。

## 0. 边界（主题归属，先看这张表）

| 主题 | 归谁 | 口径 |
|---|---|---|
| 原生 Android 启动链（a 槽 ZUXOS / stock、super LP extents、vbmeta/AVB、slot/GPT、BCB/misc、EDL/fastboot、adb） | `Android/`（本目录仅作参考） | 设备上**原生** Android 分区/镜像/启动问题归这里；容器不是原生 Android |
| Android 容器（droidloom 主路线、Waydroid 冷备） | `droidloom/` `waydroid/` | 宿主 Linux 里跑 Android 容器；其系统/网络/adb 边界在对应主题，**不在本目录搬运** |
| ATL（Android Translation Layer） | `atl/` | Linux 用户态翻译层（跑 Android 应用，非 Android 系统/容器） |
| UEFI 引导（Mu/GRUB/ESP/`recovery_b`/`vendor_boot_b`/双系统菜单/BCB） | `kernel/uefi/`（权威原件） | `Android/reference/uefi-bslot/` 只是 **Android 侧镜像副本**（见 §2）；结论/版本/补丁以 `kernel/uefi/` 为准 |
| 设备/分区/GPT/备份实证 | `device/`（`device/reports/android-*.md`、`device/scripts/android-*.py`、`device/backup/`） | 备份与运行产物不入 git（见 `android-assets-and-backup-index.md`） |
| 内核 / 桌面栈 / 输入法 / 游戏 | `kernel/` `phosh/` `ime/` `gaming/` | 宿主侧；与原生 Android 仅在设备共享/适配面有交集 |

**一句话**：原生 Android 归 `Android/`；Android 容器归 `droidloom/`/`waydroid/`；UEFI 引导归 `kernel/uefi/`；本目录的 `uefi-bslot/` 仅作 Android 侧镜像。

## 1. 本目录文件

| 文件 | 内容 |
|---|---|
| `android-assets-and-backup-index.md` | Android 相关备份/资产位置与关键 sha/文件清单（实查 `device/backup/HA2EXB0E-16+512/` 与既有 manifest；只读、不复制 img） |
| `android-toolchain-and-tools.md` | 原生 Android 相关工具指针（lpdump/super、boot img、AVB、fastboot、EDL、易混脚本）与本机路径约定 |
| `uefi-bslot/` | 从 `kernel/uefi/` 复制的少量关键文档/脚本 + `uefi-bslot/README.md` 提炼结论 |

## 2. UEFI / 双系统相关（Android 侧镜像）

`Android/reference/uefi-bslot/` 中的文档/脚本**复制自** `kernel/uefi/`，供 Android 侧查阅：
- `uefi-bslot-plan-20261121.md`（原 `kernel/uefi/archive/20261219-reports-old/`）：纯 b 槽部署 + GRUB 菜单放 a 槽 Android 的方案与未知量。
- `uefi-dtbo-a-rootcause-20261110.md`（同上）：a 槽 `dtbo_a` 原厂 Android DTBO 会被 ABL 套到自研 DTB 上卡 logo；与原生 Android 需真 dtbo 冲突。
- `191-…` `939-…` `76-…`（原 `kernel/uefi/pitfalls/sessions/`）：两形态枚举差异/槽自动回退、回落取证 `boot_id` 判据、fastboot v3 头与槽被标 unbootable。
- `uefi-a-slot-prepare.sh`、`esp-install-grub.sh`、`esp-apply.sh`、`grubenv-set.sh`（原 `kernel/uefi/scripts/`）。

要点提炼与边界见 `uefi-bslot/README.md`。**原件仍在 `kernel/uefi/`**：脚本的 `ROOT` 按原位置（`kernel/uefi/scripts/../../..`）解析，
本目录副本**不要直接运行**（要跑请跑到 `kernel/uefi/scripts/` 的原件，或复制回原位/显式改 `ROOT`）。

## 3. 其他主题里与原生 Android 相关的指针（只写指针，不搬运）

| 主题 | 指针 | 与原生 Android 的关系 |
|---|---|---|
| `droidloom/` | `droidloom/README.md`、`droidloom/pitfalls/sessions/592-*`、`854-*`、`932-*`、`933-*`、`630-*`、`269-*`；`droidloom/scripts/droidloom-*-upgrade.sh` | 宿主 Linux 与 droidloom cell 的边界：cell 内 `adb`/`comm`/`uinput`/`status` 判据、cell 入口是 supervisor；**容器 adb 不等于原生 Android adb** |
| `waydroid/` | `waydroid/README.md`、`waydroid/reports/route-plan-20261220-waydroid-coldbackup.md`、`waydroid/scripts/waydroid-cmdline-fix.sh` 等 | Waydroid 容器冷备（G2）；`vendor.img`/OTA 等设备无关大件不在本仓 |
| `atl/` | `atl/README.md`、`atl/reports/route-plan-20261220-atl.md` | ATL 是 Linux 用户态 Android 翻译层；libandroid/media/WebView 等补丁与原生 Android 系统启动链无直接关系 |
| `ime/` | `ime/README.md`、`ime/reports/route-plan-20261220-ime-osk.md` | 宿主中文输入法/OSK；与 droidloom Android 侧输入桥分属两端（宿主焦点 vs cell 内输入法） |
| `gaming/` | `gaming/README.md`、`gaming/patches/droidloom-appsealing-identity-20261205/`、`gaming/reports/route-plan-20261220-limbus-zuxos-prep.md` | Limbus/AppSealing 身份实验与 `zuxos` 前置；依赖原生 Android a 槽 ZUXOS 状态（有报告指针） |
| `phosh/` | `phosh/README.md` | 宿主合成器/桌面栈；原生 Android 不受其管辖 |

### 设备侧原生 Android 指针（在 `device/`，不在本目录）
- 报告：`device/reports/android-*.md`（如 `android-a-slot-r110-20261215.md`、`android-aslot-rawdump-rootcause-20261218.md`、`android-gpt-audit-r111-20261215.md`、`android-clean-boot-route-20261219.md`、`android-linux-destroyed-20261218.md`）。
- 脚本：`device/scripts/android-*.py`、`device/scripts/slot-*.{sh,py}`、`device/scripts/gpt-*`；索引见 `android-toolchain-and-tools.md`。
- 设备手册/资源：`device/docs/DEVICE/README.md`、`device/docs/RESOURCES/README.md`、`device/docs/RUNBOOK-BRINGUP/README.md`。
- 踩坑：`device/pitfalls/sessions/327-*`（a 槽先查 `boot_a` GPT 属性）、`828-*`（`slot-attr.py` 静默失效）、`857-*`（cell 地址必须在设备侧跑 adb）、`600-*`（adb 点击假阴性）、`949-*`（fastboot 优先、EDL 后置）、`305-*`/`311-*`（qdl/edl 纪律）。

## 4. 硬规则速记（原生 Android 上机/写盘前）

- 写入口顺序：能用 `fastboot` 就不进 EDL；写分区/GPT 前先备份将覆盖分区 + GPT 双表，写后读回校验（`AGENTS.md`）。
- `super` 内逻辑分区必须按 **真实 LP extents** 映射，不能假设连续 LBA；写后要用真实 extents 挂载验证（2026-12-25 redeploy 报告）。
- `fastboot --set-active` 单发 + 读回 `current-slot`；连续/中断调用有半完成态/砖史；不要用 `fastboot fetch` 备份（本机 ABL 不支持）。
- 归档 `.img` 不对原件跑 `fsck.f2fs -l` 等原地改写工具（先复制副本）。
- 槽位判据不能用「能起来」：每轮实验后回验 `slot-unbootable:<slot>` / `slot-attr.py`；回落等待用 `boot_id` 变化。
- 备份/运行产物（`device/backup/`、`device/out/`）不入 git；只登记清单/哈希与报告指针。
