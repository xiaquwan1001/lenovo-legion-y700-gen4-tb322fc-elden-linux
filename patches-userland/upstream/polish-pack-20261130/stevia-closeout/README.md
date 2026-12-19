# stevia!344 收口（父代理起草，**未投递**）

现状（2026-11-30 20:2x API 实测）：MR 仍 `opened`，描述仍 1508 字符 / 19 行，只有一句
`moving this to an issue to confirm placement first`（note `2951730`，12:06:50Z），而 **stevia 仓库最新 issue 就是
`#127`**（我方 2026-11-29 开的同一 bug：「Keypad backspace types "KEY_BACKSPACE" as text when an input method is active」）。

## 建议动作（二选一，都由用户点）

**A（推荐，零新噪声）**：在已存在的 `#127` 里补一句「这个修法该留在 stevia 还是移去别处」的追问，
然后**关闭 !344 并指向 #127**。理由：同一个 bug 已经有 issue，再开一条就是 guidog 说的 noise；
`archive/20261219-reports-old/upstream-open-issues-dedupe-20261130.md` 同一条纪律。

- 追问正文 → 直接用 `#127` 追加（把 `issue-body.md` 后三段拿过去即可，前两段 #127 已有）。
- 关闭评论 → `close-comment.md`（当前版，指向 `#127`）。

**B（不推荐）**：真要单开一条 placement issue，才用 `issue-body.md` + `issue-title.txt`；
但那会与 `#127` 重复，投前必须先读一遍 `#127` 确认不是同题。

## 文件

| 文件 | 用途 | 硬数 |
|---|---|---|
| `close-comment.md` | 关闭 !344 的一条评论（指向 #127） | 2 行 |
| `issue-body.md` | **仅供方案 B**：新 issue 正文 | 18 行 / 898 字符 / 最长 78 |
| `issue-title.txt` | **仅供方案 B**：标题 | 1 行 / 76 字符 |

来源：`polish-pack-20261130/stevia-344-description.md`、MR 344 现有 note（guidog 两次：说 bug 在别处 / entry.py 复现不了）、
`.pi/skills/upstream-pr-etiquette/SKILL.md`（≤1 屏、无 `##` 分节、1 行 `Assisted-by:` trailer）。
