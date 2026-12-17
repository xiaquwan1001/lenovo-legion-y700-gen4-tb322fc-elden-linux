# 回执 — r124 lane H · MR838-CI-FIX（2026-12-17）

## 1. 结论

**STOP-DRIFT（只读复核后按纪律停：未 fixup、未 push、未评论）——CI 阻塞已由并发 peer 修复，!838 pipeline `1167227` = success。**

- 步骤 ① 复核结果：fork 分支 `layout-transaction-per-output` 与 MR !838 head **已从 `f356af96f488fd6a4777607da7a5f36d3c4cce7d` 漂移为 `9311df362f2aa61298d25b24a4d52d7f5fb8f109`**；
  新 head pipeline **`1167227` = success**（finished `2026-12-17T05:04:08.487Z`，108 s），**阻塞 job `build-gtkdoc` = success**（21.33 s，allow_failure=false）。
- 按计划纪律「若 remote head 漂移则停并报」：**本 lane 止于只读 API 复核**，未在 `/tmp` 建工作树、未把 `patch1-gtkdoc.patch` 做 fixup、未 push、未轮询（新 pipeline 已结束）。
- CI 唯一阻塞项清零；其余 2 个 failed 均 `allow_failure=true`（两 Alpine，既有 wlroots `backend/libinput/switch.c` `LIBINPUT_SWITCH_CAMERA_LENS_COVER` `-Werror=switch`，与 MR 无关），1 个 manual（`package-deb-debian-forky:sanitizers:arm64`）。
- 无新评审意见：MR notes=0（仅系统 note 2968820/2968821 加 commit）、discussions=2（均系统）、reviewers/approvals 空；issue #438 最后人工 note 仍 2968796，无新评论。
- upstream main 未触碰且未变：`51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`（2026-11-27）；未改 MR 标题/描述；零外发；零设备动作；token 未打印/未落盘。
- 越界检查：仅写本 lane 白名单 4 处；未写 `TASKS/**`、`INDEX.md`、`patches-userland/**`、`out/t136-mr838-watch-r122-20261217/**`、`out/t136-mr-prep-20261217/**`；未碰并发 peer。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/t136-mr838-ci-fix-r124-20261217.md` |
| 本回执 | `reports/artifacts/r124/MR838-CI-FIX/receipt.md` |
| 摘要 | `reports/artifacts/t136-r124-ci-fix-20261217/api-summary.txt` |
| 采集脚本 | `reports/artifacts/t136-r124-ci-fix-20261217/{fetch_state.sh,fetch_verify.sh,fetch_ctx.sh}`（原始在 `out/t136-mr838-ci-fix-r124-20261217/`） |
| SENT/报备 | `out/t136-mr838-ci-fix-r124-20261217/SENT.md` |
| 原始 API JSON/headers/http 码 | `out/t136-mr838-ci-fix-r124-20261217/raw/`（`mr_838.json`、`mr_838_notes.json`、`mr_838_discussions.json`、`mr_838_commits.json`、`mr_838_pipelines.json`、`fork_branch.json`、`compare_f356_9311.json`、`pipeline_1167227.json`、`pipeline_1167227_jobs.json`、`pipeline_1167226.json`、`main_branch.json`、`issue_438_notes.json`） |

## 3. 关键数字

- 漂移：`f356af96f488fd6a4777607da7a5f36d3c4cce7d` → **`9311df362f2aa61298d25b24a4d52d7f5fb8f109`**（fork 分支 head = MR sha；`can_push=true`）
- commits（2 个，作者 Qianhui Xu 保留）：`0434b668c695`（Track layout transactions per output，12:56:17+08:00）+ `9311df362f2a`（Do not wait for configures that never get acked，13:01:50+08:00）
- pipelines：`1167198`(f356af96 failed) → `1167226`(9625176104c3 failed，阻塞 check-g-style) → **`1167227`(9311df36 success)**
- `1167227` job 分布：16 = 13 success + 2 failed(allow_failure=true, 两 Alpine) + 1 manual；`build-gtkdoc` success 21.33 s；`check-format` success（allow_failure=true）
- 漂移 diff（API compare `f356af96..9311df36`，straight=true）：5 文件 — `src/output.c`（+gtk-doc `Returns: (transfer none): The output's layout transaction`）、`src/layer-surface.c`、`src/layer-surface.h`、`src/layout-transaction.c`（含 `gint64 starttime` → `int64_t` 修 check-g-style）、`src/layout-transaction.h`；`src/output.h` 未改
- MR：`opened`/`draft=true`/`has_conflicts=false`/`detailed_merge_status=draft_status`/`user_notes_count=0`/`reviewers=[]`/`approvals=[]`
- upstream main：`51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`（未变）
- push/评论/MR 写入次数：**0 / 0 / 0**

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
sh out/t136-mr838-ci-fix-r124-20261217/fetch_state.sh
sh out/t136-mr838-ci-fix-r124-20261217/fetch_verify.sh
sh out/t136-mr838-ci-fix-r124-20261217/fetch_ctx.sh
python3 - <<'EOF'
import json
r='out/t136-mr838-ci-fix-r124-20261217/raw/'
mr=json.load(open(r+'mr_838.json'))
print({k:mr[k] for k in ['state','draft','sha','user_notes_count','detailed_merge_status']})
print(mr['head_pipeline']['id'], mr['head_pipeline']['status'])
print(json.load(open(r+'fork_branch.json'))['commit']['id'])
for j in json.load(open(r+'pipeline_1167227_jobs.json')):
    if j['name']=='build-gtkdoc' or j['status']=='failed':
        print(j['status'], j['allow_failure'], j['name'])
print(json.load(open(r+'main_branch.json'))['commit']['id'])
EOF
# token 清洁检查（应无输出）：
k=$(grep '^GITLAB_TOKEN_GNOME=' "$HOME/.config/pi-auto/tokens.env" | cut -d= -f2- | tr -d '"')
grep -rlF "$k" out/t136-mr838-ci-fix-r124-20261217 reports/t136-mr838-ci-fix-r124-20261217.md reports/artifacts/t136-r124-ci-fix-20261217 reports/artifacts/r124/MR838-CI-FIX || echo TOKEN_CLEAN
```
