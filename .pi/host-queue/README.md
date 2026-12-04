# .pi/host-queue/ — 主机侧只读巡检队列

> 执行器：`scripts/host-queue.sh`（`--list` / `--dry-run` / `--json` / `--selftest` / `--install-timer`）。
> 出口：`systemd --user` timer `elden-host-queue.timer`（每 15 min 唤醒；真正的节流在 spec 的 `every_minutes`）。
> 产物：`out/host-queue/<ts>/{digest.md,<job>.log,summary.json}` + `out/host-queue/latest.md`（一屏）。

## 边界（为什么只做确定性项）

- **不调 LLM、不写 SSOT、不外发、不碰设备**：本队列只跑「有机器判据」的只读件。
  「该派通信轮了 / 该上机了 / 这封信怎么回」仍归 agent —— 但 digest 会把待办推到眼前，不再靠记性。
- **不替代 `close-txn`**：收尾仍是人工触发的一次事务；本队列是低频巡检（12h 档的 reports-orphan 就是为此）。
- **不碰设备**：设备访问一律走 `scripts/device-job.sh`（整笔持锁），避免 timer 与 agent 设备窗抢锁。

## spec schema

| 键 | 必填 | 说明 |
|---|---|---|
| `id` | ✅ | 唯一；也是日志文件名 |
| `argv` | ✅ | 非空数组（不拼字符串） |
| `box` | — | 单 job 硬截止（秒，默认 600，套 `timeout -k 10`） |
| `every_minutes` | — | 节流窗口（默认 0 = 每次都跑）；状态在 `out/host-queue/state.json` |
| `ok_rc` | — | 视为通过（默认 `[0]`） |
| `attention_rc` | — | **不算失败**但计入 digest 的 ATTENTION 段 |

退出码：`0` = 全部按预期（可含 ATTENTION）；`1` = 有 job 出现非预期 rc 或超时；`2` = 用法/spec 错。

## 排障

- `scripts/host-queue.sh --timer-status` → unit 在位性 + 最近一次 digest 前几行。
- `systemctl --user status elden-host-queue.service` / `journalctl --user -u elden-host-queue.service -n 40`。
- 单实例锁：`out/host-queue/.lock`（重叠触发时后到者打印「已有一轮在跑」并 rc=0）。
