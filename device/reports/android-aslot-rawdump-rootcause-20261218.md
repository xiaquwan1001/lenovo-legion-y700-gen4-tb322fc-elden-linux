# 安卓 a 槽崩溃真因：rawdump 内含完整 Android 内核 panic（2026-12-18 专线第一段落）

> 载体 = U2 HA2EXB0E。产物目录 `out/android-aslot-invest-20261218/`，备份 `backup/android-aslot-invest-20261218/`。
> 结论先行：**`rawdump` 分区（LUN0 `rawdump`=sda14，256 MiB）里存着上一次 a 槽启动的完整 minidump（md_KPMSG/md_KCONSOLE/md_KBOOT_LOG，`Raw_Dmp!` 容器）**，
> 其中的 Android GKI 6.6.118 内核日志显示 a 槽 normal boot 在 init 第一阶段就死了：
> ① `F2FS-fs (sda13): Failed to read root inode`（`sda13`=metadata 分区，根 inode 损坏）
> ② `device-mapper: table: 254:7: verity: Hash device is too small (-E2BIG)`（原厂 `vbmeta_system_a` 的 hashtree 描述符按完整 11.25 GiB `system` 算，而机上是 v1 slim `super` 的 5296 MiB `system_a`）
> ③ init 退出 → `Kernel panic - not syncing: Attempted to kill init! exitcode=0x00007f00` → ABL 循环重试 9 次后回落 `_b`。

## 0. 证据（文件 + 字节偏移/日志行）

| 项 | 值 | 命令/位置 |
|---|---|---|
| rawdump 取证件 | `out/android-aslot-invest-20261218/rawdump.bin`（268 435 456 B，sha256 `2d2fbe8e…`） | `ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/rawdump …'`（只读） |
| 容器格式 | 头部 `Raw_Dmp!`；条目表 `md_KPMSG.BIN`/`md_KCONSOLE.BIN`/`md_KBOOT_LOG.BIN` 等 999 项；`d.load.binary` 载入脚本在 0x1c76000 起 | `strings -n 6 rawdump.bin \| head -60` |
| Android 内核 | `Linux version 6.6.118-android15-8-g350f378eb496-ab14943902-4k`（stock GKI，non-debug） | rawdump offset `0x8b00` / `0xa8a978` / `0xb0a954` |
| init 启动 | `init: init first stage started!`（`[0.379641][T1]`） | offset `0xaa6205` |
| 崩溃序列 | `F2FS-fs (sda13): Found nat_bits in checkpoint` → `F2FS-fs (sda13): Failed to read root inode` → `device-mapper: verity: sha256 using shash "sha256-ce"` → `device-mapper: table: 254:7: verity: Hash device is too small (-E2BIG)` → `did not find matching DM device`/`ioctl error adding target to table` → `Kernel panic - not syncing: Attempted to kill init! exitcode=0x00007f00` | offsets `0xb2d6a4 … 0xb2d804` |
| 时间归属 | dump 内 `sda: … sda17 sda18` = LUN0 18 项（`pstoreblk` 于 12-14 加入）且有 `sda13` metadata 故障与当前 a4a7b81a 状态自洽 ⇒ 来自 12-17 r128 E-A 的 9 次 a 槽尝试（非更早的 11-21 样本） | `sda` 分区数 + metadata 损坏状态互证 |
| 当前 metadata 实读 | `out/android-aslot-invest-20261218/metadata_now.img` sha `a4a7b81a…`；`fsck.f2fs --dry-run -f` → `[ASSERT] (sanity_check_nid: 404) --> nid[0x3] ino is 0`（根 inode 损坏）；`-l` 报 `valid_inode_count=3`（正常原厂件 216） | 本地 fsck（注意 fsck.f2fs 1.16 的 `-l` 会改镜像，**别对归档件直接跑**） |
| metadata 变更史 | r121 前 `df4843e3…` → r121 a 槽启动后 `a4a7b81a…`（r121 报告 §7 已登记"写入方 = a 槽 Android 侧启动过程"） ⇒ 损坏是 r121 那次启动留下的 | `reports/android-aslot-root-r121-20261217.md:129` |
| dm-verity 期望尺寸 | `backup/official-rom-15.10.259/vbmeta_system.img` sha `910e013b…`（= 在机 `vbmeta_system_a`）的 hashtree：`system Image Size 12079427584`（11.25 GiB）+ Tree 95 MiB + FEC 96 MiB；而在机 `super`（v1 slim，head512k `67ff7604…`）`system_a` 仅 5296 MiB | `python3 tools/avbtool.py info_image --image backup/official-rom-15.10.259/vbmeta_system.img` |

## 1. 与历史假设的关系

- **H2（super 内容）**: v1 slim `super` + 原厂 `vbmeta_system_a` 在 `vbmeta_a flags=0`（verity on）下必撞 dm-verity 尺寸不足；这与 11-18 两发成功（当时 `vbmeta_a` = 自签 `419e01ac` flags=1，`ro.boot.veritymode=disabled`）一致。⇒ "super slim 起不来" 的直接机制 = 原厂 vbmeta_system hashtree 仍按 11.25 GiB 算。
- **H6b（/data/metadata 状态）**: `metadata` 在 r121 被 a 槽 Android 启动写坏（根 inode 0）；这解释了 r128 的 9 连崩里的 `Failed to read root inode`。之前 11-21 的"卡动画/崩"样本与本次不同源，metadata 当时是 `df4843e3`（有效）。
- **H7（日志黑盒）**: 已破 —— `rawdump` 分区就是通道（r99/vk209 的 pstore 只覆盖 Linux 侧，Android minidump 一直在 rawdump 里）。

## 2. E-F 修复后实测（2026-12-18 13:38–13:43）

动作（写面全部有 pre 备份）：
- `metadata` ← 原厂重建件（`out/android-aslot-invest-20261218/metadata_fix_64m.img`，= ROM 8 分片拼装 `a735fbc7…` 补零到 64 MiB，sha `29b7be67…`），读回一致
- `vbmeta_a` ← `out/android-root-20261119/revert/vbmeta_a_flags1_selfsigned_20261118.img`（sha `419e01ac…`，Flags=1），读回一致
- Linux→fastboot（`to-fastboot.sh` 9 s 上线）→ `fastboot --set-active=a`（current-slot=a、unbootable:no、retry:7、successful:no）→ `fastboot reboot`

结果：**崩溃循环消失，+42 s 落到原厂 recovery**（`adb devices` = `HA2EXB0E recovery`；`adb pull` 可取 `/default.prop`、`/proc/mounts`、`/etc/recovery.fstab`，boot_id `c8e29f9c…`；`/proc/mounts` 无 `/data` `/metadata` `/system` 挂载）。`adb shell` 仍因 `shell_service.cpp:380` SIGABRT 不可用（r127 已定因：user build recovery 策略缺 `adbd self:process setcurrent`）。
→ 现象与 r121 一致（r121 也是在 `vbmeta_a` flags1 下 +35 s 落 recovery）⇒ 第一阶段的 verity/metadata 两处致命错误已被消除；剩余门槛 = **/data 初始化（H6b）**，下一步 = recovery 的 `Wipe data/factory reset`（作用域仅 `metadata` + `userdata`，recovery.fstab 已证）。

## 3. 当前设备态（2026-12-18 13:43，**在 recovery**）

- `adb devices` = `HA2EXB0E recovery`（P40 不影响）
- 写面保持在 E-F 后：`metadata` = 29b7be67…（原厂件补零）、`vbmeta_a` = 419e01ac…（flags1）、LUN4 GPT = `--set-active=a` 形态（active=a、a 侧 type GUID 合法）
- 备份：`backup/android-aslot-invest-20261218/pre/`（LUN4 GPT 双表 / vbmeta_a / metadata-pre / misc-head4k / SHA256SUMS）
- 尚未还原（等 wipe 实验走完再决定落回 Linux `_b` 还是保留 Android）

## 4. 用户完成 recovery 双清后的实测（2026-12-18 14:0x）

- 用户在 recovery 菜单执行 `Wipe data/factory reset` → `Reboot system now`（作用域经 `recovery.fstab` 实证仅 `metadata` + `userdata`）。
- 重启后**不再崩/落 recovery**，而是进入 **ZUXOS 开机动画（Lenovo/ZUXOS 动态特效）后无限循环、未进桌面** —— 与 11-18「wipe 后卡 ZUXOS 动画」同形。
  说明：内核/init 第一阶段已过（修掉的 `metadata root inode` + `dm-verity hash too small` 两处致命错误不再出现），卡点后移到 **Android userspace / system_server 未完成启动**（`service.bootanim.exit` 不置 1，bootanim `part3` 无限循环）。
  静态分析主推 = `archive/20261219-reports-old/android-slim-v2-20261119.md` §3 H1（v1 slim `system` 删掉 `/system/preinstall`，全新 `/data` 首启触发 ZUI 预装链）。
- 该状态下 Android 默认无 USB 串口/adb（`lsusb` 无 `18d1/05c6`，`adb devices` 无 HA2EXB0E），主机无通道；人工按键进 fastboot 后可继续。

## 5. E-G：原厂 super 基线对照（2026-12-18 14:04–14:25）

- 用户人工进 fastboot（`18d1:d00d`）→ 脚本 `out/android-aslot-invest-20261218/02-stock-super-attempt.sh`：
  - fastboot `current-slot=a`、`slot-unbootable:a=no`、`slot-retry-count:a=4`、`slot-successful:a=no`；`fastboot oem edl` → `05c6:9008`。
  - EDL 备份：`backup/android-aslot-invest-20261218/stock/super_v1_prefill.img`（8 893 497 344 B，head512k sha `67ff7604…` = v1）、LUN0/LUN4 GPT 头 24 KiB、misc 4 KiB。
  - EDL 写原厂 super（`out/android-aslot-invest-20261218/super_stock_contig.img`，15 607 586 816 B，sha `0c1b7963…`，原厂 8 分片拼装、head512k `12c35980…`）：设备端 sha256 = 主机（`0c1b7963…`），head/tail 16 MiB 回读逐字节一致（36.9 MiB/s，6 min 43 s）。
  - EDL 清 BCB 4 KiB → 读回 `ad7facb2…`（全 0）；qdl reset。
- 观察 600 s：**adb 无 HA2EXB0E、`lsusb` 无 18d1/05c6**（+0 s 那一次 1 是 EDL 尚未退出），无 ssh。
- 结论：**原厂 super + Android recovery 格式化的 /data + vbmeta_a flags1 + a 槽合法 GUID 下，600 s 内同样没有 USB 枚举**。需用户目视屏幕区分「动画卡住 / 开机向导 / 黑屏」，并在必要时按键进 fastboot 进 EDL 读 `logfs`/`rawdump` 判「卡 or 崩」。
- 设备当前态 = 上次 EDL reset 后停在 a 槽 Android（推测动画/首启），未还原。待续。
- 复跑命令：`timeout -k 30 1740 bash scripts/device-lock.sh -w 300 bash out/android-aslot-invest-20261218/02-stock-super-attempt.sh`
- 日志：`reports/artifacts/android-aslot-invest-20261218/stock-super-attempt.log`；观察：`out/android-aslot-invest-20261218/stock/observe.log`

## 6. E-H：20 KiB debug 补丁 + adb 抓到 zygote 崩溃点（2026-12-18 15:15–15:16）

- 脚本 `out/android-aslot-invest-20261218/04-debug-adb-attempt.sh`（`scripts/device-lock.sh` 内跑）：fastboot `current-slot: a` → `oem edl` → EDL 写 5 个 4 KiB 块（system_a build.prop、vendor_a build.prop、vendor_a init.qcom.usb.rc 的 `on boot` 强制 `sys.usb.config adb`）→ 5/5 读回逐字节一致（`PATCH_READBACK_OK (5 blocks = 20 KiB)`）→ reset。
- 结果：**+32 s `adb devices` = `HA2EXB0E device`**（`MODE=adb_present elapsed=32`），抓取落盘到 `out/android-aslot-invest-20261218/debug/`（`logcat.txt` 16 025 行 / `getprop.txt` / `ps.txt` / `state.txt`）。
- 运行时判据：`sys.boot_completed` 空、`init.svc.zygote=restarting`、surfaceflinger/bootanim=running、`ps` 无 `system_server`；dumpsys window/activity 不可用（`Can't find service: window`）。
- **根因（zygote 死因）已钉到具体日志行**：
  - `debug/logcat.txt:6409`：`Error reading named image component header for /system/framework/boot.art, error: Unexpected component count in /system/framework/arm64/boot-framework-adservices.art, received 31, expected non-zero and <= 30`
  - `debug/logcat.txt:13390-13395`：`SystemServiceRegistry; failed initialization: java.lang.NoClassDefFoundError: Class not found using the boot class loader` → `System zygote died with fatal exception`。
- **根因链**：原厂 super 的 `/system/apex/com.android.ondevicepersonalization.capex`（sha256 `0fe083b8…`，设备 md5 `c4d669f3…`）已损坏：`original_apex`（deflate，csize 6 418 747）解压 `Error -3 invalid distance code`，压缩流 offset `0x269000` 起 57 344 B 全零段；这 57 344 B 恰是原厂 rawprogram 的 14 扇区空洞（`super_3.img` 末扇区 345466 / `super_4.img` 起 345480）。apexd 没挂载该 APEX（`/apex/com.android.ondevicepersonalization` ENOENT）→ `derive_classpath` 导出 `BOOTCLASSPATH` 50 项（L4470）而预编译启动镜像按 51 项编（`boot.art` 头 count=20、`boot-framework-adservices.art` 头 count=31 > 30）→ 镜像校验失败 + 缺 `framework-ondevicepersonalization.jar` 类 → zygote preload `SystemServiceRegistry` 抛 `NoClassDefFoundError` → zygote 循环重启、`system_server` 永不启动 → bootanim 播 part3 无限循环。
- 校验：v1 slim super 备份（`backup/android-aslot-invest-20261218/stock/super_v1_prefill.img`）内同文件同为 md5 `c4d669f3…` 且同错 ⇒ 是两份 super 共同来源的 ROM 包损坏，非本轮写盘；旧 `/data` 能过与「Mainline/Play 更新 APEX 在 /data/apex/active」机制自洽（推断）。
- 详证另存 `out/android-aslot-invest-20261218/debug/rootcause-analysis.md`；原厂 super 分片为 `backup/official-rom-15.10.259/super_*.img(.zst)`。
- **E-I 下一变量**：换入完好的同版本（`360499999`）`com.android.ondevicepersonalization.capex` 到 super 内该 6 459 392 B 位置（super offset `1 041 797 120` → LUN0 4K LBA `344849`，覆盖 345466..345480 空洞）并读回校验；来源 = 干净原厂 ROM 包 / 其它 Android 16 build 同模块 APEX / OTA payload。
- **收尾（进行中，差物理复位）**：`05-restore-b-and-log-linux.sh` 已完成写回 `backup/android-aslot-invest-20261218/pre/` 的 LUN4 GPT 双表（sha `e896ade2…`/`75aeb89e…`；active=b，b 侧 GUID 合法），并 EDL 清零 `misc` head 4 KiB（读回 sha `ad7facb2…`）；但 reset 后设备落回 ABL fastboot（18d1:d00d），未回 Linux `_b`；随后 `fastboot getvar all | head -120` 截断响应后 ABL fastboot USB 栈不再响应 OUT（pyusb write 超时）→ 需用户长按电源 10–15 s 物理复位；复位后若仍进 fastboot 再读 LUN0/LUN4 GPT+logfs 排查，若回 Linux 则补核 `qbootctl -a=_b` / `slot_suffix=_b` / `systemctl --failed=0`。super 的 20 KiB debug 补丁保留（pre 5 块在 `debug-patch/pre/`，可回写），a 槽其余写面（vbmeta_a `419e01ac…`、metadata `29b7be67…`、super = 原厂）维持 E-G 状态。
- 日志：`reports/artifacts/android-aslot-invest-20261218/debug-adb-attempt.log`、`reports/artifacts/android-aslot-invest-20261218/restore-to-linux.log`。

## 7. E-I 实测与回退（2026-12-18 15:58–16:14，据 `ei-odp-capex.log` / `reset-ei-gpt.log` 订正 §6 末条）

- 15:58 `06-ei-odp-capex.sh` **实际执行**（设备已在 EDL 9008）：pre 5 段备份 → 写入 5 段（1588 块 = 6 504 448 B）→ 5/5 读回逐字节一致（`EI_PATCH_READBACK_OK`）→ EDL reset → 190 s 回 Linux `_b` → `to-fastboot` → `--set-active=a` → reboot 观测。观测只写到 +14 s（`adb=[MDX5T20730009849:device]`，仅 P40）即中断，无 `post/result.txt` ⇒ **a 槽启动结果未取得**（不得据 §5 写「E-I 未执行」，也不得写已修复）。
- 16:13 `07-reset-ei.sh` + `07b-reset-gpt.sh`：`fastboot --set-active=b` → EDL 写回 pre 5 段（读回 5/5 OK）→ EDL 清零 misc head 4 KiB（`ad7facb2…`）→ `linux-gpt-apply` 写回 pre LUN4 GPT 双表（主 `e896ade2…` / 备 `75aeb89e…`，主备读回+设备端 sha 一致）→ reset → **25 s 回 Linux `_b`**（`reset-ei-gpt.log`：`Active slot: _b`、`systemctl starting`、`failed=0`、`LIVE_LUN4_PRIMARY_MATCH_PRE OK`；该轮 `/tmp/slot-attr.py` 报缺 `/tmp/partlun.py` 属脚本补传缺口，非写面失败）。
- 16:2x 起设备离线（`ssh 192.168.7.1` 超时、`lsusb` 无 `18d1`/`05c6`、宿主 `enx*` 无平板 NCM 口）⇒ 当前态未判（可能停在 a 槽 Android / 关机），需用户看屏并长按电源 10–15 s 物理复位。
- **磁盘写面此刻 = E-I 前的状态**（5 段已按 pre 写回、GPT/misc 已复位）；下一设备窗应重跑 `06-ei-odp-capex.sh`（其 pre 备份会覆盖 `out/.../e-i/pre`，建议先另存上一份 pre）并延长观测。
