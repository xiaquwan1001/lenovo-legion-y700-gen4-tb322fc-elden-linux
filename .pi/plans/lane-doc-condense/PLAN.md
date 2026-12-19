# PLAN: lane-doc-condense — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D6`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。
> 注意：本 lane 执行时**会修改** `TASKS/GAPS.md` / `TASKS/UPSTREAM.md` 正文；那是未来的执行动作，不在本次迁移轮发生。

## 1. 现状一句话

PITFALLS 降噪一轮完成（7 文件 +16 行、编号零改动）；本仓 `docs-health --brief` 零 finding；
**唯一剩余 = ③ §5 Q 表与 §7 增量块继续下沉**（体积收益按 `du` 现算）。

## 2. 开放项清单

- ③ §5（`TASKS/GAPS.md` Q 表）与 §7（`TASKS/UPSTREAM.md` 增量块）继续下沉。源：`TASKS/dim/D6.md` L7 开放项③。
- ③ 的**判据继承**（可直接执行、不需再裁决）：11-27 判据 = 「M/Q 表行内的 ★ 块是当前状态，不搬；口径/判据/指针型头注不搬」；
  11-28 父代理已按该判据复核 ⇒ 剩余可搬块 = 0，后续增量照该判据滚动执行。源：`TASKS/dim/D6.md`「2026-11-27 增量」节残留段。
- 滚动面（每轮增量）：新增 ★ 过程叙事块按同一判据搬至 `TASKS/sessions/`，原位只留一行指针。源：同节末句。
- 已完成的相邻两刀仅作口径参照，不重做：`out/` 硬链接去重（−1 317 MiB，`reports/repo-slim-r28-20261206.md`）、
  `reports/artifacts` zstd（−572.0 MiB，`reports/repo-slim2-r29-20261206.md`）。源：`TASKS/dim/D6.md` ★2026-12-06 两节。
- 本 lane 不含：PITFALLS DEMOTE（① 已裁决不做）、`docs-health` 清零（② 本仓已零 finding）。源：同 L7 开放项①/②。

## 3. 判据

- 体积：下沉前后 `du -b` / `wc -c` 现算（不写死数字），收益必须正且可复核。
- 结构不破：`bash ~/.pi/agent/bin/docs-health --brief` → 本仓 0 finding；`scripts/doctor/` 相关门（`check-doc-assets`）PASS。
- 块的定性判据：`grep -n '★2026-11' TASKS/GAPS.md TASKS/UPSTREAM.md` 逐行定性（表行内 ★ / 头注 ★ 一律不搬）。
- 上游范式硬门：`TASKS/UPSTREAM.md` 必须保留章节标题 `## 7. 上游化任务…`（机器门不破，见 `.pi/plans/2026-12-08-上游化范式迁移.md` §1）。

## 4. 指针

- 源：`TASKS/dim/D6.md`（L7 开放项③ + 「2026-11-27 增量」节 + ★2026-11-30 / 12-06 两节）；`PITFALLS/README.md`。
- 报告：`archive/20261219-reports-old/pitfalls-condense-20261122.md` §4/§5、`archive/20261219-reports-old/tasks-next-sink-20261127.md`、`archive/20261219-reports-old/doc-health-list-20261130.md`、
  `reports/repo-slim-r28-20261206.md`、`reports/repo-slim2-r29-20261206.md`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D6 行）。
