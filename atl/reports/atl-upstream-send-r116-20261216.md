# ATL 上游化 r116 lane E（ATL-UPSTREAM-02）：在飞件现查 + 实投 02 包

- 时间：2026-12-16 10:00–10:06 UTC（18:00–18:06 CST）
- 计划：`.pi/plans/2026-12-16-r116.md` lane E；纪律：`TASKS/next/T109.md`
- 件：`patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/`
- 原始日志/JSON：`reports/artifacts/atl-r116-send-20261216/`（`preflight/`、`after/`、`01..05*.log`、`fetch_preflight.py`）
- 结论：**PASS** — 实投成功，MR **`!376`**（opened / mergeable / pipeline success），零越界。

## 1. 投前只读现查（`glab api`，10:01 UTC；JSON 落盘 `reports/artifacts/atl-r116-send-20261216/preflight/`）

### 1.1 在飞 MR / issue（`state`、notes、pipeline）

| 项 | state | 合并态 | sha（源分支头） | 最近 pipeline | notes | 维护者新回复 |
|---|---|---|---|---|---|---|
| `!368` | opened | `unchecked` | `403c0cfb` | `3160346601` success | 2（Mis012 2026-12-07 + 本账号 2026-12-08 回帖） | **无**（最后更新 12-08） |
| `!369` | opened | `need_rebase`（`can_be_merged`） | `0763f77b` | `3160357257` success | 0 | **无** |
| `!373` | opened | `mergeable` | `53bfa02c` | `3196584350` success（另 1 旧） | 1（系统 note：rebase 9 commits） | **无** |
| `!374` | opened | `mergeable` | `a8d32560` | `3199700360` success | 0 | **无** |
| `!375` | opened | `mergeable` | `10ac6a43` | `3200681163` success | 0 | **无** |
| `#129` | opened | — | — | — | 1（系统 note `mentioned in merge request !375`） | **无** |
| `#130` | opened | — | — | — | 1（系统 note `mentioned in merge request !374`） | **无** |

⇒ 五个在飞 MR 与两个本账号 issue **均无维护者新回复**（无需回帖、无改版要求）；`!369` 仍 `need_rebase`（维护者未要求，不动）。
`#129`/`#130` 仅各挂 1 条系统 note（12-15 !375 / !374 创建时自动写入）。

### 1.2 上游 master 基线

- API `repository/branches/master`：`2db81583224fa23503ef38ada9dcc25340a5652a`（committed `2026-12-12T14:56:45Z`）
- `git ls-remote`（直连，投前现查）：`2db81583224fa23503ef38ada9dcc25340a5652a	refs/heads/master`
- ⇒ **基线未漂移**（与 `README.md` 固定基线一致；fork `master` 镜像仍停在旧 pin `b87f0455`，与本次无关，SEND.sh 从 upstream clone 取 `BASE_SHA`）。

### 1.3 贡献要求（投前现查原文，`master@2db81583`）

- `repository/tree?ref=2db81583…` 15 项：`doc hacks protocol res src tools .gitignore .gitlab-ci.yml LICENSE.txt README.md extern_upcalls.txt meson.build meson.options screenshot*.png` ⇒ **无 `CONTRIBUTING*`、无 `.gitlab/` 目录/模板**。
- `.gitlab-ci.yml` 原文（`preflight/raw-gitlab-ci.yml`）：
  ```
  lint:
    stage: lint
    rules:
      - if: ($CI_PIPELINE_SOURCE == "merge_request_event")
    script:
      - mkdir clang_format_artifact
      - curl -Lo clang_format_artifact/clang_format_artifact.zip https://gitlab.com/android_translation_layer/clang-format/-/jobs/artifacts/atl_changes/download?job=build-x86_64
      - unzip -d clang_format_artifact/ clang_format_artifact/clang_format_artifact.zip
      - find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +
  ```
- `README.md` §Contribute 原文：「The workflow is basically to see where it fails (usually a Class or Method was not found) and to create stubs which sufficiently satisfy the app so that it continues trying to launch.」/「don't hesitate to open an issue so we can help you out」。
- `doc/CodeStyle.md` 原文：「clang-format is set to respect existing line wrapping decisions…」「clang-format can be applied on an entire folder with `find src/ -type f -exec /path/to/bin/clang-format -i {} +`」。
- commit 惯例：不加 `Signed-off-by`（r109 抽查 20 条 = 0）；subject `<subsystem>: <祈使句>`（本件 `FragmentTransaction:` 与上游 `3f05cce` 同形）。

### 1.4 查重（`state=all` 全量落盘 + 本地 grep；`02-dedup-grep.log`）

分母：ATL **issues 130（1..130，无缺号）+ MRs 375（1..375，无缺号）**；bionic **issues 8 + MRs 30**（`preflight/issues-all-p*.json`、`mrs-all-p*.json`、`bionic-*-all-p*.json`）。

| 正则 | ATL issues | ATL MRs | 命中明细 |
|---|---|---|---|
| `FragmentTransaction` | **0** | **0** | —（bionic 0/0） |
| `onActivityCreated` | **0** | **0** | —（bionic 0/0） |
| `onPostCreate` | 2 | 1 | `#82`/`#93`(closed)、`!292`(merged) —— 均 `View.canResolveLayoutDirection`，无关 |
| `LifecycleRegistry` / `Restarter` | 0 / 0 | 0 / 0 | — |
| `androidx.lifecycle` | 2 | 1 | `#84`/`#89`(opened，无关)、`!348`(opened，WebView/Compose/lifecycle 综合件，非本机制) |
| `fix/fragment-activity-created` | 0 | 0 | fork 侧投前无同名分支（`git ls-remote` 13 行 = HEAD + 12 refs 内无） |

⇒ **无撞车**；本件无关联 issue（不写 `Closes`）。

### 1.5 凭据/CDN 口径

- `glab auth status`：`gitlab.com` 已登录 `xiaquwan1001`（token 隐藏；状态工具报 `! Invalid token provided in configuration file.` 但实测 `glab api` 正常：`user` 返回 `xiaquwan1001` id `43246011`）；fork project `89936235` `import_status=finished`。
- 网络：直连 gitlab.com 成功（`git ls-remote` 与 `glab api` 均 rc=0；代理 `https_proxy=127.0.0.1:7890` 也在环境内，未触发阻断）。

## 2. 投前门（本轮复跑）

| 门 | 结果 | 证据 |
|---|---|---|
| 基线未漂移 | `2db81583…`（API + ls-remote） | §1.2 |
| 补丁可打 | `git -C out/atl-upstream-r109-20261215/clean apply --check -v`（树在 `2db81583`）**rc=0**（2 文件） | 命令行输出 |
| 查重 | 0 撞车 | §1.4 / `02-dedup-grep.log` |
| `SEND.sh` dry-run | rc=0，PASTE 块 **13 行 / 1191 字符**，sha256 `5ec1526c…` | `03-send-dryrun.log` |
| 凭据 | `glab api user` rc=0；fork import finished | `preflight/user.json`、`preflight/fork.json` |

## 3. 实投（`SEND.sh --yes`，10:03 UTC）

命令：

```bash
timeout -k 10 600 bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh --yes \
  --work "$PWD/out/atl-upstream-send-r116-20261216/02-fragment-activity-created"
```

输出（`04-send-yes.log`）：`git am` 应用 1 提交 → `push` 到 fork `fix/fragment-activity-created`（`* [new branch]`）→ `POST projects/89936235/merge_requests` → **MR `376`**。

**只投 02**；01 包（`01-libandroid-openxr-null-guards/`）未动；未推上游仓、未改上游 default 分支、未发评论/邮件。

## 4. 投后回读（`after/mr376*.json`，10:04–10:05 UTC）

| 项 | 回读值 | 与本地一致？ |
|---|---|---|
| iid / URL | **376** — https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/376 | ✔ |
| state / draft | `opened` / `false` | ✔ |
| created_at | `2026-12-16T10:03:39.353Z` | — |
| target | `master`（`23475119`），`diff_refs.base_sha=2db81583…`=`start_sha` | ✔ 基线 |
| source_branch | `fix/fragment-activity-created`（fork `89936235`，`ls-remote` 头 = `79b5042c…`） | ✔ |
| 提交 sha | **`79b5042cebec388d053d578e4adec420e677a00a`**（单提交，parent `2db81583…`；author date 保留 2026-12-15T15:02:14+08:00，committed 2026-12-16T18:03:27+08:00） | 补丁内容一致（`git am` 重新计算 commit sha：format-patch 头部 sha `79c13cdb` 是原 commit id，非内容差异） |
| 标题 | `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate` | ✔ 逐字符 |
| 描述 | 本地 PASTE 块 1191 字符（含尾换行）；远端 1190 字符 = 本地去尾换行，**逐字节相等**（sha256 双边 `356403c1a74fc194aa8ab05a918faa01d097d40a48d638e59c96705cb99b8c61`） | ✔（GitLab 去尾换行，与 !374/!375 同形） |
| 改动 | `changes_count=2`：`Activity.java` +5、`FragmentTransaction.java` −1；hunk 体与 `0001-*.patch` 一致 | ✔ |
| 合并态 | `merge_status=can_be_merged`、`detailed_merge_status=mergeable`、`has_conflicts=false`、`blocking_discussions_resolved=true` | ✔ |
| CI | pipeline **`3206763392`**（project 89936235，`source=merge_request_event`，`ref=fix/fragment-activity-created`，`sha=79b5042c…`，created `10:03:40.603Z`，finished `10:04:11.500Z`，29 s）= **success**；唯一 job **`lint` `19030501340` success**（29.1 s） | ✔ |
| notes / closes | notes **0**；`closes_issues=[]`；reviewers/assignees/labels 空 | ✔ |

## 5. 落盘清单

- `patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SENT.md`（投递记录；同目录 `MR-CREATE.json` = SEND.sh 写死的 POST 响应副产品，同 01 的 r110 行为）
- `reports/atl-upstream-send-r116-20261216.md`（本文）
- `reports/artifacts/atl-r116-send-20261216/`：`fetch_preflight.py`、`01-preflight-fetch.log`、`02-dedup-grep.log`、`03-send-dryrun.log`、`04-send-yes.log`、`05-postread.log`、`preflight/*`、`after/*`
- `out/atl-upstream-send-r116-20261216/`：`SEND-RECORD.md`、`02-fragment-activity-created/`（clone，审计用）
- `reports/artifacts/r116/ATL-UPSTREAM-02/receipt.md`（四段回执）

## 6. 未做 / 待父会话

- `TASKS/next/T109.md` 台账（!376 链接/iid/时间/贡献要求+查重读数）、`reports/` 索引、`INDEX.md` 归父会话写。
- 下一轮：只看维护者回复（`!368/!369/!373/!374/!375/!376` + `#129/#130`）；本草案包 01/02 两件都已投递在飞。
