# #775 上游 GNOME GitLab 仓 CI 强制 `Signed-off-by`（`ci-fairy check-commits --signed-off-by`）：漏了必红，且不影响 `mergeable`

- **日期**：2026-11-29（stevia MR `!344` 首投，用户转来 "Failed pipeline" 通知后定位）
- **现场**：MR https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344 首版提交 `2620a215`
  只有补丁正文 + `Closes:`，**没有 `Signed-off-by:`**；API 报 `detailed_merge_status=mergeable`、
  `build`/`test+docs` 8 个 job 全 success，只有 `style-checks / sanity` 红。
- **判据（现查命令）**：
  - `glab api "projects/<enc>/pipelines/<id>/jobs"` → 只有 `sanity` = `failed`（其余 success）
  - `glab api "projects/<enc>/jobs/<job>/trace"` → `$ ci-fairy check-commits --signed-off-by --junit-xml=…`
    然后 `ERROR: Commit message check failed … 1. Missing "Signed-off-by: author information"`
  - 注意 `mergeable`/`merge_status` 与 CI 红**互不影响** ⇒ 不能用「可合并」当提交合规证据。
- **成因（我方门禁缺口）**：`patches-userland/*/SENT.md` 的「三件前提」只查 AI 披露/可复现证据/逐条回应，
  **没有查 DCO trailer**；而且 `Assisted-by:` 不等于 `Signed-off-by:`（DCO 责任在人）。
- **修法**：`git commit --amend` 补 `Signed-off-by: <作者真名> <作者邮箱>`（必须与 author 一致，
  见同仓 `ci-fairy` 输出里的 `author: …` 行），`git push --force-with-lease` 触发重跑；
  同轮把 `Assisted-by: pi coding agent (LLM)` 一并补上（GNOME 规约要求 commit 与 MR 描述都带披露）。
- **顺带一条设计教训（同 MR 第一版）**：`pos_input_method_delete_surrounding_text()` 的长度**以字节计**
  （`text-input-unstable-v3.xml`）⇒ 直接 `(1, 0)` 只能删 ASCII 一字节，CJK 会删半个字符。
  正确形状 = 走**共用的提交路径**（`pos_input_surface_submit_symbol()` → 真 `KEY_BACKSPACE` 键事件），
  顺带还能继承长按整词删除。见 `patches-userland/stevia-keypad-backspace-20261129/0001-*.patch`（v2）。
- **取证件**：`patches-userland/stevia-keypad-backspace-20261129/SENT.md`、`archive/20261219-reports-old/stevia-keypad-upstream-20261129.md`。
- **可复用口径**：以后任何上游 MR/PR 的出口门加一条 —— `git log -1 --format=%B | grep -q '^Signed-off-by: '`，
  缺了就**不算 SENT-ready**（GitLab 用 ci-fairy，GitHub 侧用 DCO bot，同理）。
