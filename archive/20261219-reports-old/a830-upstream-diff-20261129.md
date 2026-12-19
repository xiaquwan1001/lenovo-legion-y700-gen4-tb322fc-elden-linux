# Adreno 830 / sm8750 GPU：本地补丁 vs 上游 mainline 对表去重（lane J，只读分析）

日期：2026-11-29　分析者：worker（lane J）
对照对象：
- 本地重放树 `build/replay-20261129/pristine-7.3.6`（base = v7.3.6 pristine，HEAD = 重放 162 files）
- 上游 `linux/`（本仓 tag `v7.4-rc4`，含 `2c94d177a927a`、`d024361c631b3`、`efbda69d92e6a`）

复跑命令（三条均可直接执行）：
```sh
# ① 本地 GPU 增量总览（重放树）
git -C build/replay-20261129/pristine-7.3.6 diff --stat v7.3.6-base..HEAD -- drivers/gpu/drm/msm/adreno drivers/clk/qcom

# ② A 类判据：上游 a830 支持 / 设备表拆分 / GMEM active slices
git -C linux show --stat 2c94d177a927a d024361c631b3 efbda69d92e6a | head -40

# ③ C 类行定位（本地独有、上游无）
grep -rn 'HW_CTRL_SKIP_DIS' build/replay-20261129/pristine-7.3.6/drivers/clk/qcom/
grep -n 'GENPD_FLAG_ACTIVE_WAKEUP' build/replay-20261129/pristine-7.3.6/drivers/clk/qcom/gcc-sm8750.c
grep -n 'gmu@3d37000\|opp-687500000\|adreno-44050000' build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750.dtsi
```

---

## 1. 本地加进主线 GPU 的全部内容（文件级 + hunk 一句话）

### 1a. 内核驱动（重放树 `git diff v7.3.6-base..HEAD`）

| 文件 | 行数 | hunk 摘要 |
|---|---|---|
| `drivers/gpu/drm/msm/adreno/a6xx_catalog.c` | +309 | 五个 a830 reglist/protect 数组（nonctxt、protect、pwrup、ifpc、dyn_pwrup）+ a8xx_gpus[] 里 chip_id 0x44050000 的完整 catalog 条目（fw=gen80000、gmem 12M、quirks、gbif_cx=a840、max_slices=3、gmu_chipid=0x8000100、bcms、preempt_record_size 13536K、speedbins 4 档） |
| `drivers/gpu/drm/msm/adreno/adreno_gpu.h` | +5 | 新增 `adreno_is_a830()` inline（按 chip_ids[0]==0x44050000 判定，当前无 .c 调用者，仅 API 补位） |
| `drivers/clk/qcom/gdsc.c` / `gdsc.h` | +21/+2 | 新增 `HW_CTRL_SKIP_DIS` flag：HW_CTRL 域上电时若已处 HW 控制则跳过软件 collapse；disable 时只撤 ICC bw/关 rsupply、不动 HW trigger；补 icc_set_bw 失败回滚（err_disable_icc） |
| `drivers/clk/qcom/dispcc-sm8750.c` | 2 处改 | mdss_gdsc / mdss_int2_gdsc 加 `HW_CTRL_SKIP_DIS`（display 域，GPU 相邻项） |
| `drivers/clk/qcom/gcc-sm8750.c` | +3 | pcie_0_gdsc / pcie_0_phy_gdsc 加 `GENPD_FLAG_ACTIVE_WAKEUP`；gcc_sm8750_desc 加 `.use_rpm = true` |

说明：本地没有独立的 a8xx 核心文件增量 —— a8xx_gpu.c/a6xx_gmu.c 等框架代码 v7.3.6 base 已具备（含 active-slice GMEM 计算，`a8xx_gpu.c:116`，即上游 `efbda69d92e6a` 已被 7.3.6 stable 收编，A 类、无需动）。

### 1b. DTS（`sm8750.dtsi` / `sm8750-lenovo-elden.dts`）

| 块 | 摘要 |
|---|---|
| `gpu@3d00000` | compatible `qcom,adreno-44050000`；reg 0x60000 + cx_mem + **cx_dbgc(3d61000/0x800)**；gpu_opp_table 15 档（上限 1100MHz TURBO_L3，supported-hw 0xc/0xe/0xf）；zap firmware-name `qcom/sm8750/gen80000_zap.mbn` |
| `gmu@3d37000` | reg 3d37000/0x68000；时钟不含 `GCC_DDRSS_GPU_AXI_CLK`（无 "axi"）；gmu_opp_table **多一档 opp-687500000 (SVS_L1)** |
| `gpucc@3d90000` / `adreno_smmu` / `gxclkctl` | 与上游 v7.4-rc4 **逐字相同**（diff=0；gxclkctl 本地文件名是 `gxclkctl-kaanapali.c`，内容与上游 `gxclkctl-sm8750.c` 一致） |
| `gpu_speed_bin` qfprom cell（@138, 9 bits） | 与上游相同 |
| gcc 节点 power-domains CX/MX、fastrpc adsp non-secure | GPU 间接项（GCC CX pd `ee35c132956f4` 对应） |
| elden 板 dts | gpuss0/1 thermal trips + `cooling-device = <&gpu 5 5>`（板级，保留）；无 vpu/gpu 冲突节点 |

---

## 2. 三分类对表

### A 类：上游已有，本地可删（判据 = 上游 commit + 行号）

| # | 本地内容 | 上游判据 |
|---|---|---|
| A1 | `a6xx_catalog.c` 的 a830_nonctxt_regs 主体（~44 条寄存器） | 上游 `a8xx_catalog.c:13-76`（`2c94d177a927a`）逐条相同；上游多一条 `REG_A7XX_RB_CCU_DBG_ECO_CNTL 0x2200`（上游为超集） |
| A2 | a830_protect_regs 数组（48 行值完全一致） | 上游 `a8xx_catalog.c:78-127`；仅 count 声明不同（见 B2） |
| A3 | a830_pwrup_reglist 主体 | 上游 `a8xx_catalog.c:130-181`；上游多 `TPL1_BICUBIC_WEIGHTS_TABLE(0)` |
| A4 | a830_ifpc_reglist 主体 | 上游 `a8xx_catalog.c:183-262`；上游多 `SP_HLSQ_DBG_ECO_CNTL`、`RBBM_PERFCTR_CNTL`、CP_PROTECT_GLOBAL(47..62)，`CP_INTERRUPT_STATUS_MASK_GLOBAL` 位置不同 |
| A5 | a830_dyn_pwrup_reglist 主体 | 上游 `a8xx_catalog.c:264-299`；上游多 `RB_CCU_DBG_ECO_CNTL`，且带 `{ }` 哨兵而本地无 |
| A6 | catalog 条目骨架（fw/gmem/quirks/funcs/gbif_cx/max_slices/gmu_chipid/bcms/preempt_record_size） | 上游 `a8xx_catalog.c:1528-1568` 全部字段一致 |
| A7 | `adreno_gpu.h` 的 `adreno_is_a830()` | 上游 `adreno_gpu.h:615-618`（仅 chip 常量不同，见 B1） |
| A8 | `gcc-sm8750.c` `.use_rpm = true` | 上游 `gcc-sm8750.c:3231` 已有（`ff2531978f12b`/`4423afe852dff` 重构线） |
| A9 | gpucc/adreno_smmu/gxclkctl DTS 节点 + gpu_speed_bin | 本地与 v7.4-rc4 逐字相同（`f695831a7af1f`/`9e39531ce39a9`/`c9cf34cb19f87`/`d5eee07a7818e`；gxclkctl 本地走 kaanapali 同名文件） |
| A10 | active-slice GMEM 行为 | `efbda69d92e6a` 已在 7.3.6 stable（本地 base `41f5cbb1b` 即含），本地无增量 |

### B 类：上游有但实现不同（需合并/适配，不能直接删）

| # | 差异点 | 本地 | 上游 v7.4-rc4 | 判据 |
|---|---|---|---|---|
| B1 | **chip id** | 0x44050000（catalog + dts compatible `adreno-44050000` + `adreno_is_a830`） | 0x44050001（`a8xx_catalog.c:1569`、`dts:2187`、`adreno_gpu.h:617`） | 需先在机上实测 hw revision 寄存器/fuse 确认真值；两边二选一，或确认是同芯片不同 stepping |
| B2 | protect count | `DECLARE_ADRENO_PROTECT(a830_protect, 15)` | 上游 64（`a8xx_catalog.c:128`） | 上游扩到 64 且 ifpc 列表用到 CP_PROTECT_GLOBAL(47..62)，本地 15 会装不下上游 reglist → 必须随 A4/A5 一起取上游值 |
| B3 | speedbins | `{0xbe,0} {0xdd,1} {0xe8,2} {0xf2,3}`（190→0,221→1,232→2,242→3） | `{0,0}{252,0}{242,1}{232,2}{221,3}{190,4}` | 同一组 fuse 值但 bin 映射与档数不同；与 DTS `opp-supported-hw` 位图强耦合（本地 0xc/0xe/0xf vs 上游 0x1f/0x05…），必须成对切换 |
| B4 | gpu 节点 reg | 0x60000 + 额外 `cx_dbgc`（3d61000/0x800） | 0x6d000、无 cx_dbgc | 上游 `dts:2188-2192`；本地 cx_dbgc 是 debug 区，上游没接；保留需确认驱动 reg-names 匹配（上游 msm 驱动不读第三 reg 会 dtbs_check 警告） |
| B5 | gmu 节点地址/尺寸 | 3d37000/0x68000 | 3d6c000/0x32000 | 上游 `dts:2367-2368`；地址差异直接决定 GMU 寄存器访问，需上机核对 |
| B6 | gmu 时钟 | 无 `GCC_DDRSS_GPU_AXI_CLK`("axi") | 有 | 上游 `dts:2380`；上游 a6xx_gmu 驱动会按 clock-names 取 "axi"，本地缺会导致 probe 差异 |
| B7 | gmu opp | 多 `opp-687500000 (SVS_L1)` | 只有 500/650 MHz | 本地多了高频 GMU 档；上游若不支持需评估保留（C 倾向）或确认上游后续补 |
| B8 | gpu opp 表 | 15 档、上限 1100MHz、supported-hw 0xc/0xe/0xf | 19 档、上限 1200MHz、supported-hw 0x1f/0x0f/0x05/0x02/0x01、900MHz 双 SKU 写法 | 本地表明显按 elden 实测 fmax//bin 裁剪；不能直接取上游，需按 B3 的 speedbin 结论重排 |
| B9 | 文件结构 | a830 在 `a6xx_catalog.c` | `d024361c631b3` 拆出 `a7xx_catalog.c`/`a8xx_catalog.c` | rebase 时本地 a830 块必须搬到 `a8xx_catalog.c`，属机械搬移 |
| B10 | dyn_pwrup 哨兵 | 无 `{ }` 结尾 | 有 | 若上游宏按哨兵遍历，本地缺哨兵是越界读隐患；随 A5 取上游版本即消 |

### C 类：上游仍缺，必须保留本地

| # | 内容 | 定位 | 判据 |
|---|---|---|---|
| C1 | `HW_CTRL_SKIP_DIS` 机制（gdsc.h/gdsc.c 20 行 + dispcc 2 处 flag） | `grep -rn HW_CTRL_SKIP_DIS pristine-7.3.6/drivers/clk/qcom/`；上游 `git grep HW_CTRL_SKIP_DIS v7.4-rc4 -- drivers/clk/qcom` = 0 命中 | 上游无此 flag/无此字段；GPU 侧相邻（mdss gdsc），是 elden 显示稳定性的关键钩子，保留并考虑上游化 |
| C2 | gcc pcie gdsc `GENPD_FLAG_ACTIVE_WAKEUP` | `gcc-sm8750.c:2892/2907`；上游 gcc-sm8750.c 无此行 | 上游无此字段用法（gcc-sm8750），保留 |
| C3 | gmu `opp-687500000`（若上机确认 GMU 真能跑该档） | `sm8750.dtsi` gmu_opp_table | 上游 opp 表无此档；待 B5/B7 上机验证后决定保留或删 |
| C4 | gpu 节点 `cx_dbgc` reg + zap firmware-name | 本地 `gpu@3d00000` 块 | 上游无 `cx_dbgc`、无 firmware-name；firmware-name 板级必需（zap 镜像路径），保留 |
| C5 | elden 板 gpuss thermal/cooling-device 钩子 | `sm8750-lenovo-elden.dts` | 板级文件上游不可能有；保留 |

---

## 3. 可执行删除/适配计划（只写计划，不执行）

前置裁决（需人工/上机定，本 lane 不决定）：**B1 chip id** 与 **B3 speedbin 映射**。方法 = 在机上读 `0x4405000x` revision（`debugfs`/`qfprom`/启动日志），对照 DTS compatible 与 catalog；二者决定 B8 的 OPP 表取哪边。

步骤（估算删除量：重放树 GPU 相关 **A 类可删 ~330 行**（a6xx_catalog.c +309 的 95%、adreno_gpu.h +5、gcc use_rpm +1）；B 类适配 ~8 处；C 类保留 ~25 行 + 板级）：

1. **等上游 rebase 落地后**（切到含 v7.4-rc4 msm 的基线），删除本地 `a6xx_catalog.c` 全部 a830_* 数组与 catalog 条目、`adreno_is_a830()`、gcc `.use_rpm` —— 改由上游 `a8xx_catalog.c` 提供（A1–A9）。
2. **B2/B9 机械适配**：随上游结构，protect count 用上游 64；文件搬 `a8xx_catalog.c`。
3. **B1 裁决后**：chip id 统一（若确认真值是 …5000，则本地条目只留 chip_ids/speedbins 差异部分提 patch 上游）。
4. **B3+B8 成对改**：speedbin 映射与 gpu_opp_table 的 supported-hw 位图必须同轮切换，禁止只改一边。
5. **B4–B6 上机核对**：gmu 基址 3d37000 vs 3d6c000、gpu reg 长度、是否补 "axi" clock —— 用真机 GMU probe 日志裁决；上游地址与 downstream FWS 文档冲突时走 upstream mailing list 求证。
6. **保留 C1–C5**：`HW_CTRL_SKIP_DIS` 保持本地 patch（并按 §7 M 系列评估上游化为独立 gdsc 系列）；elden 板 dts 与 zap firmware-name 保留。
7. **门禁（删除/适配后必须全过）**：
   - `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dtbs_check W=1 qcom/sm8750-lenovo-elden.dtb`（重点看 compatible `adreno-4405000x` 是否匹配上游 yaml、cx_dbgc reg 警告）；
   - `scripts/build-kernel.sh` 全量编译 + msm/clk 模块加载无符号错；
   - QEMU 冒烟 `scripts/qemu-full-chain-smoke.sh`（判不了 GPU，仅保启动链）；
   - **上机**：GPU probe（dmesg 无 GMU HFI 超时）、`mesa`/glmark 或 Weston 合成出图、`/sys/kernel/debug/dri/0` GPU 名为 a830、温度/降频路径经 gpuss0 thermal。

## 4. 风险

- B1/B3/B8 三者耦合，chip id 若与上游不一致而硬套上游 catalog，GPU 直接 probe 失败。
- C3 gmu 687.5MHz 档删/留需上机数据，暂列「待裁决」。
- `HW_CTRL_SKIP_DIS` 是本地私有 flag，上游化前删除重放树中其他 patch 时勿误删 gdsc.c hunk。

（本报告为 lane J 只读产物；未修改任何源码/patch/设备。）
