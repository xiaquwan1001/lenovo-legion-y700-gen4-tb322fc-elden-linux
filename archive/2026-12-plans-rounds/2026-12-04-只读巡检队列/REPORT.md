# REPORT: 2026-12-04 只读巡检队列 + timer 出口（Q4）— 验收读数

## 0. 交付件

| 件 | 作用 |
|---|---|
| `scripts/host-queue.sh`（≈400 行） | 队列执行器：节流 / 三态（ok·attention·error）/ 单实例锁 / nice+ionice / 每 job `timeout -k` / digest / `--install-timer` |
| `.pi/host-queue/queue.json` | 3 个 job：`bot-review-all`(60m) / `pending-due`(60m) / `reports-orphan`(720m) |
| `.pi/host-queue/README.md` | schema、边界（不调 LLM/不碰设备/不外发/不写 SSOT）、排障 |
| `~/.config/systemd/user/elden-host-queue.{service,timer}` | 每 15 min 唤醒（节流在脚本内）；由 `--install-timer` 生成，**不入 git** |
| `.pi/AGENT-OPS.md` §5 | 一句指针（机械巡检不靠记性） |

## 1. 验收读数

| # | 判据 | 命令 | 读数 |
|---|---|---|---|
| 1 | 自检 | `bash scripts/host-queue.sh --selftest` | **26/26 PASS** |
| 2 | lane Q 门 | `...gate.sh --lane q` | **rc=0** |
| 3 | lane T 门 | `...gate.sh --lane t` | 见 §3 |
| 4 | 真仓真跑（联网） | `bash scripts/host-queue.sh` | 150 s：`bot-review-all` rc=2（扫描不完整 ⇒ attention）、`pending-due` rc=0、`reports-orphan` rc=0，整轮 rc=0 |
| 5 | timer 在位 | `systemctl --user list-timers elden-host-queue.timer` | `NEXT … LEFT 10min`，ACTIVATES=elden-host-queue.service |
| 6 | 服务真跑一次 | `systemctl --user start elden-host-queue.service` | `Active: inactive (dead) … status=0/SUCCESS`，journal 首行 `[skip] bot-review-all 未到节流窗口（60m）` ⇒ **节流状态跨进程生效** |

## 2. 过程中修掉的两个自身缺陷

| 缺陷 | 症状 | 修法 |
|---|---|---|
| `save_last` 建了 `state.json` 却没写入本次更新 | 节流永不生效（`state.json` 恒为 `{}`），每次 timer 都全量跑 | 先建空对象**再** `jq` 更新后原子 `mv` |
| `detail` 变量跨迭代残留 | `pending-due`（真 rc=0）打印成 `rc=2`（上一 job 的值），三态判读被误导 | 每轮迭代 `local detail=""` 重置 |

> 两条都是「自检先抓到」的：selftest 里「state 记了两次运行」「节流窗口内跳过」先红，才没把假象带进 digest。

## 3. 边界（明确不做）

- **不自动调 pi / 不起 agent 会话**：夜间队列的原始设计（`tablet-night-runner.sh`）要 LLM 才能跑；
  本轮只把**确定性**部分接出出口。判断仍然归 agent。
- **不碰设备**：设备访问一律 `scripts/device-job.sh`（整笔持锁），避免 timer 与 agent 设备窗抢锁。
- **不替代 `close-txn`**：收尾仍是人工触发的事务；`reports-orphan` 在这里是 12h 低频巡检，避免每轮收尾都付 3.3 s。
- **旧件未删**：`.pi/plans/tablet-night-runner.sh`（平板侧）保留 —— 它是「主机不在时用平板跑」的另一条线，
  与本队的区别写在两份头注里，不合并。
