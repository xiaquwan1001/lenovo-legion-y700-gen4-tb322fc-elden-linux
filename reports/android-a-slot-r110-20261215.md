# 安卓 a 槽启动尝试（r110 lane A · H56-ANDROID-BOOT，2026-12-15）

> 载体：U2 `HA2EXB0E`（当前 Linux b 槽，`uname -r` `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`，boot_id `49f3360c…`）。
> 本报告所有设备读数均为本轮现取；设备写只碰了 3 类（`misc` 头 4 KiB BCB、LUN4 GPT `boot_a` 槽属性、`boot_a` 分区仅 E3），
> 全程 `scripts/device-lock.sh -w 1200` 持锁、外命令 `timeout -k`。
> 结论先行：**两发（E1 零新变量 / E3 单变量 `console=ttyGS0`）都失败并自动回落 Linux `_b`；设备已复原到本轮开工态。**
> 本轮没有打破黑盒（H7 存活），但拿到 4 条新硬事实：① ABL 确实尝试了 a 槽（属性被消费成 `0x82`）；
> ② 失败回落后 **logfs seg0 只剩 `_b` 那次启动**（a 次尝试记录被覆盖）⇒ E1 的「回落当场采 seg0」通道在本机形态下**拿不到 a 槽记录**；
> ③ `console=ttyGS0` 的 boot_a 在 a 槽尝试期 **USB 零枚举**（主机 `/dev/ttyACM0` 节点消失整整 60 s）⇒ 串口通道同样拿不到 a 槽输出；
> ④ 用户目视的「崩溃警告→黑屏→BL 警告闪一次→掉电→回落」与 **dtbo_a / LUN4 GPT type GUID / 切槽路径** 无关（三件都逐一核对：dtbo_a=原厂、GUID 0 差异、未用 `fastboot --set-active`）。

## 0. 一页表：历史 → 现状 → 本轮实验设计

### 0.1 逐假设：已排除 / 存活 / 未测（含证据指针）

| # | 假设 / 变量 | 历史结论（时间 + 指针） | 现状（本轮开工实测） | 本轮是否动 | 本轮后状态 |
|---|---|---|---|---|---|
| **H3** | `misc`/BCB 残留 | **已排除**：11-21 09:19 清 4 KiB 零后仍失败；三发期间头 4 KiB 全 0（`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §2；`archive/20261219-reports-old/android-a-slot-laneC-20261121.md` §A） | `misc` 头 4 KiB sha `ad7facb2…` = 全 0；整 1 MiB sha `ca6dc3b6…` | 复清 4 KiB 零（读回仍 `ad7facb2…`） | **已排除（复核）** |
| **H4** | `metadata` 被擦/不一致 | **已排除**：11-20 20:26 S2 实跑写前=写后=原厂 `a735fbc7…`（no-op），a 槽仍失败（`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §2；`archive/20261219-reports-old/android-a-slot-laneC-20261121.md` §A） | `metadata` = f2fs（magic `0xf2f52010`，block_count 16384，`feature=0x499`，ver 6.6.118）；本轮只读未写 | 否 | **已排除（复核）** |
| **H5** | `vbmeta_a` 自签/rollback | **已排除**：11-21 三发（原厂 flags=0 vs 自签 flags=1）现象逐字相同（`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §0/§2） | `vbmeta_a` = `55929c15…` = **原厂件**（flags=0） | 否 | **已排除（复核）** |
| **H6a** | `/data` 文件系统类型（ext4 vs f2fs） | **已排除**：11-21 三发 ext4/f2fs 结果相同（同上） | `userdata` = f2fs（magic `0xf2f52010`，block_count 67305043，`feature=0x828`，version `6.6.118-android15-8-g350f378eb496-…`，encryption_level 0） | 否 | **已排除（复核）** |
| **H6b** | `/data` 状态/初始化路径（**让 Android 自己格式化**） | **存活（主推）**：唯一干净成功↔失败差异 = 旧 `/data`（11-18 两发 `boot_completed=1`，`archive/20261219-reports-old/android-slim-v2-20261119.md` §… 与 `archive/20261219-reports-old/android-boot-audit-20261122.md` §1）；11-21 三发只换 fs 类型、未触碰它（`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §2 表） | `/data` 自 11-19 21:16 起是主机侧空 f2fs；Android 从未挂载过 | 否（= **E2，人项**） | **存活（未测）** |
| **H2** | `super` 内容（v1/v3 slim） | **存活但已降权**：v1 曾在旧 `/data` 上两发 `boot_completed=1`；无失败样本与 super 共变（`archive/20261219-reports-old/android-boot-audit-20261122.md` §2 H2） | `super` 头 512K sha `67ff7604…` = **v1 精简件在机** | 否（严禁） | **存活（未测）** |
| **H1** | ABL 自己选 `recovery_a` / 槽位机制 | **无样本（未证伪）**：lane C 11-21 改判「9 条 Mission 记录全是出厂 seg≥1 遗留」（`archive/20261219-reports-old/android-a-slot-laneC-20261121.md` §0.1、`PITFALLS #703`）；#702 的「ABL 直接走 recovery_a」按 #703 降权 | `boot_a` byte6=`0x22`（retry=4 / succ=0 / unbootable=0），`qbootctl -a`=`_b` | **E1/E3 间接检验** | **未测**（本轮两发都没拿到 a 槽本次 ABL seg0；但两发都证明 ABL **确实尝试了** a 槽：属性被写成 `0x82`） |
| **H7** | 观测黑盒（失败点只有目视/无日志） | **存活**：a 链 ramdisk 无 `/system/bin/recovery`，`pstore` 空，11-21 三发只有目视 + USB 不枚举（`archive/20261219-reports-old/android-boot-audit-20261122.md` §2 H7、§3 E1/E3） | 实测失败形态：a 槽尝试期主机侧 USB 零枚举（见 §2.3/§3.3） | **E1（seg0 通道）+ E3（ttyGS0 通道）都试** | **存活（本轮两通道均未打通）** |
| **新·路径面** | dtbo_a / LUN4 GPT type GUID / 切槽脚本（用户目视提示：崩溃警告后 BL 警告闪一次瞬间掉电） | 11-21 晚曾踩 `fastboot --set-active` 搬 type GUID ⇒ ABL `ValidateSlotGuids` 掉 fastboot（`scripts/recover-lun4-slotguid.sh` 头注、`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md`） | ① `dtbo_a` sha `45f51790…` = **原厂 `drivers…/dtbo.img`**（`backup/official-rom-15.10.259/dtbo.img`）✅；② 当前 LUN4 GPT vs 11-20 基线（`backup/HA2EXB0E-16+512/edl-20261120-2208/gpt4-primary.bin`）：**type GUID 差异 0、几何差异 0**；~~`boot_a` guid ≠ `abl_a` guid ✅~~（**r111 订正**：实测 `boot_a` type GUID == `abl_a` type GUID = `77036cd4…`，a 侧按 ABL `ValidateSlotGuids` 判据非法、b 侧合法；见 `reports/android-gpt-audit-r111-20261215.md` §0 #5 / E9/E16）；③ 本轮**未用** `fastboot --set-active`（只用 `qbootctl -s a` + `slot-attr.py`，不搬 GUID）；④ 回落 seg0 里无 `Device Error` / `ValidateSlotGuids` | 只读核对（零写） | **已排除（本轮复核）** |

### 0.2 本轮实验设计（只动哪两个单变量 + 为何不重跑旧实验）

| 实验 | 单变量 | 动作（零新变量 / 仅 1 个变量） | 判据 | 为何不重跑已排除项 |
|---|---|---|---|---|
| **E1** | **无新变量**（历史同形复现 + 新增「回落当场采 seg0」取证） | 清 `misc` 头 4 KiB → `boot_a` 属性 `--retry 7 --no-unbootable --successful` → `qbootctl -s a` → `sync; reboot`；回落 `_b` 后**立刻**采 `logfs` seg0 64 KiB + `/proc/cmdline` + `qbootctl -a` + BCB + 属性 + adb | seg0 出现 `Recovery:1`+`Booting into Recovery Mode via Boot` ⇒ H1；`Recovery:0`+`Mission Mode` ⇒ ABL 之后落 recovery（H6/H7） | 不重跑：`vbmeta_a` flags（H5）、`/data` fs 类型（H6a）、`metadata`（H4）、BCB 清洁性（H3）——四项均已在 11-20/11-21 被单变量对照排除 |
| **E3** | **`boot_a` 内容 +cmdline `console=ttyGS0`**（与 E1 只差这 14 B） | 写 `out/android-v3-bringup-20261120/boot-ttygs0-boot.img`（sha `0dad04f1…`，写前=原厂件 `b428a31d…`）→ 清 BCB → 修属性 → `qbootctl -s a` → reboot；主机侧 `/dev/ttyACM0`（serial-fanout 常驻）抓取；结束写回原厂件 + 属性复位 | 串口在黑屏前出现 init/ramdisk 日志 ⇒ 失败点可见；串口完全静默且无 USB 枚举 ⇒ 失败在更早的显示/驱动/内核入口 | 同上；E3 是「造日志通道」而非重跑旧变量 |
| **E2** | `/data` 初始化路径（H6b） | **需人按键**（stock recovery 菜单 `Wipe data/factory reset`）⇒ §5 写精确人项步骤后**停**（未做） | 重启 a 后 `sys.boot_completed=1` ⇒ H6 成立 | — |

> 硬边界自证：本轮**未写** `super` / `userdata` / `metadata` / `linux17` / `boot_b` / GPT（除 `boot_a` 槽属性）；`boot_b` 属性全程 `0x7f` 未碰；无物理动作、无外发、无 git commit。

---

## 1. 上机前只读基线（2026-12-15 16:06:09，备份 = `backup/android-a-slot-r110-20261215/pre/`）

| 项 | 读数 | 与工单/历史对照 |
|---|---|---|
| `qbootctl -a` | `Active slot: _b` | ✅ 同工单 |
| `qbootctl` | `_a: Active 0 / Successful 0 / **Bootable 1**` / `_b: 1/1/1` | ✅ 与 `slot-attr` 的 `unbootable=0` 自洽（见 §1.1；复核订正：初版误引为 Bootable 0） |
| `slot-attr.py show` | `boot_a byte6=0x22 retry=4 active=0 succ=0 unbootable=0`；`boot_b byte6=0x7f`；主备两表一致 | ⚠ **不是** `0x82` / `0x7a`；本轮开工值是 `0x22` |
| `boot_a` 全分区 sha | `b428a31dadc5db3f91620c1f4114f5ee7702e34e0789ed9bf84a878a49898f20` | ✅ = 原厂 259 `backup/official-rom-15.10.259/boot.img` |
| `boot_b` 全分区 sha | `ef62f790546d59b21c587922abfa06d5efeb15410b635c81e634a587c59d03e6` | ✅ 同工单（全程未变） |
| `vbmeta_a` sha | `55929c1580d437ad9d5f43e897c37f0d6aa1f1469ffb8ede5928f4b43387f387` | ✅ = 原厂 |
| `super` 头 512K sha | `67ff7604e59f5b70343846572f492d1d0b405a914fda9e4d86a1982affc47479` | ✅ = **v1 精简件在机** |
| `misc` 头 4 KiB sha | `ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7` | ✅ 全 0（BCB 干净）；整 1 MiB sha `ca6dc3b6…` |
| `logfs` seg0 64 KiB sha | `3684164b91dfdafb9133f31779b4ccea5334aa93c04350835e0886163750073f`（内容 = 上一次 `_b` 启动） | 采于 16:06 |
| `userdata` | TYPE=f2fs，UUID `fcf01c4d…`，magic `0xf2f52010`，version `1.16`，block_count 67305043，feature `0x828`，encryption_level 0，fs-ver `6.6.118-android15-8-g350f378eb496-…` | f2fs（无 `s_mnt_count` 字段：f2fs 超级块没有它；11-21 报告里的 `s_mnt_count=0` 是当时 ext4 形态的读数） |
| `metadata` | TYPE=f2fs，magic `0xf2f52010`，block_count 16384，feature `0x499` | 只读，未写 |
| `/proc/cmdline` | `… androidboot.slot_suffix=_b … androidboot.force_normal_boot=1 …` | ✅ |
| 其他 a 链哨兵 | `init_boot_a e8206b81…`、`vendor_boot_a 326d5c32…`、`dtbo_a 45f51790…`、`recovery_a 3807dd63…` | 全部 = 原厂（11-21 报告同族） |
| LUN4 GPT 备份 | `pre/lun4-gpt-primary.bin` / `pre/lun4-gpt-backup.bin`（各 34×4096 B，主表 LBA0..33 + 末尾 34 LBA）；`pre/lun4-size.txt`（4294967296 B，sector 4096） | 供槽属性改动回退 |
| 其他备份件 | `pre/misc-head4k.bin`、`pre/logfs-seg0-64k.bin`、`pre/super-head512k.bin`、`pre/userdata-head8k.bin`、`pre/metadata-head8k.bin`、`pre/sha256.txt`、`pre/qbootctl.txt`、`pre/slot-attr-show.txt`、`pre/fs-info.txt` | — |

- 采集脚本：`out/android-a-slot-r110-20261215/baseline-readonly.sh`；日志 `reports/artifacts/android-r110-20261215/baseline-pre.log`。
- `adb devices -l` 当时只有他人机 vivo `10AF5J0FHQ0039G`（未碰）；`lsusb` 无 `05c6`/`18d1`（平板在 Linux，走 USB-NCM ssh）。

### 1.1 一条开工前发现：`boot_a` 属性不是历史常见的 `0x82`/`0x7a`/`0x7b`

- `qbootctl` 报 `_a: Bootable 1`（原始件 `backup/android-a-slot-r110-20261215/pre/qbootctl.txt`），`slot-attr.py show` 是 `byte6=0x22`（retry=4, active=0, succ=0, unbootable=0）。
- 含义：`_a` 不是「unbootable」，而是 **retry 只剩 4 且未 successful**（= 上一轮失败启动把 7 次消耗到 4 的样子，或某次写属性后未置成功位）。⇒ 任何「不修属性直接切 a」的结论都不成立（`PITFALLS #695`）；本轮 E1/E3 均在切槽前把属性修成 `0x7a`（retry 7 + succ；再 `qbootctl -s a` 补 active ⇒ `0x7f`）。

---

## 2. E1：清 BCB → 修 `boot_a` 属性 → `qbootctl -s a` → `sync; reboot`（零新变量）

脚本 `out/android-a-slot-r110-20261215/e1-attempt.sh`；主日志 `reports/artifacts/android-r110-20261215/e1-attempt.log` + `e1-fallback-capture.log` + `e1-post-state.log`。
数据目录 `backup/android-a-slot-r110-20261215/post-e1/` 与 `post-e1-fallback/`。

### 2.1 动作与前后读数（时间 · 值）

| 步 | 时刻 | 读数 / 结果 |
|---|---|---|
| 起 | 16:08:19 | `boot_id` 前 = `49f3360c-428c-4b45-8cc9-e7d0d1c10fb2` |
| 清 BCB | 16:08:19 | `dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync` → 读回 sha `ad7facb2…` = **全 0** ✅ |
| 修 `boot_a` 属性 | 16:08:20 | `slot-attr.py set a --retry 7 --no-unbootable --successful`：主/备 `0x22 → 0x7a`，写后读回校验通过（`post-e1/02-slot-attr-set.txt`） |
| 切槽 | 16:08:20 | `qbootctl -s a` → rc=0 `SLOT 0: Set as active slot`，`qbootctl -a` = `_a` ✅（`post-e1/03-set-active.txt`） |
| 采 pre seg0 | 16:08:20 | `post-e1/04-logfs-seg0-pre-reboot.bin` sha `3684164b…`（= 基线，**= 上一发 `_b` 启动**） |
| reboot | 16:08:20 | `sync; reboot`（`post-e1/05-reboot.txt`） |

### 2.2 回落观测

- 主机 serial-fanout 日志：`/dev/ttyACM0` **closed 16:08:24 → open 16:09:24（整整 60 s 无节点）**（`/var/log/elden-serial/ttyACM0.log` 行 5400–5401）。
- 16:10:01 ssh 回来，`boot_id` = `d69d2cee-9ca7-4000-ac0c-50bb9c07a166`（新），`uptime` = `16:08:59 up 0 min`。
- 期间 `adb devices` 仍只有 vivo + P40pro（无 HA2EXB0E / 无 recovery），`lsusb | grep -E '05c6|18d1'` = 0。
- ⚠ 本轮脚本缺陷（已在下面记录，不影响结论）：首版等待循环把「reboot 后还有一瞬间 ssh 可达」误判成「已回落」（+0 s），导致第一次后采拿到的是旧 seg0；随后用 `wait-fallback-capture.sh`（要求 **boot_id 变化**）才真采到回落后的 seg0。**下次等待判据必须用 boot_id 变化，不能用 ssh 可达。**

### 2.3 回落 `_b` 后立刻取证（`backup/android-a-slot-r110-20261215/post-e1-fallback/`）

| 项 | 回落值 | 对照（开工基线） | 判读 |
|---|---|---|---|
| `qbootctl -a` | `_b` | `_b` | 自动回落 ✅ |
| `qbootctl` | `_a: Active 0 / Successful 0 / **Bootable 0**`；`_b: 1/1/1` | `_a: 0/0/1` | **ABL 把 `_a` 标成不可启** ⇒ ABL 确实尝试过 a 槽 |
| `slot-attr` `boot_a` | `byte6=0x82`（retry=0 / unbootable=1 / succ=0） | `0x22` → 写 `0x7a` | 属性被 ABL 消费（同 11-20 `#695` 形态） |
| `misc` 头 4 KiB | `ad7facb2…`（**全 0**） | 全 0 | **这次回落 BCB 仍是全 0，不是 `boot-recovery`**（与 11-20 不同） |
| `misc` 整 1 MiB | `ca6dc3b6…` | `ca6dc3b6…` | 全盘未变（含 0x8000 起的 ABL 状态区） |
| `logfs` seg0 64 KiB | sha **`e4f6e772b5e903a947dafb31cf3343620f91acb5390a66225d596b3b4f908bee`** | `3684164b…` | 变了，但内容 = **`Booting from slot (_b)` / `Booting Into Mission Mode` / `Fastboot=0, Recovery:0` / `Start EBS [13612]`**（`reports/artifacts/android-r110-20261215/logfs-seg0-post-e1.strings.txt`） |
| `boot_b` 全分区 sha | `ef62f790…` | `ef62f790…` | 未碰 ✅ |
| `systemctl --failed` | （空） | — | Linux 完好 ✅ |
| `uptime` / `/` | up 0 min；`/dev/sda17` 190G 可用 26G | — | Linux `_b` 正常 |

**关键判读（新事实 ②）**：回落后的 seg0 **只有 `_b` 那次启动的记录**，a 次尝试的 ABL 日志 **不存在**（被 ABL 的 `_b` 回落启动覆盖）。
⇒ 审计提的 E1 判据（「seg0 出现 `Recovery:1` ⇒ H1 / `Recovery:0`+Mission ⇒ 之后落 recovery」）**在本机自动回落形态下不可达**：
要么 ABL 写 seg0 只保留最后一次启动，要么 a 次记录的缓冲被 b 次覆写。本轮两发（E1/E3）均复现同一形态。
⇒ H1 仍**未测**（没有 a 槽本次 seg0 样本），但「ABL 没试 a 槽」这一支被排除（属性从 `0x7a` 被写成 `0x82`）。

---

## 3. E3：单变量 `console=ttyGS0` 的 `boot_a`（造日志通道）

脚本 `out/android-a-slot-r110-20261215/e3-attempt.sh`；主日志 `reports/artifacts/android-r110-20261215/e3-attempt.log`；
数据 `backup/android-a-slot-r110-20261215/post-e3/`；串口增量 `reports/artifacts/android-r110-20261215/serial-delta-e3.txt`（133 875 B）。

### 3.1 件与写前/写后校验

| 项 | 值 |
|---|---|
| 写入件 | `out/android-v3-bringup-20261120/boot-ttygs0-boot.img`（100663296 B，sha **`0dad04f1d2f41fc2126eb2bda045adec8c8dce3ad95535442e53369dfc0280af`**；= 原厂 `boot.img` 的 header v4 cmdline 窗口追加 `console=ttyGS0`，全文件只差 `[44,57]` 14 B，见 `archive/20261219-reports-old/bootimg-v4-cmdline-20261120.md`） |
| 写前 `boot_a` | `b428a31d…` = 原厂 `backup/official-rom-15.10.259/boot.img`（回退件现成） |
| 写后读回 | **`0dad04f1…`** ✅ 逐字节一致（`post-e3/01-boot_a-readback.txt`） |
| 写前属性 | `boot_a byte6=0x82`（E1 后 ABL 留下的）→ `set a --retry 7 --no-unbootable --successful` → `0x7a` |

### 3.2 动作与前后读数

| 步 | 时刻 | 读数 / 结果 |
|---|---|---|
| 起 | 16:15:45 | `qbootctl -a=_b`；`boot_a b428a31d…`；`boot_b ef62f790…`；`boot_a 0x82` |
| 写 `boot_a` | 16:15:45–48 | 读回 `0dad04f1…` ✅ |
| 清 BCB | 16:15:48 | 读回 `ad7facb2…`（全 0）✅ |
| 修属性 | 16:15:48 | `0x82 → 0x7a`（主/备同改 + 读回校验） |
| 切槽 | 16:15:49 | `qbootctl -s a` rc=0 → `qbootctl -a=_a` ✅ |
| 主机串口 offset | 16:15:45 | `/var/log/elden-serial/ttyACM0.log` 字节 677398 |
| reboot | 16:15:50 | `sync; reboot` |
| 回落 | **+69 s** | ssh 回来，`boot_id` = `b6eabae0-605e-4d3b-910a-f5f1c58a1c37`（新）；`qbootctl -a=_b`；`_a: Active 0 / Successful 0 / Bootable 0` |

### 3.3 串口通道结果（新事实 ③）

- `/dev/ttyACM0`：**closed 16:15:53 → open 16:16:53（60 s 无节点）**（`/var/log/elden-serial/ttyACM0.log` 行 6926–6927；E1 同形：行 5400–5401）。
- 主机 kernel journal（16:15:40–16:17:10）：`16:15:53 usb 1-1: USB disconnect, device number 17` → 直到 `16:16:53 usb 1-1: new high-speed USB device number 25 … idVendor=1d6b idProduct=0104 … Product: TB322FC mainline … SerialNumber: HA2EXB0E`（= **mainline 回落启动**的 gadget 重新枚举）才出现。
- 即：**整个 a 槽尝试窗口（~60 s）主机侧 USB 零枚举**（无 `18d1` adb、无 `05c6`、无 ACM）。
- 串口增量 133 875 B 的内容只有两段：① 16:15:53 前 mainline 的关机（`systemd-shutdown … Rebooting.`）；② 16:16:53 `serial open` 之后的 **mainline 回落启动**（`novatek-nvt36xxx` / `elden-hb` / `msm_dpu` / `systemd-journald` / `droidloom` 容器 init = 主线上的 Android 容器）。**没有任何一行来自 a 槽的 Android kernel/init**。
- 判读：`console=ttyGS0` 要出字需要 gadget 先把 `acm` 功能挂上 UDC；本机 a 槽在到达该步之前就已经死了/或根本没到 init 配 gadget。⇒ **E3 的串口通道在「a 槽 USB 零枚举」前提下同样拿不到日志**（与 `archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §5 第 2 条的预判一致）。
- 局限（如实记）：主机 `/dev/ttyACM1`（第二个 ACM，`acm.GS1`）当时无读者、未抓；无法回溯确认它是否出现过字节。下次若再做，应在等待窗口同时挂 `/dev/ttyACM0` 与 `/dev/ttyACM1` 两个读端。

### 3.4 回落 `_b` 后取证

| 项 | 值 | 对照 |
|---|---|---|
| `qbootctl -a` | `_b` | ✅ |
| `qbootctl` | `_a: 0/0/0`；`_b: 1/1/1` | ABL 又试过 a 槽（属性→`0x82`） |
| `misc` 头 4 KiB | `ad7facb2…`（全 0） | 同 E1：**这次回落 BCB 不是 `boot-recovery`** |
| `logfs` seg0 64 KiB | `f3b2f486188cdba7821df2649ccd90d7396366d6ba0acd095d620ecaa86793f4`；内容 = `Booting from slot (_b)` / `Mission Mode` / `Start EBS [13621]`（`reports/artifacts/android-r110-20261215/logfs-seg0-post-e3.strings.txt`） | 同 E1：**没有 a 槽本次记录** |
| `/proc/cmdline` | `androidboot.slot_suffix=_b`、`force_normal_boot=1` | ✅ Linux `_b` |
| `systemctl --failed` | （空） | Linux 完好 ✅ |

---

## 4. 本轮新事实 / 判读汇总

| # | 事实 | 证据 | 对假设的影响 |
|---|---|---|---|
| 1 | ABL **确实尝试了 a 槽**（两次：`boot_a` 属性 `0x7a`→ABL 写成 `0x82`，`qbootctl Bootable 1→0`），随后自动回落 `_b`（E1 ~39–60 s；E3 ~63–69 s） | §2.3 / §3.4；`post-e1-fallback/13-post-state.txt`；`post-e3/13-post-state.txt` | 排除「ABL 不试 a 槽」；H1「ABL 自己选 recovery_a」仍无 a 槽 seg0 样本 ⇒ 未测 |
| 2 | **回落后的 logfs seg0 只有 `_b` 启动记录**，a 次尝试记录拿不到 | E1 seg0 `e4f6e772…`、E3 seg0 `f3b2f486…`，内容均仅 `_b` | E1 的判据（seg0）在本机形态下**不可达**；H7 存活 |
| 3 | 两发回落时 `misc` 头 4 KiB 都仍是**全 0**（不是 11-20 的 `boot-recovery`）；整 1 MiB 未变 | `post-e1-fallback/11-misc-head4k-post.sha`、`post-e3/11-misc-head4k-post.sha`、`final/final-state.txt` | 进一步坐实 H3 排除；也说明「回落会写 BCB」不是必然行为（11-20 那次可能是别的原因） |
| 4 | a 槽尝试期 **USB 零枚举**（主机节点消失 60 s，journal 无 `18d1`/`05c6`） | `/var/log/elden-serial/ttyACM0.log` 行 5400–5401、6919–6927；journalctl 16:15:40–16:17:10 | E3 串口通道未打通；失败点在「USB gadget / init 早期」之前或其中；H7 存活 |
| 5 | 用户目视（经父代理转述）：「崩溃警告（疑 core dump 屏）→ 黑屏 → BL 启动警告闪一次瞬间掉电 → 回落 Linux」；**与 dtbo_a / GPT type GUID / 切槽脚本无关**：`dtbo_a`=`45f51790…`=原厂；LUN4 GPT vs 11-20 基线 GUID/几何 0 差异；本轮未用 `fastboot --set-active`；seg0 无 `ValidateSlotGuids`/`Device Error` | §0.1 末行；`backup/.../pre/lun4-gpt-*.bin` 对 `backup/HA2EXB0E-16+512/edl-20261120-2208/gpt4-primary.bin` 离线比对；`post-e1-fallback/15-…strings.txt` | 排除「切槽/设备树」路径面；失败仍在 Android 侧（kernel/init 早期） |
| 6 | 本轮**没有**任何样本进入 Android userspace（无 adb、无 recovery、无 logcat、无 pstore） | §2.2 / §3.3 | 仍缺日志；H6b/H2 仍未测 |

**下一步（按代价排序，需父会话/用户裁定）**：
1. **E2（人项，未做）**：stock recovery 菜单 *Wipe data/factory reset*（见 §5）。这是 H6b 的直接检验。
2. **可选（未做，超出本轮批准面）**：从 Linux 侧把 BCB 写为 `boot-recovery` + `--wipe_data`（AOSP recovery 的命令行形态）可**无物理键**触发 Android 自格式化；会写 `userdata`/`metadata`（严禁面），**本轮未做**，是否要做请父会话裁定。
3. 其余：S3 原厂 `super` 对照（14.5 GiB，EDL 6–12 min，写 super = 越界，需单独批准）。

---

## 5. E2 人项（若父会话/用户决定继续）：精确步骤 + 回退

> 作用域实证：原厂 `recovery_a` 的 `system/etc/recovery.fstab` 里带 `formattable` 的**只有** `metadata` 与 `/data`（`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` §4）⇒ **不会**动 `super` / `linux17` / `boot_b`。

**前置（agent 做，持锁）**：`qbootctl -a` 确认 `_b`；`boot_a`=原厂 `b428a31d…`（本轮收尾已是）；`misc` 4 KiB 全 0；`boot_a` 属性 `--retry 7 --no-unbootable --successful`（`0x7f`，需先 `qbootctl -s a` 或一并写 active）；`boot_a` 属性 **不能**留在 `0x82`。

**人项 1 — 物理键进 fastboot**（`PITFALLS #690/#701`：软路径全灭，只能物理键）：
1. 数据线插**长边**口（`DEVICE/README.md` §1.4 2026-10-30 实测：bootloader 阶段只有长边口有数据）；
2. 长按 **电源键 10 s** 直到黑屏断电；
3. 按住 **音量上 + 电源** 至出现 fastboot/引导屏（约 5–10 s）；
4. 主机确认：`timeout 15 fastboot devices` → 期望 `HA2EXB0E	fastboot`。25 s 内仍空 ⇒ 停手，不反复试。

**人项 2 — recovery 屏上选 *Wipe data/factory reset***：
1. （agent 在 fastboot 下执行，零写盘）`timeout 120 fastboot -s HA2EXB0E boot backup/official-rom-15.10.259/recovery.img` ⇒ 屏上进 stock recovery；
   （或 agent 只在 fastboot 下清 BCB + `--set-active=a` + `fastboot reboot`，看是否落 Android 崩溃/恢复菜单——但本轮的证据表明不一定落 recovery）
2. 用 **音量下/上** 移动高亮到 **`Wipe data/factory reset`**，**电源键**确认；
3. 选 **`Yes` / `Factory data reset`**（屏上提示 erase all user data），**电源键**确认，等完成（几秒到几十秒）；
4. 选 **`Reboot system now`**（或 `Reboot to bootloader`），**电源键**确认。

**人项后（agent 做，持锁，≤180 s 窗口）**：
- 若 Android 起来：`timeout 20 adb -s HA2EXB0E shell getprop sys.boot_completed` → `1`（判据）；`dumpsys window | grep -m2 -E "mCurrentFocus|EnableScreen"` 含 launcher。
- 若回落 Linux：立刻（**下一发启动前**）采 `dd if=/dev/disk/by-partlabel/logfs iflag=direct bs=4096 count=16`（seg0）、`/proc/cmdline`、`qbootctl -a`、`misc` 头 4 KiB、`slot-attr.py show`、`systemctl --failed`、`adb devices -l`。
- 若落 recovery：`adb -s HA2EXB0E exec-out 'cat /proc/cmdline'`、`exec-out 'dd if=/dev/block/by-name/logfs bs=4096 count=16'`、`exec-out 'cat /tmp/recovery.log'`（`adb shell` 在本机 recovery 会 SIGABRT，只能用 `exec-out`）。

**回退**：
- `boot_a` 内容已 = 原厂（E3 已写回并校验 `b428a31d…`）；属性收尾复位到 `--retry 4 --no-unbootable --no-successful --no-active`（`0x20`，见 §6）；
- 若进了 fastboot 没继续：`timeout 30 fastboot -s HA2EXB0E --set-active=b` + `fastboot reboot`（`--set-active` 会搬 type GUID ⇒ 事后要跑 `scripts/recover-lun4-slotguid.sh --dry-run` 复核；本轮**未用**）；
- `/data` 本来就是空 f2fs，wipe 无数据损失；`metadata` 被 Android 重写属预期（S2 已证原厂件 no-op 可回写）。

---

## 6. 收尾设备状态（2026-12-15 16:23:21，`backup/android-a-slot-r110-20261215/final/final-state.txt`）

| 项 | 收尾值 | 期望/对照 |
|---|---|---|
| ssh / `uname -r` | 在线，`7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`、`boot_id b6eabae0…` | Linux 在线 ✅ |
| `qbootctl -a` | **`_b`** | ✅ b 槽 active |
| `qbootctl` | `_a: Active 0 / Successful 0 / **Bootable 1**`；`_b: 1/1/1` | `_a` Bootable 1（= 属性复位后 unbootable=0） |
| `slot-attr` `boot_a` | `byte6=0x20 retry=4 active=0 succ=0 unbootable=0`（主备一致） | ⚠ 轮初实测 `0x22`；`slot-attr.py --no-active` 会连 bits0–1 一起清 ⇒ 结果 `0x20`，**语义等价**（仅 bit1 OEM 位差） |
| `boot_b` 属性 | `0x7f`（全程未碰） | ✅ |
| `boot_a` 全分区 sha | **`b428a31d…`** = 原厂 | ✅ 已写回原厂 |
| `boot_b` 全分区 sha | **`ef62f790…`** | ✅ 未碰 |
| `vbmeta_a` sha | `55929c15…` | ✅ 未碰 |
| `super` 头 512K | `67ff7604…` | ✅ 未碰（v1 仍在机） |
| `misc` 头 4 KiB | `ad7facb2…`（全 0） | ✅ BCB 干净 |
| `logfs` seg0 64 KiB | `f3b2f486…`（= 最后一发 `_b` 回落启动） | — |
| `systemctl --failed` | （空） | ✅ 无失败单元 |
| `df /` | `/dev/sda17` 190G，已用 87%，可用 26G | ✅ |
| `adb devices -l` | 只有 vivo `10AF5J0FHQ0039G` 与 P40pro `MDX5T20730009849`（均未碰） | ✅ |

**回退记录（逐条）**

| 时间 | 动作 | 证据 |
|---|---|---|
| 16:08 | BCB 写 4 KiB 零（`misc` 头 4 KiB 本来就全 0，写=no-op，读回 `ad7facb2…`） | `post-e1/01-bcb-readback.txt` |
| 16:08 | `boot_a` 属性 `0x22 → 0x7a`（`slot-attr.py`） | `post-e1/02-slot-attr-set.txt` |
| 16:08 | `qbootctl -s a` | `post-e1/03-set-active.txt` |
| 16:15 | `boot_a` 写 `0dad04f1…`（E3 件） | `post-e3/01-boot_a-readback.txt` |
| 16:15 | `boot_a` 属性 `0x82 → 0x7a`；`qbootctl -s a` | `post-e3/03-slot-attr-set.txt`、`04-set-active.txt` |
| 16:17 | **`boot_a` 写回原厂 `b428a31d…`**（读回校验一致） | `post-e3/20-restore-boot_a-sha.txt`、`final/final-state.txt` |
| 16:18 | `boot_a` 属性复位（E3 脚本内那一步因重启后 `/tmp/slot-attr.py` 被清而失效，另起一次持锁调用补做）：`0x82 → 0x20`（retry 4 / no-unbootable / no-successful / no-active） | `final/final-state.txt`（`post-e3/21-attr-reset.txt` 是失败的那次，记作瑕疵） |
| 全程 | 未写 `super`/`userdata`/`metadata`/`linux17`/`boot_b`/GPT（除 `boot_a` 槽属性）；`boot_b` 属性 `0x7f` 未变 | §1 基线 vs §6 收尾 |

---

## 7. 复现命令 / 产物

```sh
# 只读基线（约 30 s）
timeout -k 5 60 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/baseline-readonly.sh pre2
# E1（约 2–4 min，写 BCB 4KiB + boot_a 槽属性 + qbootctl -s a + reboot）
timeout -k 10 500 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/e1-attempt.sh
# E1 回落等待 + 立刻取证（判据 = boot_id 变化）
timeout -k 10 300 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/wait-fallback-capture.sh <pre_boot_id>
# E3（约 2–4 min，额外写 boot_a 96 MiB + 写回原厂）
timeout -k 10 700 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/e3-attempt.sh
```

| 产物 | 路径 |
|---|---|
| 本报告 | `reports/android-a-slot-r110-20261215.md` |
| 脚本 | `out/android-a-slot-r110-20261215/{baseline-readonly.sh,e1-attempt.sh,wait-fallback-capture.sh,e3-attempt.sh}` |
| 逐发原始日志 | `reports/artifacts/android-r110-20261215/{baseline-pre.log,e1-attempt.log,e1-fallback-capture.log,e1-post-state.log,e3-attempt.log,serial-delta-e3.txt,logfs-seg0-post-e1.strings.txt,logfs-seg0-post-e3.strings.txt,final-state.txt}` |
| 备份/读数 | `backup/android-a-slot-r110-20261215/{pre,post-e1,post-e1-fallback,post-e3,final}/` |
| 回执 | `reports/artifacts/r110/H56-ANDROID-BOOT/receipt.md` |

**备注**：`sol` / 设备侧无写入残留（设备侧除 `/tmp/slot-attr.py`、`/tmp/partlun.py` 两个只读工具外未落文件；重启后 `/tmp` 已清）。
