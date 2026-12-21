# T82 第三件（batch2）：fix-binding 条目逐条坐实 + 新缺口草案

> 轮次：2026-12-01。输入 = `versions/dt-conformance-ledger.tsv`（45 行）+ `archive/20261219-reports-old/t82-dt-conformance-ledger-20261201.md` + `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2.2。
> 唯一写入 = `patches/upstream/board-dts-conformance-20261201/0004-*`（新增）、`versions/dt-conformance-ledger.tsv`（改内容）、本文件。
> 未碰：0001–0003（另一 lane 投递预检在用，仅只读引用）、日常线树、`scripts/`、`TASKS/`、`INDEX.md`；未 commit；未投递；未派二级代理。build-slot = `y700-elden:T82-b2`（take id 195613-2379348）。

## 0. 范围更正（先说清口径）

上一轮报告 §1 写「fix-binding 13 条」但列了 14 个 id（D09,10,17,18,19,30,31,32,33,34,35,36,38,40）。本轮逐条核台账 `修法` 列：**实际 = 14 条**（另 D20/D21 两条 `fix-binding` 未列进上一轮 id 清单——它们与 D18 同因）。本报告按 14 条逐条定性。

## 1. 逐条定性表（证据全部是 grep/实测，不是推断）

| id | 属性 | 定性 | 承载者 / 处置 | 证据（`grep -n` 级） |
|---|---|---|---|---|
| D09 | ptn3222 `qcom,param-override-seq-c1` 属性名不在 binding | **④ wontfix-binding（本轮不出草案）** | 需驱动+binding 联合系列，或驱动内置表 | `git show v7.3.6:drivers/phy/phy-nxp-ptn3222.c \| grep param-override` = **0 命中**；本地驱动在读：`wt/fastrpc-sensorspd-test/drivers/phy/phy-nxp-ptn3222.c:89` `const char *property = "qcom,param-override-seq-c1"`；`grep -rn param-override patches/upstream/` = 0（无任何在飞系列） |
| D10 | 同上（裸字节/类型） | **④ wontfix-binding** | 同 D09；本地 binding 已定义 `uint32-matrix`（`wt/.../nxp,ptn3222.yaml:31`），上游化前提 = 驱动系列先行 | 同 D09 |
| D17 | dwc3 `usb-psy-name` 裸字节无类型 | **③ 本轮出草案 0004** | `patches/upstream/board-dts-conformance-20261201/0004` | 上游驱动在读：`git show v7.3.6:drivers/usb/dwc3/core.c` → `:2237 device_property_read_string(dwc->dev, "usb-psy-name", ...)`；**在飞系列未承载**：`grep -n "usb-psy-name" patches/upstream/dwc3-v17-20261130/*.patch` = **0 命中**（上一轮台账「dwc3-v17 在飞补 binding」对该属性不成立，已改台账） |
| D18 | usb endpoint `mux-state,usb-role-switch` unevaluated | **① 已被在飞系列带走** | `patches/upstream/dwc3-v17-20261130/v17-0001-dt-bindings-usb-snps-dwc3-describe-two-connectors-on.patch` | `grep -n "mux-state" v17-0001...patch` = **11 处 hunk**（`+++ b/.../snps,dwc3-common.yaml +106 行`，ports/port@0 双 endpoint + `required: [usb-role-switch, mux-state]` + oneOf 反值约束）；cover letter §255-322 逐段讨论的正是本板 endpoint 形状 |
| D19 | usb 本体 19 属性整体 unevaluated | **① 在飞系列覆盖触发面 + 本轮实证根因** | v17-0001（同上）+ 复测注记 | 本轮最小复现实验（`/tmp/t82test/gen*.py` + `dt-validate`）：**只要节点带 `ports` 图对象，dtschema 2026.9 + jsonschema 4.19 就丢失 `allOf: $ref snps,dwc3-common.yaml#` 分支的全部注解**，把 dr_mode/phys/snps,*（全部本来合法、`B-no-ports` 变体下零诊断）打成 unevaluated；去掉 `ports` 即 clean。⇒ D19 不是「属性缺声明」，任何属性声明类 patch 都修不了它；等 v17-0001 重构 ports 后复测 |
| D20 | endpoint `mux-state=<0>` 裸字节 | **① 已被 v17-0001 带走** | 同 D18 | 同 D18（mux-state 类型 + oneOf hunk） |
| D21 | endpoint `mux-state=<1>` 裸字节 | **① 已被 v17-0001 带走** | 同 D18 | 同 D18 |
| D30 | dsi-phy `qcom,cphy-timing-ctrl` unevaluated | **④ wontfix-binding（本轮不出草案）** | 需驱动+binding 联合系列，或驱动内置表 | **真没承载**：`grep -rln "cphy-timing" patches/upstream/` = **0 命中**；`ls patches/upstream/m6-dsi-phy-v3-20261126/` 仅 `0001-...PLL_SYSTEM_MUXES...patch`（驱动 PLL patch，无 binding hunk）；上游 v7.3.6 `dsi_phy.c` 无该属性读取（`git show v7.3.6:drivers/gpu/drm/msm/dsi/phy/dsi_phy.c \| grep u8_array` = 0）；本地驱动在读：`wt/.../dsi_phy.c:649` `of_property_read_u8_array(..., "qcom,cphy-timing-ctrl", ...)`。上一轮台账「m6-dsi-phy-v3 在飞」对该属性不成立，已改台账 |
| D31 | 同上裸字节 | **④ wontfix-binding** | 同 D30 | 同 D30 |
| D32 / D33 | phy@ae97000 同 D30/D31 | **④ wontfix-binding** | 同 D30 | 同 D30 |
| D34 / D35 | flash-led battery 三属性 | **② 已出草案** | `0002-dt-bindings-leds-qcom-spmi-flash-led-...` | 既有件（未动） |
| D36 | tnoc `arm,primecell-periphid` | **① 已被在飞系列带走** | `patches/upstream/sm8750-tnoc-periphid-20261127/v1-0001-dt-bindings-arm-qcom-coresight-tnoc-allow-the-AMBA-periphid.patch` | patch 标题即「allow the AMBA periphid」；`:7 TNOC is an AMBA device, so its node may need "arm,primecell-periphid"` |
| D38 | pcie `vdda-supply` | **② 已出草案** | `0001-...pcie-sm8550-document-vdda-supply.patch` | 既有件（未动） |
| D40 | sound `widgets` | **② 已出草案** | `0003-...sm8250-document-widgets.patch` | 既有件（未动） |

**顺手核出的两个上一轮台账失真（本轮已改 TSV）**：
1. D17 依据里「dwc3-v17-20261130 在飞补 binding」——实际 v17 全系列 grep `usb-psy-name` = 0，该属性无人承载（本轮补 0004）。
2. m3-6-2026-10-13 对 D43/D44/D45（wcn7861-pmu 三张表）**只承载 compatible**：`grep -n "pdc-init\|vreg-pdc\|pmu-vreg" patches/upstream/m3-6-2026-10-13/000[12]*.patch` = 0 命中；上游 v7.3.6 `git grep "pdc-init-table" v7.3.6 -- drivers` = 0。这三条属「本地驱动特性」，与 D09/D30 同类；它们本就标 `upstream-dep`，本轮维持原分类但在本报告记录失真。

## 2. 新草案：0004 `dt-bindings: usb: snps,dwc3: document usb-psy-name`

- **性质**：`snps,dwc3-common.yaml` +5 行（`usb-psy-name: $ref types.yaml#/definitions/string` + description），不改 DT/驱动，无语义变化。
- **三问门**：Q1 上游子系统有（dwc3 binding 面）；Q2 上游驱动已在读（core.c:2237，`dwc3_get_usb_power_supply` → `power_supply_reg_notifier` → gadget VBUS draw 预算）；Q3 硬件事实（板 `:3069` `usb-psy-name = "qcom-battmgr-usb"`，pmic-glink 电量计供电跟踪）。
- **为什么该放 dwc3-common**：读它的代码在 dwc3 core（非 qcom glue），common 才是属性的正确家；qcom,snps-dwc3.yaml 已 `allOf: $ref snps,dwc3-common.yaml#`（v7.3.6 `:169`）。

## 3. 为什么 ptn3222 / dsi-phy cphy 变成 wontfix（任务点名的重点候选）

两条是同一形状：**属性消费方是本地驱动补丁，上游驱动不读**。只出 binding 草案 = 给上游文档化一个没有上游消费者的 vendor 属性，reviewer 第一个问题是「哪个驱动读它？」——答案是「只有我们树里的补丁」，必被拒。正确路径二选一（都超出本批「纯 binding 补声明」边界）：
- **驱动+binding 联合系列**：ptn3222（maintainer Dmitry Baryshkov，`nxp,ptn3222.yaml` 上游已有）投 `phy-nxp-ptn3222.c` 读序列补丁 + binding `uint32-matrix` 声明；dsi-phy 投 `dsi_phy.c` `of_property_read_u8_array` 补丁 + binding `uint8-array` 声明。
- **驱动内置表**：把 4 组/1 组调时值按 compatible 写进驱动表，DT 属性删除（D09/D10 直接消失）。
本轮不替这两条做决定，台账标 `wontfix-binding` + 证据，待立项。

## 4. 实测读数（Verify）

```
① 既有草案未破坏：git -C /tmp/t82b/wt apply --check 000{1,2,3}.patch → 3/3 rc=0
② 新草案：git apply --check 0004 → rc=0；apply 后
   make O=/tmp/t82b/objb dt_binding_check DT_SCHEMA_FILES=usb/snps,dwc3-common.yaml → rc=0（0E/0W）
   （首版 type: string 被 dt meta-schema 拒：'string' is not one of ['boolean','object']，
    改 $ref types.yaml#/definitions/string 后过——教训记 PITFALLS 候选）
③ run C 诊断数（/tmp/t82b/wt2 = daily a6726a2de + bindings 回退 41f5cbb1b + 删 6 本地新增）：
   基线（复现上一轮）                     → 45
   + 0004 单独                            → 44（消失行 = D17 usb-psy-name bare-byte；
                                             D19 行仍在且 psy 仍在 18+1 列表内 = 注解丢失 artifact 仍在，符合定性）
   + 0001–0003 + 0004                     → 40（45−4−1，与两批草案各自消掉 D34/D35/D38/D40/D17 一致）
④ git status --porcelain（项目树）       → 仅本轮三组写入（见 §6）
⑤ sdm845-mtp.dtb 对照（同 pristine schema）→ 0 条诊断，证明 qcom,snps-dwc3 校验路径本身没坏，
   D19 是「本板 ports 用法 + 工具链注解丢失」的组合，不是 binding 结构性失效
```

## 5. 递减账（45 → 剩余）

| 步 | 诊断数 | 消掉 |
|---|---|---|
| run C 基线 | 45 | — |
| + 0001–0003（上一批，不动） | 41 | D34, D35, D38, D40 |
| + 0004（本轮） | **40** | D17 |
| 剩余 40 条构成 | | 13 缺 schema + 1 根 compatible（全 upstream-dep）；D18/D19/D20/D21 在飞 v17 合入后复测；D03/D15/D16/D28/D29/D37/D41 fix-dts 需设备窗；D06/D11-14/D22-27/D39/D42-45 等系列/窗口；D09/D10/D30-33 wontfix-binding（§3）；2 条 dtc W=1 不计 |

## 6. 收尾状态

- 写入清单：`patches/upstream/board-dts-conformance-20261201/0004-dt-bindings-usb-snps-dwc3-document-usb-psy-name.patch`（新增）、`versions/dt-conformance-ledger.tsv`（D09/D10/D17/D18/D19/D20/D21/D30-33/D34/D35/D38/D40 共 15 行 `修法`/`依据` 更新，仍 46 行）、本文件。0001–0003 与其 README/GATES.md 一字未动。
- 临时面：`/tmp/t82b/{wt,wt2,obj0,objb}`（v7.3.6 worktree、daily worktree、两个 obj）、`/tmp/t82test/`（D19 复现实验）用完即删；日志 `/tmp/t82b/*.log` 留 /tmp。
- build-slot `195613-2379348-y700-elden_T82-b2` 收工 drop；未 commit；未投递。

## 7. 残留风险

1. D19 定性依赖本机 dtschema 2026.9 + jsonschema 4.19 的实测行为；dtschema 升级后注解丢失可能被修复，届时 45 条账要重跑。
2. 0004 的 description 措辞（"as consumed by the DWC3 core driver"）可能被 reviewer 要求点名具体机制（notifier/VBUS draw），代价 = 改 3 行文本。
3. wontfix-binding 5 条（D09/D10/D30-33）没有排期，属台账挂起态；若长期不动，板文件进上游 v12+ 时这些诊断会随板文件一起被上游看到。
