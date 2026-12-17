# 安卓 a 槽恢复 + KSU root 目标尝试（r121 lane B · ANDROID-ASLOT-ROOT，2026-12-17）

> 设备：U2 `HA2EXB0E`（TB322FC/elden），开工态 = Linux `_b` 在线（内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，boot_id `c9325821-6552-4f76-9c3f-8cac0b171469`）。
> 全程 `scripts/device-lock.sh -w 1800` 逐段持锁、外命令 `timeout -k`；未触碰 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`。
> **结论先行：FAIL（root Android `_a` 目标未达成）。** 但 **N1 修正生效**：`fastboot --set-active=a` 把 a 侧 type GUID 修回合法
> （`boot_a=20117f86… ≠ abl_a=bd6928a1…`），并刷入 `vbmeta_a_root.img` + `init_boot_ksu.img` 后，a 槽**不再出现 r110 的「USB 零枚举」**：
> reset 后 **+35 s 出现 adb `HA2EXB0E recovery`**（`18d1:d001`），即 Android 内核/init 已跑起来并落入 **recovery**。
> 该 recovery 的 adbd 无法 spawn shell（`shell_service.cpp:380 Could not set SELinux context for subprocess`，每条 `shell/exec-out` 都令 adbd SIGABRT），
> 无法取 `getprop`/`cmdline`/`recovery.log`/`su`，也无法区分「init 挂 `/data` 失败→回 recovery（H6b）」与其它 init 阶段失败。
> 按纪律（不写 `userdata`/`metadata`、不做未批准实验）**停手并保全现场**，随后按 pre 备份把槽位/属性/分区**还原回开工态**；设备现为 **Linux `_b` 在线**（安全态）。

---

## 0. 一页读数

| 阶段 | 时刻 | 关键读数 | 判据 / 结论 |
|---|---|---|---|
| 开工只读 | 11:42:42 | `device-ctl who` 在线 Linux；`qbootctl -a`=`_b`；`_a 0/0/1`、`_b 1/1/1`；`boot_a byte6=0x22(retry=4)`、`boot_b 0x7f`；LUN4 `boot_a=abl_a=77036cd4…`（a 非法）、`boot_b=20117f86…/abl_b=bd6928a1…`（b 合法）；pre 主表 sha `0e112a0c…` / 备表 `75aeb89e…` | 与 r111 现态同型（GUID 侧 b 合法/a 非法） |
| KSU 套件校验 | 11:42 | `sha256sum -c out/android-root-20261119/SHA256SUMS` → **8/8 OK**；`vbmeta_a_root.img`=`5d93ba43…`、`init_boot_ksu.img`=`e30ce75d…` | 套件原样未动 |
| EDL 写前备份 | 11:45 | 软进 fastboot 24 s（`current-slot=b`、`unlocked=yes`、`product=elden_prc_wifi`）→ `oem edl` → `android-ksu-flash.sh --backup-only --apply`：`vbmeta_a=55929c15…`（65536 B）、`init_boot_a=e8206b81…`（8388608 B），落 `backup/android-root-20261119/pre/20261217-114533/`；qdl reset 后 20 s 回 Linux `_b` | 写前备份齐，qdl 读不写 |
| N1 + 刷写 | 11:48–11:49 | 软进 fastboot → `fastboot --set-active=a`（`current-slot: a`；`slot-unbootable:a=no`；`slot-retry-count:a=7`；`slot-successful:a=no`）→ `flash vbmeta_a out/android-root-20261119/vbmeta_a_root.img` OK、`flash init_boot_a out/android-root-20261119/init_boot_ksu.img` OK → `oem edl` | 只动 LUN4 GPT + `vbmeta_a` + `init_boot_a` |
| N1 读回核验 | 11:49 | EDL 现读 LUN4 主表 `5776b54e…` / 备表 `cfc8b147…`：`boot_a=20117f86-e985-4357-b9ee-374bc1d8487d`、`abl_a=bd6928a1-4ce0-a038-4f3a-1495e3eddffb`（**equal=False**）；`boot_b=abl_b=77036cd4…`（equal=True，非活动槽）；`boot_a byte6=0x3f`（active+retry7）、`boot_b byte6=0x7a` | **N1 判据成立：`boot_a.type ≠ abl_a.type`** |
| 修 `boot_a` 属性 + 写回 | 11:49 | `patch-boota-attr.py`：主备 `boot_a 0x3f→0x7f`（active+successful+retry=7）、`boot_b 0x7a→0x78`（清 active 位）；`lun4-n1_main.bin`=`f1ecf913…`、`lun4-n1_backup.bin`=`7bf18d7f…`；`linux-gpt-apply.sh --lun 4 --apply` rc=0：**读回逐字节一致 + 设备端 sha256 一致**（`f1ecf913…`/`7bf18d7f…`），写前旧表留 `apply-readback/pre-write-{primary,backup}.bin`（`5776b54e…`/`cfc8b147…`） | 写前 dump + 读回 sha 与写入件一致 ✅ |
| 起 a 槽观测 | 11:49:26–11:50:31 | `qdl reset`；+5…+30 s USB 仅 hub（无 `05c6`/`18d1`、无本机 adb）；**+35 s（11:50:23）`adb devices` = `HA2EXB0E recovery`**（`lsusb` `18d1:d001`），非 Linux 回落、非 r110 的「60 s 零枚举」 | a 槽到达 **recovery**（Android 侧 init 阶段），**非** root Android userspace |
| recovery 取证（尽力） | 11:51–11:53 | `adb exec-out/shell` 每条 → `adbd: shell_service.cpp:380 Could not set SELinux context for subprocess` + `Fatal signal 6 (SIGABRT)`；`adb pull` 可读：`/proc/sys/kernel/random/boot_id`=`a4232661-…`、`/default.prop`（31408 B：`TB322FC`、`ZUXOS_1.5.10.259_260611_PRC`、`user/release-keys`、`ro.secure=1`、`ro.debuggable=0`、`ro.adb.secure=1`）、`/proc/mounts`（仅 rootfs/tmpfs，**无 `/system` `/data` `/metadata` 挂载**）、`/etc/recovery.fstab`（4150 B，含 `metadata`/`data` f2fs 条目）、`/sys/fs/selinux/enforce=1`；`/proc/cmdline`、`/tmp/recovery.log`、`/dev/block/**` pull 均 `Permission denied` | 无法 `getprop`/`su`/`logcat`；**R1/R2 未执行**（无 root shell，非 Android userspace） |
| 回退 | 11:53–11:56 | `adb reboot bootloader` → fastboot（`current-slot: a`）→ `flash vbmeta_a revert/vbmeta_a_259stock.img`（`55929c15…`）+ `flash init_boot_a revert/init_boot_a_259stock.img`（`e8206b81…`）→ `fastboot --set-active=b`（`current-slot: b`）→ `oem edl` → `linux-gpt-apply --lun 4 --gpt restore/lun4-pre_main.bin --backup lun4-pre_backup.bin --apply --reset`（读回/设备 sha 一致 `e896ade2…`/`75aeb89e…`）→ 25 s 回 Linux `_b` → 清 `misc` 头 4 KiB（`adb reboot bootloader` 留下的 `bootonce-bootloader`→全 0） | 设备回 **Linux `_b` 安全态** |
| 收尾核对 | 11:58 | Linux `_b` 在线（boot_id `4168e773-…`，`androidboot.slot_suffix=_b`）；`qbootctl -a=_b`、`_a 0/0/1`、`_b 1/1/1`；LUN4 GPT 现态与 pre **逐字节相同**（主 `0e112a0c…`/备 `75aeb89e…`）；`boot_a byte6=0x22`、`boot_b 0x7f`；`misc head4k=ad7facb2…`（全 0）、`misc` 整分区 `ca6dc3b6…`（=pre）；`vbmeta_a=55929c15…`、`init_boot_a=e8206b81…`、`boot_a=b428a31d…`、`boot_b=d7265948…`、`super-head512k=67ff7604…` 全部=pre；`systemctl --failed` 空 | **开工态已还原**（唯一残留见 §4） |

---

## 1. 步骤 ①：只读基线（`backup/android-aslot-root-r121-20261217/pre/`）

- 脚本 `out/android-aslot-root-r121-20261217/01-baseline-pre.sh`；日志 `reports/artifacts/android-r121-20261217/baseline-pre.log`。
- `scripts/device-ctl who`：本机平板在线（Linux）；adb 侧仅 P40 `MDX5T20730009849`（他人机，未碰）。
- `out/android-root-20261119` 校验：`sha256sum -c SHA256SUMS` → **8/8 OK**（含 `vbmeta_a_root.img` `5d93ba43…`、`init_boot_ksu.img` `e30ce75d…`、`revert/*`、`tools/*`、`input/*`）。
- 现态 LUN4 GPT（`gptcmp.py show`，主/备一致）：`boot_a.type = abl_a.type = 77036cd4-03d5-42bb-8ed1-37e5a88baa34`（a 非法）；
  `boot_b.type = 20117f86-e985-4357-b9ee-374bc1d8487d ≠ abl_b.type = bd6928a1-4ce0-a038-4f3a-1495e3eddffb`（b 合法）；
  `boot_a byte6=0x22(retry=4)`、`boot_b 0x7f(retry=7,active+successful)`。
- 基线 sha（`pre/sha256.txt`）：
  `boot_a b428a31d…`、`boot_b d7265948…`（r110 记的 `ef62f790…` 已随内核更新变化）、`vbmeta_a 55929c15…`、`init_boot_a e8206b81…`、
  `vendor_boot_a 326d5c32…`、`dtbo_a 45f51790…`、`recovery_a 3807dd63…`、`metadata df4843e3…`、`misc ca6dc3b6…`、
  `super-head512k 67ff7604…`、`misc-head4k ad7facb2…`、`logfs-seg0-64k aae66ef8…`。
- 备份件：`pre/lun4-gpt-primary.bin`（139264 B，LBA0..33）、`pre/lun4-gpt-backup.bin`（20480 B，末尾 5 扇区；主备 `hdr_crc=OK arr_crc=OK parts=78`）、
  `pre/misc-head4k.bin`、`pre/logfs-seg0-64k.bin`、`pre/qbootctl.txt`、`pre/slot-attr-show.txt`、`pre/gpt-summary.txt`、`pre/SHA256SUMS.txt`。

## 2. 步骤 ②③：N1 修正 + KSU 刷写（只碰 LUN4 GPT / `vbmeta_a` / `init_boot_a`）

脚本 `out/android-aslot-root-r121-20261217/02-ksu-backup.sh`、`03-n1-setactive-flash-gpt.sh`、`patch-boota-attr.py`；
日志 `reports/artifacts/android-r121-20261217/{ksu-backup.log,n1-setactive-flash-gpt.log}`。

### 2.1 EDL 只读备份（写前）

- 软进 fastboot：`scripts/to-fastboot.sh` → 24 s 上线；`fastboot devices`=`HA2EXB0E fastboot`；`current-slot=b`、`unlocked=yes`、`product=elden_prc_wifi`。
- `fastboot oem edl` → `05c6:9008` 1×2 s；`scripts/android-ksu-flash.sh --backup-only --apply`（`QDL=/tmp/qdl-build/qdl`，`LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf`，`KSU_PKG=out/android-aslot-root-r121-20261217/ksu-pkg`（两件拷贝 + `pre` 软链到白名单目录））→
  产物 `backup/android-root-20261119/pre/20261217-114533/{vbmeta_a.bin(65536B),init_boot_a.bin(8388608B),SHA256SUMS.txt}`；
  sha：`vbmeta_a=55929c1580d437ad9d5f43e897c37f0d6aa1f1469ffb8ede5928f4b43387f387`、`init_boot_a=e8206b81d5523d52c96f8f2eb11dfade3e80edcc4b76b796a7f74d6f45c25033`（= pre 基线）。

### 2.2 N1：`fastboot --set-active=a`（搬 GUID 路径）+ 修属性 + 读回

- 前置 getvars：`current-slot: b`、`slot-unbootable:a: no`、`slot-retry-count:a: 4`、`slot-successful:a: no`。
- `fastboot -s HA2EXB0E --set-active=a` → `Setting current slot to 'a' OKAY`；读回 `current-slot: a`、`slot-unbootable:a: no`、`slot-retry-count:a: 7`、`slot-successful:a: no`。
- 刷写（与 `android-ksu-flash.sh --apply` 同款两条命令，暂不 reboot 以便先核 GPT）：`flash vbmeta_a out/android-root-20261119/vbmeta_a_root.img` OK；`flash init_boot_a out/android-root-20261119/init_boot_ksu.img` OK。
  （两条命令前 fastboot 各打印一行 `Fetching super ... remote: 'unknown command'`：本机 BL 不支持 super fetch，属噪声，两件均 `Sending/Writing OKAY`。）
- `fastboot oem edl` → EDL 现读 LUN4 主/备（`out/android-aslot-root-r121-20261217/n1-gpt/post-setactive-lun4-{primary,backup}.bin`，sha `5776b54e…`/`cfc8b147…`）：
  ```
  boot_a=20117f86-e985-4357-b9ee-374bc1d8487d abl_a=bd6928a1-4ce0-a038-4f3a-1495e3eddffb equal=False byte6_boot_a=0x3f
  boot_b=77036cd4-03d5-42bb-8ed1-37e5a88baa34 abl_b=77036cd4-03d5-42bb-8ed1-37e5a88baa34 equal=True  byte6_boot_b=0x7a
  GUID_CHECK OK: boot_a.type != abl_a.type 且 active=1 且无 unbootable
  ```
  ⇒ **N1 判据成立**（`boot_a.type ≠ abl_a.type`，且 active=1 / 无 UNBOOTABLE）。
- 修 `boot_a` 属性（`slot-attr.py` encode 语义 `retry=7,active=1,successful=1,unbootable=0`）：主备 `boot_a 0x3f→0x7f`、`boot_b 0x7a→0x78`（清 active 位）；CRC ok。
  写入件 `n1-gpt/lun4-n1_main.bin`=`f1ecf913fa36dafe25169b8a6557874bca622c408646f5190556225b338b7d55`、`lun4-n1_backup.bin`=`7bf18d7ff4f9cc989991f0b7330ac81becdf9893b75311788da8e0c09c6ca8a0`。
- 写回走 `scripts/linux-gpt-apply.sh --lun 4 --gpt … --backup … --apply`（`READDIR=out/android-aslot-root-r121-20261217/n1-gpt/apply-readback`）：
  写前 live-GPT 对照 `OK（78 分区，几何变化 0，将消失 0）`；读回主/备 **逐字节一致** 且**设备端 sha256 一致**（`f1ecf913…`/`7bf18d7f…`）；写前旧表留档 `apply-readback/pre-write-{primary,backup}.bin`（`5776b54e…`/`cfc8b147…`）。

### 2.3 起 a 槽与观测（≤120 s）

- `qdl reset`（因在 EDL 写表，起机由 reset 触发；等价 `fastboot reboot`）。
- 观测（每 5 s，`03-n1…log`）：`+5…+30 s` 主机侧仅 USB hub（无 `05c6`/`18d1`、本机 adb 不出现）；
  **`+35 s`（11:50:23）`adb devices` = `HA2EXB0E recovery`**，`lsusb`=`18d1:d001`。无 Linux 回落。
- 即：与 r110（a 尝试期 60 s USB 零枚举、自动回落 `_b`）不同，本轮 a 槽**跨过了 ABL+内核早期**，进入 **recovery**。

## 3. recovery 现场取证与「未做 R1/R2」的原因

脚本 `out/android-aslot-root-r121-20261217/04-recovery-capture.sh`；日志 `reports/artifacts/android-r121-20261217/recovery-capture.log`；
产物 `backup/android-aslot-root-r121-20261217/post-a-recovery/{pull,pull2}/`。
> 注（r121 独立复核 P2 标注）：`post-a-recovery/logfs-seg0-64k.bin`（195 B）是 `adb exec-out` 在 recovery adbd SIGABRT 后留下的报错文本，**不是 logfs 转储**（失败捕获件）；本报告 §3 的判读不依赖它。
> 另：r111 N2 的 EDL 只读 logfs seg0（a 槽失败现场）在回退的 EDL 窗口未顺手采，回到 Linux `_b` 后已被覆写 ⇒ ABL 分支仍「未证实」。

- `adb devices -l`：`HA2EXB0E recovery usb:1-11.2 product:TB322FC model:TB322FC device:TB322FC`。
- **shell 通道不可用**：每条 `adb -s HA2EXB0E exec-out …` / `shell` 都触发
  `adbd: shell_service.cpp:380 Could not set SELinux context for subprocess` + `libc: Fatal signal 6 (SIGABRT), code -1 (SI_QUEUE) in tid … (adbd)`；
  因此拿不到 `getprop`、`/proc/cmdline`、`/tmp/recovery.log`、`su -c id`、`logcat`。
- **`adb pull`（file-sync 服务，不 spawn shell）能读到的只读件**：
  - `/proc/sys/kernel/random/boot_id` = `a4232661-1a16-46cb-b83e-6fc5def32d28`（recovery 这次启动）；
  - `/default.prop`（31408 B）：`ro.product.model=TB322FC`、`ro.build.fingerprint=Lenovo/TB322FC_PRC/TB322FC:15/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`、`ro.secure=1`、`ro.adb.secure=1`、`ro.debuggable=0`、`ro.treble.enabled=true`、`ro.build.ab_update=true`；
  - `/proc/mounts`：只有 `rootfs` + `tmpfs`（`/dev` `/mnt` `/apex` `/linkerconfig` `/tmp`）+ `binder`/`config`/`adb`/`fastboot` functionfs；**没有 `/system`、`/data`、`/metadata` 挂载**；
  - `/etc/recovery.fstab`（= `/system/etc/recovery.fstab`，4150 B）：`metadata` f2fs（`formattable,wrappedkey`）、`userdata` f2fs（`formattable,fileencryption=ice,…`）、system/system_ext/product/vendor/odm logical/avb；
  - `/sys/fs/selinux/enforce` = `1`。
  - 被拒（`Permission denied`）：`/proc/cmdline`、`/proc/version`、`/proc/1/cmdline`、`/tmp/recovery.log`、`/cache/recovery/last_log`、`/dev/block/**`（含 `misc`）、`/init`。
- **判读（如实，带未取证边界）**：
  - 已证实 = a 槽进入 **recovery 环境**（recovery ramdisk + adbd；`/data`、`/metadata` 均未挂载），adbd `ro.debuggable=0`。
  - **未取证** = 为何落 recovery（可能是 Android init 挂 `/data` 失败后按 `--prompt_and_wipe_data` 走 recovery —— 即 H6b；也可能其它 init/AVB 分支）；
    无 `/proc/cmdline`/`recovery.log`/`logfs` 可判；恢复时 `adb reboot bootloader` 把 `misc` 头 4 KiB 写成 `bootonce-bootloader`（PITFALLS #702），
    落 recovery 前的 BCB 内容因此未能保存（也因 shell 不可用无法在 recovery 里读 `misc`）。
- **R1/R2 未执行**：任务门是「Android 起且 root 可用（`slot_suffix=_a`、`veritymode=disabled`、`su -c id`=uid 0 或 KSU Working）」；
  当前是 recovery 且无 shell/su，`ro.boot.slot_suffix`/`veritymode` 也无法读取（cmdline/getprop 均拿不到）⇒ 不满足前提，**未做 R1/R2**，也未做 R3/R4。
- **停手依据**：继续要跨越的下一步是 `userdata`/`metadata` 处置（如 stock recovery `Wipe data/factory reset`，r110 的 E2 人项），
  属本 lane 禁写面（「不碰 userdata」）且需用户/父会话裁定 ⇒ 按纪律停并恢复。

## 4. 回退、收尾安全态与残留

脚本 `out/android-aslot-root-r121-20261217/05-recover-linux.sh`；日志 `reports/artifacts/android-r121-20261217/{recover-linux.log,restore-verify.log}`；
证据 `backup/android-aslot-root-r121-20261217/{restore,final}/`。

1. `adb -s HA2EXB0E reboot bootloader` → fastboot（`current-slot: a`、`unlocked: yes`、`slot-retry-count:a: 7`、`slot-unbootable:a: no`）。
2. 刷回原厂对：`flash vbmeta_a out/android-root-20261119/revert/vbmeta_a_259stock.img`（`55929c15…`）、`flash init_boot_a out/android-root-20261119/revert/init_boot_a_259stock.img`（`e8206b81…`）→ 均 OKAY。
3. `fastboot --set-active=b`（搬 GUID 回 b 侧 + active=b + boot LUN 2）→ `current-slot: b`。
4. `fastboot oem edl` → `linux-gpt-apply --lun 4 --gpt restore/lun4-pre_main.bin --backup restore/lun4-pre_backup.bin --apply --reset`：
   rc=0；读回与设备端 sha 一致（主 `e896ade2722a965b…` / 备 `75aeb89e61140bf0…`）；reset 后 25 s Linux `_b` 上线。
5. 清 `misc` 头 4 KiB（`adb reboot bootloader` 留下的 `bootonce-bootloader` → 全 0，`dd if=/dev/zero … bs=4096 count=1 conv=fsync`）：读回 `ad7facb2…`，整 1 MiB `ca6dc3b6…` = pre。
6. **收尾现态（11:58:28）**：
   - ssh `root@192.168.7.1` 在线，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，boot_id `4168e773-61d8-4f31-b02a-da6f1e3f5da4`；
     `/proc/cmdline` 含 `androidboot.slot_suffix=_b`；`qbootctl -a`=`Active slot: _b`；`qbootctl`=`_a: Active 0/Successful 0/Bootable 1`、`_b: 1/1/1`。
   - `slot-attr.py show`：`boot_a byte6=0x22 retry=4 active=0 succ=0 unbootable=0`；`boot_b byte6=0x7f retry=7 active=1 succ=1`；主备一致。
   - LUN4 GPT 现态与 `pre/` **逐字节相同**：`final/lun4-gpt-primary.bin`=`0e112a0c…`、`final/lun4-gpt-backup.bin`=`75aeb89e…`（`cmp` identical）。
   - 分区 sha（`final/sha256.txt`）：`boot_a b428a31d…`、`boot_b d7265948…`、`vbmeta_a 55929c15…`、`init_boot_a e8206b81…`、
     `super-head512k 67ff7604…`、`misc ca6dc3b6…`、`misc-head4k ad7facb2…`（均 = pre）；`systemctl --failed` 空。
7. **唯一残留（如实登记）**：`metadata` 整分区 sha `df4843e3…`（pre）→ **`a4a7b81a…`**（收尾）；其头 8 KiB sha = `1ba82221…`（= r110 pre 同值，未变）。
   写入方 = a 槽 Android 侧启动过程（非本 lane 主机写；本 lane 未对 metadata 发任何写命令）。`userdata` 头 8 KiB sha = `37a7bba8…`（= r110 pre 同值，未变）。
   pre 未整分区备份 metadata（仅头 8 KiB，r110 同口径），故无法逐字节还原该分区；对 Linux `_b` 启动无影响。

### 未触碰面自证

- 只写 LUN4 GPT（`--set-active=a/b` 与 `linux-gpt-apply --lun 4`）与 `vbmeta_a`/`init_boot_a`（flash 两次 TestBed 写入 + revert 两次）+ `misc` 头 4 KiB（仅回清 BCB）。**未写** LUN0 任何分区/`super`/`userdata`/`linux17`/`boot_b` 内容/`abl` 内容；`boot_b` sha 全程 `d7265948…`；`super` 头 512 KiB 全程 `67ff7604…`。
- `--set-active` 会搬 LUN4 GPT 里 11 对分区（含 `abl_a/abl_b`）的 **type GUID**（ABL 行为，非写 abl 分区内容），回退时已搬回；final GPT 与 pre 逐字节一致。
- 未写他机（adb 只对 `-s HA2EXB0E` 操作）；未 `git commit`/push；未写 `TASKS/**`、`INDEX.md`、`versions/**`、`out/android-root-20261119/*` 原件（仅拷贝两件到 stage 目录，原目录只读校验 8/8 OK）。

### 失败原因/下一步建议（供父会话裁定）

- 本轮证明：**N1（a 侧 GUID 合法性）是真实的门槛之一**——修后 a 槽从「60 s USB 零枚举」变为「+35 s 进 recovery」。
- 到 root Android 还差「过 recovery」：最可能是 `/data` 挂载/初始化（H6b），下一步需批准**写 `userdata`/`metadata`**的实验
  （stock recovery 菜单 *Wipe data/factory reset*，需人按键；或无物理键的 BCB `--wipe_data`，r110 已列为待批准项），
  或允许在 recovery 里抓 `/tmp/recovery.log`/`/proc/cmdline`（需先解决 recovery adbd shell SIGABRT，当前不可达）。
- 重跑命令：先重做 `02-ksu-backup.sh`（可选）→ `03-n1-setactive-flash-gpt.sh`；失败回退 `05-recover-linux.sh`（其 `restore/` 与 `n1-gpt/` 件已在盘）。

---

## 5. 产物清单

| 产物 | 路径 |
|---|---|
| 本报告 | `reports/android-aslot-root-r121-20261217.md` |
| 回执 | `reports/artifacts/r121/ANDROID-ASLOT-ROOT/receipt.md` |
| 脚本 | `out/android-aslot-root-r121-20261217/{01-baseline-pre.sh,02-ksu-backup.sh,03-n1-setactive-flash-gpt.sh,04-recovery-capture.sh,05-recover-linux.sh,patch-boota-attr.py}` |
| 原始日志 | `reports/artifacts/android-r121-20261217/{baseline-pre.log,ksu-backup.log,n1-setactive-flash-gpt.log,recovery-capture.log,recover-linux.log,restore-verify.log}` |
| pre 基线/备份 | `backup/android-aslot-root-r121-20261217/pre/**` |
| EDL 写前备份 | `backup/android-root-20261119/pre/20261217-114533/{vbmeta_a.bin,init_boot_a.bin,SHA256SUMS.txt}` |
| N1 中间/写回/读回 | `out/android-aslot-root-r121-20261217/n1-gpt/**` |
| recovery 取证 | `backup/android-aslot-root-r121-20261217/post-a-recovery/**` |
| 还原与终态 | `out/android-aslot-root-r121-20261217/restore/**`、`backup/android-aslot-root-r121-20261217/{final,post-a-linux}/**` |
