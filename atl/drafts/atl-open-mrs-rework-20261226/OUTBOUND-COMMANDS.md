# OUTBOUND-COMMANDS — 待放行外发命令（**均未执行**）

> 本文件只是清单，**没有一条命令被执行**。所有外发动作（push / 描述更新 / 评论 / resolve threads / 转 ready）
> 须由用户放行后执行。token 一律从 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_COM` 读取，不打印。
> 通用前置：`set -a; . ~/.config/pi-auto/tokens.env; set +a`；
> `API=https://gitlab.com/api/v4/projects/23475119`（upstream），`FORK=89936235`。
> 每次外发前重跑 gate preflight（见 `GATE-PREFLIGHT.md`）与只读回读。

## 0. 放行前人工门（必须先做）

1. `mr374/mr375/mr376/mr379/mr383` 的 commit message 建议稿由 agent 起草 —— 按 Mis012 12-18
   `commit messages must be fully human-written`，**作者必须人工逐字复核/重写**（不接受直接照抄 agent 文案）。
2. `!375`、`!374` 的回帖同理：只有作者确认文案已人工改写后，回帖里的措辞才成立。
3. 外发前刷新 dedup/probe/flood 证据（现有 `/tmp/ug-*.json` 为 2026-12-22 快照，时效按 gate TTL）。
   当前 receipt 生成于 2026-12-26T04:25Z，**TTL 4h → 2026-12-26T08:25Z**；超时须重跑 `GATE-PREFLIGHT.md` 复跑命令。

## 1. `!383`（Draft，删 println + 短 message + 描述改稿 + 是否转 ready）

本地成稿：`mr383/0001-alertdialog-builder-setondismiss.patch`（+5/−0，无 `System.out.println`），
`mr383/COMMIT-MESSAGE.txt`，`mr383/MR-DESCRIPTION.reworked.md`（1198 字符 / 12 行，2026-12-26T04:25Z gate rc=0 PASS 21 / WARN 0）。
事实边界（已回填描述，`device/reports/device-tests-atl-gtk-misc-20261226.md` §2）：
**arm64 device dialog-path PASS**（rework jar `0312a976…`，`showing the Dialog` + `Dialog.onCreate`，
0 `NoSuchMethodError`/0 `JNI DETECTED ERROR`/0 `SIGABRT`/0 `SIGSEGV`；dex 与设备 stock 差仅 builder 代码体 13→6 code units）；
**dismiss-listener 点击回调闭环未在真机证实**（headless weston 无输入注入）；设备已恢复 stock `f5f765df…`、无残留。

```bash
# 1) 在 /tmp 干净树重建分支（base = 上游 master 2db81583）
git clone --no-hardlinks <pristine-atl> /tmp/atl-383-push && cd /tmp/atl-383-push
git checkout -b feat/alertdialog-builder-setondismiss 2db81583224fa23503ef38ada9dcc25340a5652a
git am /home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr383/0001-alertdialog-builder-setondismiss.patch
# 2) force-push（author 已人工确认 message 后再执行）
git push --force-with-lease git@gitlab.com:xiaquwan1001/android_translation_layer.git feat/alertdialog-builder-setondismiss
# 3) 更新描述
curl -sS -X PUT -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/383" \
  --data-urlencode "description@/home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr383/MR-DESCRIPTION.reworked.md" \
  | jq '{iid,sha,draft,detailed_merge_status,changes_count}'
# 4) 回读判据：sha == 新 commit；description 与本地逐字节相等；pipeline 新 sha success；changes_count=1
```

**是否 non-Draft（建议，不执行）**：建议**可以转 ready**（+5/−0 功能、构建/javap 已过、arm64 真机 dialog-path PASS、fork CI 绿、master 未漂移），
但**前提**是作者接受「dismiss-listener 点击回调闭环未在真机证实」的边界（描述已明写 `Listener callback on click is not verified on device`）。
若作者希望等 `!379` 一起，则保留 Draft 并在描述里已写 `Related: ... !379`。
（注：commit message 仍须作者人工逐字确认，见 §0 第 1 条。）
转 ready 命令（待放行，二选一）：

```bash
# 去掉标题里的 "Draft: " 前缀
curl -sS -X PUT -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/383" \
  --data-urlencode "title=api-impl: add AlertDialog.Builder.setOnDismissListener" | jq '.title,.draft'
```

## 2. `!373`（非 Draft；resolve 3 条 resolvable 线程 + 可选描述去本机路径）

- resolve 命令见 `mr373/thread-replies.md`（两条 discussion：`5757f6e9...`、`c77471c4...`）。
- 描述改稿 `mr373/MR-DESCRIPTION.reworked.md`（去本机路径、无表格，gate rc=0 WARN=1）：

```bash
curl -sS -X PUT -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/373" \
  --data-urlencode "description@/home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr373/MR-DESCRIPTION.reworked.md" \
  | jq '{iid,sha,description_len:(.description|length)}'
```

## 3. `!374`（非 Draft；commit message 短文化 + 可选回帖）

```bash
# 重建 + force-push（先人工逐字确认 message）
cd /tmp && git clone --no-hardlinks <pristine-atl> atl-374-push && cd atl-374-push
git checkout -b fix/compose-missing-stubs 2db81583224fa23503ef38ada9dcc25340a5652a
git am /home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr374/0001-compose-missing-stubs.patch
git push --force-with-lease git@gitlab.com:xiaquwan1001/android_translation_layer.git fix/compose-missing-stubs
# 回帖（草稿 mr374/thread-reply.md；note 4521406221 非 resolvable，直接 POST notes）
curl -sS -X POST -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  --data-urlencode "body@/home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr374/thread-reply.md" \
  "$API/merge_requests/374/notes" | jq '.id'
```

## 4. `!375`（非 Draft；commit message 短文化 + 回帖 + resolve 线程）

```bash
cd /tmp && git clone --no-hardlinks <pristine-atl> atl-375-push && cd atl-375-push
git checkout -b fix/openxr-null-guards 2db81583224fa23503ef38ada9dcc25340a5652a
git am /home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr375/0001-openxr-fail-cleanly.patch
git push --force-with-lease git@gitlab.com:xiaquwan1001/android_translation_layer.git fix/openxr-null-guards
# 回帖到维护者线程（草稿 mr375/thread-reply.md）
curl -sS -X POST -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  --data-urlencode "body@/home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr375/thread-reply.md" \
  "$API/merge_requests/375/discussions/77d57c9d93f1c0ebf8c1cb9f5cfe08207e8b6b9b/notes" | jq '.id'
# resolve（见 mr375/resolve-thread.md）
curl -sS -X PUT -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  "$API/merge_requests/375/discussions/77d57c9d93f1c0ebf8c1cb9f5cfe08207e8b6b9b?resolved=true" | jq '.notes[0].resolved'
```

## 5. `!376`（非 Draft；commit message 短文化，无评论）

```bash
cd /tmp && git clone --no-hardlinks <pristine-atl> atl-376-push && cd atl-376-push
git checkout -b fix/fragment-activity-created 2db81583224fa23503ef38ada9dcc25340a5652a
git am /home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr376/0001-fragment-activity-created.patch
git push --force-with-lease git@gitlab.com:xiaquwan1001/android_translation_layer.git fix/fragment-activity-created
```

## 6. `!379`（Draft；两条 commit message 短文化 + 描述改稿 + 可选评论）

```bash
# 人工逐字确认两条 message 后重建两条 commit 再 force-push
cd /tmp && git clone --no-hardlinks <pristine-atl> atl-379-push && cd atl-379-push
git checkout -b feat/webview-js-dialogs 2db81583224fa23503ef38ada9dcc25340a5652a
git am /home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr379/0001-webchrome-js-dialog-callbacks.patch \
       /home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr379/0002-wait-for-async-jsresult.patch
git push --force-with-lease git@gitlab.com:xiaquwan1001/android_translation_layer.git feat/webview-js-dialogs
# 描述改稿（含嵌套 GMainLoop 显式提问 / !377 教训 / !383 已获真机 dialog-path 证据但点击未证实 / 与 !383 互链）
curl -sS -X PUT -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/379" \
  --data-urlencode "description@/home/xuqianhui/y700-elden/atl/drafts/atl-open-mrs-rework-20261226/mr379/MR-DESCRIPTION.reworked.md" \
  | jq '{iid,sha,description_len:(.description|length)}'
# 可选：一条短评论把问题顶到时间线（不是必须）
curl -sS -X POST -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  --data-urlencode "body=Updated the description: before this leaves draft I would like your call on the nested GMainLoop wait (same pattern as the closed !377) and on the 30 s timeout.

Assisted-by: pi coding agent (LLM)" \
  "$API/merge_requests/379/notes" | jq '.id'
```

**不执行**：`!379` 的 Draft 状态保持不变；等维护者答复嵌套 loop 后再决定是否转 ready。

## 7. `!368` / `!369`（无动作）

复核记录见 `mr368/README.md`、`mr369/README.md`：无代码/文案/线程整改，**不建议任何外发动作**。

## 8. 回读清单（每次外发后）

```bash
for i in 368 369 373 374 375 376 379 383; do
  curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/$i" \
    | jq -r '"!\(.iid) state=\(.state) draft=\(.draft) sha=\(.sha[0:8]) merge=\(.detailed_merge_status) blocking=\(.blocking_discussions_resolved)"'
done
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/373/discussions?per_page=100" \
  | jq -r '.[] | select(any(.notes[]; .resolvable==true)) | "disc=\(.id) resolved=\(.notes[0].resolved)"'
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" "$API/merge_requests/375/discussions?per_page=100" \
  | jq -r '.[] | select(any(.notes[]; .resolvable==true)) | "disc=\(.id) resolved=\(.notes[0].resolved)"'
```
