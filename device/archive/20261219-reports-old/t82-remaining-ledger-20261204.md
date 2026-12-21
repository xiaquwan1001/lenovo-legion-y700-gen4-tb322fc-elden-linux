# T82 余项细化（可派单表）— 2026-12-04，lane d

> 口径：把 `TASKS/next/T82.md` ★2026-12-04 收口结论节的「缺 schema 13 条 / wontfix-binding 5 条」从一句话细化成可派单表。
> **零上机、零重编（不跑 dtbs_check，主机负载 BUSY）、零外发、不改台账真源**。每条断言指回
> `versions/dt-conformance-ledger.tsv`（下称「台账」，行号 = 文件行）、`archive/20261219-reports-old/t82-fixdts-prep-20261203.md`（下称「prep §」）、
> `archive/20261219-reports-old/t82-ledger-close-20261204.md`（下称「close §」）、`archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md`（下称「batch2 §」）、
> `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md`（下称「conformance §」）。
> 残留 40 条的构成账（缺 schema 13 / 裸字节 14 / 属性名不在 binding 7 / unevaluated 5 / oneOf 1）= prep §3 末段 + batch2 §5 表「剩余 40 条构成」行，本报告不重测。

## 1. 缺 schema 13 条（诊断面：`failed to match any schema`，根本不校验）

口径：台账「类别 = 缺binding schema」共 13 行（D02/D04/D05/D06/D07/D08/D11/D13/D22/D25/D26/D27/D42；D01 是「根compatible条件」单列，不属本 13，close §2 第 8 行）。逐条：

| 台账行 | 涉及节点 | 上游是否已有既定 binding 在审 | 能否自造 binding | 代价 | 类 |
|---|---|---|---|---|---|
| D02 | `/`（root，`lenovo,elden`） | 是 — v10/0001 在飞，合入即消（台账:2 D01 行修法列同源） | 否（随板 compatible 系列走） | 约 0 人日（等合入后树上复跑 run C） | upstream-dep |
| D04 | `i2c@884000/amplifier@34`（awinic,aw88461） | 是 — `aw88461-20261201-v3` 已投，patchwork 15039558（台账:5 修法列） | 否 | 约 0 人日（等评审） | upstream-dep |
| D05 | `i2c@884000/amplifier@37`（同 D04 节点对） | 同 D04 | 否 | 同 D04 | upstream-dep |
| D06 | `i2c@888000/pmic@2f`（willsemi,wl2868c） | 是 — next-20261125 已有 binding（台账:7 修法列；conformance §2.2） | 否 | 约 0 人日（等合并窗口） | upstream-dep |
| D07 | `serial@898000/bluetooth`（qcom,wcn7861-bt） | **否 — 无任何上游系列**（台账:8 修法列） | **可自造**（立项前本地 binding 保留，台账:8） | 约 1–2 人日（binding 草案 + §7 逐次批准投递） | 可自造（upstream 空位，须立项） |
| D08 | `spi@a90000/touchscreen@0`（novatek,nt36536-ts） | 是 — `nt36536-ts-20261201`（6 枚）在飞（台账:9） | 否；合入后须删本地私有 yaml 防双 schema 冲突（台账:9） | 约 0.5 人日（合入后删本地文件 + 复测） | upstream-dep |
| D11 | `i2c@a98000/haptic-controller@5a`（awinic,aw86937） | 是 — `aw86927-20261027` 系列 0001 带 AW86937（台账:12） | 否 | 约 0 人日（等评审） | upstream-dep |
| D13 | `haptic-controller@5b`（同 D11） | 同 D11 | 否 | 同 D11 | upstream-dep |
| D22 | `lens@c`（giantec,gt9764） | 随 m4-camss 系列承载（台账:23） | 否；本地 gt9764.yaml 届时删除 | 约 0.5 人日（合入后清理） | upstream-dep |
| D25 | `camera@56`（samsung,s5kjns） | m4-camss 系列（台账:26） | 否 | 同 D22 | upstream-dep |
| D26 | `camera@31`（galaxycore,gc08a8） | m4-camss 系列（台账:27） | 否 | 同 D22 | upstream-dep |
| D27 | `isp@ad27000`（qcom,sm8750-camss） | m4-camss 系列；cci0/cci1 属 SoC dtsi 系列不进板文件（台账:28） | 否 | 约 0 人日（随系列） | upstream-dep |
| D42 | `/wcn7861-pmu`（qcom,wcn7861-pmu） | 是 — `m3-6-2026-10-13` 在飞（binding+驱动，台账:43） | 否 | 约 0 人日（等评审） | upstream-dep |

分类小结与下一步：
- **等上游（upstream-dep）12 条** = D02/D04/D05/D06/D08/D11/D13/D22/D25/D26/D27/D42 —— 全部有在飞或已投系列承载（各台账行修法列；汇总账 batch2 §5「等系列/窗口」）。
  下一步动作一句话：**父代理在 upstream-watch 例巡里盯各自系列合入态，合入一轮后树上复跑 run C 归零并清对应本地放宽 yaml。**
- **可自造 1 条** = D07（wcn7861-bt，无任何上游系列，台账:8）。
  下一步动作一句话：**按 `TASKS/README.md` §7 立项一条 `qcom,wcn7861-bt` binding（+驱动空占位或挂 btqca）草案，备料后逐次批准投递。**

## 2. wontfix-binding 5 条（消费方是本地驱动补丁，上游驱动不读）

依据：close §2 第 9 行（D09/D10/D30/D31/D32+D33）+ batch2 §3 全节；「上游驱动不读」的 grep 实证在各台账行依据列（D09 行 = `git show v7.3.6:...ptn3222.c | grep param-override` 0 命中；D30 行 = `grep cphy-timing patches/upstream` 0 命中）。

| 台账行 | 涉及节点/属性 | 为什么不能单独改 binding | 需要哪个驱动的联合系列 | 若不做的实际风险 |
|---|---|---|---|---|
| D09 | `redriver@4f`（nxp,ptn3222）`qcom,param-override-seq-c1` | 纯 binding 草案无上游消费者（上游 `phy-nxp-ptn3222.c` 不读，台账:10 依据列），必被 reviewer 以「哪个驱动读它」拒（batch2 §3 第 1 句） | `phy-nxp-ptn3222.c` 读序列补丁 + binding `uint32-matrix` 声明，或改驱动内置表（batch2 §3 列 1） | 上游化该属性的门永久关死；板文件进上游 v12+ 时诊断随行（close §3 第 2 条引 batch2 §4 第 3 条） |
| D10 | 同节点，同属性裸字节无类型 | 同 D09（同属性的诊断另一半，台账:11） | 同 D09（上游化时用 uint8-array/uint32-matrix 逐项声明，台账:10 修法列） | 同 D09 |
| D30 | `phy@ae95000`（dsi-phy-3nm）`qcom,cphy-timing-ctrl` | `m6-dsi-phy-v3-20261126` 只有驱动 PLL patch 无 binding hunk；上游 `dsi_phy.c` 不读该属性、本地 `dsi_phy.c:649` 在读（台账:31 依据列） | `dsi_phy.c` `of_property_read_u8_array` 补丁 + binding `uint8-array` 声明，或驱动内置表（batch2 §3 列 2） | 被上游拒则成「不可上游化候选」（台账:31 修法列）；纯上游 schema 诊断持续 2 条/节点 |
| D31 | 同节点，同属性裸字节无类型 | 同 D30 | 同 D30 | 同 D30 |
| D32+D33 | `phy@ae97000` 同款两条 | 同 D30（第二个 phy 节点，同一属性族） | 同 D30（一份联合系列覆盖两个节点） | 同 D30 |

小结与下一步：5 条全部挂起态，路径二选一 = **驱动+binding 联合系列** 或 **驱动内置表**（batch2 §3 末段：「本轮不替这两条做决定，待立项」）。
下一步动作一句话：**父代理开一项「ptn3222 / dsi-phy cphy 联合系列 vs 内置表」立项裁决（各 1–2 人日备料），裁决前不派 binding 单件。**

## 3. 汇总表（本报告两类的派单口径）

| 类 | 计数 | 下一步 = 派给谁做什么 |
|---|---|---|
| 总数（本报告覆盖） | 18 条行（13 + 5） | 本表收口；另 D18–D21 等 dwc3 v17 合入复测、D37/D41 随 preserve 上游化联动（close §3 第 3/4 条），不在本表 |
| 可派单（可自造） | 1（D07） | 新立项 lane：worker 出 `qcom,wcn7861-bt` binding 草案 + `send-approval.sh --request`（台账:8；§7 逐次批准） |
| 等上游（upstream-dep） | 12 | 父代理 upstream-watch 例巡：盯 6 个在飞系列（aw88461/wl2868c/nt36536/aw86927/m4-camss/m3-6 + 板 compatible v10），合入后复跑 run C + 清本地放宽 yaml |
| 不做（wontfix-binding，暂） | 5 | 父代理裁决「联合系列 vs 驱动内置表」；裁决前不派单、不出 binding 单件（batch2 §3） |

## 4. 边界声明

本轮只写本报告 + `TASKS/next/T82.md` 末尾追加一节；未改 `versions/dt-conformance-ledger.tsv`、`patches-userland/`、`patches/upstream/`、`TASKS/NEXT.md`；未跑 dtbs_check（prep §3 的 40 条构成账为唯一计数来源）；未碰设备；零外发。无新实测结论。
