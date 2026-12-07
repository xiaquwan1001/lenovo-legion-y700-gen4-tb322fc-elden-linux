# 退役：平板夜间无人值守 runner（2026-12-08，仓库重整 B2）

退役原因：`tablet-night-runner.sh` 的状态目录 `.pi/night-state` **从未存在** ⇒ 这套队列从未真跑过
（脚本自己的 HEAD 注释亦自述「缺的是出口，不是设计」）；`pi-tablet-night.service`/`tablet-sync.sh`/
`tablet-offline-pkgs.sh` 自 2026-10-30/31 起零使用。

取代者：
- 主机侧只读巡检 + 到期推送 = `scripts/host-queue.sh`（`elden-host-queue.timer`，15 min，零 LLM）。
- 需要设备的串行动作 = `scripts/device-job.sh`（持锁 + journal + `--resume`）。
- 需要 agent 参与的定时任务 = pi-subagents 原生 `schedule.create`（`.pi/subagents/schedules/`）。

恢复方式：`git mv` 本目录件回 `.pi/plans/`（判据：真需要夜间无人值守上机，且 device-job 覆盖不了）。
