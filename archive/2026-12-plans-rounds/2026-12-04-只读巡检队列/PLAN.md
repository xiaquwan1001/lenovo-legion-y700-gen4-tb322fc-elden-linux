# PLAN: 2026-12-04 只读巡检队列 + timer 出口（Q4）

来源：瓶颈分析 Q4。动机（数字）：`.pi/plans/tablet-night-runner.sh`（2026-10-30）设计了 6 个任务、
写白名单、retry、断电续作，但 **`.pi/night-state` 不存在 ⇒ 从未真跑**（缺的是出口不是设计）；
同时机器人评审全扫 / 待批台账到期 / reports 孤儿都是真机检项，却靠 L0 每轮想起（12-04 一天 6 轮）。

## 0. 现状读数

| 项 | 读数 | 命令 |
|---|---|---|
| 宿主 user timer 已有 | ≥12 个（含 `docs-health.timer` 每日 09:00） | `systemctl --user list-timers --all` |
| 夜间队列状态目录 | `.pi/night-state` **不存在** | `ls .pi/night-state` |
| 可直接排队的机检件 | `bot-review-check.py`、`pending-queue.py`、`reports-orphan-check.py` | 各自头注 |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **Q**（runner） | parent | `scripts/host-queue.sh`、`.pi/host-queue/{queue.json,README.md}` | `bash .pi/plans/2026-12-04-只读巡检队列/gate.sh --lane q` | — | 无 |
| **T**（timer 出口 + 接线） | parent | `~/.config/systemd/user/elden-host-queue.{service,timer}`（经脚本安装，不入 git）、`.pi/AGENT-OPS.md` §5、`scripts/README.md`（重生成） | `...gate.sh --lane t` | Q | 无 |

## 2. 不改动声明

- **不调 LLM**：队列只跑确定性脚本；「该派通信轮 / 该上机 / 这信怎么回」仍归 agent。
- **不碰设备**：grep `ssh|192.168.7.1|fastboot` 必须为 0（设备走 `device-job.sh`，避免 timer 与 agent 抢锁）。
- **不外发**：grep `curl|wget|sendmail|git push` 必须为 0（联网只发生在被调用的 python 里，且只读）。
- **不写 SSOT**：digest 与日志只落 `out/host-queue/`（gitignored）。

## 3. 判据（runner 契约）

| 面 | 判据 |
|---|---|
| 节流 | 每 job `every_minutes`，状态 `out/host-queue/state.json`；`--force` 忽略；未到期打印 `[skip]` |
| 三态 | `ok_rc` 通过 / `attention_rc` 计入 digest ATTENTION（不算失败）/ 其余 rc（含 124）⇒ 整轮 rc=1 |
| 单实例 | `flock -n out/host-queue/.lock`；重叠触发时后到者 rc=0 并打印「已有一轮在跑」 |
| 低优先级 | `nice -n 19 ionice -c3` + 每 job `timeout -k 10 <box>` |
| 出口 | `--install-timer` 写 unit + `daemon-reload` + `enable --now`；`--timer-status` 显示在位性与最近 digest |
| 退出码 | 0 按预期 / 1 非预期 rc 或超时 / 2 用法或 spec 错 |

## 4. 复核安排

| 产出 | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| Q | 父代理 | `--selftest`（26 断言）+ gate X（非预期 rc ⇒ 1） | 26/26 + rc |
| Q | 父代理 | 真仓真跑一次（联网，150 s） | digest 内容 + 各 job rc |
| T | 父代理 | `systemctl --user start` 一次，验 `status=0/SUCCESS` 且节流生效 | 单元状态 + journal 首行 |

**阴性对照**：坏 spec ×6 ⇒ rc=2；非预期 rc ⇒ rc=1 且 digest 有「需要修」段；超时 ⇒ rc=1 且文案含「超时」；
持锁时第二轮 ⇒ rc=0 且打印跳过；`--dry-run` ⇒ 不执行、不写 digest。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | Q | 只做确定性项，不自动调 pi | 自动 pi 会话 = 长尾成本与不可控；机械件先自动化，判断仍归 agent |
| 2026-12-04 | Q | `attention_rc` 不判失败 | bot-review 的 rc=1/2/3 都是「要人看」，不是「工具坏了」；判失败会让 systemd 天天红 |
| 2026-12-04 | T | timer 每 15 min，节流在脚本内 | 单一 timer 管多种节奏，避免 N 个 timer 各自漂移 |
