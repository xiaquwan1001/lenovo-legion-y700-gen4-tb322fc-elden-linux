# pms !418 rework — 待放行外发命令（NOT EXECUTED）

生成：2026-12-26（12:31 更新：UI content 修复 + 设备复测 + preflight 重跑）。本地分支：`/tmp/pms-418-rework`，分支 `pms-418-rework`，HEAD
**`4e27a1b2eccd763f2748768c06dd80d1360ee6e8`**（基于上游 `main` `b8f6fe5aa085e9ccea36349a66a4a5d1246217d8`，单提交；
在 `8dd31f60` 基础上仅修 `src/ui/ms-applications-panel.ui` 顶层 `<child>` → `<property name="content">`，22 files, +1128/−22）。
远端 fork 分支当前 `applications-panel-26` = `5915b10682a9b61b92b674c6c3fac5a18373bf96`。
**以下命令均未执行，需用户放行后人工运行；先跑 §0 重出当天 receipt。**

## 0. 投前 gate preflight（本地，只读；TTL 4h，必须当天重跑）

```sh
cd /home/xuqianhui/y700-elden
D=phosh/pms/pms-418/drafts/pms-418-rework-20261226

upstream-gate check --draft $D/mr-description.md --channel gitlab --kind mr \
  --repo World/Phosh/phosh-mobile-settings --issue 26 --files-changed 22 --topic-count 1 \
  --placement "ms-application-settings-section.c: Applications panel builder table" \
  --motivation "Make the existing force-adaptive setting reachable from a UI" \
  --reuse "ms_force_adaptive_update() src/ms-util.c:179" \
  --asked-first "https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26" \
  --env "main b8f6fe5; Debian sid aarch64 chroot build" \
  --repro "meson test force-adaptive application-sections -> 2/2 suites, 12 tests" \
  --changes "Adds Applications panel, per-application page and tests" \
  --dco --require-disclosure --dedup-evidence $D/dedup.json \
  --channel-evidence $D/probe.json --flood-evidence $D/flood.json \
  --attach-decision "attach:https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26" \
  --receipt-file /tmp/pms418-rework-mr-receipt.json

upstream-gate check --draft $D/mr418-comment.md --channel gitlab --kind reply \
  --repo World/Phosh/phosh-mobile-settings \
  --placement "src/ms-window.c: confirm Applications panel wording, heuristic and navigation" \
  --motivation "Get maintainer confirmation on three open design questions before marking Draft ready" \
  --reuse "ms_app_info_is_adaptive() src/ms-util.c:143; hidden AdwViewStackPage src/ms-window.c:470" \
  --dedup-evidence $D/dedup.json \
  --attach-decision "attach:https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418" \
  --channel-evidence $D/probe.json --flood-evidence $D/flood.json \
  --receipt-file /tmp/pms418-rework-comment-receipt.json
```

2026-12-26 12:31 本地预检结果（重跑）：
- MR 描述 `rc=0 FAIL=0 WARN=2`（WARN=U11 files-changed=22、U15 未给 --reviewed-by；草稿 1197 字符）；
- 评论 `rc=0 FAIL=0 WARN=2 SKIP=1`（WARN=U10 评论无 Signed-off-by、U15 未给 --reviewed-by；SKIP=U13 回帖风格后端缺失）。
- 日志：`pms418-rework-mr-preflight.log` / `pms418-rework-comment-preflight.log`；
  receipt（草稿 sha 绑定）：`pms418-rework-mr-receipt.json`（draft_sha256 `dc30d3b8…`）、
  `pms418-rework-comment-receipt.json`（draft_sha256 `0e01ed1c…`）。发前过期需重跑。
- `--reviewed-by` 待用户逐字核对后由用户补。

## 1. force-push fork 分支（保持 Draft）

```sh
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy \
  git -C /tmp/pms-418-rework push \
  --force-with-lease=applications-panel-26:5915b10682a9b61b92b674c6c3fac5a18373bf96 \
  https://gitlab.gnome.org/xuqianhui1001/phosh-mobile-settings.git \
  HEAD:applications-panel-26
```

## 2. 更新 MR !418 描述（保持 Draft 标题不变）

```sh
cd /home/xuqianhui/y700-elden
D=phosh/pms/pms-418/drafts/pms-418-rework-20261226
export GITLAB_TOKEN="$(python3 -c "import yaml,os;print(yaml.safe_load(open(os.path.expanduser('~/.config/glab-cli/config.yml')))['hosts']['gitlab.gnome.org']['token'])")"
# 注意：不要把 $GITLAB_TOKEN 打印到终端/日志
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy \
  curl -sS --request PUT --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
  --data-urlencode "description@$D/mr-description.md" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh-mobile-settings/merge_requests/418"
```

## 3. 发英文评论（Design 三问 + rebase/format-check/设备复测状态）

```sh
cd /home/xuqianhui/y700-elden
D=phosh/pms/pms-418/drafts/pms-418-rework-20261226
export GITLAB_TOKEN="$(python3 -c "import yaml,os;print(yaml.safe_load(open(os.path.expanduser('~/.config/glab-cli/config.yml')))['hosts']['gitlab.gnome.org']['token'])")"
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy \
  curl -sS --request POST --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
  --data-urlencode "body@$D/mr418-comment.md" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh-mobile-settings/merge_requests/418/notes"
```

## 4. 发后回读与登记

```sh
cd /home/xuqianhui/y700-elden
D=phosh/pms/pms-418/drafts/pms-418-rework-20261226
# 描述回读：与草稿 strip() 比较
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy \
  glab api 'projects/World%2FPhosh%2Fphosh-mobile-settings/merge_requests/418' \
  | python3 -c 'import sys,json;d=json.load(sys.stdin);print(d["description"])' > /tmp/pms418-mr-desc-readback.txt
# 评论回读：取最新一条我方 note
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy \
  glab api 'projects/World%2FPhosh%2Fphosh-mobile-settings/merge_requests/418/notes?sort=desc&per_page=1'
# 看新 pipeline / mergeability（需实推后重查）
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy \
  glab api 'projects/World%2FPhosh%2Fphosh-mobile-settings/merge_requests/418?with_merge_status_recheck=true'
# 台账（发后按需）
upstream-gate record --draft $D/mr-description.md --repo World/Phosh/phosh-mobile-settings \
  --kind mr --url https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418 \
  --ledger $D/SENT.md
```

## 5. 若用户选 Option B（泛化 reset 文案，需先决定）

```sh
git -C /tmp/pms-418-rework apply /home/xuqianhui/y700-elden/phosh/pms/pms-418/drafts/pms-418-rework-20261226/option-b-generic-reset-wording.patch
# 重新 amend + check-style + 构建/单测 + 上机复验后再走 §0–§4
```
Option B 只改 2 个文件 +3/-3（`src/ui/ms-applications-panel.ui`、`src/ms-applications-panel.c`），本地 `check-style.py -d` rc=0（基于修复前 UI 上下文；合入前需在 content 修复上重放）；未构建、未上机。

## 6. 本轮（4e27a1b2）修复与设备复测摘要

- 修复：`src/ui/ms-applications-panel.ui` 顶层 `<child>` → `<property name="content">`（参照 `ms-overview-panel.ui`），
  使 `MsPanel` 的 `toast_overlay` 被创建，`ms_panel_add_toast()` 不再命中 assertion。
- 构建/单测（chroot `--name pms-418-rework2`）：ninja 388/388；`meson test force-adaptive application-sections` 2/2（12 tests）PASS。
- 上机（设备 Linux b 槽，2026-12-26 12:26–12:29，证据 `phosh/pms/reports/artifacts/pms-418-rework-retest-20261226/`）：
  功能面 **6/6 PASS**；Reset 日志 `Resetting 'force-adaptive' to its default`（12:29:04.907）且 `force-adaptive=@as []`；
  toast “Adaptive marks reset to default” 可见（`r3-09-toast.png`）；**Gtk-CRITICAL=0 / CRITICAL=0 / assertion=0**；
  stock 恢复（sha `765a0acf…`，无 divert/hold，`force-adaptive=@as []`、`last-panel='osk'`、`auto-maximize=false`、`pms=0`）。
