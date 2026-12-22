# SENT — 01 `libandroid: fail cleanly when no OpenXR runtime is present` → 上游 MR !375

> 本目录 = 备料 + 投递记录。**本次只投 MR（GitLab），不发邮件；本轮只投 01，02 包未动。**
> 投递入口 = 本目录 `SEND.sh --yes`（2026-12-15 r110 lane B 执行，一次成功）；原始日志 = `reports/artifacts/atl-r110-send-20261215/`。

## 投递结果（读回，2026-12-15T08:09:54Z 现查）

| 项 | 值 |
|---|---|
| MR | **`!375`** `opened` — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375 |
| 目标 | `android_translation_layer/android_translation_layer`（project `23475119`）→ `master` |
| 源 | fork `xiaquwan1001/android_translation_layer`（project `89936235`）分支 **`fix/openxr-null-guards`** |
| 提交 | **`10ac6a4342140e9d7e91f3a5e0021378c93577a8`**（单提交，parent = 基线 `2db81583224fa23503ef38ada9dcc25340a5652a`；author `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`，author date `2026-12-15 15:01:40 +0800`，subject = 标题） |
| 创建时间 | MR `created_at` = **`2026-12-15T08:07:02.031Z`**（= 16:07 CST）；push/`git am` 完成于 `2026-12-15T08:06:35Z` 那一发 |
| 标题 | `libandroid: fail cleanly when no OpenXR runtime is present`（与 `MR-DESCRIPTION.md` / 补丁 subject 逐字符相等） |
| 描述正文 | `MR-DESCRIPTION.md` 的 PASTE 块（15 行 / 1193 字符含尾换行）；**回读 1192 字符，与本地去掉尾换行的 1192 字符逐字符相等**（GitLab 存储时去掉尾换行，与 `!374` 同形）；落盘 = `reports/artifacts/atl-r110-send-20261215/mr375-after.json` |
| 改动 | `src/libandroid/native_window.c` 单文件 **+14 行**（`changes_count=1`）；MR `changes[0].diff` 的 hunk 体与 `0001-*.patch` 的 hunk 体**逐行相等**（31 行；GitLab 去掉了 `diff --git`/`index`/`---`/`+++` 头 4 行） |
| 合并态 | `detailed_merge_status=mergeable`、`merge_status=can_be_merged`、`has_conflicts=false`、`blocking_discussions_resolved=true`、`draft=false` |
| CI | pipeline **`3200681163`** = **success**（`source=merge_request_event`，`ref=fix/openxr-null-guards`，`sha=10ac6a43…`，created `08:07:03.786Z`，finished `08:07:17.228Z`）；唯一 job = **`lint` `18983787475` success**（11.6 s，= `.gitlab-ci.yml` 的 clang-format `-Werror --dry-run`）；无失败 job |
| 备注/评论 | MR notes **0**；`#129` 新增 1 条 **系统 note** `4486454130`「mentioned in merge request !375」（= `Closes #129.` 已挂上） |

## 发前三件（读数 = `reports/atl-upstream-send-r110-20261215.md` §1）

1. **贡献要求（投前现查，上游 `master@2db81583`）**：根树**无 `CONTRIBUTING*`、无 `.gitlab/` 目录**（`projects/23475119/repository/tree?ref=2db81583…` 现取：`doc hacks protocol res src tools .gitignore .gitlab-ci.yml LICENSE.txt README.md extern_upcalls.txt meson.build meson.options screenshot*.png`）；`.gitlab-ci.yml` 现取原文——`lint` 作业只在 `$CI_PIPELINE_SOURCE == "merge_request_event"` 跑，脚本 = 下载 clang-format 工件 + `find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +`（本 MR 该 job success）。`doc/CodeStyle.md` / `README.md` §Contribute 摘句见 `MR-DESCRIPTION.md` 投前核查 §1（r109 逐字读，本轮复核树与 CI 文件未变）。
2. **查重（`state=all` 全量落盘后本地 grep，2026-12-15 08:03–08:05 UTC）**：分母 ATL **issues 130（最大 iid 130）+ MRs 374（最大 iid 374）**、bionic **issues 8 + MRs 30**。
   - `xr_lazy_call`：ATL issues **2**（`#129` opened 同题 = `Closes` 目标；`#55` closed 编译报错无关）/ ATL MRs **0**；bionic **0/0**。
   - `openxr_loader`：issues 2（`#129`/`#55`）/ MRs **0**；`XR_ERROR_RUNTIME_UNAVAILABLE`：issues 1（`#129`）/ MRs 0；`bionic_xr`：issues 1（`#129`）/ MRs 0。
   - `openxr`：issues 5（`#129`/`#83`/`#55`/`#15`/`#5`）/ MRs 2（`!81` merged docs、`!3` merged resources）——均无关。
   - `native_window`：issues 2 / MRs 1（`!369` = **我们自己的** vk null-handles MR，不同关注点）。
   - 全量列表里**无** `source_branch=fix/openxr-null-guards` 的 MR ⇒ 无撞车、不另开 issue。
3. **AI 披露**：commit message 正文首段 `AI assistance: drafted with an AI assistant; reviewed, measured and decided by the author.`；MR 描述末行 `Assisted-by: pi coding agent (LLM)`（回读可见）。

## 未被要求 / 未做

- **只投 01**；`02-api-impl-fragment-activity-created/` **未动**（同仓每轮 ≤1 条，`PITFALLS #847`）。
- 不发邮件、不发评论、不改上游 default 分支、未向上游仓推任何分支（只有 fork `xiaquwan1001` 的新分支 `fix/openxr-null-guards`）。
- `TASKS/next/T109.md` 台账、`INDEX.md`、`versions/**` 归父会话写（本 lane 写面禁止）。
- 一项工具行为副产品：`SEND.sh` 把 POST 响应落在本目录 `MR-CREATE.json`（脚本写死路径）。

## 下一轮动作

- 只看维护者回复（有意见先回帖再改分支，走 `review-chain`）；`!375` CI 已绿、`mergeable`。
- `02` 包留待下一轮（`PITFALLS #847` 频率门）；投前照 T109 三件再核一遍在飞 MR/issue 与查重。

## 2026-12-19 r133 维护者评审处理

- Mis012：「again, overly verbose commit message, also commit messages must be fully human-written」。
- 已重写 message（subject + 两段，删 AI trailer），tree 0 行差异；`10ac6a43` → `e3c7efba`；pipeline `3221265735` success。
- 回帖 note `4526599062`；报告 `reports/atl-maintainer-reply-r133-20261219.md`。
