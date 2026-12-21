# 回执 — r110 lane B · ATL-UPSTREAM-SEND（2026-12-15）

## 1. 结论

**PASS**：01 `libandroid: fail cleanly when no OpenXR runtime is present` 已实投为上游 **MR `!375`**（`opened`，`mergeable`，CI pipeline `3200681163` **success**，lint job `18983787475` success）；投后回读 URL/iid/state/source_branch/提交 sha/标题/描述均与备料相等（描述 1192 字符 = PASTE 块 1193 字符去掉 GitLab 归一掉的尾换行；diff hunk 体与补丁逐行相等）。
**只投 01；02 包未动**。零越界（未改上游 default 分支、未向上游仓推分支、未发评论/邮件、未 commit 本仓、未写 TASKS/versions/INDEX）。

## 2. 产物路径

- 投递记录（SENT）：`patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SENT.md`
- 报告：`reports/atl-upstream-send-r110-20261215.md`
- 原始日志 / 回读 raw JSON：`reports/artifacts/atl-r110-send-20261215/`（`01-preflight-fetch.log`、`02-send-dryrun.log`、`03-send-yes.log`、`mr375*.json`、`pipeline-3200681163*.json`、`preflight/*`）
- clone（fork 分支源树）：`out/atl-upstream-send-20261215T080635Z/01-openxr-null-guards`（91 MB）
- 工具副产品：`patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/MR-CREATE.json`（`SEND.sh` 写死路径）
- 本回执：`reports/artifacts/r110/ATL-UPSTREAM-SEND/receipt.md`

## 3. 关键数字

| 项 | 值 |
|---|---|
| 投前现查（2026-12-15 08:02–08:06 UTC） | `!368` notes 2（最后活动 = 我们 12-08 回帖）、`!369` `need_rebase` notes 0、`!373` mergeable notes 1（system）、`!374` mergeable notes 0、`#129` notes 0、`#130` notes 1（system）⇒ **均无维护者新回复** |
| 上游 master | `2db81583224fa23503ef38ada9dcc25340a5652a`（`git ls-remote` 现查，未变） |
| 查重分母（`state=all`） | ATL issues 130 / MRs 374；bionic issues 8 / MRs 30 |
| 查重 `xr_lazy_call` | ATL issues 2（`#129` opened 同题 / `#55` closed 无关）、ATL MRs **0**、bionic 0/0；无 `source_branch=fix/openxr-null-guards` 在途 MR |
| 贡献要求 | 根树无 `CONTRIBUTING*`/无 `.gitlab/`；CI 唯一门 = `lint`（MR 才跑）clang-format `-Werror --dry-run` |
| 凭据 | glab 登录 `xiaquwan1001`（id 43246011）；fork `89936235` access_level 50、`import_status=finished`；`glab auth status` 打印 `! Invalid token …` 但 API 与 POST 实测正常 |
| 描述门 | 15 行 / 1193 字符（≤30 行 / ≤1200 字符） |
| MR | **`!375`** https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375 |
| 提交 | `10ac6a4342140e9d7e91f3a5e0021378c93577a8`（单提交，parent `2db81583…`） |
| 源分支 | `fix/openxr-null-guards`（fork `xiaquwan1001`，89936235）→ `master`（23475119） |
| 创建时间 | `2026-12-15T08:07:02.031Z`（UTC） |
| 改动 | `src/libandroid/native_window.c` +14 行，`changes_count=1` |
| 合并态 | `mergeable` / `can_be_merged` / `has_conflicts=false` / notes 0 |
| CI | pipeline `3200681163` **success**（`lint` job `18983787475` success，11.6 s，finished `08:07:17.228Z`）；**无失败 job / 无失败日志** |
| issue 联动 | `#129` 新增系统 note `4486454130`「mentioned in merge request !375」 |
| 02 包 | 未动（mtime 仍 15:0x；`git status` 无 02 项） |
| 本仓 git | 未 commit、未 push；无 staged 文件 |

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 1) 投前现查（只读；raw → reports/artifacts/atl-r110-send-20261215/preflight/）
timeout -k 10 600 python3 reports/artifacts/atl-r110-send-20261215/fetch_preflight.py
timeout -k 5 60 git ls-remote https://gitlab.com/android_translation_layer/android_translation_layer.git refs/heads/master
# 2) 投前 dry-run（不碰远端）
timeout -k 5 60 bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh
# 3) 真投递（本轮已执行，rc=0；勿重跑：分支与 MR 已存在）
# timeout -k 15 900 bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh --yes
# 4) 投后回读
timeout -k 5 60 glab api --hostname gitlab.com projects/23475119/merge_requests/375
timeout -k 5 60 glab api --hostname gitlab.com "projects/23475119/merge_requests/375/pipelines?per_page=20"
timeout -k 5 60 glab api --hostname gitlab.com projects/89936235/pipelines/3200681163/jobs
timeout -k 5 60 glab api --hostname gitlab.com "projects/23475119/issues/129/notes?per_page=100&sort=asc"
```
