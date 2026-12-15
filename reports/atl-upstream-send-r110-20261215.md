# ATL 上游化实投 · r110 lane B `ATL-UPSTREAM-SEND`（2026-12-15）

> 角色 = r110 lane B `worker`（用户本轮放行「b lane 可以直接发」）。
> 写面：`patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SENT.md`、`out/atl-upstream-send-20261215T080635Z/**`（实际 UTC clone 目录）、
> 本文件、`reports/artifacts/atl-r110-send-20261215/**`、`reports/artifacts/r110/ATL-UPSTREAM-SEND/receipt.md`。
> 外部命令全套 `timeout -k`。**只投 01；02 包未动**；未 `git commit` 本仓；未写 `TASKS/**`、`versions/**`、`INDEX.md`。

## 0. 一屏结论

| 项 | 读数 |
|---|---|
| 投前现查（只读，2026-12-15 08:02–08:06 UTC） | `!368/!369/!373/!374` 与 `#129/#130` **均无维护者新回复**（详见 §1）；上游 `master` 仍 = **`2db81583224fa23503ef38ada9dcc25340a5652a`**（`git ls-remote` 现查）；贡献要求复核（无 `CONTRIBUTING*` / 无 `.gitlab/`；CI `lint` 只对 MR 跑 clang-format） |
| 查重现查（`state=all` 全量落盘 + 本地 grep） | 分母 ATL issues **130** / MRs **374**；bionic issues **8** / MRs **30**。`xr_lazy_call`：issues **2**（`#129` opened = `Closes` 目标；`#55` closed 无关）/ MRs **0**；bionic **0/0**；无 `source_branch=fix/openxr-null-guards` 的在途 MR |
| 实投 | `SEND.sh --yes` **rc=0**，一次成功；2026-12-15T08:06:35Z 起 clone→`git am`→push fork 分支 `fix/openxr-null-guards`→POST MR |
| 新建 MR | **`!375`** https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375 — `opened`，created `2026-12-15T08:07:02.031Z` |
| 提交 | `10ac6a4342140e9d7e91f3a5e0021378c93577a8`（单提交，parent `2db81583…`，author `Qianhui Xu`，subject = 标题） |
| 回读相等性 | URL/iid/state/source_branch/sha/title **全等**；描述回读 1192 字符 = PASTE 块 1193 字符去掉尾换行后**逐字符相等**（GitLab 去尾换行，同 `!374`）；diff hunk 体与补丁**逐行相等**（31 行；`changes_count=1`，`src/libandroid/native_window.c` +14） |
| CI | pipeline **`3200681163`** **success**（`lint` job `18983787475` success，11.6 s，`finished_at 08:07:17.228Z`）；**无失败 job、无失败日志** |
| 合并态 | `detailed_merge_status=mergeable`、`merge_status=can_be_merged`、`has_conflicts=false`、`changes_count=1`、notes **0** |
| 台账 | `#129` 新增系统 note `4486454130`「mentioned in merge request !375」（`Closes #129.` 已生效） |
| 边界 | **只投 01**（本轮唯一外发）；**02 包未动**（`git status` 里 02 目录无改动）；未改上游 default 分支、未向上游仓推任何分支、未发评论/邮件 |

---

## 1. 投前现查读数（只读；raw JSON = `reports/artifacts/atl-r110-send-20261215/preflight/`）

脚本 `reports/artifacts/atl-r110-send-20261215/fetch_preflight.py`（18 个只读端点 + 全量查重列表；日志 `01-preflight-fetch.log`，首轮 3 页遇瞬断 EOF/TLS timeout，逐页重试后全 OK）。

| 件 | state | 分支 / sha | updated (UTC) | merge 态 | changes | notes（作者/时间） | 最新 pipeline | 新回复？ |
|---|---|---|---|---|---|---|---|---|
| `!368` | opened | `libandroid-input-accessors` / `403c0cfb` | 2026-12-08T01:05:04Z | `unchecked` | 1 | 2：`Mis012` 2026-12-07T18:43:23Z + 我们 2026-12-08T01:05:04Z（`4421398970`，1132 字符） | `3160346601` success | **无**（最后活动 = 我们 12-08 回帖） |
| `!369` | opened | `libandroid-vk-null-handles` / `0763f77b` | 2026-12-06T11:19:34Z | **`need_rebase`** | 1 | 0 | `3160357257` success | **无** |
| `!373` | opened | `fix/queueinput-offset-size` / `53bfa02c` | 2026-12-14T14:36:39Z | `mergeable` | — | 1（**system note** `4478247900`） | `3196584350` success | **无** |
| `!374` | opened | `fix/compose-missing-stubs` / `a8d32560` | 2026-12-15T02:04:45Z | `mergeable` | — | 0 | `3199700360` success | **无** |
| `#129` | opened | — | 2026-12-13T15:22:14Z | — | — | **0** | — | **无** |
| `#130` | opened | — | 2026-12-13T15:23:59Z | — | — | 1（**system note** `4484760986`「mentioned in merge request !374」） | — | **无** |

⇒ 无需回帖、无需改既有分支；`!369` 仍 `need_rebase`（上游 master 已前进），本轮不动。

**凭据 / 权限现查**：

- `glab auth status`：`gitlab.com` 已登录 `xiaquwan1001`（config `/home/xuqianhui/.config/glab-cli/config.yml`）；**三处 host 都打印 `! Invalid token provided in configuration file.`** 但功能实测正常 —— `glab api user` → `{"id":43246011,"username":"xiaquwan1001","state":"active"}`，`glab api projects/23475119` 200（读数 = 该 warning 为 glab 静态检查 quirk，非阻塞）。
- fork `89936235` `xiaquwan1001/android_translation_layer`：`import_status=finished`，`permissions.project_access.access_level=50`（owner）。
- `git ls-remote` 现查：上游 `refs/heads/master` = `2db81583224fa23503ef38ada9dcc25340a5652a`；fork `refs/heads/master` = `b87f0455fda749b8138eba52dee45e0105861656`。git 凭据 helper = `git-credential-pifile` + `git-credential-keyring`；push 在 `SEND.sh --yes` 中一次成功（`* [new branch] HEAD -> fix/openxr-null-guards`）。

**贡献要求复核（现查上游 `master@2db81583`，API）**：

- 根树 `repository/tree?ref=2db81583…`：`doc hacks protocol res src tools .gitignore .gitlab-ci.yml LICENSE.txt README.md extern_upcalls.txt meson.build meson.options screenshot.png screenshot_2.png` ⇒ **无 `CONTRIBUTING*`、无 `.gitlab/` 目录/模板**。
- `.gitlab-ci.yml` 现取原文：`lint` 作业 `rules: if: $CI_PIPELINE_SOURCE == "merge_request_event"`，`script` = `mkdir clang_format_artifact` → `curl -Lo …/clang_format_artifact.zip https://gitlab.com/android_translation_layer/clang-format/-/jobs/artifacts/atl_changes/download?job=build-x86_64` → `unzip` → `find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +` ⇒ **本 MR 唯一 CI 门 = clang-format dry-run**。
- `doc/CodeStyle.md` / `README.md` §Contribute 原文摘句 = r109 已逐字读并抄进 `patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/MR-DESCRIPTION.md` 投前核查 §1（本轮复核：文件与 CI 均未变，树无 CONTRIBUTING）；上游 commit 惯例（r109 现查最近 20 条 `Signed-off-by` 计数 0）⇒ 不加 SOB。

**查重（`state=all`，全量落盘后本地 grep；`preflight/{issues,mrs,bionic-*}-all-p*.json`）**：

| 项 | 分母 | 命中 |
|---|---|---|
| ATL issues | 130（max iid 130） | — |
| ATL MRs | 374（max iid 374） | — |
| bionic issues / MRs | 8 / 30 | — |

| 正则 | ATL issues | ATL MRs | bionic I/M | 命中明细 |
|---|---|---|---|---|
| `xr_lazy_call` | **2** | **0** | 0/0 | `#129`(opened，同题 = `Closes` 目标)、`#55`(closed，2025-06-30 编译报错「too many arguments」，无关) |
| `openxr_loader` | 2 | 0 | 0/0 | `#129`、`#55` |
| `XR_ERROR_RUNTIME_UNAVAILABLE` | 1 | 0 | 0/0 | `#129` |
| `bionic_xr` | 1 | 0 | 0/0 | `#129` |
| `openxr` | 5 | 2 | 0/0 | issues `#129 #83 #55 #15 #5`；MRs `!81`(merged，docs/Build.md Fedora)、`!3`(merged，ARSClib) —— 均无关 |
| `native_window` | 2 | 1 | 0/0 | MR `!369` = 我们自己的 vk null-handles（不同关注点） |

另核：全量 MR 列表里**无** `source_branch=fix/openxr-null-guards`；本账号在 ATL 的 issue 仅 `#129`/`#130`、MR 仅 `!368/!369/!373/!374`（+ 本轮 `!375`）⇒ **不撞车、不另开 issue**。

---

## 2. 投递执行

| 步 | 命令 | 结果 |
|---|---|---|
| dry-run（不碰远端） | `timeout -k 5 60 bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh` | rc=0；`[desc] 15 行 / 1193 字符`（≤30 行 / ≤1200 字符门通过）；日志 `02-send-dryrun.log` |
| 真投递 | `timeout -k 15 900 bash …/01-libandroid-openxr-null-guards/SEND.sh --yes` | **rc=0**；日志 `03-send-yes.log`：`应用：libandroid: fail cleanly when no OpenXR runtime is present` → `[send] commit: 10ac6a4342140e9d7e91f3a5e0021378c93577a8` → `* [new branch] HEAD -> fix/openxr-null-guards` → `[send] MR created: 375 https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375` |
| clone 落点 | `out/atl-upstream-send-20261215T080635Z/01-openxr-null-guards`（91 MB；新增、未覆盖任何既有产物） | 本地 `git log -1` = `10ac6a43…`，branch `fix/openxr-null-guards`，`git show --stat` = 1 file changed, 14 insertions |

---

## 3. 投后回读（判据逐条；raw = `reports/artifacts/atl-r110-send-20261215/mr375*.json`）

| 判据 | 期望 | 回读 | 结果 |
|---|---|---|---|
| URL | `…/merge_requests/375` | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375 | **相等** |
| iid | 375 | 375 | **相等** |
| state | opened | `opened` | **相等** |
| source_branch | `fix/openxr-null-guards` | `fix/openxr-null-guards`（`source_project_id=89936235`；`target_branch=master`，`target_project_id=23475119`） | **相等** |
| 提交 sha | `10ac6a4342140e9d7e91f3a5e0021378c93577a8` | MR `sha` = `10ac6a43…`；`/commits` = 1 条 `10ac6a43` parent `2db81583…`，author `Qianhui Xu`，created `2026-12-15T16:06:47+08:00`，message 全等补丁正文（含 `AI assistance: …` 首段与 `Closes #129.` 末行） | **相等** |
| 标题 | `libandroid: fail cleanly when no OpenXR runtime is present` | 同 | **相等** |
| 描述逐字节 | PASTE 块（1193 字符含尾换行） | 回读 1192 字符；**去尾换行后 `want == got` True**（差 = GitLab 存储去掉了唯一尾换行，与 `!374` 实测同形） | **相等（尾换行归一）** |
| 改动 | `src/libandroid/native_window.c` +14，单文件 | `changes_count=1`；`changes[0]` 仅该文件（非新增/删除）；`diff` hunk 体 31 行与 `0001-*.patch` hunk 体逐行相等 | **相等** |
| 合并态 | — | `detailed_merge_status=mergeable`、`merge_status=can_be_merged`、`has_conflicts=false`、`blocking_discussions_resolved=true`、`draft=false` | OK |
| 时间 | — | `created_at 2026-12-15T08:07:02.031Z`、`updated_at 2026-12-15T08:07:05.678Z` | 记录 |

**Pipeline / CI（无失败）**：

| 项 | 读数 |
|---|---|
| pipeline | `3200681163`，`status=success`，`source=merge_request_event`，`ref=fix/openxr-null-guards`，`sha=10ac6a43…`，`created_at 2026-12-15T08:07:03.786Z`，`finished_at 2026-12-15T08:07:17.228Z`，`project_id=89936235`（MR pipeline 归源 fork 项目），url `https://gitlab.com/xiaquwan1001/android_translation_layer/-/pipelines/3200681163` |
| jobs | 1 个：`lint`（stage `lint`）id **`18983787475`** `status=success` duration 11.6 s，`allow_failure=false`，url `…/-/jobs/18983787475` |
| 失败日志 | **无**（无 failed job） |
| MR notes | 0 条（`mr375-notes.json` = `[]`） |
| `#129` 联动 | 新增 system note `4486454130`，author `xiaquwan1001`，`system=true`，body「mentioned in merge request !375」 |

---

## 4. 边界核对（零越界）

- **只投 01**：本轮唯一外发 = `!375`；`patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/` 4 个文件 mtime 仍为 `Dec 15 15:0x`（r109 原样），`git status --short` 无 02 目录项。
- 未改上游 default 分支；未向上游仓推任何分支（只推 fork `xiaquwan1001` 的新分支 `fix/openxr-null-guards`）；未发评论、未发邮件、未开 issue。
- 未 `git commit`、未 `git push` 本仓；未写 `TASKS/**`、`versions/**`、`INDEX.md`。
- 本 lane 写入的路径（全部在白名单内，除 §5 一条工具副产品）：
  `patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SENT.md`、
  `out/atl-upstream-send-20261215T080635Z/**`（91 MB，>200 MB 门未触发 ⇒ 无需 `out-artifacts.tsv` 追行）、
  `reports/atl-upstream-send-r110-20261215.md`、`reports/artifacts/atl-r110-send-20261215/**`（2.2 MB）、
  `reports/artifacts/r110/ATL-UPSTREAM-SEND/receipt.md`。
- **工具副产品（如实记录）**：`SEND.sh` 写死把 POST 响应落在包目录 `01-libandroid-openxr-null-guards/MR-CREATE.json`（脚本既有设计，未改脚本）。

## 5. 未做 / 交接（给父会话）

1. `TASKS/next/T109.md` 台账、`INDEX.md`、`versions/**` 不在本 lane 写面：请父会话补记 —— `!375` 链接/iid/`10ac6a43`/UTC 时间/CI `3200681163` success/查重读数（本文件 §1/§3 即读数来源）。
2. `02` 包留待下一轮（`PITFALLS #847` 同仓每轮 ≤1 条）；下一轮投前按 T109 三件再核在飞 MR/issue 与查重。
3. `!369` 仍 `need_rebase`（上游 master 已前进），等维护者动作再 rebase；`!368/!373/!374` 与 `#129/#130` 无新回复，本轮无回帖动作。
4. `glab auth status` 的三行 `! Invalid token provided in configuration file.` 是 glab 静态检查 quirk（API 与 POST 全部实测成功）—— 记进备查，不必处理。
