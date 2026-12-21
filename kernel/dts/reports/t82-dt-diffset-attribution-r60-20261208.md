# T82 纯上游 DT schema 差集归因（第六十轮 lane E，2026-12-08）

作者：lane E worker（AI 辅助，作者校对）。任务：对纯上游 schema 下板级 DTS 诊断（run C）**首次逐条归因**，产出收口清单。**本轮不改任何 DT、不改白名单、不改账本、不投递。**

## 1. 三档读数（命令与日志可回指）

命令（2026-12-08 09:08 一次跑全，build-slot 槽 `elden:t82-r60`，jobs 8）：

```
timeout -k 60 5400 build-slot run elden:t82-r60 --jobs 8 -- \
  bash scripts/gate-board-dts-pure-upstream.sh --whitelist --keep
```

rc=0。原始日志：`out/t82-r60/gate-20261208-090821.log`；gate 分轮日志 `/tmp/gtboard/logs/run-{a,c,w}.log`；`--keep` 保留 worktree=`/tmp/gtboard/wt` obj=`/tmp/gtboard/obj`（复跑省一次全量 schema 生成）。

| 档位 | 含义 | 诊断数 |
|---|---|---|
| run A | 树内原样 binding（自带 6 新增 + 18 改过） | **1** |
| run C | 纯上游 v7.3.6-base schema（回退 18 改 + 删 6 新增） | **44** |
| run W | 纯上游 + 回填白名单 8 个 keep-local binding | **35** |

- 白名单外 = run W = **35**；白名单内 = run C − run W = **9**；35 + 9 = 44 = run C ✓（gate 自身也核了这条）。
- dtc W=1 warning：A 2 / C 2 / W 2（不计入诊断，gate 口径）。
- 账本核对：`versions/dt-pure-upstream-baseline.tsv` 现行行 `eafc1e5b… 1 44 2026-12-04 v7.3.6-base`（45 是 sha `a6726a2` 的旧行；本轮树 sha = `eafc1e5b4cb8e476a9369c8cd5991ec1694496f1`，是 2026-12-04 lane g 的测量分支 tip）。本轮 run C = 44 与账本同 sha 行**一致**，无递增，不触发 ratchet。白名单模式不给 `--expect` ⇒ 只报数不判、不写账本（gate 头注约定）。

## 2. 归因统计

逐条明细 = `out/t82-r60/diagnostics.tsv`（44 行，列：编号/档位/节点/诊断文本/归因类/收口动作；每行可回指 `/tmp/gtboard/logs/run-c.log`）。

| 档位 | 条数 | 占 run C |
|---|---|---|
| ① 真差集（我们 DT 不合规 / 临时件待收口） | 2 | 4.5% |
| ② 白名单内（keep-local binding 兜住，引白名单行） | 9 | 20.5% |
| ③ 上游 schema 不足/过严（需提上游 binding patch） | 33 | 75% |
| **合计** | **44** | 100% ✓ |

**结构结论**：纯上游差集的主体不是「我们 DT 写错」（①只有 2 条、且都是明知故犯的临时件），而是 ① 24 个本地 binding 里**除白名单 8 个之外还有 16 个**在兜 33 条「上游 binding 缺能力」的差（gcc/dwc3/dsi-phy/pcie/sound/camera/输入/音频等），② 8 个白名单件兜 9 条。run A 只剩 1 条 = 本地 binding 面铺得非常宽，这正是 §2 报告（archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md）说的「自证」。

## 3. 逐条归因（摘要）

### 3.1 ② 白名单内（9 条，恒 = run C − run W）

| 条目 | 白名单行（versions/dt-local-binding-whitelist.tsv） | reopen_when 摘要 |
|---|---|---|
| mdss `'iommus' is a required property` + dpu `iommus unexpected`（2 条） | mdss-common.yaml（§1.3）+ qcom,sm8650-dpu.yaml（§1.4），同进退 | m8-mdss-v5-20261114 评审有结论：接受挂 DPU 则随系列投出；被拒则板级改回挂 mdss 并上机复验后删件 |
| smmu `qcom,preserve-boot-mappings`（1） | arm,smmu.yaml（§1.6） | arm-smmu preserve-boot-mappings 驱动+binding+ABI 系列立项并投出（当前无在飞系列，立项即重开） |
| flash-led 电池约束（pmic@1 与 led-controller@ee00 各 1，共 2） | qcom,spmi-flash-led.yaml（§1.7） | leds-qcom-flash 三属性系列立项并投出 |
| ptn3222 `qcom,param-override-seq-c1` regex + type（2） | nxp,ptn3222.yaml（§1.11） | 与 phy 维护者就序列通用性论证有结论 |
| pmic-glink `qcom,battery-current-inverted`（1） | qcom,pmic-glink.yaml（§1.14） | qcom_battmgr 电流符号反转系列立项合入 |
| ath12k `qcom,msi-iova`（1） | qcom,ath12k.yaml（§1.9） | ath12k 110e + msi-iova 系列立项合入 |

### 3.2 ① 真差集（2 条）

| 条目 | 归因 | 收口 |
|---|---|---|
| `pmic@2f: failed to match … ['willsemi,wl2868c']` | 临时件（local-binding-audit #24，非 keep-local，故不入白名单） | wl2868c 驱动上游化 / 换基线即删节点 |
| `touchscreen@0: failed to match … ['novatek,nt36536-ts']` | 临时件（audit #19） | nt36536 驱动上游化 / 换基线即删节点 |

### 3.3 ③ 上游 schema 不足/过严（33 条，全部来自「本地改过/新增、白名单外」的 16 个 binding）

每条的机制核对方式：`git -C build/replay-20261129/pristine-7.3.6 diff v7.3.6-base HEAD -- <binding>` 看本地改了什么（本地加的属性在 run C 被回退 ⇒ 诊断复现）；`/tmp/gtboard/wt/` 看上游原样。

| 诊断（条数） | 涉及 binding（本地改动） | 提 patch 方向 |
|---|---|---|
| 根节点 `compatible: 'oneOf' conditional failed` + `failed to match ['lenovo,elden','qcom,sm8750']`（2） | arm/qcom.yaml：boards enum 加 lenovo,elden | 随板级支持系列把 lenovo,elden 写进 qcom.yaml |
| gcc `power-domains [[36,0],[36,8]] too long`（1） | qcom,sm8750-gcc.yaml：minItems 1→2、加 MX PD | gcc 系列里放宽 maxItems（核对 MX PD 语义是否该上游） |
| dwc3 `usb@a600000` 组：usb-psy-name type（1）、endpoint mux-state ×2、endpoint `mux-state/usb-role-switch unexpected`（1）、顶层 19 属性 `Unevaluated`（1），共 5 | snps,dwc3-common.yaml：本地加了 usb-psy-name/port-select-gpios/mux-state/usb-role-switch/hs-port；dr_mode/phys/snps 组上游 dwc3-common 有却被 `qcom,snps-dwc3.yaml` 顶层 `unevaluatedProperties: false` 拒 | 先上游讨论 dr_mode/phys/snps 组在 qcom,snps-dwc3 下被拒的机制（可能是 $ref/unevaluated 组合坑），再补 usb-psy-name 等本地新增四属性 |

> **2026-12-08 r61 更新（lane G，`reports/t82-dwc3-upstream-r61-20261208.md`）**：上面这条「③ 5 条」已细化到**3 件事** —— 端点 `mux-state`/`usb-role-switch` + `port-select-gpios` = **改我们 DT**（在飞 dwc3-v17 的 `mux-controls` + `endpoint@0/@1` 形状，探针 F2：簇 19→1）；顶层 19 属性簇 = **机制连带**（其中 17 个上游早有声明，三种候选机制改法全部试错不成立）；`usb-psy-name` = **上游真缺**（`core.c` 在读、`v7.3.6-base` bindings 0 处声明），出件前置 = DT 先收口（台账 B16）。本轮不出件；本行原口径（③ 5 条）保留作历史。
| `awinic,aw88461` fail-match ×2 | awinic,aw88395.yaml：enum 加 aw88461 + 条件 required | aw88461 随驱动系列补 compatible/属性 |
| `awinic,aw86937` fail-match ×2 + ram-waveform-index type ×2 | awinic,aw86927.yaml：enum 加 aw86937 + firmware-name/awinic,ram-waveform-index | 同上随 haptic 驱动系列 |
| q6apm `dais:iommus`/`iommus too long`（2） | qcom,q6apm-dai.yaml：maxItems 改 4 | 放宽 iommus maxItems（先核对 4 条 SID 是否都必要） |
| `giantec,gt9764` fail-match + aac-mode/aac-timing type（3） | media/i2c/giantec,gt9764.yaml 本地新增 | 提全新 binding（随 VCM 驱动系列） |
| `samsung,s5kjns`（1）/`galaxycore,gc08a8`（1）fail-match | 两份本地新增 media/i2c binding | 随相机驱动系列各提一份 |
| `qcom,sm8750-camss` fail-match（1） | media/qcom,sm8750-camss.yaml 本地新增 | 随 CAMSS 驱动系列（大件，后置） |
| dsi-phy `qcom,cphy-timing-ctrl` unexpected + type ×2 ×2 phy（4） | qcom,dsi-phy-7nm.yaml：补 uint8-array[14] | dsi-phy 系列补 C-PHY 时序属性 |
| `qcom,wcn7861-pmu` fail-match + 三属性 type ×3（4） | regulator/qcom,qca6390-pmu.yaml：enum + pdc-init-table/vreg-pdc-map/pmu-vreg-map | 随 WCN7861 PMU 驱动系列 |
| pcie `vdda-supply unexpected`（1） | pci/qcom,pcie-sm8550.yaml：补 vdda-supply | 补属性（核对其他平台是否同需） |
| sound `'widgets' does not match`（1） | sound/qcom,sm8250.yaml：补 widgets | 补 widgets（上游其他 qcom sound binding 已有同款定义可参照） |
| coresight `arm,primecell-periphid does not match`（1） | qcom,coresight-tnoc binding（上游原样，无此属性声明） | 补 primecell 通用属性声明或核对 DT 用法 |

条数核对：2+1+5+2+4+2+3+2+1+4+4+1+1+1 = 33 ✓。

## 4. 收口清单（按动作分组；本轮只列不做）

### A. 改 DT 节点（P1–P2，成本小时级/件）

| 优先级 | 文件 + 节点 | 动作 | 预计成本 |
|---|---|---|---|
| P1 | `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` → `/soc@0/geniqup@8c0000/i2c@888000/pmic@2f`（wl2868c） | wl2868c LDO 驱动上游化立项后删/换；换基线前保留 | 驱动系列中（另有 lane 跟） |
| P1 | 同文件 → `/soc@0/geniqup@ac0000/spi@a90000/touchscreen@0`（nt36536） | 同上，随触屏驱动上游化 | 驱动系列中 |
| P2 | `sm8750.dtsi`/板 dts → `usb@a600000` 的 `phys/phy-names/dr_mode/…` 组 | 若上游裁定 snps-dwc3 组合坑成立则不动 DT；否则把属性挪到上游期望的位置 | 待上游讨论结论，先不预改 |
| P2 | q6apm dais 节点 `iommus` 4 条 | 核对 4 条 SID 是否都必要；多余则删（顺带 run W −1~2） | 0.5 h 核对 |

### B. 提上游 binding patch（P0–P3，成本取决于是否有配套驱动系列）

| 优先级 | binding 文件 | 补什么 | 预计成本 |
|---|---|---|---|
| P0 | `arm/qcom.yaml` | boards enum 加 `lenovo,elden`（随板级系列，一次解决 2 条） | 低（搭车） |
| P0 | `usb/snps,dwc3-common.yaml` + `qcom,snps-dwc3.yaml` | ① upstream 讨论 dr_mode/phys/snps 组被 unevaluated 拒的机制；② 补 usb-psy-name/port-select-gpios/mux-state/usb-role-switch | 中（先讨论） |
| P1 | `sound/qcom,sm8250.yaml` | 补 `widgets`（上游有现成参照，最易先投） | 低 |
| P1 | `clock/qcom,sm8750-gcc.yaml` | power-domains maxItems 2 + MX PD 描述 | 低（随 gcc 系列） |
| P1 | `phy/qcom,dsi-phy-7nm.yaml` | `qcom,cphy-timing-ctrl` uint8-array[14]（4 条/次） | 低（随 DSI 系列） |
| P1 | `pci/qcom,pcie-sm8550.yaml` | `vdda-supply` | 低 |
| P2 | `sound/awinic,aw88395.yaml`、`input/awinic,aw86927.yaml` | aw88461 / aw86937 compatible + 新属性（6 条/对） | 中（随驱动系列） |
| P2 | `regulator/qcom,qca6390-pmu.yaml` | wcn7861-pmu enum + 3 个 string-array 属性（4 条） | 中 |
| P2 | `sound/qcom,q6apm-dai.yaml` | iommus maxItems 放宽 | 低 |
| P3 | 新 binding：`media/i2c/giantec,gt9764.yaml`、`samsung,s5kjns.yaml`、`galaxycore,gc08a8.yaml`、`media/qcom,sm8750-camss.yaml` | 全新文件，随相机/VCM 驱动系列 | 大（camss 是大件） |
| P3 | coresight-tnoc binding | `arm,primecell-periphid` 声明 | 低 |

注：16 个白名单外本地 binding 全部有上游出口方向；其中 8 个白名单件（§3.1）的重开条件不变。投递一律按 `TASKS/README.md` §7 逐次批准，本轮不投。

## 5. 边界声明

1. **本轮不改 DT**：所有「该改什么」只落在 §4 清单；仓内 DT/binding/白名单/账本零改动（`git status` 干净可复核）。
2. **不投递**：无任何外发；P0 项也只是备料结论。
3. 数字口径：三档数来自 gate 单次运行 stdout（`out/t82-r60/gate-20261208-090821.log`）；逐条诊断文本来自 `/tmp/gtboard/logs/run-c.log` 的 `^arch/…\.dtb: ` 行，44 条逐行入 TSV，未凑数（gate 自核 35+9=44 通过）。
4. 局限：归因基于 v7.3.6-base 树内证据 + 本地 binding diff 对照，未逐条跑「上游 schema 加一个属性即消失」的注入实验；dwc3 顶层 `unevaluatedProperties` 拒 dr_mode/phys/snps 组的机制（③最大单簇）标为「需上游讨论」，收口时先做最小复现。
