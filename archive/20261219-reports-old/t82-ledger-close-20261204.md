# T82 台账收口（2026-12-04，lane b，只读取证）

> 输入 = `TASKS/next/T82.md` 既有节 + 以下证据件；**零上机、零重编、零外发**。本报告每条断言给出指针（文件 §/数字），不做新实验、不得出新结论。

## 1. 收口口径表（四枚 fix-dts 补丁终态）

| 项 | 台账旧态 | 收口终态 | 依据（证据指针） |
|---|---|---|---|
| 0001（D03，gcc power-domains 只留 CX） | 现象正常但不足以单独放行 | **可落地** | `archive/20261219-reports-old/t82-0001-coldboot-device-20261203.md` §3/§5：12 样本×60 s，`boot_id` 恒定、`Unhandled context fault`=0、`SMR mask`=22=基线、clk/ufs fail=0、`--failed`=0；§1 DT 正面证据 = power-domains 8 B vs 生产 16 B。上一轮 0001+0002 窗的未定因复位未复现（§3/§4）。 |
| 0002（D15+D16，删 q6apm-dai iommus） | REJECTED | **不做**（维持 REJECTED，保持 4 条 mask=0 精确 ID） | 判据 = 新内核侧 `arm-smmu` preserve 路径定宽 `smr_mask_mask` 已上机把 `SMR mask … out of range` 22→0、fastrpc cb 附件 11→15、`q6apm-dai` 告警 0（`archive/20261219-reports-old/t82-preserve-mask-20261204.md`、`archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`，trial `20261203T224851Z-t82-preserve-mask-20261204` PASS）⇒ DT 侧不再需要放宽。成因链 = `qcom,preserve-boot-mappings` 跳过 `arm_smmu_test_smr_masks()`（`arm-smmu.c:2294-2297`），`smr_mask_mask` 只剩固件 OR 进的 `0x2`（`archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` §3.4/§5.1）。 |
| 0003（D28+D29，mdss iommus 上游形状） | FAIL 回滚（单打时） | **必须与 0004 成对**（内核先、DT 后） | 单打 0003 的 10 条 `cbfrsynra=0x800 cb=14` fault（`TASKS/next/T82.md` 2026-12-03 设备窗节）；根因 = fork 的 `arm_smmu_map_boot_framebuffer()` 只认 `qcom,sm8750-dpu` master、`memory-region` 只从 `dev->parent` 取（`archive/20261219-reports-old/t82-0003-smmu-stream-20261204.md`）。成对上机 PASS：fault 10→0、`platform ae00000.display-subsystem: boot framebuffer mapped before SID switch` 在、`card0-DSI-1 connected`、`msm_dpu` 绑定、`--failed`=0、回归 7P0F3S（`archive/20261219-reports-old/t82-0003-0004-device-20261204.md` §3/§4，trial `20261203T222346Z-t82-0003-0004-retest-20261204`）。 |
| 0004（map_boot_framebuffer 认 mdss master + memory-region 先自身后父） | 草案 | **fork-local，不作上游件** | `archive/20261219-reports-old/t82-0003-0004-device-20261204.md` §4 第 2 条：机制本身不在上游，属本机 fork 的配套修正。件 = `patches-userland/dt-fixdts-20261203/0004-iommu-arm-smmu-map-boot-framebuffer-mdss-master.patch`。 |

## 2. 逐条断言 → 证据指针（核对表）

| # | 断言 | 指针 |
|---|---|---|
| 1 | 0001 冷起复验 GOOD（12×60 s 六项读数） | `archive/20261219-reports-old/t82-0001-coldboot-device-20261203.md` §3 表 + §5；trail `reports/trials/20261203T045821Z-t82-0001-coldboot-20261203.json` |
| 2 | 0002 不做；SMR 上界 0x2 的来源 = preserve 分支 | `archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` §3.4、§5.1（裁决①）、§5.3（真修法在 fork preserve 路径 + D37） |
| 3 | preserve 定宽补丁上机 22→0（DT 不再需要放宽的前提） | `archive/20261219-reports-old/t82-preserve-mask-20261204.md`、`archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`（`22→0`、`26→34`、cb `11→15`） |
| 4 | 0003 单打恒等映射早退 → 10 条 fault | `archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §5（0003 探针与回滚判据）+ `TASKS/next/T82.md` 12-03 设备窗（fault 原文）；归因 `archive/20261219-reports-old/t82-0003-smmu-stream-20261204.md` |
| 5 | 0003+0004 成对 PASS、顺序硬约束 | `archive/20261219-reports-old/t82-0003-0004-device-20261204.md` §3 dmesg 行 585/963/964、§4 第 1/3 条 |
| 6 | 0004 fork-local 不作上游件 | `archive/20261219-reports-old/t82-0003-0004-device-20261204.md` §4 第 2 条 |
| 7 | 合规半边 45→40、消失的 5 条 = D03/D15/D16/D28/D29、新增 0 | `archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §3（`logs/diff-before-after-runC.txt`） |
| 8 | 残留 40 构成：缺 schema 13 / 裸字节 14 / 属性名不在 binding 7 / too-long 3+required 1+unevaluated 1；含 D37/D41 各 1 条 | `archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §3；构成账同款读数 `archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §1 表尾行 |
| 9 | wontfix-binding 5 条 = D09/D10/D30/D31/D32+D33（消费方是本地驱动、上游不读） | `archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §1 逐行 + §3 |
| 10 | D18–D21 已被 dwc3 v17-0001 承载，等合入后复测；D19 = dtschema 注解丢失 artifact | `archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §1 D18/D19/D20/D21 行 |
| 11 | D17（usb-psy-name）已由本轮 batch2 的 0004 草案承载（与本收口的内核 0004 同名不同件，勿混淆） | `archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §2 |
| 12 | ratchet 规则（run C 只降不升，记账须树上重跑门） | `archive/20261219-reports-old/t82-pure-upstream-gate-20261201.md` §2.1 + `archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §7 残留风险 5 |

## 3. 仍开着的余项

1. **缺 schema 13 条**：全 upstream-dep（各缺 binding），随对应驱动/binding 系列立项，本收口不动。
2. **wontfix-binding 5 条**：挂起态，需「驱动+binding 联合系列」或「驱动内置表」二选一立项；长期不动的后果 = 板文件进上游 v12+ 时这些诊断随行（batch2 §4 第 3 条）。
3. **D18–D21**：等 `patches/upstream/dwc3-v17-20261130` 合入后复测 run C。
4. **D37/D41**：不动 DT 行；随 `qcom,preserve-boot-mappings` 上游化（D37 本体）联动。
5. **0001 正式补丁线**：走 §7 逐次批准，未投。
6. **门账本刷新**：本轮只复刻 run C 数字，`versions/dt-pure-upstream-baseline.tsv` 未写；记账须在树上重跑 `scripts/gate-upstream-dtbs.sh`（prep 报告 §7 风险 5）。
7. **未证遗留**（若 0002 将来重评）：`0x1081/0x1061` 的 ADSP 固件用量；`preserve` 定宽与固件现存 SMR 的冲突面仅由单变量上机窗覆盖（`archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` §7 第 4/5 条）。

## 4. 边界声明

本轮只写 `TASKS/next/T82.md`（追加收口节）与本报告；未改 `TASKS/NEXT.md`、`TASKS/README.md`、`patches-userland/`、`scripts/`、`.pi/pending/ledger.jsonl`；未碰设备；零外发。
