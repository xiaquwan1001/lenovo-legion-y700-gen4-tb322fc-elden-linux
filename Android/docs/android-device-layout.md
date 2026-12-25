# 原生 Android 设备 / 分区 / 槽位 / 双系统布局（Android 侧摘要）

> **本文件 = Android 侧摘要，非权威源**。权威源见 `README.md` 的 SSOT 表；本文件任一数字与 `device/docs/DEVICE/README.md`（下称 DEVICE）、`device/docs/RUNBOOK-BRINGUP/*`（下称 RUNBOOK/GPT-MINIMAL）冲突时，**以 DEVICE/RUNBOOK 为准**。
> 写盘/动表前一律**现 dump 现查**：`python3 scripts/gpt-surgery-tb322fc.py list`、`scripts/gpt-dump.sh`、`scripts/partlun.py`。本文件不替代它们。
> 状态词只用「未解 / 未证实 / 未上机」；实测日期附在行内。

---

## 1. 设备身份（一份口径）

| 项 | 值 | 源 |
|---|---|---|
| 机型 | Lenovo Legion Tab **Y700 四代** = **TB322FC** = 代号 **elden** = `elden_prc_wifi`（国行 WiFi） | DEVICE §1 |
| SoC / 存储 | **SM8750P**；UFS 4.0（**LUN0 = `/dev/sda`**、**LUN4 = `/dev/sde`**，**扇区 4096 B**）；TF 卡 `sdhci-msm`（有写丢失 bug） | DEVICE §1 |
| 原厂 build | `TB322FC_CN_OPEN_USER_Q00041.1_W_ZUXOS_1.5.10.259_ST_260611`（Android 16） | DEVICE §1 |
| BL / AVB | 已解锁（`verifiedbootstate=orange`、`veritymode=disabled`）；`boot` 是 **chained AVB**：自签必须 AOSP testkey（sha1 `2597c218`）+ rollback `1738713600` + 3 条 prop，缺任一被 ABL 拒 | DEVICE §1 |
| 单元台账 | **U1** `HA2ABH62`（12+256，a 槽 stock+root，mainline 需重做手术）；**U2** `HA2EXB0E`（16+512，a 槽 BL 解锁 stock 259，b 槽 mainline 持久直启，`recovery_b` 为 TWRP） | DEVICE §2.2 |
| Android 地址 | Android 槽走 `adb`（SN `HA2EXB0E` / `51318dc0`）；Linux 槽走 `ssh root@192.168.7.1`（USB-NCM）。**现态唯一判据 = `device/scripts/device-ctl who`** | DEVICE §1 / §1.6 |
| 面板按键（物理键） | 进 fastboot = **音量下 + 电源**（用户实操；早期写「音量上」是笔误）；GRUB/UEFI 菜单 = 音量上/下移动、电源确认 | `device/pitfalls/sessions/333-…` #701（11-24 更正）、DEVICE §1.5 |

---

## 2. 六个 UFS LUN 总览

> 本机 **6 个 UFS LUN，每 LUN 一张独立 GPT**，而 Linux 分区命名空间是**全局**的 ⇒ `by-partlabel` / 硬编码 `/dev/sde` 都可能命中错 LUN（判据见 `../pitfalls/android-native-pitfalls.md` SL-16）。

| LUN | 设备 | 分区数 | 合计占用 | 性质 | 源 |
|---|---|---|---|---|---|
| **0** | `/dev/sda` | **18** | 472.0 GiB | 用户数据 + Android 容器（`super`/`userdata`）+ 身份/元数据 + Linux 根 `linux17` + `eldenesp` | GPT-MINIMAL §1 |
| **1** | — | 5 | ~4 MiB | `xbl_a` 引导 LUN（**与 a 槽绑定**） | GPT-MINIMAL §1/§2.4 |
| **2** | — | 5 | ~4 MiB | `xbl_b` 引导 LUN（**与 b 槽绑定**） | GPT-MINIMAL §1/§2.4 |
| **3** | — | 3 | 1.2 MiB | `cdt` / `ddr` / `ALIGN_TO_128K_1` | GPT-MINIMAL §2.5 |
| **4** | `/dev/sde` | **78** | 1.6 GiB | 全芯片固件 A/B + boot 链（`boot_*`/`dtbo_*`/`vbmeta_*`/`recovery_*`/`uefi_*`/`abl_*`）+ `devinfo`/`uefivarstore`/`logfs` | GPT-MINIMAL §1/§2.3 |
| **5** | — | 5 | 12.3 MiB | modem NV（`modemst1/2`、`fsg`、`fsc`、`ALIGN_TO_128K_2`） | GPT-MINIMAL §2.6 |

- 两槽的**引导固件代次不同**（DEVICE §1.1 2026-11-01 EDL 实测台账）：`uefi_a`/`abl_a`/`xbl_a`/`xbl_config_a` = 官方 259（**Jun 11 2026**，UEFI `6.0.260611`）；`uefi_b`/`abl_b`/`xbl_b` = 上一版（**May 14 2026**，UEFI `6.0.260514`）。
- `devinfo` 正常值 = `ANDROID-BOOT!` + `u.1.1.1`（`is_unlocked / is_unlock_critical / is_charger_screen_enabled` 三个标志位），**不是**故障点，别清。

---

## 3. LUN0 —— 18 项 GPT（双系统边界）

### 3.1 LUN0 条目与归属（18 项）

| 分区 | 大小 | 归属/用途 | 证据强度/备注 |
|---|---|---|---|
| `proinfo` | 3 MiB | 出厂产品信息（机型/区域/序列相关） | 官方 `rawprogram` `filename=""` **不刷** ⇒ 唯一副本 |
| `lenovolock` | 512 KiB | Lenovo 区域锁/解锁状态 | 官方包留空不刷 ⇒ 唯一副本 |
| `lenovocust` | 300 MiB | Lenovo 定制分区（区域配置/定制件） | 设备侧现网值才是「该机」的 |
| `lenovoraw` | 16 MiB | Lenovo raw 配置（解锁/区域相关） | 官方包会写，但现网值唯一 |
| `ssd` | 8 KiB | TEE 安全存储描述符 | 官方留空不刷 |
| `persist` | 32 MiB | 传感器/射频/触控校准 | 官方留空 ⇒ 唯一副本（`backup/<SN>/unique/` 已 dump） |
| `misc` | 1 MiB | **BCB**（ABL 每次启动读；`bootonce-bootloader`/`boot-recovery`/`boot-fastboot`） | 必留；ABL 只看头 4 KiB（本机头 4 KiB 本来就全零） |
| `keystore` | 512 KiB | keymaster/TEE 密钥材料 | 官方留空不刷 |
| `frp` | 512 KiB | 工厂重置保护状态 | ABL/UEFI 会读 |
| `super` | 22.00 GiB | Android 动态分区容器（`system`/`vendor`/`product`/`odm`/`system_ext`/`*_dlkm`，逻辑分区在 LP 内） | 见 §5 |
| `vbmeta_system_a` / `vbmeta_system_b` | 各 64 KiB | Android system 的 AVB 链节点（**不带槽后缀描述符**） | 官方件 fingerprint = `ZUXOS_1.5.10.259_260611_PRC` |
| `metadata` | 64 MiB | Android 加密/apex 元数据（init 第二阶段用） | 「双清」会格式化它 |
| `rawdump` | 256 MiB | Android ramdump 落盘 | — |
| `pstoredump` | 128 MiB | Android pstore 落盘（Linux 用 ramoops 保留内存，不用此分区） | `327-…` #695 实测前 64 MiB 无可打印字符 |
| `userdata` | 256.75 GiB | Android `/data`（`fastboot -w` 只擦它 + `metadata`） | **边界见 §3.2** |
| `linux17` | 192.0 GiB（§3.3 实测）/ 契约表写 193.00 GiB（§1.7） | **Linux 根**（ext4，`/dev/sda17`，`boot_b` cmdline `elden_root=LABEL=linux`） | 口径差见 §3.2 |
| `eldenesp` | 512 MiB | ESP（EFI System，`/dev/sda18`，idx17；2026-11-08 尾部空闲区纯追加） | 内装 GRUB/Loader/`\boot\boot.img` 等（现役件只读 DEVICE §1.1） |

**必留/可回收口径**：`misc`/`devinfo`/`persist`/`proinfo`/`lenovolock`/`lenovoraw`/`ssd`/`keystore`/`frp` 必留；`boot_a`/`dtbo_a`/`recovery_a` 属 A/B 回退槽保留（回退价值 > 1 GiB）。GPT-MINIMAL 的 `minimal-v1` 是**另一套方案**（LUN0 18→10 项、单 `linux` 472 GiB 覆盖原 `super` 起点）——**与当前 18 项双系统布局不并存**，走那套前先读 `GPT-MINIMAL-DESIGN.md` §4 P2（`linux` 覆盖 `super` ⇒ Android a 槽不再可起）。

### 3.2 LBA 边界（4096 B 扇区）

| 段 | LBA 区间 | 大小 | 源 |
|---|---|---|---|
| `super` | `90504 .. 5857671` | 22.00 GiB | DEVICE §1.7 |
| `vbmeta_system_a/b`、`metadata`、`rawdump`、`pstoredump` | `5857672 .. 5972391` | ~0.5 GiB | DEVICE §1.7 |
| `userdata` | `5972392 .. 73277434` | 256.75 GiB | DEVICE §1.7 / §2.5 |
| `linux17` | `73277435 .. 123609082`（§2.5/§3.3 实测，192.0 GiB；2026-10-31 删 `linux18` 后并回） | — | DEVICE §2.5 / §3.3 |
| `eldenesp`（idx17） | `123609088 .. 123740159` | 512 MiB | DEVICE §2.5 |
| 主表 / 备表 | 主表 `LBA0..5`；`backup_lba`（U2 = `123871231`）起 6 LBA | — | DEVICE §2.5 |

> **口径差（已登记，写前必须现 dump）**：DEVICE §1.7 契约表把 `linux17` 写到 `..123871226`（193.00 GiB），而 §2.5/§3.3 实测是 `..123609082`（192.0 GiB，之后接 `eldenesp`）；`Android/android-aslot-redeploy-20261225.md` §2.2 又记「`linux17` 193 GiB」。⇒ 以 `scripts/gpt-surgery-tb322fc.py list` 与现 dump 为准；**`userdata` 止于 73277434、`linux17` 起于 73277435` 这条边界两边一致**。

### 3.3 `userdata` / `linux17` 边界与三次毁根史

- **硬边界**：`userdata` last = `73277434`，`linux17` first = `73277435`。谁都不许改对方那段起点。
- **历史事故**：三次毁 Linux 根**均因**原厂 GPT / 原厂 `patch0` / `fastboot -w` 把 `userdata` 扩到盘尾（2026-12-18 一次为原厂 LUN0 全量线刷 + `fastboot -w` 覆盖 `linux17`，`userdata` 449.75 GiB、mke2fs 元数据写入旧区间）。
- **当前 18 项 GPT 下**：原厂 recovery「Factory data reset」与 `fastboot -w` 只格式化 `userdata` + `metadata`，**不碰 `linux17` 与 `boot_b`**（原厂 `recovery.fstab` 只有这两项带 `formattable`，无 `super`/`linux17`/`boot_b` 条目，见 `339-…` #706 附；`315-…` #679 附：`fastboot -w` 后仍建议在 recovery 里再 factory reset 一次清 ZUI 桌面数据库残留）。
- **判据门**：`python3 scripts/android-linux-coexist-check.py` rc=0 + `scripts/linux-gpt-dump.sh` 六 LUN 主/备表落盘，两条缺一不许写表。

---

## 4. LUN4 / LUN1-2 —— boot 链与槽属性

### 4.1 LUN4 关键条目（78 项中与双系统/槽位相关的）

| 分区 | 大小 | 作用 |
|---|---|---|
| `boot_a` / `boot_b` | 96 MiB ×2（`0x6000000`） | ABL 按槽加载内核；`boot.img` 必须 ≤96 MiB，超了 `fastboot boot` 报 `Bad Buffer Size`。**`boot_a` 归 Android、`boot_b` 归 Linux** |
| `dtbo_a` / `dtbo_b` | 32 MiB ×2（`0x2000000`） | ABL 在 `BootLinux` 后 Apply Overlay；原厂 Android DTBO 会污染 Linux DTB ⇒ Linux 侧写 4 KiB 假件（`out/dtbo-dummy.img`）；假 dtbo 要**两槽都写** |
| `vbmeta_a` / `vbmeta_b` | 64 KiB ×2 | ABL 的 AVB 入口；a 槽原厂 Flags=0（校验开），b 槽我方 Flags=3（VERIFICATION_DISABLED+HASHTREE_DISABLED）；`vbmeta_b` 含 `chain:boot` + `hash:dtbo` |
| `recovery_a` / `recovery_b` | 100 MiB ×2 | `boot-recovery` 目标；`recovery_a` 原厂 sha `3807dd63…`（在机值）、`recovery_b` 已刷 TWRP。注意 `backup/stock-259/recovery_a.img` 是 TWRP 形态、不是在机原厂件 |
| `init_boot_a` / `init_boot_b` | 8 MiB ×2 | Android 13+ init ramdisk 槽；`init_boot_a` 为 KSU 补丁版、`init_boot_b` 为 Magisk 版 |
| `vendor_boot_a` / `vendor_boot_b` | 96 MiB ×2 | Android GKI 第二段（vendor ramdisk/bootconfig） |
| `uefi_a` / `uefi_b` | 5 MiB ×2 | Qualcomm UEFI 固件本体（XBL 之后第二个 EL）；两槽**代次不同**（见 §2） |
| `imagefv_a/b`、`uefisecapp_a/b`、`toolsfv` | 2/2/1 MiB | UEFI FV / SecureApp / 工具 FV |
| `devinfo` | 4 KiB | 解锁/设备信息（`unlocked:yes` 源头）；正常值 `ANDROID-BOOT!` + `u.1.1.1` |
| `uefivarstore` | 512 KiB | UEFI 变量存储（含启动项） |
| `logfs` | 8 MiB | ABL 日志：**LUN4 LBA 409595**，FAT12 卷内 `UEFILOG1.TXT`，最新一条在 offset 0（环回写）；**只有 seg0 被 ABL 覆写**，seg1–9 是出厂模板（异机 ECID） |
| `xbl_sc_logs` / `xbl_sc_test_mode` | 128 KiB / 64 KiB | XBL 日志/测试模式（长期全 0） |

### 4.2 LUN1 / LUN2 = 引导 LUN，与 A/B 槽绑定

- `xbl_a`（LUN1，3.5 MiB）+ `xbl_b`（LUN2，3.5 MiB），各 LUN 还有 `xbl_config`、`multiimgqti`、`multiimgoem`、`apdp`/`apdpb`（共 5 项）。
- **ABL 按活动槽选 boot LUN**：`slot=a` → **LUN1**；`slot=b` → **LUN2**。两槽代次必须一致；「只能进 fastboot」的一类根因就是槽与 LUN 不配对（`148-…` #484）。

### 4.3 槽属性 byte6 位定义与基线（判读前必看）

LUN4 GPT 的 `boot_*` / `uefi_*` 条目 **attribute byte6**：

| 位 | 含义 |
|---|---|
| bit7（0x80） | UNBOOTABLE（ABL 直接跳过该槽） |
| bit6（0x40） | BOOT_SUCCESSFUL |
| bits3..5 `(b>>3)&7` | retry 计数 |
| 低 3 位 | OEM 编码（非活动槽 b 侧带 0x80 风格高值） |

| 条目 | 原厂 `gpt_main4.bin` / `gpt_backup4.bin` | 解读 |
|---|---|---|
| `boot_a` | **0x77** | a 槽基线：bit7=0、succ=1、retry=6 |
| `boot_b` | **0xf3** | b 槽基线：**bit7 本来就是 1**、retry=6 |
| `uefi_a` | 0x7f | — |
| `uefi_b` | 0xfb | = 0x7b \| 0x80 |

- **按槽判**：a 槽 bit7=1（如 `0xf7`）⇒ UNBOOTABLE（相对原厂 `0x77` 多 0x80）；**b 槽不看 bit7**（`0xf3` 是原厂值），只看 `retry` 与「ABL 是否回 fastboot」行为判据（`314-…` #678）。
- **ABL 会自己写 retry**：启动失败每发 −1（`boot_b` 7→6 实测），到 0 标 UNBOOTABLE 并切槽（`173-…` #525）。
- `mark-successful b` 会把 `boot_b` 写成 `0x7c` 一类（清 bit7，与原厂 `0xf3` 不同）——是否无害**未上机**。
- **读准工具**：`qbootctl` 只报 `Bootable 0/1`，读 retry/unbootable 用 `scripts/slot-attr.py show`（设备侧需同时部署 `partlun.py`）；离线用 `--image` 看 LUN4 主/备 dump。

---

## 5. `super` LP（动态分区）布局与写入纪律

- `super` = LUN0 22.00 GiB（LBA `90504..5857671`），内含逻辑分区 `system_a`、`system_b`、`vendor_a/b`、`product_a/b`、`odm_a/b`、`system_ext_a/b`、`*_dlkm*` 等（`a`/`b` 槽各一套）。
- **LP 元数据**：`super` 头部（旧笔记记前 8 MiB；2026-12-25 解析用头 2 MiB 的 geom+metadata）。解析工具：`Android/scripts/android-lpdump.py`（同格式）、`Android/scripts/android-super.py`、`android-super-scan.py`。
- **逻辑分区不是连续 LBA**：`system_a` 实测 **15 段 extents**，例（2026-12-25）：
  - ext0：LP `0..2898942` → 物理 LBA `303496..3202438`
  - ext1：LP `2898943..2941463` → 物理 LBA `3784928..3827448`
  - ext2：LP `2941464..2959354` → 物理 LBA `3842836..3860726`
  - （其余 ext3..ext14 见 `Android/android-aslot-redeploy-20261225.md` §3.3 与 `device/out/phase0-redeploy-20261224/19-fix-extent-mapping-write.log`）
- **写规则**：写 super 内任意块前先解析 LP geometry/metadata 算**真实物理 LBA**；写后必须用**真实 extents 构造 dm-linear** 挂载验证（不能连续映射自证）。反例：旧 E-I 把 r3/r4 按连续偏移写到 LBA 3219848/3243699，实际命中 `system_ext_a`（覆盖 36 KiB），`system_a` 的 capex 也没写对 ⇒ a 槽 20 s 早期反复复位；按真实 extents 修正后 a 槽进 recovery → Factory data reset → 进 ZUXOS 桌面。
- **旧式读法**：`losetup -o <off> --sizelimit <len> /dev/loop0 /dev/sda10`（`03-…` #18）；注意旧笔记记 extent 单位 512 B 扇区 vs GPT/EDL 的 LBA 4096 B —— **以 `android-lpdump.py` 输出为准，勿混单位**。
- **split-super**：官方 `rawprogram*.xml` 里 `super_1..8.img` 都写 `label="super"`；缺一片时 `qdl` 会静默跳过 ⇒ 预检必须硬拒（`scripts/rawprogram-preflight.py` R6，`319-…` #687）；`userdata_1..11` 官方刻意不带件，默认豁免。
- **pending 镜像只读**：rw `loop` 挂载会改 ext4 superblock 导致 sha 漂移（`351-…` #718）⇒ `debugfs -R` 或 `mount -o ro,loop`；归档 `.img` 禁跑 `fsck.f2fs -l`（会原地改字节，实测改 4 字节，`Android/android-aslot-…` §4 第 2 条）。

---

## 6. A/B 槽与 ABL 机制（`--set-active` 是复合动作）

- **`fastboot --set-active=<slot>`（ABL 实现）一次做三件事**：对每对 `X_a/X_b` **交换 type GUID**、改 ACTIVE 位、切 UFS boot LUN 1↔2；按 AOSP 语义把目标槽标成 active+successful+retry=7+非 unbootable。**复合且非幂等**（连调两次等于换回；中途没走完留半完成态）⇒ **单发 + 读回，禁连调/禁中断**。
- **ABL 校验（`ValidateSlotGuids`）**：`boot_<s>` 与 `abl_<s>` 的 **type GUID 必须不同**（b 侧出厂同为占位 `77036CD4-03D5-42BB-8ED1-37E5A88BAA34`，LUN4 出厂表 22 个分区共用该类型），且 `UfsBootLun` 与槽配对（`_b`↔2、`_a`↔1）。**判 GUID 看条目偏移 0 的 type GUID，不是偏移 16 的 unique GUID**。
- **半完成态（GUID 侧 ≠ ACTIVE 侧）**：`--set-active` 修不了（它始终同步翻）⇒ 必须 `scripts/gpt-slot-swap-guids.py`（交换 type GUID + 写 ACTIVE + 重算双表 CRC + 自检）→ `scripts/linux-gpt-apply.sh --lun 4 --apply --reset`。诊断/恢复脚本 `scripts/recover-lun4-slotguid.sh`（默认 dry-run）。
- **ABL 自动行为**：失败槽被置 UNBOOTABLE / retry 归零时分写 GPT；b 槽失败后 **ABL 会自己把活动槽切到 a 并清掉 a 的 unbootable 位**（`151-…` #487，2026-11-02 实测）⇒ 只改属性位挡回落只挡一次。
- **切槽工具语义差**：
  - `fastboot --set-active=<slot>`（ABL）：清 bit7 + retry=7 + 换 GUID + 切 LUN ——**恢复入口**。
  - `scripts/eldroid-bootctl slot set-active`（本地）：只写 active/retry，**不清 UNBOOTABLE**，单纯用它切槽是「假恢复」（`313-…` #677；修法已落仓、**未上机**）。
  - `qbootctl -s <slot>`（Linux 侧）：可切 active；`qbootctl -u/-m` 类写因要改 UFS bLun 必失败（`gpt_disk_commit: Invalid args`）。**`-s` 只改属性不改件**；`-s` 后该槽失败 ABL 会标 `Bootable 0` 并回切。
  - 直接改 GPT 属性：`scripts/slot-attr.py`（主备双表 + 重算 CRC + 读回 + LUN 闸）；改**非活动槽**属性必须走它（`qbootctl -u a` 在活动槽 b 时必失败）。

---

## 7. 切槽正确姿势（一步一步）

1. **动手前**：`scripts/gpt-dump.sh` / `scripts/linux-gpt-dump.sh` 六 LUN 主/备表 dump；`python3 scripts/slot-attr.py show` 读当前槽属性；`fastboot getvar all > getvar.txt`；确认 `python3 scripts/partlun.py resolve boot_b` = 4。
2. **进 fastboot（唯一软入口）**：`ssh elden-root 'sync; systemctl reboot --reboot-argument=bootloader'`（封装 `scripts/lib-soft-bootloader.sh` / `scripts/to-fastboot.sh`）。**预算 ≥186 s**（Linux 关机会被 `session-c1.scope` 拖 ~90 s，`954-…` #954）。不要用 `reboot2`（已换拒绝壳，`588-…` #749）；不要用 `eldroid-bootctl reboot bootloader` 后立刻 `fastboot boot`（暖复位，实测黑屏+崩坏，`286-…` #650）。
3. **切槽（单发 + 读回）**：`fastboot -s <SN> --set-active=<slot>` → `fastboot getvar current-slot` → `fastboot getvar slot-unbootable:<slot>`（期望 `no`）→ `fastboot getvar slot-successful:<slot>`。**禁连调、禁中断**（中断会留半完成态，见 §6）。
4. **清 BCB（若从 recovery 出来/取样前）**：Linux 侧 `dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync`（读回全 0）；fastboot 侧 `fastboot flash misc <4 KiB 零件>`。注意 ABL **不采纳** `bootonce-bootloader`（`333-…` #701），recovery 的 `adb reboot bootloader` 会写它（`334-…` #702）。
5. **重启并等**：`fastboot reboot`；首启/恢复出厂后停 logo ~72 s 属正常、**不要打断**（打断 = 扣 retry，7 次自标 UNBOOTABLE，`315-…` #679）；主机侧预算 ≥180 s，每 5–10 s 打印 `lsusb`/`adb`/`fastboot` 三态。
6. **起来后标成功**：Linux 侧 `qbootctl -m` / `qbootctl.service`（b 槽已 enabled）或 `python3 scripts/slot-attr.py mark-successful <slot>`（+ `--retry 7`）；报告贴一次原始 `show` 行。
7. **失败时**：先回 §4.3 读槽属性 → 再读 `logfs`（先拷再恢复，只有 seg0 是本机）→ 判 `UEFI Boot LUN` 是否与槽配对（§4.2）。**设备回 fastboot 且无 logo/无背光变化/耗时 <3 s ⇒ 先查槽属性**（`308-…` #672）。`fastboot devices` 有 SN 但 `getvar` 无回包 = ABL 半挂，只能物理长按电源（`329-…` #697）。

---

## 8. 关键备份路径（写盘/动表前先查这些）

> 命名规范：`backup/<SN>-<容量档>/`（**禁用 `new-tablet`**）；任何改动前把**当前**主备表 dump 进同一目录并更新 `SHA256SUMS`。`device/out/` 不入 git。

| 路径 | 内容 |
|---|---|
| `device/backup/HA2EXB0E-16+512/c0-baseline/` | U2 的 C0 基线 |
| `device/backup/HA2EXB0E-16+512/edl-20261118/gpt{0..5}-primary.bin` | 六 LUN 主表 dump（**`partlun.py` 112 个标签的静态表来源**） |
| `device/backup/HA2EXB0E-16+512/edl-20261120-22{08,35}/` | 六 LUN GPT dump（2026-11-20 两次） |
| `device/backup/HA2EXB0E-16+512/edl-apply-readback-20261120-223802/` | 写前回退基线 |
| `device/backup/HA2EXB0E-16+512/redeploy-20261224/` | `{lun0-primary,lun0-backup,lun4-primary,lun4-backup}.bin` + `SHA256SUMS.txt` + `pre/` 12 个关键分区：`metadata`、`misc`、`rawdump`、`boot_a`、`vbmeta_a`、`vbmeta_system_a`、`dtbo_a`、`init_boot_a`、`vendor_boot_a`、`recovery_a`、`recovery_b`、`vendor_boot_b`（`.img`） |
| `device/backup/official-rom-15.10.259/` | 原厂 `gpt_main4.bin`、`gpt_backup4.bin`（**槽属性判读基线**）、`recovery.img`（sha `3807dd63…`） |
| `device/backup/stock-259/` | 原厂回滚件（如 `boot_a.img`；注意其 `recovery_a.img` 为 TWRP 形态，非在机原厂件） |
| `device/backup/lun4-gpt-20261101/` | 2026-11-01 LUN4 主表 dump（`boot_b=0xf3` 判读对照） |
| `device/backup/vbmeta_b-20261110.img`、`device/backup/gpt-20261031/` | b 槽 vbmeta 旧值；删 `linux18` 并回 `linux17` 时的 GPT 双表 + `sgdisk --backup` 留档 |
| `device/backup/<SN>-<容量档>/unique/` | `persist` 等设备唯一分区（官方包不恢复） |
| `~/下载/tb322fc/` + `~/edl/qdl/build/qdl` + `xbl_s_devprg_ns.melf` | EDL 救砖链（loader + qdl v2.9）；注意该原厂目录**不含** dtbo/vendor_boot/recovery/super，**不能全量恢复**，只能逐分区 |
| `device/backup/HA2EXB0E-16+512/redeploy-20261224/pre/metadata.img` | sha `0aa4d38c…`；**禁止对这个归档件跑 `fsck.f2fs -l`**（会原地改 4 字节） |
| `~/android-backup/` | 应用数据备份（adb 明文导出 + README + sha256 + decrypted） |
| `device/out/` | 运行日志/读数（**不入 git**，仅本机存在；如 `phase0-redeploy-20261224/`） |

---

## 9. 门禁/判据命令速查

```sh
# 设备现态（唯一口径）
device/scripts/device-ctl who

# 分区名 → LUN 归属 / 写前闸
python3 scripts/partlun.py resolve boot_b                 # -> 4
python3 scripts/partlun.py --selftest                     # PASS
python3 scripts/partlun.py check-label boot_b --dev /dev/sde

# 槽属性（Linux 侧设备模式；离线用 --image）
python3 scripts/slot-attr.py show                         # boot_a/boot_b byte6
python3 scripts/slot-attr.py set a --retry 7 --no-unbootable --successful
python3 scripts/slot-attr.py mark-successful b

# 双系统契约 + GPT 双表
python3 scripts/android-linux-coexist-check.py            # rc=0
scripts/linux-gpt-dump.sh                                 # 六 LUN 主/备表
scripts/linux-gpt-apply.sh --lun 4 --apply --reset        # 写前对账 + 写后读回

# super LP extents
python3 Android/scripts/android-lpdump.py < /dev/disk/by-partlabel/super

# fastboot 侧（单条、带 -s）
fastboot -s HA2EXB0E getvar current-slot
fastboot -s HA2EXB0E getvar slot-unbootable:a
fastboot -s HA2EXB0E getvar partition-size:boot_b         # 期望 0x6000000
fastboot -s HA2EXB0E getvar all > getvar.txt

# 刷机包几何预检
python3 scripts/rawprogram-preflight.py <pkgdir>
```

---

## 10. 未解 / 未证实 / 未上机（汇总，避免读成「已完成」）

- **未上机**：`scripts/eldroid-bootctl` 的 `--no-unbootable`+回读 与 `scripts/slot-attr.py` 写序改造（2026-11-18 起）；`mark-successful b` 把 `boot_b` 写成 `0x7c` 是否无害；`android-v3-bringup-walkthrough.sh` S1 缺的「复位 `boot_a` 属性」补丁；UEFI/GRUB 菜单双系统部署（`recovery_b ← Mu UEFI 载荷`、`vendor_boot_b ← FAT32 ESP`、`misc` BCB 触发）尚未开始。
- **未证实**：`vendor_a` 3 个 debug 块（强制 adb/`vendor.usb.use_gadget_hal=0`/`ro.adb.secure=0`）长期保留是否有副作用；crash log 里 `vendor.qti.qvirt-service_rs` 缺 `liblogger.dylib.so` 是否原厂既有；a 槽恢复后「ABL 选 recovery_a」属无证据命题（`334-…` 已按 #703 收紧）。
- **未解**：`linux17` 192/193 GiB 边界口径差（§3.2，现 dump 为准）；`audio-share-client` 是否自身忽略 SIGTERM（`954-…`）；暖复位后立刻 `fastboot boot` 崩坏的残留未解释项（`286-…`，无 pstore 记录）。
