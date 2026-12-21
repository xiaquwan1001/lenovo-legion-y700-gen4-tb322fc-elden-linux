# PLAN: 2026-12-04 第十三轮 — Mobian CI 定因 + 上游备料（arm-smmu / T82 余项）+ 常设两面

> 生成器：`scripts/round-new.sh`（骨架）；判据已填进 `gate.sh`，未填即红。
> 需求 = 用户 2026-12-04 20:0x「可以继续，能并行的派子代理」。
> 派发入口 = `.pi/pending/ledger.jsonl`（`--brief` = due 0 / scheduled 4 / conditions 5 / open 9）+ `TASKS/NEXT.md` §4.0a 的 🟡 行。

需求原文（交接 brief）：
1. 把 `TASKS/NEXT.md` 里 agent 可自主做、且**主机侧不重编译**的开放项做成一轮。
2. 每轮必派 D10 通信**只读**巡检 + 机器人评审全扫。
3. 上游化只做**备料**（`TASKS/UPSTREAM.md` §7 投递需逐次批准）。

## 0. 开工实测（父代理，2026-12-04 20:0x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `0a32670ef7`，worktree clean，双远端领先 0 | `git log --oneline -1` / `git status --porcelain` |
| 设备 | 在线 Linux，在机 vk200（`boot_b` `7bb214c4…`），`phoc`=1、`--quick` 8P/0F/2S | `scripts/device-ctl who` |
| 主机负载 | **LOAD BUSY**：28 核 load 14.4、busy 27%、Limbus 在跑；建议 `-j11`，mem 可申请 15.4 GB | `pi-load --brief` |
| 构槽/内存槽 | 构建槽剩余 26、内存预约 0 | `build-slot avail` |
| 台账 | `due=0`；条件触发 5（B5/B8/B9/C3/**D7**） | `python3 scripts/pending-queue.py` |

判断：**用户在主机上跑游戏（Limbus）⇒ 本轮不派重编译 lane**，改派 2 条只读 lane + 2 条轻量 lane（只 `git apply --check` / checkpatch / 文档，不起内核构建）。

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 资源槽 |
|---|---|---|---|---|
| a | researcher | `archive/20261219-reports-old/t106-mobian-ci-20261204.md` | `bash .pi/plans/2026-12-04-第十三轮-CI定因与上游备料/gate.sh --lane a` | 无 |
| b | researcher | `reports/d10-monitor-20261204-h.md`、`reports/bot-review-sweep-20261204-h.md` | `… --lane b` | 无 |
| c | worker | `patches/upstream/arm-smmu-preserve-mask-v0-20261204/`、`archive/20261219-reports-old/m-series-preserve-mask-prep-20261204.md` | `… --lane c` | 无（不编译） |
| d | worker | `archive/20261219-reports-old/t82-remaining-ledger-20261204.md`、`TASKS/next/T82.md`（只在末尾追加一节） | `… --lane d` | 无 |
| e | researcher | `archive/20261219-reports-old/preserve-abi-upstream-research-20261204.md` | `… --lane e` | 无 |
| f | worker | `patches/upstream/arm-smmu-qcom-smr-mask-20261204/`、`archive/20261219-reports-old/d9-arm-smmu-qcom-smr-mask-prep-20261204.md` | `… --lane f` | 无 |
| P（父代理） | 收口 + 复核 | `TASKS/NEXT.md`、`INDEX.md`、`.pi/pending/ledger.jsonl` | §3 | 设备串行锁 |

## 2. 各 lane 判据要点

- **a（T106 Mobian CI）**：给最新 pipeline 的 job id + **首错原文**（逐字）+ 定因链（哪一步没传什么参数）+ 一个**可执行修复方案**（具体文件/行/参数），以及「能否由我们改」的边界。只读 salsa API；不改上游。
- **b（常设两面）**：D10 窗口按实际写（**禁 `sleep` 凑时长、禁 grow_loop**），四面各给「新增 / 需动作 / 命令」；bot 全扫给 rc + self-test + 未处理计数。零外发。
- **c（arm-smmu preserve-mask 上游件备料）**：判断该不该/能不能上游化（本机 fork 的 `arm_smmu_map_boot_framebuffer()` 上游是否有等价物；`smr_mask_mask` 定宽是不是通用问题），按上游规范出 v0 备件（commit message 过 `scripts/msg-style-check.py`），**只备料不发**。给 punch list：还缺什么证据/口径才能投。
- **f（D9 窄改备料，父代理 20:3x 追加）**：父代理复核发现上游 pristine **已有** QC 保 boot SMR 的导入循环（`arm-smmu-qcom.c:450-529`，`arm-smmu.c:2113` 有 `preserved %d boot mapping`），而 `arm_smmu_test_smr_masks()`（992-1035）只用一个空闲 SMR 测宽、不并入已导入的固件 mask，attach 校验 `mask & ~smr_mask_mask`（1524-1526）会拒 ⇒ 窄改候选 = 导入时 `smr_mask_mask |= smrs[i].mask`。本 lane 只出 v0 备件 + README 三问门，**不投递**。
- **e（preserve ABI 上游化前置调研，用户 20:2x 追加）**：lane c 的结论是「真上游化前置 = preserve ABI 本身上游」，本 lane 负责判断这件事**能不能做、先做什么、要什么代价**：我们 fork 的机制带行号；上游亲缘机制（RMR install bypass SMR / identity-passthrough / handover）盘点；外部先例 ≥2（带 URL + 日期）；lore/patchwork 检索留痕（检索式 + 日期，无命中也算结果）；若要投需要什么（DT binding doc、ABI 定义、bit31 VALID 安全面、维护者要求、测试矩阵）；分阶段计划 + 人日 + **go/no-go 建议**。
- **d（T82 余项细化）**：13 条缺 schema / 5 条 wontfix-binding 逐条落成「能不能上游化 × 需要什么联合件 × 代价」表，供下一轮派单；**不重跑 dtbs_check**（要 20+ min 编译，违反本轮负载约束）。

## 3. 父代理本面

1. 四条 lane 的 gate 独立复跑（L0 四锚点：越界 diff / gate 退出码 / 产物 + 哈希 / 抽样）。
2. 台账收口（新到期/新增项）+ `TASKS/NEXT.md` 指针 + `INDEX.md` §0 一块。
3. 收尾走 `scripts/close-txn.sh --fix --all --commit --push`。

## 4. 不改动声明

- 四条 lane 都**不碰设备**；都**不外发**（不建 MR、不发信、不评论）。
- 不跑内核构建、不动 `out/`、不改 `versions/`；主机负载已 BUSY（用户在跑游戏），任何编译都要 `build-slot take` 且 ≤ `-j8`。
- 父代理独占 `TASKS/NEXT.md` / `INDEX.md` / `.pi/pending/ledger.jsonl` 的写。

## 5. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a | 父代理 | 独立抓一次 salsa API 对照 job id / 首错串 | 一致/不一致 |
| b | 父代理 | 抽查 3 个对象独立复读（`glab api` / `gh api`） | 计数一致 |
| c | 父代理 | `git apply --check` 复跑 + `msg-style-check.py` + `checkpatch` 逐字核对 | 退出码 |
| d | 父代理 | 抽样 5 行台账条目回查 `versions/dt-conformance-ledger.tsv` | 差异数 |

**阴性对照（门必须会红）**：每条 lane 至少一条「故意造坏 ⇒ 红」的对照（见 `gate.sh` 的 X 段）。

## 6. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | — | 骨架生成 | `scripts/round-new.sh` |
| 20:0x | L0 | 不派重编译 lane | `pi-load --brief` = LOAD BUSY、Limbus 在跑 |
| 20:0x | L0 | 不派 D7（droidloom 58 复测） | 上游 `#67` 未解、base 仍只有 `0.1.0-49`；重复已知失败无新信息 |
