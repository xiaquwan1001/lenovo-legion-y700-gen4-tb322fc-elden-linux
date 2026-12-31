# 路线 6 主机侧调研：原厂安卓分区 ZUXOS 部署方案考察与上机实证计划（2026-12-20）

> 性质：**纯主机侧调研**（本轮零设备动作：未 ssh / adb / fastboot / qdl / EDL / 刷写；无已有文件改动；未 commit；未改 SSOT；未外发）。唯一新写文件 = 本报告。
> 时间：2026-12-20 14:1x CST（UTC 06:1x）；基线 HEAD `c43099d20a`（工作区 63 项 peer 脏文件原样未动，`git diff --cached` = 0）。
> 口径：`[事实]` = 本轮主机可复跑命令或仓内文件行/节直接证据；`[推断]` = 由事实推出；`[未证实]` = 证据不足，不得当结论。
> 前置阅读：`reports/android-line-history-retrospective-20261219.md`、`reports/android-line-history-followup-20261220.md`、`reports/android-aslot-rawdump-rootcause-20261218.md`、`reports/linux-rebuild-plan-20261218.md`、`reports/incident-20261219-mobian-rootfs-mistake.md`、`reports/android-linux-destroyed-20261218.md`、`reports/android-clean-boot-route-20261219.md`、`archive/20261219-denial-line/denial-layout-20261218.md`、`DEVICE/README.md` §1.1/§2、`TASKS/HUMAN.md` H57、`TASKS/GAPS.md` Q5/风险登记。

---

## 0. 回执（数字先行）

1. **设备当前在 Linux b 槽（12-20 12:2x 只读核验）**：vk212、Debian forky/sid、`/dev/sda17` 189G/7.5G、已装 1082 包、`systemctl --failed`=0、桌面 sid 官方 phoc/phosh 0.59.0；`droidloom` 未装；传感器安全态（`reports/progress-consolidated-20261220.md` §0/§1；`DEVICE/README.md` §1.1 顶条）。本轮未上机。
2. **LUN0 GPT 现盘 = 18 项双轨表，不是 Denial 16 项 canonical** `[事实]`：12-19 21:4x 设备只读 `dd if=/dev/sda bs=4096 skip=1 count=5 | sha256sum` = `5dabc07f754361be8cb5baf611feb441afdf3716bfb60becefc39ac2a1a48a8d`（`reports/android-clean-boot-route-20261219.md` §6 #3）；本轮主机实算 `backup/android-restore-20261218/gpt/gpt0-primary.bin[4096:24576]` 的 sha256 **正好等于** `5dabc07f…`，解析出 18 项（`super` 22.00 GiB、`userdata` 256.75 GiB、`linux17` 193.00 GiB @`73277435..123871226`、`rawdump`、`pstoredump`、`pstoreblk`）。**与仓内 canonical `DEVICE/gpt-denial-limbus64/`（16 项：`denial` 386.11 GiB + `userdata` 64 GiB，主表 sha `3c158ad6…`）不一致** ⇒ `elden-gpt-guard.py` / `make-stock-guarded-xml.py` / `t2-stock-lun45.sh` 写后 guard / `android-ksu-flash.sh` §2b 在本现盘上会判 DRIFT / 拒刷（`scripts/elden-gpt-guard.py:8-14,35`；`scripts/make-stock-guarded-xml.py:8-13,31`；`scripts/android-ksu-flash.sh:122-143`；`scripts/t2-stock-lun45.sh:114-115,150`）。**这是本轮新发现的首要前置阻塞**。
3. **安卓 a 槽现状（12-19 21:4x 只读基线，12-20 未重读）**：`qbootctl -a` = `_b`；`boot_a` = 原厂 Android boot `b428a31d…`、`byte6=0x22`（active=0/succ=0/**unb=0**/tries=4）；`boot_b` = vk212 `d7265948…`、`byte6=0x77`；`vbmeta_a` = 自签 Flags=1 `419e01ac…`；`vbmeta_system_a` = 原厂 `910e013b…`；`super` = 原厂 super（head512k `12c35980…`）**+ 20 KiB debug adb 补丁 5 块（仍在）+ E-I 完好 capex 5 段（现盘读回 = `e-i/rb`）**；`metadata` = `0aa4d38c…`；`misc` head4k = 全 0 `ad7facb2…`；`rawdump` = `2d2fbe8e…`（12-18 旧 minidump）；`userdata` 256.7 GiB、head8k `9f1dcbc3…`（`reports/android-clean-boot-route-20261219.md` §1.2、§2.2、§2.3、§6）。
4. **a 槽是否已能进桌面 = 未知**：E-I（换 GSI 完好 capex）12-18 16:04 那一发只观测到 **+14 s** 即中断、无 `post/result.txt`，`out/android-aslot-invest-20261218/e-i/post/observe.log` 仅两行（+0 s / +14 s，均只有他人机 P40）；`sys.boot_completed=1` 从未在 a 槽取得过（`reports/android-aslot-rawdump-rootcause-20261218.md` §7；`reports/android-clean-boot-route-20261219.md` §2.3、§9 #1-2）。
5. **已确认根因链（技术侧，全部有证据）**：① `metadata` 根 inode 损坏（r121 a 槽启动写坏 `df4843e3→a4a7b81a`）→ `F2FS-fs (sda13): Failed to read root inode`；② 原厂 `vbmeta_system_a` hashtree 按 11.25 GiB 算、机上是 slim/异尺寸 `system_a` → `verity: Hash device is too small (-E2BIG)`（当前 `vbmeta_a` 已 Flags=1 verity off 绕开）；③ **原厂 ROM 包自带 `com.android.ondevicepersonalization.capex` 损坏**：deflate `invalid distance code`、offset `0x269000` 起 57,344 B 全零段 = 原厂 rawprogram 14 扇区空洞 → apexd 未挂 → `BOOTCLASSPATH` 50 项 vs 预编译镜像 51 项 → `boot-framework-adservices.art` component count 31 > 30 → zygote `NoClassDefFoundError` → `system_server` 不启动 → 卡 ZUXOS 动画（`reports/android-aslot-rawdump-rootcause-20261218.md` §0、§4、§6；`reports/android-line-history-retrospective-20261219.md` §2.1 T4/T5/T7；`TASKS/HUMAN.md:92` H57）。
6. **方案候选 6 个，推荐顺序 = C0（零新写单发）→ C1（capex 原位修复）→ C2（干净原厂 super + 只补 capex，作为生产/Limbus 基线）；C3（护栏全量线刷）需先解决 canonical 漂移；C4（原厂 GPT+patch0+`-w`）判禁止；C5（Denial 布局重建）高不可逆、需用户另裁**（§2）。
7. **上机实证全部门序放最后**（§3）：G0 主机前置 → G1 设备只读基线 → G2 用户裁决/物理窗口 → G3 写前备份与覆盖判据 → G4 写面（仅当选 C1/C2）→ G5 a 槽单发与观测 → G6 回 Linux 与还原 → G7 收尾。**未过 G0/G1 不得执行 G3+**；`qdl`/`fastboot` 写入口仍按 `AGENTS.md`「fastboot 优先、能不进 EDL 不进 EDL」，本报告只列方案不执行。
8. **与 armlinux-gaming 仓 Limbus root 捕获接口**（§4）：R8/KSU 套件与 R0–R4 均要求 **a 槽 stock 259 + root 目标已上线（`ro.boot.slot_suffix=_a`）**，当前**尚不满足**（ZUXOS a 槽未实证进桌面；且 `android-ksu-flash.sh` §2b Denial 护栏在本现盘会 `exit 3` 拒刷，需先解 GPT canonical 问题或经批准改护栏）。回 Linux 优先 ABL 失败回落或 `qbootctl`；禁止重复 `--set-active`；证据落 `out/limbus-rootcap-r121-20261217/run-*` → `reports/artifacts/limbus-r121-host-20261217/run-*/`（`out/limbus-rootcap-r121-20261217/RUNBOOK.md:41-65`）。

---

## 1. 当前设备分区 / 槽位 / 安卓 a 槽状态与已确认根因

### 1.1 设备/根/槽位现态（最近实测点 + 未重读项）

| 项 | 值 | 证据 |
|---|---|---|
| 在机 / 内核 / 根 | Linux 在线；vk212 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；Debian forky/sid；`/dev/sda17` 189G（`PARTLABEL=linux17`，LABEL `linux`）；已装 1082 包；`systemctl --failed`=0 | `reports/progress-consolidated-20261220.md` §0/§1；`DEVICE/README.md` §1.1 顶条；`reports/android-clean-boot-route-20261219.md` §1.1 |
| 槽（12-19 21:4x 只读实测） | `qbootctl -a` = `Active slot: _b`；cmdline `androidboot.slot_suffix=_b`；`boot_b` sha `d7265948…e46b41`（vk212 回滚件）、`byte6=0x77`（active=1/succ=1/tries=6）；`boot_a` sha `b428a31d…98f20`（原厂 Android a 槽 boot）、`byte6=0x22`（active=0/succ=0/unb=0/tries=4）；`abl_a=0x0b`/`abl_b=0x7f` | `reports/android-clean-boot-route-20261219.md` §0、§1.2、§6 #2/#5/#6/#7 |
| LUN4（12-19 21:4x 只读实测） | hdr+entries sha `3ba79137…972d4f`（= 12-18 实验后写回的 pre 形态）；`boot_a`/`init_boot_a`/`vendor_boot_a`/`dtbo_a` = 原厂；`vbmeta_a` = 自签 Flags=1 `419e01ac…16f31`；`vbmeta_system_a` = 原厂 `910e013b…f7dc`；`init_boot_a`=`e8206b81…`、`vendor_boot_a`=`326d5c32…` | `reports/android-clean-boot-route-20261219.md` §1.2、§6 #8/#9；`backup/android-aslot-invest-20261218/pre/` |
| LUN4 备份锚点（主机） | `out/android-aslot-invest-20261218/restore/lun4-main.bin` 24576 B sha `e896ade2…`；`backup/android-aslot-invest-20261218/pre/lun4-backup.bin` sha `75aeb89e…`；`pre/lun4-primary.bin` 为 139264 B 快照 sha `0e112a0c…`（本轮实算） | 本轮主机 `sha256sum`；`reports/artifacts/android-aslot-invest-20261218/reset-ei-gpt.log:3,24` |
| LUN0 GPT（12-19 21:4x 只读实测） | hdr+entries sha `5dabc07f…a48a8d`；**18 项双轨表**（见 §1.2）；与本轮主机实算 `backup/android-restore-20261218/gpt/gpt0-primary.bin[4096:24576]` 逐字节同 sha | `reports/android-clean-boot-route-20261219.md` §6 #3；本轮 Python 解析与 `sha256sum` |
| 12-20 未重读项 | 本轮未 ssh/fastboot，**GPT/LUN4/槽属性/各分区 sha 自 12-19 21:4x 后无新一轮读数**（12-20 只读核验的是内核/根/包/failed）；`reports/android-line-history-followup-20261220.md` §4 #4 亦记“12-19 事故后 GPT 是否变化未读设备 GPT” | 本轮自证零设备命令 |
| 12-18→12-19 的布局变化 | 12-18 20:45 写入的是 Denial 16 项表（`denial` 386.11 GiB / `userdata` 64 GiB）；12-19 19:09–21:4x 设备已回到 18 项双轨（`linux17` 193G）且根为 forky/sid；**这段恢复过程仓内无报告** ⇒ 成因 `[未证实]` | `archive/20261219-denial-line/denial-layout-20261218.md` §0/§1；`reports/android-clean-boot-route-20261219.md` §2.3；`reports/android-line-history-followup-20261220.md` §4 #4 |

### 1.2 当前 LUN0 18 项表（本轮主机解析 `backup/android-restore-20261218/gpt/gpt0-primary.bin`，4K 扇区）

| # | PARTLABEL | LBA | 大小 | 用途 |
|---|---|---|---|---|
| 0–8 | `proinfo` / `lenovolock` / `lenovocust` / `lenovoraw` / `ssd` / `persist` / `misc` / `keystore` / `frp` | 6..90503 | 小分区 | 出厂/身份/BCB；**不碰** |
| 9 | `super` | 90504..5857671 | 22.00 GiB | 安卓动态分区容器（a 槽 system/vendor/product/odm/…） |
| 10 | `vbmeta_system_a` | 5857672..5857687 | 64 KiB | 原厂（hashtree 按 11.25 GiB 算 → 与当前 system_a 不匹配） |
| 11 | `vbmeta_system_b` | 5857688..5857703 | 64 KiB | 原厂 |
| 12 | `metadata` | 5857704..5874087 | 64 MiB | 12-18 后现 sha `0aa4d38c…`（不是 12-18 的 `29b7be67…` 原厂重建件） |
| 13 | `rawdump` | 5874088..5939623 | 256 MiB | 12-18 取证件 `2d2fbe8e…`（含 r128 Android GKI panic） |
| 14 | `pstoredump` | 5939624..5970343 | 120 MiB | Linux pstore（历史遗留） |
| 15 | `userdata` | 5972392..73277434 | 256.75 GiB | Android `/data`（12-18 recovery 双清后 head8k `9f1dcbc3…`） |
| 16 | `linux17` | 73277435..123871226 | 193.00 GiB | **Linux 根（当前生命线，`/dev/sda17`）** |
| 17 | `pstoreblk` | 5970344..5972391 | 8 MiB | Linux pstore/blk |

- 关键不相交事实：`userdata` 止于 73277434，`linux17` 起于 73277435 ⇒ **在当前 18 项表下，只格式化/`fastboot -w` `userdata`（不换 GPT）不会覆盖 `linux17`**；但一旦换回原厂 16 项表 + `patch0.xml`（`userdata` last=盘尾），`userdata` 会 100% 吞并 `linux17`（12-18 实证，`reports/android-linux-destroyed-20261218.md` §0/§2/§3）。
- **canonical 漂移** `[事实]`：`DEVICE/gpt-denial-limbus64/gpt0_main0.bin` sha `3c158ad6…` 是 16 项（`denial` 22651904..123869178 = 386.11 GiB，`userdata` 64 GiB，无 `linux17`/`rawdump`/`pstoredump`）；内容见 `archive/20261219-denial-line/denial-layout-20261218.md` §1。与当前设备 18 项表**不是同一张表**。下表是受影响护栏：

| 护栏/入口 | 期望 | 在当前 18 项现盘上的结果 | 证据 |
|---|---|---|---|
| `scripts/elden-gpt-guard.py check` | 与 `DEVICE/gpt-denial-limbus64/` 逐字节比 | **DRIFT（rc=1）**；若按提示 `restore` 会写回 16 项 Denial 表 = 改写 LUN0 并抹掉当前 `linux17`/`userdata` 几何 | `scripts/elden-gpt-guard.py:8-14,35,109-151,230` |
| `scripts/make-stock-guarded-xml.py` | 允许区按 Denial canonical 非受保护区算 | 允许区为 Denial 几何；对 18 项盘生成的 guarded XML 需逐条重新核（**不得直接沿用**）；且 `t2-stock-lun45.sh` 写后 guard 期望 Denial canonical ⇒ 写后必 **exit 8** | `scripts/make-stock-guarded-xml.py:8-13,31,49-56,101`；`scripts/t2-stock-lun45.sh:114-115,150` |
| `scripts/t2-stock-lun45.sh` | 原厂全量线刷（LUN4+LUN0，护栏 XML） | 前置/写后 canonical 判据按 Denial；在当前盘**不能按原样执行**（不是安全事故，是工具与现盘不一致） | 同上 |
| `scripts/android-ksu-flash.sh` §2b | fastboot 查 `partition-size:denial=0x60873FB000` / `userdata=0x1000000000` / `pstoreblk=0x800000` | 当前无 `denial` ⇒ `GPT-GUARD FAIL`；`APPLY=1` 直接 **exit 3 拒刷**（KSU 套件刷入前必须解此门） | `scripts/android-ksu-flash.sh:122-143` |

> 判读：**任何写 LUN0/LUN4 或刷 KSU/super 之前，先要有一个显式裁决：把当前 18 项双轨表登记为 canonical（并改护栏/写后判据/`android-ksu-flash.sh` §2b 期望值），还是把设备写回 Denial 16 项 canonical（就是 C5）。** 未裁决前，所有带上述护栏的脚本都不会给出 PASS；本报告不代决（§3 G0）。

### 1.3 安卓 a 槽写面现态（12-19 21:4x 只读实测）

| 对象 | 现值 | 说明 |
|---|---|---|
| `boot_a` | 原厂 Android boot `b428a31d…` | 未被改；unbootable 位 = 0（可被 ABL 尝试） |
| `init_boot_a` / `vendor_boot_a` / `dtbo_a` | 原厂 `e8206b81…` / `326d5c32…` / `45f51790…` | KSU 套件**未上机**（`out/android-root-20261119` 从未刷） |
| `vbmeta_a` | 自签 Flags=1 `419e01ac…`（= `out/android-root-20261119/revert/vbmeta_a_flags1_selfsigned_20261118.img`） | 绕开 `vbmeta_system_a` hashtree 尺寸不匹配；verity off |
| `vbmeta_system_a` | 原厂 `910e013b…` | Flags 原样 |
| `super` | 原厂 super（head512k `12c35980…`；`backup/official-rom-15.10.259/super_{1..8}.img(.zst)` 拼装件纯 sha `0c1b7963…`，总 23,622,320,128 B 读法见报告）+ **debug 20 KiB 补丁 5 块仍在** + **E-I capex 5 段现盘 = `e-i/rb`** | 20 KiB 补丁 = 12-18 E-H 的 system_a/vendor_a build.prop + `init.qcom.usb.rc` 强制 adb（LBA 490538/490539/3351335/3351337/3422683）；E-I 5 段见下表 |
| `metadata` | `0aa4d38c…0aeb2e` | 12-18 用过 `29b7be67…`（原厂重建件）与 `a4a7b81a…`（写坏件）；现值的扫描/格式化成因 `[未证实]` |
| `misc` head4k | 全 0 `ad7facb2…` | BCB 清白 |
| `rawdump` | `2d2fbe8e…bf5919` | 仍是 12-18 取证件；若 a 槽新起一次，sha 变化才是本次新 dump |
| `userdata` | 256.7 GiB；head8k `9f1dcbc3…3d47` | 12-18 user 手工 recovery `Wipe data/factory reset` 后的形态 |
| `logfs` seg0 | 无可用 ABL 记录（FAT12 引导扇区样式字符串） | 不据它判任何事（PITFALLS #703/#937） |

**E-I 5 段（写面 = `super` 内 system_a ext4，5 段共 1588 块 / 6,504,448 B）** `[事实]`（`out/android-aslot-invest-20261218/e-i/README.md`）：

| 段 | LUN0 LBA | 块数 | 内容 | pre sha（原厂坏 capex 态） | rb sha（写完好 capex 态，本轮实算） |
|---|---|---|---|---|---|
| r0 | 303496 | 2 | system_a 起点块（superblock/GD） | `452ee561…` | `374801a5…` |
| r1 | 336269 | 1 | block bitmap | `181baa8a…` | `32dc5f0f…` |
| r2 | 344850 | 1576 | capex 数据 | `80d405c1…` | `274f6e52…` |
| r3 | 3219848 | 1 | inode table（inode 73） | `926c70e1…` | `6e85c892…` |
| r4 | 3243699 | 8 | 新分配数据块 | `864b5297…` | `3f2c5f87…` |

- 好 capex 来源：Google AOSP ARM64 GSI `BP2A.250605.031.A3`（与设备 base OS 同 build）内 `/system/apex/com.android.ondevicepersonalization.capex`，6,492,160 B，sha256 `b3dfad96…92a63`，`apex_manifest.pb version=360499999`、`apex_pubkey sha256=b2bc5a28…e7cbb` 均与原件同（`out/android-aslot-invest-20261218/e-i/README.md`；本轮实算 sha 一致）。
- 现盘歧义 `[事实/未证实成因]`：12-19 21:4x 只读取回的 5 段 sha = `e-i/rb`（好 capex），与 12-18 §7「已复位回 pre」+ 17:14 原厂线刷的叙述矛盾（`reports/android-clean-boot-route-20261219.md` §2.3）。⇒ **G1 的第一步必须是只读复核这 5 段现盘 sha，不能默认需要重写**。

### 1.4 已确认根因（a 槽为何到不了桌面）与证据路径

1. **阶段一（内核/init）已定位两处致命错误**：
   - `metadata` 根 inode 损坏：`F2FS-fs (sda13): Failed to read root inode`（`reports/android-aslot-rawdump-rootcause-20261218.md` §0；r121 写坏 `df4843e3→a4a7b81a`，`reports/android-aslot-root-r121-20261217.md:129`）。
   - dm-verity 尺寸不足：`device-mapper: table: 254:7: verity: Hash device is too small (-E2BIG)`（原厂 `vbmeta_system_a` hashtree 按 11.25 GiB system 算；`backup/official-rom-15.10.259/vbmeta_system.img` `avbtool info_image` 实证）。当前 `vbmeta_a` Flags=1 已绕开。
   - 12-18 用原厂重建 metadata + Flags=1 vbmeta_a + 用户 recovery 双清后，**崩溃循环消失、不再落 recovery，改写为卡 ZUXOS 动画**（`reports/android-aslot-rawdump-rootcause-20261218.md` §2–§4）。
2. **阶段二（userspace）根因 = 原厂 super 内 capex 损坏** `[事实]`：
   - `/system/apex/com.android.ondevicepersonalization.capex` sha256 `0fe083b8…`（设备 md5 `c4d669f3…`）deflate 解压 `Error -3 invalid distance code`；偏移 `0x269000` 起 57,344 B 全零；该 57,344 B 恰为原厂 rawprogram 的 14 扇区空洞；v1 slim super 备份同文件同错 ⇒ **ROM 包共同来源损坏，非某次写盘**（`reports/android-aslot-rawdump-rootcause-20261218.md` §6）。
   - 结果：`/apex/com.android.ondevicepersonalization` ENOENT → `derive_classpath` 导出 `BOOTCLASSPATH` 50 项（logcat:4470）而预编译启动镜像按 51 项编（`Error reading named image component header for /system/framework/boot.art, error: Unexpected component count in /system/framework/arm64/boot-framework-adservices.art, received 31, expected non-zero and <= 30`，`out/android-aslot-invest-20261218/debug/logcat.txt:6409`）→ `SystemServiceRegistry; failed initialization: java.lang.NoClassDefFoundError`（`logcat.txt:13390-13395`）→ `System zygote died with fatal exception` → `init.svc.zygote=restarting`、`system_server` 不存在、bootanim `part3` 无限循环（`reports/android-aslot-rawdump-rootcause-20261218.md` §6；`out/android-aslot-invest-20261218/debug/rootcause-analysis.md`）。
3. **观测通道（原 H7 黑盒）已解**：`rawdump` 分区存 Android minidump（`Raw_Dmp!`、`md_KPMSG` 等；12-18 取证 `rawdump.bin` 268,435,456 B sha `2d2fbe8e…`）；12-18 E-H 的 20 KiB debug 补丁把 a 槽启动的 adb 通道打开（+32 s `adb devices = HA2EXB0E device`），能取 `logcat/getprop/ps`（`reports/android-aslot-rawdump-rootcause-20261218.md` §0/§6；`out/android-aslot-invest-20261218/debug/observe.log`、`out/android-aslot-invest-20261218/debug/logcat.txt`）。
4. **E-I 变量未完成**：12-18 15:58 写入好 capex 5 段（读回 5/5 OK）→ 16:04 `--set-active=a` 启动，+14 s 观测中断；之后 16:13 复位 + 17:14 原厂全量线刷 + 17:23 又写 E-I 5 段 + `--set-active=a`、17:41 落 fastboot、会话中止（`reports/android-aslot-rawdump-rootcause-20261218.md` §7；`reports/android-linux-destroyed-20261218.md` §1）。**“换好 capex 是否就能进桌面”从未被判定**。

### 1.5 其他硬约束/风险（来自既有结论）

- **三次毁 Linux 根**：11-17 全量回原厂、11-18 `fastboot -w`、12-18 `t2-stock-lun45.sh`（原厂 rawprogram + `patch0.xml`）+ `fastboot -w`；机制 = `patch0` 把 `userdata` 扩到盘尾吞掉 `linux17` 193 GiB + mke2fs 元数据覆盖（`reports/android-linux-destroyed-20261218.md` §0/§2/§3；`reports/android-line-history-retrospective-20261219.md` §3 R1）。
- **`fastboot --set-active` 半完成态砖两次**（11-20、11-21）：会搬 type GUID，连续/中断调用留半完成态 → `ValidateSlotGuids: BootableSlot _b does not have valid guids`（`reports/android-line-history-retrospective-20261219.md` §3 R2；`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md`）。
- **recovery adbd 在 user build 结构性不可用**（`shell_service.cpp:380` SIGABRT）⇒ recovery 取证/脚本不可依赖 adbd（`reports/android-boot-recovery-r127-20261217.md`）。
- **`fastboot getvar all | head` 截断会打死 ABL fastboot USB 栈**（PITFALLS #584；12-18 实锤）。
- **管道吞 rc**（`bash … | tee` 未 `pipefail` 吞 `exit 4`，12-18 直接事故）⇒ 一律 `set -o pipefail`/`PIPESTATUS`（`reports/android-linux-destroyed-20261218.md` §4 #3）。
- **五条 E 门 plan-only**（selftest 47 cases 绿、cpg 41/41 登记、生产接线 0；`reports/android-line-history-followup-20261220.md` §2）⇒ 本轮 §3 的检查清单是人工约定，无机械拦截。
- **无 `linux17` 全量归档 / 当前新根备份未证**：12-18 时 `linux17` 被毁无全量归档；现在 12-19 起的 forky/sid 新根来源/构建记录 `[未证实]`，是否在主机/云盘有完整备份 `[未证实]`（`reports/linux-rebuild-plan-20261218.md` §0；`reports/android-line-history-followup-20261220.md` §4 #1；`reports/progress-consolidated-20261220.md` §1）⇒ **C4/C5 前必须先解决“当前 Linux 根可恢复”**。
- 主机磁盘本轮 `df -h /` = 937G 总 / **173G 可用**（12-18 时曾 67G）；`backup/official-rom-15.10.259` = 11G、`backup/android-aslot-invest-20261218` = 8.5G、`out/android-aslot-invest-20261218` = 1.5G。全量 22 GiB super 备份/整件组装在主机空间上可行，但必须先核空间门（本报告不执行）。

---

## 2. ZUXOS 部署方案候选（逐项）

> 目标口径：**在保留 Linux b 槽双系统前提下，让原厂安卓分区上的 ZUXOS（原厂 259 系统）能部署并上机实证（`sys.boot_completed=1` 进桌面）**。原厂 a 槽分区 = `boot_a`/`init_boot_a`/`vendor_boot_a`/`dtbo_a`/`vbmeta_a`/`vbmeta_system_a`（LUN4）+ `super`/`metadata`/`userdata`（LUN0 前段）；Linux = `boot_b` + `linux17`（`/dev/sda17`）。
> “写盘”列三件套：**GPT** = LUN0 主/备表；**userdata** = userdata/metadata 格式化/写；**super** = super 分区（含块级修复）。

### 2.1 候选总表

| ID | 方案 | 影响分区 / 写面 | GPT 写? | userdata 写? | super 写? | 备份需求 | 回滚路径 | 不可恢复风险 | 预期结果 |
|---|---|---|---|---|---|---|---|---|---|
| **C0** | **保留 Linux b 槽双系统、零新写单发**（用现盘 E-I 态直接 a 槽启动实证） | 仅 LUN4 槽 active 位（`qbootctl -s a`；非 LUN0 GPT、非 super/metadata/userdata） | 否 | 否 | 否 | LUN4 pre 双表（已有 `e896ade2…`/`75aeb89e…`/`0e112a0c…`）、`misc` head4k（`ad7facb2…`）、`rawdump`（`2d2fbe8e…`）、5 段 pre（`e-i/pre`）与 rb 已在 | ABL 失败自动回落 b（r110 ~60–69 s；r128 9 连崩后回落）；回 Linux 后 `qbootctl -s b`/`slot-attr.py set b --retry 7`；砖态 → EDL 写回 LUN4 pre 双表（`linux-gpt-apply.sh --lun 4`，`07b-reset-gpt.sh` 实测走过） | **低**：唯一写面 = 槽 active 位；禁用 `--set-active`、只单发、写前留 pre，历史两次砖均来自 `--set-active` 重复/中断；**不碰 LUN0/linux17** | 直接判定「E-I 好 capex（+debug adb）是否足以让 a 槽进桌面」；若 `sys.boot_completed=1` → 立即得到可用 ZUXOS（但含 debug 补丁，生产基线见 C2） |
| **C1** | **修复 capex（E-I 原位 5 段替换）** | `super` 内 5 段：LBA 303496×2 / 336269×1 / 344850×1576 / 3219848×1 / 3243699×8（6,504,448 B） | 否 | 否 | **是（块级 5 段）** | pre 5 段（`out/android-aslot-invest-20261218/e-i/pre/`；备份副本 sha 同 = `backup/android-aslot-invest-20261218/e-i-reset-readback/r*.bin`）、rb 5 段（`out/android-aslot-invest-20261218/e-i/rb/`）、LUN0/LUN4 GPT 双表、`misc` head4k、`rawdump`；建议保留 current super 5 段加整件（stock fragments 11G 在库） | 写回 `e-i/pre` 5 段（`07-reset-ei.sh` 实测 5/5 读回一致）+ 清 `misc` + 回 Linux b；若整件路径则重刷原厂 super | **中低**：只在 `super` 内、LBA 范围明确且不碰 `linux17`（`super` 止于 5857671 ≪ `linux17` 起 73277435）；最坏 = a 槽仍不起/卡动画，可回滚；EDL 会话中断导致 USB 失联（12-19 #949 `qdl reset aborted` 同形）需用户物理恢复 | 消除 zygote `NoClassDefFoundError` 这一已证因；**是否进桌面仍未知**（E-I 未观测完；可能还有其他 userspace 门槛） |
| **C2** | **原厂 super 恢复（干净基线）→ 再只补 capex**（= 生产/Limbus 干净 ZUXOS） | `super` 整分区（原厂 8 分片拼装 15,607,586,816 B；`super` 分区 22 GiB）；再去掉 20 KiB debug 补丁、只保留/重放 E-I 5 段 | 否 | 否（若保留现 12-18 双清后的 userdata/metadata） | **是（整分区 15.6 GiB 或分片写）** | 当前 super（至少 5 段 + debug 5 块 pre；建议整 super 备份，主机 173G 可用）+ GPT 双表 + `misc` + `metadata`/`userdata` head 快照 | 重刷原厂 super + 回写 pre 5 段；或写回当前 super 备份；LUN4 不动 | **中**：仅 `super`；风险 = 整分区写期间中断/尺寸不符/拼装件 sha 不符；**不碰 linux17** | 得到**不含 debug 补丁**的干净 ZUXOS 259 + 好 capex；作为 Limbus R2/B0 干净基线；**但无强制 adb 观测通道**（需用户在屏上过向导/开开发选项或保留 debug 补丁做过渡） |
| **C3** | **护栏版原厂全量线刷**（`scripts/t2-stock-lun45.sh` 路径；LUN4+LUN0 原厂数据写入） | LUN0 37+21 分区写入（793.6 MiB + 14.9 GiB）+ LUN4 全量；**GPT 不换**（护栏 XML 剥掉 gpt_main0/backup0 + patch0）；是否 `-w` = 用户选 | 否（设计上不换 GPT；当前盘需先把 canonical 改为 18 项或先写回 Denial 才能过工具） | 可选：`fastboot -w` 只擦 metadata+userdata（当前 18 项表下不碰 linux17；若表是原厂 16 项则**会毁 linux17**） | 是（全量写回原厂 super → capex 回到坏件，需再叠 C1） | 大量：LUN4 pre 双表 + LUN0 GPT 双表 + 关键分区（boot_a/super/metadata/userdata/misc）+ 当前根可用备份；`t2-stock-lun45.sh` 自带写前六 LUN dump | 写回 pre GPT 双表 + 原厂/自签关键分区；代价高 | **中高**：工具当前与现盘 canonical 不一致（写后 guard 必 exit 8 停、不 reset）；`t2-stock-lun45.sh` 是 12-18 事故直接脚本（虽已改 guarded XML，仍需按 G0 裁决）；整包写面大 | 回到「原厂 Android 镜像全集」基线，但 capex 仍坏 ⇒ 仍不能进桌面；只适合作为「重建干净 Android 分区」的前置，再叠 C1 |
| **C4** | **原厂全量线刷（原厂 `rawprogram`+`patch0.xml`）+ `fastboot -w`** | LUN0 整表换回原厂 16 项 + `patch0` 把 userdata 扩到 449.75 GiB + mke2fs 覆盖旧 `linux17` 区间；LUN4 全量 | **是（换回原厂 16 项）** | **是（userdata 扩到盘尾 + 全盘 mke2fs）** | 是（原厂坏 super） | 无可行备份（`linux17` 193G 本体无归档；当前新根是否可重建 `[未证实]`） | 只能重建 Linux（`reports/linux-rebuild-plan-20261218.md`），数据不可恢复 | **高 / 不可恢复**：已实证 3 次毁 Linux 根（11-17/11-18/12-18）；当前 `linux17` 会被 100% 覆盖 + mke2fs 元数据落区间 | **判禁止**：与「保留 Linux b 槽双系统」目标直接冲突；即使成功也因 capex 坏不能进桌面 |
| **C5** | **Denial 布局重建（16 项 canonical）+ ZUXOS 最小安卓集** | LUN0 GPT：写回 `DEVICE/gpt-denial-limbus64/`（`denial` 22651904..123869178 386.11 GiB、`userdata` 5874688..22651903 64 GiB、删 `linux17`/`rawdump`/`pstoredump`）；重建 `userdata` fs（64 GiB 分区 vs 现 256.7 GiB fs 超界，必须重建）；写 `denial` 根 | **是** | **是** | 否（super 几何不变） | 需要：LUN0 pre 双表、当前 Linux 根非再生状态 tar（现根已用 7.5G，可 tar）、`userdata`/`metadata` pre、当前 super 5 段；主机 173G 不能存整 386G 分区镜像，整分区备份不可行 | `linux-gpt-apply.sh --restore` 回 18 项表 + 重写 Linux 根到 `linux17`；Denial 根需重放（已有 rootfs 重建资产，见 `reports/linux-rebuild-plan-20261218.md`） | **高**：GPT 写 + 删除/重建 `linux17`/`userdata` 几何；当前 Linux 根必须可重建/已备份；摘错表或中断 = 砖 + Linux 不可起 | 回到 2026-12-18 20:45 设计的「最小安卓 + 386 GiB Linux 根」；但与当前已回归的 18 项布局/护栏/根不一致，且需先解决「当前根备份/重建」；**不建议在 ZUXOS 部署目标下作为首选** |

### 2.2 推荐路线（按最小写面 / 最快证伪排序）

1. **先 C0（零新写）**：现盘已经是「原厂 super + debug adb + E-I/rb 好 capex」；唯一缺的是**把 12-18 没观测完的那一发观测完**。若 +32 s adb 后 `sys.boot_completed=1` 且 `system_server` 在、`service.bootanim.exit=1` → 直接证明 E-I 成、ZUXOS 可起；若仍 `NoClassDefFoundError` 或缺其他 → 得新根因（不盲目写 C1 重放同 5 段）。
2. **C1 只在 G1 只读复核发现现盘 ≠ `e-i/rb` 时执行**；若现盘 = `e-i/rb`，**不要重复写同 5 段**（写相同块无收益、只增加 EDL 风险）。
3. **若 C0 成功但要把系统当生产/Limbus 基线** → 走 **C2**：用原厂 super 整件覆盖（去掉 debug 补丁）+ 再用已验证的 E-I 5 段补 capex（= 干净 ZUXOS 259）。原因：debug 补丁改了 `system_a`/`vendor_a` `build.prop` 并强制 adb（20 KiB 5 块），不是原厂态；Limbus root 捕获要求真实 stock 基线（`reports/limbus-rootcap-plan-20261215.md` §4 R2/R7；`reports/limbus-rootcap-baseline-r127-20261217.md` §2 真值表 = 原厂 build.prop/libc/libbinder/init.rc）。
4. **C3 仅在 C2 不足（例如需要重建 boot_a/init_boot_a/vendor_boot_a/odm 等）时考虑**，且必须先做 G0 canonical 裁决；`fastboot -w` 只能在**明确确认当前 LUN0 是 18 项表**时作为可选，且它仍会 erase metadata（a 槽首启再评估）。
5. **C4 永久禁止**；**C5 单独作为用户裁决项**（与「保留 Linux b 槽双系统」目标相悖，且需先解决当前 Linux 根备份/重建）。

### 2.3 每个候选的“写入口”取舍（按 `AGENTS.md` fastboot 优先）

- C0：唯一写 = `qbootctl -s a`（Linux 侧，12-15 r110 已用过、未砖；**禁用 `fastboot --set-active=a`**）。`qbootctl -s a` 的精确写面（只改 attribute 字节还是也动别处）`[未证实]`（`reports/android-clean-boot-route-20261219.md` §9 #6），所以写前/写后必须比 LUN4 full snapshot + 只读核 type GUID 不变。
- C1：块级 5 段没有 fastboot 等价写；现有实测入口 = `out/android-aslot-invest-20261218/06-ei-odp-capex.sh`（EDL `qdl write` 5 段）。若严格按 fastboot 优先，可选替代 = `fastboot flash super <整件>`（需在主机先拼「原厂 super + E-I 5 段」15.6 GiB 整件；写面从 6.5 MB 变 15.6 GiB，且整件 sha 必须自证）。**两者取舍留给父/用户批准门**（本报告不代决）。
- C2：`fastboot flash super <原厂 15.6 GiB 整件>`（快、免 EDL）或 EDL 分片写；写后必须读回 `super` head/tail/关键块 + `qdl sha256`/`fastboot` 不可读则走设备侧只读 SSH 验证（但 a 槽 Android 无 SSH；Linux 下可 `dd`）。
- C3：`scripts/t2-stock-lun45.sh` 已接线护栏 XML+写后 guard，但当前 canonical = Denial 16 项 ⇒ 先 G0 裁决，不能直接跑。

---

## 3. 上机实证门序（全部门放最后；本轮只写方案不执行）

> **硬顺序**：G0 → G1 → G2 → G3 → G4 → G5 → G6 → G7。**G0/G1 是纯主机/只读，未过不许进 G2 之后的任何写**。每步的判据不成立 = 当场停，不进入下一步、不交接、不“下一轮再补”。

### 3.1 G0 主机前置门（零设备）

| # | 条件 | 命令（主机，只读） | 判据 | 不满足 |
|---|---|---|---|---|
| G0-1 | 工作区/边界 | `git status --porcelain`；`git diff --cached --name-only` | 记下 dirty 清单；本轮不动 peer 文件；不 commit | 有意外改动 → 停 |
| G0-2 | **GPT canonical 裁决** | 读 `DEVICE/gpt-denial-limbus64/SHA256SUMS` vs 当前设备表（G1 读回）；比对 `backup/android-restore-20261218/gpt/gpt0-primary.bin[4096:]` sha `5dabc07f…` | 二选一已由用户/父会话书面裁定：**A = 当前 18 项双轨表登记为新 canonical 并同步 4 个护栏入口**；**B = 写回 Denial 16 项 canonical（= C5，另行批准）** | 未裁决 → **停**，不执行任何带护栏的脚本，不写 LUN0/LUN4/KSU |
| G0-3 | 写件 sha 复核 | `sha256sum out/android-aslot-invest-20261218/e-i/gsi_odp.capex out/android-aslot-invest-20261218/e-i/{pre,rb}/*.bin`；`sha256sum backup/official-rom-15.10.259/super_*.img(.zst)` 对 `COMPRESS-MANIFEST.tsv`；`sha256sum out/android-root-20261119/*` 对 `SHA256SUMS`；`sha256sum backup/android-aslot-invest-20261218/pre/*` | 全部与仓内清单逐字一致（`gsi_odp.capex=b3dfad96…`；rb/pre 见 §1.3；`lun4-main.bin=e896ade2…`；`lun4-backup.bin=75aeb89e…`） | 任一不符 → 停，不替换、不“大概能用” |
| G0-4 | 备份充分性（`E-BACKUP-SUFFICIENCY` 人工版） | `df -h /` ≥ 待备份总量；确认 `backup/android-restore-20261218/gpt/`（18 项吗？该目录是 12-18 18 项 pre 备份）、`backup/android-aslot-invest-20261218/pre/`、`out/android-aslot-invest-20261218/e-i/{pre,rb}/` 在位 | 173G 可用足够 C1/C2 的备份（≥ 22 GiB 若整 super 备份 + 2 GiB 日志）；若选 C3/C5 需另算且必须有当前根 tar/重建路径 | 空间不足/备份缺 → 停，上报 |
| G0-5 | E 门状态知晓 | `grep -rn "e_gpt_coverage\|e_backup_sufficiency\|e_rc_propagation\|e_post_state\|e_highrisk_registry" scripts/ .githooks/` | 预期 0 命中（plan-only）；本轮以 §3 人工清单替代，明确无机械拦截 | 若仍 0 命中 ≠ 阻断，但报告中须标注“人工执行” |
| G0-6 | 现有设备锁/在机 | `scripts/device-lock.sh --status`；`scripts/device-ctl who` | `free`；设备在线 Linux（本报告本轮未跑；留给执行轮只读） | 锁被占/设备不在 → 停 |

### 3.2 G1 设备只读基线门（只读 SSH，零写；**第一发不许是写**）

命令形状（沿用 `reports/android-clean-boot-route-20261219.md` §10，外包 `timeout -k 5`，禁 `| tee` 裸管道）：

```sh
export SN=HA2EXB0E
timeout 12 ssh -o ConnectTimeout=6 root@192.168.7.1 'uname -r; cat /etc/debian_version; df -h / | tail -1; systemctl --failed --no-legend | wc -l; systemctl is-active graphical.target; qbootctl -a'
timeout 12 ssh root@192.168.7.1 'dd if=/dev/sda bs=4096 skip=1 count=5 2>/dev/null | sha256sum; dd if=/dev/sde bs=4096 skip=1 count=5 2>/dev/null | sha256sum'
timeout 60 ssh root@192.168.7.1 'for p in boot_a boot_b vbmeta_a vbmeta_system_a init_boot_a vendor_boot_a metadata rawdump; do printf "%s " $p; sha256sum /dev/disk/by-partlabel/$p | cut -d" " -f1; done; dd if=/dev/disk/by-partlabel/super bs=512k count=1 2>/dev/null | sha256sum; dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum; dd if=/dev/disk/by-partlabel/userdata bs=4096 count=2 2>/dev/null | sha256sum'
# E-I 5 段现盘 vs e-i/rb vs e-i/pre（只读）
timeout 60 ssh root@192.168.7.1 'dd if=/dev/sda bs=4096 skip=344850 count=1576 2>/dev/null | sha256sum; dd if=/dev/sda bs=4096 skip=303496 count=2 2>/dev/null | sha256sum; dd if=/dev/sda bs=4096 skip=3219848 count=1 2>/dev/null | sha256sum; dd if=/dev/sda bs=4096 skip=3243699 count=8 2>/dev/null | sha256sum'
# debug 5 块现盘（只读）
timeout 30 ssh root@192.168.7.1 'for l in 490538 490539 3351335 3351337 3422683; do printf "%s " $l; dd if=/dev/sda bs=4096 skip=$l count=1 2>/dev/null | sha256sum | cut -c1-16; done'
```

判据（全部与 §1 基线一致才算 G1 PASS）：
- `uname -r` = vk212；`qbootctl -a` = `_b`；`/dev/sda17` 根在。
- LUN0 hdr+entries sha = `5dabc07f…a48a8d`（18 项）或若已被改 = 记录现 sha + 停手对账；LUN4 hdr+entries sha = `3ba79137…972d4f`。
- `boot_a=b428a31d…`、`boot_b=d7265948…`、`vbmeta_a=419e01ac…`、`vbmeta_system_a=910e013b…`、`init_boot_a=e8206b81…`、`vendor_boot_a=326d5c32…`、`metadata=0aa4d38c…`、`rawdump=2d2fbe8e…`、`super head512k=12c35980…`、`misc=ad7facb2…`、`userdata head8k=9f1dcbc3…`。
- E-I 5 段：逐段与 `e-i/rb`（`374801a5…`/`32dc5f0f…`/`274f6e52…`/`6e85c892…`/`3f2c5f87…`）比对；**若 = rb ⇒ 现盘已是好 capex 态（C0 不重写）**；若 = pre ⇒ 走 C1；若两者都不是 ⇒ 停手对账。
- debug 5 块：逐块与 `out/android-aslot-invest-20261218/debug-patch/blocks/b_*.bin` 比对（前 16 位见仓内件）；在/不在都要记录，决定观测通道假设。
- `systemctl --failed`=0；`graphical.target`=active；`elden-sensorspd` disabled/inactive（不得在窗口内启，会整机重启）。

停手阈值（G1）：任一 sha/槽/健康值不符 → **停，不进入 G2**；先对账（把读数与 12-19 基线并列，判断是否有人动过）。

### 3.3 G2 用户裁决门（人）

必须由用户明确批准/确认的项（不在 G2 前做任何写）：
1. 选哪条候选（推荐 C0 先行；若 G1 现盘 = rb 且 C0 失败 > 2 发，是否允许 C1/C2）。
2. 是否批准一次**物理看屏窗口**（a 槽尝试期 SSH/NCM 必断；`lsusb` a 槽可能零枚举；需要用户在场看屏 + 必要时按键）。
3. **电池/供电**：确认电量充足并接电源（避免窗口内断电）。
4. 若走到 C3/C5：另需批准 LUN0 GPT/全量线刷类高危动作（本轮不预设批准）。
5. 若走到 KSU 刷写/ Limbus R8：按 §4 单独批准（含 `android-ksu-flash.sh` §2b 护栏的处置）。

### 3.4 G3 写前备份与覆盖判据（仅当 G2 批准 C1/C2/C3 后）

| 项 | 命令/动作（执行轮） | 判据 |
|---|---|---|
| 备份 | C1：确认 `e-i/pre` 5 段 + `backup/android-aslot-invest-20261218/pre/` + LUN0/LUN4 GPT 双表落盘；C2：先备份当前 super（至少 5 段 + debug 5 块，建议完整 22 GiB 到 `out/…/pre/`）+ GPT 双表 + misc；`sha256sum` 写 `SHA256SUMS` | 文件在位、sha 落盘、容量足（G0-4） |
| 覆盖预测（人工 E-GPT-COVERAGE） | 列出目标写 LBA 区间 vs 设备现有分区表，证明写区间**只落在允许分区**（C1：super 内 5 段；C2：super 整分区；C3：canonical 允许区） | 任何写区间触及 `linux17`（73277435..123871226）或 allowlist 外 → **拒执行** |
| rc 传播 | 所有命令 `set -o pipefail` 或捕获 `PIPESTATUS[0]`；**禁止 `bash … \| tee` 裸管道** | 日志里 rc 与脚本自判一致；不一致按失败 |
| 设备串行 | `scripts/device-lock.sh -w <预算> bash -c '…'` + 外部 `timeout -k` | 锁持有至收尾 |

### 3.5 G4 写面实施（仅 C1/C2/C3；每轮只做最小一发）

- **C1（若 G1 现盘 ≠ rb）**：优先复核 `out/android-aslot-invest-20261218/06-ei-odp-capex.sh` 的写前备份/读回判据后按批准入口执行；写后读回 5 段 sha = rb + `EI_PATCH_READBACK_OK`；`misc` 保持 `ad7facb2…`。若改用 `fastboot flash super` 整件，则先造整件并核整件 sha，写后读回 super 内 5 段 + 关键块。
  - 停手：任一读回 sha ≠ 预期 → 停，不 reset、不起机；先回滚 pre 5 段。
- **C2**：`fastboot flash super <原厂 super 整件>` → 读回核对 `super head512k = 12c35980…` + debug 5 块 ≠ 补丁（恢复原厂值）；然后只执行 C1（叠 5 段好 capex）→ 读回 5 段 = rb。
  - 停手：写后 `super` head/5 段不符 → 停；`fastboot` 报 critical partition 失败 → 不停刷，查 `getvar unlocked`。
- **C3**：本轮不建议作为 ZUXOS 首选；若用户选它，先完成 G0-2 canonical 裁决 + `t2-stock-lun45.sh` 写前六 LUN dump + guarded XML 逐条 LBA 核 + 写后 guard；**永不**使用原厂 `patch0.xml`/未剥 GPT 的 rawprogram；失败 rc 必须外传；写完仍要叠 C1 才能谈桌面。

### 3.6 G5 a 槽单发与观测窗口（核心实证；本轮不执行）

| 步 | 动作（命令/形状） | 判据（成功） | 失败特征 / 停手阈值 |
|---|---|---|---|
| G5-1 | 写前基线保存：`qbootctl -a`、`slot-attr.py show`、`misc` head4k、`rawdump` sha、LUN4 hdr+entries sha `3ba79137…` | 全 = §1 基线 | 任一不符 → 停 |
| G5-2 | **激活 a 槽**：`ssh root@192.168.7.1 'qbootctl -s a'`（**首选；禁用 `fastboot --set-active=a`**）→ 读回 `qbootctl -a` = `_a`；读 LUN4 表确认 **type GUID 未变**、只有 `boot_a` active 位变 | `qbootctl -a`=`_a`；boot_a byte6 active 位 &0x04 置 1；type GUID 不变；`misc` 仍全 0 | `qbootctl -a` 仍 `_b` → 停（**不改用 `--set-active`**）；见 `ValidateSlotGuids` 或 active 位/GUID 不一致 → 停，按 G6 砖态回滚（EDL 写回 LUN4 pre 双表） |
| G5-3 | 触发启动：`ssh … 'sync; systemd reboot'` 或 `reboot`（`scripts/to-bootloader.sh` 仅用于 fastboot 路径，不是本步必需） | 设备开始重启；宿主 USB-NCM 消失属预期 | 未重启 → 停 |
| G5-4 | **观测窗 ≤600 s**（主机循环，每 4–12 s）：`adb devices`、`lsusb \| grep -cE '18d1\|05c6\|17ef'`；出现 `HA2EXB0E device` 后：`adb -s HA2EXB0E shell getprop sys.boot_completed`、`init.svc.zygote`、`getprop ro.boot.slot_suffix`、`ps -A \| grep -c system_server`、`logcat -d -b all > logcat.txt`；抓 `rawdump` sha | **成功 = `sys.boot_completed=1` ∧ `system_server` 在 ∧ `slot_suffix=_a`**（+32 s 出 adb 的前提是 debug 补丁在；若 C2 去 debug 补丁则 adb 期待值改为“用户屏上过向导/开 adb 后才有”，以 `受用户目视的 ZUXOS 桌面` 为过渡判据） | 600 s 内既无 adb 也无 USB 枚举 → 判**黑盒失败**，不追加任何写；`lsusb` 见 `18d1:d00d`（fastboot）→ 停手上报；logcat 再出现 `NoClassDefFoundError` / `System zygote died` / `Hash device is too small` / `Failed to read root inode` → 记录后停（说明该根因未消或还有别因）；任何 **重试写盘** 都不允许在同窗口内做 |
| G5-5 | 观测窗内必须当场落盘（R6 模式防复发）：`out/zuxos-deploy-<date>/observe.log`、`adb-logcat.txt`、`getprop.txt`、`ps.txt`、`rawdump-<newsha>.bin`（若 sha 变）、屏幕/用户目视记录 | 文件在位 + sha | 未当场落盘 → 不得进入下一步（证据窗口会丢，11-21 教训） |
| G5-6 | 单发原则 | 同窗口只发一次 a 槽尝试；失败只读取证 | 2 次失败后停止，转人工分析，不连刷 |

### 3.7 G6 回 Linux 与还原（必做，不论成功失败）

1. **失败自动回落**：等待 ABL 消费 `boot_a` retry 后回落 `_b`（r110 实测 ~60–69 s；r128 9 连崩后回落）→ 等 SSH 回（≤300 s）；若 >300 s 未回 → 用户物理动作（见下）。
2. **成功（Android 可操作）后回 Linux**：
   - 先只读查 Android 侧是否有 `qbootctl`（`adb shell 'command -v qbootctl'`，`[未证实]`）；若有，`adb shell su -c 'qbootctl -s b'` 或等效（是否可用须现场证，不能预设）。
   - 否则 `adb reboot bootloader` → 确认 `fastboot devices` 见 `HA2EXB0E` → **只做一次** `fastboot --set-active=b`（历史两次砖来自重复/中断；写完立即读回核 GUID/active）；或走已经实测成功的 EDL 写回 LUN4 pre 双表（`out/android-aslot-invest-20261218/07b-reset-gpt.sh` 形态：`linux-gpt-apply.sh --lun 4` 写主/备 `e896ade2…`/`75aeb89e…` + `misc` 全 0）。
   - 禁：连续调 `--set-active`；`fastboot getvar all | head`；`fastboot -w`。
3. **回 Linux 后判据（全部相等才算还原干净）**：
   - `uname -r` = vk212；`qbootctl -a` = `_b`；`/proc/cmdline` 含 `androidboot.slot_suffix=_b`；`systemctl --failed`=0；桌面进程仍在。
   - LUN4 hdr+entries sha = `3ba79137…972d4f`（或按写后 pre 记录值）；`boot_a` `byte6=0x22`、`boot_b` `byte6=0x77`；`misc` head4k=`ad7facb2…`；LUN0 hdr+entries sha 仍 `5dabc07f…`（若本轮未写 LUN0）。
   - 若本轮 C1/C2 写了 super：复核 super 5 段/head 与预期一致，并记入 `out/zuxos-deploy-<YYYYMMDD-HHMMSS>/post/`（或本轮运行目录）。
4. **砖态回滚**（见 `ValidateSlotGuids` / 掉 fastboot）：EDL + `linux-gpt-apply.sh --lun 4 --gpt pre/lun4-primary.bin --backup pre/lun4-backup.bin --apply`（注意 `--gpt` 需 24576 B 切片，整 139264 B 件会 rc=2，`reports/android-clean-boot-route-20261219.md` §5.3）；`qdl reset` 若 `Command aborted` 致 USB 消失 → 停，请用户物理进 fastboot。
5. 若刷过 KSU 套件，回 Linux 后不要求立即 revert（b 槽不受影响）；但记录 a 槽 `vbmeta_a`/`init_boot_a` 现值与回退命令（`scripts/android-ksu-flash.sh --revert`）。

### 3.8 G7 收尾

- 证据目录：`out/zuxos-deploy-<YYYYMMDD-HHMMSS>/`（pre/post GPT、pre/post 分区 sha、observe.log、logcat、rawdump、用户屏记）+ 拷 `reports/artifacts/zuxos-deploy-<YYYYMMDD>/`。
- 试次记录：`scripts/trial.sh record`（若本轮为正式上机）；报告新写 `reports/zuxos-deploy-<date>.md`；不把结果写进本文件（本文件是计划）。
- `scripts/check-doctor.sh` FAIL=0；工作区 clean 口径按 `.pi/AGENT-OPS.md` §5；不改 SSOT 由收口轮做（本文件不代改 `INDEX/TASKS/DEVICE`）。
- 下一次 Limbus 相关：按 §4 接口把证据路径交接。

### 3.9 失败停手阈值汇总（一眼可查）

| 触发 | 处置 |
|---|---|
| G0-2 canonical 未裁决 / G0-3 任一 sha 不符 / G0-4 备份不足 | 停（不进入 G1 后的写） |
| G1 任一基线 sha / 槽 / failed / 服务状态不符 | 停手对账，不写 |
| 任何写区间触及 `linux17` 或 allowlist 外分区 | **拒执行**（覆盖预测 fail-closed 人工版） |
| `qdl reset` 返回 `Command aborted` 或 USB 消失/无枚举 | 停；请用户长按电源 10–15 s → 进 fastboot/Linux；不追写 |
| 任何 rc 被管道吞 / 调用返回空 / 脚本自判“不得判成功” | 按失败处理，禁下一步 |
| G5-4 观测 600 s 无 adb 无 USB | 判失败，不追加写；记录后回 G6 |
| logcat 复现 `NoClassDefFoundError` / `System zygote died` | 记录后停；E-I 不足，回主机分析，不循环重写 |
| `ValidateSlotGuids` 串 / `qbootctl -a` 与 active 位不一致 / type GUID 变 | 停；立即 G6 砖态回滚（EDL 写 LUN4 pre 双表） |
| 写后读回 sha 逐字节不一致 | 停（不 reset、不起机、不交接）；先回滚 pre |
| 同一动作 2 次失败 | 停，上报父/用户 |
| 传感器 unit 被启 / 整机意外重启 | 停；确认安全态（disabled/inactive）再谈 |

### 3.10 必须由用户做的物理动作清单（agent 不能代做）

1. **G2 裁决**：批准走哪条候选、批准窗口期断线（SSH/NCM 必断）、批准写 LUN4 槽位位（C0）或 super（C1/C2）/LUN0（C3/C5）。
2. **屏前在场**：a 槽起机后区分「ZUXOS 动画卡住 / 开机向导 / 桌面 / 黑屏 / fastboot 图标」（12-18 多次只有目视能判；见 `reports/android-aslot-rawdump-rootcause-20261218.md` §4/§5）。
3. **物理复位**：若 G5/G6 失联 → 长按电源 10–15 s 断电，等 3 s，按电源键开机（期望 ~25 s USB-NCM 枚举）；若仍无 → 长按电源 10 s → **音量下 + 电源** 进 fastboot（`fastboot devices` 见 `HA2EXB0E`）。
4. **recovery 双清（仅当需要）**：若最终判定需要清 `/data`，用户在 recovery 菜单执行 `Wipe data/factory reset`（作用域经 `recovery.fstab` 实证仅 `metadata` + `userdata`；但**前提是当前 18 项 GPT 且未换 GPT**，否之父另核）。注意 recovery adbd 不可用，不能由 agent 脚本完成。
5. **仅作 C2 的条件说明**：撤掉 debug 补丁且确需 adb 时，可能需要用户在屏上开启 USB 调试。过向导只是当时设想的操作前提，不是独立测试，见[验收边界与误派追溯](zuxos-boot-scope-decision-20261231.md)。
6. **KSU 授权点屏**（§4，R1/R2 阶段）：若 KSU Manager 要求屏上授权 root，需用户点确认。
7. **供电/电量**：确认充电器接入、电量充足，不在 0% 附近尝试 a 槽。

---

## 4. 与 armlinux-gaming 仓 Limbus root 捕获的接口

### 4.1 两仓边界与资产

| 侧 | 资产 | 证据 |
|---|---|---|
| armlinux-gaming 仓（`~/projects/armlinux-gaming`） | Limbus/AppSealing 研究 + 捕获套件：`scripts/limbus-rootcap/{device-ftrace-rootcap.sh,device-mem-dump.sh,host-r1-readonly.sh,host-parse-trace.py,host-diff-props.py,host-scan-memory-strings.py,run-selftests.sh,fixtures/}`；设备包 `patches-userland/limbus-rootcap-20261215/`、`limbus-rootcap-r121-20261217/`、`limbus-rootcap-r127-20261217/`；报告 `reports/limbus-rootcap-{plan-20261215,kit-20261215,host-r121-20261217,baseline-r127-20261217}.md`；历史报告/证据 `reports/limbus-*`、`reports/artifacts/limbus-*` | `scripts/limbus-rootcap/README.md`；`MIGRATED.md:13`；`TRAJECTORY.md:63-66,131` |
| y700-elden 仓（本仓） | 设备启动链/分区/root 目标物料与执行单：`out/android-root-20261119/`（KSU 套件）、`scripts/android-ksu-flash.sh`、`scripts/slot-attr.py`、`scripts/device-lock.sh`、`scripts/to-bootloader.sh`、`out/limbus-rootcap-r121-20261217/RUNBOOK.md` 与 `runblocks/r{0-deploy,1,2,3,4}.sh`、`out/limbus-rootcap-r127-20261217/`（U3/U4/U5 采样块与分类器）、`reports/limbus-rootcap-*`、`reports/artifacts/limbus-r121-host-20261217/`、`out/limbus-rootcap*/run-*/` | `out/limbus-rootcap-r121-20261217/RUNBOOK.md:1-16,41-65`；`out/limbus-rootcap-r121-20261217/runblocks/`；`reports/limbus-rootcap-plan-20261215.md` §1/§4 |

> 目标固定为「本机 TB322FC 的 a 槽 stock 259 + `out/android-root-20261119` KSU 套件」（设备等价，不按 SN/物理机区分；禁写 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`；`reports/limbus-rootcap-plan-20261215.md` §0/§1；`out/limbus-rootcap-r121-20261217/RUNBOOK.md:11-12`）。

### 4.2 何时切安卓槽（接口时序 / 当前未满足项）

**前置必须全部成立后才谈“切安卓槽”**：

1. **ZUXOS a 槽能进桌面**（本报告 C0/C1/C2 实证得到 `sys.boot_completed=1`；当前**未满足**）。
2. **GPT canonical 已裁决**：KSU 套件用 `scripts/android-ksu-flash.sh --apply` 刷 `vbmeta_a` + `init_boot_a` 时，§2b 会查 `partition-size:denial=0x60873FB000` / `userdata=0x1000000000`；当前 18 项盘必 FAIL → `exit 3`（`scripts/android-ksu-flash.sh:122-143`）。须先完成 §3 G0-2（改护栏期望为新 canonical，或用户裁写回 Denial）——**不得无批准绕过护栏**。
3. **KSU 套件刷入并首启成功**：`out/android-root-20261119` 8/8 sha 过、`avbtool info_image` Flags=1/testkey `2597c218`；写前备份 `--backup-only`；刷 `vbmeta_a_root.img` + `init_boot_ksu.img`；判据 `ro.boot.veritymode=disabled`、`verifiedbootstate=orange`、`slot_suffix=_a`、KSU Manager Working/`su -c id`=uid 0（`scripts/android-ksu-flash.sh` §4-§6；`reports/limbus-rootcap-plan-20261215.md` §4 R8）。
4. **Limbus APK / 干净基线就绪**：C2 去掉 debug 补丁的干净 ZUXOS 是 R2/B0 想要的 stock 基线；若沿用 C0 的 debug 补丁态，须在报告里标注“基线含 20 KiB 调试补丁，非原厂态”，并由父/用户决定是否接受。
5. **用户批准**：切槽窗口（Linux SSH 断）+ 物理在场（KSU 授权点屏/看屏）；`scripts/device-lock.sh --status` = free。
6. **R0 身份闸**：`reports/limbus-rootcap-host-r121-20261217.md` §0 #6 / `RUNBOOK.md` §0：R0–R4 可直跑；R5a–R5f/R6 需父/用户裁定；R7/R8 属切槽/刷写，不在 R1–R4 执行单内；执行前门 = `model=TB322FC` ∧ `ro.boot.slot_suffix=_a`（`RUNBOOK.md:75`）。

**切槽动作**（与 §3 G5-2 同一口径）：Linux 侧 `ssh root@192.168.7.1 'qbootctl -s a'`（首选）→ 读回 `qbootctl -a=_a` + LUN4 type GUID 未变 + `misc` 全 0 → 重启进入 a 槽。**禁用 `fastboot --set-active`**（重复/中断 → 半完成态砖，2 次实锤）。若 KSU 刷写后才切槽：`android-ksu-flash.sh` 要求 `current-slot: a`（`scripts/android-ksu-flash.sh:115-117`），故需先切到 a（或按脚本说明在 fastboot 下手动按 `_a` 刷，但**不要**不带后缀刷）。

### 4.3 如何回 Linux（与 §3 G6 共用同一判据）

| 场景 | 回 Linux 路径 | 判据 |
|---|---|---|
| a 槽启动失败（未开 adb / 卡动画 / 崩） | 等 ABL 消费 `boot_a` retry 自动回落 `_b`（r110 ~60–69 s；r128 9 连崩后回落） | SSH 回（≤300 s）：`uname -r`=vk212；`qbootctl -a=_b`；`slot_suffix=_b`；`systemctl --failed`=0 |
| a 槽成功（ZUXOS 桌面+KSU/root） | 先查 Android 是否有 `qbootctl`（`[未证实]`）；若无：`adb reboot bootloader` → 单次 `fastboot --set-active=b`（只此一次、写完核 GUID）→ 或 EDL 写回 LUN4 pre 双表（`07b-reset-gpt.sh` 形态，已实测 25 s 回 Linux `_b`） | 同上 + LUN4 hdr+entries sha 回 `3ba79137…`（或 pre）；`misc` 全 0 |
| 出了砖态（`ValidateSlotGuids` / 掉 fastboot） | EDL：`linux-gpt-apply.sh --lun 4 --gpt pre/lun4-primary.bin --backup pre/lun4-backup.bin --apply`（`--gpt` 需 24576 B 切片） | 读回主/备逐字节 = pre；`qbootctl -a=_b`；Linux 起；`rawdump` 按需另取 |
| `qdl reset` 返回 `Command aborted` / USB 消失（12-19 #949 同形） | **停**，不重试；用户长按电源 10–15 s 断电 → 进 fastboot/Linux | 设备重新枚举 |

- 回 Linux 时**不要求**回滚 KSU 套件（b 槽 `boot_b`/`linux17` 全程未动）；若要恢复 ZUXOS 未 root 态，在 fastboot 用 `scripts/android-ksu-flash.sh --revert`（原厂 `init_boot_a` + `vbmeta_a` Flags=0）或 `--revert-preksu`（回到 11-18 flags1 自签态），写前先 `--backup-only`。
- 注意：KSU 套件 `vbmeta_a` 是 Flags=1 + AOSP testkey `2597c218`（`reports/limbus-rootcap-plan-20261215.md` §1）；若之后还要跑 ZUXOS 验证，回退到 pre 态（`vbmeta_a=419e01ac…` flags1）后应回 G1 基线复核。

### 4.4 证据落盘位置（两仓接口）

| 产物 | 落盘位置 | 出处 |
|---|---|---|
| Limbus R0–R4 运行产物（每次运行 `run-<UTC时间戳>`） | 设备侧/主机运行目录：`out/limbus-rootcap-r121-20261217/run-<ts>/{r0,r1,r2,r3,r4}/…`（`identity.log`、`selftest-summary.txt`、`r2/r2-survival.txt`、`r2/kill-count.txt`、`r2/logcat-appsealing.txt`、`r2/sealing-post/sealing_reports/`、`r3/…` trace、`r4/…` dump/regions/`TracerPid`/`dump-plan.txt`、`cleanup.log` 带 `TRACE_CLEANED`） | `out/limbus-rootcap-r121-20261217/RUNBOOK.md:50,65,103-233,261-265` |
| 上述产物归档副本 | `reports/artifacts/limbus-r121-host-20261217/run-*/`（RUNBOOK 约定：收尾把原件拷过去） | `RUNBOOK.md:65`；本仓已有 `reports/artifacts/limbus-r121-host-20261217/` |
| r127 基线/U3/U4/U5 采样与分类 | `out/limbus-rootcap-r127-20261217/`（`u345-sample-blocks.sh`、`u345-baseline-matrix.tsv`、`stock-259-baseline-facts.tsv`、`logs/`）；分类器 `patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py`；报告 `reports/limbus-rootcap-baseline-r127-20261217.md` | `reports/limbus-rootcap-baseline-r127-20261217.md` §0/§1；`out/limbus-rootcap-r127-20261217/` |
| 主机侧套件/文档（跨仓真源） | armlinux-gaming 仓：`scripts/limbus-rootcap/`、`patches-userland/limbus-rootcap-*`、`reports/limbus-rootcap-*`、`reports/artifacts/limbus-*` | `MIGRATED.md:13`；`TRAJECTORY.md:63-66,131` |
| ZUXOS 部署侧证据（本报告新约定，供交接） | `out/zuxos-deploy-<YYYYMMDD-HHMMSS>/{pre,post}/…` + `reports/artifacts/zuxos-deploy-<YYYYMMDD>/`；含 pre/post GPT 双表 sha、各分区 sha、observe.log、logcat、rawdump 新 sha、用户屏记 | 本报告 §3.8（新约定；未执行） |
| 完整 `.hkr` / `.sealing_reports` | 设备侧 `/data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports/` 只读拷出到运行目录 `sealing-post/`；**不写/不删**该目录（app 自身 inotify watch） | `scripts/limbus-rootcap/README.md` §安全边界；`reports/limbus-rootcap-plan-20261215.md` §2 M7 |

### 4.5 接口红线（两仓共同）

- 不刷写/不切槽/不重启由 limbic 套件脚本自身发起（脚本只读/只 trace）；切槽与 KSU 刷写属本仓 §3/§4.2 批准门。
- `droidloom` cell 无 su，**不可作 root 捕获环境**（只作最终修补目标）；唯一 root 目标 = 本机 a 槽 stock 259 + KSU 套件（`reports/limbus-rootcap-plan-20261215.md` §0/§1）。
- 禁写 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`；`host-r1-readonly.sh` 自动排除并在无目标时 `BLOCKED` 退出 3。
- 不用 ptrace/gcore、不写 `.sealing_reports`、`setenforce` 不自行改；遇 SELinux 阻挡 → 停并回报父会话（`RUNBOOK.md:20-30,307`）。
- 外发/上游更新不走本线；本报告零外发。

---

## 5. 本轮主机只读核验命令与来源

### 5.1 本轮实跑（全部主机、只读）

```bash
cd /home/xuqianhui/y700-elden
git rev-parse --short HEAD            # c43099d20a
git status --porcelain | wc -l        # 63（peer 脏文件原样未动）
git diff --cached --name-only | wc -l # 0
sha256sum DEVICE/gpt-denial-limbus64/*
python3 - <<'EOF'  # 解析 backup/android-restore-20261218/gpt/gpt0-primary.bin 与 DEVICE/gpt-denial-limbus64/gpt0_main0.bin，确认 18 项 vs 16 项
# 详见 §1.2：gpt0-primary[4096:24576] sha = 5dabc07f…（= 12-19 设备 LUN0 hdr+entries 读数）
EOF
sha256sum out/android-aslot-invest-20261218/e-i/gsi_odp.capex out/android-aslot-invest-20261218/e-i/{pre,rb}/*.bin
sha256sum backup/android-aslot-invest-20261218/pre/{lun4-primary.bin,lun4-backup.bin,vbmeta_a.bin,metadata-pre.img,misc-head4k.bin}
sha256sum backup/official-rom-15.10.259/super_*.img   # 仅列存在的散件；zst 见 COMPRESS-MANIFEST.tsv
df -h / ; du -sh out/android-aslot-invest-20261218 backup/official-rom-15.10.259 backup/android-aslot-invest-20261218
cat out/android-aslot-invest-20261218/e-i/README.md out/android-aslot-invest-20261218/e-i/post/observe.log
rg -n "gpt-denial|CANON_DIR|partition-size:denial|exit 3" scripts/elden-gpt-guard.py scripts/make-stock-guarded-xml.py scripts/android-ksu-flash.sh scripts/t2-stock-lun45.sh
```

### 5.2 文档来源（指针）

- 安卓线历史/门禁：`reports/android-line-history-retrospective-20261219.md`（§2.1 T4–T8、§3 R1–R8）、`reports/android-line-history-followup-20261220.md`（§2 五门 0 接线、§4 #4 GPT 未重读/新根来源未证实）、`reports/android-linux-destroyed-20261218.md`（§0–§6）、`reports/linux-rebuild-plan-20261218.md`。
- a 槽定因/实验：`reports/android-aslot-rawdump-rootcause-20261218.md`（§0、§2–§7）、`reports/android-aslot-root-r121-20261217.md:129`、`reports/android-aslot-ea-r128-20261217.md`、`reports/android-boot-recovery-r127-20261217.md`、`reports/android-a-slot-r110-20261215.md`、`archive/20261219-reports-old/android-boot-audit-20261122.md`。
- 现态/路线：`reports/android-clean-boot-route-20261219.md`（§0、§1.1–1.2、§2.2–2.3、§3、§5、§6、§9）、`reports/progress-consolidated-20261220.md`（§0/§1）、`DEVICE/README.md` §1.1/§2.2、`TASKS/HUMAN.md:92`（H57）、`TASKS/GAPS.md` Q5/风险登记（`:48`、`:113-114`）。
- 布局/护栏：`archive/20261219-denial-line/denial-layout-20261218.md`（§0–§5）、`archive/20261219-denial-line/denial-line-elden-plan-20261218.md:15-17`、`scripts/elden-gpt-guard.py`、`scripts/make-stock-guarded-xml.py`、`scripts/android-ksu-flash.sh`、`scripts/t2-stock-lun45.sh`。
- Limbus：`reports/limbus-rootcap-plan-20261215.md`、`reports/limbus-rootcap-host-r121-20261217.md`、`reports/limbus-rootcap-baseline-r127-20261217.md`、`out/limbus-rootcap-r121-20261217/RUNBOOK.md`、`~/projects/armlinux-gaming/limbus/scripts/limbus-rootcap/README.md`、`MIGRATED.md:13`、`TRAJECTORY.md:63-66,131`。
- 事故/规则：`reports/incident-20261219-mobian-rootfs-mistake.md`（#948/#949/#950）、`reports/device-state-check-restore-20261219.md` §5、`reports/device-capability-restore-20261219.md` §2–§4、`AGENTS.md`、`.pi/AGENT-OPS.md` §2/§5。

### 5.3 本报告未做 / 未证实

- 本轮**未对设备执行任何命令**（含只读 ssh / adb / fastboot），§1 的“现态”均来自 12-19 21:4x / 12-20 12:2x 已有报告与本轮主机本地文件实算；12-20 后设备是否又变更 `[未证实]`，由执行轮 G1 复核。
- **12-18 20:45（Denial 16 项）→ 12-19 19:09（18 项双轨 + forky/sid 根）的恢复过程**在仓内无报告，成因 `[未证实]`（`reports/android-line-history-followup-20261220.md` §4 #4；`reports/android-clean-boot-route-20261219.md` §2.3）。
- **super 现盘 capex = e-i/rb 与 12-18 §7 的复位叙述矛盾**，成因 `[未证实]`；E-I 那次 a 槽启动结果 `[未证实]`（+14 s 中断）。
- **“换完好 capex 就能进桌面”** `[未证实]`；E-F 修好 metadata/verity 后、E-I 只测到 +14 s；`sys.boot_completed=1` 在 a 槽从未取得。
- **`metadata` 现值 `0aa4d38c…` 的来源** `[未证实]`；**当前 forky/sid 新根是否有完整备份/可重建路径** `[未证实]`。
- **`qbootctl -s a` 的精确写面**（是否只改 attribute 字节）`[未证实]`；**Android 侧是否存在 `qbootctl`** `[未证实]`。
- **KSU 护栏（§2b）在新 canonical 下的改写方案**未定，属需用户/父裁的接口决策；本报告不代改脚本。

---

## 6. 本报告在路线 6 的位置

- 本文 = 路线 6「原厂安卓分区 ZUXOS 系统部署方案考察」的**主机侧调研 + 上机实证计划**（只写方案，不上机）。
- 直接可用的下一步（下一轮、先只读）：把 §3 G0/G1 当执行单，先做 **G0-2（GPT canonical 裁决）** 与 **G1（12-19 基线复核 + E-I 5 段/debug 5 块只读比对）**；**G1 确认现盘 = e-i/rb 后，只差 G2 用户裁决即可做 C0 零新写单发实证**。
- 若本轮之后有人要改 `TASKS/`、`DEVICE/`、`INDEX.md`、`TASKS/README.md` §7 或进 taskboard：按项目 SSOT 收尾流程另轮做，本文件不改它们。
