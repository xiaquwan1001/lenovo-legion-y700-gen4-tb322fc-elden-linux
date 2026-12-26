# LIMBUS-ROOTCAP 现行路线（原厂 ZUXOS a 槽 + root 捕获）2026-12-25

> 性质：**主机侧路线整理**。本轮零设备动作：未 ssh / 未 adb / 未 fastboot / 未 EDL(qdl) / 未
> `device-lock` / 未 launch / 未重启 / 未写任何设备文件；未 git commit、未 push。只读主机文件 + 只读主机
> 自测（§9）。
> 上位（本文件不推翻、只增量）：`gaming/limbus/reports/route-plan-20261220-limbus-zuxos-prep.md`（门序 G0–G10）/
> `device/out/limbus-rootcap-r121-20261217/RUNBOOK.md`（R0–R4 执行单）/ `gaming/limbus/reports/limbus-rootcap-plan-20261215.md`（R5–R8）/
> `gaming/limbus/reports/limbus-rootcap-kit-20261215.md` / `gaming/limbus/reports/limbus-rootcap-host-r121-20261217.md` /
> `gaming/limbus/reports/limbus-rootcap-baseline-r127-20261217.md`；**现态**取 `Android/android-aslot-redeploy-20261225.md`（下称 R25）/
> `Android/reports/android-native-consolidated-20261225.md`（下称 CONS25）；刷写入口取
> `Android/scripts/android-ksu-flash.sh` + `device/drafts/android-root-wechat-20261221/RUNBOOK.md`（下称 KSU-手册）。
> 证据分级：**[实测-本轮]**（本仓主机命令/读数，§9）/ **[既有实证]**（引既有报告判词，不重推）/
> **[设计-待上机]**（本文件落盘的门序/判据，尚未在设备执行）/ **[未证实]**（不得当结论）。
> 目标固定 = 本机 TB322FC（`HA2EXB0E`）a 槽原厂 ZUXOS 1.5.10.259 + `device/out/android-root-20261119` KSU 套件；
> 禁写 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`。

---

## 0. 结论（先数字，一页）

1. **现态（12-25 末）已不是 12-20 那盘**：Android **a 槽 ZUXOS 已进桌面**（`sys.boot_completed=1`、`slot=_a`、
   `ro.boot.veritymode=disabled`、`ro.debuggable=0`、SELinux `Enforcing`、adb online uid=shell）；Linux 在 b 槽**未启动**
   （`boot_b=d7265948…`、`linux17` 未写）。12-25 执行过 **Factory data reset** ⇒ `/data` 全新。
2. **12-20 的两道门槛已消除**：门槛 A（原厂 `com.android.ondevicepersonalization.capex` 损坏）已按**真实 LP extents** 写回
   完好件（sha256 `b3dfad96…92a63`）；门槛 B（metadata 根 inode / verity 尺寸）随 factory reset +
   `vbmeta_a` 自签 Flags=1（`419e01ac…`）落定。⇒ 12-20 门序里的 **G2（E-I capex 判定/写盘）与 G6（a 槽首次启动尝试）已完成**，
   不再是待做门。`android-root-wechat-20261221/RUNBOOK.md` §0 那句「a 槽从未实测 `sys.boot_completed=1`」**已过期**。
3. **主机侧备料仍全绿 [实测-本轮]**：套件 6 脚本 **89/89**（19+17+18+16+12+7）、r121 设备脚本 **14/14 + 21/21**、
   r127 分类器 **22/22**、三包 `sha256sum -c` = **20/20 / 4/4 / 2/2**、runblocks `bash -n` **5/5**、KSU 套件 `SHA256SUMS` **8/8**。
4. **GPT 护栏不是当前第一阻塞（但有一处必须裁）**：现盘 LUN0 = **18 项双轨表**（12-25 dump sha `55c57bd7…` / 备 `e9ffbb27…`），
   `android-ksu-flash.sh §2b` 的 4 个期望值（`linux17=0x3040000000`、`userdata=0x402fe53000`、`super=0x580000000`、
   `pstoreblk=0x800000`）对 12-25 dump **逐项相同**（本轮主机实算）⇒ **§2b 会 PASS，不会 exit 3**。
   但仓内 `device/assets/gpt-denial-limbus64/` 的 canonical 仍是 **Denial 16 项**：`elden-gpt-guard.py check`
   对现盘输出 `DRIFT` rc=1（本轮复现）；其 `restore --apply` 会写回 16 项（`userdata` 缩到 64 GiB、`linux17`/`eldenesp`/`pstoreblk`
   尾段被删）= **不可用**。详见 §2。
5. **当前第一阻塞 = 用户批准门**（本路线到此为止没有任何设备写/重启授权；且现态在 Android a 槽，**进 fastboot 必须重启**，
   `device/scripts/to-fastboot.sh`（Linux ssh 路径）不可用，需 `adb reboot bootloader`）。
   紧随的两个实质缺口：
   - **KernelSU-Next Manager v3.4.2 APK 不在仓内、也不在已知主机路径**（`su` 授权与「Working」判据都要它；
     12-25 factory reset 后设备上也不会有）⇒ `su -c id = uid 0` 无解，R1 起全线停。
   - **runblocks 的路径是 12-21 分仓前的老路径**（`patches-userland/` `scripts/` `out/…`），机械跑会因找不到
     文件失败（§5，含 env 覆盖与 6 处硬编码小修）。
6. **最小闭环** = S0 只读对账 → S1 装 APK → S2 刷 KSU → S3 R0 → S4 R1 → S5 R2（≈ 1 个 fastboot 窗口 + 1 次屏幕授权
   + ~2 min 采集）。R3/R4 同窗口内可续做；R5/R6 逐项批准。

---

## 1. 现态（12-25 末）与「旧结论过期清单」

### 1.1 现态表（[既有实证] R25 §1 / CONS25 §7；本轮只读核对备份 sha [实测-本轮]）

| 项 | 值 | 源 |
|---|---|---|
| 当前系统 / 槽 | Android a 槽 ZUXOS，**已进桌面**；`ro.boot.slot_suffix=_a` | R25 §1 |
| `sys.boot_completed` | `1`（+54 s） | R25 §3.6 |
| 指纹 | `Lenovo/TB322FC_PRC/TB322FC:16/…/ZUXOS_1.5.10.259_260611_PRC:user/release-keys` | R25 §1 |
| `ro.debuggable` / `ro.force.debuggable` / `ro.adb.secure` | `0` / `0` / `1`（adb 仍在线，uid=shell） | R25 §1 |
| `ro.boot.veritymode` / SELinux | `disabled` / `Enforcing` | R25 §1 |
| `vbmeta_a` / `init_boot_a` / `boot_a` / `vbmeta_system_a` | `419e01ac…`（自签 Flags=1，**非原厂**）/ `e8206b81…`（原厂 259）/ `b428a31d…` / `910e013b…` | 12-24 pre 备份 sha [实测-本轮] |
| `boot_b` / `linux17` | `d7265948…e46b41` 未动 / 未写 | R25 §1、CONS25 §7 |
| `misc` head4k | 全 0（`ad7facb2…`） | `02-partition-sha.txt` [实测-本轮] |
| LUN0 GPT | 18 项双轨（`linux17` 193 GiB）；主 `55c57bd7…` / 备 `e9ffbb27…` | 12-25 dump [实测-本轮] |
| LUN4 `boot_a` attr byte6 | `0x62`（bit7=0 可引导、bit6=1 successful、retry=4）；`boot_b` = `0x77` | 12-25 dump 解析 [实测-本轮] |
| super 写面 | `system_a` capex = 完好件；`system_a` debug 2 块**已回退原厂**；`vendor_a` 3 块（LBA 3351335/3351337/3422683）**暂留** | R25 §1/§3.6 |
| 用户 12-25 口径 | `vendor_a` debug 块**等遇问题再处理**（升级系统不需要） | 任务交底 |
| `/data` | **12-25 Factory data reset ⇒ 全新**（Limbus / Manager / 隐藏模块大概率均未装，待 S0 确认） | R25 §3.5 |

### 1.2 12-20 结论时效核对（哪些过期、哪些仍有效）

| 12-20 报告判词 | 12-25 复审 | 时效 |
|---|---|---|
| 门槛 A：原厂坏 capex 卡动画（zygote `NoClassDefFoundError`） | 已按真实 LP extents 写回完好 capex（`b3dfad96…`），进桌面 | **过期（不再是门）** |
| 门槛 B：metadata 根 inode 坏 / `vbmeta_system_a` hashtree 尺寸不匹配 | factory reset；`vbmeta_a` 保持 Flags=1（verity disabled）；18 项 GPT 下 reset 不碰 `linux17`/`boot_b` | **过期（不再是门）** |
| 「a 槽从未取得 `sys.boot_completed=1`」 | 12-25 已取得（=1，+54 s） | **过期** |
| 「12-19 capex 读数 = `e-i/rb` 与复位叙述矛盾，成因未证实」 | 根因 = LP extents 非连续 LBA，旧 E-I 把 r3/r4 写到 `system_ext_a` | **已解释** |
| 「super debug adb 补丁 5/5 块在盘面」 | `system_a` 2 块已回退；**只剩 `vendor_a` 3 块**（vendor `build.prop` `ro.adb.secure=0` + `vendor.usb.use_gadget_hal=0`、`init.qcom.usb.rc` `setprop sys.usb.config adb`） | **部分过期** |
| 「debug 补丁可能进检测面，是否回写 pre 待裁」 | 运行期 `ro.adb.secure=1`（system build.prop 先到先得，vendor 的 `=0` 被覆盖）；残留面 = vendor build.prop + init rc 文本；用户已裁**暂不回退** | **部分过期（已裁）** |
| 「设备在 Linux `_b`，用 `device/scripts/to-fastboot.sh`」 | 现在在 **Android a 槽**；进 fastboot 走 `adb reboot bootloader`（重启=需批准） | **过期** |
| 「APK 是否已装未知 / R2 可能直接跑」 | 12-25 factory reset ⇒ 大概率未装；`r2.sh` 默认停 `APK_NOT_INSTALLED rc=3` | **已过期（更可能需装）** |
| 门序 G0–G10 的判据口径、失败即停阈值、物理/用户项清单 | 仍逐条适用（本轮 §3 直接继承，映射为 S0–S8） | **仍有效** |
| 时间线（判定 +47–132 ms / 杀 +3.1–3.9 s / `.hkr` ~+60 s） | 未变（未在新盘上重测，沿用） | **仍有效** |
| stock 259 真值（libc sha `62aaee6b…c970`、7 uprobe 偏移、`probes-stock-r121.spec`） | 未变；`system_a` 是 259 同源 | **仍有效**（上机门仍 = libc sha 比对） |
| R0–R4 runblocks 与判据；`.sealing_reports` 永不写；不 ptrace/Frida/setenforce | 未变 | **仍有效** |
| SELinux 对 tracefs 写 / `/proc/<pid>/mem` 读未取证 | **仍未取证**（最可能卡点） | **未证实** |
| KSU 被检出风险（NeoZygisk #110，报告者猜测未确认） | 未变；R2 FAIL 如实记录、不作归因 | **未证实** |
| 「KSU 能否在 a 槽 ZUXOS 拿到 root」 | 12-17 只到 recovery（当时根因是坏 capex，已修）；12-21 手册未执行 | **未证实** |

---

## 2. GPT 护栏冲突 与 root 刷写前置（单列）

### 2.1 现盘 18 项 vs 仓内 canonical 16 项（[实测-本轮]，主机只读）

| 项 | 现盘（12-25 10:02 dump，`device/out/phase0-redeploy-20261224/lun0-{primary,backup}.bin`） | 仓内 canonical（`device/assets/gpt-denial-limbus64/`） |
|---|---|---|
| 条目数 | **18** | **16** |
| `denial` | 无 | `22651904..123869178`（386.113 GiB） |
| `linux17` | `73277435..123871226`（193.0 GiB，`0x3040000000`） | 无 |
| `userdata` | `5972392..73277434`（256.748 GiB，`0x402fe53000`） | `5874688..22651903`（64 GiB） |
| `rawdump` / `pstoredump` | 有（`5874088..5939623` / `5939624..5970343`） | 无 |
| `pstoreblk` | `5970344..5972391`（`0x800000`） | `123869179..123871226`（尾段） |
| 主/备 sha | `55c57bd7…` / `e9ffbb27…` | `3c158ad6…` / (canonical 备表) |
| `eldenesp` | 无（`linux17` 直抵尾段；与 `device/docs/DEVICE/README.md` 口径差见 `Android/docs/android-device-layout.md §3.2`） | 无 |

现盘 4 个 `§2b` 期望值实算（`(last-first+1)×4096`）：
`linux17=207232172032=0x3040000000`、`userdata=275681456128=0x402fe53000`、`super=23622320128=0x580000000`、
`pstoreblk=8388608=0x800000` ⇒ **与 `android-ksu-flash.sh` §2b 表逐项一致**。

本轮 host 复现护栏读数：

- `python3 Android/scripts/elden-gpt-guard.py check --main …/lun0-primary.bin --backup …/lun0-backup.bin`
  → `主表 missing(1): denial`、`主表 extra(3): linux17, pstoredump, rawdump`、`changed(3): pstoreblk / userdata / vbmeta_system_a`
  → **`DRIFT` rc=1**。
- `python3 Android/scripts/elden-gpt-guard.py list --main …/lun0-primary.bin` → `nents=32`、18 条有效条目（§2.1 表数字）。

### 2.2 影响面（谁用 Denial canonical）

| 脚本 | 用法 | 在本盘上 |
|---|---|---|
| `Android/scripts/elden-gpt-guard.py` | `check`（护栏判词）/ `restore --apply`（写回 canonical） | `check` = **DRIFT rc=1（假警报）**；`restore --apply` = **红线：会删 `linux17`/`eldenesp`/`pstoreblk` 尾段并把 `userdata` 缩到 64 GiB** ⇒ **禁止** |
| `Android/scripts/make-stock-guarded-xml.py` | 生成「Denial 守护」线刷 xml | 本路线**不使用**（整包线刷属 AGENTS 禁止项） |
| `Android/scripts/t2-stock-lun45.sh` | 原厂 LUN4/5 实验入口 | AGENTS 已禁 |
| `Android/scripts/android-ksu-flash.sh §2b` | fastboot `getvar partition-size` 4 值护栏 | **已对齐 18 项布局**（commit `ae06232ab6`），对现盘 **PASS**（§2.1） |
| `device/scripts/linux-gpt-apply.sh` | 写回主/备表（`--gpt` 需 24576 B 切片 + 20480 B 备份） | 只作**回滚到 12-25 pre 双表**用（不是 Denial 表） |

**结论（给执行者）**：本盘上**唯一**可用的 GPT 护栏是 `android-ksu-flash.sh §2b`（+ 直接用 12-25 dump 对账）。
`elden-gpt-guard.py` 在本盘只能当「历史 Denial 布局消毒器」看待，**任何 `restore*` 一律不许跑**；遇到它报
DRIFT 不要按提示去「回写 canonical」。

### 2.3 待裁定（GPT）

- **(A)** 把 canonical 固化/切换到 **18 项双轨表**（可用 `device/out/phase0-redeploy-20261224/lun0-{primary,backup}.bin`
  作源），并把 `elden-gpt-guard.py` 的 `CANON_DIR` 指向新件；
- **(B)** 或标注 Denial canonical 为「历史布局专用」，在 `elden-gpt-guard.py` / `make-stock-guarded-xml.py` 加
  「本盘为 18 项 → 拒 `restore`」的硬门；
- 裁定前 = 上面那条执行口径（只信 §2b + 12-25 dump；不跑 Denial 护栏的写路径）。**本文件不代改脚本。**

### 2.4 KSU 刷写前置（只写 `vbmeta_a` + `init_boot_a`；不写 b 槽/GPT/super）

| # | 前置门 | 判据 / 现值 | 状态 |
|---|---|---|---|
| P1 | Android a 槽在桌面且稳定 | `sys.boot_completed=1`、`slot=_a`、有 `system_server`、屏幕进桌面（人证） | **已满足**（12-25） |
| P2 | 用户批准写 `vbmeta_a`/`init_boot_a` + **允许重启进 fastboot** | 现态在 Android a 槽；`adb reboot bootloader`；`fastboot devices` 只见 `HA2EXB0E` | **待批准** |
| P3 | fastboot 通道门 | `current-slot=a`、`unlocked=yes`、`product=TB322FC`；**禁 `fastboot getvar all | head`**；**禁 `--set-active`** | 待上机（脚本 §2c 自动核） |
| P4 | GPT 护栏 | §2b 4 行 PASS（对 12-25 dump 已验；现网 fastboot 再读一次） | **已验（dump）** |
| P5 | 本地件指纹 | `sha256sum -c` **8/8 OK**；`avbtool verify_image`（`init_boot_ksu.img` 两行 Successfully verified，2945024 B）；`vbmeta_a_root.img` `Public key (sha1): 2597c218…` / `Flags: 1` / `Rollback Index: 0` | **已验（本轮 host，§9）** |
| P6 | 写前备份齐 | 12-21 `device/backup/android-root-wechat-20261221/pre/`（`vbmeta_a=419e01ac…`、`init_boot_a=e8206b81…`、`misc-head4k`、LUN0/LUN4 GPT）+ 12-24 `device/backup/HA2EXB0E-16+512/redeploy-20261224/pre/`（同值） | **已具备**（与 12-24 基线 sha 逐项一致 [实测-本轮]） |
| P7 | 是否再走一次 EDL `--backup-only` + 写后读回 | `android-ksu-flash.sh` §1/§5B 要求；**非必须**（已有 pre 备份可当基线） | **待裁定（是否允许 EDL）** |
| P8 | `boot_a` 可引导位 | byte6=`0x62`（bit7=0）；上机无法用 `slot-attr.py`（需 Linux root），以 12-25 dump 判 | **已验（dump）** |
| P9 | KSU Manager APK 可装 | KernelSU-Next Manager **v3.4.2** —— **仓内无件、`device/out/android-root-20261119/` 与 `~/` 已知路径均无** | **缺件（阻塞）** |
| P10 | 屏上授权 | Manager 显示 Working 后授 shell root；`adb shell su -c id` → `uid=0` | **需人** |

**回退口径（重要）**：今天这一态的**精确回退** = `SERIAL=HA2EXB0E bash Android/scripts/android-ksu-flash.sh --revert-preksu --apply`
（写回 `vbmeta_a=419e01ac…` Flags=1 + `init_boot_a=e8206b81…`）。**不要**用 `--revert`
（那是 Flags=0 verity 开，等于把 12-18 的 hashtree 尺寸不匹配问题请回来）。

---

## 3. 现行路线 S0 → S8（每步：前置门 / 入口 / 判据 / 回滚 / 需人 / 阻塞）

> 全局纪律（继承 12-20 门序 + RUNBOOK §1，全部仍适用）：
> ① 所有设备动作在 `device/scripts/device-lock.sh --status`=`free` 后持锁（`device-lock.sh -w 1800 bash -c "$(cat <block>)"`）；
> ② 每条 adb/fastboot 套 `timeout -k <kill> <sec>`，**禁 `| tee` 吞 rc**（用 `set -o pipefail`/`PIPESTATUS`）；
> ③ serial 自动认领唯一 TB322FC 或显式 `SERIAL=HA2EXB0E`，**FORBIDDEN（vivo/P40）永不传 `-s`**；
> ④ **`fastboot --set-active` 禁调**（历史两次半完成态砖）；**禁 `fastboot -w`**、**禁整包原厂线刷**、
>    **禁 `fastboot getvar all | head`**；写前备份 + 写后读回；`--event` 面：`.sealing_reports` **永不写/删**（app 自 inotify watch）；
> ⑤ 不 ptrace/gcore/Frida/LD_PRELOAD；不自行 `setenforce 0`（改检测面，需用户裁）；
> ⑥ 任一门 RED → **停手上报，不追第二发**。

### S0 只读现态对账（零写；建议先做）

| 项 | 内容 |
|---|---|
| 前置门 | `device-lock` 持锁；`adb devices -l` 只见 `HA2EXB0E device`（不许有第二台；P40 忽略且永不用） |
| 入口（只读） | 见 §7 checklist 第 1 段：`device/scripts/device-ctl who`（现态判据；**注意**现态在 Android ⇒ SSH 不通是正常，要交叉看 `adb devices` 的 `HA2EXB0E`）→ `getprop ro.boot.slot_suffix / ro.product.model / ro.build.display.id / ro.boot.veritymode / ro.boot.verifiedbootstate / ro.debuggable / ro.adb.secure / sys.boot_completed`、`getenforce`、`uname -r`、`pm path com.ProjectMoon.LimbusCompany`、`ls /data/adb`、`which su`、`ls /sys/kernel/tracing`、`sha256sum /apex/com.android.runtime/lib64/bionic/libc.so`、`cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany` |
| 判据 | 与 §1.1 现态表逐项相符（`_a` / `TB322FC` / `veritymode=disabled` / `Enforcing` / `boot_completed=1` / libc `62aaee6b…c970`）；**额外记录**：Limbus 是否已装、`/data/adb` 是否空、`which su` 是否空（预期空 = 未 root） |
| 失败即停 | 任一读不出；`slot ≠ _a`；`veritymode ≠ disabled`；libc sha 不符（→ 需 `fetch-stock-libc-offsets.sh --from-libc` 重算，见 §6）；`adb unauthorized` → 请人在屏上点「允许 USB 调试」 |
| 回滚 | 无（只读） |
| 需人动作 | 若 adb 掉授权：屏上点「允许 USB 调试」 |
| 阻塞 | 无（唯一"零批准"可做的设备步骤；仍然需要 `device-lock`） |

### S1 装 Limbus APK（最小写 #1；只有 ADB 写，不动系统分区）

| 项 | 内容 |
|---|---|
| 前置门 | S0 确认 `pm path` 为空；用户批准（`INSTALL_APK=1` 等）；APK sha 核对：base `32cbf497…9d22da`（32 089 880 B）+ split `ce2c8ca3…f4e8aa`（3 164 608 B）= `device/out/limbus-howto-20261205/40-apk-sha.txt`（versionName 1.118.0 / versionCode 487，cell 在役同源） |
| 入口 | `timeout -k 5 300 adb -s "$SERIAL" install-multiple -r "$ROOT/device/out/limbus-howto-20261205/base.apk" "$ROOT/device/out/limbus-howto-20261205/split.arm64_v8a.apk"`（与 R2 解耦，建议单独做；也可让 `r2.sh` 带 `INSTALL_APK=1 APK_DIR=$ROOT/device/out/limbus-howto-20261205` 一步做，但那样失败面混在一起） |
| 判据 | `pm path com.ProjectMoon.LimbusCompany` 输出 `package:` 行；`cmd package resolve-activity --brief` 命中 `Activity`（`.LimbusCompanyActivity`）；`dumpsys package … | grep versionName` = `1.118.0` |
| 失败即停 | sha 不符；install 输出无 `Success`；`resolve-activity` 不可解析（→ 停，不 launch） |
| 回滚 | `timeout -k 5 60 adb -s "$SERIAL" uninstall com.ProjectMoon.LimbusCompany` |
| 需人动作 | 批准 APK 来源（仓内唯一件，12-05 从 droidloom cell 拉出） |
| 阻塞 | 用户批准；来源属**待裁定项 U-APK**（12-20 §5 #7 仍未裁） |

### S2 刷 root：KSU 套件（最小写 #2，唯一 fastboot 写）

| 项 | 内容 |
|---|---|
| 前置门 | §2.4 全部 P1–P10；用户批准写 + 重启 + （若同意）EDL 备份；`fastboot devices` 只列 `HA2EXB0E`；`current-slot=a` / `unlocked=yes` / `product=TB322FC`；§2b 4 行 PASS；`SHA256SUMS` 8/8；`avbtool` 两件通过；写前备份在机值 = `419e01ac…` / `e8206b81…`（与 12-21/12-24 pre 备份一致） |
| 入口 | ① 重启：`timeout -k 5 30 adb -s HA2EXB0E reboot bootloader`，轮询 `fastboot devices`（≤180 s；未见 → 请人「音量下+电源」物理进）；② `SERIAL=HA2EXB0E bash Android/scripts/android-ksu-flash.sh --dry-run` 看 §2b/§2c 与 4 条命令；③ `SERIAL=HA2EXB0E bash Android/scripts/android-ksu-flash.sh --apply`。写面**仅**：`4/137946+16`（`vbmeta_a` ← `vbmeta_a_root.img` `5d93ba43…`）、`4/205962+2048`（`init_boot_a` ← `init_boot_ksu.img` `e30ce75d…`）、`fastboot reboot`。**不碰** `boot_a`/`boot_b`/`abl`/`super`/`GPT`/`misc` |
| 判据 | 启动后 2–5 min：`ro.boot.slot_suffix=_a`、`ro.boot.veritymode=disabled`、`ro.boot.verifiedbootstate=orange`、`ls -l /data/adb/ksu` 出现；**装 KernelSU-Next Manager v3.4.2** → 显示「Working」；屏上给 shell 授 root → `adb shell su -c id` = `uid=0(root)` |
| 失败即停 | 任一 `fastboot flash` 报 `FAILED`/掉线 → 停在 fastboot，不连刷，按回滚；出现 `ValidateSlotGuids` → 停 + EDL 写回 12-25 pre LUN4 双表；5 min 未达判据 → 判失败，不追加写；`--revert-preksu` |
| 回滚 | `SERIAL=HA2EXB0E bash Android/scripts/android-ksu-flash.sh --revert-preksu --apply`（`vbmeta_a=419e01ac…` + `init_boot_a=e8206b81…`），EDL 读回 sha 逐字节核；要回 Linux：单发 `fastboot --set-active=b` 并立刻读回 `current-slot`（**只此一次**）或写回 pre LUN4 双表 |
| 需人动作 | 批准；屏上确认「是否进桌面 / 有没有卡动画 / 是否掉 recovery」；屏上安装/打开 Manager 并授权；**物理键备用**（音量下+电源进 fastboot；长按电源 10–15 s 断电） |
| 阻塞 | ① 用户批准 + 重启授权；② **Manager APK 缺件**；③ `--backup-only`/写后读回是否走 EDL（裁定）；④ KSU 在 a 槽 ZUXOS 拿 root = **[未证实]** |

### S3 R0 — 部署 + 设备自测 + 身份闸

| 项 | 内容 |
|---|---|
| 前置门 | S2 通过（`su` 可用；`adb` 在线）；导出 `ROOT/SERIAL/OUT/R109/R121`（**必须**指新路径，见 §5）；`device-lock` |
| 入口 | 见 §7 checklist 第 5 段（`r0-deploy.sh`，带 env 覆盖） |
| 判据 | `$OUT/r0/identity.log`：`slot_suffix=_a`、`model=TB322FC`、`veritymode=disabled`、`build_display_id` 含 `ZUXOS_1.5.10.259`（`r0` 只日志不判这项）；`selftest-summary.txt` 四行 rc=0（ftrace 19 / mem-dump 17 / preflight 14 / window-sampler 21） |
| 失败即停 | identity 不符（脚本 `exit 4`）；任一 `--self-test` rc≠0（`exit 4`） |
| 回滚 | 无（只写设备 `/tmp/limbus-rootcap`；收尾删） |
| 需人动作 | 无 |
| 阻塞 | §5 路径漂移（`r0` 用 env 覆盖即可） |

### S4 R1 — root 目标只读基线 + U4 内核面

| 项 | 内容 |
|---|---|
| 前置门 | R0 过；`su -c id` = uid 0；`buffer_size_kb ≤ 65536`；tracefs 三文件在位；libc sha = `62aaee6b…c970` |
| 入口 | `r1.sh`（env 同 S3）+ `sh device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh U4`（`CLASSIFY` 路径需改，见 §5） |
| 判据 | `su -c id`=`uid=0(root)`；`getenforce` 记录（预期 `Enforcing`）；`/sys/kernel/tracing/{kprobe_events,uprobe_events,available_filter_functions}` 存在；`buffer_size_kb`+`buffer_total_size_kb` 记录；libc sha 相符；`pm path` 有无；`ls /data/adb/modules`（预期空，12-25 factory reset 后）；U4 分类器 verdict 落盘（**预期 HIT** = KSU 模块/符号可见，非失败） |
| 失败即停 | `su` 被拒（Manager 未授权 → 屏上点，不是新决策）；libc sha 不符 → 先 `--from-libc` 重算 spec（§6）；`BLOCKED rc=3`（无本机在线）→ 停 |
| 回滚 | 无（零写、零 launch） |
| 需人动作 | 若 Manager 弹授权：屏上「允许」 |
| 阻塞 | `r1.sh` 硬编码 `$ROOT/scripts/limbus-rootcap/…`（§5） |

### S5 R2 — 基线 launch（阴性对照 B1；无任何注入）

| 项 | 内容 |
|---|---|
| 前置门 | R1 过；Limbus 已装（S1）且 `resolve-activity` 可解析；**不加任何注入**（根隐藏栈 = 现态，12-25 factory reset 后应为空）；`device-lock` |
| 入口 | `r2.sh`（env：`APK_DIR=$ROOT/device/out/limbus-howto-20261205`，`INSTALL_APK=0` 若 S1 已装） |
| 判据 | **PASS-baseline** = `Kill Process` 计数 0 ∧ 存活 >60 s（`r2-survival.txt` 的 `observed_s≥60`/`survived_s>60`/`alive_at_end=yes`）∧ 新完整 `.hkr` `Root_Detection=0`；**FAIL-baseline** = 被 kill（`survived_s<60`）或 `Root_Detection=1` ⇒ **如实记录、不是实验失败**；同时落盘 `hackingDetectedTimeFromLaunch`、`.sealing_reports` 运行前后枚举差（只新增不删改） |
| 失败即停 | `APK_NOT_INSTALLED rc=3`；`resolve-activity` 不可解析；枚举出现删除/改写（说明被污染）→ 停 |
| 回滚 | 若我方装的 APK → `adb uninstall`；`.sealing_reports` **不动**；`rm -rf /tmp/limbus-rootcap` 收尾 |
| 需人动作 | 无（除 APK 裁定） |
| 阻塞 | R2 FAIL 时：是否继续调 root 隐藏（SUSFS 规则 / 隐藏管理器包 / 关 USB 调试）→ **需用户裁定**；不得在 FAIL 基线上做归因 |

### S6 R3 — ftrace（kprobe + uprobe + syscall enable）抓判定瞬间读取集

| 项 | 内容 |
|---|---|
| 前置门 | R2 有读数（PASS 或如实 FAIL 都可做，作阳性/基线样本）；`PREFLIGHT_OK`（`device-preflight.sh`）；`WRITE_PROBE_OK`（`--probe-write`，SELinux 写 tracefs 探针，须在 `--cleanup` 之后）；libc sha 相符；`buffer_size_kb` 默认 2048 / 硬上限 4096 KiB/CPU（`PITFALLS #843`） |
| 入口 | `r3.sh`（`SPEC_LOCAL` 硬编码老路径，见 §5；也可手工把 `device/out/limbus-rootcap-r121-20261217/probes-stock-r121.spec` push 到 `/tmp/limbus-rootcap/`）；kprobe 符号 fallback 表见 RUNBOOK §6；主机解析 `host-parse-trace.py`（先 `grep -E 'rcap_'` 过滤）、`host-diff-props.py` |
| 判据 | `--plan` rc=0；`--place` 出 `PLACED …`；`host-parse-trace.py` `verdict=OK`（`malformed_rows=0`）∧ `in_window>0` ∧ `non_app>0`；`trace-rcap.txt` 非空；`r3-props.txt` 有键集；`--cleanup` 出 `TRACE_CLEANED` ∧ `kprobe_events`/`uprobe_events` 字节 0 ∧ `tracing_on=0` |
| 失败即停 | `WRITE_PROBE_DENIED` → **停并上报**（`setenforce 0` 属设备写+改检测面，**不自行做**）；kprobe 符号内联/缺失 → 按 fallback 改 spec 副本重跑；`trace-rcap.txt` 空 ⇒ RED（探针没命中，不是 PASS）；`malformed_rows>0` ⇒ RED |
| 回滚 | `device-ftrace-rootcap.sh --cleanup`（缓冲回 16387）；删 `/tmp/limbus-rootcap` |
| 需人动作 | 无；若 SELinux 拦写 → 用户裁定（KSU sepolicy vs `setenforce 0` vs 弃该面） |
| 阻塞 | SELinux 对 tracefs 写**未取证**（最可能卡点）；`r3.sh` 硬编码老路径 |

### S7 R4 — `.sealing_reports` 全枚举 + 非 ptrace 内存 dump（+0.2…+2.8 s）+ U3/U5

| 项 | 内容 |
|---|---|
| 前置门 | `PREFLIGHT_OK`；`mem-access-probe`（读 `com.android.systemui` 的 `/proc/<pid>/mem` 1 页，看 SELinux ptrace 权限；信息性）；`device-lock` |
| 入口 | `r4.sh`（`host-scan-memory-strings.py` 老路径见 §5）；U3/U5 走 `u345-sample-blocks.sh U3U5`（或直接复用 R4 snapshot 的 `environ`/`mountstats` → `host-u345-classify.py u3-environ / u5-mountstats`） |
| 判据 | `sampler-rc=0`；`window-timing.txt` `verdict_line=WINDOW_OK` ∧ `elapsed_seen_to_dump_s ≤ 2.8`；`snapshot/status` `TracerPid: 0`（非 0 ⇒ 样本作废）；`regions/region_*.bin` 非空；`dump-plan.txt` `total_bytes ≤ 268435456`；`.sealing_reports` 前后枚举**只新增不删改**；新 `.hkr` 的 `Root_Detection`/`ErrCode`/`hackingDetectedTimeFromLaunch`；U3/U5 verdict 落盘（stock 预期 CLEAN） |
| 失败即停 | `WINDOW_MISSED rc=4`、`SAMPLE_RED rc=5`、`TracerPid≠0`、枚举出现删改；mem 读被 SELinux 拒（0 字节）→ **停并上报**（不自行 `setenforce 0`） |
| 回滚 | 只读 copy out；`rm -rf /tmp/limbus-rootcap`；`.sealing_reports` 永不写 |
| 需人动作 | 无 |
| 阻塞 | SELinux 对 `/proc/<pid>/mem` 读**未取证**；`r4.sh` 硬编码老路径 |

### S8 R5 单变量注入 / R6 修补（**全部需逐项批准**）

| 项 | 内容 |
|---|---|
| 前置门 | **已有 R2 PASS-baseline**（或用户明确接受在 FAIL 基线上做）；每项单独批准；每轮单变量 + 撤销回基线 + 阴性对照（只改无效项仍应被 kill） |
| 入口 | `gaming/limbus/reports/limbus-rootcap-plan-20261215.md` §4 的 R5a–R5f：`R5a` resetprop 单键 / `R5b` 单条 bind / `R5c` 单处 mountstats 源字段 / `R5d` 单包黑名单（阳性对照：`bin.mt.plus`、Lucky Patcher、`com.droidloom.*`）/ `R5e` environ（需 hook，自曝高）/ `R5f` `/proc/modules` 只读对照；R6 = droidloom 环境修（T57 推翻条件） |
| 判据 | 注入后 `Root_Detection` 0→1 ∧ `Kill Process` 出现 ∧ 存活变短；撤销回 0；`resolve-activity` 仍可解析（R6 附加门） |
| 失败即停 | 任一注入不可撤销（无 revert 路径）→ 不做；R2 无 PASS-baseline 且未获特批 → 不做 |
| 回滚 | resetprop revert / `umount` / `adb uninstall` / 逐字节 sha 还原（R6） |
| 需人动作 | 逐项批准（含是否装新模块） |
| 阻塞 | 全部待裁；且 R5 依赖 R2/R3/R4 有点位 |

---

## 4. 备份 / 回滚与「不可恢复」红线（当前值）

| 对象 | 现状备份（本轮只读核） | 回滚 |
|---|---|---|
| LUN0 GPT 主/备（18 项） | 12-25 `device/out/phase0-redeploy-20261224/lun0-{primary,backup}.bin`（`55c57bd7…`/`e9ffbb27…`；24576/20480 B）；12-21 `device/backup/android-root-wechat-20261221/pre/lun0-gpt-*.bin`（139264 B 整段） | 不写 LUN0 GPT（本路线无写面） |
| LUN4 GPT 主/备 | 12-25 `lun4-{primary,backup}.bin`；12-21 `lun4-gpt-*.bin` | 出砖态才用 `linux-gpt-apply.sh --lun 4 …`（12-25 切片） |
| `vbmeta_a` / `init_boot_a` | `p=419e01ac…` / `e8206b81…`（12-21、12-24 双份） | `--revert-preksu --apply` |
| `misc` head4k | `ad7facb2…`（全 0；12-21、`misc-head4k-before-clear-20261225.bin`） | 写回 pre（本路线不写） |
| `boot_b` / `linux17` | sha `d7265948…`；不备份（193 GiB） | **永不写**；任何写计划出现它们 = 直接拒绝 |
| 设备 `/tmp/limbus-rootcap` | — | `su -c "rm -rf /tmp/limbus-rootcap"` |
| `.sealing_reports` | — | **永不写/删**（只 `--enumerate-sealing` 只读拷出） |

**不可恢复 / 高危（历史实锤）**：`linux17` 被吞（3 次，原厂 GPT/`patch0`/`fastboot -w`）；`--set-active` 半完成态砖（2 次）；
`boot_b` 被写坏（Linux 生命线）；`fastboot getvar all | head` 打死 ABL USB 栈；`fsck.f2fs -l` 改镜像（12-25 又复现）；
`qdl reset` 报 `Command aborted`/USB 消失 = 停手请人物理断电（#949）。

---

## 5. 执行前必须做的主机侧小修（runblocks 路径漂移；零设备）

仓 12-21 分仓后 `device/out/limbus-rootcap-r121-20261217/runblocks/*.sh` 与
`device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh` 仍指旧路径。**不修就会在找到文件那一步失败**
（`bash -n` 是绿的，所以 `bash -n` 抓不到）。本轮只读核对结果：

| 文件:行 | 旧路径 | 现路径 | 能否 env 覆盖 |
|---|---|---|---|
| `r0-deploy.sh:9,10` | `$ROOT/patches-userland/limbus-rootcap-20261215` / `-r121-20261217` | `$ROOT/gaming/limbus/patches/…` | **能**（`R109`/`R121`） |
| `r1.sh:11` | `$ROOT/scripts/limbus-rootcap/host-r1-readonly.sh` | `$ROOT/gaming/limbus/scripts/limbus-rootcap/…` | **不能**（硬编码） |
| `r2.sh:13` | `$ROOT/out/limbus-howto-20261205` | `$ROOT/device/out/limbus-howto-20261205` | **能**（`APK_DIR`） |
| `r3.sh:9` | `$ROOT/out/limbus-rootcap-r121-20261217/probes-stock-r121.spec` | `$ROOT/device/out/limbus-rootcap-r121-20261217/probes-stock-r121.spec` | **不能**（硬编码） |
| `r3.sh:68,73` | `$ROOT/scripts/limbus-rootcap/host-parse-trace.py` | `$ROOT/gaming/limbus/scripts/limbus-rootcap/…` | **不能** |
| `r4.sh:74` | `$ROOT/scripts/limbus-rootcap/host-scan-memory-strings.py` | `$ROOT/gaming/limbus/scripts/limbus-rootcap/…` | **不能** |
| `u345-sample-blocks.sh:19` | `$ROOT/patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py` | `$ROOT/gaming/limbus/patches/limbus-rootcap-r127-20261217/…` | **不能**（硬编码） |
| 注释里的 `scripts/device-lock.sh` | `scripts/…` | `device/scripts/device-lock.sh` | — |

**建议（待批，本轮未改）**：在主机侧一次性把那 6 处硬编码改成新路径（`sed` 或补 `R109/R121/HOSTRC/DIR` 等 env 变量），
再跑一遍 `bash -n` + `sh -n`。在此之前，**不许**为了让脚本跑起来而在仓根造 `scripts/` `patches-userland/` `out/…` 软链
（会产生未纳管路径，违背分仓约定）。执行窗口若赶时间：`r1/r3/r4` 按 RUNBOOK §6 的手工等价命令做（那条路只依赖
`gaming/limbus/scripts/…` 与 `gaming/limbus/patches/…`，不受漂移影响）。

---

## 6. 失败分支速查（继承 RUNBOOK §10/§12，本轮只列要点）

- **libc sha 不符**（≠ `62aaee6b…c970`）：`adb pull` 该 libc → `device/out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh --from-libc` 重算 spec，
  **不得沿用旧偏移**（droidloom 那版 libc `ca50882f…` 的 `0x9e230/0x9e290` 与 stock 不可混用）。
- **kprobe 符号内联/缺失**：按 RUNBOOK §6 fallback（`__arm64_sys_openat` `+0(+8($arg1))` / `__arm64_sys_faccessat`；
  statx 面降为 `vfs_statx` 备选；全失败只留 `s:` 行 + 7 uprobe）。
- **`--app-match` 必传**（stock 上 comm 截成 `com.ProjectMoon`，默认 `LimbusCompany` 会漏）；`--app-pid` 用
  `device-window-sampler.sh --family-tids` 的 `tids`。
- **trace 行过滤**：先 `grep -E 'rcap_'`（`host-parse-trace.py` 不认 `sys_openat(dfd: …)` 形状，会进 `malformed_rows`）。
- **`su` 不通**：Manager 未授权 → 屏上「允许」（非新决策）；仍不行 → 停。
- **SELinux 拦 tracefs 写 / mem 读**：停 + 上报；候选项（KSU sepolicy / `setenforce 0` / 放弃该面）**全部需用户裁定**，
  `setenforce 0` 改变检测面，属最不可逆的一类。

---

## 7. 一页 checklist（执行窗口用；每段都持 device-lock）

```sh
cd /home/xuqianhui/y700-elden
export LC_ALL=C
export ROOT=/home/xuqianhui/y700-elden
export SERIAL=HA2EXB0E                       # 唯一 TB322FC；FORBIDDEN(vivo/P40) 永不传 -s
export PKG=com.ProjectMoon.LimbusCompany

# ---------- S0 只读现态对账（零写） ----------
device/scripts/device-lock.sh --status      # 期望 free
device/scripts/device-ctl who               # 现态：SSH 不通 + adb HA2EXB0E device = 正常（现态在 Android a 槽）
timeout -k 5 20 adb devices -l              # 只应见 HA2EXB0E device；禁向他人机发命令
device/scripts/device-lock.sh -w 600 bash -c '
  A="timeout -k 5 20 adb -s $SERIAL shell"
  $A "getprop ro.boot.slot_suffix; getprop ro.product.model; getprop ro.build.display.id; getprop ro.boot.veritymode; getprop ro.boot.verifiedbootstate; getprop ro.debuggable; getprop ro.force.debuggable; getprop ro.adb.secure; getprop sys.boot_completed; getenforce; uname -r"
  $A "pm path $PKG; cmd package resolve-activity --brief $PKG"
  $A "ls /data/adb 2>&1; which su; ls /sys/kernel/tracing 2>&1"
  $A "sha256sum /apex/com.android.runtime/lib64/bionic/libc.so"
'

# ---------- 主机侧小修（§5；待批）----------
# sed -i …（6 处硬编码） → for f in device/out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f"; done

# ---------- S1 装 APK（需批准 U-APK）----------
# sha 先核：base 32cbf497…9d22da + split ce2c8ca3…f4e8aa（device/out/limbus-howto-20261205/40-apk-sha.txt）
device/scripts/device-lock.sh -w 600 bash -c '
  timeout -k 5 300 adb -s $SERIAL install-multiple -r \
    $ROOT/device/out/limbus-howto-20261205/base.apk \
    $ROOT/device/out/limbus-howto-20261205/split.arm64_v8a.apk
  timeout -k 5 60 adb -s $SERIAL shell pm path $PKG
  timeout -k 5 60 adb -s $SERIAL shell cmd package resolve-activity --brief $PKG
'

# ---------- S2 刷 KSU（需批准 U-FLASH + 重启 + 若同意 U-EDL）----------
timeout -k 5 30 adb -s $SERIAL reboot bootloader
device/scripts/device-lock.sh -w 1800 bash -c '
  timeout -k 3 10 fastboot devices                       # 只应见 HA2EXB0E fastboot
  timeout -k 3 8  fastboot -s $SERIAL getvar current-slot   # a
  timeout -k 3 8  fastboot -s $SERIAL getvar unlocked       # yes
  timeout -k 3 8  fastboot -s $SERIAL getvar product        # TB322FC   （禁 getvar all | head）
  ( cd $ROOT/device/out/android-root-20261119 && sha256sum -c SHA256SUMS )   # 8/8
  SERIAL=$SERIAL bash $ROOT/Android/scripts/android-ksu-flash.sh --dry-run   # 期望 GPT-GUARD PASS 4 行
  SERIAL=$SERIAL bash $ROOT/Android/scripts/android-ksu-flash.sh --apply     # 只写 vbmeta_a + init_boot_a
'   # 启动后：装 Manager v3.4.2 → Working → 屏上授 shell → adb shell su -c id = uid=0

# ---------- S3–S7（R0→R4）----------
export OUT=$ROOT/device/out/limbus-rootcap-r121-20261217/run-$(date +%Y%m%d-%H%M%S)
export R109=$ROOT/gaming/limbus/patches/limbus-rootcap-20261215
export R121=$ROOT/gaming/limbus/patches/limbus-rootcap-r121-20261217
export APK_DIR=$ROOT/device/out/limbus-howto-20261205
mkdir -p "$OUT"
# R0
device/scripts/device-lock.sh -w 1800 bash -c "$(cat $ROOT/device/out/limbus-rootcap-r121-20261217/runblocks/r0-deploy.sh)"
# R1（+U4）——若未改 §5 硬编码，按 RUNBOOK §4 手工等价命令做
device/scripts/device-lock.sh -w 1800 bash -c "$(cat $ROOT/device/out/limbus-rootcap-r121-20261217/runblocks/r1.sh)"
# R2（基线；若 S1 已装则 INSTALL_APK=0；APK_DIR 已 export）
device/scripts/device-lock.sh -w 1800 bash -c "$(cat $ROOT/device/out/limbus-rootcap-r121-20261217/runblocks/r2.sh)"
# R3（ftrace）
device/scripts/device-lock.sh -w 1800 bash -c "$(cat $ROOT/device/out/limbus-rootcap-r121-20261217/runblocks/r3.sh)"
# R4（mem dump + sealing + U3/U5）
device/scripts/device-lock.sh -w 1800 bash -c "$(cat $ROOT/device/out/limbus-rootcap-r121-20261217/runblocks/r4.sh)"

# ---------- 收尾 ----------
timeout -k 10 120 adb -s $SERIAL shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --cleanup"'
timeout -k 5 60  adb -s $SERIAL shell 'su -c "rm -rf /tmp/limbus-rootcap"'
# 回退 root（需要时）：SERIAL=HA2EXB0E bash Android/scripts/android-ksu-flash.sh --revert-preksu --apply
```

---

## 8. 需用户批准 / 裁定的动作清单（最小闭环 = 标 ✅ 的 6 项）

| # | 项 | 为什么必须用户裁 | 最小闭环需要？ |
|---|---|---|---|
| U-APK | 用仓内 `device/out/limbus-howto-20261205/{base.apk,split.arm64_v8a.apk}`（1.118.0，sha 已钉）装到 a 槽 | 往设备装包；APK 来源属 12-20 就开着的开放项；12-25 factory reset 后设备上没有它 | ✅ |
| U-ADB | 允许只读 adb 现态对账（S0） | 设备访问（只读零写） | ✅ |
| U-REBOOT | 允许 `adb reboot bootloader`（当前在 Android a 槽 → 进 fastboot 必重启） | 重启；会断 adb/屏幕；窗口需人在场 | ✅ |
| U-FLASH | 允许 `android-ksu-flash.sh --apply`：仅写 `vbmeta_a`（`5d93ba43…`）+ `init_boot_a`（`e30ce75d…`） | 刷写分区（虽只 a 槽 boot 链两件、Flags=1、Rollback=0 可自由回退） | ✅ |
| U-MGR | **KernelSU-Next Manager v3.4.2 APK 取件**（仓内无；需从 GitHub Release 取或用户提供）+ 安装 | 现行资料只有 `ksud`/`kernelsu.ko`（v3.4.2）在 `device/out/android-root-20261119/tools/`，Manager APK 缺；`su` 授权与「Working」判据都要它 | ✅ |
| U-SU | 屏上给 shell 授 root（Manager 弹窗/里点「允许」） | 只能在屏上点（现场无 ADB 时无法代做） | ✅ |
| U-EDL | 是否允许一次 EDL 只读备份（`--backup-only --apply`）+ 写后 EDL 读回 | EDL 往返 1–2 min 且有恢复成本；12-21/12-24 已有等价 pre 备份（在机值同 sha）⇒ 可跳过；跳过则写后判据只靠 getprop | —（建议：可跳；若不同意 EDL 就不做） |
| U-GPT | GPT canonical 口径：把 canonical 固化为 18 项双轨（用 12-25 dump），或把 Denial 16 项标注历史并给 `elden-gpt-guard.py` 加 `restore` 硬门 | 改/不改护栏属接口决策；**不裁也不阻塞 §2b**，但必须明确「禁止任何 Denial `restore*`」 | —（不阻塞；需知会） |
| U-DBG | `vendor_a` 3 个 debug 块是否回退 | 用户 12-25 已口径：**等遇问题再处理**（升级系统不需要）⇒ 默认**保留**；若 R2 检出/或要最干净 stock 基线再回退（回写 `debug-patch/pre/{vendor_a_15007,15009,86355}.bin`，走真实 LP extents；回写后 adb 可能停） | —（默认保留） |
| U-FIX | 主机侧修 §5 的 6 处硬编码 runblock 路径（零设备、只改主机脚本） | 改仓内脚本（但不改语义）；不改则 r1/r3/r4 与 U4 采样会找不到文件 | ✅（建议一并批） |
| U-R2FAIL | 若 R2 FAIL（KSU 被检出）：是否继续调 root 隐藏（SUSFS 规则 / 隐藏管理器包 / 关 USB 调试） | 产品/路线决策；NeoZygisk #110 只是未确认外证 | 事后 |
| U-SELINUX | 若 SELinux 挡 tracefs 写或 `/proc/<pid>/mem` 读：KSU sepolicy vs `setenforce 0` vs 弃该面 | `setenforce 0` 改检测面且是设备写；KSU 规则改动也需批准 | 事后 |
| U-R5 | R5a–R5f 单变量注入 / R6 droidloom 环境修 | 逐项设备写 + 须有 PASS-baseline | 事后 |

---

## 9. 本轮主机侧验证（[实测-本轮]，零设备）

| 项 | 命令 | 结果 |
|---|---|---|
| 套件自测 | `sh gaming/limbus/scripts/limbus-rootcap/run-selftests.sh /tmp/limbus-selftest-route20261225` | **OVERALL PASS**（6 脚本；89/89） |
| r121 设备脚本自测 | `sh gaming/limbus/patches/limbus-rootcap-r121-20261217/device-preflight.sh --self-test` / `device-window-sampler.sh --self-test` | **14/14** / **21/21** PASS |
| r127 分类器自测 | `python3 gaming/limbus/patches/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test` | **22/22** PASS |
| 三包 sha | `( cd gaming/limbus/patches/<pkg> && sha256sum -c SHA256SUMS )` | **20/20 / 4/4 / 2/2** OK |
| runblocks 语法 | `for f in device/out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f"; done` | 5/5 OK（**但路径漂移 `bash -n` 抓不到，见 §5**） |
| KSU 套件 sha | `( cd device/out/android-root-20261119 && sha256sum -c SHA256SUMS )` | **8/8 OK** rc=0 |
| KSU 件 AVB | `avbtool verify_image --image <ln init_boot_ksu.img → init_boot.img>`；`avbtool info_image --image vbmeta_a_root.img` | `vbmeta: Successfully verified footer and NONE vbmeta struct` + `init_boot: Successfully verified sha256 hash … 2945024 bytes`；pubkey sha1 `2597c218…`、`Flags: 1`、`Rollback Index: 0` |
| GPT 现盘解析 | `python3 Android/scripts/elden-gpt-guard.py list --main device/out/phase0-redeploy-20261224/lun0-primary.bin` | `nents=32`、18 条有效、`linux17` 193 GiB |
| GPT 护栏 DRIFT 复现 | 同上 `check --main … --backup …` | `DRIFT`（missing denial / extra linux17,pstoredump,rawdump / changed 3） |
| §2b 期望值实算 | `(last-first+1)*4096` on 12-25 dump | 4/4 与 `android-ksu-flash.sh §2b` 相同 |
| `boot_a` attr | 解析 `lun4-primary.bin` flags（byte6） | `boot_a=0x62`（bit7=0 可引导）、`boot_b=0x77` |
| 12-21/12-24 备份值 | `sha256sum` 关键件 | `vbmeta_a=419e01ac…`、`init_boot_a=e8206b81…`（与 `02-partition-sha.txt` 同） |
| KSU Manager 件 | 仓内 `device/out/android-root-20261119/`、`~/` 已知目录 | **无 APK**（缺件） |

---

## 10. 未解 / 未证实 / 未上机（不得当结论）

1. **KSU root 在 a 槽 ZUXOS** [未证实]：12-17 只到 recovery（根因 = 坏 capex，已 12-25 修）；12-21 手册未执行；12-25 未刷过。
2. **SELinux 对 tracefs 写 / `/proc/<pid>/mem` 读** [未取证]：R3/R4 最可能卡点。
3. **R2 在 KernelSU 下的判词** [未证实]：外证 NeoZygisk #110（KSU 被同款游戏检出）是报告者猜测、未获维护者确认 ⇒ 允许 FAIL，如实记。
4. **KernelSU-Next Manager v3.4.2 APK 来源** [缺件]：仓内只有 `ksud`/`kernelsu.ko`，无管理端 APK。
5. **GPT canonical 口径** [未解]：见 §2.3（不阻塞 §2b，但禁 Denial `restore*`）。
6. **`vendor_a` 3 个 debug 块的检测面影响** [未解]：现态已裁定保留；它改 vendor `build.prop` + `init.qcom.usb.rc`（运行期 `ro.adb.secure` 仍=1）。
7. **`boot_b` attr byte6 现为 `0x77`**（`Android/docs/android-device-layout.md §4.3` 记原厂 `0xf3`）[未解释]：本轮只记录，不写、不动。
8. **清单条目集与 Android 侧摘要不一致** [未解]：12-25 dump 的 18 项里**无 `eldenesp`**，`linux17` 直抵 `123871226`（193 GiB）、`pstoreblk` 在 `5970344..5972391`；而 `Android/docs/android-device-layout.md §3.1/§3.2` 写的是「`eldenesp` idx17、`linux17 …123609082`（192 GiB）」。本轮只按 12-25 dump 记账（它是 12-25 当日实测读数），不动；任何写表/写盘前必须现 dump 现查（AGENTS）。
9. **本次采集的产物落盘位置**：`device/out/limbus-rootcap-r121-20261217/run-<ts>/{r0..r4}/`（`device/out` 不入 git），收尾按 RUNBOOK §1 #4 拷 `reports/artifacts/`；本轮未创建。

---

## 11. 关联件索引（只读指针）

| 件 | 用途 |
|---|---|
| `device/out/limbus-rootcap-r121-20261217/RUNBOOK.md` | R0–R4 执行单（判据/fallback/回滚/待裁） |
| `device/out/limbus-rootcap-r121-20261217/runblocks/r{0-deploy,1,2,3,4}.sh` | 命令块（**路径漂移见 §5**） |
| `device/out/limbus-rootcap-r127-20261217/{u345-sample-blocks.sh,u345-baseline-matrix.tsv,rootcap-run-master.tsv}` | U3/U4/U5 采样与判读表 |
| `gaming/{scripts/limbus-rootcap,patches/limbus-rootcap-*}` | 套件与三包（**12-21 后的唯一真身**） |
| `Android/scripts/android-ksu-flash.sh` | 刷/回退 KSU（默认 dry-run；§2b GPT 护栏已对齐 18 项） |
| `device/drafts/android-root-wechat-20261221/RUNBOOK.md` | KSU 用户自执行手册（**§0 前提已被 12-25 推翻：a 槽已进桌面**） |
| `device/out/android-root-20261119/{MANIFEST.md,SHA256SUMS,flash-dryrun-20261119.txt}` | KSU 套件交付件/回退件/校验 |
| `device/backup/android-root-wechat-20261221/pre/`、`device/backup/HA2EXB0E-16+512/redeploy-20261224/pre/` | 写前备份（`vbmeta_a`/`init_boot_a` 等） |
| `device/out/limbus-howto-20261205/{base.apk,split.arm64_v8a.apk,40-apk-sha.txt}` | Limbus 1.118.0（sha 已钉） |
| `Android/android-aslot-redeploy-20261225.md` | 12-25 现态与根因（权威一手） |
