# SENT — ATL `ViewGroup.setTransitionGroup` + `WindowInsets.inset` stubs 上游 MR

> 本目录 = 备料 + 投递记录。**本次只投 MR（GitLab），不发邮件。**

## 2026-12-15 投递（用户口径：§7 默认允许、发完报备；ATL 非主线不限频；同仓每轮 ≤1 条）

- **MR**：`!374` open — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374
- **目标**：`android_translation_layer/android_translation_layer`（project id 23475119）→ `master`（`2db81583`）
- **源**：fork `xiaquwan1001/android_translation_layer`（89936235）分支 `fix/compose-missing-stubs`
- **提交**：`a8d32560c9a4acc287431420cbe0349449a28ddb`（subject `api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stubs`，`Closes #130.`）
- **时间**：`2026-12-15T02:04:42.701Z`（UTC；= 10:04 CST）
- **CI**：pipeline `3199700360` = **success**（lint job `18977225314` success；`.gitlab-ci.yml` 的 `lint` 只跑 clang-format dry-run）
- **合并态**：`merge_status=can_be_merged`、`detailed_merge_status=mergeable`、`has_conflicts=false`、`changes_count=2`
- **描述正文**：`MR-DESCRIPTION.md`；回读与本地逐字节一致（`out/atl-upstream-r104-20261215/mr374.json`）
- **改动**：`src/api-impl/android/view/ViewGroup.java`（+2 行 `setTransitionGroup(boolean)`）、
  `src/api-impl/android/view/WindowInsets.java`（+4 行 `inset(int,int,int,int)` 返回 `this`）
- **补丁**：`0001-api-impl-add-ViewGroup-setTransitionGroup-and-WindowInsets-inset-stubs.patch`
  （`git format-patch` 自 fork 分支 `a8d32560`，母本 = 上游 master `2db81583`）

## 发前三件（读数在 `reports/atl-upstream-r104-20261215.md` §2）

1. 贡献要求：ATL 无 `CONTRIBUTING*`、无 `.gitlab/` 模板（树 + 404 已核）；README §Contribute 摘句已读；
   CI = `.gitlab-ci.yml` 的 `lint`（MR 才跑）；最近 20 条上游 commit **0 条 Signed-off-by**（不要求 DCO）。
2. 查重：`state=all` 全量落盘（issues 130 / MRs 373）+ 本地 grep：
   `setTransitionGroup` issues 1（= **#130** 同题，已引用）/ MRs 0；`WindowInsets` issues 1（#130）/ MRs 1（`!348` 无关，diff 已核无此两方法）。
3. AI 披露：commit message 首段 `AI assistance: ...` + MR 描述末行 `Assisted-by: pi coding agent (LLM)`。

## 未被要求 / 未做

- 不发邮件（ATL 走 GitLab MR）。
- 不改 `patches-userland/atl-*` 之外的文件；`out/atl-upstream-r104-20261215/work` 是独立 clone（不在本仓 git 内）。
- `TASKS/next/T109.md` 台账归父会话写（lane 写面禁止 `TASKS/**`）。

## 2026-12-19 r133 维护者评审处理

- Mis012：「overly verbose commit message just for adding two stubs」。已重写 message（只留问题/修法两段 + `Closes #130.`），tree 0 行差异；`a8d32560` → `df703178`；pipeline `3221265018` success。
- 回帖 note `4526598856`；报告 `reports/atl-maintainer-reply-r133-20261219.md`。
