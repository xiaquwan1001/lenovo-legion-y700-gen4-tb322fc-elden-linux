# T69① — Adreno 830 GPU 差量在 v7.4-rc4 基线上的重放判定（只读分析 + 补丁草案）

日期：2026-12-03　执行：worker（lane，只读 + 草案，未编译未上机）
任务：`TASKS/next/T69.md` ①（a830 本地补丁 vs mainline 对表去重）
前序件：`archive/20261219-reports-old/a830-upstream-diff-20261129.md`（A/B/C 三类清单）、`archive/20261219-reports-old/kernel-upstream-delta-20261129.md`

## §0 一行结论

**A 类「本地可删」在 7.4-rc4 上全部成立，且比 11-29 报告估的还多删 1 处**（`a8xx_gpu.c` 的
a830 CGC 写，本地是 `adreno_is_x285()` 单条件、上游已改 `|| adreno_is_a830()`）；**B 类 10 项
（11-29 报告编号 B1–B10，其中 8 项需动作）在「本机 fuse = 0xE8 = 232 ⇒ speedbin 2」这一实测前提下
全部收敛为「照抄上游，不留本地件」**——上游 bin2 与本机 bin2 落在同一档，有效 OPP 集合逐档相同
（160…1100 MHz 共 14 档，fmax 1100 MHz 两边一致）。**C 类 5 项里 4 项仍必须本地**（C1 gdsc flag、
C2 PCIe ACTIVE_WAKEUP、C4a zap firmware-name（改为板级）、C5 gpuss 分级冷却），**C3（GMU 687.5 MHz
档）本轮判「跟上游删」**。补丁草案 3 枚全部 `git apply --check` 通过（对 `/tmp/w740`），1 枚板级片段不适用。

## §1 基线与复跑口径

| 侧 | 位置 | 版本 |
|---|---|---|
| 上游 | `/tmp/w740`（只读，未 clone/fetch） | `git describe` = `v7.4-rc4-512-gfe6ff8d5d675c`，`git log -1` subject = `Linux 7.4-rc5` |
| 本地（在机内核源） | `build/replay-20261129/pristine-7.3.6`（`patches/current-tree` 指向它，= vk198/vk199 来源） | 7.3.6 + payload v3 |
| 本地（仓内对照） | `linux/`（工作区文件被 `git rm` 掉，只有 `git show HEAD:<path>` 可用） | `snap-20261110-v7.2-elden-1-g44137cb4e9297` |

两者 GPU 侧关系：`linux/HEAD` 的 a830 块 chip id 仍是 **`0x44050000`**（陈旧），
`build/replay-20261129/pristine-7.3.6` 已是 **`0x44050001`**（与 T69 §口径一致）。
⇒ **一律以 replay 树为「本地」**；`linux/HEAD` 只作行号对照，其 chip id 不作为现状。

复跑命令（全部只读，单文件取 blob）：

```sh
# 上游 a830 五数组 / catalog 条目 / assert（行号即本文引用）
cd /tmp/w740 && grep -n 'a830' drivers/gpu/drm/msm/adreno/a8xx_catalog.c
# 本地 a830 五数组 + 条目
R=build/replay-20261129/pristine-7.3.6/drivers/gpu/drm/msm/adreno
grep -n 'a830' $R/a6xx_catalog.c
# 五数组逐行 diff（本文 §2 的表就是这么来的）
diff -u <(sed -n '2091,2355p' $R/a6xx_catalog.c) <(sed -n '13,298p' /tmp/w740/drivers/gpu/drm/msm/adreno/a8xx_catalog.c)
# 上游 a830 多出来的驱动侧行为
diff -u $R/a8xx_gpu.c /tmp/w740/drivers/gpu/drm/msm/adreno/a8xx_gpu.c
# C 类上游命中数（均应 0）
grep -rn 'HW_CTRL_SKIP_DIS' /tmp/w740/drivers/clk/qcom/
grep -rn 'GENPD_FLAG_ACTIVE_WAKEUP' /tmp/w740/drivers/clk/qcom/
```

## §2 A 类：上游已有 ⇒ 本地删（逐条核对 7.4-rc4）

本地可删总量（replay 树实测行数，不是估计）：**312 行**
= `a6xx_catalog.c` 307（五数组 265 + catalog 条目 42）+ `adreno_gpu.h` 4 + `gcc-sm8750.c` 1。

11-29 报告写的「~330 行（a6xx_catalog.c +309 的 95%）」偏高：a830 块**整段**可删（不是 95%），
而 `+309` 里含少量空行/注释；实测 307 行全部由上游提供。

| # | 本地内容（replay 树行号） | 上游 rc4/rc5 对应 | 逐行 diff 结果 | 判定 |
|---|---|---|---|---|
| A1 | `a6xx_catalog.c:2091-2153` `a830_nonctxt_regs[]` | `a8xx_catalog.c:13-76` | 上游是**超集**：多 `REG_A7XX_RB_CCU_DBG_ECO_CNTL, 0x00002200`（:33）；另有 1 处**实质值差**：`TPL1_DBG_ECO_CNTL1` 本地 `0x04000724`、上游 `0x06000724`（多 BIT(26)「disable final clamp for bicubic」）；其余 4 行是注释/空格噪声 | **删，取上游**。BIT(26) 差异走「信上游」——上游是 Jie Zhang 给 sm8750 验证过的值；若要保本地值，是唯一需要上机 A/B 的一行 |
| A2 | `:2155-2204` `a830_protect_regs[]` | `:78-127` | **48 条逐字节相同**（diff=0） | **删** |
| A3 | `:2207-2256` `a830_pwrup_reglist_regs[]` | `:130-180` | 上游多 `REG_A8XX_TPL1_BICUBIC_WEIGHTS_TABLE(0)`（:159） | **删，取上游** |
| A4 | `:2259-2319` `a830_ifpc_reglist_regs[]` | `:183-261` | 上游多 `REG_A7XX_SP_HLSQ_DBG_ECO_CNTL`、`REG_A8XX_RBBM_PERFCTR_CNTL`、`CP_PROTECT_GLOBAL(47..62)` 共 15 项；`CP_INTERRUPT_STATUS_MASK_GLOBAL` 位置不同 | **删，取上游**（并连带 B2 的 count→64） |
| A5 | `:2322-2354` `a830_dyn_pwrup_reglist_regs[]` | `:264-298` | 上游多 `REG_A7XX_RB_CCU_DBG_ECO_CNTL, 0, BIT(PIPE_BR)`（:276）**和 `{ },` 哨兵（:298）**；本地无哨兵 ⇒ 与 B10 同一条 | **删，取上游** |
| A6 | catalog 条目 `:2709-2750`（`chip_ids 0x44050001`） | `a8xx_catalog.c:1534-1579` | 字段全同：`family/fw gen80000_*/gmem 12M/quirks(4)/funcs/a6xx{gbif_cx=a840, max_slices=3, gmu_chipid=0x8000100, bcms 3 项 + sentinel}/preempt_record_size 13536K`。**只有 `speedbins` 表不同**（见 B3） | **删，取上游**（speedbins 见 B3） |
| A7 | `adreno_gpu.h:600-603` `adreno_is_a830()` | `adreno_gpu.h:615-618` | 函数同形；**上游已有真正调用者** `a8xx_gpu.c:206`，本地是「仅 API 补位、0 调用者」 | **删**（上游不仅提供，还用上了） |
| A8 | `gcc-sm8750.c` 的 `.use_rpm = true` | `gcc-sm8750.c:3231` | 已有 | **删** |
| A9 | DTS `gpucc@3d90000`/`adreno_smmu@3da0000`/`gxclkctl@3d64000`/`gpu-speed-bin@138` | `sm8750.dtsi:2356`(gxclkctl)/`2416`(gpucc)/`6247`(speed_bin) | `gpu-speed-bin@138 { reg = <0x138 0x2>; bits = <0 9>; }` **逐字相同**；另三段与 11-29 结论一致 | **删（板级不留 SoC 副本）** |
| A10 | active-slice GMEM | `efbda69d92e6a` 已在 7.3.6 | 本地无增量 | 无需动 |
| **A11（新增，11-29 报告漏项）** | `a8xx_gpu.c:206` 的 `if (adreno_is_x285(adreno_gpu) && state)` | `a8xx_gpu.c:206` `if ((adreno_is_x285_family(adreno_gpu) \|\| adreno_is_a830(adreno_gpu)) && state)` | 本地树 **a830 不做 `RBBM_CGC_0_PC = 0x00000702` 写**；上游对 a830 做。本地 `a8xx_gpu.c` 与上游全文只差 4 hunk（20 行），这是其中唯一 a830 相关的一条 | **取上游**（不是「删本地件」，是「本地文件落后，整文件跟上游」；其余 3 hunk 是 UBWC_7_0、a850 BV RTWROVF mask、变量重排，与本机无关但同批跟进） |

## §3 B 类：上游有但实现不同（10 条逐条给「现在要不要改 / 改哪一行」）

前提（已实测，`archive/20261219-reports-old/device-probe-20261201.md` §2.3）：本机 GPU fuse 原始值 = **`0xE8` = 232**
（qfprom cell `gpu-speed-bin@138,0`，`bits = <0 9>`），两套映射都把它解成 **bin 2**：

| | fuse 232 → bin | 1100 MHz 需 | 本机可用 fmax |
|---|---|---|---|
| 本地 `{0xbe→0, 0xdd→1, 0xe8→2, 0xf2→3}` | **2** | `opp-supported-hw = <0xc>`（bit2/bit3）→ 命中 | 1100 MHz |
| 上游 `{0→0, 252→0, 242→1, 232→2, 221→3, 190→4}` | **2** | `<0x05>`（bit0/bit2）→ 命中 | 1100 MHz |

⇒ **B3/B8 的「必须成对切换」在 bin-2 设备上退化为「照抄上游即等价」**：上游对 bin2 启用
160/222/342/389/443/525/607/660/734/832/900(-0)/967/1050/1100 = 同样 14 档；1200（`<0x01>`）与
1150（`<0x02>`）本机本来就不可用，上游/本地两边都不给。**不需要重排 OPP 表。**

| # | 差异点 | 上游 rc5 位置 | 现在要不要改 | 改哪一行 |
|---|---|---|---|---|
| B1 | chip id | `a8xx_catalog.c:1535` `0x44050001`；`sm8750.dtsi:2187` `qcom,adreno-44050001`；`adreno_gpu.h:617` | **不改**（差异已消失） | replay 树已是 5001（`:2709`、dtsi `:3773`）⇒ 直接吃上游。仅 `linux/HEAD` 的 5000 是陈旧拷贝，不回写 |
| B2 | protect count | `DECLARE_ADRENO_PROTECT(a830_protect, 64);` `a8xx_catalog.c:128`（本地 `a6xx_catalog.c:2205` = 15） | **改（=删本地，取上游 64）** | 随 A2/A4 一起取；上游 `ifpc_reglist` 用到 `CP_PROTECT_GLOBAL(47..62)`，count 15 装不下；上游另有 `BUILD_BUG_ON`（`:1848`）兜底 |
| B3 | speedbin 映射 | `a8xx_catalog.c:1571-1578` | **改（取上游）**，但**不必重排 OPP 表**（见上表：bin2 等价） | 只改 catalog 的 `speedbins` 块；**同时** dts 的 `opp-supported-hw` 必须整段换成上游值（同轮，见 B8），否则 `<0xc>` 对上游 bin2 仍命中、但对 bin0/1/3/4 会错配 |
| B4 | gpu 节点 reg | `sm8750.dtsi:2188-2190`：`0x6d000` + `cx_mem`，**无 `cx_dbgc`** | **改（取上游）** | 本地 reg 三段的 `cx_dbgc`（replay dtsi `:3777-3779`）删掉。驱动侧不读第三段（`a6xx_gmu.c` 只 `platform_get_resource_byname(..., "kgsl_3d0_reg_memory")`，`cx_mem` 由 `adreno_device.c` 取），留着只是 dtbs_check 噪声 |
| B5 | GMU 基址/尺寸 | `sm8750.dtsi:2370`：`gmu@3d6c000`，`reg = <0x3d6c000 0x32000>` | **不能凭源码定，必须上机**（本轮无法验证，故暂不取值） | 本地 `gmu@3d37000` + `0x68000`（replay dtsi `:3920/3923`）。这是唯一能一句话搞死 GPU 的一项：`a6xx_gmu.c:2463` 的 `gmu->mmio_offset = (u32)(start - res->start)` 直接由 DT 的 gmu 起址算，起址错 ⇒ GMU 寄存器全错。现有两侧证据互相矛盾且都是「已在真机上跑过」：本地这组数在 vk198/vk199 上跑出 `Loaded GMU firmware v5.1.25`、GPU devfreq 14 档（T69 原行）；上游这组数来自 `2c94d177a927a`（sm8750 mtp/qrd 上验证过）。**不能用「窗口是否与 gpucc 重叠」来判**——两套都重叠（本地 3d37000+0x68000 到 3d9f000，上游 3d6c000+0x32000 到 3d9e000，gpucc 在 3d90000），此路不通。⇒ 判据只能是上机 dmesg + GPU 能否 probe；若上游值在本机失败，才需要一枚 SoC 级 override（那时再出 `0005`，本轮不预置） |
| B6 | GMU 时钟缺 `axi` | `sm8750.dtsi:2377-2385` 有 `GCC_DDRSS_GPU_AXI_CLK`（`clock-names` 含 `"axi"`） | **改（取上游）** | 本地 `clocks`/`clock-names` 各少一项（replay dtsi `:3930-3940`）；`a6xx_gmu` 按 `clock-names` 取频，缺 `axi` 是 probe 差异源 |
| B7 | GMU OPP 多一档 687.5 MHz | `sm8750.dtsi:2401-2414` 只有 500/650 | **改（取上游，删本地档）** —— 即 C3 的裁决 | 本地 `opp-687500000`（replay dtsi `:3965-3968`）删。风险与回退见 §4-C3 |
| B8 | gpu OPP 表 | `sm8750.dtsi:2216-2353`：**17 个 opp 节点**（含 `900000000-0` / `900000000-1` 双 SKU 写法；11-29 报告的「19 档」是数错）、`0x1f/0x0f/0x05/0x02/0x01/0x10` | **改（取上游）** | 本地 14 档 `0xc/0xe/0xf`（replay dtsi `:3805-3900`）。本机 bin2 下有效集合两边相同（见上表）；取上游同时顺带获得 900-1（bin4）与 1150/1200 的其它 SKU 描述，对本机是死档、无害 |
| B9 | 文件结构 | `a8xx_catalog.c`（`d024361c631b3` 拆出） | **改（机械搬移 = 删本地块、不写新文件）** | 本地 a830 块在 `a6xx_catalog.c`；重放时**删掉**即可，不要再往 `a6xx_catalog.c` 里搬 |
| B10 | `dyn_pwrup` 缺 `{ }` 哨兵 | `a8xx_catalog.c:298` | **改（取上游）** | 本地 `a6xx_catalog.c:2354` 前缺 `{ },`；`DECLARE_ADRENO_REGLIST_PIPE_LIST` 的遍历依赖哨兵，本地这个数组是越界读隐患。随 A5 一并消 |

## §4 C 类：上游仍缺 ⇒ 必须保留（逐条确认 0 命中）

| # | 内容 | 上游确认（2026-12-03 现查 `/tmp/w740`） | 判定 |
|---|---|---|---|
| C1 | `HW_CTRL_SKIP_DIS`（gdsc.h 2 行 + gdsc.c 两处 + dispcc 2 处 flag） | `grep -rn HW_CTRL_SKIP_DIS /tmp/w740/drivers/clk/qcom/` = **0 命中**；`gdsc.h` 的 flag 只到 `HW_CTRL_TRIGGER BIT(9)`（`:71`），**BIT(10) 空着**；`gdsc.c` 的 `gdsc_toggle_logic`/`gdsc_disable` 无「已在 HW 控制则跳过 SW collapse」分支，也无 `err_disable_icc` 回滚标签 | **必须保留**，且可逐字重放（`gdsc_toggle_logic` CON, `gdsc_disable` HW_CTRL 分支三处上下文与 7.3.6 完全一致）→ 草案 `0001`/`0002` |
| C2 | gcc pcie gdsc `GENPD_FLAG_ACTIVE_WAKEUP` | `grep -rn GENPD_FLAG_ACTIVE_WAKEUP /tmp/w740/drivers/clk/qcom/` = **0 命中**；`gcc-sm8750.c:2883-2896 / 2897-2910` 两个 gdsc 的 `.pd` 里无 `.flags` | **必须保留**。注意写法：本地是塞在 **`.pd = { .flags = ... }`**（genpd 侧），不是 gdsc 的 `.flags` → 草案 `0003` 按 `.pd` 写 |
| C3 | GMU `opp-687500000 (SVS_L1)` | `sm8750.dtsi:2401-2414` 只有 500/650，**仍无此档** | **裁决改为「跟上游删」**（前一轮是「待裁决」）。理由：上游 GMU 电压/频率组合是 sm8750 平台验证值，本地这一档来自 downstream 拷贝；删掉只是少一个 GMU 上限，不影响 GPU 的 14 档。**推翻条件**：上机在 1.1 GHz 持续负载下出现 GMU 侧 HFI 超时 / `gmu` 频率被压到 650 后再上不去导致 GPU 降频 —— 那时在 elden 板级 dts 加回 3 行（`opp-687500000`，`RPMH_REGULATOR_LEVEL_SVS_L1`）。本轮**不预置**该补丁（避免文件里躺一枚没人要的 hunk） |
| C4 | gpu 节点 `cx_dbgc` reg + zap `firmware-name` | 上游 `sm8750.dtsi:2186-2214`：reg 只两段（无 `cx_dbgc`），`zap-shader` 只 `memory-region`（无 `firmware-name`） | **拆成两半**：`cx_dbgc` = **删**（属 B4，debug 区无消费者）；`firmware-name` = **保留但换位置**——上游把它放在**板级**（`sm8750-mtp.dts:942-944`、`sm8750-qrd.dts:865-867`，值同为 `qcom/sm8750/gen80000_zap.mbn`），而 `adreno_gpu.c:82-101` 对 a830 这种 catalog 无 `.zapfw` 的新目标**没有 firmware-name 就直接 `-ENOENT`**。⇒ elden dts 必须给（草案 `0004` 片段） |
| C5 | elden 板 gpuss0/1 分级冷却 | 上游 `sm8750.dtsi:6945-7143` **新增了** gpuss0..7 热区，但 cooling-maps 是 `<&gpu THERMAL_NO_LIMIT THERMAL_NO_LIMIT>` | **必须保留（形态变了）**：本地 gpuss0..7 每区 4 级阶梯（`<&gpu 5 5> / 8 8 / 10 10 / 13 13`，replay elden dts `:762-1121`）；上游默认 NO_LIMIT 等于「一碰就压到底」。⇒ 不再是「上游没有热区所以我要加」，而是「上游有热区、elden 要覆盖 cooling-maps」。归 M3-DTS + `patches/…/0010-thermal-graded-trips.patch`，本目录不重复出件 |

## §5 补丁草案（`patches-userland/gpu-rc4-20261203/`）

**A/B 两类一个 hunk 都不出**——它们的动作是「删本地件 / 照抄上游」，写进补丁反而把上游代码变成
本地 patch。目录里只有 C 类里仍需要的 4 枚：

| 文件 | 内容 | 用途（一句） | 门禁 |
|---|---|---|---|
| `0001-clk-qcom-gdsc-add-HW_CTRL_SKIP_DIS-flag.patch` | `gdsc.h` +2、`gdsc.c` 3 hunk（`gdsc_toggle_logic` 早退 + `err_disable_icc` 回滚、`gdsc_disable` 只撤 icc/rsupply） | C1 主体：让 mdss 这类交给硬件时序器的 GDSC 不再被软件写 SW_COLLAPSE | `git -C /tmp/w740 apply --check` **OK** |
| `0002-clk-qcom-dispcc-sm8750-mark-mdss-gdscs-HW_CTRL_SKIP_DIS.patch` | `dispcc-sm8750.c:1762/1774` 两处 `.flags` 追加 `HW_CTRL_SKIP_DIS` | C1 的消费者：把 flag 挂到 `mdss_gdsc` / `mdss_int2_gdsc`（elden 显示稳定性依赖这一对） | apply --check **OK** |
| `0003-clk-qcom-gcc-sm8750-pcie-gdsc-active-wakeup.patch` | `gcc-sm8750.c:2889 / 2903`（后者插入后变 2904）两个 gdsc 的 `.pd` 加 `.flags = GENPD_FLAG_ACTIVE_WAKEUP` | C2：PCIe GDSC 保持可唤醒，避免端点 WAKE# 在域掉电时丢失 | apply --check **OK** |
| `0004-elden-board-gpu-wiring.dtsi` | **不是补丁**，是板级片段：`&gpu { status = "okay"; }` + `&gpu_zap_shader { firmware-name = … }` | C4 的可落地形态：上游树无 elden dts，无处落 hunk；等 M3-DTS v11 重放到 rc4 时逐段并入 | 不适用（无宿主文件） |

未出件的两项及理由：**C3** 等上机数据（§4）；**C5** 归 M3-DTS 的 `0010-thermal-graded-trips.patch`。

## §6 诚实边界

- **本轮未编译、未上机、未跑 dtbs_check**。3 枚 patch 只做过 `git apply --check`（上下文能落），
  **没有** `checkpatch`、没有 arm64 交叉编、没有 QEMU 冒烟。
- **A 类删除没有真的执行**：本文只给「删哪些行、删多少行」，没有产出删除后的树。
- 三个必须上机才能定的点（也是本轮结论的唯一软肋）：
  1. **B5 GMU 基址** `3d6c000/0x32000`（上游）vs `3d37000/0x68000`（本地，在机跑通的那套）——源码层面的布局自洽性支持上游，但**没有硬件证据**；判据 = 换成上游值后 `dmesg` 有 `Loaded GMU firmware v5.1.25`、`3d37000.gmu`/`3d6c000.gmu` 不再 HFI 超时。
  2. **A1 的 `TPL1_DBG_ECO_CNTL1` `0x06000724` vs `0x04000724`**（BIT(26) bicubic clamp）——只有取上游后上机看不出花屏/纹理错才算收。
  3. **C3 GMU 687.5 MHz** 删除后 1.1 GHz 持续负载是否降频（推翻条件已写）。
- 判定「完成」的最小验证集（等有构建窗口时）：
  ```sh
  # 1) 删除 + 3 枚补丁后的树，能过门禁
  scripts/build-kernel.sh            # 需抢槽位 build-slot take y700-elden:T69
  make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dtbs_check W=1 qcom/sm8750-lenovo-elden.dtb
  # 2) 上机（一次 fastboot boot 窗口）
  dmesg | grep -E 'gmu|Adreno|Unknown GPU revision'   # 无 Unknown GPU revision，GMU 固件装载成功
  cat /sys/kernel/debug/dri/0/name                     # a830
  cat /sys/kernel/debug/devfreq/*/available_frequencies# 14 档、fmax 1.1 GHz
  # 3) 与本次「取上游」前的在机基线（vk199）对比 GPU 合成/出图（grim 出图 + phoc 无 EGL 报错）
  ```
- 只读声明：本轮**未跑整树构建、未 clone/fetch、未 `git rev-list` 全库扫描、未 commit/push、未外发、未写设备**。
  唯一写入 = 本报告 + `patches-userland/gpu-rc4-20261203/` 下 4 个文件。

## §7 2026-12-03 追加（父代理现查）：这些 C 类改动**已经在在机内核里**

- `git -C build/replay-20261129/pristine-7.3.6 log -S HW_CTRL_SKIP_DIS` → `3a3f694f2`（`elden payload v2: downstream vk64 tree state …`），
  `-S GENPD_FLAG_ACTIVE_WAKEUP -- drivers/clk/qcom/gcc-sm8750.c` → 同一提交；`gdsc.h:73`、`gdsc.c:165/365`、`dispcc-sm8750.c:1762/1774`、`gcc-sm8750.c:2892/2907` 全部在位。
- 在机内核 = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（= 该树 HEAD `a6726a2de` 编出）⇒ **C1/C2 已编译、已上机运行（vk199）**。
- 因此本文 §6 的「未编译、未上机」只对**补丁文件**成立（它们是从在役代码里抽出来准备上游化的形态）：
  `git apply --check` 对 7.3.6 报「补丁未应用」= 树上已有同样内容，不是上下文失配。
- 真正待办的验证仍只有 §6 那三条「必须上机才能定」的 B5/A1/C3 —— 它们属于 **7.4 重放**，前提是 7.4 进 stable + M3-DTS v11 落地。
- checkpatch 六枚（本轮 lane 跑）：dt 0001=2E / 0002=1E / 0003=2E、gpu 0001=6E / 0002=2E / 0003=0E0W0C；
  E 全部来自**补丁文件空上下文行尾空格**（源树 `git diff --check` 干净）⇒ 转上游前用 `git format-patch` 重出件。
