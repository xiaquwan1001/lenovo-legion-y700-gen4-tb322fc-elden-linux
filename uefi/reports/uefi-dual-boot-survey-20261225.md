# UEFI 双系统引导调研：ABL 槽位机制 + b 槽 UEFI/GRUB 菜单部署路线（只读调研，2026-12-25）

> 范围：只读主机文档/脚本/备份件分析 + 主机侧只读复核（含 `/tmp` 下重放 p69/pc2 payload 以核对 sha）。
> **本轮零设备写、零 adb/fastboot/EDL 写、零重启/切槽/刷写、未 git commit。**
> 相关一手状态：`Android/android-aslot-redeploy-20261225.md`（下称 R25）、`Android/docs/android-device-layout.md`、`device/docs/DEVICE/README.md`（下称 DEVICE）、`device/backup/HA2EXB0E-16+512/redeploy-20261224/`、`device/out/phase0-redeploy-20261224/`、`uefi/archive/20261219-reports-old/uefi-bslot-plan-20261121.md`（下称 PLAN）。
> 口径：`[实测]` = 本轮主机只读/只读件计算结果或 12-25 报告实测；`[文证]` = 仓内有报告/脚本证据；`[未证实]` = 无设备样本；`[未上机]` = 计划/备料未执行。

---

## 0. 结论（先看）

1. **当前两条正常启动路径都是 ABL 直启分区，不是 UEFI**：2026-12-25 最终态 active `_a` ⇒ Android a 槽 ZUXOS 进桌面；b 槽 `boot_b` 仍是 ABL 直启的 Linux signed vk212（整分区 sha `d7265948…e46b41`，12-24 基线跑过）；LUN0 上**没有 `eldenesp`**（18 项第 17 项是 `pstoreblk`），`/sys/firmware/efi` 不存在；Linux 根 `linux17` 的 `/boot` 为空。[实测 12-24 基线 / R25 §1]
2. **PLAN 的「纯 b 槽三分工」方向仍成立**：`boot_b` 保持不动；`recovery_b` ← Mu UEFI 载荷；`vendor_boot_b` ← FAT32 ESP（4K 扇区）；`misc` 写 BCB `boot-recovery` 触发；清 `misc` 普通重启回 `boot_b`。但 **2026-12-25 盘面有 7 处前提与 PLAN 2026-11-21 原文不一致**，照原文直接做会踩空或打错分区（详见 §3）。
3. **最大阻塞 = active 槽是 `_a`**：ABL 的 BCB `boot-recovery` 指向**当前 active 槽**的 `recovery_<slot>`。现在 active `_a`，写 BCB `boot-recovery` 会启 `recovery_a`（原厂 Android recovery `3807dd63…`），**不是** `recovery_b`。必须先单发 `fastboot --set-active=b` + 读回 `current-slot: b`（再确认 `slot-unbootable:b: no`）后，BCB 才会命中 `recovery_b`。[机制 + 12-25 盘面]
4. **`vendor_boot_b` 现已是「空壳 ESP」而不是原厂 vendor_boot**：整分区 sha `9202b2f4…`，FAT32 `LABEL=ELDENESP`/UUID `88D0-7871`/4K 扇区，但 **0 个文件**；要让它可被 UEFI 读到 GRUB，必须写回含 `EFI/BOOT/BOOTAA64.EFI` 的 ESP 镜像（如 `device/out/uefi-bslot-20261121/esp4k.img`，sha `af97b799…`，本轮已复核）。[实测] 同时旧脚本 `esp-install-grub.sh`/`esp-put-loader.sh`/`esp-apply.sh` 默认 `/dev/sda18` / `eldenesp`，而现盘 `/dev/sda18` = `pstoreblk`，**不可按原样运行**。
5. **`recovery_b` 现是 TWRP**（sha `dfaf3dde…` = `backup/stock-259/recovery_a.img`/`recovery_b.img`），不是 PLAN 说的「原厂 Android recovery」；写 Mu 载荷会失去 b 槽 TWRP（备份在 12-25 `pre/recovery_b.img`）。载荷必须用 **67 MB 的 header v2 / base 0 / text_offset=0 / flags=0xa 件**（p69 `38202e12…` 本轮重放逐字节复现；pc2 `271117f1…` 可同法生成），**不要用** 2.4 MB 的 `uefi-v0.img`（header v0）或 `grubfat-build-uefi-bootimg.sh`（输出 header v3，本机 ABL 不跳，PITFALLS #387/#497）。[实测/PITFALLS]
6. **`vbmeta_b` 当前 `906e6922…` = `out/vbmeta-b/vbmeta_b-flags3.img`（Flags=3，chain 只含 `boot:3`，顶层/子证书 key `1e54e86e…`）**：写 `recovery_b`/`vendor_boot_b` 不需要改 `vbmeta_b`，也不碰 `vbmeta_a`（自签 Flags=1 `419e01ac…`）；`boot_b` 生命线全程不动。[文证 11-21 vbmeta-b-resign]
7. **`dtbo_b` 现状不是「全 0」而是 `dee38066…`（= `backup/stock-259/dtbo_b.img`）**：该件前 4 KiB 为 0、`D7B7AB1E` magic 不在偏移 0（内容从 0x1007 起），等价于旧「假 dtbo」——ABL 认不到合法 DTBO 头会跳过 overlay；但这是**前提假设**，动手前必须只读核对 `dtbo_b` 首 4 字节不是 `d7 b7 ab 1e`。`dtbo_a` 归 Android，**不要**执行 `uefi-a-slot-prepare.sh`（会把 `dtbo_a` 清 0，毁掉 Android a 槽）。[实测]
8. **GRUB 菜单的 Linux 臂和 Android 臂成熟度差一个量级**：
   - Linux 臂（GRUB `linux` + `initrd` + `devicetree`，读 `linux17:/boot/{Image,initrd.img,elden.dtb}`）历史上在 2026-11-16 真机跑通过（vk192，带 ramoops 守卫，PITFALLS #665/#666）；但**当前 `vk212` 生产内核不含该守卫串**，好在当前 `boot_b` DTB 的 `ramoops@c2000000/status=disabled`（12-24 基线），旧 #659 陷阱的前提不成立；当前 `/boot` 为空且**根文件系统 LABEL = `linux`（不是 `linux17`）**，所有旧 grub.cfg 模板的 `search --label linux17`/`root=LABEL=linux17` 均已过期，必须重写。[实测 12-24 基线 + 主机解包 vk212]
   - Android a 臂（PLAN 方案 G：GRUB 直接起 a 槽 Android 内核）**从未在真机验证**，未知量 U1–U5 一个未闭合；Mu UEFI 内存图（Conv 仅 ~469 MiB，pc2 的 R74 才尝试扩 Conv）对 GKI 内核影响未知。**建议首轮不把它设为默认/不纳入首个菜单**；要 Android 走已验证的「单发 `fastboot --set-active=a`」路线即可。[未上机]
9. **历史关键教训必须带进路线**：`fastboot --set-active` 是复合动作（交换 type GUID + ACTIVE + UEFI boot LUN），**单发 + 读回、禁连调/禁中断**（11-20/11-21 两次 `ValidateSlotGuids` 砖）；12-25 手改 LUN4 GPT 换 active/GUID 实测无效（ABL 报 `Boot lun: 2 and BootableSlot: _a do not match`）。Linux 关机慢（#954，~91 s，软重启到 bootloader 预算 ≥186 s）。fastboot 侧不能读分区内容，读回校验要在 Linux 侧做，且 O_DIRECT；禁止 `fastboot getvar all | head`；本机无 `fastboot fetch`。
10. **本轮没有做任何设备写，也没有改任何既有文件**（仅新增本报告）；主机侧只读复核了 vk212 boot_b 解包、ESP 镜像内容、p69/pc2 载荷可复现性（输出落 `/tmp`）。

---

## 1. 当前盘面基线（2026-12-24/25，证据与哈希）

### 1.1 设备/槽/系统

| 项 | 值 | 来源 |
|---|---|---|
| 当前系统（12-25 末） | **Android a 槽 ZUXOS 已进桌面**，`sys.boot_completed=1`、`ro.boot.slot_suffix=_a`、指纹 `ZUXOS_1.5.10.259_260611_PRC`、`ro.boot.veritymode=disabled`、SELinux Enforcing | R25 §1 |
| active 槽 | **`_a`**（12-25 末）；12-25 10:02 Phase 0 dump 时是 `_b`（见 §1.3 说明） | R25 §1 / `00-baseline.txt` |
| Linux 侧（12-24 只读） | `Active slot: _b`；vk212 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；根 `/dev/sda17` ext4，PARTLABEL `linux17`，**LABEL `linux`**；`/boot` 空；`/sys/firmware/efi` 不存在 | `device/reports/artifacts/pstore-battmgr-rebase-20261224/00-device-recon.txt`、`01-device-bootinfo.txt` |
| `b` 槽 Linux boot | `boot_b` 整分区 sha **`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`**；主机同件 `device/out/denial-step2-20261219/boot_b-rollback-vk212.img`（sha 相同）；未签名件 `device/out/boot-elden-vk212.img` 86,257,664 B sha `1718a8fe…`；boot_b 解包内核 65,364,480 B（`MZ`+`ARMd`，EFI stub 在）、ramdisk 64,595,425 B、dtb 153,467 B | `02-partition-sha.txt`；本轮主机只读解析 |
| `a` 槽 Android boot | `boot_a` sha **`b428a31d…98f20`**（原厂 ZUXOS a 槽 boot，不是 `stock-259/boot_a.img` 的 `d4772c11…`）；`vbmeta_a` 自签 Flags=1 **`419e01ac…6f31`**；`vbmeta_system_a` 原厂 `910e013b…`；`dtbo_a` 原厂 `45f51790…`（magic `d7b7ab1e` @0，合法 Android DTBO） | `02-partition-sha.txt`、R25 §1 |
| `misc` | 1 MiB（LUN0 LBA `89992..90247`）；**头 4 KiB 全 0**（sha `ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7`）；整分区 sha `8da2a417…`（尾部非全 0 不要紧，ABL 只看头 4 KiB） | `02-partition-sha.txt`、`pre/misc.img`、`333-…`/`334-…` |
| `vbmeta_b` | **`906e69221701805c3d84890f80b9df59d3d13767331d87f7fe8cccdbde09678c`** = `device/out/vbmeta-b/vbmeta_b-flags3.img`（Flags=3，chain `boot:3`，key `1e54e86e…`）；12-25 `pre/` 未含此件，但主机有该件与 sha 账 | `02-partition-sha.txt`、`vbmeta-b-resign-20261121.md` |
| `dtbo_b` | **`dee38066ce2716c528274494dfb9cae27d9386c62b8d9abadd3eb951a7beb8a6`** = `backup/stock-259/dtbo_b.img`；前 4 KiB 全 0、magic `d7b7ab1e` **不在**偏移 0（首非零 @4103，内容 `03 00 00 00 05…`），按 BL-02 判据属「假 dtbo」（ABL 跳过 overlay） | `02-partition-sha.txt`、本轮主机解析 |
| `recovery_a` / `recovery_b` | `recovery_a` = `3807dd63…`（原厂 stock recovery）；**`recovery_b` = `dfaf3dde…` = TWRP**（与 `backup/stock-259/recovery_a.img`/`recovery_b.img` 同 sha） | `02-partition-sha.txt`、`pre/recovery_b.img`、`file`+strings 含 TWRP |
| `vendor_boot_b` | **FAT32 `ELDENESP` / UUID `88D0-7871` / 4096 B 扇区 / 0 个文件**，分区 sha **`9202b2f4…`**（与 11-24 写前备份 `326d5c32…` 原厂件不同）；96 MiB 分区现已是空 ESP 壳 | `pre/vendor_boot_b.img`、本轮 `file`+`7z l` |

### 1.2 LUN0 GPT（12-25 10:02 dump，18 项；**没有 `eldenesp`**）

主表 `device/backup/HA2EXB0E-16+512/redeploy-20261224/lun0-primary.bin` sha `55c57bd7…`；关键项：

| idx | 分区 | LBA（4096 B） | 大小 | 备注 |
|---|---|---|---|---|
| 6 | `misc` | 89992..90247 | 1 MiB | BCB；头 4 KiB 全 0 |
| 9 | `super` | 90504..5857671 | 22.00 GiB | Android 动态分区；12-25 已修 a 槽 capex + 回退 system_a debug 两块 |
| 10/11 | `vbmeta_system_a/b` | 5857672..5857703 | 64 KiB ×2 | 原厂 |
| 12 | `metadata` | 5857704..5874087 | 64 MiB | 12-25 pre sha `0aa4d38c…` |
| 13 | `rawdump` | 5874088..5939623 | 256 MiB | 12-25 pre sha `2d2fbe8e…` |
| 14 | `pstoredump` | 5939624..5970343 | 120 MiB | — |
| 17 | **`pstoreblk`** | 5970344..5972391 | 8 MiB | **idx17 是 pstoreblk，不是 eldenesp**；`/dev/sda18` 现指向它 |
| 15 | `userdata` | 5972392..73277434 | 256.75 GiB | 12-25 Factory reset 过；不碰 linux17 |
| 16 | `linux17` | 73277435..123871226 | 193.00 GiB | Linux 根；LABEL=`linux`、PARTLABEL=`linux17` |

> 结论：**LUN0 现盘 18 项不等于 11-16 的「linux17+eldenesp」表**；尾部没有 `eldenesp`。本方案用 LUN4 的 `vendor_boot_b` 做 ESP，**不需要 LUN0 `eldenesp`**，与当前 18 项表相容；但任何指向 `/dev/sda18` 或 `--part eldenesp` 的旧脚本都必须视为过期/危险。

### 1.3 LUN4 GPT 与槽属性（12-25 10:02 dump；**注意不是最终槽态**）

`lun4-primary.bin` sha `03bbc836…`（10:02 备份，77 有效条目 + 1 空 = 78 分区）。关键条目：

| 分区 | type GUID 前 8 位（10:02） | attrs byte6（10:02） | 解读（bit7 unbootable / bit6 successful / bits3-5 retry / bit2 active） |
|---|---|---|---|
| `abl_a` | `d46c0377` | 0x0b | — |
| `abl_b` | `a12869bd` | 0x7f | — |
| `boot_a` | `d46c0377` | **0x62** | bit7=0、successful=1、retry=4、active=0 |
| `boot_b` | `867f1120` | **0x77** | bit7=0、successful=1、retry=6、active=1 |
| `recovery_b` | `d46c0377` | 0x7f | active?（10:02 时未注意，12-25 后以新 dump 为准） |
| `vendor_boot_b` | `d46c0377` | 0x7f | 同上 |

- 10:02 时 `boot_a` type GUID = `abl_a` 的 `d46c0377` ⇒ 若选 a 会被 ABL `ValidateSlotGuids` 拒（这正是 12-25 上午手改 GPT 失败前的状态）；随后 12-25 通过**单发** `fastboot --set-active=a`（日志 `11-eh-set-active-a.log`、`21-set-active-a-ei-fixed.log`）修好并读回 `current-slot: a`，最终 active `_a`。
- **后续 12-25 动作改变了 LUN4 的 ACTIVE 位/type GUID，因此 10:02 的 `lun4-{primary,backup}.bin` 不能当作最终态回滚基线**；动手前必须重新 dump LUN4 主/备表（§4 P1）。
- 12-25 手改 GPT 失败实测：`ABL 报 Boot lun: 2 and BootableSlot: _a do not match` ⇒ 手改 GPT 换槽无效，必须走 ABL `--set-active`（单发）或 EDL 写回合法 GPT；`fastboot --set-active` 历史两次砖（11-20、11-21）均因连调/中断留下半完成态 `ValidateSlotGuids: BootableSlot _b does not have valid guids`。
- LUN1 = `xbl_a` 引导 LUN ↔ a 槽；LUN2 = `xbl_b` ↔ b 槽（两槽引导固件代次不同：`uefi_a` 259/2026-06-11、`uefi_b` 2026-05-14；`abl_a/b` 本机 stock）。`--set-active` 会切 UFS boot LUN 1↔2、交换 type GUID、改 ACTIVE。

---

## 2. 当前实际启动链（ABL → 槽/GPT/LUN → 分区）

### 2.1 链路总览

```
上电/XBL（按 UFS boot LUN 选 LUN1 的 xbl_a 或 LUN2 的 xbl_b）
  → UEFI（LUN4 uefi_a / uefi_b，代次不同）
  → ABL（LUN4 abl_a / abl_b）
       ├─ 读 LUN0 misc 头 4 KiB 的 BCB（command[32] @0，recovery[] @64；其余字段见 §2.3）
       ├─ 读 LUN4 GPT 的 A/B slot metadata（attribute byte6）
       └─ 选目标 = normal boot 的 boot_<active_slot>，或 BCB=boot-recovery 时的 recovery_<active_slot>
  → ABL LoadImageAndAuth（vbmeta_<slot>；b 槽 Flags=3 验证关闭；a 槽自签 Flags=1）
  → ABL BootLinux：把 boot/recovery 镜像里的 kernel/DTB/ramdisk 与 dtbo_<slot> overlay、ABL 自带 cmdline 拼接
  → jump kernel（a 槽 = Android 16 GKI；b 槽 = 自签 Linux vk212）
```

### 2.2 ABL 选槽依据（三条，按优先级）

1. **BCB（`misc` 头 4 KiB）**：
   - `command="boot-recovery"`（偏移 0，NUL 填充；`recovery\n...` 在偏移 64 可选）→ ABL 启 **`recovery_<active_slot>`**。11-19 现场 `misc=boot-recovery` 确实起了 recovery（PLAN §0 引用）；12-18 `phase2-stagea.sh` 也按该格式构造过 `boot-recovery` + `recovery\n--wipe_data\n` BCB。
   - `command="bootonce-bootloader"` → **ABL 不采纳**（#701 2026-10-03/11-21 两次实测：写入读回校验通过仍普通重启）；recovery 里的 `adb reboot bootloader` 会留下 19 B 的 `bootonce-bootloader` 痕迹（#702）。
   - 清 BCB：只写头 4 KiB 全 0 是安全的（slot metadata 不在该段；实测本机头 4 KiB 全 0）。Linux 侧 `dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync`；fastboot 侧 `fastboot flash misc <4 KiB 零>`。
   - **重要推论**：`boot-recovery` 不是「固定去 recovery_b」，而是「去当前 active 槽的 recovery」。当前 active `_a` → 会启 `recovery_a`（原厂 Android recovery），不是我们的 `recovery_b`。
2. **LUN4 GPT slot metadata（`attribute byte6`）**：
   - 位定义（`android-device-layout.md` §4.3 + 12-25 dump 互证）：bit7=UNBOOTABLE、bit6=BOOT_SUCCESSFUL、bits3..5=retry 计数、bit2=ACTIVE（10:02 `boot_b=0x77` active=1、`boot_a=0x62` active=0 与 `qbootctl -a=_b` 一致；旧文档未单列 bit2）。低 1–2 位是 OEM 残留编码，不能当失败标志。
   - `qbootctl -a` / `slot-successful` / `slot-unbootable` 都读这套 GPT 属性；`qbootctl` 只报 Bootable 0/1，**看不出 retry/unbootable 位**，设备侧要读准用 `scripts/slot-attr.py show`（离线 `--image`）。
   - 这些 metadata **在 LUN4 GPT，不在 `misc` 头**（#701 注：清 `misc` 头 4 KiB 不会碰 qbootctl 计数区）。
3. **UFS boot LUN 配对（a↔LUN1 / b↔LUN2）与 GUID 合法性**：
   - `ValidateSlotGuids`：`boot_<slot>` 与 `abl_<slot>` 的 **type GUID 必须不同**；且 `UfsBootLun` 与槽配对。12-25 手改 LUN4 仍报 `Boot lun: 2 and BootableSlot: _a do not match` 即此层。
   - `fastboot --set-active=<slot>`（ABL 实现）一次做三件事：对每对 `X_a/X_b` 交换 type GUID、改 ACTIVE 位、切 UFS boot LUN 1↔2；按 AOSP 语义把目标槽设 active+successful+retry=7+清 unbootable。**复合、非幂等**（连调两次=换回；中途中断留半完成态）。历史 11-20/11-21 两次砖；12-25 单发两次成功。
   - 直接改 GPT 属性切槽无效，且 `qbootctl -s` 写要改 UFS bLun 会 `gpt_disk_commit: Invalid args`（#701）；只有 ABL fastboot `--set-active` 是实测可用的槽切换原语。
4. **失败与自动回落**：
   - 启动失败每发扣 active 槽 retry；归 0 标 UNBOOTABLE 并自动切到另一槽（r110 ~60–69 s；r128 9 次 `Booting from slot (_a)` 后回落 b）。ABL 在 b 槽失败后也会自己切 active 到 a 并清 a 的 unbootable（#487）。
   - 失败落 `logfs` 的只有 seg0 且只保留最近一次；`Reset by PSHOLD` 与正常重启同款，不能判根因；**崩溃那一发不会写进 logfs**（#577/#738、PITFALLS #387）。要取失败发记录必须在设备起来前/后第一发立即 `dd`，且不能拿「ssh 可达」当重启判据（用 `/proc/sys/kernel/random/boot_id` 变化，#939）。

### 2.3 `misc` BCB 结构与关键偏移（本机实测口径）

- `misc` = LUN0 `89992..90247`（1 MiB = 256×4096 B）；ABL 只读**头 4 KiB**。
- 头 4 KiB 当前全 0（sha `ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7`）。
- BCB 最小构造（只触发 recovery，不携带 wipe 命令）：
  - 4 KiB 全 0，`buf[0:13]="boot-recovery"`、`buf[13]=0`（32 字节 command 字段其余 0）；`recovery[]`（偏移 64 起）留空。
  - 该 4 KiB 件 sha256 = `8698abf44b69b8040dd109feefc23706f070a26932c47f2b44a835efb2b9c801`；首 32 字节 hex = `626f6f742d7265636f7665727900000000000000000000000000000000000000`。
  - 清 BCB = 4 KiB 全 0，sha 见上（`ad7facb2…`）。
- 注意 `recovery\n--wipe_data\n` 这类字符串在偏移 64 会触发 Android recovery 的 wipe 语义；我们的 `recovery_b` 是 Mu UEFI 时不会理会它，但源码纪律上仍建议 command 之外全零，避免以后 `recovery_b` 换回 TWRP/原厂 recovery 时误擦。

### 2.4 a 槽（Android）与 b 槽（Linux）现路径

- **a 槽正常路径**：`boot_a`（原厂 ZUXOS boot `b428a31d…`）+ `vbmeta_a` 自签 Flags=1（verity disabled）+ `dtbo_a` 原厂 Android DTBO（`45f51790…`）+ `super` 已修 capex（R25 §3.3-3.6）→ ABL normal boot → ZUXOS 桌面。当前 active `_a`，所以设备现在走这条。
- **b 槽正常路径**：`boot_b`（vk212 signed，d7265948）+ `vbmeta_b`（Flags=3 `906e6922…`，chain boot:3；ABL 日志会有 `Public key used to sign data rejected` 但被 Flags=3 放行）+ `dtbo_b`（`dee38066…`，magic 不合法 ⇒ 跳过 overlay）+ `linux17`（LABEL=`linux`；cmdline 里 `elden_root=LABEL=linux`；ABL 追加 `androidboot.slot_suffix=_b`、`androidboot.serialno=HA2EXB0E`、`hqsysfs.*`、`ufsffu.boot_mode=normal` 等）→ Debian forky/sid vk212。**没有任何 UEFI/EFI 变量参与**（`/sys/firmware/efi` 不存在）。
- **recovery**：`recovery_a` = 原厂恢复 `3807dd63…`；`recovery_b` = TWRP `dfaf3dde…`（当前即便写 BCB，active a 也命中 recovery_a）。
- **bootloader**：`uefi_a/b`（5 MiB×2，代次不同：a 259/2026-06-11、b 2026-05-14）、`abl_a/b`、`xbl_a/b`（LUN1/LUN2）、`imagefv_a/b`、`uefisecapp_a/b`、`toolsfv`、`uefivarstore`。**本方案不写这些固件分区**。

---

## 3. 既有 UEFI/GRUB 方案 × 12-25 盘面逐条核对

### 3.1 对照表

| PLAN 前提/动作（2026-11-21） | 2026-12-25 盘面事实 | 判定 / 必须修正 |
|---|---|---|
| 平时 ABL 直启 `boot_b`（Linux），回退 = 清 `misc` | 成立：active `_b` 时 normal boot 就是 `boot_b` vk212；`misc` 头 4K=0 | ✅ 不动 `boot_b` 的方向保留 |
| `recovery_b` ← Mu UEFI 载荷；原称「原厂 Android recovery」 | 现 `recovery_b` = **TWRP** `dfaf3dde…`（不是原厂 recovery） | ⚠ 失去 b 槽 TWRP（已备份 `pre/recovery_b.img`）；写回可恢复 |
| `vendor_boot_b` ← FAT32 ESP(4K) | 已是 **空壳 FAT32 ELDENESP**（sha `9202b2f4…`，0 文件）；原厂 vendor_boot 备份 `backup/pre-esp-flash-20261124/vendor_boot_b-before.img` `326d5c32…` | ⚠ 只需写入含文件的 ESP（`esp4k.img` sha `af97b799…` 96 MiB 4K）；不是「从原厂改造成 ESP」那么干净，需读回 |
| `dtbo_b` 全 0，不用动 | `dtbo_b` = `dee38066…`，**不是全 0**；首 4 KiB 为 0、magic 不在 0（等价假 dtbo） | ⚠ 动手前只读核首 4 字节 != `d7b7ab1e`；不要先改 `dtbo_b`；不要碰 `dtbo_a` |
| `vbmeta_b` 不用动 | `vbmeta_b` `906e6922…` Flags=3、chain 只含 `boot:3`，无 recovery/vendor_boot 描述符 | ✅ 不写 vbmeta_b；但注意 12-25 pre 未备份它（主机有 `out/vbmeta-b/vbmeta_b-flags3.img`；动手前补 dump） |
| `boot_b` 不动 | `boot_b` d7265948 是 Linux 生命线 | ✅ 全程不写；任何 UEFI 方案都不得改它 |
| `misc` 写 `boot-recovery` 进 GRUB；回退清 `misc` | active 槽 12-25 末是 **`_a`**；BCB 会启 `recovery_a` 而不是 `recovery_b` | ❌ **必须先把 active 切到 `_b`（单发 `--set-active=b` + 读回）**；否则触发打空 |
| 段 2 写两个 b 槽分区 | 设备可在 fastboot 直接写 `recovery_b` / `vendor_boot_b`；写后内容校验要回 Linux 做（fastboot 不能读内容） | 需要额外一次 Linux↔fastboot 往返或先把两件写入后正常重启回 Linux 读回；预算 #954 关机慢 |
| GRUB 菜单 = Linux + Android(a) + verity-off + reboot | 历史真机只验证过 **Linux 臂**（2026-11-16，vk192 + 守卫 + ramoops；且当时 ESP 在 LUN0 `eldenesp`/boot_a 形态）；Android 臂 U1–U5 全未验证 | ⚠ Linux 臂按新盘面重做后可作为首目标；**Android 臂首轮不要默认/不进菜单或标实验** |
| 「ESP 已有 linux17:/boot 件」 | 当前 `linux17:/boot` **空**；`/boot/grub/grub.cfg` 不存在；root LABEL=`linux` | ⚠ 需从当前 `boot_b` 解出 Image/initrd/dtb 并写入 linux17:/boot，另写 grub.cfg（用 `--label linux`） |
| 旧脚本 `esp-install-grub.sh`/`esp-put-loader.sh`/`esp-apply.sh` 默认 `/dev/sda18`/`eldenesp` | 现 `/dev/sda18` = `pstoreblk`（8 MiB，Linux 分区），没有 `eldenesp` | ❌ 不可按默认参数运行；必须 `fastboot flash vendor_boot_b` 或显式 `--esp-part /dev/disk/by-partlabel/vendor_boot_b`？注意这些脚本仍要求 `blkid TYPE=vfat` 与 mount，但默认参数危险；建议不用旧脚本，改用 host 造件 + fastboot/显式 dd |
| 11-21 `esp4k.img` 是最终可上机 ESP | 该镜像含 `EFI/BOOT/BOOTAA64.EFI`（sha `6c4724e3…`，6,971,392 B，GRUB prefix stub，内嵌 `search --label linux`）与 `grub/grub.cfg`（588 B，**旧内容用 `linux17` label，过期**） | ⚠ 可作底座，但要么在主机更新 `/grub/grub.cfg` 为当前 label/cmdline 再写，要么确认 GRUB 走内嵌 stub 而不是读该过期文件（11-21 晚探针曾怀疑默认 prefix 在 EFI/BOOT）。最稳：重打 GRUB 内嵌最终菜单，或同时放置正确的 `/EFI/BOOT/grub.cfg` 与 `linux17:/boot/grub/grub.cfg` |
| `recovery_b` 载荷用 `grubfat-build-uefi-bootimg.sh` 造 | 该脚本输出 **Android boot header v3**；本机 ABL 对 v3「接受但不跳」，PITFALLS #387/#497；可用载荷是 `uefi-repack-v2aligned.py` 的 **header v2 / base 0 / text_offset=0 / flags=0xa** 67 MB 件 | ❌ 不要用 `grubfat-build-uefi-bootimg.sh` 直接产出写 `recovery_b`；用 p69/pc2 的 67 MB v2 件 |
| 历史「p69 已可 fastboot boot」 | 11-21 晚 RAM 形态 p69 实测 **未进 BDS、ESP token=0**（`elden_bootpath=uefi` 但 `R68LOG=0`、无 ESP token）⇒ 那次是 Mu LinuxLoader 直接起内核；而 11-10 唯一 `s9:esp-ld-ok` 是 **flashed boot_a 形态**（且旧 ESP 在 LUN0） | ⚠ 不能说「p69 已证明 ESP-first」；`recovery_b`（flashed 形态）能否进 BDS/枚举 `vendor_boot_b`（LUN4）**未上机/未证实** |

### 3.2 前提/冲突/风险清单（按重要性）

**A. 槽/BCB 层面（必须先解决）**
- active `_a`：BCB `boot-recovery` → `recovery_a`（原厂），不是 `recovery_b`。必须切 active `_b`；这本身要写一次槽（history：单发可，禁连调/中断）。
- 12-25 之后 LUN4 的槽态/type GUID 已改变；10:02 的 `lun4-*.bin` 不是最终回滚表。必须重新 dump。
- 切到 `_b` 后 Android a 槽不再是「零成本直接 normal boot」当前态，但仍保留（a 槽分区/misc 均未破坏）；回 Android 需要再次单发 `--set-active=a`（或 GRUB Android 臂，未验证）。
- 若 `recovery_b` 的 Mu UEFI 启动失败，会不会消耗 b 槽 retry/标 unbootable、是否自动回 a？**未证实**（没有 recovery_b 形态样本）。所以失败预案必须包含「清 BCB + 进 fastboot 读槽属性/必要时单发 `--set-active=b`/EDL 写回 LUN4 GPT」。

**B. 写分区/ESP 层面的风险**
- `vendor_boot_b` 已不是原厂 vendor_boot；写 ESP 不涉及 `vendor_boot_a`，但写坏会丢 b 槽 ESP（无 Android b 用途，影响面=本方案）；回滚件在 `pre/vendor_boot_b.img`（空 ESP `9202b2f4`）或原厂 `326d5c32…`。
- `recovery_b` 写坏会丢 TWRP（b 槽 recovery）；回滚件 `pre/recovery_b.img`（`dfaf3dde…`）。`recovery_a` 完全不动（Android a 的恢复路径保留）。
- UEFI payload 必须 ≤ `recovery_b` 100 MiB（67 MB 件 OK），且 header v2 校验；不要用 2.4 MB `uefi-v0.img`（header v0，曾被 ABL 拒，且无 v2 base 对齐）。
- ESP 镜像必须 4096 B 扇区（`mkfs.vfat -F 32 -S 4096`）；512 B 扇区内核直接拒挂（PLAN §6 坑）。`esp4k.img` 已符合（`file` 输出 4096）。
- FAT 写后必须 `sync`+`umount` 再只读校验（`fsck.vfat -n`/整分区 sha）；禁止 dirty mount 直接断电。

**C. AVB / dtbo / 属性**
- `vbmeta_b` Flags=3 验证关闭、chain 只含 `boot`，写 `recovery_b`/`vendor_boot_b` 不破坏 AVB；`vbmeta_a` Flags=1 保持（Android a 仍 verity disabled）；不改任何 vbmeta。
- `dtbo_b` 当前合法 DTBO magic 缺失 ⇒ overlay 应跳过；若哪天 `dtbo_b` 首 4 字节变成 `d7b7ab1e`（合法 Android DTBO），ABL 会 Apply Overlay 到 Mu UEFI payload 的 DTB/内核，可能直接卡 logo/掉电（11-10 p69 在 `dtbo_a` 上正是此坑）。**门禁：写前只读 `xxd -l 4 /dev/disk/by-partlabel/dtbo_b` != `d7b7ab1e`。**
- `dtbo_a` 绝不清 0（Android a 依赖）；本方案用 `recovery_b` 而不是 `boot_a` 正是为了不碰 `dtbo_a`/`boot_a`。

**D. 历史/性能/设备窗口风险**
- Linux 关机慢：`session-c1.scope` 90 s 超时（#954），Linux 软重启到 bootloader 实测约 **186 s**；从 Linux 回 fastboot 要留 ≥180–240 s，别打断。Android→fastboot（`adb reboot bootloader` 或物理键）耗时未知但应远快于此。
- 进 fastboot 物理键组合：**音量下 + 电源**（旧文档「音量上+电源」是笔误）；长按电源 10s 可强制断电。GRUB 菜单键位：**音量上/下移动，电源键确认**（无需触摸/键盘）；但需人工看屏/拍照/按键。
- 12-25 末状态是 Android a 在线（Linux SSH/NCM 不在）；一旦切 active b/重启，系统在 Linux 与 Android/GRUB 间切换时 SSH/NCM 会断；所有 fastboot 触发、BCB 触发、GRUB 菜单选择都需要人在场。
- 禁止 `fastboot getvar all | head`（截断打死 ABL USB 栈）；本机 `fastboot fetch` 不支持；写前备份必须设备侧 `dd`/主机已有备份/EDL 读回。
- 12-25 `pre/` 备份不含 `boot_b`、`vbmeta_b`、`dtbo_b`、`linux17`：`boot_b` 另有完整同 sha 备份 `device/out/denial-step2-20261219/boot_b-rollback-vk212.img`（`d7265948…`），但 `vbmeta_b`/`dtbo_b` 需要补 dump；`linux17` 不需要全量备份（本方案只写 `/boot` 文本/文件，不动分区镜像），但需备份 `/boot` 原始状态（现为空）以便回滚。

**E. GRUB/Linux 臂的未证实项**
- 当前根 ext4 **LABEL=`linux`**，不是 `linux17`；所有旧 cfg/旧 stub 引用 `linux17` 会找不到 root。必须用 `search --no-floppy --label linux` 或用 `blkid /dev/sda17` 的 UUID。
- 当前 `linux17:/boot` 为空；需要现造 `Image`/`initrd.img`/`elden.dtb`（从当前 `boot_b` 解包，保持与 `/lib/modules/7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 同源），并用 `grub-bootfiles.sh` 时**手工改掉它生成的 `linux17` label 与 `root=LABEL=linux17`**。
- `vk212` 内核：本轮主机解包确认 `MZ`+`ARMd`（EFI stub 在）；但**未在串里找到 `overlaps the initrd`/`every zone overlaps` 守卫串**（生产 vk212 不含 pstore-ram-initrd guard，`boot-elden-pstore-guard-20261224.img` 才是测试守卫核）。当前 `boot_b` DTB 的 `ramoops@c2000000/status=disabled`（12-24 基线），所以旧 #659 的「ramoops 注册后写坏 initrd」前提不成立；**但 GRUB 菜单必须使用当前 boot_b 解出的 DTB（ramoops disabled），不要用 11 月那个 ramoops enabled 的旧 `elden.dtb`**，否则会需要守卫核而当前 vk212 没有。
- 11-16 的成功用的是 `fastboot --set-active=a` 从 `boot_a` 形态 + LUN0 ESP + 嵌入菜单 GRUB；当前计划是 `recovery_b` 形态 + LUN4 `vendor_boot_b` ESP + 外部菜单。**形态变了，判据不可横移**（PITFALLS #571）。只能把 11-16 结果当「GRUB→EFI-stub→vk 内核这条路具备可行性」的证据，不是本部署的成功证据。
- 11-21 晚 p69 RAM 形态没进 BDS，提示 **flashed 形态（写 boot/recovery 分区）与 RAM 形态的 BDS/ESP 枚举可能不同**；本方案必须用 flashed `recovery_b` 形态实测，不能用 `fastboot boot p69` 代替正式验证。

---

## 4. 「UEFI 菜单部署」分步路线（计划稿；本轮全部未执行）

> 总原则：**一次设备窗口只推进一个写面；任何读回/判据不成立立即停，不叠做，不自动重试**。每条写盘命令都需要用户另行批准；本节只是路线。
> 推荐首发形态：**只部署 Linux 菜单臂**（不把 Android a 臂放进默认菜单），先把「BCB→recovery_b(Mu UEFI)→ESP→GRUB→Linux vk212」跑通；Android 双系统主路径仍用已验证的单发槽切换（`--set-active=a/b`），或等 Linux 臂通过后再单独立项验证安卓臂。

### 4.1 P0 —— 主机侧备料与门禁（零设备）

| 步 | 动作/命令（主机） | 判据/产物 |
|---|---|---|
| P0-1 | 复核/重放 UEFI payload（首选 p69，备选 pc2）：<br>`REPACK_BASE=$PWD/device/out/uefi-20261104R21-hostdiag-r1.img bash uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh --gen p69 --mkimg-only --outdir /tmp/uefi-p69-check` | 本轮实测：`uefi-preamble69-r1.img` 67,194,880 B sha **`38202e129af58cc9d20881115de192d5f988e05e08ed50a39992a761940c4fcc`**；`assert-ok: header v2, text_offset=0, flags=0xa, shim size literal=0x400000`；FV 串 `esp blk=` / `[K] esp fs=` / `espb name=` 各 1。**注意 p69 有 PrePi 3×25s 台阶停留（约 +75 s 正常，不要误判死机）**，且带 R68 诊断信标/R54 esp-first；首次首选用它看证据；若上机走到 GRUB 但大 initrd 交接坏，再考虑 pc2（R74 memmap-appsfree）。<br>备选 pc2 本轮也已主机复核：从 `reports/artifacts/uefi-20261110R74-pc2/SM8750_EFI.fd.zst` 解压 + `uefi-repack-v2aligned.py --base device/out/uefi-20261104R21-hostdiag-r1.img` → 67,186,688 B sha **`271117f1e6b6bf45170e9e2cd1fef3b9a5897f7ded86f88506096ef8ee3298d4`**（未上机）。 |
| P0-2 | 复核 ESP 底座：`sha256sum device/out/uefi-bslot-20261121/esp4k.img`；`file`/`mcopy` 取 `EFI/BOOT/BOOTAA64.EFI` | 整镜像 96 MiB sha **`af97b799153fc5207cee83f579d03267855d6273bf0de347991656a51ffc46bd`**；FAT32 4K `ELDENESP` UUID `88D0-7871`；`BOOTAA64.EFI` 6,971,392 B sha `6c4724e3c9a8ea91c5d9fd345245e40afba6361f08801d583e2356afc05c654a`；`grub/grub.cfg` 588 B（**内容过期：用 linux17 label，需更新/替换**）。 |
| P0-3 | 生成/整理 `linux17:/boot` 三件 + `grub.cfg`（主机或设备侧 Linux 上做） | 从当前 `boot_b`（vk212）解包得到 `Image` 65,364,480 B（`MZ`/`ARMd` 已验）、`initrd.img` 64,595,425 B、`elden.dtb` 153,467 B（当前 DTB 的 ramoops@c2000000=disabled）；`grub.cfg` 用 `search --no-floppy --label linux --set=root`（或 UUID），cmdline 基于 boot_b cmdline：`console=ttyGS0,115200 console=tty0 earlycon=efifb keep_bootcon loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 root=LABEL=linux elden_root=LABEL=linux androidboot.slot_suffix=_b elden_bootmenu=grub elden_grub_token=20261225`（令牌名最终可自定）；`devicetree /boot/elden.dtb`；`initrd /boot/initrd.img`；默认项只留 Linux，另留 reboot/poweroff。**不要**直接用 `grub-bootfiles.sh` 生成的 `root=LABEL=linux17`/`--label linux17` 原样。 |
| P0-4 | QEMU 预检（AGENTS「上机先过 QEMU」） | 用 `qemu-full-chain-smoke.sh` 或等价 QEMU 配方验证：GRUB→EFI-stub→vk212 Image→initrd 解包→`Run /init`；至少验证 `grub.cfg` 语法、kernel/initrd 文件完整、menuentry 可启动。**QEMU 不能验证 Mu UEFI 的 `AllocatePages`/BDS/ESP-first 或 UFS LUN4 枚举**，不可把 QEMU 绿当设备绿。 |
| P0-5 | 写前主机容量/备份核对；决定是否接受「失去 b 槽 TWRP」与「把 active 从 a 切到 b」 | 用户明确同意后才进 P1。`device/backup/HA2EXB0E-16+512/redeploy-20261224/pre/{recovery_b,vendor_boot_b,misc}.img` 已在盘且 sha 可复核；`boot_b` 有同 sha 完整备份 `device/out/denial-step2-20261219/boot_b-rollback-vk212.img`。 |

### 4.2 P1 —— 设备侧：基线复读、切 active 到 `_b`、回到 Linux（写入=仅槽切换）

> 前置：用户在场；设备当前 Android a 槽（adb `HA2EXB0E`）或可直接物理进 fastboot。

| 步 | 动作（需批） | 读回判据 | 失败即停/回滚 |
|---|---|---|---|
| P1-1 | 只读取基线：`adb -s HA2EXB0E shell getprop ro.boot.slot_suffix`（或 fastboot `getvar current-slot`）；物理/软进 fastboot（`adb -s HA2EXB0E reboot bootloader`）；`fastboot devices` 只认 `HA2EXB0E` | 设备 = HA2EXB0E；当前 `current-slot: a`（若已是 b，跳到 P1-3）；记下 `slot-retry-count:*` / `slot-unbootable:*` | 任何 SN 不明/多设备 → 停（不得碰其他手机） |
| P1-2 | **单发** `timeout -k 5 30 fastboot -s HA2EXB0E --set-active=b` | 立即读回 `getvar current-slot` = `b`；`getvar slot-unbootable:b` = `no`；`getvar slot-successful:b` = `yes`；**不连续调用** | 若命令中断/报错/读回不符 → **停**，不重复调用；记录输出，按 §4.6 用 EDL 写回 LUN4 预备份或 `recover-lun4-slotguid.sh`（需另行批准/人工） |
| P1-3 | `fastboot -s HA2EXB0E reboot`（misc 仍 0 → ABL normal boot `boot_b`） | 等 SSH 回 `192.168.7.1`；`uname -r` = vk212；`qbootctl -a` = `_b`；`cat /proc/cmdline` 含 `androidboot.slot_suffix=_b`；`boot_id` 与切槽前不同；`boot_b` sha = `d7265948…`；`qbootctl -b`/attr 正常；`misc` 头 4K = `ad7facb2…` | SSH 90–180s 未回 → 不反复重启；物理看屏/长按；若落 fastboot，读 `current-slot` 与槽属性；若槽属性异常进 §4.6 |
| P1-4 | 在 Linux 侧**重新 dump 最终 LUN4/LUN0 GPT 双表**并备份将要写的分区与 misc：`scripts/linux-gpt-dump.sh`（或 `gpt-dump.sh`）落 `device/backup/.../uefi-deploy-20261225/`；`sha256sum` 记 `boot_b`、`vbmeta_b`、`dtbo_b`、`dtbo_a`、`recovery_b`、`vendor_boot_b`、`misc` 头 4K；读 `/boot` 目录基线（空）与 `blkid /dev/sda17`（LABEL=`linux`） | 新备份目录 sha 清单落盘；当前 boot_b=d726、vbmeta_b=906e、dtbo_b=dee38066（首 4 字节校验非 `d7b7ab1e`）、dtbo_a=45f51790（Android DTBO 原样）、recovery_b=dfaf3dde、vendor_boot_b=9202b2f4、misc 头 4K=ad7facb2；`/boot` 空；`blkid` 显示 vfat 4K `ELDENESP` | 任一 sha 不符/读不到 → 停，先对账；**不得**用 10:02 LUN4 dump 当最终回滚表 |

### 4.3 P2 —— 设备侧：写 `vendor_boot_b`(ESP) 与 `recovery_b`(UEFI)；读回

> 推荐在 P1 的 `_b` fastboot 窗口里直接做完两笔写再重启回 Linux；若想分两窗也可（每次 Linux→fastboot 预算 ≥186 s）。

| 步 | 动作（需批） | 读回判据（回 Linux 后做） | 失败即停/回滚 |
|---|---|---|---|
| P2-1 | 进 fastboot（若已在 Linux：`ssh elden-root 'sync; systemctl reboot --reboot-argument=bootloader'`，等 ≥240 s；或物理键）。确认 `current-slot: b`、`misc` 未写 | `fastboot -s HA2EXB0E getvar current-slot` = b | 未进 fastboot → 停/人工 |
| P2-2 | （若 P0-2 更新了 `grub/grub.cfg` 再重打包，使用**新** ESP 镜像并登记其 sha；否则明确知道旧 grub/grub.cfg 有过期 label 风险并先修）；**单条** `timeout -k 5 600 fastboot -s HA2EXB0E flash vendor_boot_b <esp4k.img>` | 回 Linux 后：`sha256sum /dev/disk/by-partlabel/vendor_boot_b` = 件 sha（若用原 esp4k.img = `af97b799…`）；`blkid` = vfat 4K LABEL ELDENESP UUID 88D0-7871；mount `-o ro` 或 `dd`/`mcopy` 校验 `EFI/BOOT/BOOTAA64.EFI` sha `6c4724e3…` 与文件数（若重打包则以新清单为准） | flash 报错/读回不符 → **停**，不改 recovery_b；回滚 `fastboot flash vendor_boot_b device/backup/HA2EXB0E-16+512/redeploy-20261224/pre/vendor_boot_b.img`（sha 9202b2f4；或原厂 326d5c32） |
| P2-3 | **单条** `timeout -k 5 600 fastboot -s HA2EXB0E flash recovery_b <uefi-preamble69-r1.img>`（或 pc2） | 回 Linux 后：`dd if=/dev/disk/by-partlabel/recovery_b bs=4096 count=16405 | sha256sum` 应与载荷件 sha 逐字节相同（p69=**`38202e12…`**；若 pc2=**`271117f1…`**）；再核对 `recovery_b` 分区剩余尾部未被要求（ABL 只按 boot header 读）；`recovery_a` 未变（3807dd63） | 读回不符 → 停；回滚 `fastboot flash recovery_b pre/recovery_b.img`（dfaf3dde TWRP） |
| P2-4 | `fastboot -s HA2EXB0E reboot`（**不要写 misc**；misc 仍全 0） | 回 Linux：`uname -r` vk212、`qbootctl -a` b、`boot_b` sha 仍 d726、`misc` 头 4K 仍 ad7facb2、`dtbo_b` 仍 dee38066、`slot-unbootable:b` no；读回 `vendor_boot_b`/`recovery_b` sha 如 P2-2/3 | 正常启动失败 → 停：先查槽属性/`logfs`（只读）；不写第三发；必要时按 §4.6 |
| P2-5 | 在 Linux 侧写入 `/boot` 三件与 `/boot/grub/grub.cfg`（先备份当前空 `/boot` 状态清单；如已有文件则 `cp -a` 备份）：`/boot/Image`、`/boot/initrd.img`、`/boot/elden.dtb`、`/boot/grub/grub.cfg`；同时把 ESP 内过期的 `/grub/grub.cfg` 修成当前 label/cmdline（若可通过 mount `vendor_boot_b` 写入；注意 `sync; umount; fsck.vfat -n` 或只读复核） | `sha256sum` 四件；`file`/头部断言 Image `MZ`+`ARMd`；`grub.cfg` 含 `--label linux`（不是 linux17）、`root=LABEL=linux`、`elden_root=LABEL=linux`、唯一令牌、`devicetree`/`initrd`；ESP 只读检查文件清单 + sha；`ls /boot` | 任一不符 → 停，不写 BCB；回滚删除新写 `/boot` 文件（恢复空目录）与恢复 ESP 原镜像 |
| P2-6 | 重启回正常 Linux 再做一次 QEMU/主机验证（可选）与只读复核 | 同 P2-4；`/proc/cmdline` 仍 ABL 直启（无 GRUB token，证明未触发） | — |

### 4.4 P3 —— 设备侧：写 BCB 触发 GRUB 菜单，验证 Linux 臂

> 这一步开始每次重启都可能离 Linux 一阵子；用户必须在场看屏（GRUB 菜单不能用 adb 操作）。

| 步 | 动作（需批） | 判据 | 失败即停/回滚 |
|---|---|---|---|
| P3-1 | 写 `misc` 头 4 KiB BCB `boot-recovery`（4 KiB 件 sha `8698abf4…`）：Linux 侧 `dd if=/tmp/bcb-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync`；或 fastboot `flash misc bcb-4k.bin`；读回头 4K sha/hex | 读回 = `8698abf4…`；首 32 字节 `626f6f74...`；其余头部全 0；`misc` 尾部不动 | 读回不符 → 清 BCB（4K 零）或 `fastboot flash misc <4K 零>`，停 |
| P3-2 | `sync; reboot`（普通重启；Linux 关机 ~91 s，#954，留 ≥180 s 再判；不要用 `reboot --reboot-argument=bootloader`，我们要走 normal/BCB） | 屏幕先出现 Mu UEFI 输出/信标（p69 有 3×25 s 台阶停留，~75 s 属设计）；随后出现 GRUB 菜单（gfxterm；历史键位：音量上/下移动，电源键确认）；**不是**直接回 Android、不是直接进 fastboot、不是无屏黑屏 | 240 s 内无画面/无菜单 → 停；按 §4.6 强制断电/清 BCB 回 Linux；不要连发重试 |
| P3-3 | 菜单选默认 Linux 项（或等 timeout 默认项） | 屏幕/SSH：GRUB 后内核起，`/proc/cmdline` 出现 **grub.cfg 唯一令牌**（如 `elden_bootmenu=grub` / `elden_grub_token=20261225`）且不是 ABL 直启的 cmdline；`uname -r` = vk212；`/` 挂载 `LABEL=linux`；`boot_id` 变化；SSH 通；dmesg 无 `broken padding`/`no cpio magic`；如出现 ramoops 信息应因 DTB `status=disabled` 而不注册（不应写坏 initrd） | 无令牌 = 没走 GRUB；`broken padding`/`no cpio magic` = GRUB→initrd/内存图交接失败（#659）；黑屏 = `earlycon=efifb`/fbcon 缺失或 Mu 显示问题；均按 §4.6 停 |
| P3-4 | Linux 起来后只读复核：`qbootctl -a`、`slot-attr.py show`、`boot_b` sha、`misc` 头 4K（ABL 是否清/残留 BCB）、`dtbo_b`、`recovery_b`/`vendor_boot_b` | `qbootctl -a` = b；boot_b 仍 d726；misc 头 4K 若仍非 0 则按 P3-1 清成 0 并读回；retry/成功位正常（若 retry 被扣，按 `slot-attr.py mark-successful b` 恢复，需批） | 任一异常 → 先清 BCB、确认 boot_b 未变，再处理（可用 `--set-active=b` 单发恢复槽位；若砖态走 §4.6） |
| P3-5 | 清 BCB 后 `reboot` 做「日常路径回归」：验证普通重启仍 ABL 直启 `boot_b` Linux（不经过菜单） | `/proc/cmdline` 无 GRUB 令牌，含 `androidboot.slot_suffix=_b`/ABL token；SSH/vk212 正常；`boot_id` 变化；`boot_b` sha 不变 | 失败 → 停；检查 misc 头是否已清、槽属性 |

### 4.5 P4 —— 可选：Android a 槽入口（两条路线，严格区分）

- **路线 1（已验证、推荐日常使用）**：不依赖 GRUB Android 臂。要进 Android：从 Linux 软进 fastboot（≥186 s）或 Android 侧 `adb reboot bootloader`/物理键 → **单发** `fastboot -s HA2EXB0E --set-active=a` → 读回 `current-slot: a`/`slot-unbootable:a: no` → `fastboot reboot` → ZUXOS。回 Linux 同理单发 `--set-active=b` + 读回。注意每次切槽都要 `--set-active` 单发读回；当前 a/b 两槽都能正常起（12-25 验证过 a，12-24 验证过 b）。
- **路线 2（PLAN 方案 G，实验，需用户单独裁定）**：GRUB 菜单增加 Android a 项，把 `linux17:/boot/android-a/{Image,initrd.img,dtb,cmdline}`（四件已在 `device/out/uefi-bslot-20261121/android-a/`，sha 账见该目录 `SHA256SUMS.txt`）交给 GRUB 直接起。**未闭合前置/未知量**：
  - U1 verity/vbmeta：a 槽 `vbmeta_a` 自签 Flags=1、`androidboot.veritymode=disabled` 需写进 cmdline；`vbmeta_system_a` 原厂 hashtree 尺寸不匹配被 Flags=1 绕过；
  - U2 bootconfig：`vendor_boot_a` v4 bootconfig 7 条键值是否已全搬进 cmdline（`androidboot.hardware`/`slot_suffix`/`serialno` 等）；
  - U3 arm64 GRUB 的 `devicetree`/`fdt` 模块与 `vendor_boot_a` dtb 段可用性（主机已有四件，但未真机）；
  - U4 GKI 内核 EFI-stub 在本平台 Mu UEFI 内存图下能否走到 userspace（11-15/16 的 EFI-stub 墙 + Conv 仅 ~469 MiB；pc2 R74 扩 Conv 未上机）；
  - U5 `init_boot_a` generic ramdisk + `vendor_boot_a` vendor ramdisk 拼接顺序/解压（已按 Host 造件，未真机验证）；
  - 失败影响：Android 内核/init 挂住会耗电/需长按、可能回落/需重新清 BCB；**不要在首轮 Linux 臂未稳定时做**。可先保留为「不放入首版菜单」或仅加一个 `timeout` 非默认项，单独立项。

### 4.6 失败即停与回滚路径（全场景）

| 失败现象 | 立即动作（按顺序，最小写面） | 判据/回滚点 |
|---|---|---|
| 写 `vendor_boot_b`/`recovery_b` 后正常重启不进 Linux | 物理/软件进 fastboot（若可）；读 `current-slot`/槽属性；**不重写 boot_b**；必要时 `fastboot flash vendor_boot_b pre/vendor_boot_b.img`（回空 ESP 9202b2f4 或原厂 326d5c32）与 `fastboot flash recovery_b pre/recovery_b.img`（TWRP dfaf3dde）；`fastboot reboot` 回 b 槽 Linux | 若槽属性异常/落 fastboot，见下行 |
| `--set-active` 中断/半完成态（`ValidateSlotGuids` / `BootableSlot _x does not have valid guids` / fastboot 卡死） | **停，不重复 `--set-active`**；物理长按电源 10 s；进 fastboot（音量下+电源）或 EDL（`fastboot oem edl`/人工）；用本轮 P1-4 新 dump 的 LUN4 双表 EDL 写回（`scripts/linux-gpt-apply.sh --lun 4 --apply --reset`，或 `scripts/recover-lun4-slotguid.sh` dry-run 后执行）；若 EDL `qdl reset` 报 `Command aborted`/USB 消失 → 停手，请用户物理断电 | LUN4 读回 = 本轮新 pre dump sha；`current-slot` 可读；`boot_b` sha 仍 d726 |
| BCB 触发后无 Mu 画面/无 GRUB（>240 s）或 GRUB 菜单出现但 Linux 项失败（broken padding/no cpio/黑屏） | 长按电源 10 s 断电 → 音量下+电源进 fastboot（或尝试正常启动前先清 BCB）：`fastboot flash misc <4 KiB 零>` → `fastboot reboot`；确认回到 boot_b Linux（ABL 直启）；如需回滚恢复 `recovery_b`/`vendor_boot_b`；记录屏幕现象/照片（Mu 早期唯一通道） | 清 BCB 后 `/proc/cmdline` 应回到 ABL 直启；若 b 槽失败自动回 a，则从 Android 侧进 fastboot 清 BCB + 单发 `--set-active=b`（读回） |
| GRUB/Linux 起来了但没走 GRUB（无令牌） | 判为 GRUB 未执行/读错 cfg/ESP 未被枚举；回 Linux 后清 BCB；检查 ESP 文件/GRUB 路径；不要在同窗口盲改多次 | 以 `/proc/cmdline` 令牌 + screen 照片为判据；回到 ABL 直启 Linux 基线 |
| GRUB Linux 项成功但后续重启异常/retry 被扣 | Linux 下读 `slot-attr.py show`、`qbootctl`；必要时（需批）`slot-attr.py mark-successful b` / `--set-active=b` 单发；确保 `misc` 头 4K 已清 | `qbootctl -a=b`、slot-unbootable:b=no、boot_b sha d726 |
| 想彻底撤掉 UEFI 菜单回到部署前状态 | 清 misc 4K 零；`fastboot flash recovery_b pre/recovery_b.img`（TWRP）；`fastboot flash vendor_boot_b pre/vendor_boot_b.img`（空 ESP；若要原厂 vendor_boot 用 `backup/pre-esp-flash-20261124/vendor_boot_b-before.img`）；删除/恢复 linux17 `/boot` 新写文件（初始为空）；确认 active 放回用户想要的一侧（b=Linux/a=Android，单发 `--set-active`+读回）；`boot_b` 全程未动应仍 d726 | 全部 sha 回基线（§1 表），`/boot` 空或原样，`/sys/firmware/efi` 不存在，ABL 直启 Linux |

### 4.7 哪些步骤必须人工/按键/用户批准

- **用户批准门**：P1-2（切 active 到 b，改变当前默认启动系统）、P2-2/P2-3（写 LUN4 两个分区）、P2-5（写 linux17 `/boot`）、P3-1（写 misc BCB）、P4 路线 2（GRUB Android 臂 / 任何 a 槽实验）。所有写盘前要有本轮新备份与回滚路径。
- **必须物理按键/目视**：进 fastboot 的物理兜底 = 长按电源 10 s 关机后**音量下+电源**；GRUB 菜单选择 = 音量上/下 + 电源键确认；Mu UEFI p69 阶段性黑屏/停留需看屏判读并拍照；失败后强制断电/进 fastboot；无法用 adb/ssh 代替 GRUB 输入。
- **软件入口（非物理）**：Linux→fastboot `systemctl reboot --reboot-argument=bootloader`（#712 已证可用，但 #954 预留 ≥186–240 s）；Android→fastboot `adb -s HA2EXB0E reboot bootloader`；从 GRUB 失败回 Linux 必须依赖清 BCB 后 normal boot（或物理进 fastboot 清 BCB）。

---

## 5. 备份需求与读回判据汇总

### 5.1 写前必须落盘/复核的备份

| 对象 | 现有备份 | 需补/注意事项 |
|---|---|---|
| LUN0 GPT 主/备 | `redeploy-20261224/lun0-{primary,backup}.bin`（主 `55c57bd7…`） | 本方案不写 LUN0 GPT；如需稳妥可复 dump 一次 |
| LUN4 GPT 主/备 | `redeploy-20261224/lun4-{primary,backup}.bin`（**12-25 10:02 旧态**） | **必须重新 dump 最终态**（12-25 `--set-active=a` 后 type GUID/ACTIVE 已变）；新目录存 `lun4-primary.bin`/`lun4-backup.bin` + sha |
| `recovery_b` | `pre/recovery_b.img` sha `dfaf3dde…`（TWRP），100 MiB | 可直接用作回滚；写前再读一次确认未变 |
| `vendor_boot_b` | `pre/vendor_boot_b.img` sha `9202b2f4…`（空 ESP）；`backup/pre-esp-flash-20261124/vendor_boot_b-before.img` sha `326d5c32…`（原厂） | 写前再读一次确认未变；回滚到「空 ESP」或「原厂」二选一记录清楚 |
| `misc` | `pre/misc.img`（整分区 sha `8da2a417…`，头4K `ad7facb2…`） | 写 BCB 前备份头 4K；写后读回 |
| `boot_b`（不写） | 12-25 pre 无，但 `device/out/denial-step2-20261219/boot_b-rollback-vk212.img` sha `d7265948…` 与在机相同 | 动手前 Linux 侧再 `sha256sum` 确认 = d726；可额外 dd 落当前备份 |
| `vbmeta_b`（不写） | 12-25 pre 无；主机 `device/out/vbmeta-b/vbmeta_b-flags3.img` sha `906e6922…` | 动手前 dump 一次增补备份 |
| `dtbo_b`（不写） | 12-25 pre 无；`stock-259/dtbo_b.img` sha `dee38066…` | 动手前读首 4 字节与 sha 确认；不要写 |
| `linux17:/boot` | 当前为空（12-24 基线） | 写前记录 `ls -laR /boot`；若已有文件先 `cp -a` 备份；本方案只写 `/boot` 文件不写分区镜像 |
| 主机资产 | `esp4k.img`（af97b799…）、p69 payload（38202e12…）、`android-a/` 四件 | 走之前复核 `SHA256SUMS`/sha 并复制到本轮 out 目录 |

### 5.2 关键读回判据（一页）

| 项 | 期望值 |
|---|---|
| `vendor_boot_b` 整分区 sha（若写原 esp4k.img） | `af97b799153fc5207cee83f579d03267855d6273bf0de347991656a51ffc46bd` |
| ESP 内 `EFI/BOOT/BOOTAA64.EFI` sha | `6c4724e3c9a8ea91c5d9fd345245e40afba6361f08801d583e2356afc05c654a`（若重打镜像则以新件为准） |
| `recovery_b` 前 67,194,880 B（p69） | `38202e129af58cc9d20881115de192d5f988e05e08ed50a39992a761940c4fcc`（`dd bs=4096 count=16405`） |
| `recovery_b` 若用 pc2 前 67,186,688 B | `271117f1e6b6bf45170e9e2cd1fef3b9a5897f7ded86f88506096ef8ee3298d4`（`bs=4096 count=16403`） |
| `boot_b` 整分区 sha | `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`（不变） |
| `misc` 头 4K（清 BCB） | `ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7`（全 0） |
| `misc` 头 4K（BCB `boot-recovery`） | `8698abf44b69b8040dd109feefc23706f070a26932c47f2b44a835efb2b9c801`；首 32B `626f6f742d7265636f7665727900000000000000000000000000000000000000` |
| 槽 | `current-slot: b`；`slot-unbootable:b: no`；`slot-successful:b: yes`；`qbootctl -a` = `_b` |
| GRUB 路径判据 | `/proc/cmdline` 出现 grub.cfg 唯一令牌（非 ABL 直启 cmdline）；`boot_id` 变化；`uname -r` = vk212；无 `broken padding`/`no cpio magic` |
| ESP/DTB 逻辑 | `blkid /dev/disk/by-partlabel/vendor_boot_b` = vfat 4K LABEL ELDENESP；`dtbo_b` 首 4B != `d7b7ab1e`；`vendor_boot_b` 内容文件清单与 sha 与主机镜像一致 |

---

## 6. 未解 / 未证实 / 需要用户裁定

1. **是否现在推进 UEFI 部署**：设备当前在 Android a 槽（用户可用），切到 b 会把默认系统改成 Linux（`boot_b`）；且部署 UEFI 需要写 `vendor_boot_b`、`recovery_b`、`misc`、`linux17:/boot` 四处（均需人工批准）。**需用户裁定时机与接受失去 b 槽 TWRP。**
2. **payload 选择**：p69（可复现 `38202e12…`，有 3×25s 停留/诊断信标，11-10 曾在 boot_a flashed 形态成功进 BDS/ESP）vs pc2（`271117f1…`，无停留、R74 memmap-appsfree 可能更利于 GRUB/大 initrd，但未上机）vs 重新整编干净 GRUB/菜单。**建议先 p69，失败再 pc2**；需用户确认。
3. **GRUB 菜单集成形式**：继续用 `esp4k.img` 的外置 `linux17:/boot/grub/grub.cfg`（需更新 ESP 里过期 `grub/grub.cfg` 并验证 BOOTAA64.EFI 的 prefix 行为），还是重打一个内嵌最终菜单的 GRUB（更少路径歧义、但改菜单要重打 EFI）？**未裁定。**
4. **Android a 菜单臂是否在范围**：PLAN 方案 G 的 U1–U5 一个未验证；首轮建议只上 Linux 菜单臂，Android 继续走单发 `--set-active=a/b`。若用户要「GRUB 菜单直接进 Android」，需另立实验与失败窗口。
5. **槽态/属性复读**：12-25 最终态 12-25 10:02 LUN4 dump 早于 `--set-active=a`，本轮未读设备；**真实当前 `current-slot`/`slot-*`/type GUID 必须在 P1 先只读复读**。当前报告按任务背景「active _a」与 R25 口径。
6. **备份缺口**：12-25 `pre/` 未含 `boot_b`/`vbmeta_b`/`dtbo_b`（主机有对应的 `boot_b-rollback-vk212.img`、`vbmeta_b-flags3.img`、`stock-259/dtbo_b.img`）；P1 补 dump 后才能写。
7. **当前内核的 pstore/initrd 守卫**：vk212 生产内核无 `overlaps the initrd` 守卫串，但当前 boot_b DTB 把 `ramoops@c2000000` 标 disabled（12-24 基线），理论上旧 #659 不触发；若 GRUB 使用旧 DTB（ramoops enabled）或改用新内核，必须重新评估/置入守卫核。**未上机验证当前 DTB 下 GRUB 直启 vk212 的实际 dmesg。**
8. **`recovery_b` 形态 vs `boot_a` flashed/RAM 形态差异**（PITFALLS #571）：recovery_b 的 Mu UEFI 是否进 BDS、是否枚举 LUN4 `vendor_boot_b` FAT32、失败是否扣 b 槽 retry/切回 a，全部 `[未证实]`；首上机应以屏幕/画面+Misc/槽属性/logfs 第一发取证，不把 RAM p69 结果当等价。
9. **旧脚本/SOP 过期**：`esp-install-grub.sh`、`esp-put-loader.sh`、`esp-apply.sh` 默认 `/dev/sda18`/`eldenesp`；`grub-bootfiles.sh`/`grub-arm64-standalone.sh`/旧 arming cfg 默认 `linux17` label / `root=LABEL=linux17`；`uefi-a-slot-prepare.sh` 会清 `dtbo_a`。后续若把这些脚本改成适配当前 18 项（`pstoreblk`/LABEL=linux/vendor_boot_b）是另一项主机侧脚本任务（本轮未改）。
10. **其他**：`/sys/firmware/efi` 当前不存在（GRUB 直启后内核是否会看到 EFI runtime，取决于 EFI stub 交接；判据以 cmdline 令牌+启动到 SSH 为主）；`fastboot --set-active` 仍是最脆弱写操作（历史砖），每次切槽都要人工在场与回滚备份。

---

## 7. 关键证据索引

- R25：`Android/android-aslot-redeploy-20261225.md` §1/§2/§3/§6
- 12-25 基线/备份：`device/backup/HA2EXB0E-16+512/redeploy-20261224/{lun0-primary.bin,lun0-backup.bin,lun4-primary.bin,lun4-backup.bin,pre/*}`；`device/out/phase0-redeploy-20261224/{00-baseline.txt,01-gpt-dump.log,02-partition-sha.txt,05-swap-guids-to-a.log,11-eh-set-active-a.log,21-set-active-a-ei-fixed.log}`
- 12-24 只读基线：`device/reports/artifacts/pstore-battmgr-rebase-20261224/{00-device-recon.txt,01-device-bootinfo.txt}`；`forensic/reports/pstore-uefi-grub-path-research-20261224.md`
- PLAN 与 UEFI 归档：`uefi/archive/20261219-reports-old/uefi-bslot-plan-20261121.md`、`uefi-mu-espfirst-replay-20261121.md`、`uefi-dtbo-a-rootcause-20261110.md`、`uefi-p69-flashed-and-vbmeta-20261110.md`、`uefi-espboot-r58b-success-20261108.md`
- 踩坑：`uefi/pitfalls/sessions/{76,186,191,195,276,295,304,939,577}*`、`device/pitfalls/sessions/{327,333,334}*`、`device/pitfalls/sessions/954*`（#954 关机慢）
- 脚本/主机件：`uefi/mu-silicium/scripts/{uefi-r21-p7-ladder.sh,uefi-repack-v2aligned.py}`、`uefi/grub-esp/scripts/{grubfat-build-uefi-bootimg.sh,grub-arm64-standalone.sh,grub-arm64-arming-build.sh,esp-install-grub.sh,esp-put-loader.sh,esp-apply.sh,grub-bootfiles.sh}`；`device/out/uefi-bslot-20261121/{esp4k.img,android-a/*,esp/stub-external.cfg}`；`uefi/reports/artifacts/uefi-20261110R70-p69/`、`uefi-20261110R74-pc2/`
- 设备文档：`device/docs/DEVICE/README.md` §1.7/§2.5/§4/§1.5；`Android/docs/android-device-layout.md`；`device/docs/RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md` §3
- 本轮主机只读复核（未改设备）：vk212 boot_b 解包校验、`esp4k.img` 文件提取、p69/pc2 payload 在 `/tmp` 重放校验 sha（见 §0/§4.1）
