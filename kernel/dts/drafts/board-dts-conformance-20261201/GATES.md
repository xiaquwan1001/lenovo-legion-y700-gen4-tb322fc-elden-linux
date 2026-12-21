# GATES.md — 发送前机械门（占位）

> 本系列为 **draft only**，未跑完下列门之前禁止投递。
> 口径 = `patches/upstream/README.md` §1（checkpatch 必须在空目录跑）。

| 门 | 状态 | 备注 |
|---|---|---|
| checkpatch --strict（空目录，3 枚） | ☐ 未跑 | 期望 0E/0W/0C |
| dt-doc-validate（3 个改动的 yaml） | ☐ 未跑 | 期望 rc=0 |
| dtbs_check 前后对比（run C 45 → 41） | ☐ 未跑 | 按 `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §6 C4 复跑 |
| 干净应用门（v7.3.6 worktree `git apply --check`） | ☑ rc=0（3/3，2026-12-01） | 本目录验收证据 |
| get_maintainer.pl | ☐ 未跑 | pcie→Bjorn/Manivannan；leds→Lee Jones；sound→Bjorn |
| 投递批准 | ☐ 未批准 | 用户 2026-10-13 投递冻结，逐次批准 |
