# 第五十五轮（2026-12-08）PLAN —— 回应 Konrad「LLM 啰嗦注释」+ 两处通信/评审口径修

> 触发 = 第五十三轮 lane B（通信 lane）现查两件事：① **Konrad Dybcio 回信点名「Your LLM keeps generating overly chatty comments again and again. Please tune it.」**
> （`elden-dts` delta 线程，lore 已归档 +4618 B）② **`aw88461` v3 已被 Mark Brown 取件进 `broonie/sound for-7.5`**（patchwork `accepted`）
> ③ 两处工具口径缺陷：comm-monitor mail 面按 `Date:` 过滤会漏「窗内投递但 Date 是旧的」状态级事件；bot-review 列表级计数漏 3 条 `[-]`。
> A 只出稿/清单，**零外发**；B 只改工具并带自检。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **Konrad 回信稿 + 「chatty comments」自查清单**：① 按 `upstream-kernel-style` 技能与 `scripts/msg-style-check.py` 口径，写一封**短**回信（承认 + 已做的具体改动 + 不辩解；含 AI 披露一句，因为上一条已披露过就沿用同一口径）；② 自查我们**在飞/备料**的系列（`patches/upstream/*` 与 `elden-dts` delta v10/v12 等）里「解释性注释/commit message 冗长」的具体位置，给出**逐条删改建议**（文件:行 → 建议删/改成一句），按「会被维护者点名」的优先级排序 | L1 worker（`custom.ustc-pool/ustc-glm`） | `out/mail-20261208-r55/konrad-style-reply-draft.md`、`reports/konrad-style-feedback-r55-20261208.md` | `gate.sh --lane a` |
| **B** | **两处口径修**：① `scripts/comm-monitor.py`（或既有入口）的 mail 面窗口判定别只按 `Date:`，补「按投递/seq 现查」的判据，并给阴性对照（造一封 Date 是旧日、本轮才到的信 ⇒ 必须被计入）；② `scripts/bot-review-check.py` 列表级计数把 `[-]` 结论纳入（与 129/126 口径统一），带自检 | L1 worker（`custom.ustc-pool/ustc-glm`） | `scripts/comm-monitor.py`、`scripts/bot-review-check.py`、`reports/comm-monitor-bot-count-fix-r55-20261208.md` | `gate.sh --lane b` |

## 判据

- **A**：① 回信稿 ≤ 900 字符，结构 = 承认 + 具体改动（点出改了哪类注释/几处）+ 一句口径，**不辩论**；② 含 AI 披露（沿用既有「written by me, reviewed by my coding agent (pi)」）；③ 自查清单 ≥6 条，每条带 `文件:行` 与改法，且至少 3 条属于「我们准备再发」的系列；④ 明写未发。
- **B**：① 两处各自的**阴性对照**（旧判据必红、新判据必绿）；② `--selftest` 读数改前/改后照抄；③ 不破坏既有退出码语义（bot-review 的 0/1/2/3）；④ 改完两脚本合跑一次真实调用，读数与改前差异逐条解释。

## 边界

- A 零外发、不改补丁本体（只给建议）；不碰 `versions/` 台账。
- B 只改这两个脚本 + 自己的报告；不改 `TASKS/`。
- 网络命令 `timeout -k`；`gitlab.gnome.org` 若需访问走 CERNET IPv6（PITFALLS #866）。

## 收尾（L0）

`gate.sh --all` rc=0 → `aw88461` 台账改态（我这边做）→ `reports-index`/`docs-health`/`check-doctor` → session → commit。
