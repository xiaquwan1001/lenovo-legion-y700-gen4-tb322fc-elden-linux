# 厂商私有固件 blob「能否自实现/替换」评估（只读，2026-12-01）

> **范围**：`versions/firmware-manifest.tsv` 里 `replaceability ∈ {vendor-only, unknown}` 的 **20 件**（18 vendor-only + 2 unknown，现查 `awk -F'\t' 'NR>1{print $6}' | sort | uniq -c` → `101 upstream / 18 vendor-only / 2 unknown`，共 122 行 = 1 表头 + 121 件）。
> `DEVICE/CAPABILITIES.md` §0 与 `archive/20261219-reports-old/hw-capability-firmware-20261127.md` §0.1 第 4 条的「**3 块 16 件不可分发**」= 本 20 件的子集（8 ath12k + 5 qca + 1 novatek + 2 awinic = 16）；另 4 件（Lenovo tplg、vpu35_p4、zap、skl_hda）不在这 16 里，本轮一并判。
> **写入边界**：设备侧只用 `ssh elden-root` 的 `cat/od/stat/ls/dpkg -S/readlink`（零写零装零删）；宿主侧唯一仓库写入 = 本报告（runtime 副本同内容，见 §6）。临时件只落在 `/tmp`（`ath12k-bdencoder` 工具下载 + 三份设备只读导出的 blob，用于 `--info/--extract`），**不进仓**。
> **证据等级**：`[实测]` = 本轮命令输出；`[文件]` = 引本仓文件:行；`[上游]` = 外网取回并核 HTTP/内容；`[推断]` = 我的推理，无直接证据；`[未证]` = 明确缺证据。

---

## 0. 一页数字结论

| 判 | 件数 | 含义 | 工作量 |
|---|---|---|---|
| **A 类：可完全脱离厂商二进制** | **7** | 自生成 / 自编 / 上游件顶替 / 直接删（`qdss_trace_config.bin`、`awinic/y700-gen4-haptic.bin`、`awinic/y700-gen4-speakers.bin`、`Lenovo-Y700-Gen4-tplg.bin`、`qcom/vpu/vpu35_p4.mbn`、`qcom/sm8750/gen80000_zap.mbn`、`skl_hda_dsp_generic-tplg.bin`） | **7.2–11.5 人日** |
| **G 类：容器/结构可自造，内容仍需厂商标定** | **5** | 能把「封装」换成自己生成、能把冗余裁掉，但字节里的标定值只能来自厂商（`board-2.bin`、`board.bin`、`regdb.bin`、`qca/brhbtnv20.bin`、`qca/brhperinv20.bin`） | **5–8 人日**（做完仍是「厂商数据 + 我方容器」） |
| **H 类：只能等上游/厂商** | **8** | 真的没有替代物：可执行代码且无源码、无签名钥匙（`ath12k/PEACH/hw2.0/{amss,m3,tmel,aux_ucode}.bin`、`qca/{brhbtfw20.tlv,brhperifw20.tlv,tmel_peach_20.elf}`、`novatek_ts_csot_3k_fw.bin`） | **0 人日投入**（不做），上游推动 1–2 人日沟通 |

- **总工作量区间：约 12–20 人日**（含自造件实现 + 容器重建 + 上机回归；不含「等上游」的日历时间）。
- **真正把厂商二进制变成自研产物的只有 2 件**：haptic 波形（`awinic/y700-gen4-haptic.bin`，格式已被我方驱动完整解出）与 speaker ACF（`awinic/y700-gen4-speakers.bin`，可只留 REG 段）；两者合计 5–8 人日，且都**不影响功能是否能用**，只影响「能不能对外分发」。
- **零成本减负 2 件**：`skl_hda_dsp_generic-tplg.bin` 是 Debian `alsa-topology-conf` 的 Intel 遗留件（本机永不请求，`dpkg -S` 命中）；`vpu35_p4.mbn`/`zap.mbn` 上游同名件已 200（可直接换、可分发）。另 `regdb.bin` 的「删掉」路线**不成立**——`qmi.c:4418-4421` 是致命 `return ret`（见 §2.5 更正）。
- **分发边界（最重要的一句）**：20 件里只有 **3 件**真的被 `dpkg -S` 认领（`skl_hda_dsp_generic-tplg.bin` → `alsa-topology-conf`；`regulatory.db-debian/-upstream` → `wireless-regdb`），其余 17 件**无任何包管理 provenance**；A 类 7 件可自由再分发，G/H 类 13 件**只能走「本机自提取脚本」路线，不得带二进制**。

---

## 1. 总表（20 件逐件）

`加载方` 列的文件:行默认指 **`build/replay-20261129/pristine-7.3.6/`**（日常树；注意该树 = pristine 7.3.6 + 本地 payload 提交 `3a3f694f2`，见 §3 第 1 条的重要更正）。

| # | blob 路径（相对 /lib/firmware） | 大小 (B) | 类型（`file`/magic/头） | 跑在哪 + 谁加载 | 信任链闸门 | 路线 | 人日 | 判据来源 |
|---|---|---|---|---|---|---|---|---|
| 1 | `ath12k/PEACH/hw2.0/amss.bin` | 6 959 168 | **可执行代码**：ELF32 LSB，`e_machine=0x28`(ARM)，`QC_IMAGE_VERSION_STRING=WLAN.GNG.1.0-03869-QCAGNGSWPL_V1.0_V2.0_SILICONZ-1.108007.3.112099.4`，`IMAGE_VARIANT_STRING=7880.wlanfw.eval_v2_TOQ`；尾部 6.77 MB 全 0 | WCN7861 内 ARM 核；ath12k 经 QMI/BHI 上载（`qmi.c` bdf/ELF 下载路径，`wifi7/hw.c:813-822` peach 项 `.dir="PEACH/hw2.0"`） | **镜像自校验**：镜像内含 `CeMLHash…HASH Table invalid` / `HASH mismatch program_header` 字符串 ⇒ 上载后由 WLAN 侧按 hash 表验各 program 段；宿主侧**零验签**（`ath12k/*.c` 无 signature 校验命中） | **C**（等 QCA 投 linux-firmware；同 SoC 的 Xiaomi Pad 8 Pro 项目已在自己仓库分发 WCN7860 版） | 0 | `[实测]` readelf/strings/phdr；`[文件]` wifi7/hw.c:813-822 |
| 2 | `ath12k/PEACH/hw2.0/m3.bin` | 290 816 | **可执行代码**：ELF32（`e_machine=0x3`），= stock `phy_ucode20.elf` | WCN 的 M3/PHY 控制器；`m3_loader = ath12k_m3_fw_loader_driver`（`wifi7/hw.c:817`） | 同上（镜像自校验；宿主不验） | **C** | 0 | `[实测]`；`[文件]` hw.c:817 |
| 3 | `ath12k/PEACH/hw2.0/tmel.bin` | 56 752 | **可执行代码**：ELF32 Xtensa（`e_machine=0xf3`=243）；**与 `qca/tmel_peach_20.elf` 同 payload** | TME-Lite 核；`download_tme_lite=true`（`wifi7/hw.c:821`）→ `ath12k_qmi_tme_lite_load()`（`qmi.c:3697`，失败即 `ath12k_err` 返回错误 ⇒ **非可选**） | 同上 | **C** | 0 | `[实测]`；`[文件]` qmi.c:3697-3710、hw.c:821 |
| 4 | `ath12k/PEACH/hw2.0/aux_ucode.bin` | 61 440 | **可执行代码**：ELF32（`e_machine=0x3`），= stock `aux_ucode20.elf` | AUX 核；`download_aux_ucode=true`（`wifi7/hw.c:820`） | 同上 | **C** | 0 | `[实测]`；`[文件]` hw.c:820 |
| 5 | `ath12k/PEACH/hw2.0/board-2.bin` | 2 253 964 | **数据**：容器 `QCA-ATH12K-BOARD`（20 B 签名 + IE），`--info` = **25 个 board file + 1 个 regdb(24 310 B)** | ath12k `ath12k_core_fetch_board_data_api_n()`（`core.c:400`）→ 下发给 FW 作 BDF；**peach 现行 `board_api1_only=true`（`wifi7/hw.c:822`）⇒ 该容器当前被绕过，走 api1** | 容器 CRC32 自检（工具算）；**无签名**；接受与否取决于 FW 能否吃这套 board data | **A(容器)+G(内容)**：容器可用 `ath12k-bdencoder --create` 从零重建（本轮 `--extract` 已跑通）；内容=QCA 每 board-id 校准，**可裁剪**到本机那一项（88 816 B，从 2.25 MB → ~89 KB） | 1–2 | `[实测]` `--info/--extract`；`[上游]` github.com/qualcomm/qca-swiss-army-knife `tools/scripts/ath12k/ath12k-bdencoder` |
| 6 | `ath12k/PEACH/hw2.0/board.bin` | 125 420 | **数据**：bdwlan 族 ELF blob（`7f 45 4c 46 01 01 01 61`，EI_OSABI=0x61 是 vendor bdwlan 标记） | API1 路径 `ATH12K_DEFAULT_BOARD_FILE="board.bin"`（`hw.h:95`；`core.c:541` 因 `board_api1_only` 直接跳 api1 → `core.c:568`） | 无签名，纯数据 | **G**（同 #5；与任一 `bdwlan.eNN` 均非逐字节相等，差 132 B 未定位） | 0.5 | `[实测]` od/md5 比对；`[文件]` core.c:541/568、hw.h:95 |
| 7 | `ath12k/PEACH/hw2.0/regdb.bin` | 24 278 | **数据**：QCA regdb 二进制（`96 c9 04 00` 起，紧跟 `AF/AF/AX…` 国家码表；**不是** wireless-regdb 的 `RGDB` 格式——设备 `regulatory.db-debian` 开头是 `52 47 44 42`） | `ath12k_core_fetch_regdb()`（`core.c:592`）→ QMI 下发（`qmi.c:3479`）；因 `board_api1_only` 走 api1 取本文件（`core.c:597/630`） | 无宿主校验；**但加载失败是致命**：`qmi.c:4418-4421` `ath12k_warn` 后 `return ret`（固件初始化中止）⇒ **不能简单删** | **G/B**：① 本机 `board-2.bin` 内已含 regdb IE（24 310 B，`bus=pci`），把 `board_api1_only` 改为 false 可让驱动从容器取（`core.c:597`→api_n）；② 保留 vendor 件不动 | 0.5–1 | `[实测]` od + `--info`；`[文件]` core.c:592-630、qmi.c:4418-4421 |
| 8 | `ath12k/PEACH/hw2.0/qdss_trace_config.bin` | 6 237 | **数据（纯文本）**：`seq_start;\nseq_type:mem_req;\nsink:etb_lp,…`，= stock `qdss_trace_config_v2.cfg` | ath12k QDSS/coredump 路径（只影响抓 dump） | 无 | **A**：按需要重写文本即可（内容就是 QDSS 序列脚本） | 0.2 | `[实测]` od |
| 9 | `qca/brhbtfw20.tlv` | 219 296 | **可执行代码（TLV 补丁容器）**：`01 9c 58 03` → type=1(patch)、len=0x3589c=219 292，`+4=219 296` 正好 | WCN7861 BT 控制器（BRAHMA）；`btqca` 经 UART 下载（`btqca.c:291` `qca_tlv_check_data`） | 宿主**不验签**（`btqca.c:346` 只把 `tlv_patch->signature` 打进日志）；芯片侧是否验 = `[未证]` | **C** | 0 | `[实测]` od/长度自洽；`[文件]` btqca.c:291-347 |
| 10 | `qca/brhbtnv20.bin` | 13 319 | **数据**：TLV type=2(NVM)（`02 03 34 00`） | 同上，NVM 段 | 无验签 | **G**：结构（`btqca.h` 的 TLV 结构体）可自造，内容（射频/功率标定）只能来自厂商或实测重标 | 3–5 | `[实测]`；`[文件]` btqca.c:364-400 |
| 11 | `qca/brhperifw20.tlv` | 19 884 | **可执行代码**：TLV type=1，len 0x4da8=19 880 | 外设（Peripheral）核；`hci_qca.c:2186` `qca_peripheral_download(hu,"qca/brhperifw20.tlv",…)`，另 `MODULE_FIRMWARE` 声明（`hci_qca.c:3224`） | 同上（宿主不验） | **C** | 0 | `[实测]`；`[文件]` hci_qca.c:2186/3224 |
| 12 | `qca/brhperinv20.bin` | 741 | **数据**：TLV type=2（`02 e1 02 00`） | 同上，`hci_qca.c:2189` | 无 | **G**（同 #10，体量最小，风险最低但同样需实测） | 0.5（并入 #10） | `[实测]`；`[文件]` hci_qca.c:2189/3225 |
| 13 | `qca/tmel_peach_20.elf` | 56 752 | **可执行代码**：ELF32 Xtensa，**与 #3 同 payload** | BT 侧 TME-Lite（Q34 补件）；BT 初始化时下发 | 同上 | **C** | 0 | `[实测]` od + 台账 note「= qca/tmel_peach_20.elf 同 sha」 |
| 14 | `novatek_ts_csot_3k_fw.bin` | 253 952 | **可执行代码**：Novatek 私有容器（`50 02 00 00` 头结束偏移=0x250，`0x18` 处 CRC32 表，尾部 `NVT`+4096 尾标记） | 触屏 MCU NT36536（**无 flash，每次开机必须由主机上传**）；我方驱动 `request_firmware()`（`wt/fastrpc-sensorspd-test/…/novatek-nvt36xxx-spi.c:624`）+ 分区解析 `:285-376` | **无签名闸门**：闸门只有「我方驱动算的分区 CRC + 回读比对」（`aw…` 同为 CRC 链）；芯片侧不验签 | **C**（固件内容无源码可替）；B 路线只有在「芯片有内置 flash」时成立，本机**没有**（驱动注释 `:6-8` 明写 no-flash） | 0 | `[实测]` od；`[文件]` 驱动 :285-376/:541-624 |
| 15 | `awinic/y700-gen4-haptic.bin` | 5 881 | **数据（RAM 波形）**：`21 47 08 00 85 08 39 09 …` 之后是**单调递增的 (start,end) u16 对**（波形表），无机器码 | aw86927/aw86937 触觉 IC；`aw86927.c:777` `request_firmware(&fw,name,…)` + `:846` `firmware-name` 属性（**该 firmware 支持是我方补丁**，见 `archive/20261219-reports-old/aw86927-series-20261027.md` §4） | 无签名；校验链 = 长度→checksum→基址/对齐→波形区间→写后 16 B 回读比对（`-EILSEQ`） | **A**：完全可自造（写一个波形发生器 + 该表头即可；格式已被我方驱动解清） | 2–3 | `[实测]` od；`[文件]` aw86927.c:777/846、aw86927-series-20261027.md §4 |
| 16 | `awinic/y700-gen4-speakers.bin` | 1 792 | **数据（ACF）**：`08 f9 15 0a` 魔数 + `A1901` 版本串 + 偏移 28 处 `awinic`；= aw88395 家族 ACF 容器（REG / DSP_CFG 等段） | AW88461 功放 ×2；`sound/soc/codecs/aw88461.c:212` `firmware-name` → `:215` `request_firmware` → `aw88395_dev_load_acf_check`（`:233`）；**该驱动是我方 v3 系列**（`patches/upstream/aw88461-20261201-v3/`） | 无签名；ACF 段 CRC/版本校验（`aw88395_lib.c`） | **A（最小化）**：只留 REG 段的最小 ACF 可自造；DSP 保护参数（真实响度/温漂保护）不可造 → 需 **B 兜底**：驱动内置默认序列 + ALSA 侧软限幅 | 3–5 | `[实测]` od；`[文件]` aw88461.c:205-235、aw88395_lib.c（ACF 解析） |
| 17 | `qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin` | 18 236 | **数据（ALSA topology）**：`CoSA` + version 5 | ADSP AudioReach（`q6apm`）音路；由 `alsatplg` 编出 | 无 | **A（已实现）**：`scripts/audio-tplg/build.sh` = `m4 SM8750-Lenovo-Y700-Gen4.m4 \| alsatplg` → 本文件；只需 re-stage + 提交 | 0.5–1 | `[实测]` magic + build.sh 全文 |
| 18 | `qcom/vpu/vpu35_p4.mbn` | 2 392 776 | **可执行代码**：ELF32 **Xtensa**（`e_machine=94`），**signed**：22 phdr，末尾 `PT_NULL@2387968 size=4808` = 尾部 hash/签名段 | iris 视频解码核（VPU 3.5）；`iris_firmware.c:41` `request_firmware` → `:84` `qcom_pas_auth_and_reset(IRIS_PAS_ID)` | **TZ 认证**：PAS init_image/auth_and_reset 走 SCM（`drivers/firmware/qcom/qcom_pas.c:170-207`、`qcom_scm.c:599-654`）⇒ 必须 QC 签名；vendor 里的 `vpu35_4v_unsigned.mbn`（少 4808 B hash 段）会在 auth 阶段失败（`archive/20261219-reports-old/hwdec-iris-sm8750-feasibility-20261127.md` §1.2 实测结构差） | **A（换上游件）**：`qcom/vpu/vpu35_p4_s7.mbn` 上游 200、2 409 160 B、`Link:` 别名到同名 ⇒ 直接换，且**可分发** | 1–2 | `[实测]` phdr；`[上游]` HTTP 200；`[文件]` iris_firmware.c:41/84 |
| 19 | `qcom/sm8750/gen80000_zap.mbn` | 12 088 | **可执行代码**：ELF32 **QDSP6**（`e_machine=0xa4`=164） | Adreno GPU ZAP shader；`adreno_gpu.c:31/176/184` `adreno_zap_shader_load(…, GPU_PAS_ID)` → `zap_shader_load_mdt()` | **TZ 认证**（GPU_PAS_ID 走同一 PAS 服务）⇒ 必须签名 | **A（上游已有）**：上游同名件 200、**同尺寸 12 088 B**（不同 build）⇒ 换上游即可，`replaceability` 应由 `unknown` **改判 upstream** | 0.5 | `[实测]` readelf；`[上游]` HTTP 200；`[文件]` adreno_gpu.c:31-184 |
| 20 | `skl_hda_dsp_generic-tplg.bin` | 67 152 | **数据（ALSA topology）**：`CoSA` + version 5 | **与 ARM 板无关**：只有 Intel `sound/soc/intel/boards/skl_hda_dsp_generic.c:166` 用，本机无 Intel HDA SST/AVS | 无 | **A（删/换发行版件）**：`dpkg -S` → **`alsa-topology-conf 1.2.5.1-3`**（`/usr/lib/firmware/skl_hda_dsp_generic-tplg.bin`）；上游 linux-firmware 无此路径（raw 404）⇒ 归 `unknown` 应改判「发行版包文件，非固件」 | 0 | `[实测]` dpkg -S / 404 |

---

## 2. 分节证据

### 2.1 件数/分类口径（自己现查，不重做盘点）

```
$ awk -F'\t' 'NR>1{print $6}' versions/firmware-manifest.tsv | sort | uniq -c
    101 upstream
     18 vendor-only
      2 unknown
$ awk -F'\t' 'NR>1 && ($6=="vendor-only"||$6=="unknown"){printf "%-70s %10s  %s\n",$1,$3,$6}' versions/firmware-manifest.tsv   # → 20 行，与 §1 表一致
```
「16 件不可分发」的口径核对：`archive/20261219-reports-old/hw-capability-firmware-20261127.md:19` 写 8+5+1+2=16；缺的 4 件正是 Lenovo tplg（自编、可分发）、vpu35_p4（上游同名）、zap（上游同名）、skl_hda（发行版包）——**这 4 件都不构成不可分发问题**，所以「16」这个数字本身没错，只是不等于「vendor-only 18」也不是「本轮 20」。

### 2.2 类型判定（代码 vs 数据）方法与原始头

```
$ python3 (phdr dump)
amss20.bin  6959168  [(PT_NULL,0,276),(PT_LOAD,288,11136),(PT_LOAD,12288,88324),…,(PT_LOAD,184320,5680)]
          → 最后一个 load 段止于 190000，文件 6 959 168 ⇒ 尾部 6.77 MB 全 0（`d[190000:190032].hex()` 全 0）
vpu35_4v.mbn 2392776 phnum 22 e_machine 94；最后 (PT_NULL, 2387968, filesz 4808) ⇒ 尾部签名段
$ strings -n 8 amss20.bin | grep -E 'QC_IMAGE|CeMLHash|IMAGE_VARIANT'
  …"HASH Table invalid"…"HASH mismatch program_header"…"QC_IMAGE_VERSION_STRING=WLAN.GNG.1.0-03869-…"
```
设备侧头（只读 `od -An -tx1 -N32`）：

```
awinic/y700-gen4-haptic.bin       21 47 08 00 85 08 39 09 74 09 75 0a 64 0a 65 0b …   ← (start,end) u16 表
awinic/y700-gen4-speakers.bin     08 f9 15 0a 41 31 39 30 31 00…            "A1901"@4, "awinic"@28
skl_hda_dsp_generic-tplg.bin      43 6f 53 41 05 00 00 00 …                 "CoSA" v5
qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin  43 6f 53 41 05 00 00 00 …
ath12k/PEACH/hw2.0/board-2.bin    51 43 41 2d 41 54 48 31 32 4b 2d 42 4f 41 52 44   "QCA-ATH12K-BOARD"
ath12k/PEACH/hw2.0/regdb.bin      96 c9 04 00 37 00 00 41 46 00 41 46 00 28 03 …
ath12k/PEACH/hw2.0/board.bin      7f 45 4c 46 01 01 01 61 …                 ELF, EI_OSABI=0x61(bdwlan)
qca/brhbtfw20.tlv                 01 9c 58 03 …                            TLV type1 len 0x3589c(+4=219296)
qca/brhperifw20.tlv               01 a8 4d 00 …                            TLV type1 len 0x4da8(+4=19884)
qca/brhbtnv20.bin                 02 03 34 00 …                            TLV type2(NVM)
qca/tmel_peach_20.elf             7f 45 4c 46 … 02 00 f3 00 …               Xtensa
novatek_ts_csot_3k_fw.bin         50 02 00 00 …  0x18: 11 e4 bb c9(CRC32)   头结束 0x250
```

### 2.3 加载路径 + 驱动文件:行（ATF：谁 request_firmware）

| blob | 请求者 | 证据 |
|---|---|---|
| ath12k/PEACH ×8 | ath12k（PCI 驱动） | `wifi7/hw.c:813-822`（`.dir="PEACH/hw2.0"`, `board_api1_only`, `download_aux_ucode`, `download_tme_lite`, `m3_loader`）、`pci.c:1868 MODULE_FIRMWARE("…/PEACH/hw2.0/*")`、`qmi.c:3452 ath12k_qmi_load_bdf_qmi()` |
| qca/brh* ×4 | btqca / hci_qca | `hci_qca.c:2186/2189`（peripheral 两件，硬编码名）、`hci_qca.c:3224-3225`（`MODULE_FIRMWARE`）、`btqca.c:291 qca_tlv_check_data()`（patch/NVM TLV） |
| qca/tmel_peach_20.elf | Q34 补件（BT 侧） | 台账 note + `archive/20261219-reports-old/hw-capability-firmware-20261127.md` §3.2（缺它 = Peripheral setup failed -2） |
| novatek_ts_csot_3k_fw.bin | 我方 nt36xxx-spi 驱动 | `wt/fastrpc-sensorspd-test/drivers/input/touchscreen/novatek-nvt36xxx-spi.c:624 request_firmware()`；`wt/nt36536-20261201/` 为同线新树 |
| awinic/*.bin | aw88461 / aw86927 | `aw88461.c:212/215`（`firmware-name`→`request_firmware`）、`aw86927.c:846/777` |
| Lenovo tplg | ADSP AudioReach（q6apm 取 topology） | `scripts/audio-tplg/build.sh`（m4+alsatplg） |
| vpu35_p4.mbn | iris | `drivers/media/platform/qcom/iris/iris_firmware.c:41` + `:84 qcom_pas_auth_and_reset(IRIS_PAS_ID)` |
| zap.mbn | adreno（a6xx/a8xx） | `adreno_gpu.c:31 zap_shader_load_mdt()`,`:176 adreno_zap_shader_load()`,`a6xx_gpu.c:1129` |
| skl_hda tplg | Intel skl_hda_dsp_generic（本机不适用） | `sound/soc/intel/boards/skl_hda_dsp_generic.c:166` |

### 2.4 信任链（具体闸门，不写「可能不行」）

**G1 — PAS/TZ 认证（唯一「真的验签」的闸门）**
`qcom_pas_init_image()` / `qcom_pas_auth_and_reset()`（`drivers/firmware/qcom/qcom_pas.c:52-207`）→ SCM `QCOM_SCM_PIL_PAS_INIT_IMAGE` / `PAS_AUTH_AND_RESET`（`qcom_scm.c:599-654`）。落在 TZ 里的验签 ⇒ **ADSP/CDSP、iris（`IRIS_PAS_ID`）、GPU ZAP（`GPU_PAS_ID`）三族固件必须 QC 签名**。
`vpu35_p4.mbn` 是本机唯一的**实测**证据：signed 版尾部有 4808 B hash 段、vendor 同时提供 `vpu35_4v_unsigned.mbn`（少该段），本仓结论「上机必须装 signed，`_unsigned` 会在 auth and reset 阶段失败」（`archive/20261219-reports-old/hwdec-iris-sm8750-feasibility-20261127.md` §1.2/§330 区）。

**G2 — 无宿主验签，只有「镜像自校验」（ath12k / BT / 触屏 / ASoC）**
- ath12k：全 `drivers/net/wireless/ath/ath12k/**` grep `signature|verify` 只命中 TKIP MIC 与两处 TODO ⇒ **宿主不验**。但 `amss.bin` 内含 `CeMLHash` / `HASH Table invalid` / `HASH mismatch program_header` 字符串 ⇒ FW 侧按 hash 表验 program 段（`[推断]`：hash 表本身签名，需 QC 私钥；**没有**找到签名块的显式结构，`[未证]`）。
- BT：`btqca.c:346` 仅把 `tlv_patch->signature` 打日志；BRAHMA 芯片侧是否验 sign 位 `[未证]`。
- 触屏：闸门 = 我方驱动的分区 CRC + 写后回读（`novatek-nvt36xxx-spi.c:285-376`），**此闸门是我方自己造的**，不是厂商锁 ⇒ 结论是「能加载自编固件，但没有可编的东西」。
- ASoC/ACF、tplg：纯数据，无签名，只有容器 CRC。

**G3 — 由此得到的判据（可复用的三句话）**
1. 只要落在 PAS（TZ）名下的固件 ⇒ 自编固件**永远加载不了**（iris/ZAP 已实测口径，ADSP/CDSP 同服务）。
2. 不落 PAS 的固件（ath12k/BT/触屏/AudioReach）⇒ 自编固件**能加载**，真正的限制是「没有源码/没有标定数据」，不是加密。
3. 因此本 20 件里没有一件是「差一把钥匙」，**A/G/H 的分界是「有没有可替代的数据/源码」，不是「有没有签名墙」**。

### 2.5 替代路线 A/B/C（逐族可行性与判据）

- **ath12k BDF/rejdb（#5/#6/#7）** — `[实测]` 用官方 `ath12k-bdencoder`（qualcomm/qca-swiss-army-knife，`ATH12K_BOARD_SIGNATURE=b"QCA-ATH12K-BOARD"`）对本机 `board-2.bin` 跑通 `--info`（25 board + 1 regdb 24 310 B）与 `--extract`（产出 JSON + 逐 board 文件，含 `bus=pci,…,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255.bin` 88 816 B）。
  ⇒ **A 路线成立的部分**：容器与命名表 100% 由我方生成（`--create` 的 JSON 就是 board/regdb 两张表）。
  ⇒ **不成立的部分**：board file 内容 = QCA 逐 board-id 校准，无法从零合成；跨芯片顶替已有否证（`DEVICE/README.md` §1.2 的 `-110` 实录，`archive/20261219-reports-old/hw-capability-firmware-20261127.md` §3.1）。
  ⇒ **可立刻做的收益**：把 2.25 MB 裁成 1 条（~89 KB），把「25 家 OEM 的 BDF 库」降成「本机 1 条」——这既减体积也减分发争议面。
- **regdb（#7）** — **先纠一条我自己的初判**：`qmi.c:4418-4421` 是 `ath12k_warn` 之后 **`return ret`**（致命），所以「删掉 regdb.bin 让 FW 用世界域」这条路**在本树里不成立**（初版曾按只 warn 记录，已改）。真实可行的两条：① 本机 `board-2.bin` 里**已经有** regdb IE（24 310 B，`--info` 的 `RegdbNames[0]='bus=pci'`），把 peach 的 `board_api1_only=true`（我方 payload 里写的，`wifi7/hw.c:822`）改成 false，驱动就会走 `ath12k_core_fetch_regdb()` 的 api_n 分支从容器取（`core.c:597` vs `:630`）⇒ 可同时去掉 `regdb.bin` 与 `board.bin` 两个 api1 件；② 保留不动。**为什么现在写死 api1 需要先复盘**（可能是名字匹配失败的规避），故给 0.5–1 人日含一次上机。
- **BT NVM（#10/#12）** — **G**：TLV 结构在 `btqca.h` 公开、可自造壳；内容是功率/频率标定，自造需实测重标（**3–5 人日 + 射频回归**），收益仅是「可分发」，不推荐优先做。
- **触屏（#14）** — **C**，且**没有 B 路线**：本机芯片 no-flash（驱动注释 `:6-8`），不装固件就没触摸；generic HID 多点触控（`hid-multitouch`）也无从谈起，因为控制器本身没跑起来。上游方向 = 把 `nt36xxx-spi` 驱动（`wt/nt36536-20261201/`，926 行级）提交 + 明确「firmware 由用户自备」，与 goodix（`goodix_fwupload.c` 在树）同款模式。
- **awinic haptic（#15）** — **A 且强烈推荐**：波形容器已被我方驱动完全解出（表头 + (start,end) 表 + checksum + 回读校验），写个 20 行生成器即可自造「同一手感」的波形库，或干脆换成程序化正弦/点击波形（`aw86927_play_sine` 已存在）。**2–3 人日**，产出完全自主、可分发。
- **awinic ACF（#16）** — **A（最小化）+ B（兜底）**：ACF 段格式在 `sound/soc/codecs/aw88395/aw88395_lib.c` 完全公开（`ACF_SEC_TYPE_REG`/`ACF_SEC_TYPE_DSP_CFG` 等），**但生成器是 Awinic 私有工具**（`[上游]` 只有驱动侧「ACF bin parsing」提交，无 maker）。可行路径：手写只含 REG 段的最小 ACF（把 DSP 保护换成驱动内置默认序列 + ALSA 软限幅）。风险 = 失去芯片内自适应功率保护（大声压可能损坏扬声器），**3–5 人日 + 声学验证**。
- **tplg（#17）** — **A 已完成**：`scripts/audio-tplg/build.sh` 就是 m4+alsatplg 生成器，源码在仓（77 行 m4）。剩下只是 re-stage（包内是旧版 16 860 B vs 在机 18 236 B）与向 linux-firmware 投 `qcom/sm8750/LENOVO/…`。
- **iris VPU（#18）/ ZAP（#19）** — **A（换上游件）**：都是 PAS 签名件、都不可能自编；但上游都有同名/别名件（`vpu35_p4_s7.mbn` 2 409 160 B / `gen80000_zap.mbn` 12 088 B，`[上游]` 均 200），换掉即同时解决「可分发」与「版本更新」。
- **skl_hda tplg（#20）** — 直接删或交给发行版包；它连「本机固件」都不算。

### 2.6 合规与分发边界

| 情形 | 件 | 依据 | 能否进 linux-firmware |
|---|---|---|---|
| 上游已有 / 自编 / 发行版包 | #17 Lenovo tplg（自编 m4，SPDX BSD-3-Clause 见 m4 头）、#18 vpu35_p4（上游 `Link:` 已存在同名）、#19 zap（上游同名）、#20 skl_hda（`alsa-topology-conf`）、#15 haptic（若自造波形则版权归我方） | `[实测]`+`[上游]` | **可以**（tplg 需按 `qcom/sm8750/LENOVO/<model>/` 布局；haptic 自造波形需先自造） |
| 厂商签名/设备专属（WCN7861 全家 / 触屏 / awinic ACF / BT NVM） | #1–#6、#9–#14、#16 | 无任何开源许可声明；ath12k `Notice.txt` 只在 WCN7850 目录（PEACH 无）；`archive/20261219-reports-old/hw-capability-firmware-20261127.md` §3.1-3.3 | **不可以**；只能「本机自提取脚本 + 用户自有设备」模式（现为 `droid-juicer` 配置 `patches/distro/mobian-2026112{1,3}/droid-juicer/lenovo,elden.toml`） |
| 发行版包管 | `skl_hda_dsp_generic-tplg.bin`→`alsa-topology-conf`；`regulatory.db-debian/-upstream`→`wireless-regdb` | `[实测] dpkg -S`（见 §4.2） | 由发行版负责，无需我方操心 |

**结论一句话**：合规上唯一「可争取」的是 tplg（自编）与 haptic 波形（自造）两个投递物；WCN7861/触屏/ACF 三块**只能维持提取脚本路线**，把它们写进 linux-firmware 的期望不现实（QCA/Novatek/Awinic 不授权）。

---

## 3. 与既有台账/报告的差异（不静默改，只登记）

1. **`[实测]` 上游驱动并**不**支持 PEACH**：`git show 41f5cbb1b:drivers/net/wireless/ath/ath12k/wifi7/hw.c | grep -c PEACH` → **0**；`…:drivers/bluetooth/hci_qca.c | grep -c brh` → **0**。PEACH 支持（`wifi7/hw.c` +96、`qmi.c` +644、`pci.c` +34 等）与 hci_qca brh（+387）/ btqca（+61）全部在本地 payload 提交 `3a3f694f2` 里。
   ⇒ 与 `archive/20261219-reports-old/hw-capability-firmware-20261127.md` §3.1「上游驱动已支持 PEACH、上游固件未跟进」**矛盾**；与 `DEVICE/CAPABILITIES.md` §0 桶④「WCN7861(WiFi+BT) 树外」**一致**。取后者。影响：WCN7861 的 C 路线 = 「驱动也要上游 + 固件也要上游」，两件都缺。
2. **`[实测]` 「dpkg -S 全树 0 命中 ⇒ 100% 手工注入」不成立（至少 3 件有包管）**：用 `/usr/lib` 拼写重查，`skl_hda_dsp_generic-tplg.bin` → `alsa-topology-conf: /usr/lib/firmware/…`；`regulatory.db-debian`/`-upstream` → `wireless-regdb`。`[推断]` 旧命令用 `/lib/firmware/...` 拼写，usrmerge 后 dpkg 只认包记录的 `/usr/lib` 路径（未复现旧命令，故为推断）。
3. **`[实测]` 「board-2.bin 是设备专属校准 BDF」口径偏粗**：`--info` 显示它是 **25 个 board（多 OEM：subsystem-vendor `17aa`/`105b` 等）+ 1 regdb** 的库，属本机的只有 `17aa/e0e6` 那条（88 816 B）。
4. **两件 `unknown` 现可结案**：`gen80000_zap.mbn` → **upstream**（上游同名 200、同尺寸 12 088 B）；`skl_hda_dsp_generic-tplg.bin` → **发行版包文件，非固件**。台账 `replaceability` 建议改判（本轮未改台账，按硬约束）。
5. `[实测]` `ath12k/PEACH/hw2.0/regdb.bin`(24 278) 与 board-2.bin 内 regdb IE(24 310) 首 4 字节不同（`96 c9 04 00` vs `78 e8 04 00`）、总长差 32 B ⇒ **不是同一份的简单切片**（未深究，登记）；两者是**不同来源/版本的同一套法规数据**。
6. **自查纠错（本文档内已改正，此处留痕）**：初判把 `qmi.c:4417` 的 regdb 失败当「只 warn」，实测下文 `:4420` 是 `return ret`（致命）。影响 = 「删 regdb.bin」不是零成本路线，改为「把 api1 关掉、从 board-2.bin 的 regdb IE 取」。此类行号必须读到 `return` 才判，不能只看 `ath12k_warn`。

---

## 4. 命令清单（本轮实跑，全部只读）

### 4.1 宿主侧（仓内只读）

```
awk -F'\t' 'NR>1{print $6}' versions/firmware-manifest.tsv | sort | uniq -c          # 101/18/2
awk -F'\t' 'NR>1 && ($6=="vendor-only"||$6=="unknown"){…}' versions/firmware-manifest.tsv
sed -n 1,80p DEVICE/CAPABILITIES.md ; sed -n 1,260p archive/20261219-reports-old/hw-capability-firmware-20261127.md
sed -n 60,140p archive/20261219-reports-old/hwdec-iris-sm8750-feasibility-20261127.md
cat rootfs/debian/elden-firmware/required-firmware.tsv
grep -n "PEACH" build/replay-20261129/pristine-7.3.6/drivers/net/wireless/ath/ath12k/wifi7/hw.c
git -C build/replay-20261129/pristine-7.3.6 show 41f5cbb1b:drivers/net/wireless/ath/ath12k/wifi7/hw.c | grep -c PEACH     # → 0
git -C build/replay-20261129/pristine-7.3.6 show 41f5cbb1b:drivers/bluetooth/hci_qca.c             | grep -c brh       # → 0
git -C build/replay-20261129/pristine-7.3.6 show --stat 3a3f694f2 | grep -iE "ath12k|hci_qca|btqca|aw88461"
grep -n "auth_and_reset\|pas_id" build/replay-20261129/pristine-7.3.6/drivers/firmware/qcom/qcom_pas.c
grep -n "qcom_scm_pas_auth_and_reset\|pas_init_image" -A20 …/drivers/firmware/qcom/qcom_scm.c
grep -n "request_firmware" …/drivers/media/platform/qcom/iris/iris_firmware.c …/sound/soc/codecs/aw88461.c …/drivers/input/misc/aw86927.c
grep -n "tme_lite\|regdb" …/drivers/net/wireless/ath/ath12k/qmi.c
cat scripts/audio-tplg/build.sh ; head -50 scripts/audio-tplg/SM8750-Lenovo-Y700-Gen4.m4
file/xxd/readelf/python3-phdr 本地副本：backup/fw/modem/image/peach/{amss20.bin,phy_ucode20.elf,aux_ucode20.elf,regdb.bin,qdss_trace_config_v2.cfg}
                              backup/fw/bluetooth/image/{brhbtfw20.mbn,brhbtnv20.bin,brhperifw20.mbn,brhperinv20.bin}
                              backup/fw/vendor/firmware/{novatek_ts_csot_3k_fw.bin,vpu35_4v.mbn}
```

### 4.2 设备侧（`ssh elden-root`，只 cat/od/stat/ls/dpkg -S/readlink）

```
ssh elden-root 'od -An -tx1 -N32 <每个 blob>; stat -c%s <每个 blob>'            # §2.2 全部头
ssh elden-root 'dpkg -S /usr/lib/firmware/regulatory.db-debian …'              # → wireless-regdb 两件
ssh elden-root 'dpkg -S skl_hda_dsp_generic-tplg.bin'                          # → alsa-topology-conf: /usr/lib/firmware/…
ssh elden-root 'readlink -f /usr/lib/firmware/regulatory.db'                   # → regulatory.db-debian
ssh elden-root 'cat /lib/firmware/ath12k/PEACH/hw2.0/{board-2.bin,board.bin,regdb.bin}' > /tmp/…   # 只读导出到宿主 /tmp
```

### 4.3 外网（默认代理 env，`timeout -k`）

```
curl -sS "https://gitlab.com/api/v4/projects/kernel-firmware%2Flinux-firmware/repository/tree?path=ath12k"
   → ['IPQ5424','QCC2072','QCN9274','WCN7850']          # 无 PEACH（2026-12-01 现查）
curl … ?path=ath12k/WCN7850/hw2.0  → amss.bin, board-2.bin, m3.bin, ncm865, Notice.txt   # 无 regdb/tmel
curl -o /dev/null -w '%{http_code} %{size_download}' …/-/raw/main/{skl_hda_dsp_generic-tplg.bin,intel/sof-tplg/sof-hda-generic.tplg,qca/tmel_peach_20.elf,qcom/vpu/vpu35_p4_s7.mbn,qcom/sm8750/gen80000_zap.mbn}
   → 404 / 404 / 404 / 200 2409160 / 200 12088
curl -sSL raw.githubusercontent.com/qualcomm/qca-swiss-army-knife/master/tools/scripts/ath12k/ath12k-bdencoder -o /tmp/bdenc.py
python3 /tmp/bdenc.py --info    /tmp/peach-board-2.bin   # 25 board + RegdbNames[0]='bus=pci' 24310
python3 /tmp/bdenc.py --extract /tmp/peach-board-2.bin   # 逐 board 文件 + board-2.json
```

---

## 5. 残余风险 / 缺证据

1. `amss.bin` 的 hash 表是否 RSA 签名：只看到校验链字符串，未见签名块结构 ⇒ 「必须 QC 签名」是 `[推断]`（iris 那条是实测）。若实际只是 CRC 表，理论上可篡改镜像——但没源码，结论不变。
2. BT 补丁（`brhbtfw20.tlv`）BRAHMA 芯片侧是否验 sign 位：`[未证]`（btqca 不验；无公开文档）。
3. 自造 BT NVM 能否被控制器接受并保持射频合规：`[未证]`，需实测（3–5 人日才敢判定）。
4. 最小化 ACF（只 REG 段）是否被 `aw88395_dev_load_acf_check` / 芯片 DSP 接受：`[未证]`，可能直接 `-EINVAL`。
5. `board_api1_only=false`（改从 `board-2.bin` 取 regdb/board）能否被 peach 固件接受：`[未证]`，需一次上机；且必须先弄清现行 api1 写死是否为规避某次失败（本仓无直接记录，`[未证]`）。
6. 本轮未跑任何上机回归；所有「可换」结论都是静态判据（A 类里 vpu35/zap 换上游件需要按 `archive/20261219-reports-old/hwdec-iris-sm8750-feasibility-20261127.md` 的流程重验一次）。
7. 人日区间是 `[推断]`（无历史同类工单计量），粒度 ±50%。

---

## 6. `git status --porcelain`

```
$ git status --porcelain
?? ".pi/plans/2026-12-01-查漏补缺派发.md"
?? archive/20261219-reports-old/touch-input-infrastructure-survey-20261201.md
```
（这两条是**别的 lane** 的未跟踪产物，非本轮产生。）本轮仓库写入 = 本报告，另在任务指定路径落一份完全相同的副本：

- `archive/20261219-reports-old/firmware-blob-reimplementation-feasibility-20261201.md`（任务交付路径）
- `.pi/sessions/subagent-artifacts/outputs/dfd762c6-09c3-4e12-aa26-c65d67f62879/task-2.md`（runtime 指定路径，内容相同）

未改：`TASKS/**`、`INDEX.md`、`versions/firmware-manifest.tsv`、`build/**`、`patches/**`；未 commit。

---

## 7. 父代理独立复核（2026-12-01 19:x，本报告验收）

| 复核项 | 命令/位置 | 结果 |
|---|---|---|
| 台账分类计数 | `awk -F'\t' 'NR>1{print $6}' versions/firmware-manifest.tsv | sort | uniq -c` | `101 upstream / 18 vendor-only / 2 unknown` —— 与报告 §0 一致 |
| size 抽样 | 台账 vs 报告总表：`amss.bin` 6 959 168、`novatek_ts_csot_3k_fw.bin` 253 952、`y700-gen4-haptic.bin` 5 881、`y700-gen4-speakers.bin` 1 792 | 4/4 一致 |
| 驱动行号 | 日常树 `aw86927.c:777`（`request_firmware`）/`:846`（`firmware-name`）、`ath12k/qmi.c:4418-4421`（regdb 致命 return）、`wifi7/hw.c:822`（`board_api1_only`） | 4/4 命中 |
| 越界检查 | 设备侧仅只读；`git status --porcelain` | 仅本报告（`/tmp` 临时件不入仓） |

---

## 8. 更正（2026-12-01 19:5x，T83 落地 lane 实测，**本节覆盖 §0 的两处乐观口径**）

> 来源 = `archive/20261219-reports-old/t83-a-class-firmware-swap-20261201.md`；父代理已复核其 `--check` 输出与 sha 表。

1. **`qcom/vpu/vpu35_p4.mbn` 不是「同名件直接换」**：linux-firmware 的裸名是 **`WHENCE` 里的 Link 别名**（`vpu35_p4.mbn -> vpu35_p4_s7.mbn`），raw 取裸名 = 404。设备 2 392 776 B / `9f6352d5…e6c7`（`vfw-3.5:rel0030`）vs 上游 2 409 160 B / `26c92bd0…e0fc`（`rel0040`），同格式不同 build。
2. **两件的上游件都是 QC SecTools *test key* 签名**（"for testing only"），设备现件是 Lenovo/Elden attestation 链 ⇒ **「可分发」成立、「直接换」不成立**；TZ/PAS 是否接受只能上机判。故 verdict 由「直接换」下调为 `replace`（带备份 + 原子回滚）。
3. **`skl_hda_dsp_generic-tplg.bin` 更正的细节**：`dpkg -S` = `alsa-topology-conf`，`/lib`→`usr/lib` 同 inode；原引 `skl_hda_dsp_generic.c:166` 是**平台驱动名不是固件名**，全树 `git grep` 该文件名 0 命中；设备 `CONFIG_SND_HDA_INTEL is not set` ⇒ 本机永不请求成立，但**不 unlink**（dpkg 拥有，upgrade 会回填）⇒ 脚本默认 `SKIP+WARN`。
