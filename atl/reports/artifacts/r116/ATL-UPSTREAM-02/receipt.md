# r116 lane E · ATL-UPSTREAM-02 回执

## 结论

**PASS** — 在飞件现查完毕（`!368/!369/!373/!374/!375` 与 `#129/#130` 均无维护者新回复；上游 `master` 仍 `2db81583…`），贡献要求与 `state=all` 查重复核通过（`FragmentTransaction`/`onActivityCreated` 均 0/0），基线吻合、补丁可打（`git apply --check` rc=0）、凭据可用；**实投 02 包成功**，上游 MR **`!376`** `opened` / `mergeable` / pipeline **`3206763392` success**（lint job `19030501340` success）；`SENT.md` 与报告已落盘；**零越界**（只投 02，01 包未动，未推上游仓/default 分支，未发评论/邮件，不 git commit）。

## 产物

- `patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SENT.md`（+ 同目录 `MR-CREATE.json` = SEND.sh 脚本写死路径的 POST 响应副产品，同 01 的 r110 行为）
- `reports/atl-upstream-send-r116-20261216.md`
- `reports/artifacts/atl-r116-send-20261216/`：`fetch_preflight.py`、`01-preflight-fetch.log`、`02-dedup-grep.log`、`03-send-dryrun.log`、`04-send-yes.log`、`05-postread.log`、`preflight/*`（在飞 MR/issue JSON、master 分支、tree/CI/README/CodeStyle 原文、全量 `state=all` issues/MRs）、`after/*`（mr376 全套回读 + pipeline/jobs）
- `out/atl-upstream-send-r116-20261216/`：`SEND-RECORD.md`、`02-fragment-activity-created/`（clone，`2db81583` + 提交）
- MR：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/376

## 关键数字

- 在飞现查：`!368` opened/unchecked/notes 2（无新）；`!369` opened/need_rebase/notes 0；`!373` opened/mergeable/notes 1（系统）；`!374` opened/mergeable/notes 0；`!375` opened/mergeable/notes 0；`#129`/`#130` 各 1 系统 note、无维护者回复。
- 上游 `master` = `2db81583224fa23503ef38ada9dcc25340a5652a`（API + `git ls-remote` 双口径，未漂移）。
- 查重分母：ATL issues 130（1..130 无缺号）+ MRs 375（1..375 无缺号）+ bionic 8/30；`FragmentTransaction` 0/0、`onActivityCreated` 0/0、`LifecycleRegistry`/`Restarter` 0/0、`fix/fragment-activity-created` 0。
- MR `!376`：`iid=376`、`state=opened`、`sha=79b5042cebec388d053d578e4adec420e677a00a`（parent `2db81583…`）、源分支 `fix/fragment-activity-created`、`created_at=2026-12-16T10:03:39.353Z`、`changes_count=2`（+5/−1）、描述 1190 字符 = 本地 PASTE 块去尾换行逐字节相等（sha256 `356403c1…`）、notes 0、`closes_issues=[]`。
- pipeline：`3206763392` success（29 s，`source=merge_request_event`），lint job `19030501340` success（29.1 s）。
- 描述门：13 行 / 1191 字符（≤30 行/≤1200）。

## 复现

```bash
cd /home/xuqianhui/y700-elden
# 1) 投前只读现查（全量 JSON 落 reports/artifacts/atl-r116-send-20261216/preflight/）
timeout -k 10 400 python3 reports/artifacts/atl-r116-send-20261216/fetch_preflight.py
# 2) 查重本地 grep（state=all 全量落盘后）
#    见 reports/artifacts/atl-r116-send-20261216/02-dedup-grep.log
# 3) 基线/可打性
timeout -k 10 30 git ls-remote https://gitlab.com/android_translation_layer/android_translation_layer.git refs/heads/master
timeout -k 10 60 git -C out/atl-upstream-r109-20261215/clean apply --check -v \
  "$PWD/patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/0001-FragmentTransaction-defer-onActivityCreated-to-Activity-onPostCreate.patch"
# 4) dry-run 与实投（已执行，勿重跑）
timeout -k 10 30 bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh
# 5) 投后回读
timeout -k 5 60 glab api --hostname gitlab.com projects/23475119/merge_requests/376
timeout -k 5 60 glab api --hostname gitlab.com projects/89936235/pipelines/3206763392
```
