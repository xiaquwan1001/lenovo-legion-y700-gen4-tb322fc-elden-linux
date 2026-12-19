# PLAN: lane-host-stability — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D9`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

页缓存 sha 漂移 + Pi 子进程 SIGSEGV 两批证据已上交；O_DIRECT 门在 `odirect-sha.py`。

## 2. 开放项清单

- ① 13 个脚本接 O_DIRECT（同 `D5`④，不重复派）。源：`TASKS/dim/D9.md` L7 开放项①。
- ② Q28 根因仍未解释（**结项 = 运营判断**），T1–T3 动作在案。源：同 L7 开放项②。
- ③ 新证据按规则 12 **只记账不深挖**。源：同 L7 开放项③。
- 边界：本 lane 不新开根因挖掘；`arm-smmu` 已判 HOLD（`TASKS/HUMAN.md` H2，报告 §1 D9 行指针）。源：报告 §1 D9 行依据列。

## 3. 判据

- ① 的判据：13 脚本逐条改为走 `scripts/odirect-sha.py` 门，改后每脚本自检 rc=0（沿用 `D5` 已立口径，不另立）。
- ② 的判据：`archive/20261219-reports-old/q28-DOSSIER.md` §t（现有 dossier 条目），结项口径 = 运营判断，不要求根因解释。
- ③ 的判据：新证据只落账（dossier / `~/hw-stability/`），不做追因实验。
- 主机稳定性纪律：`~/hw-stability/AGENTS.md`（跨仓口径，判定依据以该文件为准）。

## 4. 指针

- 源：`TASKS/dim/D9.md`（L7 开放项①②③）；相关 `TASKS/dim/D5.md`（① 的出处，已收口）。
- 报告：`archive/20261219-reports-old/q28-DOSSIER.md` §t、`~/hw-stability/AGENTS.md`、`reports/disk-cleanup-20261119-validation-impact.md`（历史树删除口径）。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D9 行）。
- 跨仓：`~/hw-stability`（本仓只持指针，登录入该仓执行）。
