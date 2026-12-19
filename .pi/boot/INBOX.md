# 明早（2026-12-20）自动化指令 — y700-elden

> 一次性开机指令（PI_HUB_BOOT=1 首轮注入）；先读同目录 `pointers`，并按 `.pi/AGENT-OPS.md` §0「开工三件事」核实最近 2–3 轮会话进度、本地既有结论、设备与网络现态。

## 今日硬优先级：2026-12-20 aw88461 v2 当日投递（B23 / 原 H45+H46 A）

- 系列 = `patches/upstream/aw88461-v2-20261220/`；族名必须写 `--series aw88461-followup-v2-20261220`（见 `PLAN.md` §2）；最早 12-20、当日独占。
- 流程：`send-rate --check --date 2026-12-20` 现算（族间隔层用真实 now）→ `scripts/send-gate.sh check --series patches/upstream/aw88461-v2-20261220`（或等价 preflight + 收件面/订阅）→ `send-approval --request` → 用户批（或已有放行覆盖；没有明确放行就只 request 并写 `TASKS/HUMAN.md`，不得自行发）→ `SEND.sh --yes` → `rate.py --record` → SENT.md + lore 回读。
- 任一闸红 ⇒ 按 `CALENDAR.tsv` 顺延并报备，零外发；当日写完报告并更新 ledger B23。

## 其余待办（按 TASKS/NEXT.md §4 / TASKS/UPSTREAM.md §7 现况）

- **T141 已修（12-19）**：cpg `--waive K1=<理由>` + preflight `--allow-verbose` 接线；ping-01 v17 已复验 `PREFLIGHT_OK`。12-24 ping-01 当日仍三闸现跑、再 request/approve/send。
- 12-21 elden-dts v13 / 12-22 q6apm / 12-23 ping-08：只做当日窗口前预检，未到日不提前发；明日收工前续写次日 `.pi/boot/INBOX.md` 并把 `~/.config/pi-hub/boot-list.txt` 的 `@at` 推到次日 09:00。
- 未闭合：M8 v8 sashiko triage（B31/B32）、phosh!1563 裁定（T139，owner=user）、Konrad 三点（T140，boot-draft 最早 12-25）、dwc3 v18 host-role 实测（需用户 OTG）。
- 设备现态一律现查；长命令套 `timeout -k`；收工更新 `INDEX.md` §0 核对日期并 `auto_switch off` 带 note。
