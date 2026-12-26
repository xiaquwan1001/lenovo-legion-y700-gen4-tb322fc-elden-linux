# SENT — 02 `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate` → 上游 MR !376

> 本目录 = 备料 + 投递记录。**本次只投 MR（GitLab），不发邮件、不发评论；本轮只投 02，01 包未动。**
> 投递入口 = 本目录 `SEND.sh --yes --work out/atl-upstream-send-r116-20261216/02-fragment-activity-created`
> （2026-12-16 r116 lane E 执行，一次成功）；原始日志 = `reports/artifacts/atl-r116-send-20261216/`。

## 投递结果（读回，2026-12-16T10:05Z 现查）

| 项 | 值 |
|---|---|
| MR | **`!376`** `opened` — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/376 |
| 目标 | `android_translation_layer/android_translation_layer`（project `23475119`）→ `master` |
| 源 | fork `xiaquwan1001/android_translation_layer`（project `89936235`）分支 **`fix/fragment-activity-created`** |
| 提交 | **`79b5042cebec388d053d578e4adec420e677a00a`**（单提交，parent = 基线 `2db81583224fa23503ef38ada9dcc25340a5652a`；author `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`，author date `2026-12-15 15:02:14 +0800`，committed `2026-12-16 18:03:27 +0800`，subject = 标题） |
| 创建时间 | MR `created_at` = **`2026-12-16T10:03:39.353Z`**（= 18:03 CST） |
| 标题 | `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate`（与 `MR-DESCRIPTION.md` / 补丁 subject 逐字符相等） |
| 描述正文 | `MR-DESCRIPTION.md` 的 PASTE 块（13 行 / 1191 字符含尾换行）；**回读 1190 字符，与本地去掉尾换行的 1190 字符逐字符相等**（sha256 `356403c1a74fc194aa8ab05a918faa01d097d40a48d638e59c96705cb99b8c61` 两边相同；GitLab 存储时去掉尾换行，与 `!374`/`!375` 同形）；落盘 = `reports/artifacts/atl-r116-send-20261216/after/mr376.json` |
| 改动 | 2 文件（`changes_count=2`）：`src/api-impl/android/app/Activity.java` +5、`src/api-impl/android/app/FragmentTransaction.java` −1；MR `changes[]` 的 diff 与 `0001-*.patch` 的 hunk 体一致 |
| 合并态 | `detailed_merge_status=mergeable`、`merge_status=can_be_merged`、`has_conflicts=false`、`draft=false` |
| CI | pipeline **`3206763392`**（fork 侧 `source=merge_request_event`，`ref=fix/fragment-activity-created`，`sha=79b5042c…`，created `10:03:40.603Z`，finished `10:04:11.500Z`，29 s）= **success**；唯一 job = **`lint` `19030501340` success**（29.1 s，= `.gitlab-ci.yml` 的 clang-format `-Werror --dry-run`）；无失败 job |
| 备注/评论 | MR notes **0**；`closes_issues` **[]**（本件无关联 issue，描述里不写 `Closes`） |

## 发前三件（读数 = `reports/atl-upstream-send-r116-20261216.md` §1）

1. **贡献要求（投前现查，上游 `master@2db81583`）**：根树**无 `CONTRIBUTING*`、无 `.gitlab/` 目录**（`repository/tree?ref=2db81583…` 现取 15 项同 r109/r110）；`.gitlab-ci.yml` 现取原文——`lint` 作业只在 `$CI_PIPELINE_SOURCE == "merge_request_event"` 跑，脚本 = 下载 clang-format 工件 + `find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +`（本 MR 该 job success）。`README.md` §Contribute 现取原文：「The workflow is basically to see where it fails (usually a Class or Method was not found) and to create stubs which sufficiently satisfy the app so that it continues trying to launch.」；`doc/CodeStyle.md` 现取原文：「clang-format is set to respect existing line wrapping decisions…」。
2. **查重（`state=all` 全量落盘后本地 grep，2026-12-16 10:01 UTC）**：分母 ATL **issues 130（1..130 无缺号）+ MRs 375（1..375 无缺号，含本账号在飞 `!368/!369/!373/!374/!375`）**、bionic **issues 8 + MRs 30**。
   - `FragmentTransaction`：ATL issues **0** / MRs **0**；bionic **0/0**。
   - `onActivityCreated`：ATL issues **0** / MRs **0**；bionic **0/0**。
   - `onPostCreate`：ATL issues 2（`#82`/`#93` closed）/ MRs 1（`!292` merged）—— 均 `View.canResolveLayoutDirection`，无关。
   - `LifecycleRegistry` / `Restarter`：ATL **0/0**；`androidx.lifecycle`：issues 2（`#84`/`#89` opened，无关）/ MRs 1（`!348` opened，WebView/Compose/lifecycle 综合件，非本机制）。
   - 源分支名 `fix/fragment-activity-created`：MRs 0；fork 侧无同名分支（投前 `git ls-remote` 查无）⇒ 无撞车、不另开 issue。
3. **AI 披露**：commit message 正文首段 `AI assistance: drafted with an AI assistant; reviewed, measured and decided by the author.`；MR 描述末行 `Assisted-by: pi coding agent (LLM)`（回读可见）。

## 投前门（本轮复跑）

| 门 | 结果 | 日志 |
|---|---|---|
| 上游 `master` 现查（API + `git ls-remote`） | 仍 `2db81583224fa23503ef38ada9dcc25340a5652a`（committed 2026-12-12T14:56:45Z） | `preflight/master-branch.json` |
| 干净树 `2db81583` 上 `git apply --check -v` | rc=0（2 文件） | `reports/atl-upstream-send-r116-20261216.md` §1 |
| `SEND.sh` dry-run | rc=0（13 行 / 1191 字符） | `reports/artifacts/atl-r116-send-20261216/03-send-dryrun.log` |
| 凭据 | `glab api` `user` = `xiaquwan1001`（id 43246011）；fork `89936235` `import_status=finished` | `preflight/user.json`、`preflight/fork.json` |

## 未被要求 / 未做

- **只投 02**；`01-libandroid-openxr-null-guards/` **未动**（同仓每轮 ≤1 条，`PITFALLS #847`）。
- 不发邮件、不发评论、不改上游 default 分支、未向上游仓推任何分支（只有 fork `xiaquwan1001` 的新分支 `fix/fragment-activity-created`）。
- `TASKS/next/T109.md` 台账、`INDEX.md`、`versions/**` 归父会话写（本 lane 写面禁止）。
- 一项工具行为副产品：`SEND.sh` 把 POST 响应落在本目录 `MR-CREATE.json`（脚本写死路径，同 01 的 r110 行为）。

## 下一轮动作

- 只看维护者回复（有意见先回帖再改分支，走 `review-chain`）；`!376` CI 已绿、`mergeable`。
- 本草案包 01/02 两件均已投递在飞（`!375`/`!376`）；下一轮照 T109 纪律先现查在飞件回复。

## 2026-12-19 r133 维护者评审处理

- 无维护者点名，但按同批判词主动重写 message（删 AI trailer/长论证，证据留 MR 描述），tree 0 行差异；`79b5042c` → `184d2a7a`；pipeline `3221266269` success。
- 报告 `reports/atl-maintainer-reply-r133-20261219.md`。
