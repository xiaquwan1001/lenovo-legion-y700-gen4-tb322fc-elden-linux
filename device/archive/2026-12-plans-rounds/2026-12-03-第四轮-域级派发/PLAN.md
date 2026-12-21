# PLAN: 2026-12-03 第四轮（夜轮）域级派发 — 主机侧 5 lane

需求原文：`规划任务，派发。主会话只做调度，验收和实施由域级子代理决定`
L0 = 父会话（只写本文件 + `gate.sh` + 裁定记录 + 派单）；L1 = 域级子代理（自定实施细节与自验，产出落 `reports/`）。

## 0. 开工实测（L0，21:3x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 设备 | 在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`；adb 侧两串号均非本机（禁写） | `scripts/device-ctl who` |
| 工作区 | clean，HEAD `3fd9a6c521` | `git status --porcelain` |
| 门 | `check-doctor --fast` = **FAIL=0 WARN=3（存量）**，墙钟 2.9 s | `bash scripts/check-doctor.sh --fast` |
| 本轮设备面 | **不做**（夜间无人看屏；`fastboot boot` 类需人眼判据的一律留白天窗） | — |

## 1. 目标与验收

- 目标一句话：五条互不冲突的域级 lane 并行推进（上游化可发性 / 通信只读 / 机器人评审 / droidloom 上游缺陷 / cell 出网件落门），产出全落 `reports/`，**零外发、零设备写**。
- 全局 gate：`bash .pi/plans/2026-12-03-第四轮-域级派发/gate.sh`（rc=0 才算过）
- 不改动声明（本批**禁止**碰）：
  - `patches/upstream/**/*.patch` 内容（只允许只读 `git apply --check` / `grep`）
  - `patches-userland/**`、`TASKS/UPSTREAM.md`、`TASKS/G1.md`、`TASKS/G2.md`（状态行改动归 L0 裁定后下一轮）
  - 设备：无 `ssh` 写操作、无 `adb`、无 `fastboot`（只读 `scripts/device-ctl who` 也不必要）
  - 外发面：无 `git send-email` / `git push` / `glab`/`gh` 写 API / `curl -X POST`（只读 GET 允许）

## 2. lane 表

| lane | 角色 | 域 | 文件边界（只许写这些） | gate 命令 | 依赖 |
|---|---|---|---|---|---|
| **A** | researcher | D2 上游化：在飞 9 件对当前基线的**可发性/漂移**现查 + 12-09 批次备料 | `archive/20261219-reports-old/upstream-ready-check-20261203.md` | `bash .pi/plans/2026-12-03-第四轮-域级派发/gate.sh --lane a` | — |
| **B** | researcher | D10 通信只读巡检（f 轮），窗口 = e 轮结束至今 | `reports/d10-monitor-20261203-f.md`、`TASKS/dim/D10.md` | `…/gate.sh --lane b` | — |
| **C** | reviewer | 机器人评审全扫 d 轮（sashiko/lkp/syzbot）+ key 迁移债收敛 | `reports/bot-review-sweep-20261203-d.md` | `…/gate.sh --lane c` | — |
| **D** | worker | D24 droidloom：上游 issue 内容级聚类 + forks 现查 + 三态建议（只草拟不清发） | `archive/20261219-reports-old/droidloom-issue48-20261203.md` | `…/gate.sh --lane d` | — |
| **E** | worker | D4/G2：`droidloom-cell-net.sh` + unit 纳入部署门（`--check` 节），不动设备 | `scripts/deploy-desktop-shell.sh`（仅追加新节）、`archive/20261219-reports-old/cell-net-deploy-gate-20261203.md` | `…/gate.sh --lane e` | — |

并发上限：5 条（主机侧，全部只读/单文件写，无资源槽冲突；无编译任务 ⇒ 不需要 build-slot）。

## 3. 复核安排（全局规则 7：复核不压 L0）

| 产出 lane | 复核者 | 复核方式 | 必须回报 |
|---|---|---|---|
| A | L0 派 **reviewer** 子代理（下一轮，非产出方） | 同 gate 独立重跑 | gate rc + 抽样 5 条改命令复跑结果 |
| B/C/D/E | 同上（1 条 reviewer 汇总 lane） | 同 gate + `git status` 越界检查 | rc + 报告哈希 + 越界件清单 |

L0 只核 4 个廉价锚点：越界 diff（`git status --porcelain`）/ gate 退出码 / 产物路径 + sha256 / 抽样一行数字指回命令。

## 4. 每个 lane 的必含内容（L1 自己决定实现，但缺口径就退回）

- **A**：≥6 条「现查读数」，每条 = 命令 + 原始输出片段 + 判定（可发 / 等回信 / 需 rebase / 作废）。至少覆盖：A2 v3、P3 gamma LUT、`qcom_q6v5_pas` DTB fw、M4-c camss v2、M3-DTS v10（`qcom.yaml grep -c elden`）、M11 pstore；12-09 到期的动作列成一张表（发给谁 / 挂哪封 / 需不需要新门禁）。
- **B**：窗口起止 UTC、每对象「与上轮相比增量」、人类来信逐封定性、需我方动作逐条（外发类标「需批」）、**明确写「本轮零外发」**。
- **C**：`--self-test` rc、全扫 rc（1/3/2 各代表什么写清）、[High] 逐条判真伪并给文件:行号，key 迁移债（51/56）收敛结果。
- **D**：上游 open issue 数量/内容级聚类表、forks 数字（总数/近 3 月活跃/改动摘要）、三态建议（继续投 / 只当实验 / 停）+ 理由锚点，**零外发**。
- **E**：部署门新节的 `--check` 输出（MISS=0 或逐条 MISS）、回退路径、`bash scripts/deploy-desktop-shell.sh --check` 现有行为不回归的证据。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据（锚点） |
|---|---|---|---|
| 21:3x | — | 本批派发（5 lane） | 门 FAIL=0；5 条文件边界两两不相交；零外发零设备写 |
| | 22:2x | A–E 全批 | **复核通过（非产出方 reviewer）**：gate rc=0；5 lane 抽样全部复现；外发对账零出入；P0/P1 = 0，P2×2 | `archive/20261219-reports-old/round4-verification-20261203.md`（sha256 `29108e54…37d9`） |
| 22:1x | A2 口径 | 收敛为「12-09 发第二封 ping、不重投不 rebase」 | `TASKS/UPSTREAM.md` M2 行；A §4 第 7 条 |
| 22:0x | 外发 3 件 | stevia `!348` 假证据已修（`1605171`）；droid-juicer 合流 `!46`（`b8795b9`+note）；G-E3 不发厂商函 | `archive/20261219-reports-old/outbound-review-20261203.md`、`archive/20261219-reports-old/droid-juicer-g-e3-decisions-20261203.md` |
