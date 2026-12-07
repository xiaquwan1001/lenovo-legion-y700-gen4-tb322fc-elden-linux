# 并发任务基线+fork 工作流（项目增量，其余交给 pi-subagents 原生）

> 2026-10-05 立；**2026-12-08 仓库重整 B5 收窄**：工作树分配/合并证据/清理改用 pi-subagents 原生能力
> （`worktree: true`、`lane.status`/`lane.recordMerge`、`worktree.cleanup`），本文件只留**项目特有**的三条：
> 提交 trailer、vk 号分配、写者边界。原生口径见 `~/.pi/agent/npm/node_modules/pi-subagents/docs/configuration.md`
> 的 `worktree*` 段与 `lane-management` 动作（**不在此复述**）。
> 行为/授权标准 = `.pi/AGENT-OPS.md`；分层与派发 = `.pi/ORCHESTRATION.md`。

## 1. 写者边界（违反即回退）

1. **单写者**：任何时刻一个文件只有一个写者。领域层 SSOT（`INDEX.md`/`TASKS/`/`DEVICE/`/`RESOURCES/`/`PITFALLS/`）+
   `.githooks` + `versions/` = 父会话专属；子代理只写派单白名单内的路径。
2. **文件归属不重叠**：并发子代理的写路径必须互斥；跨路径需求 ⇒ 回父会话协调（不得私自扩权）。
3. **设备是单一串行资源**：上机/刷写/复现一律 `scripts/device-lock.sh`（或多步事务 `scripts/device-job.sh`，它自己持锁）。
4. **内核改动必走 worktree**：`geekidos-linux` 主 checkout 不允许多 agent 同改（用 `subagent({worktree:true})`；`scripts/lane.sh new` 已于 2026-12-08 退役）。

## 2. 提交信息（`.githooks/commit-msg` 强校验）

lane 分支上的每条提交必须带 trailer：

```
Lane: <lane>            Agent: <role|parent>
Baseline: base/<date>-<sha>            Task: <TASKS 编号>            VK: vk<N>
```

校验：`git log --format='%(trailers:key=Lane,valueonly)'`；工具类绕过 = `LANE_HOOK_SKIP=1` 或消息含 `[skip-lane]`。
`main` 上不校验，历史提交不回填。

## 3. vk 号分配（项目特有，native 无对应）

- **唯一真源 = `versions/vk-registry.tsv`**（入库、父会话提交）；分配 = `scripts/lane.sh alloc`
  （对 registry `flock` 后取 `max(vk)+1` 追加，返回 `vk<N>`）。不得扫 `out/boot-elden-vk*.img` 猜号（并发必撞）。
- lane 自己**不提交** registry（避免分叉）；父在 merge 时一并提交。
- 命名沿用 `vk<N>`；一次性实验变体加后缀（`vk52-ram`、`vk52a`），后缀不进 registry。

## 4. 合并与标签（原生优先）

父会话在 `main` 上合并 lane 后：跑 `scripts/check-doctor.sh`（FAIL=0）→ `git tag merge/<lane>`；
合并证据（双方 SHA / tree 等价 / merge 后检查）记进原生 `lane.recordMerge` 或 `reports/`，不再手写仪式表。
历史 lane 排产与旧「父 merge --no-ff」长流程原文 = `archive/topics/RETIRED-PLANS-2026-10-06.md` §2。
