# Adreno 830 chip id / speedbin 真值：外部 + 本地双路取证（主机 lane N，零设备）

日期：2026-11-29　执行者：worker（主机 lane，零设备改动）
前置：`archive/20261219-reports-old/gpu-truth-20261129.md`（lane L 设备只读取证：chip id 与 fuse 均未取到硬件真值；设备侧裸读通道已判死刑）。
本报告只回答 Q1/Q2，不改源码/台账/设备；酷安全程只读。

---

## §1 Q1：chip id 真值 = `0x44050000` 还是 `0x44050001`？

### 证据表

| # | 候选值 | 证据 | 来源类型 | 强度 |
|---|---|---|---|---|
| E1 | `0x44050001` | **本机在机实测**：`Y700-elden-linux/project/rootfs/configure-ubuntu.sh:114` 注释明文「Mainline DRM reports chip-id `0x0000ffff44050001`」；同目录 `scan-a830.py` docstring 重复同一句，并把 `0x0000ffff44050001` 标为 "target"（即当时在机上以 mainline DRM 读到的值，`0x0000ffff` 高 32 位是 Adreno chipid 寄存器固定高字，与 a6xx/a8xx 惯例一致） | ①（在机驱动读取，二次记录于脚本注释） | **强** |
| E2 | `0x44050001` | Mesa `freedreno_devices.py`（本仓副本 26.1.6，即上游原文）a830 表同时列 `GPUId(chip_id=0xffff44050000)`、`GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1")`、`GPUId(chip_id=0x44050001, name="Adreno (TM) 830"), # KGSL` —— 驱动作者按真机/KGSL 反汇编填的静态表，KGSL 形态明确写 `0x44050001` | ②（驱动作者静态表） | 强 |
| E3 | `0x44050001` | 上游内核 v7.4-rc4 `drivers/gpu/drm/msm/adreno/a8xx_catalog.c:1535`：`.chip_ids = ADRENO_CHIP_IDS(0x44050001)`（注释「Adreno 830, the SM8750 part」） | ②（上游 catalog，作者按真机） | 强 |
| E4 | `0x44050001` | `Y700-elden-linux/linux/drivers/gpu/drm/msm/adreno/a6xx_catalog.c:2684` + `sm8750-lenovo-elden.dts:847` 注释「stock base DTB (qcom,kgsl-3d0@3d00000, **chipid 0x44050001**)」—— 从 stock/厂商 DTB 提取移植时记下的 kgsl chipid | ①（厂商 kgsl/stock DTB 值的转录） | 中强 |
| E5 | `0x44050000` | 本地树全部来源：`patches/replay-*/0001-elden-payload*.patch`（compatible + catalog + `adreno_is_a830`）、`out/g7-routeA-*`、`build/replay-20261129/pristine-7.3.6` —— 与 lane L 已判明的「7.3.6 驱动只从 DT compatible 解析 chip id」一致 | ③（DT compatible 回声 + 本地自引） | **弱（不算硬件证据）** |
| E6 | `0x44050000` | Mesa 上游另列 `0xffff44050000`（"Adreno (TM) 830"，无 v1 后缀）与 `...0001` 并存 —— 提示该 GPU 存在两个 stepping（…0000 / …0001），Mesa 两者都认 | ② | 中（只说明两 id 都有 silicon，不定本机） |
| E7 | — | 厂商 kgsl 独立源码表（`geekidos-linux`、`reference/`、`stock-src/`）：**未查到**。`~/elden-cache/src/geekidos-linux` 仅 `scripts/`+`wt/` 存根，无 kgsl `adreno_getchipid` 表可查；已试通道记录见 §5 | ① | 无（缺证据） |

### 主判

**Q1 主判 = `0x44050001`，置信度：高。**

依据链：本机 mainline DRM 在机读到 `0x0000ffff44050001`（E1，①类）× Mesa 作者静态表 KGSL 值 `0x44050001`（E2，②类）× 上游 v7.4-rc4 catalog（E3）× stock DTB 转录（E4）—— 四路独立汇合，且覆盖 ①② 两类证据。`0x44050000` 在本仓**只有 DT compatible 回声**（E5），lane L 已证明 7.3.6 驱动不读硬件寄存器，回声不构成反证。

**推翻条件**：① 在机 GPU 唤醒态（GL 负载运行中）读 RBBM_HW_VERSION 得 `...44050000`；或 ② 在带 pr_info 的 debug 内核里 `find_chipid()` 打印出 `...0000`；或 ③ 找到厂商 kgsl 独立源码表且写 `0x44050000`。三者任一出现才降级。E6 提示存在 …0000 stepping 的可能（别的机型/早期样片），但本机四路证据都是 …0001。

---

## §2 Q2：speedbin fuse 值与 bin→频点映射

**fuse 原始值：本机仍未取到**（lane L：qfprom 裸读两次触发重启，通道已废弃）。但外部取证把「映射表」补齐了大半：

### 上游 v7.4-rc4 给出的 fuse 值→bin 表（`a8xx_catalog.c:1569-1575`，a830 表项）

| fuse 原始值 | speedbin 号 |
|---|---|
| 0（无 fuse/默认） | 0 |
| 252 (0xFC) | 0 |
| 242 (0xF2) | 1 |
| 232 (0xE8) | 2 |
| 221 (0xDD) | 3 |
| 190 (0xBE) | 4 |

### 上游 `sm8750.dtsi` gpu_opp_table 的 bin→频点约束（`opp-supported-hw`，bit N = bin N）

| 频点 | supported-hw | 允许 bin |
|---|---|---|
| 160/222/342/389/443/525/607/660/734/832 MHz | `0x1f` | 0–4 全部 |
| 900 MHz | 拆两条：`0x0f`（bin0–3，B=16500MB/s）+ `0x10`（bin4，B=18598MB/s） | 全部（带宽档不同） |
| 967 / 1050 MHz | `0x0f` | 0–3 |
| **1100 MHz** | **`0x05`** | **bin 0 或 bin 2** |

**对照本机运行时真值**（lane L：14 档全 available，含 1100 MHz）：
- 若 speedbin 过滤生效 ⇒ 本机 bin ∈ {0, 2} ⇒ fuse ∈ {0 或 252, 232(0xE8)}；结合 lane L 本地 DT（1100 档 `supported-hw=0xc`）的解释则 bin ∈ {2,3} ⇒ fuse ∈ {232(0xE8), 221(0xDD)}。两套 DT 的 1100 档掩码不同（上游 `0x05` vs 本地 `0xc`），共同交集 = **bin 2（fuse 0xE8=232）**——这是目前最强的收窄。
- 若走了 `-ENOENT` 容忍路径（未过滤），14 档全显与 bin 无关，上述收窄作废。

**仍缺**：① fuse 原始字节（需 nvmem consumer 路径或临时 pr_info 的 debug 内核，禁裸读）；② 本地 14 档 vs 上游 19 档（上游 900/967/1050 有按 bin 拆分的重复档）的真实差异核对。

---

## §3 酷安侧实机线索（只读，全部只看未互动）

| feed id | 内容摘要 | 与本题关系 |
|---|---|---|
| 75282874（3天前） | 「Y700四代移植 iQOO Pad Ultra 第十版」：魔盒性能档踩「P0≤2.75G / P6≤3.28G / **GPU ≤ 967M**」甜点 | 同机用户把 967M 当 GPU 高性能甜点，间接旁证 1100M 档存在但日常压不住/非甜点；未给 chip id/fuse |
| 73328447（8月19日） | 引用「高通提交到 Linux 主线的 SM8750 OPP 表补丁，档位取自真实设备 cpufreq LUT」+ lkml 链接 | 确认「LUT 来自真机」的补丁存在（CPU 侧），与上游 DT 表同源思路；feed detail 接口拉取为空，未取到全文 |
| 74319713（10月12日） | 「小米平板 8 Pro 跑主线 Linux 7.2 + Ubuntu GNOME 开源」（同代骁龙平台主线 GPU 打通案例） | 旁证同代 Adreno 主线可用；未含 chip id 细节 |
| 75007618 / 75056144 | REDMI K90 Ultra（SM8750 / Adreno 830）iOS 移植记录，明写「SM8750（Adreno 830）」 | 型号↔GPU 对应的社群旁证；无频率/fuse |
| 搜「44050001」 | 无直接命中（酷安搜索为模糊匹配，返回无关 root/刷机帖） | chip id 十六进制值无社群讨论 |

关键词已试：`Y700 四代 GPU 频率`、`Y700 第四代 1100MHz`、`Y700 第四代 超频 GPU`、`Adreno 830`、`44050001`、`TB322FC`。未查到任何带 chip id 十六进制或 speedbin fuse 的帖子。

---

## §4 下一步（≤3 条）

1. **给 a6xx_read_speedbin 加临时 pr_info 的 debug 内核**（判据：dmesg 直接打出 fuse 原始值与 supp_hw；成本：一次内核编译 ~20 min + 上机重启一次，一次拿齐 Q1/Q2 两个真值）。禁止裸 nvmem/devmem（lane L 已证伪）。
2. **比对本机 DT 14 档 vs 上游 19 档 OPP 表**（判据：逐频点 diff `opp-supported-hw`/`opp-peak-kBps`；成本：纯主机 diff ~10 min，Q2 映射核对的前置）。
3. **继续找厂商 kgsl 独立源码表**（判据：grep 到 `adreno_getchipid`/gpulist 常量；成本：网络检索 + 可能要下载 vendor kgsl tarball，~1 h；是 ①类证据的最后缺口）。

---

## §5 Verify（可复跑命令 + 实跑输出）

```sh
# V1 本地 DT/catalog/patch 里的两个候选值
grep -rn "44050000\|44050001" --include='*.dts*' --include='*.c' --include='*.h' --include='*.patch' patches reports out | head -8

# V2 Mesa（freedreno）a830 chip id 静态表
grep -rn "4405" Y700-elden-linux/mesa-26.1.6/src/freedreno/common/freedreno_devices.py

# V3 上游 v7.4-rc4 a8xx_catalog 的 a830 表项
git -C wt/linux-7.4-rc3 show FETCH_HEAD:drivers/gpu/drm/msm/adreno/a8xx_catalog.c | grep -n -A3 "0x44050001"

# V4 酷安搜索（只读）
~/bin/coolapk-mcp coolapk_search '{"q":"Y700 四代 GPU 频率","type":"feed"}'
```

实跑输出（2026-11-29）：

```
V1 → patches/replay-20261229/0001-elden-payload-v2-...patch:5150: compatible = "qcom,adreno-44050000"
     …patch:7050: .chip_ids = ADRENO_CHIP_IDS(0x44050000)
     …patch:7105: return gpu->info->chip_ids[0] == 0x44050000
     （replay-20261229-lts / replay-2026-10-17 同构，全部 0x44050000）
V2 → 1384: GPUId(chip_id=0xffff44050000, name="Adreno (TM) 830"),
     1385: GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),
     1386: GPUId(chip_id=0x44050001, name="Adreno (TM) 830"), # KGSL
     1428: GPUId(chip_id=0xffff44050A31, name="Adreno (TM) 840"),
V3 → 1535: .chip_ids = ADRENO_CHIP_IDS(0x44050001),
     1536: .family = ADRENO_8XX_GEN1,
     1537: .fw = { 1538: [ADRENO_FW_SQE] = "gen80000_sqe.fw",
V4 → 75282874 | 3天前 | Y700四代移植iqoo pad ultra 第十版…
     74675588 | 10月28日 | …画质模块…
     74657985 | 10月27日 | 拯救者 Y700 五代·调度包…
```

已试未果通道（记录，不编值）：厂商 kgsl 独立源码表（geekidos-linux 为存根，未查到）；酷安 feed 73328447 detail 接口返回空；web_search 两组中文查询命中率差，未获独立 freq 表。
