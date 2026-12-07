# 第五十二轮（2026-12-08）PLAN —— 两份「待放行」稿件：H20（phosh#1165 回帖）+ droidloom#100 评估

> 上一轮把 `H9` 催问稿备好了（未发），本轮把另一个已登记的人门 `H20` 也备成稿，
> 顺手把 r51 lane b 点出的 `droidloom#100`（mainline adreno GPU 驱动）读清、给「要不要跟一句」的判词。
> **两 lane 都只出稿/只评估，零外发**（放行由人做）。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **H20 回帖稿**：读 `phosh#1165`（含 guidog note `2959358` 两问）与 `!2018` 全文 + 我方既有回复历史，按技能 `upstream-pr-etiquette` + `upstream-kernel-style` 的口径起草回帖：① 正面回答「为什么要在 `orientation-lock` 开的状态下 claim 传感器」（给 `!2018` 代码/行为证据，不许含糊）② LLM 协作口径（沿用已翻转的「written by me, reviewed by my coding agent (pi)」）③ 长度硬线与不辩论原则 | L1 worker（`custom.ustc-pool/ustc-glm`） | `out/gitlab-20261208-r52/comment-1165-draft{,.body}.md`、`reports/h20-phosh-1165-draft-r52-20261208.md` | `gate.sh --lane a` |
| **B** | **droidloom#100 评估**：读该 issue（mainline adreno GPU 驱动识别）全文与评论，判「对我们有无影响 / 要不要跟进 / 跟一句说什么」；若要跟，出稿不实发。结论必须区分「我们的 a830（chip id `0x44050001`）现状」与 issue 讨论面 | L1 researcher（`custom.ustc-pool/ustc-dsf`） | `reports/droidloom-100-assess-r52-20261208.md`、`out/gitlab-20261208-r52/droidloom-100-draft.md`（若需） | `gate.sh --lane b` |

## 判据

- **A**：① 稿子有「两问逐条回应」结构，且**第一问**给出可核证据（`!2018` 的文件:行或行为读数，不是立场句）；② 含 AI 辅助披露一句；③ 报告给「长度/口径自检」读数（字符数 + 技能里的硬线是否满足）；④ 明写「未发、待放行」；⑤ 引用的每个外部对象（note id / MR 版本 / 文件行）都能在报告里指回出处。
- **B**：① 报告给 issue 的 state/评论数与最新人类评论首句；② 明确「对我方 a830 的影响 = 有/无/未知」并给判据；③ 若建议跟进，稿子在盘且 ≤ 技能长度硬线；④ 明写「未发」。

## 边界

- 零外发、零设备、零仓外写（除 `out/gitlab-20261208-r52/`）。
- 不碰 `TASKS/`（L0 收口统一写）；不碰上一轮已备的 H9 稿。
- 所有网络命令 `timeout -k`，走默认代理；GitLab/GitHub 只读。

## 收尾（L0）

`gate.sh --all` rc=0 → 把两份稿登记进 `TASKS/HUMAN.md`（H20 行补稿路径；#100 视判词决定是否新增行）→ `reports-index` → `docs-health` → `check-doctor` → session → commit。
