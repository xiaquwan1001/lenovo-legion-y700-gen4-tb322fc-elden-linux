# 上机批次 D1（低风险半轮）：Android 原生 a 槽纯净基线 + UEFI/GRUB 双系统菜单 —— 只读复核、QEMU 对照与 runbook（2026-12-26）

> 性质：**本批次零设备写**（未写任何分区/GPT/boot 槽/固件、未切槽、未 fastboot 写、未重启、未 adb 写）。
> 设备动作全部包在 `device/scripts/device-lock.sh -w …` + `timeout -k 5 …` 内，经 `device/scripts/device-ctl ssh`（单条串行，禁裸 ssh 并发）。
> 未 git commit / 未 push / 未外发 / 未写草稿。唯一新增纳管文件 = 本报告。
> 一手报告：`Android/android-aslot-redeploy-20261225.md`（下称 R25）、`uefi/reports/uefi-dual-boot-survey-20261225.md`（下称 SURV）。
> 口径：`[实测]` = 本轮现读/现算；`[未解]` = 无证据；`[未证实]` = 有推断未验证；`[未上机]` = 但未做。
> 本轮证据落盘目录（不入 git）：`device/out/device-baseline-20261226/`。

---

## 0. 回执（数字先行）

1. **设备现态 = Linux b 槽在线，不是 R25 收尾的 Android a 槽** `[实测 12-26 07:47 UTC]`：`device-ctl who` → 在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden`，**active `_b`**（`qbootctl -a` + LUN4 `boot_b` byte6=`0x7f` 双证）；`/sys/firmware/efi` 不存在；`cmdline` = ABL 直启（无 GRUB 令牌）。adb 侧只有 `MDX5T20730009849`（P40pro，他人机，**禁写**）⇒ **`sys.boot_completed` 本轮不可读**（设备不在 Android）。
2. **现读与 R25 §1 / 12-25 盘面有 5 处状态差异（本轮最重要发现）** `[实测]`：active `_b`（R25 = `_a`）；`init_boot_a` = **KSU `e30ce75d…`**（R25/pre = 原厂 `e8206b81…`）；`vbmeta_a` = **KSU `vbmeta_a_root` `5d93ba43…`**（R25/pre = 自签 Flags1 `419e01ac…`）；`vendor_boot_b` = **`esp4k.img` `af97b799…`**（R25/pre = 空 ESP `9202b2f4…`）；`misc` 头 4K = **`bootonce-bootloader` `8ac9baa0…`**（R25/pre = 全 0 `ad7facb2…`）。**变更来源本轮未定位**（`device/out/device-ctl/*/cmd.log` 无 `set-active`/`flash` 记录，out/backup 亦无 12-25 20:00 之后的新件）⇒ `[未解]`，需父会话/用户确认这 4 项写操作是谁做的、是否批准过。
   - **用户裁决（2026-12-26 收尾）**：这 5 处变更是 Android + gaming 前两天混合路线（Limbus/AppSealing 反作弊探测与捕获联动）所为，**用户知情并授权**；归属/批准问题**已裁决（非未解）**。
3. **生命线全程未动** `[实测]`：`boot_b` = `d7265948…e46b41`、`vbmeta_b` = `906e6922…`、`dtbo_b` = `dee38066…`（首 4 B = `00000000` ≠ `d7b7ab1e`）、`dtbo_a` = `45f51790…`、`boot_a` = `b428a31d…`、`recovery_a` = `3807dd63…`、`recovery_b` = `dfaf3dde…`（TWRP）、`vendor_boot_a` = `326d5c32…`、`vbmeta_system_a` = `910e013b…`、`linux17` LABEL=`linux`、`/boot` 空、`super` head 512k = `12c35980…`（LP metadata 未变）。
4. **现状写 BCB `boot-recovery` 不会得到可用菜单（三个独立缺口）** `[实测/推断]`：
   - `recovery_b` 仍是 **TWRP** `dfaf3dde…`（Mu UEFI 载荷**未写**；active=`_b` ⇒ BCB 会命中它，但它是 TWRP 不是 GRUB 链）；
   - ESP（`vendor_boot_b` = `esp4k.img`）里 `EFI/BOOT/BOOTAA64.EFI`（`6c4724e3…`）内嵌 stub 是 `search --no-floppy --label linux --set=root`（label **正确**）→ 但 `linux17:/boot/grub/grub.cfg` 与 `/grub/grub.cfg` **都不存在**（`/boot` 空、`/grub` 不存在）⇒ 会打 `no grub.cfg found on $root` 并 sleep 10；
   - ESP 内 `grub/grub.cfg`（588 B）本身**过期**（`root=LABEL=linux17`/`elden_root=LABEL=linux17`，实际 LABEL=`linux`）。
   ⇒ **本轮不写 BCB 是正确处置**；先补料再谈触发。
5. **QEMU 对照 3 跑（主机，无设备）** `[实测]`：
   - 基线 `qemu-full-chain-smoke.sh`（vk188 Image + initramfs-slim）：**PASS 4/4**（12 s）；
   - 用**在机 `boot_b` 解出的 vk212 解压 Image**（`41178278…`，65,364,480 B）+ slim initrd：**PASS 4/4**（13 s）；
   - 用**未解压的 vk212 gz 内核段**（`fe91baff…`，21,499,901 B）：**FAIL 0/4**（150 s），串口原文 `error: plain image kernel not supported - rebuild with CONFIG_(U)EFI_STUB enabled.` / `error: you need to load the kernel first.`
   ⇒ **硬门禁**：GRUB 菜单里的 `/boot/Image` 必须是**解压件**（`MZ` + `ARMd`）；直接放 boot 镜像里的 gz 内核段起不来。
6. **主机只读复核** `[实测]`：`device/backup/…/redeploy-20261224/SHA256SUMS.txt` → `sha256sum -c` **4/4 OK**；`esp4k.img` = `af97b799…`（= 在机 `vendor_boot_b`）、`boot_b-rollback-vk212.img` = `d7265948…`、`vbmeta_b-flags3.img` = `906e6922…`、`stock-259/dtbo_b.img` = `dee38066…`（均与在机一致）。**旧脚本 4 个仍指向过期目标**（`esp-install-grub.sh:18 ESP=/dev/sda18`、`esp-put-loader.sh:24 ESP_PART:-/dev/sda18`、`esp-apply.sh:56 PART=eldenesp LUN=0`、`grub-bootfiles.sh:99,102` 与 `grub-arm64-standalone.sh:102` 的 `linux17`）—— 而**今天 `/dev/sda18` = `pstoreblk`（8 MiB）**，照默认参数跑 `esp-install-grub.sh` 会把 FAT 写到 `pstoreblk`。
7. **LP extents 工具可用且已现读核验** `[实测]`：`Android/scripts/l2-extract/lp_tool.py` 能吃「`super` 头 2 MiB」直接 dump（`Android/scripts/android-lpdump.py` 只按 ROM 8 段解析，不适合在机 super）。现读：`geometry metadata_max_size=65536 slot_count=3 lbs=4096`、header `v10.2`，**`system_a` 15 段、`vendor_a` 13 段、`system_ext_a` 6 段、`product_a` 12 段、`odm_a` 2 段、`system_dlkm_a` 2 段、`vendor_dlkm_a` 3 段**（另有 7 个 `*-cow`）。与 R25 §3.3 的「system_a 15 段」一致。
8. **人工门 5 项未过**（见 §6）：① 5 处状态差异的归属/继承裁决；② 是否把 UEFI 菜单推进到写盘（`recovery_b`+`/boot`+`misc`）；③ 若要验 Android 纯净基线，是否批准切回 a 槽（并处理 KSU 套件）；④ 任何设备写的用户批准 + 物理在场；⑤ 物理按键/看屏（GRUB 菜单、Mu UEFI 画面、进 fastboot）。**均需用户在場/裁决，本轮未做。**
   - **收尾更新（2026-12-26）**：① 已由用户裁决为混合路线授权动作（见 #2）；②–⑤ **用户裁决暂不做（冻结待命）**。

---

## 1. 边界与纪律（本轮实际做法）

| 项 | 做法 |
|---|---|
| 设备串行 | 每条设备命令 = `device/scripts/device-lock.sh -w 120 timeout -k 5 <预算> device/scripts/device-ctl ssh '<命令>'`；锁内嵌套由 `DEVICE_LOCK_HELD=1` 短路（`lib-device-lock.sh`），无死锁 |
| 设备动作 | 只读：`uname/hostname/boot_id/cmdline/qbootctl -a`、`sha256sum <分区>`、`dd if=<分区> bs=4/4096/512k/1M count=N \| sha256sum \| base64`、`blkid`、`ls`、`cat /proc/partitions` |
| 未做 | 无任何 `dd of=`、无 `fastboot`、无 `qbootctl -s`、无 `mount`、无 `reboot`、无 `--set-active`、无 EDL/qdl、无 `adb` 写（adb 侧只读到的设备是他人机 P40pro，未碰） |
| 锁状态 | 起手 `device-lock.sh --status` 为 **BUSY**（他人 `device-ctl who`），等锁成功后执行；收尾各次均为 `free` |
| 主机写 | 只写 `device/out/device-baseline-20261226/`（gitignored 证据）与本报告 |

---

## 2. 设备现态只读基线（2026-12-26 07:47–07:57 UTC）

### 2.1 现态读数

| 项 | 现读值 | 证据 |
|---|---|---|
| 系统/内核 | Linux（Debian）在线，`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden` | `01-recon.txt` |
| `boot_id` | `91517fe6-5c08-4653-9cf1-d60557d338dd` | 同上 |
| active 槽 | `qbootctl -a` = **`Active slot: _b`**；cmdline 含 `androidboot.slot_suffix=_b` | 同上 |
| cmdline（原文） | `console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M androidboot.verifiedbootstate=orange … androidboot.serialno=HA2EXB0E … ufsffu.boot_mode=normal androidboot.force_normal_boot=1 silent_boot.mode=nonsilent` | 同上（**无 `root=`**，root 由 initrd 按 `elden_root=LABEL=linux` 解析；**无 GRUB 令牌**） |
| `/sys/firmware/efi` | 不存在 | 同上 |
| adb 侧 | 仅 `MDX5T20730009849 device` = P40pro（他人机，禁写）；本机平板不在 Android ⇒ **`sys.boot_completed` 不可读** | `device-ctl who` 输出 |
| 块设备 | LUN0 = `/dev/sda`（472 GiB，18 项：`sda7=misc`、`sda10=super`、`sda16=userdata`、`sda17=linux17`、**`sda18=pstoreblk`(16384×512 = 8 MiB)**）；LUN4 = `/dev/sde`（4 GiB，78 项，`boot_b→sde45`） | `04-luns.txt`、`05-sda-tail.txt` |
| `linux17` | `blkid`：`LABEL="linux" UUID="f00ac2ea-259b-4021-9c22-973fd1f9de4b" TYPE="ext4" PARTLABEL="linux17"`；`/boot` **空**（0 项）；`/boot/grub`、`/grub` **不存在** | `02-partition-sha.txt`、`10-linux17-boot.txt` |
| `vendor_boot_b` | `blkid`：vfat `LABEL_FATBOOT=ELDENESP`、`UUID=88D0-7871`、`BLOCK_SIZE=4096` | `02-partition-sha.txt` |

### 2.2 分区 sha（现读 vs 12-25 基线）

| 分区 | 现读 sha256 | 12-25 `pre/` 或 R25 | 判定 |
|---|---|---|---|
| `boot_b` | `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41` | `out/denial-step2-20261219/boot_b-rollback-vk212.img` 同值 | ✅ 未动（生命线） |
| `vbmeta_b` | `906e69221701805c3d84890f80b9df59d3d13767331d87f7fe8cccdbde09678c` | `out/vbmeta-b/vbmeta_b-flags3.img` 同值 | ✅ 未动 |
| `dtbo_b` | `dee38066ce2716c528274494dfb9cae27d9386c62b8d9abadd3eb951a7beb8a6` | 同名值；**首 4 B 现读 = `00000000`**（≠ `d7b7ab1e`） | ✅ 未动，假 dtbo |
| `dtbo_a` | `45f517902d2271abe9c8bf6cab2cfa43a3126d89684fc7f956b823f03e0929a7` | `pre/dtbo_a.img` 同值 | ✅ 未动 |
| `boot_a` | `b428a31dadc5db3f91620c1f4114f5ee7702e34e0789ed9bf84a878a49898f20` | `pre/boot_a.img` 同值 | ✅ 未动 |
| `recovery_a` | `3807dd63ac74f1a090f554ef2958d12f0c4e093a8c5f05809d93b81ef59553eb` | `pre/recovery_a.img` 同值 | ✅ 未动 |
| `recovery_b` | `dfaf3dde754cd1d2bf716c2168d3dda6d760c69b10de7a0eb4891d74cd0b2a1d` | `pre/recovery_b.img` 同值（**TWRP**） | ✅ 未动（= Mu 载荷**未写**） |
| `vendor_boot_a` | `326d5c328103ac6d1284773a11f09c8524582e9c264512734d5ba9079e4b9534` | `pre/vendor_boot_a.img` 同值 | ✅ 未动 |
| `vbmeta_system_a` | `910e013bbab9ac8aed5cc3d824b411488518ccec697c21b90ae715994faef7dc` | `pre/vbmeta_system_a.img` 同值 | ✅ 未动 |
| `init_boot_b` | `5f20a1de418afd8b2c24bc6483a151821f19d62b4bf1502c2364e15b9fdce3fa` | 无 12-25 记录 | 新读数（b 槽无关） |
| **`init_boot_a`** | **`e30ce75d380f6b273f6730b127c148edc50438d91144819174113268d118c88b`** | `pre/init_boot_a.img` = `e8206b81…`（原厂） | ❌ **差异**：= `out/android-root-20261119/init_boot_ksu.img`（KSU） |
| **`vbmeta_a`** | **`5d93ba43b0e9b96876ebd1e26e6bb1830d240049ca077a7fceab8f25a20aa7bd`** | `pre/vbmeta_a.img` = `419e01ac…`（自签 Flags1） | ❌ **差异**：= `out/android-root-20261119/vbmeta_a_root.img`（AOSP testkey `2597c218`，Flags=1） |
| **`vendor_boot_b`** | **`af97b799153fc5207cee83f579d03267855d6273bf0de347991656a51ffc46bd`** | `pre/vendor_boot_b.img` = `9202b2f4…`（空 ESP） | ❌ **差异**：= 主机 `out/uefi-bslot-20261121/esp4k.img` ⇒ **ESP 已写入** |
| **`misc`（整分区 1 MiB）** | **`85094313ebd62c04d8ce35eb11ea19d48b616d54b762b98b3b6fb0a832037187`** | `pre/misc.img` = `8da2a417…` | ❌ **差异** |
| **`misc` 头 4 KiB** | **`8ac9baa0ce2f52dda6debef8f8ffb4fcd8e85d44bf05882dbcb552dd06b46881`**；前 19 B = `bootonce-bootloader` | R25 = `ad7facb2…`（全 0） | ❌ **差异**：= `bootonce-bootloader`+全 0 的理论值（本轮主机现算吻合） |
| `metadata` | `841565a2ed24425adf16bc04e88fcb1721f0ecf860da417624fff1c5e9da45da` | `pre/metadata.img` = `0aa4d38c…` | 预期差异（R25 §3.3 记录 12-25 Factory data reset 在 pre 之后） |
| `super` head 512 KiB | `12c35980e1e809dbb621c6be9dabb51cad777e18fc944bcc4ffec228a611c23d` | R25/12-20 同名值 | ✅ LP metadata 未变 |

> `misc` 头 4K = `bootonce-bootloader`：按 SURV §2.2（#701/#702）ABL **不采纳**该命令，是 `adb reboot bootloader` 留下的痕迹，**功能上无害**；但它意味着「现盘 misc 不是全 0」，任何写 BCB 前必须先清零并读回 `ad7facb2…`。
> KSU 套件的回退件在主机：`out/android-root-20261119/revert/{init_boot_a_259stock.img = e8206b81…, vbmeta_a_259stock.img = 55929c15…, vbmeta_a_flags1_selfsigned_20261118.img = 419e01ac…}`；入口 `Android/scripts/android-ksu-flash.sh --revert | --revert-preksu`（**本轮未跑**，属人工门 H4）。

### 2.3 LUN4 / LUN0 GPT 只读重 dump（本轮新落盘）

| 项 | 现读 | 说明 |
|---|---|---|
| LUN4 primary 34×4096 | `fc7dc2214725d1048ab82c840a884725a3572e2d2449f321c226763822f74102`（`lun4-primary-20261226.bin`，139,264 B） | hdr CRC **OK**、entries CRC **OK**；与 12-25 10:02 件 `03bbc836…` **不同**（预期：`--set-active` 改过） |
| LUN4 backup 34×4096（从 LBA 1048542 起，entries@1048571，hdr@1048575） | `cc96fdf5374784663c5c7ff6c157d8e16b0b697f9ee029411013c8ce19050889` | hdr CRC **OK**、entries CRC **OK**；**主备 entries 逐字节相同** |
| LUN0 primary 34×4096 | `2e132da40fa755e8a8bb2d6565472da44f85903fa4ff368365b3532f3fe7fdbb`（`lun0-primary-20261226.bin`） | 前 24,576 B 与 12-25 `lun0-primary.bin` **逐字节相同**（18 项无变化）；hdr/entries CRC **OK** |
| LUN0 backup 34×4096（从 LBA 123871198 起） | `80dc5743c94167bc7225a1190f2c141f11b92498a59222079feba5cae4a2c036` | hdr CRC **OK**、entries CRC **OK**；主备 entries 相同 |

槽属性（现读 LUN4，`slot-attr.py` 位定义：bit2=ACTIVE / bit6=SUCCESSFUL / bits3..5=retry / bit7=UNBOOTABLE）：

| 分区 | idx | LBA | attr byte6 | 解读 |
|---|---|---|---|---|
| `boot_a` | 11 | 113318..137893 | **`0x52`** | active=0、successful=1、retry=**2**、unbootable=0（12-25 10:02 = `0x62`/retry=4） |
| `boot_b` | 44 | 321824..346399 | **`0x7f`** | **active=1**、successful=1、retry=7、unbootable=0（10:02 = `0x77`） |
| `recovery_a` | 24 | 179850..205449 | `0x78` | 同 10:02 |
| `recovery_b` | 56 | 380676..406275 | `0x7f` | 同 10:02 |
| `vendor_boot_a` | 21 | 147530..172105 | `0x78` | 同 10:02 |
| `vendor_boot_b` | 54 | 356036..380611 | `0x7f` | 同 10:02 |
| `dtbo_a` | 15 | 137962..146153 | `0x4b` | 10:02 = `0x0b`（差 0x40 = successful 置位） |
| `dtbo_b` | 48 | 346468..354659 | `0x7f` | 同 10:02 |
| `abl_a` | 7 | 96518..96773 | `0x4b` | 10:02 = `0x0b` |

> `boot_a` retry 现读 2（10:02 是 4）⇒ 12-25 之后 a 槽被尝试过 2 次且未置 successful；**但 unbootable=0**，不构成 brick 风险。写前仍以本轮新 dump 为回滚基线（**不得**再用 12-25 10:02 的 `lun4-*.bin` 当回滚表，SURV §1.3）。

### 2.4 LP metadata（`super` 头 2 MiB 只读现读）

`lp_tool.py` dump 摘录（`super-head-2MiB.bin`，2,097,152 B）：

- `geometry: metadata_max_size=65536 slot_count=3 lbs=4096`；`header: v10.2 hdr_size=256`
- `system_a`: **15 段**（首段 `@872415232+11874070528`）
- `vendor_a`: **13 段**；`system_ext_a`: **6 段**；`product_a`: **12 段**；`odm_a`: 2 段；`system_dlkm_a`: 2 段；`vendor_dlkm_a`: 3 段；另有 `*_a-cow` 7 个
- 工具口径提醒：`lp_tool.py` 的 `target_data` 单位 = 512 B sector（与 R25 §3.3 的物理 LBA 换算一致），**任何 super 内写都必须按这 15/13/6 段 extents 映射**，不许按连续 LBA。

---

## 3. 主机只读复核

### 3.1 备份与在机件 sha 对账

| 主机件 | sha256 | 与在机 | 结论 |
|---|---|---|---|
| `device/backup/HA2EXB0E-16+512/redeploy-20261224/{lun0,lun4}-{primary,backup}.bin` | `SHA256SUMS.txt` `sha256sum -c` → **4/4 OK**（`lun0-primary` `55c57bd7…`、`lun4-primary` `03bbc836…`） | 两表已被后续写操作改动 | 12-25 件仍可验但**不可作现态回滚表**（本轮已落新 dump，见 §2.3） |
| `device/out/uefi-bslot-20261121/esp4k.img` | `af97b799153fc5207cee83f579d03267855d6273bf0de347991656a51ffc46bd`（96 MiB，FAT32 4K `ELDENESP`） | **= 在机 `vendor_boot_b`** | ESP 已是该件（`EFI/BOOT/BOOTAA64.EFI` 6,971,392 B `6c4724e3…` + `grub/grub.cfg` 588 B，共 2 文件） |
| `device/out/uefi-bslot-20261121/esp.img`（旧 512B 扇区件） | `f25e7c8cf0001cfa5aec7809c5b91dc787ec2bca7e08e66969c156c2bb75a848` | 未上机 | 勿用（512 B 扇区内核拒挂） |
| `device/out/denial-step2-20261219/boot_b-rollback-vk212.img` | `d7265948…e46b41` | = 在机 `boot_b` | 回滚件齐 |
| `device/out/vbmeta-b/vbmeta_b-flags3.img` | `906e6922…` | = 在机 `vbmeta_b` | 齐 |
| `device/backup/stock-259/dtbo_b.img` | `dee38066…` | = 在机 `dtbo_b` | 齐 |
| `device/out/uefi-bslot-20261121/android-a/{Image,initrd.img,dtb,cmdline.txt,initrd.cpio}` | 存在（Image 36,731,392 B 等） | 未上机 | PLAN 方案 G 的 Android a 臂物料，本轮未动 |

### 3.2 过期脚本入口（仍指向 `/dev/sda18` / `eldenesp` / `linux17`）

| 脚本 | 过期行 | 今天的后果 |
|---|---|---|
| `uefi/grub-esp/scripts/esp-install-grub.sh` | `:18 ESP=/dev/sda18` | **危险**：今天 `/dev/sda18` = `pstoreblk`（8 MiB）⇒ 会往 pstoreblk 写 FAT；且它会按「ESP 至少 8 MiB」判 |
| `uefi/grub-esp/scripts/esp-put-loader.sh` | `:24 ESP_PART=${ESP_PART:-/dev/sda18}` | 同上，必须显式覆盖 `ESP_PART=/dev/disk/by-partlabel/vendor_boot_b` 或干脆不用 |
| `uefi/grub-esp/scripts/esp-apply.sh` | `:56 PART=eldenesp LUN=0` | LUN0 今天没有 `eldenesp`（18 项第 17 项是 `pstoreblk`）⇒ 必失败/打错；不要用 |
| `uefi/grub-esp/scripts/grub-bootfiles.sh` | `:99,107 search --label ... linux17`；`:102,109 root=LABEL=linux17` | 生成的 cfg **找不到 root**（实际 LABEL=`linux`），且它按 `/boot/Image` 直拷（若是 gz 内核段则撞 §4 硬门禁） |
| `uefi/grub-esp/scripts/grub-arm64-standalone.sh` | `:102 search --no-floppy --label --set=root linux17` | 重打 stub 会生成 `label linux17` 版本（现役 ESP 的 stub 已改成 `--label linux`，别用旧版重打） |

> 结论：**本轮不改这些脚本**（属另一项主机侧任务，SURV §6 #9）；runbook 只用「主机造件 + 设备侧只读/显式路径」的写法。

### 3.3 现役 ESP 的引导事实（主机只读解件 + 设备只读）

`esp4k.img`（= 在机 `vendor_boot_b`）内 `EFI/BOOT/BOOTAA64.EFI` 的内嵌 early script（主机 strings 摘录）：

```
set timeout=10
search --no-floppy --label linux --set=root
echo "root=$root"
if [ -f /boot/grub/grub.cfg ]; then configfile /boot/grub/grub.cfg
elif [ -f /grub/grub.cfg ]; then configfile /grub/grub.cfg
else echo "no grub.cfg found on $root"; sleep 10
```

- stub 的 `search` 用的 **`--label linux`（正确）**；
- `root=$root` 指向 ext4 根（LABEL=`linux`）⇒ 后续两条路径看的是 **ext4 根上的** `/boot/grub/grub.cfg` 或 `/grub/grub.cfg` —— 现读**都不存在**（`/boot` 空、`/grub` 不存在）；
- ESP 内 `/grub/grub.cfg` 只有在 `root` 指向 ESP 时才被读；它内容也过期（`root=LABEL=linux17`）。

### 3.4 `boot_b` 在机件解包（主机只读，供 runbook 物料）

`boot_b`（`d7265948…`）解包（`device/scripts/mkbootimg.py` `read_image`）：

| 段 | 大小 | 备注 |
|---|---|---|
| header | v2，page 4096 | cmdline = `… elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M `（ABL 另追加 `androidboot.*`/`hqsysfs.*`） |
| kernel | **21,499,901 B**，`1f 8b` = **gzip**，`sha256 fe91baff…` | **解压后 65,364,480 B**，`MZ`+`ARMd`，`sha256 411782781119f20d2753f16a63f4f7022c63ec40896ee47133bf6df0b729eddf` |
| ramdisk | 64,595,425 B | = 12-25 报告同值 |
| dtb | 153,467 B | `ramoops@c2000000` 节点 `status="disabled"`（本轮 `fdtget`/字节核对，R25/SURV 口径一致） |

---

## 4. QEMU 对照（主机，AGENTS「上机先过 QEMU」）

命令与结果（`device/scripts/qemu-full-chain-smoke.sh`，判据 J1 `Linux version` / J2 `EFI v2` / J3 `Run /init` / J4 `simpledrm fbcon`）：

| # | 输入 | 结果 | 用时 |
|---|---|---|---|
| Q1 | 默认 `device/out/vk188-bootfiles/Image` + `device/out/initramfs-slim.cpio.gz` | **PASS 4/4** | 12 s |
| Q2 | `device/out/device-baseline-20261226/boot_b-vk212/Image.decompressed` + slim initrd | **PASS 4/4** | 13 s |
| Q3 | `…/boot_b-vk212/Image`（未解压 gz 内核段）+ slim initrd | **FAIL 0/4** | 150 s（上限） |

Q3 串口原文（`device/out/device-baseline-20261226/qemu-gz-fail-serial.log`）：

```
error: plain image kernel not supported - rebuild with CONFIG_(U)EFI_STUB enabled.
error: you need to load the kernel first.
  Failed to boot both default and fallback entries.
```

QEMU 能证/不能证（写进判据，避免误当设备绿）：

- **能证**：AAVMF→GRUB→EFI-stub→`Image`（解压件）→initrd→`/init` 的通用链；GRUB 对「gz 内核段」的处理是**报错不加载**。
- **不能证**：Mu UEFI（`recovery_b` 载荷）的 BDS/ESP-first/LUN4 枚举、本机 DTB（`devicetree /boot/elden.dtb` 行在 QEMU virt 上无意义）、UFS 槽/BCB 行为、`ttyGS0`/efifb 输出。全部 `[未上机]`/`[未证实]`。

---

## 5. Runbook（可执行；每步含写前备份与读回判据）

> 纪律：设备命令一律 `device/scripts/device-lock.sh -w <预算> timeout -k 5 <秒> …`；写盘前每窗**先只读复读**、写后**读回**，不符即停、不叠做、不自动重试。
> **本节全部写动作都需用户另行批准**；本轮零执行。

### P0（零设备）主机备料 —— 现状已完成 / 待做

| 步 | 内容 | 现状 |
|---|---|---|
| P0-1 | QEMU 对照（§4） | ✅ 本轮已做（Q1/Q2 PASS，Q3 定门禁） |
| P0-2 | 从在机 `boot_b` 解出 `/boot/{Image,initrd.img,elden.dtb}` | ✅ 本轮已在 `device/out/device-baseline-20261226/boot_b-vk212/`（**Image 必须用 `Image.decompressed`，sha `41178278…`**；若要走 GRUB，`initrd.img` 与 `elden.dtb` 亦取自同源 boot_b） |
| P0-3 | 写 `linux17:/boot/grub/grub.cfg`（新 cfg，§P2） | ⏳ 待批（含写） |
| P0-4 | 决定 Mu UEFI 载荷（p69 `38202e12…` vs pc2 `271117f1…`） | ⏳ `[未上机]`（SURV §6 #2 建议先 p69）；本轮未重放 |
| P0-5 | 修/换 ESP 内过期 `grub/grub.cfg`（或确认走 ext4 侧 cfg 后忽略） | ⏳ 待批 |

**准备稿内容（本轮已拟定，未落盘到设备）**：

`grub.cfg`（放 `linux17:/boot/grub/grub.cfg`；**不要**用 `grub-bootfiles.sh` 原样生成）：

```
set timeout=10
set default=0
insmod all_video
insmod gfxterm
terminal_output gfxterm
menuentry "Elden Linux (root LABEL=linux, vk212)" {
  search --no-floppy --label linux --set=root
  linux /boot/Image console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux crashkernel=640M elden_bootmenu=grub elden_grub_token=20261226
  initrd /boot/initrd.img
  devicetree /boot/elden.dtb
}
menuentry "Reboot" { reboot }
menuentry "Power off" { halt }
```

要点：`--label linux`（不是 linux17）；cmdline **镜像 ABL 现役 cmdline**（无 `root=`，`elden_root=LABEL=linux`，含 `crashkernel=640M`）；加唯一令牌 `elden_bootmenu=grub elden_grub_token=20261226` 作「确实走了 GRUB」判据；`/boot/Image` 必须是解压件。

### P1（只读基线 + 写前备份；本窗可做，无需写）

```bash
# 全部在 device-lock 下，只读；落 device/backup/HA2EXB0E-16+512/uefi-deploy-20261226/
device/scripts/device-lock.sh -w 300 timeout -k 5 240 device/scripts/device-ctl who
# 新 GPT 双表（本轮已落，写前再落一次带时间戳目录即可）
dd if=/dev/sde bs=4096 count=34 | base64 ; dd if=/dev/sde bs=4096 skip=1048542 count=34 | base64
dd if=/dev/sda bs=4096 count=34 | base64 ; dd if=/dev/sda bs=4096 skip=123871198 count=34 | base64
# 将写对象与判据件
sha256sum /dev/disk/by-partlabel/{boot_b,vbmeta_b,dtbo_b,dtbo_a,recovery_b,vendor_boot_b,misc,linux17}
dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 | sha256sum
dd if=/dev/disk/by-partlabel/dtbo_b bs=4 count=1 | od -An -tx1   # 必须 != d7 b7 ab 1e
ls -la /boot ; ls -la /boot/grub /grub 2>&1
```

**本轮实测判据值（照抄即可对账）**：`boot_b d7265948…`、`vbmeta_b 906e6922…`、`dtbo_b dee38066…`、`dtbo_a 45f51790…`、`recovery_b dfaf3dde…`、`vendor_boot_b af97b799…`、`misc 头4K 8ac9baa0…`（`bootonce-bootloader`，**写 BCB 前须清成 `ad7facb2…`**）、`blkid linux17` → `LABEL=linux`。
失败停：任一 sha 不符/读不到 ⇒ 先对账，不写。

### P2（写 `linux17:/boot` 三件 + `grub.cfg`；需批）

1. 设备侧先按 P1 复读判据；`/boot` 现为空 ⇒ 记录 `ls -laR /boot` 作回滚（删新写文件即回空）。
2. 用 `device-ctl put`（scp + 两侧 sha256 + 原子 mv，禁 `ssh 'cat > f'`）推四件：`/boot/Image`（`41178278…`，65,364,480 B，`MZ`+`ARMd`）、`/boot/initrd.img`、`/boot/elden.dtb`（153,467 B）、`/boot/grub/grub.cfg`（§P0 稿）。
3. 读回判据：`sha256sum /boot/{Image,initrd.img,elden.dtb,grub/grub.cfg}` 与主机同源件一致；`head -c 2 /boot/Image` = `MZ`；`fdtget /boot/elden.dtb /soc/ramoops@c2000000 status` = `disabled`；`grep -c 'label linux' /boot/grub/grub.cfg` ≥ 1 且 `grep -c linux17 /boot/grub/grub.cfg` = 0。
4. 失败停：任一不符 ⇒ 删新写文件回空 `/boot`，不写 BCB。

### P3（写 `recovery_b` = Mu UEFI 载荷、`vendor_boot_b` = 定稿 ESP；需批，需 fastboot + 人工在场）

前置：`current-slot` = `b`（现态已是）；`recovery_b` 现为 TWRP `dfaf3dde…`（写后会失去 b 槽 TWRP，回滚件 `pre/recovery_b.img`）；`vendor_boot_b` 现 = `esp4k.img af97b799…`（若 ESP 内 `grub/grub.cfg` 需更新，重打包后登记新 sha）。

```bash
# 单条、单发、各自读回；进 fastboot 走 lib-soft-bootloader（#954 关机慢，预算 >=186–240 s）
timeout -k 5 240 ssh root@192.168.7.1 'sync; systemctl reboot --reboot-argument=bootloader'
timeout -k 5 30 fastboot -s HA2EXB0E getvar current-slot          # 必 = b
timeout -k 5 600 fastboot -s HA2EXB0E flash recovery_b <uefi-payload.img>   # p69=38202e12… / pc2=271117f1…
timeout -k 5 600 fastboot -s HA2EXB0E flash vendor_boot_b <esp4k-final.img>
timeout -k 5 30 fastboot -s HA2EXB0E getvar current-slot          # 仍 = b
timeout -k 5 30 fastboot -s HA2EXB0E reboot
```

读回（回 Linux 后，只读）：`dd if=/dev/disk/by-partlabel/recovery_b bs=4096 count=16405 | sha256sum` = 载荷 sha；`sha256sum /dev/disk/by-partlabel/vendor_boot_b` = 新 ESP sha；`sha256sum boot_b` 仍 `d7265948…`；`misc` 头 4K 未被写（P4 才写）。
失败停：flash 报错/读回不符 ⇒ 不写第三发；回滚 `fastboot flash recovery_b pre/recovery_b.img`（`dfaf3dde…`）/`flash vendor_boot_b pre/vendor_boot_b.img`（`9202b2f4…` 空 ESP）或原厂 `backup/pre-esp-flash-20261124/vendor_boot_b-before.img`（`326d5c32…`）。

### P4（写 `misc` 头 4 KiB BCB 触发菜单；需批 + **必须人在场看屏**）

1. 写前：把当前 `misc` 头 4K 备份（= `8ac9baa0…`，`bootonce-bootloader`）；清零判据 `ad7facb2…`。
2. 写 BCB（只写头 4K）：
   ```bash
   # 4K 件：buf[0:13]="boot-recovery"，其余全 0（sha 8698abf4…）
   dd if=/tmp/bcb-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync
   dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 | sha256sum   # 必 = 8698abf44b69b8040dd109feefc23706f070a26932c47f2b44a835efb2b9c801
   ```
3. `sync; reboot`（普通重启；Linux 关机 ~91 s，预算 ≥180 s）。看屏判据：Mu UEFI 输出/信标（p69 有 3×25 s 台阶停留，~75 s 属设计）→ GRUB 菜单（**音量上/下移动，电源键确认**，无触摸/键盘）。
4. 选 Linux 项后判据：`/proc/cmdline` 出现 `elden_bootmenu=grub`+`elden_grub_token=20261226`（且不是 ABL 直启 cmdline）；`uname -r` = vk212 UTS；`boot_id` 变化；SSH 通；dmesg 无 `broken padding`/`no cpio magic`。
5. 回滚/收尾：清 BCB（4K 零，`ad7facb2…`）→ 普通重启回 ABL 直启 `boot_b`（判据：cmdline 无 GRUB 令牌、含 `androidboot.slot_suffix=_b`）；`qbootctl -a` 仍 `_b`；`slot-attr.py` 复读 `boot_b` byte6 未被扣成 unbootable（若被扣：`slot-attr.py mark-successful b`，需批）。
6. 失败停：240 s 无画面/无菜单 → 长按电源 10 s 断电 → 音量下+电源进 fastboot → `fastboot flash misc <4 KiB 零>` → `fastboot reboot`；不要连发重试。

### P5（Android a 槽纯净基线，见 H4；本轮未做）

- 现态 a 槽**不是**纯净 stock：`init_boot_a` = KSU `e30ce75d…`、`vbmeta_a` = KSU `5d93ba43…`。若要「原厂纯净 a 槽基线」需先裁决 KSU 去留：
  - 去 KSU 回 stock：`Android/scripts/android-ksu-flash.sh --revert`（刷 `revert/init_boot_a_259stock.img e8206b81…` + `revert/vbmeta_a_259stock.img 55929c15…`，Flags=0 verity 开）或 `--revert-preksu`（回 11-18 selfsigned Flags1 `419e01ac…`）。
  - R25 §6 #1 的 `vendor_a` 3 个 debug 块（强制 adb）**仍在 super 内**（上轮记录，本轮未复验）⇒ 要完全 stock 需按 §2.4 的 `vendor_a` **13 段 extents** 映射回写，不是连续 LBA。
- 验证 Android 侧还需切槽回 a（`qbootctl -s a` 首选，SURV/route-plan 口径；或单发 `fastboot --set-active=a` + 立即读回；禁连调/禁中断），切槽会断 SSH。

---

## 6. 人工门清单（本轮全部未过；需用户裁决/在场/看屏）

| # | 门 | 需要谁/什么 | 具体动作与证据判据 |
|---|---|---|---|
| **H1** | **现态 5 处差异归属**（active `_b`、KSU `init_boot_a`+`vbmeta_a`、`vendor_boot_b`=esp4k、`misc`=`bootonce-bootloader`） | 用户/父会话书面确认 | 需回答：这些写操作是否已批准？a 槽 KSU 套件是保留还是回退？misc 的 `bootonce-bootloader` 是否清？**未答前本批次不推进任何写** |
| **H2** | **UEFI/GRUB 菜单推进**（写 `recovery_b` = Mu 载荷 + 写 `linux17:/boot` 四件 + 写 `misc` BCB） | 用户批准 + 物理在场 | 三条独立缺口已实测（§0 #4）：`recovery_b` 仍 TWRP；`/boot` 空且 `/grub` 不存在；ESP 内 cfg 过期。先 P0/P2 补料再批 P3/P4 |
| **H3** | **切槽**（任一方向：b→a 验 Android 基线 / a→b 回 Linux） | 用户批准 + 物理在场 | 判据：`qbootctl -a` 读回 + LUN4 byte6 复读；切槽断 SSH（Linux 在线期间）。历史两次 `--set-active` 砖；禁连调/禁中断 |
| **H4** | **Android a 槽纯净基线** | 用户裁定 KSU 去留 + 批准写 | `--revert`/`--revert-preksu` 走 fastboot（写 `init_boot_a`/`vbmeta_a`）；super 内 `vendor_a` 3 debug 块回写须按 LP 13 段 extents；回退件与判据见 §2.2/§5-P5 |
| **H5** | **物理看屏/按键** | 用户在场 | GRUB 菜单：音量上/下移动、电源键确认；进 fastboot：长按电源 10 s 关机后音量下+电源；Mu UEFI 画面需拍照取证（adb/ssh 无法替代） |
| **H6** | **时间预算/窗口** | 用户场馆窗口 | Linux 关机 ~91 s（#954），软重启进 bootloader 预算 ≥186–240 s（SURV §2.2）；Android a 槽不在线时 `adb reboot bootloader` 不可用 |

---

## 7. 未做 / 未解 / 未证实

**未做（本轮刻意不做）**：任何分区/GPT/boot 槽/固件写；切槽；`fastboot`；EDL/qdl；`adb` 写（他人机 P40pro 未碰）；`recovery_b` 写 Mu 载荷；`/boot` 落地；`misc` 清 BCB/写 BCB；脚本修改（过期脚本仅登记）；`git commit/push`；外发；草稿。

**未解**：
1. 五处状态差异的**操作来源**（无 `device-ctl` 记录、无 12-25 20:00 后新件）；`[未解]`。
2. `vendor_a` 3 个 debug adb 块是否仍在 super（R25 §6 #1 记录「暂留」；本轮未复验）`[未解]`。
3. `misc` 尾部内容为何非全 0（整分区 sha `85094313…`，ABL 只看头 4K）`[未解]`，功能上不影响（SURV §2.2）。
4. `boot_a` retry 从 4 → 2 的 2 次尝试归因 `[未解]`（unbootable=0，不构成砖风险）。

**未证实/未上机**：
1. `recovery_b` = Mu UEFI 载荷（p69/pc2）在 flashed 形态能否进 BDS、是否枚举 LUN4 `vendor_boot_b` FAT32（SURV §6 #8）`[未上机]`。
2. GRUB 菜单（音量上/下 + 电源）在本机屏上可用性、`earlycon=efifb` 显示 `[未上机]`。
3. 现役 ESP `BOOTAA64.EFI`（`6c4724e3…`，6,971,392 B）与 QEMU 现搭 GRUB（`dffd1939…`，7,262,208 B）不是同一件：QEMU 的「gz 内核段 FAIL」在现役 stub 上是否同款报错 `[未证实]`（判据取「必须用解压件」这条保守门禁）。
4. Android a 臂（PLAN 方案 G）U1–U5 全部 `[未上机]`（SURV §4.5）。

---

## 8. 证据索引

- 设备只读原始读数：`device/out/device-baseline-20261226/{01-recon.txt,02-partition-sha.txt,03-misc-bcb.txt,04-luns.txt,05-sda-tail.txt,09-aslot-sha.txt,10-linux17-boot.txt}`
- GPT 现读件：`device/out/device-baseline-20261226/lun{0,4}-{primary,backup}-20261226.bin`（sha 见 §2.3）
- LP metadata：`device/out/device-baseline-20261226/super-head-2MiB.bin` + `Android/scripts/l2-extract/lp_tool.py … dump`
- `boot_b` 解包件：`device/out/device-baseline-20261226/boot_b-vk212/{Image,Image.decompressed,initrd.img,elden.dtb}`
- QEMU Q3 串口：`device/out/device-baseline-20261226/qemu-gz-fail-serial.log`
- 备份基线：`device/backup/HA2EXB0E-16+512/redeploy-20261224/{SHA256SUMS.txt,pre/*}`
- 一手报告：`Android/android-aslot-redeploy-20261225.md`、`uefi/reports/uefi-dual-boot-survey-20261225.md`、`Android/reports/route-plan-20261220-zuxos.md`
- 脚本入口：`device/scripts/{device-ctl,device-lock.sh,qemu-full-chain-smoke.sh,slot-attr.py,slot-switch.sh}`、`Android/scripts/android-ksu-flash.sh`、`uefi/grub-esp/scripts/{esp-install-grub.sh,esp-put-loader.sh,esp-apply.sh,grub-bootfiles.sh,grub-arm64-standalone.sh}`
