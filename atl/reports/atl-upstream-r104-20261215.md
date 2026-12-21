# ATL 上游回流 · 第104轮 lane A（2026-12-15）

> 写面：`patches-userland/atl-upstream-20261215-compose-stubs/**`、`out/atl-upstream-r104-20261215/**`、本文件。
> 投递口径 = `.pi/AGENT-OPS.md` §7「ATL 上游化常设授权」+ 用户本轮「ATL/droidloom 等非主线项目不受对外发送频率限制」；
> 仍守三件前提 + 同仓每轮 ≤1 条。**本轮同仓外发 1 条（MR !374）；`!373` 只读现查、未回帖。**

## 1. 现查 `!373`（MediaCodec queueInputBuffer offset/size）

```
glab api --hostname gitlab.com projects/23475119/merge_requests/373
glab api --hostname gitlab.com "projects/23475119/merge_requests/373/notes?per_page=100&sort=asc"
glab api --hostname gitlab.com "projects/23475119/merge_requests/373/pipelines?per_page=20"
```

- 状态：`opened`、`sha 53bfa02cb6267e98032ee2878ca151e01d3557cc`、`merge_status=can_be_merged`、`detailed_merge_status=mergeable`、`has_conflicts=false`、`updated_at=2026-12-14T14:36:39.024Z`。
- CI：pipeline `3196584350` = **success**（另 `3196573304` success）。
- 评论：**notes = 1 条，全是系统 note**（`4478247900`，自己 rebase 的 `added 9 commits`）；**维护者新评论 0 条** ⇒ 无需回帖/改分支。
- 原始读数：`out/atl-upstream-r104-20261215/{mr373.json,mr373-notes.json,mr373-pipelines.json}`。

## 2. 本轮实投：MR `!374`（`ViewGroup.setTransitionGroup` + `WindowInsets.inset` stubs）

| 项 | 值 |
|---|---|
| MR | **`!374`** — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374 |
| 目标 | `android_translation_layer/android_translation_layer`（23475119）`master`（`2db81583`） |
| 源 | fork `xiaquwan1001/android_translation_layer`（89936235）`fix/compose-missing-stubs` |
| commit | `a8d32560c9a4acc287431420cbe0349449a28ddb`（1 提交，2 文件 +6 行；`Closes #130.`） |
| 时间（UTC） | 创建 `2026-12-15T02:04:42.701Z`，pipeline `3199700360` 于 `02:04:45Z` 起 |
| CI | pipeline **`3199700360` success**（lint job `18977225314` success） |
| 合并态 | `can_be_merged` / `mergeable` / `has_conflicts=false` / `changes_count=2` |
| 回读 | `out/atl-upstream-r104-20261215/mr374.json`；MR `description` 与本地 `patches-userland/atl-upstream-20261215-compose-stubs/MR-DESCRIPTION.md` **逐字节一致**（`desc_ok=True`） |
| 关联 issue | `#130` open（2026-12-13T15:23:59Z，本账号开，**0 条评论**） |

改动内容（对上游 master `2db81583` 直接 diff，**不是**复制 pin 树补丁）：
- `src/api-impl/android/view/ViewGroup.java`：`+ public void setTransitionGroup(boolean transitionGroup) {}`（紧邻既有 `isTransitionGroup()`）；
- `src/api-impl/android/view/WindowInsets.java`：`+ public WindowInsets inset(int left, int top, int right, int bottom) { return this; }`（紧邻 `replaceSystemWindowInsets`，与类内 `consume*()` 返回 `this`、inset getter 恒 0 同形）。

### 2.1 发前三件（逐条读数）

1. **贡献要求（逐字已读）**：
   - 仓树（`projects/23475119/repository/tree?ref=master`，落盘 `out/atl-upstream-r104-20261215/upstream-tree-master.json`）**无 `CONTRIBUTING*`、无 `.gitlab/` 目录**（`.gitlab/issue_templates/default.md` 与 `tree?path=.gitlab` 均 404）；无 MR 模板文件。
   - 摘 `README.md` §Contribute（落盘 `out/atl-upstream-r104-20261215/upstream-README.md:84,86`）：
     > "If you are trying to launch a random app, chances are that we are missing implementations for some stuff that it needs, and we also don't have (sufficiently real looking) stubs for the stuff it says it needs but doesn't really."
     > "The workflow is basically to see where it fails (usually a Class or Method was not found) and to create stubs which sufficiently satisfy the app so that it continues trying to launch."
   - 硬门 = `.gitlab-ci.yml` 的 `lint` 作业（只对 MR 跑，落盘 `upstream-gitlab-ci.yml`）：
     `find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +` ⇒ 本 MR lint job `18977225314` **success**。
   - commit 惯例：最近 20 条上游 commit **0 条 `Signed-off-by`**（不要求 DCO；沿用 !373 形态 = 无 SOB、正文开头 AI 披露）。
2. **查重（`state=all`，含 closed；全量落盘后本地 grep）**：
   - 命令：`python3 out/atl-upstream-r104-20261215/dedup/fetch.py`（`glab api projects/23475119/issues?state=all&per_page=100&page=N` 与 `merge_requests?...`）
   - 分母：**issues 130 条（iid 1..130）+ MRs 373 条（iid 1..373）**，落盘 `out/atl-upstream-r104-20261215/dedup/{issues-all.json,mrs-all.json}`。

     | 仓/面 | 正则 | 命中 | 列表 |
     |---|---|---|---|
     | issues | `setTransitionGroup` | **1** | `#130`(opened) = 同题 issue |
     | issues | `WindowInsets` | **1** | `#130`(opened) |
     | issues | `AndroidComposeView` | 2 | `#130`(opened)、`#51`(closed，无关) |
     | issues | `isTransitionGroup` | **1** | `#130`(opened) |
     | issues | `inset\(` | **1** | `#130`(opened) |
     | MRs | `setTransitionGroup` | **0** | — |
     | MRs | `WindowInsets` | 1 | `!348`(opened) — 已拉 diff（`mr348-changes.json`）核过：只加 `ViewGroup.dispatchApplyWindowInsets`，**不含**本 MR 两方法 |
     | MRs | `AndroidComposeView` / `isTransitionGroup` / `inset\(` | **0** | — |

   - 判词：同题 issue 已有 `#130` ⇒ 不另开 issue；代码面 MR 0 冲突 ⇒ 开 MR 并在首行 `Refs #130` + commit `Closes #130.`。
3. **AI 披露 + 可复现证据**：
   - commit message 首段：`AI assistance: drafted with an AI assistant; reviewed, measured and decided by the author.`；
   - MR 描述末行：`Assisted-by: pi coding agent (LLM)`（回读一致）；
   - 证据按要求给两枚 APK 的 before/after 读数（来自本仓已落盘报告 `reports/atl-gap-r69-20261209.md` / `reports/atl-gap-r74-20261210.md`，pin `b87f0455f`），不写本机路径/机型。

### 2.2 备料与可复现

- 备料目录 `patches-userland/atl-upstream-20261215-compose-stubs/`：`MR-DESCRIPTION.md`、`SENT.md`、`README.md`、
  `0001-api-impl-add-ViewGroup-setTransitionGroup-and-WindowInsets-inset-stubs.patch`。
- 克隆/分支：`out/atl-upstream-r104-20261215/work`（独立 clone，浅克隆 20 条，分支 `fix/compose-missing-stubs` 基于 `2db81583`），
  `git push https://gitlab.com/xiaquwan1001/android_translation_layer.git HEAD:refs/heads/fix/compose-missing-stubs`。
- 判词：MR 合并后 r69/r74 两个补丁可退役；若维护者要求拆两单或改 stub 形状，按 T109 纪律先回帖再改分支。

## 3. 未做 / 交接

- `bionic_translation` / `art_standalone` 本轮无候选（T109 台账里 bionic 只有「不提」行），0 外发。
- **T109 台账不在本 lane 写面**（禁 `TASKS/**`）：请父会话在 `TASKS/next/T109.md` 补记
  ① `!374`（2026-12-15，URL/iid/回读/查重读数见本报告）；
  ② 另发现 `#129`（OpenXR `xr_lazy_call` NULL 跳转）与 `#130`（compose stubs）已于 2026-12-13 由本账号开出（各 0 评论），
  当前 `T109.md` 未记这两条 issue，建议补一行。
- 未回复 `#129`/`#130`（同仓每轮 ≤1 条，本轮额度用在 `!374`）。
