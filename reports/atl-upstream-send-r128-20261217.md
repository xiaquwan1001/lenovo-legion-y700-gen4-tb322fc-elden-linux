# ATL 上游化 r128：实投 MR `!377`（剪贴板读路径）

- 时间：2026-12-17 12:20–12:25 UTC
- 纪律：`TASKS/next/T109.md`（ATL 常设授权；同一仓每轮 ≤1 条）
- 件：`patches-userland/atl-clipboard-20261215/`（补丁 + 探针，来自 r109）
- 投递记录：`patches-userland/atl-upstream-20261217-clipboard-read-path/SENT.md`
- 原始日志/JSON：`out/atl-upstream-send-r128-20261217/`（`preflight/`、`after/`、`mr-description.md`、clone `01-clipboard-read-path/`）
- 结论：**PASS** — 实投成功，MR **`!377`**（opened / mergeable / pipeline success），零越界。

## 1 投前只读现查

| 项 | 读数 |
|---|---|
| 上游 master | `2db81583224fa23503ef38ada9dcc25340a5652a`（`git ls-remote` 现查，未漂移） |
| fork | `89936235` `xiaquwan1001/android_translation_layer` `import_status=finished` |
| 查重（`state=all&search=clipboard`） | ATL MRs **1**：`!220`（merged，Toasts/sharing API，非剪贴板读路径）；issues **0** |
| 贡献要求 | 无 `CONTRIBUTING*` / 无 `.gitlab/` 模板；CI 硬门 = `.gitlab-ci.yml` `lint`（`clang-format -Werror --dry-run` on `src/`）；commit 无 SOB 惯例（r109/r116 复核） |

## 2 投前门

| 门 | 读数 |
|---|---|
| 补丁对 master `2db81583` 可打 | `git apply` 5 文件 rc=0（tree 副本 `out/atl-upstream-send-r128-20261217/01-clipboard-read-path/`） |
| clang-format | CI 同版本 `22.1.0-rc3`（`/tmp/clangfmt-r128/build/bin/clang-format`）：改后 5 文件 `-Werror --dry-run` rc=0；全仓 `src/` rc=0 |
| 提交 | `622c951c ClipboardManager: implement clipboard read path`（单提交，message 含三臂实测读数） |
| 描述硬线 | 1090 字符 / 12 行（≤1200 / ≤30），含 AI 披露 + 可复现证据 |

## 3 实投

`git push https://gitlab.com/xiaquwan1001/android_translation_layer.git HEAD:refs/heads/fix/clipboard-read-path` → `[new branch]`；
`glab api -X POST projects/89936235/merge_requests`（`target_project_id=23475119`）→ MR **377**。

## 4 投后回读

| 项 | 回读值 |
|---|---|
| iid / URL | **377** — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/377 |
| state / draft | `opened` / `false` |
| created_at | `2026-12-17T12:24:24.260Z` |
| sha | `622c951c2920c8b37af8d0558a77930124cf2652`（单提交，parent `2db81583…`） |
| base / 改动 | `diff_refs.base_sha=2db81583…`；`changes_count=5`（ClipData.java +20/−7、ClipDescription.java +10/−3、ClipboardManager.java +14/−5、android_content_ClipboardManager.c +89/−1、generated header +8） |
| 描述 | 远端 1090 字符 = 本地 `mr-description.md` **逐字节相等** |
| 合并态 | `mergeable`、`has_conflicts=false` |
| CI | pipeline **3212869634** = **success**；唯一 job **`lint` 19077659444 success** |
| notes | **0** |

## 5 落盘清单

- `patches-userland/atl-upstream-20261217-clipboard-read-path/{0001-clipboard-read-path.patch,MR-DESCRIPTION.md,SENT.md}`
- 本报告；`out/atl-upstream-send-r128-20261217/**`（`MR-CREATE.json`、`preflight/`、`after/mr377*.json`、clone）
- `TASKS/next/T109.md` r128 段

## 6 下一动作

只看维护者回复（`!368/!369/!373/!374/!375/!376/!377` 与 `#129/#130`）；有意见按 `review-chain` 改分支。
本轮未动其它在飞件；未发评论/邮件；未推上游 default。
