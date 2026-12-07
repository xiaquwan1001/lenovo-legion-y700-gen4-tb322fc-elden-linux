# 退役：`.pi/missions/` 子代理任务卡（2026-12-08，仓库重整 B3）

退役原因：7 篇任务卡最后改动 2026-10-14（54 天零更新），且每篇自述「SSOT = `TASKS/` §N 行」——
派工真正使用的是 `subagent({agent, task})` 的 `task` 正文与原生 `mission.objective`（pi-subagents）。
目录名还与 pi-subagents 原生 missions 记录（`~/.pi/agent/missions/`）混淆。

取代者：
- 派工背景 = 派单 `task` 正文 + `.pi/plans/<slug>/PLAN.md`（技能 `subagent-dispatch`）。
- durable 运行记录 = pi-subagents 原生 `mission.create/show/close`（`~/.pi/agent/missions/`）。
- 专题状态 = `TASKS/README.md` 章节行 / `TASKS/next/T##.md`。

恢复方式：`git mv` 需要的那篇回 `.pi/`；只恢复真正要当派工书用的，不要整目录搬回。
