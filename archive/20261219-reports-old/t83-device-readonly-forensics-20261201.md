# T83 三件固件替换前的设备只读取证（2026-12-01）

对象 = `scripts/fw-device-window.sh --plan` 的三个件（haptic / BDF / ACF），本文件只做**设备只读取证**，
为设备窗（`--apply`）准备判据。**本轮没有跑 `--apply`，没有写入设备任何字节，没有 reboot。**

- 设备：`elden-root`（U1，SN HA2EXB0E，`/dev/sda17` = `/`，`rw,noatime`）
- 预案真源：`scripts/fw-device-window.sh`（下方引用行号即该脚本头注与 `plan_bdf()`/`plan_haptic()`）
- 主机树：`/home/xuqianhui/y700-elden`（本轮唯一写入 = 本文件）

---

## 0. 结论摘要（TL;DR）

| 件 | 现状（设备实测） | 预案假设是否成立 |
|---|---|---|
| **① haptic** | DT `firmware-name=awinic/y700-gen4-haptic.bin`、`awinic,ram-waveform-index=<4>`（两路 6-005a / 6-005b 同值）；现件 5881 B / sha `6413c0c0…`（厂家原件），base 0x800 / first 0x839 / **14 条波形**；probe 成功（`input3`/`input4` name=`aw86927-haptics`），`FEEDBACKD_TYPE=vibra` 已在 | ✅ 成立。候选 sine4（429 B，4 条波形，first 0x811）满足 `waveform_index=4` 的卡表条件 |
| **② BDF** | 在机内核 = **7.3.6 基线**（vk199），其源树 `build/replay-20261129/pristine-7.3.6` **仍有** `wifi7/hw.c:822 .board_api1_only = true` ⇒ `ath12k_core_fetch_bdf()` 直接 `goto api1`，**只读 `board.bin`，永不打开 `board-2.bin`** | ❌ **不成立**。① 「只有 7.3.1 有该字段」错——在机的 7.3.6 树也有；② 预案 `plan_bdf()` 第 0 步「等 dmesg 打出驱动想要的名字」在**这版内核上永远等不到**（api_n 分支根本不执行）；③ 即便翻掉该字段，已备容器的 `BoardNames[0]` 也**不匹配**本机名字（见 §2.3） |
| **③ ACF** | DT `firmware-name=awinic/y700-gen4-speakers.bin`（9-0034 / 9-0037 两路），两路均 bound 到 `aw88461`；设备件 1792 B / sha `9f2a14b4…` **与候选 `acf:emit-reg` 的 sha 逐字节相同** | ⚠️ 可执行但**是 no-op**：本机现在装的就是 emit(reg) 会产出的那一份（厂家原件同 sha）⇒ 换与不换在字节层无差别，功能判据只能靠「重播一次真声音」 |

一句话给设备窗：**haptic 可以按预案走；BDF 这一件本轮在设备侧无法取得任何收益（要先改内核）；
ACF 的写入本身无意义（除非目的是演练 put/回滚通道）**。

---

## 1. 取证边界

零写入口径与本轮实际执行的命令类型：

- 只做：`uname` / `sha256sum <块设备>` / `cat /proc/cmdline` / `dmesg` / `ls` / `stat` / `od -N`（只读前 N 字节）/
  `cat /sys/**`（含 `/sys/kernel/debug/asoc` 与 `/proc/asound`）/ `lspci` / `ethtool -i` / `ip` / `dpkg -S`。
- **未做**：`scripts/fw-device-window.sh --apply|--verify|--rollback`、`device-ctl put`、任何 `>`/`scp` 到设备、
  `reboot`、`unbind`/`bind`、`cat /sys/bus/nvmem/**`（PITFALLS #778 红线：只读声明 cell，本轮连 cell 都不需要）。
- BDF 名字的取证走**主机侧源码 + 设备侧 PCI/QMI 读数**，不走「改 dynamic_debug 打开 ath12k dbg」——那是内核态写，留给设备窗（见 §5.2）。

---

## 2. 在机内核身份 & BDF 路线判定

### 2.1 原始命令与输出

```console
$ ssh elden-root 'uname -r; uname -a'
7.3.6-debug-vk189-suspend-ga6726a2def8f
Linux elden 7.3.6-debug-vk189-suspend-ga6726a2def8f #4 SMP PREEMPT Sun Nov 29 19:50:30 CST 2026 aarch64 GNU/Linux

$ ssh elden-root 'sha256sum /dev/disk/by-partlabel/boot_b'
f2e66809119410849488a4e2df21201825fde0397f2b2d9972dbcbfb8ca13b04  /dev/disk/by-partlabel/boot_b

$ ssh elden-root 'cat /proc/cmdline'
console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused
pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b
androidboot.verifiedbootstate=orange androidboot.keymaster=1  androidboot.bootdevice=1d84000.ufshc
androidboot.fstab_suffix=default androidboot.boot_devices=soc/1d84000.ufshc androidboot.serialno=HA2EXB0E
androidboot.baseband=apq msm_drm.dsi_display0=qcom,mdss_dsi_elden_nt36523_csot_3k_dsc_vid:
hqsysfs.pcba_stage=SOVP hqsysfs.pcba_config=PRC ufsffu.boot_mode=normal androidboot.force_normal_boot=1
silent_boot.mode=nonsilent
```

### 2.2 身份链（把「在机内核 = 哪棵树」闭合）

| 环节 | 读数 | 出处 |
|---|---|---|
| ① 设备 `boot_b` sha | `f2e66809…bca13b04` | 上面第 2 条命令 |
| ② 宿主 `bootslot-b/boot_b.img` sha | `f2e66809…bca13b04` | `sha256sum bootslot-b/boot_b.img` |
| ③ 该 boot 件的正规名 | `vk199` | `out/boot-elden-vk199.manifest` / `versions/vk-registry.tsv` vk199 行 |
| ④ `out/boot-elden-vk199.img` sha / 载荷 | `90bbd750…f97f` / `kernel_payload_sha256=1604b219…` | manifest |
| ⑤ 该镜像里的内核来源 | `kernel=build/replay-20261129/pristine-7.3.6/arch/arm64/boot/Image.gz`，`kernel_sha256=d3fb67f4…`，`kernel_git_head=a6726a2def8f12b6…`，`kernel_git_state=clean` | manifest |
| ⑥ 宿主该 `Image.gz` 现在仍同 sha | `d3fb67f4…09b73` | `sha256sum build/replay-20261129/pristine-7.3.6/arch/arm64/boot/Image.gz` |
| ⑦ 树 HEAD 与 UTS 后缀一致 | `a6726a2def8f12b6 “(HEAD -> chipid-44050001) msm/adreno: a830 chip id 0x44050000 -> 0x44050001”` ↔ uname 尾巴 `ga6726a2def8f` | `git -C build/replay-20261129/pristine-7.3.6 log -1` |

⇒ **在机内核就是 `build/replay-20261129/pristine-7.3.6` 这棵树编出来的 7.3.6 基线（+ 3 行 chip-id 补丁）。**
（`versions/vk-kernel-identity.tsv` 把 vk199 标成 `src_missing`，但源树实际在 `build/replay-20261129/pristine-7.3.6`
——该表只认 `linux/` 约定路径；这条**口径差**建议另行登记，不在本轮改。）

### 2.3 BDF 是否需要改 `board_api1_only` —— **需要**

在机树里的三处硬事实（行号为该树）：

```console
$ grep -n "board_api1_only" drivers/net/wireless/ath/ath12k/{core.c,wifi7/hw.c,hw.h}
core.c:541:	if (ab->hw_params->fw.board_api1_only)
core.c:584:	if (ab->hw_params->fw.board_api1_only)
core.c:597:	if (ab->hw_params->fw.board_api1_only)
core.c:637:		if (ab->hw_params->fw.board_api1_only)
wifi7/hw.c:822:			.board_api1_only = true,
hw.h:166:		bool board_api1_only:1;

$ sed -n '533,545p' drivers/net/wireless/ath/ath12k/core.c     # ath12k_core_fetch_bdf() 开头
	if (ab->hw_params->fw.board_api1_only)
		goto api1;                        # ← peach hw2.0 恒走这条

$ grep -n 'ATH12K_BOARD_API2_FILE\|ATH12K_DEFAULT_BOARD_FILE' drivers/net/wireless/ath/ath12k/hw.h
94:#define ATH12K_BOARD_API2_FILE		"board-2.bin"
95:#define ATH12K_DEFAULT_BOARD_FILE	"board.bin"
```

- `peach hw2.0` 的 `hw_params.fw.board_api1_only = true`（wifi7/hw.c:822）⇒ `ath12k_core_fetch_bdf()`
  在 **core.c:541** 直接 `goto api1` ⇒ 只 `request_firmware("ath12k/PEACH/hw2.0/board.bin")`，
  **`board-2.bin` 一次都不会被打开**。
- 结论：**BDF 替换必须先把 `wifi7/hw.c:822` 的 `.board_api1_only = true` 改 `false`（或删掉该行）并重编内核**，
  否则把 `board-2.bin` 换成什么都「看起来没变化」——不是名字问题，是这版内核根本不走容器。
- 修正预案里的口径错误：脚本头注 ① 写「**7.3.1** 口径 `board_api1_only = true` 必须改 false；**7.4.0** 已无该字段」，
  但**在机是 7.3.6 基线且仍带该字段**（`python3`/`grep` 上表可复核）。判断依据不能是「大版本号」，
  必须按 `grep -n board_api1_only <在机源的 wifi7/hw.c>` 逐树核。补充旁证：上游 tag `v7.3.6`（`build/daily` 仓库内，
  `git show v7.3.6:drivers/net/wireless/ath/ath12k/wifi7/hw.c | grep board_api1_only` 为空）**已删该字段**，
  所以「7.3.6 全都没有」也不对——本机是 7.3.6**基线 + 本地回放补丁**的树，字段还在。

### 2.4 就算翻掉字段，已备容器的名字仍然不匹配

名字构造（`__ath12k_core_create_board_name()`，core.c:223-265）+ 设备侧实参：

```console
$ grep -n "PEACH_DEVICE_ID" -A 2 drivers/net/wireless/ath/ath12k/wifi7/pci.c | sed -n '1,6p'
171:	case PEACH_DEVICE_ID:
172:		ab->id.bdf_search = ATH12K_BDF_SEARCH_BUS_AND_BOARD;   # ⇒ 名字含 vendor/device/subsystem-*

$ ssh elden-root 'lspci -nn -s 01:00.0; lspci -vv -s 01:00.0 | grep -i subsystem'
01:00.0 Network controller [0280]: Qualcomm Technologies, Inc Device [17cb:110e] (rev 01)
	Subsystem: Qualcomm Technologies, Inc Device 110e

$ ssh elden-root 'for f in vendor device subsystem_vendor subsystem_device; do printf "%s=" $f; cat /sys/bus/pci/devices/0000:01:00.0/$f; done'
vendor=0x17cb
device=0x110e
subsystem_vendor=0x17cb        # ★ 不是 17aa
subsystem_device=0x110e        # ★ 不是 e0e6

$ ssh elden-root 'dmesg | grep "chip_id"'
ath12k_wifi7_pci 0000:01:00.0: chip_id 0x2 chip_family 0x4 board_id 0xff soc_id 0x40210200

$ ssh elden-root 'ls /sys/firmware/; ls /sys/firmware/dmi/tables /sys/firmware/acpi/tables'
devicetree
fdt                            # ⇒ 无 DMI/SMBIOS、无 ACPI ⇒ ab->qmi.target.bdf_ext = "" ⇒ 名字里没有 ,variant=
```

代入 core.c:242-249 的格式串，这版内核**若**走 api_n 会请求的（两个）名字是：

```
N1 = bus=pci,vendor=17cb,device=110e,subsystem-vendor=17cb,subsystem-device=110e,qmi-chip-id=2,qmi-board-id=255
     （fallback 名字 core.c:552-559 只把 board_id 换成 ATH12K_BOARD_ID_DEFAULT=0xFF，此处同值 ⇒ 与 N1 逐字相同）
N2 = bus=pci,qmi-chip-id=2,qmi-board-id=255          （bus-type 兜底，core.c:611）
```

而已备两个容器的 `BoardNames`（主机侧只读解析 `reports/artifacts/t83-fwgen/*.bin`）：

```
board-2-peach-110e.bin        : bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger
board-2-peach-110e-novariant.bin: bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255
                                  （另带一条遗留条目 bus=pci,vendor=17cb,device=1107,subsystem-vendor=1eac,subsystem-device=8003,qmi-chip-id=2,qmi-board-id=255）
```

`ath12k_core_parse_bd_ie_board()`（core.c:315，判据在 **core.c:353** `board_ie_len != strlen(boardname)` + `memcmp`）
是**逐字**比：`17aa/e0e6` ≠ `17cb/110e`，两条都不中 ⇒ `-ENOENT` ⇒ 回落 `board.bin`（core.c:566-568 的 `api1:` 段，实际读件在 :568），
**换件静默无效**。
⇒ 设备窗若要真推进 BDF，容器必须用 `tools/fwgen/board2-trim.sh --set-name 'N1'`（或加一条 N2）重做；
且脚本的护栏会先把它挡住（`BDF_NAME_VARIANT`/`BDF_NAME_NOVARIANT` 常量同为 17aa/e0e6，字面不等 ⇒ `--apply bdf` rc=2）——**护栏行为正确，是常量本身要更新**。

---

## 3. ath12k 实际请求的名字 / 吃 `board.bin` 还是 `board-2.bin`

### 3.1 判据行：**未证（运行时不可观测）**，但结构性结论 = 只吃 `board.bin`

```console
$ ssh elden-root 'dmesg | grep -iE "ath12k|bdf|api1|api 1|PEACH|board" | head -80'
[    4.427013] ath12k_wifi7_pci 0000:01:00.0: Wi-Fi 7 Hardware name: peach hw2.0
[    7.654118] ath12k_wifi7_pci 0000:01:00.0: failed to start mhi: -110        # 冷起首探既有噪声
[    7.668571] ath12k_wifi7_pci 0000:01:00.0: probe with driver ath12k_wifi7_pci failed with error -110
[   32.628477] ath12k_wifi7_pci 0000:01:00.0: BAR 0 [mem 0x40400000-0x405fffff 64bit]: assigned   # 第二次 probe 成功
[   33.190840] ath12k_wifi7_pci 0000:01:00.0: chip_id 0x2 chip_family 0x4 board_id 0xff soc_id 0x40210200
[   33.190847] ath12k_wifi7_pci 0000:01:00.0: fw_version 0x100effff ... WLAN.GNG.1.0-03869-...
[   33.207049] ath12k_wifi7_pci 0000:01:00.0: qmi TME-L power-on hardware-restricted (stock-compatible, continuing)
[   33.247704] ath12k_wifi7_pci 0000:01:00.0: qmi AUX_UC request succeeded
[   33.254559] ath12k_wifi7_pci 0000:01:00.0: qmi FW_INIT_DONE received: ...
（之后只有 `failed to flush transmit queue` 的运行期噪声；**没有任何 "board name"/"failed to fetch board data"/"using board" 行**）

$ ssh elden-root 'ethtool -i wlan0'
driver: ath12k_wifi7_pci
version: 7.3.6-debug-vk189-suspend-ga672
firmware-version: N/A

$ ssh elden-root 'ip -br link'
wlan0            UP             02:00:82:b2:f8:3a <BROADCAST,MULTICAST,UP,LOWER_UP>
```

判读：

- **「驱动在 dmesg 里打出来的名字」这一行不存在，且不是配置问题**：`ath12k_dbg(ATH12K_DBG_BOOT, "boot using board name '%s'")`
  与 `"using board API 1 data (%zu bytes)"` 都在 **api1/名字构造之后**、且是 dynamic-debug 级；
  而本机 `board_api1_only=true` ⇒ 名字构造后立刻 `goto api1`，**api_n 分支永不执行**，也就永不报「名字不匹配」。
  所以 `scripts/fw-device-window.sh --plan` 里 `plan_bdf()` 第 0 步「`dmesg | grep -iE "ath12k.*board|failed to fetch board data"` 取名字」
  **在本内核上必然空手**，不能当设备窗第一步。
- **吃哪个件的结构性结论 = `board.bin`**（§2.3：core.c:541 `goto api1` + `ATH12K_DEFAULT_BOARD_FILE="board.bin"`）。
  设备侧两件都在，且都在 `PEACH/hw2.0/` 下：
  ```console
  $ ssh elden-root 'ls -l /lib/firmware/ath12k/PEACH/hw2.0/'
  -rw-r--r-- 6959168 amss.bin   -rw-r--r-- 2253964 board-2.bin   -rw-r--r-- 125420 board.bin
  -rw-r--r--  290816 m3.bin     -rw-r--r--   24278 regdb.bin     -rw-r--r--  56752 tmel.bin  ...
  ```
- **不能拿 atime 当判据**（曾是本轮的备选判据，已排除）：
  ```console
  $ ssh elden-root 'stat -c "%n size=%s atime=%x mtime=%y" .../board.bin .../board-2.bin .../amss.bin'
  board.bin   size=125420  atime=2026-11-18 11:23:59  mtime=1970-01-01 11:38:27
  board-2.bin size=2253964 atime=2026-11-18 11:23:59  mtime=1970-01-01 11:21:27
  amss.bin    size=6959168 atime=2026-11-18 11:23:59  mtime=1970-01-01 11:28:28
  ```
  三个件 atime 完全相同 ⇒ 根挂载是 `rw,noatime`（`findmnt -T /lib/firmware` → `/ … ext4 rw,noatime`），atime 从不更新。
- **未证的部分 + 需要什么**：要拿到「真的读了 board.bin / 名字是什么」的运行时铁证，只能打开 ath12k 的 dbg：
  该树 `CONFIG_ATH12K_DEBUG=y`、`CONFIG_DYNAMIC_DEBUG=y`（`grep -E '^CONFIG_ATH12K|^CONFIG_DYNAMIC_DEBUG' build/replay-20261129/pristine-7.3.6/.config`），
  所以设备窗可以（写内核态、非固件）：
  `echo 'module ath12k +p' > /sys/kernel/debug/dynamic_debug/control` 后**重启**（rebind 禁用，见 `scripts/ath12k-retry.sh` 头注 / 预案不变量），
  重启后 `dmesg | grep -E "boot using board name|using board API 1 data|boot firmware request"`。
  ⚠️ 但**只有在字段翻成 false 之后**这句才有意义；`board_api1_only=true` 时它只会告诉你要读 `board.bin`（已由源码判定）。

---

## 4. haptic 现状（aw86927 / AW86937）

### 4.1 原始读数

```console
$ ssh elden-root 'ls -l /sys/class/leds/'
mmc0::        -> …/8804000.mmc/leds/mmc0::
white:flash   -> …/c400000.spmi:pmic@1:led-controller@ee00/leds/white:flash
# ⇒ 没有 aw86927 相关 LED 类条目（本驱动只有 input FF，不注册 LED class；符合预期，不是缺件）

$ ssh elden-root 'ls -d /sys/bus/i2c/drivers/aw*'
/sys/bus/i2c/drivers/aw86927-haptics
/sys/bus/i2c/drivers/aw88461
/sys/bus/i2c/drivers/aw99706

$ ssh elden-root 'ls -l /sys/bus/i2c/drivers/aw86927-haptics/ | grep ^l'   # 两路都 bound
6-005a -> …/a98000.i2c/i2c-6/6-005a
6-005b -> …/a98000.i2c/i2c-6/6-005b

$ ssh elden-root 'dmesg | grep -iE "aw86927|haptic"'
[    2.265448] input: aw86927-haptics as …/i2c-6/6-005a/input/input3
[    3.818167] input: aw86927-haptics as …/i2c-6/6-005b/input/input4
（无 `Failed to init aw86927 sram`）

$ ssh elden-root 'for i in input3 input4; do …; echo "$d/$i name=$(cat $p/name) ev=$(cat $p/capabilities/ev)"; done'
6-005a/input3 name=aw86927-haptics ev=200001
6-005b/input4 name=aw86927-haptics ev=200001

$ ssh elden-root 'for f in /sys/bus/i2c/devices/6-005a/of_node/firmware-name …; do od -An -tx1 -v …; done'
6-005a  firmware-name:            61 77 69 6e 69 63 2f 79 37 30 30 2d 67 65 6e 34 2d 68 61 70 74 69 63 2e 62 69 6e 00   ⇒ "awinic/y700-gen4-haptic.bin"
6-005a  awinic,ram-waveform-index: 00 00 00 04                                                                           ⇒ 4
6-005b  firmware-name / ram-waveform-index: 与 6-005a 逐字节相同（同为 <4>）
6-005a  of_node/compatible: "awinic,aw86937"

$ ssh elden-root 'cat /sys/class/input/event2/…; udevadm info /sys/class/input/event2'
E: ID_INPUT=1
E: FEEDBACKD_TYPE=vibra      ← 来自 /usr/lib/udev/rules.d/72-feedbackd.rules:13（ATTRS{name}=="aw86927-haptics"）
$ ssh elden-root 'ps -eo comm | grep -cx feedbackd'
1
```

### 4.2 现件 vs 候选（按 `aw86927_ram_load()` 的卡表条件逐条核）

驱动判据（`drivers/input/misc/aw86927.c:761-800`）：`base=get_u16(+2)`、`first=get_u16(+5)`、
`waveform_index > (first - base - 1) / 4` 即 `-EINVAL`（:792），失败文案在 **:1123** `Failed to init aw86927 sram`。

```console
$ ssh elden-root 'od -An -tx1 -v -N 24 /lib/firmware/awinic/y700-gen4-haptic.bin'
 21 47 08 00 85 08 39 09 74 09 75 0a 64 0a 65 0b a0 0b a1 0f d2 0f d3 11
   checksum=0x2147  base=0x0800  first=0x0839  ⇒ 波形数=(0x839-0x800-1)/4 = 14
$ ssh elden-root 'sha256sum /lib/firmware/awinic/*; ls -l /lib/firmware/awinic/'
6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3  y700-gen4-haptic.bin   (5881 B)
9f2a14b4148c7dc4bc54f3a38d859a4939101e0e32387a626d62237b88074bb4  y700-gen4-speakers.bin (1792 B)
$ od -An -tx1 -v -N 24 reports/artifacts/t83-fwgen/haptic-gen-sine4.bin     # 主机侧候选
 cc b4 08 00 85 08 11 08 76 08 77 08 dc 08 dd 09 42 09 43 09 a8 00 01 03
   checksum=0xccb4  base=0x0800  first=0x0811  ⇒ 波形数=(0x811-0x800-1)/4 = 4
```

| 检查（ram_load） | 现件 5881 B | 候选 sine4 429 B |
|---|---|---|
| `fw->size ≤ sram_end(0x2000) - base(0x800)` = 6144 | 5881 ✅ | 429 ✅ |
| `base ≥ 0x800` 且 `base+size-4 ≤ 0x2000` | 0x800 / 0x1EF5 ✅ | 0x800 / 0x9A9 ✅ |
| `first > base` 且 `(first-base-1)%4==0` | 0x839 / 0x38%4=0 ✅ | 0x811 / 0x10%4=0 ✅ |
| `waveform_index(4) ≤ (first-base-1)/4` | 4 ≤ 14 ✅ | 4 ≤ 4 ✅（恰好用满） |
| 第 4 条 start/end 落在体内 | 0x0BA0/0x0BA1 ✅ | 0x0943/0x09A8 ✅ |

⇒ 现件健康（probe 全绿、14 条波形、索引 4 指到第 4 条）；候选 sine4 是**恰好 4 条**、索引 4 用最后一条（1.0 峰值），
与预案「不动 DT」的论证一致。现件 sha `6413c0c0…` = `MANIFEST.txt` 里登记的厂家原件 ⇒ 设备上**当前是厂家原波形**，
`override` 是谁都能回滚的干净状态（回滚件 = 该 5881 B 厂家文件本身，无需另行备份）。

---

## 5. ACF 现状（aw88461 × 2）

### 5.1 原始读数

```console
$ ssh elden-root 'ls -l /sys/bus/i2c/drivers/aw88461/ | grep 9-00'
9-0034 -> …/884000.i2c/i2c-9/9-0034
9-0037 -> …/884000.i2c/i2c-9/9-0037          # 两路都 probe 成功并 bound

$ ssh elden-root 'cat /sys/bus/i2c/devices/9-0034/of_node/compatible; od -An -c -v …/of_node/firmware-name'
awinic,aw88461
   a   w   i   n   i   c   /   y   7   0   0   -   g   e   n   4   -   s   p   e   a   k   e   r   s   .   b   i   n  \0
（9-0037 同：compatible=awinic,aw88461，firmware-name 逐字节相同）

$ ssh elden-root 'dmesg | grep -ciE "Failed to init aw86927|aw88461|aw88395"'
0                                            # ★ 全 0：本驱动只在出错时打 dev_err，成功完全静默
$ ssh elden-root 'cat /proc/asound/cards'
 0 [LenovoY700Gen4 ]: sm8750 - Lenovo-Y700-Gen4
$ ssh elden-root 'ls /sys/kernel/debug/asoc/Lenovo-Y700-Gen4/'
components  dais  dapm_pop_time  Lenovo-Y700-Gen4

$ ssh elden-root 'sha256sum /lib/firmware/awinic/y700-gen4-speakers.bin'
9f2a14b4148c7dc4bc54f3a38d859a4939101e0e32387a626d62237b88074bb4   (1792 B)
$ sha256sum /opt/elden/mobian-rootfs/lib/firmware/awinic/y700-gen4-speakers.bin   # 主机侧厂家原件
9f2a14b4148c7dc4bc54f3a38d859a4939101e0e32387a626d62237b88074bb4
$ od -An -tx1 -v -N 64 /lib/firmware/awinic/y700-gen4-speakers.bin
 08 f9 15 0a 41 31 39 30 31 00 … 61 77 69 6e 69 63 00 … 01 23 01 00 00 00 01 00 00 04 00 00 00 50 00 00 00
   magic 0xa15f908 · project "A1901" · custom "awinic" · hdr_offset 0x50 · ddt_num 4
```

**关键事实：设备上的 ACF 与候选 `acf:emit(reg)` 逐字节相同（同为 `9f2a14b4…`/1792 B），且它也等于主机侧厂家原件。**
`reports/artifacts/t83-fwgen/acf-parse.txt`（主机侧解析）给出该件的结构：4 条 DDE，全 `data_type=4`（REG-only），
`profile` = 0 / 10 × `idx` = 0 / 1，每条 `reg_num=75, pairs=74, crc_ok/chk_ok=True` —— 与预案头注 ③ 的口径一致。

⇒ 结论：**ACF 这一件在当前设备上「替换」= 写一份与现件 sha 相同的字节**，因此
① 任何以「dmesg 差异 / 声卡数变化」为判据的验证都必然看不出差别（不是判据失灵，是件本来一样）；
② 真正能证伪/证实的只有**一次真播放的听感 + 两侧（播放前后）dmesg 无 `amplifier profile load failed` / `PLL lock failed` / `amplifier ready failed`**；
③ 该件若要作为「put→回读→回滚」通道演练，可做，但不要把它记成「ACF 参数升级」。

### 5.2 驱动侧加载链（供判据引用）

`aw88461_load_profile()`（`sound/soc/codecs/aw88461.c:201-250`）：`device_property_read_string("firmware-name")`
→ `request_firmware()` → `aw88395_dev_load_acf_check()` → `aw88395_dev_cfg_load()` → 找 `AW88395_PROFILE_MUSIC`
的 `AW88395_DATA_TYPE_REG` 段**先整体校验再写寄存器**；`probe` 失败文案 = `:513 "amplifier profile load failed"`。
⇒ 加载点在 **probe**（开机时一次），所以 ACF 换件必须重启才生效（预案 `acf|…|reboot` 正确）；
`--verify acf` 用「件比内核启动时间新 ⇒ 还没被读过 → rc=3」也是对的。

---

## 6. 每件的「设备窗第一步 / 预期输出 / 什么情况该停」

### 6.1 haptic（可以按预案走）

| | 内容 |
|---|---|
| **第一步** | 只读基线 + 备份校验：`ssh elden-root 'dmesg | wc -l'` 记行数 `n`；`sha256sum /lib/firmware/awinic/y700-gen4-haptic.bin`（应 `6413c0c0…`，本文件已记）；再 `scripts/fw-device-window.sh --apply haptic` |
| **预期输出** | 上传/回读 sha == `7f81d4b16e5b5a0c…f74440`（429 B）；`--verify haptic` 的 rebind（两路）后**新增 dmesg 段**无 `Failed to init aw86927 sram`；`/sys/bus/i2c/drivers/aw86927-haptics/{6-005a,6-005b}` 都在；`grep -cx aw86927-haptics` == **2** |
| **该停** | 新增 dmesg 出现 `Failed to init aw86927 sram: -22/-84`（= 卡表/回读失败）⇒ 立即 `--rollback haptic`；`6-005a`/`6-005b` 任一缺 ⇒ 停（rebind 没成）；input 计数 ≠ 2 ⇒ 停；**注意**：手感弱/发麻是预期内（幅度未标定），不当红 |
| **阴性对照** | 换 `haptic-gen-sine.bin`（1 条，111 B）⇒ 必红（`-22`，input 0）。判据绿而对照也绿 ⇒ 判据没生效 |

### 6.2 BDF（**本轮结论：设备侧先别动**）

| | 内容 |
|---|---|
| **第一步** | ~~`dmesg | grep -iE "ath12k.*board|failed to fetch board data"` 取名字~~ ← **无效**（§3.1：api1-only 下永不出现）。正确第一步 = **主机侧**：`grep -n board_api1_only build/replay-20261129/pristine-7.3.6/drivers/net/wireless/ath/ath12k/wifi7/hw.c` 确认仍是 `true`，据此判定「本设备窗做不了 BDF」并停 |
| **若确要走 BDF** | 顺序必须是：① 主机侧把 `wifi7/hw.c:822` 改 `false` 并重编（`scripts/build-kernel.sh`）→ ② `tools/fwgen/board2-trim.sh --set-name 'bus=pci,vendor=17cb,device=110e,subsystem-vendor=17cb,subsystem-device=110e,qmi-chip-id=2,qmi-board-id=255'` 重做容器（现行两个候选名字用 17aa/e0e6，见 §2.4）→ ③ 同时更新 `scripts/fw-device-window.sh` 的 `BDF_NAME_VARIANT`/`BDF_NAME_NOVARIANT`（否则护栏 rc=2 会挡住，而这是它应有的行为）→ ④ 才轮到设备窗 `--apply bdf --board-name '<N1>'` |
| **预期输出** | 重启后 `dmesg` 出现（dynamic debug 打开时）`boot using board name '…17cb…110e…'` + `using board api 2`；`dmesg | grep -c "failed to fetch board data"` == 0；wlan0 起、关联、ping 通 |
| **该停** | 出现 `failed to fetch board data for <name> from …/board-2.bin` ⇒ 名字不匹配（回落 board.bin，功能上等于没换）⇒ 停，回 ② 重做名字，**不要**猜着装；换件后 wlan0 不出现 / 无 IPv4 ⇒ 立刻回滚（设备里 `board.bin` 未被动，回滚 = 恢复 board-2.bin 原件 sha `1abee713…`） |

### 6.3 ACF（可做，但要认清是 no-op）

| | 内容 |
|---|---|
| **第一步** | `sha256sum /lib/firmware/awinic/y700-gen4-speakers.bin`（应 == 候选 `9f2a14b4…`）——先证明「无差别」，再决定还做不做 |
| **预期输出** | `--apply acf` 的 put/回读 sha 都 == `9f2a14b4…`；重启后 `dmesg | grep -cE "amplifier profile load failed|PLL lock failed|amplifier ready failed"` == 0；`/proc/asound/cards` 仍是 1 张 `LenovoY700Gen4`；9-0034/9-0037 仍 bound；`speaker-test`/一次真播放有声 |
| **该停** | 出现上述三条 error 任一 ⇒ 声卡/probe 已坏（多半是件损坏或写坏）⇒ 回滚并重启；声卡从 1 张变 0 张 ⇒ 停；`--verify acf` 报 rc=3（件比启动时间新）⇒ 正常，重启后重跑，别当失败 |
| **备注** | 若目的只是演练 `device-ctl put` + 备份 + 回滚通道，仍建议**不要**拿它当「ACF 升级」记账：本轮已证字节无变化 |

---

## 7. 待裁决 / 开放风险

1. **BDF 的路线要调用方拍**：按本轮证据，BDF 这一件的**前置条件是内核改动 + 重新生成容器 + 更新脚本常量**，
   不是一次固件替换。若设备窗只想「换一个文件」，BDF 应**从本轮设备窗移除**（否则只是把 2.2 MB 写进一个不会被打开的文件）。
2. **预案口径要修**（本轮不改脚本，按硬约束）：`scripts/fw-device-window.sh` 头注 ①「只有 7.3.1 有 `board_api1_only`、
   7.4 已无」→ 实际在机 **7.3.6 基线也有**；`plan_bdf()` 第 0 步的「dmesg 取名字」在 api1-only 内核上恒空。
   `BDF_NAME_*` 常量用 `subsystem-vendor=17aa,subsystem-device=e0e6`，与实机 `17cb/110e` 不符。
3. **`versions/vk-kernel-identity.tsv` 把 vk199 标 `src_missing`**，而源树存在于 `build/replay-20261129/pristine-7.3.6`
   （只是不在 `linux/` 约定路径）。这是登记口径问题，会让后来人误判「在机内核无源可核」。建议单独登记，别在本轮改。
4. **ACF 是否还要做**：本轮证明它与现件同 sha；若无其他议题，建议记为「已在位，无需替换」，只保留回滚/通道演练价值。
5. haptic 只有 `input` FF，没有 LED class 暴露（`/sys/class/leds` 无 aw86927 条目）——这是驱动设计，不是缺件；
   后续若有人按 LED 路径做判据会恒假阴性。

---

## 8. 复核记录

设备在线（本轮最后一次交互）：

```console
$ ssh elden-root 'uptime; date -u'
 20:46:25 up 11:22,  4 users,  load average: 0.08, 0.04, 0.01
2026年 12月 01日 星期二 12:46:25 UTC
```

工作区（本轮唯一新增 = 本文件；其余条目为**并发会话**在同一仓库的改动，20:41 之后出现，非本轮所写）：

```console
$ git status --porcelain            # 20:49 收尾时刻
 M ".pi/plans/2026-12-01-查漏补缺派发.md"
 M scripts/gate-board-dts-pure-upstream.sh
 M versions/dt-pure-upstream-baseline.tsv
?? patches/upstream/board-dts-conformance-20261201/0005-arm64-dts-qcom-sm8750-lenovo-elden-drop-undeclared-vdda-supply-from-pcie0.patch
?? archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md
?? archive/20261219-reports-old/t83-device-readonly-forensics-20261201.md      ← 本轮唯一写入
?? archive/20261219-reports-old/t84-phosh-1165-comment-20261201.md
?? versions/dt-local-binding-whitelist.tsv
```

（20:40 本轮开始时的 `git status --porcelain` 为**空**；其余条目的 mtime 落在 20:41–20:48，并在本轮进行中继续增加
（20:46 时还没有 `archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md`），对应 T82/T84/gate 三条并发线在本仓库的工作，均非本轮所写。
本轮对仓库的写入只有 `archive/20261219-reports-old/t83-device-readonly-forensics-20261201.md` 一个文件；未 commit。）

### 引用的行号速查

| 事实 | 位置 |
|---|---|
| `.board_api1_only = true`（peach hw2.0） | `build/replay-20261129/pristine-7.3.6/drivers/net/wireless/ath/ath12k/wifi7/hw.c:822` |
| `if (board_api1_only) goto api1` | 同树 `ath12k/core.c:541`（fetch_bdf）；另 584/597/637（regdb 等） |
| 名字格式串（含 subsystem-*） | 同树 `ath12k/core.c:242-249`；`bdf_search` 设定 `wifi7/pci.c:171-172` |
| 精确名字匹配 | 同树 `ath12k/core.c:353`（`board_ie_len != strlen(boardname)`） |
| 文件名常量 `board.bin` / `board-2.bin` | 同树 `ath12k/hw.h:94-95`；`ATH12K_BOARD_ID_DEFAULT 0xFF` = `ath12k/qmi.h:41` |
| 触觉卡表条件 / 失败文案 | 同树 `drivers/input/misc/aw86927.c:792` / `:1123` |
| ACF 加载点 / 失败文案 | 同树 `sound/soc/codecs/aw88461.c:201-250` / `:513` |
