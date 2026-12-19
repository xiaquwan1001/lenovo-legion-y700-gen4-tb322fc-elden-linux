# T83 · A/G 类「真自造」两件：haptic 波形 + ath12k BDF 容器（2026-12-01，host 侧）

> **范围**：`archive/20261219-reports-old/firmware-blob-reimplementation-feasibility-20261201.md` 里 A 类第 15 件
> （`awinic/y700-gen4-haptic.bin`，完全可自造）与 G 类第 5 件（`ath12k/PEACH/hw2.0/board-2.bin`，
> 容器自造 + 内容裁剪）。**不做**同批的 speaker ACF、tplg、qdss 三件。
>
> **硬边界（本轮实际遵守）**：不 commit；**不碰设备**（全程零 ssh、零 `/lib/firmware` 写入）；
> 不改 `TASKS/`、`INDEX.md`、`scripts/`、`versions/firmware-manifest.tsv`；
> 唯一写入 = `tools/fwgen/**`（新）+ 本报告 + `reports/artifacts/t83-fwgen/`（8 件，合计 444 KiB）；
> 未派二级代理。
>
> **证据等级**：`[实测]` = 本轮命令输出（贴在下文）；`[文件]` = 引本仓文件:行；`[推断]` = 推理；
> `[未证]` = 明确缺证据。厂家原件不在本仓，均在 `/opt/elden/mobian-rootfs/lib/firmware/`（与设备同 sha）。

---

## 0. 一页结论

| # | 件 | 结论 | 判据 |
|---|---|---|---|
| 1 | `awinic/y700-gen4-haptic.bin`（5 881 B） | **格式完全解出** = 校验和 + 基址 + version + 14 条 `(start,end)` + 连续载荷；`parse → emit` 与厂家件**逐字节相等** | 两侧 sha256 均 `6413c0c0…2cff3` `[实测]` |
| 2 | 自造波形（4 个 profile） | 全部过同一条驱动校验链；**`gen --profile sine --version 0x01` 的 SRAM 像与上游驱动内置表逐字节相同** | `verify` 0 error × 4；107 B 像两侧 sha `aec6dd3b…` `[实测]` |
| 3 | `ath12k/PEACH/hw2.0/board-2.bin`（2 253 964 B） | **可裁剪可重打包**：25 board + 1 regdb → 1 board + 1 regdb，**2 253 964 → 113 328 B（−94%）**；`--info` 关键字段全同、载荷逐字节同 | §3.2 `[实测]` |
| 4 | **★ 本轮最重要的发现** | 容器里的 board 名字是 `device=1107`（WCN7850），**本机 PCI 是 `17cb:110e`**；驱动按**精确字符串**匹配（`core.c:353-357`）⇒ **只把 `board_api1_only` 改 false 不会走到 api_n 的 board**，会掉回 api1 的 `board.bin`。要么改名字（本轮第三次交付 `board-2-peach-110e.bin`），要么维持 api1 | §3.3 `[文件]`+`[实测]` |

也就是说：**haptic 这件已经从「厂家二进制」变成「我方产物」（可分发内容干净了）；BDF 这件只把「容器」变成了我方产物，字节仍是厂商标定值，而且要用起来必须先改名字**——不改名字，白改 `board_api1_only`。

上机判据（本轮不做）见 §4（haptic）/ §5（BDF）。

---

## 1. 复现命令与环境

```sh
# 厂家原件（只读；设备同 sha）
V=/opt/elden/mobian-rootfs/lib/firmware
sha256sum $V/awinic/y700-gen4-haptic.bin            # 6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3
sha256sum $V/ath12k/PEACH/hw2.0/board-2.bin         # 1abee7132dbccb523cca44a8de4e8968aa7bf5a5fcc032c338f687f94ea5bf4e
wc -c $V/awinic/y700-gen4-haptic.bin $V/ath12k/PEACH/hw2.0/board-2.bin   # 5881 / 2253964

# 官方容器工具（单文件 python，无依赖）
timeout -k 5 90 curl -sSfL -o /tmp/ath12k-bdencoder \
  'https://raw.githubusercontent.com/qca/qca-swiss-army-knife/master/tools/scripts/ath12k/ath12k-bdencoder'
python3 /tmp/ath12k-bdencoder -i $V/ath12k/PEACH/hw2.0/board-2.bin | head -4   # 25 board + 1 regdb

# 本报告两件
python3 tools/fwgen/aw86927-waveform.py parse   $V/awinic/y700-gen4-haptic.bin
python3 tools/fwgen/aw86927-waveform.py emit    --in $V/awinic/y700-gen4-haptic.bin --out /tmp/rt.bin
python3 tools/fwgen/aw86927-waveform.py verify  --blob /tmp/rt.bin --against $V/awinic/y700-gen4-haptic.bin
tools/fwgen/board2-trim.sh --in $V/ath12k/PEACH/hw2.0/board-2.bin \
  --match 'subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger' \
  --out reports/artifacts/t83-fwgen/board-2-le-eiger.bin
```

环境：`python3` 3.14（宿主）、`ath12k-bdencoder` 取自 qca-swiss-army-knife master（2026-12-01 取，25963 B）。
工具说明与本轮全部命令的原始输出见 `tools/fwgen/README.md` 与 §2/§3 的引用块。

---

## 2. haptic：`awinic/y700-gen4-haptic.bin`（A 类，完全自造）

### 2.1 格式（从驱动装载路径逐行反推，不是猜的）

`aw86927_ram_load()`（`drivers/input/misc/aw86927.c:761-839`）只做四件事：`request_firmware()`
（`:777`）→ 校验链（`:779-800`）→ 把 **offset 4 之后的所有字节**顺序写进 SRAM、起始地址取头里的
`base`（`:806-819`）→ 分 16 B 区块回读比对（`:820-830`，不一致 `-EILSEQ`）。所以格式是：

| offset | 类型 | 含义 | 驱动依据 |
|---|---|---|---|
| 0 | `__be16` | `checksum = sum(byte[2:]) & 0xffff` | `:783-788` |
| 2 | `__be16` | `base`（第一个被写入字节的 SRAM 地址，≥ `0x800`） | `:786-789` |
| 4 | `u8` | `version`（SRAM 第一个字节，驱动**完全不校验**） | 无（`:806` 起整段照写） |
| 5 | N × (`__be16` start, `__be16` end) | 波形表，`end` 含端点，`N = (first-base-1)/4` | `:787-793` |
| 5+4N | 字节串 | 波形采样（二进制补码），连续铺到 `base+size-5` | `:816-819` |

**offset 4 为什么不是表头**：驱动拿 `first = be16(data+5)` 当「第 1 条波形的 SRAM 地址」，而载荷从
`data+4` 开始写 ⇒ SRAM 布局 = `[version][(start,end) × N][采样]`，`first = base+1+4N`。
这与驱动自带头 `sram_waveform_header`（`:240-252`）里的 `start_address = RAM_BASE + 5` **完全吻合**
（`sizeof(header)` = 1+2+2 = 5），即 `version` 就是那个结构体里的 `version` 字节。厂家件把它写成 `0x85`
（驱动自带头写 `0x01`），驱动两者都不看。

`[实测]` 厂家件解出来（`parse` 输出，节选）：

```
size            5881 B
checksum        stored 0x2147 computed 0x2147
base            0x0800
version         0x85
waveforms       14
payload         5820 B at 0x0839
sha256          6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3
  [ 1] 0x0839..0x0974   316 B      [ 8] 0x14d0..0x1601   306 B
  [ 2] 0x0975..0x0a64   240 B      [ 9] 0x1602..0x16ba   185 B
  [ 3] 0x0a65..0x0ba0   316 B      [10] 0x16bb..0x17aa   240 B
  [ 4] 0x0ba1..0x0fd2  1074 B      [11] 0x17ab..0x18a5   251 B
  [ 5] 0x0fd3..0x1104   306 B      [12] 0x18a6..0x1932   141 B
  [ 6] 0x1105..0x12b7   435 B      [13] 0x1933..0x1c13   737 B
  [ 7] 0x12b8..0x14cf   536 B      [14] 0x1c14..0x1ef4   737 B
```

14 条波形地址 `0x839..0x1ef4` **严丝合缝无缝**（每条 `start = 上一条 end + 1`），最后一条的 `end`
正好是 `base + size - 5` ⇒ 「一个 blob 存 14 种手感、DT 用 `awinic,ram-waveform-index` 选第几条」。
本板 DT 选的是 **第 4 条**（`sm8750-lenovo-elden.dts:2085/2099` 两路都是 `<4>`，= 1074 B 那条最长波形）。

### 2.2 round-trip 判据：parse → emit 逐字节相等 `[实测]`

```
$ python3 tools/fwgen/aw86927-waveform.py emit   --in VENDOR.bin --out /tmp/t83-fwgen/roundtrip.bin
re-serialising VENDOR.bin from its parsed model
wrote /tmp/t83-fwgen/roundtrip.bin: 5881 B sha256 6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3

$ python3 tools/fwgen/aw86927-waveform.py verify --blob /tmp/t83-fwgen/roundtrip.bin --against VENDOR.bin
driver check chain (aw86937, waveform_index 1): 0 error(s)
byte compare: /tmp/t83-fwgen/roundtrip.bin vs VENDOR.bin
  size   5881 vs 5881
  sha256 6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3
         6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3
  result IDENTICAL (byte for byte)          # rc=0
```

**两侧同一个 sha256 ⇒ 格式理解正确**（5 820 B 载荷 + 61 B 头/表全部被无损重建）。
`verify` 复放的就是 `:779-800` 那条链（长度窗 → 校验和 → `base ≥ 0x800` → `base+size-4 ≤ sram_end`
→ 表对齐 `(first-base-1)%4` → `first` 在载荷内 → `waveform_index` 不超表长 → 选中波形的
`start/end` 合法），`aw86937`（本机型号）的窗口 `sram_end = 0x2000`、上限 `6144 B`。

### 2.3 自造波形：4 个 profile，全部自验通过 `[实测]`

| profile | 条数/采样 | 产物 sha256 | `verify` |
|---|---|---|---|
| `sine` | 1 × 102（= **上游驱动自带表**） | `6c2d5535…0f73` | 0 error |
| `sine-formula` | 1 × 102（`round(84·sin(i/16.25))`，可变幅度） | `2d87bf02…006a` | 0 error |
| `sine3` | 3 × 102（0.5/0.75/1.0 × 峰值） | `9e6bf9ca…801a` | 0 error |
| `sine4` | 4 × 102（0.25/0.5/0.75/1.0 × 峰值） | `7f81d4b1…4440` | 0 error（含 `--waveform-index 4`） |

**为什么要 `sine4`**：本板 DT 写 `<4>`，而 `:792` 用 `waveform_index > (first-base-1)/4` 卡表长
⇒ 单条波形的 blob 配本板 DT 会在 probe 里 `-EINVAL`。`verify` 能抓到这个错，不是摆设 `[实测]`：

```
$ verify --blob haptic-gen-sine.bin --waveform-index 4      → 1 error: waveform_index 4 > 1 waveforms   (rc=1)
$ verify --blob haptic-gen-sine4.bin --waveform-index 4     → 0 error                                   (rc=0)
$ verify --blob VENDOR.bin --waveform-index 14 → 0 error ; --waveform-index 15 → 1 error (14 条上限)
$ verify --blob VENDOR.bin --model aw86927     → 1 error: length 5881 B outside 9..2048 (AW86927 窗口只有 4 KiB)
```

**「等价」的硬证据**：`gen --profile sine --version 0x01` 出来的文件，`offset 4` 之后的 107 B
与上游 `aw86927_ram_init()` 写进 SRAM 的像**逐字节相同**（即 `[0x01][0x0805][0x086a][102 采样]`）：

```
upstream SRAM image      107 B  sha256 aec6dd3b8a3d047ea0af9020a66181faf563bc52bc99d02bfcc7b1572ba93cf8
gen sine --version 0x01, file[4:]  107 B  sha256 aec6dd3b…93cf8      equal: True
```

所以「自造件不是瞎造的」这一点有强锚：**同一条正弦、同一个地址布局、同一份驱动认可的字节**。

### 2.4 「未标定」到底差在哪（必须写明）

1. **幅度/包络是算出来的**，没有按这颗 LRA 实测谐振点/位移标定 ⇒ 能振、能过校验链、手感存在，
   **不保证**与厂家第 4 条波形同感。真要等价只能上机逐个 `fftest` 对比。
2. **驱动注释里的公式是近似的**：`round(84·sin(i/16.25))` 与上游表 102 点里 **70 点差 +1**
   `[实测]`，所以 `sine-formula` 与 `sine` 并非同一份字节；`sine` 用的是驱动**实际**数组（逐字节抄）。
3. **`version = 0x85` 是不透明的**：驱动不校验，但芯片播放时会从 SRAM 读这个字节（上游值 `0x01`、
   厂家 `0x85`）。自造件默认沿用厂家 `0x85`，`--version` 可改，**两种都能过驱动的链，芯片认哪个未证**。
4. 第 3 条的兜底观察点在设备侧：`ram_load` 写后 16 B 回读（`:820-830`），**回读不一致 = `-EILSEQ`（-84）**
   ⇒ probe 直接失败、`input` 设备不出现。这是「版本字节/写入路径是否被芯片接受」的唯一 host 看不见的面。

---

## 3. BDF：`ath12k/PEACH/hw2.0/board-2.bin`（G 类，容器自造 + 内容裁剪）

### 3.1 容器与工具

容器 = 20 B 签名 `QCA-ATH12K-BOARD`（含 `\0` 补齐到 4 字节对齐，`core.c:449-471`）+ 若干
`struct ath12k_fw_ie`（`id`/`len`/`data`，每段 `ALIGN(len,4)`）。读写全交给官方
`ath12k-bdencoder`（`--info/--extract/--create`），我方只做「选哪条 + 前后自检 + 回环比对」
（`tools/fwgen/board2-trim.sh`）。

`[实测]` 源件：`FileSize 2253964`、**25 board + 1 regdb（`bus=pci`，24 310 B）**。
本机 PCI 是 `17cb:110e`、subsystem `17aa:e0e6`（`driver-gap-device-audit-20261127.md:118`），
容器里同时有 **3 条** `17aa/e0e6` 的 board（同名不同 `variant`）：

| # | 名字尾部 | BoardLength | BoardMD5 |
|---|---|---|---|
| 20 | `…e0e6,qmi-chip-id=2,qmi-board-id=255`（无 variant，与 `1eac/8003` 共用） | 88 760 | `c7df3ef8…f8ba` |
| 21 | `…,variant=LE` | 88 972 | `9e504402…10b` |
| 22 | `…,variant=LE_Eiger` | **88 816** | `a62753db…08c` |

任务指定的「本机那一个 board（88 816 B）」= #22 `variant=LE_Eiger`（与
`firmware-blob-reimplementation-feasibility-20261201.md:157` 的判定一致）。#20 与 #22 前 88 760 B
里 **8 686 B 不同（9.8%）** `[实测]` ⇒ 不是同一份校准的两个副本，#20 那份被 4 个条目共用（通用值）。

### 3.2 裁剪产出与自检 `[实测]`

```
$ tools/fwgen/board2-trim.sh --in VENDOR.bin --match '…variant=LE_Eiger' --out board-2-le-eiger.bin
== source container
1abee7132dbccb52…bf4e  VENDOR.bin            bytes 2253964
== extract
   board: bus=pci,vendor=17cb,device=1107,…,qmi-board-id=255,variant=LE_Eiger.bin
== --info field self-check
source: 25 board / 1 regdb
trimmed: 1 board / 1 regdb
  board names  OK  ['bus=pci,vendor=17cb,device=1107,…,qmi-board-id=255,variant=LE_Eiger']
  board length OK  88816
  board crc32  OK  8bbb0ee9
  board md5    OK  a62753db8ca8592ff525d024214cc08c
  regdb bus=pci    OK  len 24310 crc32 1088e5a6 md5 5fa3f08e14d16982a3847d305fb993eb
== payload round-trip
   payload 88816 B occurs 1x in the source container at ['0x1df0b0']
   …/full/…LE_Eiger.bin == …/rt/…LE_Eiger.bin (byte for byte)
== size
   2253964 -> 113328 bytes (-2140636, saved 94%)
```

四个自检点全部通过：**① `--match` 恰好命中 1 条**（宽松子串会命中 3 条 ⇒ 脚本直接失败，本轮踩过一次）；
**② 裁剪后 board 数 = 1，`names/length/crc32/md5` 与源件里那条逐字段相同**；
**③ regdb 的 `names/length/crc32/md5` 不变**；**④ 新容器再 `--extract` 出的 board 件与源件抽出的同名件
`cmp` 逐字节相等**，且该载荷在源容器里的原始字节区间被定位到 `0x1df0b0`（唯一一处）。

体积：**2 253 964 → 113 328 B**（−2 140 636 B / −94.98%）；`--info` 的 `FileCRC32/FileMD5` 自然变了
（容器内容变了），这是**预期**，不是字段漂移。

### 3.3 ★ 名字对不上：`device=1107` vs 本机 `device=110e`

驱动拼名字的链路 `[文件]`：`ath12k_core_create_board_name()`（`core.c:265-271`）→
`__ath12k_core_create_board_name()`（`:221-259`），PEACH 走
`ATH12K_BDF_SEARCH_BUS_AND_BOARD`（`wifi7/pci.c:171-172`，`case PEACH_DEVICE_ID`）⇒ 名字 = 

```
bus=pci,vendor=%04x,device=%04x,subsystem-vendor=%04x,subsystem-device=%04x,qmi-chip-id=%d,qmi-board-id=%d[,variant=%s]
```

其中 `vendor/device/subsystem-*` 直接取 PCI config（`pci.c:1568-1571`）。本机 lspci =
**`17CB:110E`**（`PEACH_DEVICE_ID = 0x110e`，`wifi7/pci.c:22`），而容器里 25 条名字**全部**写的是
`device=1107`（WCN7850 的 ID）⇒ 驱动拼出的名字与容器里任何一条都**不相等**。

匹配是**精确字符串**，不是前缀/通配：`ath12k_core_parse_bd_ie_board()` 先
`board_ie_len != strlen(boardname)` 再 `memcmp`（`core.c:353-361`）⇒ 差一个字符也 `-ENOENT`，
最终掉到 api1 的 `board.bin`（`core.c:563-578`，「`failed to fetch board data for …`」+ `failed to fetch board.bin`）。

`variant` 也一样要精确：`ath12k_core_check_smbios()`（`core.c:801-810`，`dmi_walk` 扫 SMBIOS type）
或 `ath12k_core_check_dt()`（`:829-848`，DT 属性 `qcom,calibration-variant`）；本板 DTS **没有**该属性
（`grep -rn calibration-variant` 在 elden dts 零命中），SMBIOS 是否存在取决于启动链（UEFI 起才有）。

**结论**：把 `board_api1_only` 改成 false 单独做**不会生效**（会静默回落 api1，功能上「看起来没变化」）。
真正要做的是**自造容器把名字改成驱动要的那串**——这恰好是「容器自造」这件事的正当用途。本轮因此多出
两个改名产物（§3.4 #3/#4），载荷字节一个没动（crc32/md5 与源件那一条相同）。

### 3.4 交付的 4 个容器（装哪个见决策表）

| # | 文件 | board 名里的 `device=` | `variant` | payload | 用途 |
|---|---|---|---|---|---|
| 1 | `board-2-le-eiger.bin` | `1107`（原名，任务指定） | `LE_Eiger` | 88 816 / `a62753db…` | 任务口径的「只留本机那一条」，名字保持原样 |
| 2 | `board-2-no-variant.bin` | `1107`（原名） | 无 | 88 760 / `c7df3ef8…` | 名字保持原样的另一条（通用值） |
| 3 | `board-2-peach-110e.bin` | **`110e`**（改名） | `LE_Eiger` | 88 816 / `a62753db…` | **本机 SMBIOS 有 `variant` 时该装这个** |
| 4 | `board-2-peach-110e-novariant.bin` | **`110e`**（改名） | 无 | 88 760 / `c7df3ef8…` | **本机无 SMBIOS/无 variant 时该装这个**（`[推断]` 更可能） |

四个件的共同点：1 board + 1 regdb、113 328/113 372 B、regdb 逐字节仍是 `5fa3f08e…`、载荷与源件那一条
逐字节相等（§3.2 的自检对每个件都跑过）。区别只有「哪条载荷」+「名字里 `device=`/`variant=`」。

`[实测]` 改名件的 `--info`（`board-2-peach-110e.bin`）：

```
FileSize: 113328
BoardNames[0]: 'bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger'
BoardLength[0]: 88816      BoardCRC32[0]: 8bbb0ee9      BoardMD5[0]: a62753db8ca8592ff525d024214cc08c
RegdbNames[0]: 'bus=pci'   RegdbLength[0]: 24310        RegdbMD5[0]: 5fa3f08e14d16982a3847d305fb993eb
```

**仍然未定的两个输入**（只能设备侧取证，本轮不碰设备）：
① `qmi-chip-id`/`qmi-board-id` 取自 FW 的 QMI target info（`chip_id 0x2` 已由
`archive/20261219-reports-old/device-probe-20261201.md:51` 的 dmesg 证过；`board_id` 是否是 255 **未证**，容器里我们这条
是 255）；② `variant` 是否存在（SMBIOS）。驱动在失败时会把**它真正想要的名字**打印出来
（`core.c:570`：`failed to fetch board data for %s from %s`）⇒ 这是最省事的一次取证，见 §5 步骤 1。

### 3.5 风险 / 边界

1. **许可**：裁完仍是厂商标定数据（天线/PA 校准），只解决「体积 + 只留本机所需」，**不等于可分发**。
2. **wrong-board 风险**：#20 与 #22 差 9.8% 字节；选错不会烧硬件，但射频指标/法规功率可能不对 ⇒
   以 §5 的 dmesg 名字为准，不要凭猜测装。
3. **api_n 的返回值**还会经 QMI 下发给 FW（`qmi.c:3466/4424`），**FW 吃不吃这套 board data 是未知**
   （`firmware-blob-reimplementation-feasibility-20261201.md:35` 的「接受与否取决于 FW」）⇒ 即使名字对了、
   dmesg 干净，「能关联」仍要实测。
4. **容器里 regdb（24 310 B）与 api1 的 `regdb.bin`（24 278 B）不是同一份**（首 4 字节
   `78 e8 04 00` vs `96 c9 04 00`）⇒ 走 api_n 后法规域数据来源会**换一份**，需要复核 `iw reg get`。
5. 本轮**只读**宿主 `/opt/elden/mobian-rootfs`（不是设备根）；`/tmp` 的中间件（含厂家件副本）不入库。

---

## 4. 上机验证清单 · haptic（本轮不做，逐步给判据）

前置：`scp` 只传单文件；设备侧只写 `/lib/firmware/awinic/`（可回滚）。

```sh
# 0. 记录现状（只读）：三个数都要留底
ssh elden-root 'sha256sum /lib/firmware/awinic/y700-gen4-haptic.bin; \
  ls -l /lib/firmware/awinic/; dmesg | grep -E "aw86927|sram" | tail -20'
# 期望：sha 6413c0c0…（厂家件）；无 "Failed to init aw86927 sram"

# 1. 备份 + 换件（sine4 = 4 条波形，配 DT 的 ram-waveform-index = <4>）
ssh elden-root 'cp -a /lib/firmware/awinic/y700-gen4-haptic.bin /lib/firmware/awinic/y700-gen4-haptic.bin.vendor'
scp reports/artifacts/t83-fwgen/haptic-gen-sine4.bin elden-root:/lib/firmware/awinic/y700-gen4-haptic.bin

# 2. 重新 probe（两路控制器，I2C 6-005a / 6-005b）
ssh elden-root 'for a in 6-005a 6-005b; do echo $a > /sys/bus/i2c/drivers/aw86927-haptics/unbind; \
  echo $a > /sys/bus/i2c/drivers/aw86927-haptics/bind; done'

# 3. 判据 A：写入成功 + 回读一致（无 -EILSEQ）
ssh elden-root 'dmesg | tail -40 | grep -E "aw86927|Failed to init aw86927 sram|EILSEQ"'
#   通过 = 无 "Failed to init aw86927 sram"，且两路 input 设备都在：
ssh elden-root 'grep -l . /sys/class/input/input*/name 2>/dev/null | xargs -r grep -H aw86927-haptics'
#   ★ 失败码对照：ram_load 的回读不一致返回 -EILSEQ = **-84**，probe 会打印
#     "Failed to init aw86927 sram: -84"；驱动不回显字符串 "EILSEQ"，所以 grep 要同时匹配 -84

# 4. 判据 B：震动可感（人）
ssh elden-root 'fftest /dev/input/eventN'       # 或 evtest，选 "aw86927-haptics" 那个；发 FF_RUMBLE
#   通过 = 两路分别有可感震动（左/右各试，`6-005a`=左 `6-005b`=右）
#   注：driver 只把 DT 选中的第 4 条波形用于 rumble（WAVSEQ1 = waveform_index），
#       想看「弱/中/强」差异得改 DT 的 awinic,ram-waveform-index 再测

# 5. 回滚
ssh elden-root 'mv /lib/firmware/awinic/y700-gen4-haptic.bin.vendor /lib/firmware/awinic/y700-gen4-haptic.bin; \
  echo 6-005a > /sys/bus/i2c/drivers/aw86927-haptics/unbind; echo 6-005a > /sys/bus/i2c/drivers/aw86927-haptics/bind'
```

**判定表**：`Failed to init aw86927 sram: -84` ⇒ 写入/回读不一致（多半是 `version` 字节或时序，换
`--version 0x01` 的件再试）；`-22`（EINVAL）⇒ 校验链在设备上也没过（先跑 host 侧 `verify
--waveform-index 4`）；probe 成功但**手感很弱/发麻** ⇒ 只是幅度未标定（预期内，不是失败）。

---

## 5. 上机验证清单 · BDF（本轮不做）

前置：需要**重编内核**（`board_api1_only = false`，`wifi7/hw.c:822`），属「上机 + 人肉看 dmesg」，
按项目规则先过 QEMU 对照不适用（PCIe WCN 无法在 QEMU 复现），显式记录为「需上机」。

```sh
# 0. 现状取证（只读）：确认是 api1 路径 + 记录首探 -110 的既有噪声
ssh elden-root 'dmesg | grep -iE "ath12k|board.bin|board data" | tail -30; \
  ls -l /lib/firmware/ath12k/PEACH/hw2.0/; iw reg get | head'

# 1. ★ 先拿到「驱动真正想要的名字」（最省的一次取证，不改任何东西）
#    用一个**故意不含任何 board 的**容器（或直接把 board-2.bin 临时换成只有 1 条错名 board 的件），
#    api1 兜底失败路径会把名字打出来（core.c:570）。更稳妥的做法是先做步骤 2+3，
#    看是否出现 "failed to fetch board data for bus=pci,…,device=110e,…,qmi-board-id=?…" —— 那就是答案。
#    ⇒ 用打印出来的名字回宿主重跑 board2-trim.sh（--set-name OLD NEW），选 §3.4 的 #3/#4 对号入座。

# 2. 换容器（备份原 vendor 件）
ssh elden-root 'cp -a /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin.vendor'
scp reports/artifacts/t83-fwgen/board-2-peach-110e.bin elden-root:/lib/firmware/ath12k/PEACH/hw2.0/board-2.bin

# 3. 内核：wifi7/hw.c:822 的 board_api1_only = true → false，重编 + 部署 + 重启
scripts/build-kernel.sh            # 项目唯一入口；RAM 起新核前先部署整套 /lib/modules/<UTS>

# 4. 判据 A：ath12k 走了 api_n 且拿到 board
#    ★ 注意既有噪声：冷起首探常失败 "failed to start mhi: -110"，由 ath12k-rescan 兜底重探；
#      真正的 BDF 判据在**第二次 probe** 之后
ssh elden-root 'dmesg | grep -iE "ath12k.*(board|bdf|api)|failed to fetch board data|qmi failed to load"'
#   通过 = 没有 "failed to fetch board data for ..."、没有 "qmi failed to load board data file:"
#          且 wlan0 出现： `nmcli -t device status` / `ip -br link show wlan0`
#   失败 = "failed to fetch board data for bus=pci,..." ⇒ 名字还是不对（把打印出来的名字喂给 --set-name）
#   失败 = "qmi failed to load board data file:-22" ⇒ FW 不吃这套 board data（回滚，维持 api1）

# 5. 判据 B：能关联（WiFi 可用）
ssh elden-root 'nmcli -t device wifi list --rescan yes | head; nmcli device wifi connect "<SSID>" password "<PSK>"'
ssh elden-root 'iw dev wlan0 link'   # 通过 = 有 SSID/信号/速率
ssh elden-root 'iw reg get'          # 顺带核对法规域来源（api_n 后 regdb 来自容器的 24310 B 那份）

# 6. 回滚
ssh elden-root 'mv /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin.vendor /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin'
# 内核侧把 board_api1_only 改回 true 重编（基线行为）
```

**可选佐证（dbg 行）**：`using board api %d`（`core.c:586`）与 `boot using board name '%s'`（`:250`）都是
`ATH12K_DBG_BOOT`，默认不打印；要看得走项目既有做法（免重编，`archive/20261219-reports-old/e3-wcn-dyndbg-20261014.md` §0）：
cmdline 加 `dyndbg="file core.c +p"`（ath12k 走 `/sys/kernel/debug/dynamic_debug/control` 亦可）。

---

## 6. 本轮边界遵守与未做

| 项 | 状态 |
|---|---|
| 不 commit | ✅ 全部留在工作树；`git status --porcelain` 只有本轮的 `tools/fwgen/**`、本报告、`reports/artifacts/t83-fwgen/**` |
| 不碰设备 | ✅ 本轮零 ssh、零 `/lib/firmware` 写入；§4/§5 只是清单 |
| 不改 `TASKS/` `INDEX.md` `scripts/` `versions/firmware-manifest.tsv` | ✅ 未改（manifest 建议 diff 在 feasibility 报告里已有，本轮不重复） |
| 产物 ≤ 2 MB、大件不入库 | ✅ 8 件合计 454 374 B（444 KiB，最大单件 113 372 B）；厂家原件（5 881 B / 2.25 MB）不入库，只留 sha |

**入库口径提醒（`[实测]` `git check-ignore -v`）**：本仓 `.gitignore` 里
`/tools/*`（第 20 行）与 `reports/artifacts/**`（183 行，仅放行 `md/txt/tsv/json/sha256`）会让
**本轮的工具与 `*.bin` 产物默认不被 git 跟踪**——`tools/fwgen/**` 要入库得用
`git add -f tools/fwgen/`（属仓策略决定，本轮不改 `.gitignore`）；
`reports/artifacts/t83-fwgen/MANIFEST.txt` 是可入库的（`.txt` 放行），里面记了厂家原件与 8 个产物的 sha256，
是「产物不在库、哈希在库」的落点。
| 未做 | haptic 的**幅度标定**（需上机测 LRA）；`version=0x85 vs 0x01` 芯片接受性（需上机）；BDF 的 `board_id`/`variant` 实际取值（需上机 dmesg）；speaker ACF / tplg / qdss 三件（不属本轮） |

---

## 7. 产物清单（`reports/artifacts/t83-fwgen/`）

| 文件 | 字节 | sha256 |
|---|---|---|
| `haptic-gen-sine.bin` | 111 | `6c2d553558750b3f6ee5a56c57fdb869935efea00039617a834071b96ef50f73` |
| `haptic-gen-sine-formula.bin` | 111 | `2d87bf02318bcce27d1763c1dee3cdc95b4ab9ba843c5a87530fa836ab78006a` |
| `haptic-gen-sine3.bin` | 323 | `9e6bf9cabebe6956216b2c9e99ab85fb77fb0bec8aa8b1634b968304e046801a` |
| `haptic-gen-sine4.bin` | 429 | `7f81d4b16e5b5a0c473b8c6abbd6fef6fb463f614b5b311796f81211a3f74440` |
| `board-2-le-eiger.bin` | 113,328 | `2d72e8fbdc9596c83fad2f64711a05a61726bce22629f4429b575af4a7197659` |
| `board-2-no-variant.bin` | 113,372 | `456fce83f4453a84b35302d0aa469e2305e32dfb691b0f4dd8145e35024178f7` |
| `board-2-peach-110e.bin` | 113,328 | `e9fabace716e62ca9f62caa3ebc7b54ffeb395a97c38ac3007230c70336e6da6` |
| `board-2-peach-110e-novariant.bin` | 113,372 | `c498684099052ed1b6b2f2e28d1d2b3fd24db6885b910695e64e0de9cea0b038` |

同目录 `MANIFEST.txt`（入库）记着上表 + 厂家原件 sha256。

工具：`tools/fwgen/aw86927-waveform.py`（parse/emit/verify/gen）、`tools/fwgen/board2-trim.sh`、
`tools/fwgen/README.md`（格式表、profile 表、spec JSON、自检点、许可边界）。
宿主侧中间产物（厂家件副本、逐 board 抽出件、往返件、原始日志）在 `/tmp/t83-fwgen/`、
`/tmp/t83-bdf/`，**不入库**。
