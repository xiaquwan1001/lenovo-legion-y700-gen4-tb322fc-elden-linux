# Android 启动问题：历史时间线 + GPT 分区大小/label 对账（r111 lane A，2026-12-15）

> 工单：Android 启动问题调查——先从历史找资料，再查是不是 **GPT 分区大小**或 **label** 改动。
> 口径：**只读调查、零设备写、零重启、不重跑 r110 的 a 槽实验**。设备侧只做两轮只读 `dd if=` 读取（共 6 次，持 `scripts/device-lock.sh`）。
> 设备 U2 `HA2EXB0E` 全程在线 Linux `_b`（`boot_id b6eabae0…` = r110 收尾同一发，`uname -r 7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`）。
> 产物：`out/android-gpt-audit-r111-20261215/`（脚本 + dump + diff 矩阵）、`reports/artifacts/android-gpt-audit-r111-20261215/`（本报告引用的机器可读件）。

---

## 0. 直接结论（先看这 8 行）

| # | 问题 | 结论 | 等级 |
|---|---|---|---|
| 1 | **Android 相关分区的 GPT `label`（分区名）现在/近 1 个月是否被改过？** | **没有。** 自 2026-11-17 19:2x 写回原厂 GPT 之后，所有落盘 dump（11-17 22:07 / 11-18 19:09 / 11-18 20:09 / 11-19 / 11-20 / 11-21 / 12-14 / r110 / 现态 17:31）里 `super`/`userdata`/`metadata`/`vbmeta_system_a|b`/`boot_a`/`dtbo_a`/`vendor_boot_a`/`init_boot_a` 等**名字全等于 stock**。唯一有改名的时段 = **11-16 夜~11-17 18:53 的「GPT-minimal」态**（`super→elden-super`、`userdata→elden-data`），那正是 ABL `Device Error` 起不来的时段，11-17 19:2x 已修掉。 | 实测 |
| 2 | **Android 相关分区的 GPT `大小`是否被改过？** | **`userdata` 是**：`5972392..123871226`（449.748 GiB，stock 补丁态）→ **`5972392..73277434`（256.748 GiB）**，发生在 **2026-11-18 20:09** 把旧表 `gpt_post-surgery_main0`（sha `80ab46e5…`）写回 LUN0 时（尾部让出 `linux17 73277435..123871226` 193 GiB）。**`super`(90504..5857671, 22.0 GiB)/`metadata`/`vbmeta_system_*`/LUN4 全部 78 项**的起止与大小从 stock 到现态**从未变过**。另：12-14 的 `pstoreblk` 手术把 `pstoredump` 128→120 MiB + 新增 `pstoreblk` 8 MiB（不属 Android 启动链）。 | 实测 |
| 3 | **`userdata` 变小是不是「Android 起不来」的起因？** | **不成立为「首次失败」的原因**：11-18 的两次成功（`boot_completed=1`）与紧接着 **wipe 后卡动画**（首次失败，≤19:35）**用的是同一张 GPT**（11-18 19:09 / 19:59 两份 dump 同为 stock-补齐 `a463f39e`）；`userdata` 缩小发生在 20:09，**晚于**首次失败。但 **11-18 20:09 之后的所有失败样本都在「userdata=256.748 GiB + linux17 在表」的 GPT 下**，而全部成功样本都在「userdata=449.748 GiB、无 linux17」下 ⇒ 作为二次因素**不能靠只读排除**（见 §5 未取证边界）。 | 实测 + 边界 |
| 4 | **有没有「Android 相关 GPT 改动与成败共变」的项？** | 结构面共变项只有两条：**(a)** 11-17 19:2x 之前 `elden-super/elden-data` 改名（共变：改名前 Device Error，改回原厂后能起）；**(b)** 11-18 20:09 起 `userdata` 缩小 + `linux17` 入表 + `vbmeta_system_a/b` 的 type GUID 换边（时间上晚于首次失败，但与 11-19 之后全败共变）。**另有一条「非大小/非 label」的 GPT type GUID 共变项**见 #5。 | 实测 |
| 5 | **★ 新发现（non-label/non-size）：当前 LUN4 的 type GUID 摆位 = b 侧合法、a 侧不合法** | 现态 `boot_a.type == abl_a.type == 77036cd4…`（**相等**）；`boot_b.type=20117f86… ≠ abl_b.type=bd6928a1…`。按 ABL 源码判据（`ValidateSlotGuids`：`boot_<slot>` 与 `abl_<slot>` 的 PartitionTypeGUID 相同 ⇒ `EFI_DEVICE_ERROR` / 日志 `BootableSlot _x does not have valid guids`，`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md` §2.5），**这等于「a 槽在 GUID 判据上非法、b 槽合法」**。该摆位在 **11-20 22:08 → 22:35 之间**被翻到 b 侧（`fastboot --set-active=b` 半完成 + `out/gpt-slotfix-20261120/lun4_main.bin` 只补 active 位），并一直保持到现在（11-21 16:49 dump、r110 pre、现态均同）。**11-21 H5 三发与 r110 E1/E3 都是在「a 侧 GUID 非法」下用 `qbootctl -s a`（不搬 GUID）切槽的**。而 11-18 成功态、11-20 11:35 那一发是「a 侧 GUID 合法」。⇒ 这条是「GPT 类型 GUID」而非大小/label 的差异，且与 11-21/r110 的 a 槽失败共变；**它与 r110 报告 §0.1 写的「`boot_a` guid ≠ `abl_a` guid ✅」矛盾，r110 该行应更正**。但 11-20 11:35 在 a-GUID-合法下也失败过 ⇒ 它不能解释全部 a 槽失败。 | 实测（判据=源码记录）；因果**未取证** |
| 6 | **会不会影响 ABL→kernel cmdline（`androidboot.*`）？** | 现有 GPT 改动里**没有**任何一项进入 cmdline 生成输入：`androidboot.slot_suffix` 由「active 槽」决定（现态 `_b`，r110 测 `/proc/cmdline` 实证）；改名/缩小/加分区都不改 slot 名与 active 语义；`super` 几何/LP `block_devices.size`（22 GiB 整分区）未动。**边界**：**没有任何一发 a 槽 Android 内核的 cmdline 样本**（a 槽 USB 零枚举、无 logcat），所以「a 槽 cmdline 长什么样、是否含旧的 label 串」**未取证**。 | 实测 + 边界 |
| 7 | **会不会影响 fstab 的 label 解析？** | **不会（现态）**。原厂 `vendor_boot_a` 内 `first_stage_ramdisk/fstab.qcom` 实测用 `/dev/block/by-name/<label>`（ueventd 从 GPT 分区名生成）与 `slotselect`（追加 `_a`），列名 = `boot/init_boot/vendor_boot/dtbo/recovery/metadata/userdata/persist/lenovocust/misc/modem/dsp/bluetooth/qmcs/spunvm`，**全部在现态 GPT 里按原名存在**（见 `vendor_boot_a-first-stage-fstab.qcom`）。fstab **不写死任何大小**。唯一对不上的历史时段仍是 11-17 之前的改名（`super/elden-super`、`userdata/elden-data`）。 | 实测 |
| 8 | **当前 /data 的 fs 尺寸是否与缩小后的 `userdata` 冲突？** | 不冲突：现 `/data` = f2fs `block_count 67305043`（= 现 `userdata` 扇区数 + 0，r110 §1 实测），是 11-19 21:16 在缩小后分区上 `mkfs.f2fs` 出来的。11-18 19:09 之前那套「按 449.748 GiB 格式化」的旧 `/data` 在 20:09 缩小**之前**就已被 wipe，**不存在「大 fs 挂小分区」的实测样本**（若存在，理论上 f2fs 会因 `block_count > 设备尺寸` 拒挂 —— **未取证**，只作下一步注意项）。 | 实测 + 边界 |

---

## 1. 一页历史时间线（Android 起得来 / 起不来 × 当次 GPT 状态）

> 「GPT 状态」列 = 该时点最近一次落盘 dump 的 sha256 前 8 位（LUN0 / LUN4）+ 一句话；dump 全表见 §2，sha 全表见 `gpt-dump-sha256.txt`。
> 「stock-512G」= 官方 `gpt_main0.bin`（sha `6cf48fe0…`，未补丁 234 GiB 档）经 `patch0.xml`（`NUM_DISK_SECTORS-6`）补到 512 GiB 容量档后的形态 = `edl-20261118/gpt0-primary.bin`（sha `a463f39e…`，16 项，`userdata 5972392..123871226`），逐字段只差 `userdata` 的 end/头里的 `last_usable`/`alt_lba`（`diffall.txt` 第 1 组）。

| # | 时间（2026） | 事件 | Android 结果 | 当次 GPT 状态（LUN0 / LUN4） | 证据指针 |
|---|---|---|---|---|---|
| 1 | 10-03 18:5x | 首次手术：`userdata` 449.748→256.748 GiB、加 `linux17` 193 GiB（idx16） | 未测（当时主线 Linux） | `gpt_new/post-surgery_main0` `80ab46e5…`（17 项；`super`/`userdata` 名未改） | `DEVICE/README.md` §2.5、`TASKS/G1.md:20`、`backup/HA2EXB0E-16+512/gpt_post-surgery_main0.bin` |
| 2 | 10-25 → 10-31 | f2fs 迁移（`linux17` 96G+`linux18`）→ 删 `linux18` 并回 `linux17` | 未测 | `gpt-20261025/main0` `52076e29…`（17 项）、`gpt_before-esp-20261108-0934_primary.bin` `4c01d222…`（`linux17` 192G） | `dump-inventory-all.txt`；`DEVICE/README.md` §2.5 |
| 3 | 11-08 09:34 | 尾部纯追加 `eldenesp` 512 MiB（idx17） | 未测 | 18 项（`linux17` 192G + `eldenesp`） | `archive/20261219-reports-old/uefi-grub-esp-handoff-wall-20261108.md`；`gpt_before-esp-20261108-0934_primary.bin` |
| 4 | 11-16 夜~11-17 18:53 | **GPT-minimal**：`super→elden-super`、`userdata→elden-data`（type 改 Linux filesystem），`pstoredump` 未改名（实测 idx14 label 仍 `pstoredump`；`bl-stuck-20261118-forensics.md:12` 原文有误），`linux17` 192G + `eldenesp` | ❌ **起不来（ABL 级）**：`continue`/`boot` 全 `Device Error` / `Load Error`；无段级 logfs | LUN0 18 项 **带改名** `985be289…`；LUN4 `ed56f1da…`（a 侧 GUID 合法，属性 22 项非 stock） | `archive/20261219-reports-old/bl-stuck-20261117-device-window.md` §1/§10；`archive/20261219-reports-old/bl-stuck-20261118-forensics.md` §2.1/§2.2；`reports/artifacts/bl-stuck-20261118/edl-read/gpt0-primary.bin`、`reports/artifacts/uefi-slotboot-20261101/lun4-gpt-primary-raw.bin` |
| 5 | 11-17 19:2x | **T1**：只写 88 KiB GPT（LUN0+LUN4 主备表+patch），镜像/固件零改动 | ⚠→✅ 现象变为「ABL 真启动」：解锁警告→logo→黑屏；`slot-successful:a` 由 no→yes | 回到 stock：LUN0 `a463f39e…`（16 项）/ LUN4 `ee0d8550…`（= 官方 `gpt_main4` **逐字节**） | `archive/20261219-reports-old/bl-stuck-20261118-forensics.md` §7.1/§7.2 |
| 6 | 11-17 20:02–20:04 | 整包原厂线刷 + `fastboot -w` 后启动 | ✅ **完全启动**：ZUXOS 1.5.10.259 / Android 16 / slot `_a` / `sys.boot_completed=1` | 同上（stock） | `archive/20261219-reports-old/bl-stuck-20261118-forensics.md` §7.1（:195-203） |
| 7 | 11-17 22:07 | EDL 六 LUN 落盘（T1 之后现态） | — | LUN0 `a463f39e…` / LUN4 `ee0d8550…`；LUN1/2/3/5 = 官方 `gpt_main*` 逐字节相同 | `backup/HA2EXB0E-16+512/edl-20261118/` |
| 8 | 11-18 19:0x | v1 `super_min` 上机 + **旧（未 wipe）`/data`** | ✅ **两发 `sys.boot_completed=1`** | LUN0 19:09 dump `a463f39e…`（**仍 stock 16 项、userdata 449.748 GiB**）；LUN4 19:09 dump `8f7c4f4a…`（a 侧 GUID 合法 `boot_a=20117f86…`，仅 `boot_b` 0xf3→0xf2） | `out/edl-supermin-20261118/gpt0-main.bin`、`gpt4-main.bin`；`archive/20261219-reports-old/android-slim-v2-20261119.md:104,165`；`archive/20261219-reports-old/best-state-and-gap-20261122.md:74` |
| 9 | 11-18 ≤19:35 | **wipe `/data` 后**首启 | ❌ **卡 ZUXOS 动画**（bootanim 第三段循环；首次失败） | **与 #8 同一张表**（19:09 与 19:59 两份 dump 都是 `a463f39e` / `8f7c4f4a`） | 提交 `ed8835a891`（11-18 19:35 提交信息「未结：wipe 后卡 ZUXOS 动画」）；`archive/20261219-reports-old/android-slim-v2-20261119.md` §0-5 |
| 10 | 11-18 19:59–20:02 | 为恢复 Linux 落盘/查表（`out/linux-restore-20261119/`） | — | LUN0 `a463f39e…` / LUN4 `8f7c4f4a…`（**仍 stock**） | `out/linux-restore-20261119/gpt0-primary.bin`、`gpt4-primary.bin` |
| 11 | **11-18 20:09** | EDL 写 `gpt_post-surgery_main0.bin`（`80ab46e5…`，= 10-03 那张表）到 LUN0 | —（写后即失败态） | **↯ LUN0 变更**：`userdata` end 123871226→**73277434**（449.748→**256.748 GiB**）、**+`linux17` 193 GiB**、`vbmeta_system_a/b` type GUID 换边 + attrs 0x04→b 侧 active；LUN4 未动 | `backup/HA2EXB0E-16+512/edl-apply-readback-20261118-200922/{qdl.log,gpt0-primary.bin,gpt0-backup.bin}`（`qdl.log` 记 `flashed ".../gpt_post-surgery_*"`） |
| 12 | 11-19 19:5x–21:3x | v3 slim 上机 3 发（`super` 写/读回，coexist-check rc=0） | ❌ 3 发未进桌面（**2 发被 BCB `boot-recovery`/`bootonce-bootloader` 污染**；1 发「卡动画」） | LUN0 17 项（`super 90504..5857671` / `userdata 5972392..73277434` / `linux17 73277435..123871226`，与 11-21 forensics dump `755609da…` 同布局）；**11-19 那份六 LUN dump 已被 `out/` 清理（未取证）** | `archive/20261219-reports-old/android-slim-v3-20261119.md` §0-1/§4/§7；`reports/artifacts/android-a-slot-forensics-20261121/gpt0-primary-lba0-33.bin` |
| 13 | 11-20 11:35–11:50 | S1：清 BCB → 修 `boot_a` 属性 → `qbootctl -s a` → reboot | ❌ 失败回落 `_b`；`boot_a` 属性被 ABL 写成 `0x82` | LUN0 17 项；LUN4 22:08 dump `78bb07f0…`：**a 侧 GUID 合法**（`boot_a=20117f86… ≠ abl_a=bd6928a1…`）、`boot_a=0x82(unbootable)` | `archive/20261219-reports-old/android-a-slot-attempt-20261120.md` §1-3；`backup/HA2EXB0E-16+512/edl-20261120-2208/gpt4-primary.bin` |
| 14 | 11-20 22:30–22:38 | `fastboot --set-active` 半完成 → `out/gpt-slotfix-20261120/flip_active.py` 只补 active 位并写 LUN4 | （b 槽恢复 Linux 直启） | **↯ LUN4 type GUID 翻到 b 侧**（22:35 dump `72992cb0…` 已翻；22:38 写 `0319d383…`）：`boot_a=abl_a=77036cd4…`（**a 非法**），`boot_b=20117f86…`/`abl_b=bd6928a1…`（b 合法），active=b | `out/gpt-slotfix-20261120/flip_active.py` 头注；`backup/.../edl-20261120-2235/gpt4-primary.bin`；`edl-apply-readback-20261120-223802/{qdl.log,gpt4-primary.bin}` |
| 15 | 11-21 09:17 / 14:19–14:2x | S1 复测 + **H5 三发**（原厂/自签 `vbmeta_a` × ext4/f2fs 空 `/data`） | ❌ 三发现象逐字相同（BL 警告→黑屏→崩溃警告→回落 `_b`）；09:17 那发落 recovery | LUN0 17 项（11-21 forensics `755609da…`，`vbmeta_system_a` type 回到 `1344859d…`）；LUN4 **a 侧 GUID 非法**、b 侧合法（同 #14，`ae78b697…` 16:49 readback） | `archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §0/§2；`archive/20261219-reports-old/android-a-slot-laneC-20261121.md` §0/§A |
| 16 | 11-21 15:21–16:39 | 又调 `fastboot --set-active` → 半完成态 | ❌ 砖：ABL `ValidateSlotGuids: BootableSlot _b does not have valid guids` → 掉 fastboot | 同 #14（b 侧合法后被 `--set-active` 搬走 → 修回） | `archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md` §1-§2.5 |
| 17 | 12-14 | `pstoreblk` 手术：`pstoredump` 128→120 MiB + 新 `pstoreblk` 8 MiB（LUN0 idx14/17） | 未测（与 Android 无关） | LUN0 **18 项**（`pstoreblk` 加入）；其余 24 条目逐字节不变（跨 LUN 只动 LUN0） | `reports/pstore-blk-partition-20261214.md:12-13`；`backup/HA2EXB0E-16+512/gpt-20261214/gpt_main0.bin`（手术前 17 项） |
| 18 | 12-15 16:06–16:23 | r110 E1/E3（a 槽两发，`qbootctl -s a`；E3 换 `console=ttyGS0` boot_a） | ❌ 两发失败回落 `_b`（a 尝试期 USB 零枚举；回落 seg0 只有 `_b`） | LUN0 18 项；LUN4 r110-pre `774a32d1…`：**a 侧 GUID 非法**；仅 `boot_a` 属性动过（0x22→0x7a→0x82→0x20） | `reports/android-a-slot-r110-20261215.md` §1/§2/§3/§6；`backup/android-a-slot-r110-20261215/pre/lun4-gpt-primary.bin` |
| 19 | 12-15 17:02 / 17:31 | 本轮只读采/复核现态 GPT | —（设备仍 Linux `_b`） | LUN0 `813c7b97…`（主）/`bd68a833…`（备）18 项；LUN4 `e91b5bff…`（主）/`1c5ce31c…`（备）78 项；主备条目全字段一致 | `out/android-gpt-audit-r111-20261215/{live-*.bin,verify/*.bin}` |

**一句话读表**：Android 真正起得来的 3 发（11-17 20:02 + 11-18 19:0x×2）**全部**在「LUN0 = stock 16 项 / `userdata 449.748 GiB` / 无 `linux17`，LUN4 = **a 侧 GUID 合法**」之下；11-18 19:35 之前的首败（wipe 后卡动画）**仍在同一张表下**；之后的全部失败发生在「LUN0 17/18 项（`userdata` 256.748 GiB + `linux17`）」下；11-20 22:35 之后又叠加了「**LUN4 b 侧 GUID 合法、a 侧非法**」。

---

## 2. GPT 逐分区差异表（LUN0 18 项 + LUN4 78 项）

- 状态列：**stock** = 官方补丁态（LUN0=`edl-20261118/gpt0-primary.bin` `a463f39e…`；LUN4=官方 `gpt_main4.bin` `ee0d8550…`）；**11-18成功** = `out/edl-supermin-20261118/gpt{0,4}-main.bin`（`a463f39e…` / `8f7c4f4a…`）；**11-20 22:08** = `edl-20261120-2208/gpt{0,4}-primary.bin`（`27b429fa…` / `78bb07f0…`）；**现态** = `verify/lun{0,4}-primary.bin`（17:31 只读复采，`813c7b97…` / `e91b5bff…`）。
- 列内 `★` 标记 = 该字段与该表 **stock** 列不同：`geom★`（起止/扇区/大小）、`type★`、`uniq★`。`attrs` 写 `tries / active+successful+unbootable` 解码（byte[6]：bit2=active 0x04、bit6=successful 0x40、bit7=unbootable 0x80、bits5..3=tries）。
- 生成器：`out/android-gpt-audit-r111-20261215/mktables.py` → `tables.md`；全字段 diff 原文：`gpt-diff-matrix.txt`。

### 2.1 LUN0（userdata/super/metadata/vbmeta_system/pstore…）

| idx | label | start..end | sectors | size | type GUID | unique GUID | attrs[stock] | attrs[11-18成功] | attrs[11-20 22:08] | attrs[现态 17:31] |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 | `proinfo` | 6..773 | 768 | 0.003 GiB | `1dfd76d9` | `9b200d1a` | tries=0 | tries=0 | tries=0 | tries=0 |
| 1 | `lenovolock` | 774..901 | 128 | 0.0 | `cbfb84fe` | `1ef83419` | tries=0 | tries=0 | tries=0 | tries=0 |
| 2 | `lenovocust` | 902..77701 | 76800 | 0.293 GiB | `af02cee5` | `fe2cfdb8` | tries=0 | tries=0 | tries=0 | tries=0 |
| 3 | `lenovoraw` | 77702..81797 | 4096 | 0.016 GiB | `5594c694` | `82a2daac` | tries=0 | tries=0 | tries=0 | tries=0 |
| 4 | `ssd` | 81798..81799 | 2 | 0.0 | `2c86e742` | `3cdb191f` | tries=0 | tries=0 | tries=0 | tries=0 |
| 5 | `persist` | 81800..89991 | 8192 | 0.031 GiB | `6c95e238` | `ab212152` | tries=0 | tries=0 | tries=0 | tries=0 |
| 6 | `misc` | 89992..90247 | 256 | 0.001 GiB | `82acc91f` | `5224f8c3` | tries=0 | tries=0 | tries=0 | tries=0 |
| 7 | `keystore` | 90248..90375 | 128 | 0.0 | `de7d4029` | `9c8b1911` | tries=0 | tries=0 | tries=0 | tries=0 |
| 8 | `frp` | 90376..90503 | 128 | 0.0 | `91b72d4d` | `808f7220` | tries=0 | tries=0 | tries=0 | tries=0 |
| 9 | **`super`** | **90504..5857671** | **5767168** | **22.0 GiB** | `89a12de1` | `b146f354` | tries=0 | tries=0 | tries=0 | tries=0 |
| 10 | `vbmeta_system_a` | 5857672..5857687 | 16 | 0.0 | `1344859d` | `de42465b` | tries=0,active | tries=0,active | tries=1/**type★** | tries=1/**type★** |
| 11 | `vbmeta_system_b` | 5857688..5857703 | 16 | 0.0 | `fe3ab853` | `8ed88261` | tries=0 | tries=0 | tries=1,active/**type★** | tries=1,active+successful/**type★** |
| 12 | **`metadata`** | **5857704..5874087** | **16384** | **0.062 GiB** | `988a98c9` | `eeb3ff7b` | tries=0 | tries=0 | tries=0 | tries=0 |
| 13 | `rawdump` | 5874088..5939623 | 65536 | 0.25 GiB | `66c9b323` | `ce8438c2` | tries=0 | tries=0 | tries=0 | tries=0 |
| 14 | `pstoredump` | 5939624..5972391（现态 5939624..5970343） | 32768（现态 30720） | 0.125 GiB（现态 120 MiB） | `71d24153` | `2187997d` | tries=0 | tries=0 | tries=0 | tries=0/**geom★**（120 MiB） |
| 15 | **`userdata`** | stock/成功 `5972392..123871226`；失败态/现态 `5972392..73277434` | 117898835 → **67305043** | 449.748 → **256.748 GiB** | `1b81e7e6` | `fc95ed5b` | tries=0 | tries=0 | tries=0/**geom★** | tries=0/**geom★** |
| 16 | `linux17` | 73277435..123871226 | 50593792 | 193.0 GiB | `0fc63daf` | `6ccc2014` | —（无） | —（无） | tries=0 | tries=0 |
| 17 | `pstoreblk` | 5970344..5972391 | 2048 | 0.008 GiB | `0fc63daf` | `8c39a36f` | —（无） | —（无） | —（无） | tries=0 |

> LUN0 说明：
> - **11-18 成功态与 stock 全字段相同（0 差异）**（`gpt-diff-matrix.txt` 第 2 组 `(no differences)`）。
> - **11-18 20:09 写后**与成功态的全部差异 = `userdata.end` 缩短 + 新增 `linux17` + `vbmeta_system_a/b` type 换边/attrs 换边（`gpt-diff-matrix.txt` 第 3 组）。
> - **11-20 22:08 → 现态** LUN0 只在 `vbmeta_system_*` 的 attrs 与 12-14 的 `pstoredump/pstoreblk` 上有差（其余 16 项字段全同）。
> - 11-17 18:53 的「GPT-minimal」态（`eden-super/elden-data`）**未列入本表**（已被 11-17 19:2x T1 覆盖）；其字段见 §3 证据 E2。

### 2.2 LUN4（boot_a/dtbo_a/vbmeta_a/vendor_boot_a/init_boot_a/abl_a/… 共 78 项）

完整 78 行表在 `out/android-gpt-audit-r111-20261215/tables.md`（`### LUN4` 段）并拷入 `reports/artifacts/android-gpt-audit-r111-20261215/tables.md`。**汇总判据（机器生成）**：

| 字段 | stock → 11-18 成功 | stock → 11-20 22:08 | stock → 现态 17:31 |
|---|---|---|---|
| 分区数 / 名称集合 | 78 / 全同 | 78 / 全同 | 78 / 全同 |
| start..end / 扇区 / 大小（**几何**） | **0 项不同** | **0 项不同** | **0 项不同** |
| unique GUID | **0 项不同** | 0 项不同 | **0 项不同** |
| type GUID | 0 项不同（a 侧合法） | 0 项不同（a 侧合法） | **22 项不同**（11 对 `X_a/X_b` 纯交换，含 `boot/abl/aop/tz/hyp/modem/keymaster/devcfg/qupfw/vbmeta/dtbo`）；结果 = **b 侧合法、a 侧非法** |
| attrs（byte6） | 仅 `boot_b` `0xf3→0xf2`（1 项） | 全表 22+ 项随 active 槽变（a 活跃：11-20 22:08 时 `boot_a 0x82`（tries=0,unbootable）、`boot_b 0x37`…） | 大范围随 active=b 重写（见 tables.md 明细） |
| `boot_<slot>` vs `abl_<slot>` 相等？ | a: `20117f86 ≠ bd6928a1`（合法）；b: `77036cd4 == 77036cd4`（非法） | 同左（a 合法） | **a: 相等（非法）；b: `20117f86 ≠ bd6928a1`（合法）** |

> LUN4 的 **label 与几何从 stock 到现态没有任何改动**；动的只有 `attrs`（每次切槽/启动 ABL 自己写）与 11-20 22:3x 之后那一组 **type GUID 换边**。
>
> 其它 4 个 LUN：`edl-20261118/gpt{1,2,3,5}-primary.bin` 与官方 `gpt_main{1,2,3,5}.bin` **逐字节相同**（sha 见 `gpt-dump-sha256.txt`）；此后无任何写记录、本轮未采现态（§5 边界）。

---

## 3. 逐条差异：时间点 / 来源 / 共变 / 对 ABL→cmdline 与 fstab 的可能影响

| # | GPT 差异 | 出现时间 / 来源 | 是否与 Android 成败共变 | 是否可能影响 ABL→cmdline / fstab label 解析 |
|---|---|---|---|---|
| D1 | **LUN0 `super`/`userdata` 改名**为 `elden-super`/`elden-data`（type 也改 Linux filesystem）；`pstoredump` 未改名（实测仍 `pstoredump`；forensics 原文有误）；`linux17`/`eldenesp` 在表 | 11-16 夜~11-17 18:53「GPT-minimal」；来源=`scripts/gpt-minimal-build.py`（`RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md`）；11-17 19:2x T1 写回 stock 后消失 | **是（强）**：改名前 ABL `Device Error`（起不来），改回后 11-17 20:02 Android 完全启动（单变量 T1 = 只写 88 KiB GPT，其余 39 分区固件 sha 39/39 未变） | **是（当时）**：`by-name/userdata`、`by-name/super`（逻辑分区父设备 `super`）会按名找不到；`androidboot.*` 不含这些名字，但 first-stage mount 会失败。**11-17 19:2x 起已不存在** |
| D2 | **LUN0 `userdata` 大小**449.748 → 256.748 GiB（end 123871226→73277434）+ 新增 `linux17` 193 GiB | **11-18 20:09**；来源=写 `gpt_post-surgery_main0.bin`（`80ab46e5…`，`edl-apply-readback-20261118-200922/qdl.log`） | **部分**：首次失败（wipe 后卡动画，≤19:35）在同一 stock 表下已发生 ⇒ **不是首败起因**；但「11-18 20:09 之后的全部失败样本」都在缩小态、「全部成功样本」都在 449.748 态 ⇒ 二次因素**不能排除**（无隔离样本） | **cmdline：否**（slot 后缀只看 active 位；`super` 几何未动）。**fstab：label 不变 → 解析不受影响；fstab 不含大小**。唯一理论风险 = 若把「按 449.748 GiB 格式化的旧 /data」挂到 256.748 GiB 分区会 `block_count` 越界 —— **该组合从未实测**（旧 /data 在缩小前已 wipe；现 /data `block_count=67305043` 与现分区精确匹配） |
| D3 | **LUN0 `vbmeta_system_a/b` type GUID 换边 + attrs 换边**（`1344859d`/`fe3ab853` → 互换，active 位从 a 侧换到 b 侧） | 11-18 20:09 同一次写（旧表来自 10-03）；11-21 前后又换回一次（`755609da…` 是 a 侧 `1344859d`），现态（`813c7b97…`）又是 `a=fe3ab853(0x0b)`、`b=1344859d(0x4f)` | 不共变（成功态/失败态两种摆位都出现过；11-20 22:08 是 a 侧 `1344859d` 且 b active） | **cmdline：否**。fstab：`vbmeta_system` 走 `avb=vbmeta_system`+`slotselect`（按名 + 后缀），**不按 type GUID**，且 ABL 的 `ValidateSlotGuids` 只比 `boot_*`/`abl_*`（`PartitionTableUpdate.c:1542-1602`）⇒ 判为惰性字段 |
| D4 | **LUN4 22 个分区的 type GUID 换边**（11 对 `X_a/X_b` 纯交换）⇒ 现态 **a 侧 `boot_a==abl_a==77036cd4` 非法、b 侧合法** | **11-20 22:08 → 22:35 之间**（`fastboot --set-active` 半完成态）+ 22:38 `out/gpt-slotfix-20261120/lun4_main.bin` 只补 active 位固定下来 | **部分/时间共变**：11-20 11:35 失败（a 合法）→ 翻到 b 侧之后，11-21 H5 三发、11-21 S1、r110 E1/E3 全在 a 非法态下失败（`qbootctl -s a` 只改 active 位、不搬 GUID）。**但 11-20 11:35 在 a 合法时也失败 ⇒ 不能解释全部** | **可能影响 ABL 选槽/拒启**：ABL `ValidateSlotGuids` 取 `boot_<slot>` 与 `abl_<slot>` 的 type GUID，相同 ⇒ `EFI_DEVICE_ERROR` + `BootableSlot _x does not have valid guids`（11-21 砖 logfs 实证）。它可以解释「a 槽切过去后没进 Android」，但 r110 观测是回落 `_b` 而非掉 fastboot（记录冲突/机制细节**未取证**，见 §5）。**与 cmdline/fstab 无关**（不进 cmdline，fstab 不读 type GUID） |
| D5 | LUN4 各分区 **attrs byte6** 随切槽/启动变化 | 全程；ABL/qbootctl/`slot-attr.py` | **是（但方向相反：是失败/切槽的结果）**：失败后 `boot_a` 被写成 `0x82`（retry=0,unbootable），每次实验前需复位（`PITFALLS #695`） | 只通过「ABL 选槽/retry」间接影响；不进 cmdline/fstab |
| D6 | LUN0 `pstoredump` 128→120 MiB + 新增 `pstoreblk` 8 MiB | **12-14** pstoreblk 手术（`reports/pstore-blk-partition-20261214.md:12-13`） | 不共变（Android 自 11-21 后未再成功过，手术前后都未进 Android；Linux 侧已上机验证 pstore 跨复位绿） | **否**：两者都不在 Android first-stage fstab 里（只在 Linux 侧用 `/dev/disk/by-partlabel/pstoreblk`） |
| D7 | `vbmeta_system_*` attrs + `boot_*` attrs 之外，LUN0/LUN4 **几何、label、unique GUID、type GUID（除 D3/D4 外）** | — | 从 stock 到现态 **0 差异** | — |

---

## 4. 证据清单（可复核：文件 sha256 / 行号 / 命令）

| # | 断言 | 证据 |
|---|---|---|
| E1 | 官方 GPT 只有 234 GiB（LUN0）；512 GiB 容量档由 `patch0.xml` 的 `NUM_DISK_SECTORS-6` 补到 `last_usable=123871226`、`userdata.end=123871226`、`alt=123871231` | `backup/official-rom-15.10.259/gpt_main0.bin` sha `6cf48fe0…`（`last_usable=61390842`）；`gpt-only0.xml`/`patch0.xml`（`patch start_sector="2" byte_offset="1960" … value="NUM_DISK_SECTORS-6."`）；`backup/HA2EXB0E-16+512/edl-20261118/gpt0-primary.bin` sha `a463f39e…`；`gpt-diff-matrix.txt` 第 1 组 |
| E2 | 11-17 18:53 GPT-minimal 态确实改了 `super`/`userdata` 的 **label** | `reports/artifacts/bl-stuck-20261118/edl-read/gpt0-primary.bin`（sha `985be289…`）解析：`[9] elden-super 90504..5857671 unique=b146f354…`（原 `super`）、`[15] elden-data 5972392..73277434 unique=fc95ed5b…`（原 `userdata`）、`[16] linux17 73277435..123609082`、`[17] eldenesp 123609088..123740159`；文字：`archive/20261219-reports-old/bl-stuck-20261118-forensics.md:12,37,46`、`archive/20261219-reports-old/bl-stuck-20261117-device-window.md:128` |
| E3 | 11-17 19:2x T1 只写 88 KiB GPT 就把「Device Error」变成能启动；11-17 20:02–20:04 完全启动 | `archive/20261219-reports-old/bl-stuck-20261118-forensics.md` §7.1（:195-203）、§7.2（:209）；`archive/20261219-reports-old/bl-stuck-20261118-forensics.md:84` 的结案注 |
| E4 | 11-17 22:07 与 11-18 19:09/19:59 三次 dump 的 LUN0 都是 stock 补齐（`a463f39e…`，16 项，`userdata 449.748 GiB`）；LUN4 都是 a 侧 GUID 合法（`ee0d8550…` / `8f7c4f4a…`） | `edl-20261118/gpt0-primary.bin`、`out/edl-supermin-20261118/gpt0-main.bin`、`out/linux-restore-20261119/gpt0-primary.bin` —— 三者 sha 同为 `a463f39e074dfbd3…`；`gpt-dump-sha256.txt` |
| E5 | 11-18 19:09 dump 的 LUN4 与 stock 只差 `boot_b` attr 1 项（`0xf3→0xf2`） | `gpt-diff-matrix.txt` 第 6-7 组 |
| E6 | 11-18 20:09 写入的正是 `gpt_post-surgery_main0.bin`（`80ab46e5…`），写后读回 `80ab46e5…` | `backup/HA2EXB0E-16+512/edl-apply-readback-20261118-200922/qdl.log`（`flashed ".../gpt_post-surgery_backup0.bin"` / `..._main0.bin`）与同目录 `gpt0-primary.bin`；`gpt_post-surgery_main0.bin` sha `80ab46e5…` |
| E7 | 11-18 20:09 前后 LUN0 差异 = `userdata` 缩短 + `linux17` + `vbmeta_system` 换边；LUN4 无差异 | `gpt-diff-matrix.txt` 第 3 组（LUN0）、第 8 组（LUN4 `(no differences)`） |
| E8 | 11-20 22:08 LUN4 = a 侧合法；22:35 已翻到 b 侧；22:38 写入件 = `out/gpt-slotfix-20261120/lun4_main.bin`（sha `0319d383…`） | `edl-20261120-2208/gpt4-primary.bin` 解析 `boot_a=20117f86… abl_a=bd6928a1…`；`edl-20261120-2235/gpt4-primary.bin` `boot_a=77036cd4… abl_a=77036cd4… boot_b=20117f86… abl_b=bd6928a1…`；`edl-apply-readback-20261120-223802/qdl.log`（`flashed "out/gpt-slotfix-20261120/lun4_main.bin"`） |
| E9 | 现态 LUN4（17:31 复采）`boot_a.type == abl_a.type`，`boot_b.type ≠ abl_b.type`；主备一致 | `verify/lun4-primary.bin`（`e91b5bff…`）、`verify/lun4-backup.bin`（`1c5ce31c…`）；`gptcmp.py show` 输出见 `dump-inventory-key.txt`；`verify/lun4-*` 主备 78 条目字段 diff = NONE |
| E10 | ABL 判据原文（`ValidateSlotGuids` 比 `boot_<slot>` 与 `abl_<slot>` 的 PartitionTypeGUID，相同 ⇒ `EFI_DEVICE_ERROR`）与 11-21 砖的 logfs 原文 | `archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md` §1（logfs :437-449）、§2.5（`PartitionTableUpdate.c:1542-1602`、`:560-621`） |
| E11 | `qbootctl -s` 只改 active 位、不搬 GUID（r110 自述）；r110 pre 与现态 GUID 摆位相同 | `reports/android-a-slot-r110-20261215.md` §0.1 末行（「本轮**未用** `fastboot --set-active`（只用 `qbootctl -s a` + `slot-attr.py`，不搬 GUID）」）；`backup/android-a-slot-r110-20261215/pre/lun4-gpt-primary.bin`（`774a32d1…`）解析 `boot_a=abl_a=77036cd4…` |
| E12 | 原厂 `vendor_boot_a` first-stage fstab 用 `by-name/<label>` + `slotselect`，含 `metadata`（f2fs）、`userdata`（f2fs），**不含大小** | `out/android-gpt-audit-r111-20261215/vendor_boot_x/x/first_stage_ramdisk/fstab.qcom`（来自 `backup/official-rom-15.10.259/vendor_boot.img` 解包 lz4 legacy → cpio）；副本 `vendor_boot_a-first-stage-fstab.qcom` |
| E13 | 现态 GPT 主备表 CRC 全 OK、逐条目字段一致；与 17:02 首采件 sha 完全相同 | `verify/lun0-primary.bin` = `live-lun0-gpt-lba0-33.bin` = `813c7b97…`；`verify/lun4-primary.bin` = `live-lun4-gpt-lba0-33.bin` = `e91b5bff…`；`gptcmp.py` → `hdr_crc=OK arr_crc=OK` |
| E14 | 现态设备态 = r110 收尾态（未再被谁动过） | `verify/qbootctl-uptime-bootid.txt`：`Active slot: _b`、`_a 0/0/1`、`_b 1/1/1`、`boot_id b6eabae0-605e-4d3b-910a-f5f1c58a1c37`（= r110 §6 `boot_id b6eabae0…`）、`uptime 4460.80` |
| E15 | 现 `/data` f2fs `block_count 67305043` = 现 `userdata` 扇区数；是 11-19 21:16 在缩小后分区上 mkfs | `reports/android-a-slot-r110-20261215.md` §1（`block_count 67305043`）；`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §5（11-19 21:16 mkfs） |
| E16 | r110 §0.1 的「`boot_a` guid ≠ `abl_a` guid ✅」与实测 dump 不符（实为相等） | `reports/android-a-slot-r110-20261215.md:26`；反证 = E9/E11 |

---

## 5. 未取证边界（只读调查的硬边界，不要过度外推）

1. **因果不能由只读证明**：本报告能证明「GPT 字段在何时变成什么」与「当时 Android 成/败」，**不能**证明「某字段导致失败」；能下因果的只有两处有**单变量实测**的：E3（T1 只写 GPT → 行为改变）、11-21 砖（logfs 原文 `ValidateSlotGuids`）。
2. **11-19 的六 LUN dump 已被 `out/` 清理**（`out/android-slim-v3-20261119/` 不在盘）；11-19 态的 LUN0 用 `reports/artifacts/android-a-slot-forensics-20261121/gpt0-primary-lba0-33.bin`（`755609da…`）+ 报告文字（§1 LBA 契约）代表；**11-19 当日的 LUN4 无 dump 可查**。
3. **11-16 夜~11-17 18:53 那个「GPT-minimal」表的精确写入时刻**未取证（只有 11-17 18:53 的读回）；它是不是 11-16 夜间写的只靠文档叙述。
4. **11-18 的两发成功与 wipe→卡动画的精确时钟**没有日志级时间戳：本轮用的是提交 `ed8835a891`（19:35）的提交信息 + 周边文件 mtime（19:09 dump / 19:19 截图 / 19:59–20:02 dump / 20:09 qdl.log）。「wipe 失败早于 20:09 手术」这条**时间序**由这些 mtime 链支撑（强度：中高，非 logfs 级）。
5. **没有任何一发 a 槽 Android 内核的 cmdline / 内核日志样本**（a 尝试期 USB 零枚举，回落 seg0 只留 `_b` 那发；`reports/android-a-slot-r110-20261215.md` §4 事实 2/4）。所以「a 槽的 `androidboot.slot_suffix=_a` 长什么样、fstab 的 `slotselect` 解析出什么」**未取证**（只能按 `vendor_boot_a` 的 fstab 与 ABL 行为规则推）。
6. **D4（a 侧 GUID 非法）与 a 槽失败的因果**：r110 与 11-21 观测是「ABL 试了 a 槽后在 ~60 s 内自动回落 `_b`（不是掉 fastboot）」，而 `ValidateSlotGuids` 失败在 11-21 砖里的现象是**掉 fastboot**。两者对不上 ⇒ 需要 a 槽那发 ABL 自己的 logfs 才能判。**未取证；本报告只登记「这是 a 槽失败样本里一个被忽略的 GPT 差异」**。
7. **LUN1/2/3/5 现态未采**（本轮只读采 LUN0/LUN4）；11-18 dump 与 stock 逐字节相同、此后无写记录 ⇒ 假定未变（未直接核实）。
8. **r110 的 `pre/lun4-gpt-backup.bin` 不是可解析的备表**（`gptcmp` → `arr_ok=BAD, parts=0`；34 扇区文件，条目不落在标准偏移）。本报告改用 `verify/lun4-backup.bin`（末尾 5 扇区，CRC OK、78 条目全字段=主表）。r110 自己 §0.1 的 GUID 结论也错（E16）。
9. **GPT 表差异 vs 分区内容 sha 差异** 只在报告叙述层面引用（`boot_a b428a31d…`、`vbmeta_a 55929c15…`、`super 67ff7604…` 等来自 r110 §1）；本轮**未重读分区内容**（只读 GPT）。super/boot/vbmeta 的内容差异归 r110 与更早报告。
10. **12-14 pstoreblk 手术前后是否影响过 Android**：没有任何 Android 尝试样本，`未测`（与 Android 启动链无结构交集，fstab 无 `pstoreblk`）。

---

## 6. 下一步（只读已到底；以下每条都需设备写，按代价升序，需父会话/用户裁定）

| # | 动作 | 判据 | 代价 / 回退 | 备注 |
|---|---|---|---|---|
| N1 | **下次做任何 a 槽实验时，用 `fastboot --set-active=a`（搬 GUID）而不是 `qbootctl -s a`**，或先用 `scripts/recover-lun4-slotguid.sh --dry-run` 离线核 GUID 侧 | 切槽后 `boot_a.type ≠ abl_a.type`（`gptcmp.py show` 见 `a` 侧为 `20117f86/bd6928a1` 型）；ABL 不再因 `ValidateSlotGuids` 拒 a | 写 LUN4 双表（主备各 24/20 KiB 级；`scripts/linux-gpt-apply.sh` 自带写前 dump + 读回 sha）；回退件 = `verify/lun4-primary.bin`/`lun4-backup.bin`（现态） | **这是本轮唯一新增、可马上做、零数据风险的低成本对照**：修 D4 后重做 E1 形态（若仍失败，a 槽失败就与 D4 无关） |
| N2 | 若 N1 后仍失败：在 a 槽尝试后的那发取 **ABL logfs seg0**（EDL 读 LUN4 `logfs` 409595+2048） | seg0 出现 `Recovery:1` / `ValidateSlotGuids` / `Booting from slot (_a)` 之一即可定分支 | 需 EDL/fastboot 窗口；只读（读 logfs 不改） | r110 已证「回落后 seg0 被 `_b` 覆写」，所以要在**回落前**（例如失败后立刻 `fastboot` 窗口）由人/EDL 抓 |
| N3 | H6b 的直接检验（原计划 E2：stock recovery 菜单 *Wipe data/factory reset*） | 重启 a 后 `sys.boot_completed=1` | 需人按键；作用域只 userdata+metadata（原厂 recovery.fstab 实证） | 与 GPT 无关，仍是 H6b 主推实验 |
| N4 | 若要把 `userdata` 大小这个「二次因素」彻底摘掉：**只能**做一次「userdata=449.748 GiB 那版表 + 现在这套其余状态」的对照 —— 但那要删 `linux17` 条目（会动 Linux 根，且 512G 尾部数据会被 `userdata` 覆盖） | 不是建议做；仅记录理论上的唯一隔离法 | 高（碰 Linux 根） | **不建议**；只作「为何说只读不能排除它」的说明 |
| N5 | 顺手纠错（文档面，非本 lane 写面）：`reports/android-a-slot-r110-20261215.md:26` 的「`boot_a` guid ≠ `abl_a` guid ✅」应改为「相等（a 侧非法）」并注明依据 | 父会话在 TASKS/报告收口时处理 | — | 本 lane 白名单不含该文件，未改 |

---

## 7. 复现命令与产物

```sh
cd /home/xuqianhui/y700-elden
# 0) 解析/对比工具（本轮改写：加 backup 布局支持）
python3 out/android-gpt-audit-r111-20261215/gptcmp.py show <dump.bin>
python3 out/android-gpt-audit-r111-20261215/diffall.py      # → 全字段 diff 矩阵（out/.../diffall.txt）
python3 out/android-gpt-audit-r111-20261215/summarize.py     # → 关键态一行一 dump
python3 out/android-gpt-audit-r111-20261215/summarize2.py    # → 仓内所有 GPT dump 清点
python3 out/android-gpt-audit-r111-20261215/mktables.py      # → tables.md（§2 两张表）
# 1) 现态只读复采（零写设备：只 dd if= + qbootctl -a；本轮已跑，17:31）
timeout -k 5 90 bash scripts/device-lock.sh -w 300 bash out/android-gpt-audit-r111-20261215/verify-live-gpt.sh
# 2) vendor_boot_a 的 first-stage fstab 解包（主机侧只读）
#    （步骤见 §4 E12；脚本化未做，本轮是临时解包，产出副本见 artifacts）
```

| 产物 | 路径 |
|---|---|
| 本报告 | `reports/android-gpt-audit-r111-20261215.md` |
| 工具/脚本 | `out/android-gpt-audit-r111-20261215/{gptcmp.py,diffall.py,summarize.py,summarize2.py,mktables.py,dump-live-gpt.sh,verify-live-gpt.sh}` |
| 现态 dump（17:02 首采 + 17:31 复采含备表） | `out/android-gpt-audit-r111-20261215/live-lun{0,4}-gpt-lba0-33.bin`、`verify/lun{0,4}-{primary,backup}.bin` |
| diff/清点/表 | `out/android-gpt-audit-r111-20261215/{diffall.txt,tables.md,dump-inventory-key.txt,dump-inventory-all.txt,gpt-dump-sha256.txt}` |
| 机器可读副本 | `reports/artifacts/android-gpt-audit-r111-20261215/{gpt-diff-matrix.txt,tables.md,dump-inventory-key.txt,dump-inventory-all.txt,gpt-dump-sha256.txt,vendor_boot_a-first-stage-fstab.qcom,qbootctl-uptime-bootid.txt}` |
| 回执 | `reports/artifacts/r111/ANDROID-GPT-AUDIT/receipt.md` |

*本 lane 全程零设备写（仅 `dd if=` 读 + `qbootctl -a` 查询）、未重启、未重跑 a 槽实验、未改 TASKS/versions/INDEX、未 git commit。*
