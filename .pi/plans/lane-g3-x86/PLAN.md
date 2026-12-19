# PLAN: lane-g3-x86 — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D8`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

Debian sid 期 Steam **曾到**登录界面（2026-10-28，日志级已证；**窗口截图未证实，设备侧物料已清空**）；
Box64+Wine PoC = **Alpine 期**成果，环境已不存在（审计 `archive/20261219-reports-old/g3-claim-audit-20261129.md`）。

## 2. 开放项清单

- **D8-0：环境重建**（先决、唯一当前动作）：manifest + runtime ≈1 GB + 本地 feed + 点亮 DRM 输出。
  源：`TASKS/dim/D8.md` L7 开放项（唯一一条）。
- D8-0 之后才谈 x86 游戏端到端：FEX/box64 层接入 + 图形/音频/性能验收。源：同 L7 同一行后半句。
- 证据纪律（先立后做）：本条一切结论必须有设备侧可复查证据（日志或截图），不得沿用「曾到过」类口径。
  源：`archive/20261219-reports-old/g3-claim-audit-20261129.md`。

## 3. 判据

- D8-0 判据：环境重建后在同一设备窗内可复跑出「Steam 起进程」并留窗证据（`grim` 截图 + 进程/日志），
  而非仅日志级「到过登录界面」。
- 审计口径：`archive/20261219-reports-old/g3-claim-audit-20261129.md`（历史结论的采信等级表；本 lane 的验收证据级别必须 ≥ 该表认可的级别）。
- 端到端判据（D8-0 之后）：一个 Steam 游戏起窗口并可交互（图形/音频/性能三段分别记数）。

## 4. 指针

- 源：`TASKS/dim/D8.md`（L7）；`TASKS/README.md` §3（G3 口径，只读引用）。
- 报告：`archive/20261219-reports-old/g3-steam-20261028.md`、`archive/20261219-reports-old/g3-claim-audit-20261129.md`；历史 x86 PoC = `archive/topics/WIN-X86-POC-2026-10-02.md`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D8 行）。
- 边界：G3 = 拓展非主线，不阻塞 G1–G2。
