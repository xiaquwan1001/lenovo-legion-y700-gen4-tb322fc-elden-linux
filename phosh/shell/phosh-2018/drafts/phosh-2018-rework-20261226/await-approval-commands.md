# phosh!2018 rework — 待用户放行外发命令（不执行）

> 状态：**未执行**。全部为本机待放行命令；push / MR 改 Draft+描述 / 评论回复都会改上游状态，必须先获用户明确放行。
> 工作树：`/tmp/phosh-2018-rework-20261226`（branch `rotation-suggestion-rework`，base `cff8ab46` main，head `b92b97a5`）。
> MR：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2018 （当前 head `7da0e3d7`，opened / 非 Draft）。
> **设备证据（2026-12-26，head `b92b97a5` 已上机）**：自动阶段 **7/7 PASS**（基线 / 传感器建议 hold+expire / 建议接受 / 全屏 inhibit / 关闭恢复 / phosh 进程唯一 / critical=0）、`RESULT=PASS` rc=0；恢复 stock **8/8 项校验通过**（stock sha `8f6dc44b…`、pids=1、divert=0、hold=0、debugenv=0、无残留件、greetd active、orientation-lock 复原 true）。**未上机**：物理旋转（人工转机身）、真实触摸 tap；**未证实**：锁屏/overview/竖屏全屏/maximized/SENSOR 档 inhibit 边界、切换瞬间一帧抖动、方向滞后。详见 `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md`，原始产物 `phosh/reports/artifacts/phosh-2018-rework-device-20261226/`（`summary.txt`、`journal.txt`、`restore-verification.txt`）。
> **receipt 时效**：本轮 preflight receipt 已落盘（`receipt-mr2018.json` / `receipt-note2975580-reply.json`，TTL 4 h）；**TTL 外发前必须重跑 preflight**（命令见 §4），过期 receipt 不得用于发送。

## 1. 推送 fork 分支（力推替换 MR head）

```bash
cd /tmp/phosh-2018-rework-20261226
git fetch fork rotation-suggestion
git push --force-with-lease=rotation-suggestion:7da0e3d7a5358367fba1fb758541858823c55b98 \
  fork rotation-suggestion-rework:rotation-suggestion
```

（备选：若不想力推，可 `git push fork rotation-suggestion-rework:rotation-suggestion-rework`，随后在 MR 改 source branch；仍需放行。）

## 2. 转 Draft + 更新描述（GitLab API，token 不打印）

```bash
cd /home/xuqianhui/y700-elden
python3 - <<'PY'
import importlib.util, urllib.request, json
spec = importlib.util.spec_from_file_location('uw', 'upstream/scripts/upstream-watch.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
tok = m.TokenStore().get(m.gitlab_token_keys('gitlab.gnome.org'))
body = open('phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/mr-description-draft.md').read()
payload = json.dumps({'title': 'Draft: rotation-manager: add a sensor-suggest mode',
                      'description': body}).encode()
req = urllib.request.Request(
    'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2018',
    data=payload, method='PUT',
    headers={'PRIVATE-TOKEN': tok, 'Content-Type': 'application/json'})
op = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with op.open(req, timeout=30) as r:
    d = json.load(r)
print(d['web_url'], 'draft=', d.get('draft'), 'title=', d['title'])
PY
```

## 3. 发 note 2975580 简短英文回复（可选；同一门禁）

```bash
cd /home/xuqianhui/y700-elden
python3 - <<'PY'
import importlib.util, urllib.request, json, urllib.parse
spec = importlib.util.spec_from_file_location('uw', 'upstream/scripts/upstream-watch.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
tok = m.TokenStore().get(m.gitlab_token_keys('gitlab.gnome.org'))
body = open('phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/note-2975580-reply-draft.md').read()
payload = urllib.parse.urlencode({'body': body}).encode()
req = urllib.request.Request(
    'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2018/notes',
    data=payload, method='POST',
    headers={'PRIVATE-TOKEN': tok, 'Content-Type': 'application/x-www-form-urlencoded'})
op = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with op.open(req, timeout=30) as r:
    d = json.load(r)
print('note_id=', d['id'])
PY
```

## 4. gate preflight（2026-12-26 重跑，`--offline`，receipt 已落盘，TTL 4 h）

MR 描述草稿 preflight：

```bash
cd /home/xuqianhui/y700-elden
upstream-gate check \
  --draft phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/mr-description-draft.md \
  --channel gitlab --kind mr --repo World/Phosh/phosh --issue 1165 \
  --offline --exit-style cpg \
  --receipt-file phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/receipt-mr2018.json \
  --placement "rotation: phosh rotation manager and shell suggestion policy" \
  --motivation "rotated phone can be turned back with an on-screen rotate button like Android" \
  --reuse "existing rotation manager mode, layer surface button and shell policy patterns in src/" \
  --changes "rotation manager sensor-suggest mode, rotate button and shell suggestion-inhibited driver" \
  --env "phosh fork branch rotation-suggestion-rework on main cff8ab46, chroot arm64 build; on-device TB322FC tablet kernel 7.4.0-rc6" \
  --repro "enable sensor-suggest, rotate device; landscape fullscreen app sets suggestion-inhibited; on-device 7/7 scripted checks pass with sensor input injected via gdb" \
  --files-changed 15 --topic-count 1 \
  --files-changed-list /tmp/phosh-2018-rework-files.txt --reviewed-by xuqianhui
```

结果：`rc=1 (FAIL=2 WARN=1 SKIP=2)` — FAIL 仅 `U4`（缺 `--dedup-evidence`）与 `U20`（随 U4 连带）；WARN 仅 `U11 files-changed=15 > 10`；SKIP = `U6`/`U12`（离线）。其余 PASS：U1/U2/U3/U5/U7（22 行 / 1191 字符）/U8（real-device）/U9/U10（Signed-off-by + `Closes #1165`）/U11 单主题/U13/U14/U15/U16/U17/U18/U19/U26。receipt：`receipt-mr2018.json`（TTL 4 h）。

`upstream-gate dedup` 2026-12-26 重跑仍失败（如实记）：

```
$ upstream-gate dedup --forge gitlab --repo World/Phosh/phosh \
    --keywords "rotation,sensor-suggest,rotate button" --out /tmp/phosh-2018-rework-dedup.json
glab api failed: {"error":"404 Not Found"}glab: HTTP 404   (rc=2)
```

- 加 `GITLAB_HOST=gitlab.gnome.org` 同样 404；同机 `glab api --hostname gitlab.gnome.org projects/World%2FPhosh%2Fphosh` **能**读回项目（id 16747），但 `/projects/:id/search` 404。
- 现态口径：`glab auth status` 无 `gitlab.gnome.org` 条目（上游读用 `upstream-watch.py` 的 TokenStore），dedup 证据因此未产出；**404 是 search 端点鉴权还是端点不可用，未证实**（未在本轮排查，属工具面，不动本主题外的脚本）。
- 影响：U4/U20 仍红，U4 所需的文件级查重证据（`files_fetched` + `pulls[].files[]`）本轮未取得；旧 receipt `phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/receipt-mr2018.json` 的 U4 PASS（21 hits / attach MR !2018）已过期（2026-12-24T12:08Z），不能直接沿用。发前要么修好 dedup，要么在放行时显式接受 U4/U20 未过（放行时由用户裁定）。

回复草稿 preflight：

```bash
cd /home/xuqianhui/y700-elden
upstream-gate check \
  --draft phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/note-2975580-reply-draft.md \
  --channel gitlab --kind reply --repo World/Phosh/phosh \
  --offline --exit-style cpg \
  --receipt-file phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/receipt-note2975580-reply.json \
  --placement "MR !2018: reply in note 2975580 thread on rework status and open default question" \
  --motivation "keep the lock-screen default question open while making the MR easier to review" \
  --reuse "existing suggestion-inhibited property and shell policy hook" \
  --env "phosh fork branch rotation-suggestion-rework, on-device TB322FC tablet kernel 7.4.0-rc6" \
  --reviewed-by xuqianhui
```

结果：`rc=1 (FAIL=1 WARN=0 SKIP=3)` — FAIL 仅 `U4`（同上）；SKIP = `U6`/`U12`（离线）、`U13`（`scripts/mail-style-audit.py` 路径已随分仓迁移失效，回帖风格后端缺）；其余 PASS：U1/U2/U3/U5/U7（10 行 / 655 字符）/U8（url + real-device）/U9/U10（Signed-off-by）/U11/U15/U16/U17/U19/U21/U26。receipt：`receipt-note2975580-reply.json`（TTL 4 h）。

## 5. 发后记录（放行并实际发送后执行）

- 按旧例写 receipt/回读并更新 upstream-gate 台账（本轮未做，因未外发）。
- 回读 MR：`GET /projects/16747/merge_requests/2018` 确认 `draft=true`、description 与草稿一致、head sha = 推送后 sha。
- 回读评论：用 `--posted-body` 校验实际发出正文与草稿一致（U22）。
- 校验 receipt：`upstream-gate verify --receipt phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/receipt-mr2018.json`（仓根跑，receipt 里的 `draft` 是仓根相对路径）。当前会报 `[FAIL] U22 receipt rc=1 不是 0` ——这是 U4/U20 红的连带，**修好 dedup 重跑至 rc=0 后再 verify**；本轮两份 receipt 的 `draft_sha256` 均与当前草稿一致（mr：18 PASS / 1 WARN / 2 FAIL / 2 SKIP；reply：16 PASS / 0 WARN / 1 FAIL / 3 SKIP）。
