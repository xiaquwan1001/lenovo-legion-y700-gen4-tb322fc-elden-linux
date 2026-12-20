# tools/fwgen — 自造固件工具（host 侧，字节级可验）

本目录两件工具，对应 `reports/firmware-blob-reimplementation-feasibility-20261201.md`
里 A 类（可完全自造）/ G 类（容器可自造、内容仍需厂商标定）的两件：

| 工具 | 对象 | 性质 | 判据 |
|---|---|---|---|
| `aw86927-waveform.py` | `awinic/y700-gen4-haptic.bin`（5881 B） | **A**：格式已被 `aw86927.c` 完整解出，可自造 | parse → emit 与厂家件**逐字节相等**（sha256 同） |
| `board2-trim.sh` | `ath12k/PEACH/hw2.0/board-2.bin`（2 253 964 B） | **G**：容器自造 + 内容裁剪到本机那一项 | `--info` 关键字段不变 + 抽取件逐字节相等 |

两个工具都**只读厂家件、只写新文件**，不碰设备、不改 `TASKS/` 与 `scripts/`。
厂家原件不在本仓（`/opt/elden/mobian-rootfs/lib/firmware/...` 与设备 `/lib/firmware/`），
哈希记在 `reports/t83-fwgen-haptic-bdf-20261201.md` §1。

---

## 1. `aw86927-waveform.py` — AW86927/AW86937 RAM 波形固件

格式**不是**猜的，是从驱动的装载路径逐行反推出来的（`aw86927_ram_load()`，
`drivers/input/misc/aw86927.c:761-839`）：驱动把文件 **offset 4 之后的所有字节**
顺序写进芯片 SRAM，起始地址 = 头里的 `base`；播放时用 `(start, end)` 对定位到波形。

| offset | 类型 | 含义 |
|---|---|---|
| 0 | `__be16` | 校验和 = `sum(byte[2:]) & 0xffff`（`:783-788`） |
| 2 | `__be16` | `base`，第一个被写入字节的 SRAM 地址，须 ≥ `0x800`（`:789`） |
| 4 | `u8` | `version`，SRAM 里的第一个字节；**驱动完全不看**（厂家件是 `0x85`，驱动自带头是 `0x01`） |
| 5 | N × (`__be16` start, `__be16` end) | 波形表的 SRAM 地址，`end` 含端点；`N = (first - base - 1) / 4`，`first` = 第 1 条波形的 start（`:789-793`） |
| 5+4N | 字节串 | 波形采样（二进制补码），紧跟表、连续铺满到 `base + size - 5` |

厂家件 `y700-gen4-haptic.bin` 解出来是 **14 条波形**（316/240/316/1074/306/435/536/306/185/240/251/141/737/737 B，
地址 `0x839..0x1ef4` 连续无缝），这就是「一个 blob 存 14 种手感、DT 用
`awinic,ram-waveform-index` 选第几条」的由来。

### 用法

```sh
# 解结构（头 + 每条波形的地址/长度 + 校验和两侧）
tools/fwgen/aw86927-waveform.py parse  VENDOR.bin [--json]

# 重生成：解析 → 再序列化（round-trip 判据）
tools/fwgen/aw86927-waveform.py emit   --in VENDOR.bin --out OUT.bin
# 从参数/{JSON spec}生成
tools/fwgen/aw86927-waveform.py emit   --spec SPEC.json --out OUT.bin

# 生成「等价但未标定」的波形（自测用）
tools/fwgen/aw86927-waveform.py gen    --profile sine|sine-formula|sine3 --out OUT.bin

# 复放驱动的校验链；给 --against 时再做逐字节比对（相等 rc=0）
tools/fwgen/aw86927-waveform.py verify --blob OUT.bin [--against VENDOR.bin]
```

`verify` 复放的就是 `aw86927_ram_load()` 的那一条链，顺序与判据一致：
长度窗（aw86927 `≤2048` / aw86937·aw86938 `≤6144`）→ 校验和 → `base ≥ 0x800` →
`base + size - 4 ≤ sram_end` → 表对齐 `(first-base-1) % 4` → `first` 落在载荷内 →
`waveform_index` 不超表长 → 选中波形的 `start ≥ first`、`end ≥ start`、`end` 不越界。
写后 16 B 分块回读比对（`:820-830`）是运行时的 `-EILSEQ` 来源，host 侧只能保证「送进去的字节自洽」。

### profile 与「未标定」的边界

| profile | 内容 | 说明 |
|---|---|---|
| `sine` | 1 条 = **上游驱动自带表**（`aw86927_waveform[]`，102 采样） | 加上 `--version 0x01` 后，文件 offset 4 之后与上游 `aw86927_ram_init()` 写进 SRAM 的像**逐字节相同** ⇒ 这一段是「已知能振」的字节 |
| `sine-formula` | 1 条 = `round(amp·sin(i/16.25))`（`--amplitude`，默认 84） | 驱动注释里的公式；注意它与上游表**并非逐字节相同**（102 个点里 70 个差 +1），所以公式只能算近似 |
| `sine3` | 3 条 = 同一形状的三档幅度（0.5/0.75/1.0 × 峰值） | 演示「一个 blob 多条波形」 |
| `sine4` | 4 条 = 四档幅度（0.25/0.5/0.75/1.0 × 峰值） | **本板 DT 就是 `awinic,ram-waveform-index = <4>`**（`sm8750-lenovo-elden.dts:2085/2099`）⇒ 只有 ≥4 条的 blob 才能不动 DT 直接替换；`sine`/`sine-formula` 单条 blob 配 DT 的 4 会在 probe 里 `-EINVAL`，`verify --waveform-index 4` 也会报错（这是对的行为） |

**未标定** = 幅度/包络都是算出来的，没有按这颗 LRA 的实测谐振点/位移做标定；
能保证的是格式正确、校验链通过、手感存在，**不保证**手感与厂家件一致。
真要「手感等价」得按 `fftest` 逐个 index 试。

`emit` / `gen` 写盘前会把 **1..N 每一个 `waveform_index`** 都跑一遍 `verify` 的链
（新 blob 要能承接 DT 可能写下的任何索引）；`verify` 默认按 `--waveform-index 1`，
替本板自测时用 `--waveform-index 4`。

### spec JSON

```json
{"base": 2048, "version": 133,
 "waveforms": [{"amplitude": 84, "points": 102},
               {"samples_hex": "00050a0f14"}]}
```
带 `payload_hex` 时按「原样回填载荷 + 显式 start」处理（等价于 parse 出来的模型）。

---

## 2. `board2-trim.sh` — ath12k `board-2.bin` 裁剪重打包

容器格式（`QCA-ATH12K-BOARD` 20 B 签名 + 若干 IE）与读写全交给官方工具
`ath12k-bdencoder`（qca-swiss-army-knife，单文件 python），本脚本只做
「选哪一条 + 前后自检 + 回环比对」：

```
--info → --extract → 只留匹配的那 1 条 board（+ regdb）→ --create → --info → 再 --extract 比对
```

```sh
cp /tmp/ath12k-bdencoder            # 见报告 §1 的取件命令（raw.githubusercontent）
tools/fwgen/board2-trim.sh --in board-2.bin \
    --match 'subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger' \
    --out trimmed.bin
ATH12K_BDENCODER=/path/to/ath12k-bdencoder sh tools/fwgen/board2-trim.sh ...
```

自检点（任一不过即非零退出）：
1. `--match` 必须**恰好命中 1 条** board（子串匹配；以 `=` 开头 = 整名相等）；
2. 裁剪后 `--info` 的 board 数 = 1，且该条 `names/length/crc32/md5` 与源件里那条**逐字段相同**；
3. regdb 的 `names/length/crc32/md5` 不变（`--no-regdb` 才丢）；
4. 新容器再 `--extract`，抽出的 board 件与源件抽出的同名件 `cmp` 逐字节相等；
5. 该 board 载荷在源容器里的**原始字节区间**能被定位到（说明抽出的就是容器里那一段）。

`--match` 写法要在设备上确认：驱动的名字由 `ath12k_core_create_board_name()`
（`core.c:255-296`，PEACH 走 `ATH12K_BDF_SEARCH_BUS_AND_BOARD`）拼成
`bus=…,vendor=…,device=…,subsystem-vendor=…,subsystem-device=…,qmi-chip-id=…,qmi-board-id=…[,variant=…]`，
`variant` 只在 `bdf_ext` 非空时出现，来源 = SMBIOS type（`core.c:733-816`，`dmi_walk`）
或 DT `qcom,calibration-variant`（`core.c:829-848`）。本机 DTS 没有该属性 ⇒ 变体名是否出现
取决于 SMBIOS，见报告 §3.3（这是本件唯一未定的输入）。

**许可边界**：裁完仍然是厂商标定数据（每台机器的天线/PA 校准），
只解决「体积 + 只留本机所需」，**不等于可分发**。

---

## 3. 上机验证清单

两件的上机判据（haptic：写入成功/无 `-EILSEQ`/可感；BDF：`board_api1_only=false` 后
能 fetch api_n 且能关联）写在 `reports/t83-fwgen-haptic-bdf-20261201.md` §4/§5。
