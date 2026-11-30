# 上游评审回复归档（四分类）

> **投前硬门（政策级，2026-11-30）**：`Assisted-by: pi coding agent (LLM)` 必须出现在 **commit 尾 + MR 描述末**；
> 人工须能完全解释每处改动；**禁 AI 生成媒体**（图/视频/音频）。政策原文 = `phosh#1353` →
> `codeberg.org/Phosh/phosh-dev-site/pulls/15`；逐字要点 = `reports/upstream-issues-mining-20261130.md` §0。
>
> 用途：把每次维护者的纠正变成下次投前的自查项（技能 `.pi/skills/upstream-pr-etiquette/SKILL.md` §5）。
> 四分类：`归属` / `复用` / `过长` / `缺证据`（另设 `流程` 记 DCO/commit message 类）。
> 追加规则：每次回帖后 1 行；原话只截关键句（逐字，不改写）；指向证据文件。

| 日期 | MR/issue | 类别 | 维护者原话（截取） | 我们改了什么 |
|---|---|---|---|---|
| 2026-10-18 | `phoc!820` | 过长 + 流程 | 「please make this **less verbose (is it AI created?)** … **continue without AI** … don't want to talk to AI」 | 维护者代改：删 AI boilerplate、加测试、重写 commit message（MR 已 merged） |
| 2026-11-14 | `phosh!2005` | 过长 | 「Can we continue **without AI** from here as this is **far too verbose**」 | 11-24 rework 到 883 字符；仍为同仓常态 4.7×（待收敛，草案 `rewrites/phosh-2005.md`） |
| 2026-11-28 | `phoc!829` | 归属 | 「there is **no concept of "back" in Linux**. You need to establish that on a **Wayland protocol level/toolkits first**」 | MR 转 Draft，描述压到 1315；另发 wayland-devel（`out/mail-20261128/navigation-intent-01.txt`） |
| 2026-11-29 | `stevia!344` | 归属 | 「the bug is elsewhere though … the question is **how do you get into this situation**?」 | 补复现路径（`pos-keypad.c:117`），仍未说服维护者；待按 p-m-s 路线重估 |
| 2026-11-30 | `phosh!2013` | 归属 + 过长 + 人工 | 「**niche feature for distros** … could be in **p-m-s** in an apps panel … **put a human in the loop** and **cut down on the noise** … **asking *first***」 | MR closed；功能按 p-m-s 重估（`patches-userland/phosh-appmenu-20261130/pms-placement.md`）；流程整改 = T79 |

## 统计口径
- 全量证据与频次：`reports/upstream-context-mining-20261130.md`
- 分类脚本：`scripts/upstream-context-mining.py`（`--self-notes <iid>` 可回放单 MR 全部维护者原话）
