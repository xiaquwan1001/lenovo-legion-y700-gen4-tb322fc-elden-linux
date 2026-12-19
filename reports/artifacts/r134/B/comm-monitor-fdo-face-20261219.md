# comm-monitor 新增 fd.o wayland-protocols 面（`fdowp`）— 2026-12-19

- 轮次 / lane：r134 lane B（`COMM-MONITOR-FDO-FACE`）
- 触发：`TASKS/next/T85.md` r69 段「监控面缺口（必须补）」——`scripts/comm-monitor.py` 的 `FACES` 只有
  mail/gitlab/salsa/forge/lore/botreview，不含 fd.o `wayland/wayland-protocols` #343，导致 Fred Funk 2026-12-08 的贴子
  在 r68/r69 窗口内漏分诊。
- 本轮性质：**只读 + 只写本地文件，零外发**：只做只读 HTTP GET（REST v4 GET 与 GraphQL GET `?query=`），
  **没有任何 POST/PUT/评论/发信/push/MR 操作**，未碰设备。
- 写面：`scripts/comm-monitor.py`、`out/comm-monitor-20261219/**`、本报告、`reports/artifacts/r134/B/**`。
  未改 `TASKS/**`、`INDEX.md`、`PITFALLS/**`、`versions/**`、`AGENTS.md`。

---

## 1. 新面设计（`fdowp`）

面名：`fdowp`（`FACES` 第 7 项；fixture 文件名 `fdowp.json`）。

| 项 | 设计 |
|---|---|
| 数据源 | fd.o GitLab `wayland/wayland-protocols` issue **#343**（项目 id 2891）的 issue 元数据与 notes |
| 主路径（有 PAT） | `GET https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343` + `GET .../notes?per_page=100&sort=asc&page=N`（`PRIVATE-TOKEN` 取自 `token_for("gitlab.freedesktop.org", ["GITLAB_TOKEN_FREEDESKTOP"])`：env → `~/.config/pi-auto/tokens.env` → secret-tool）。REST notes 匿名 **401**（见 t85 报告），所以有 PAT 时才走 REST。 |
| 回退路径（无 PAT / REST 失败） | **匿名 GraphQL 只读查询，走 HTTP GET**：`GET https://gitlab.freedesktop.org/api/graphql?query=...`（`project(fullPath:"wayland/wayland-protocols"){workItems(iid:"343"){nodes{... widgets{... on WorkItemWidgetNotes{discussions{notes{...}}}}}}}`，注意 `workItem(iid:)` 不存在、必须 `workItems(iid:)`；口径见 `archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md` §0）。**没有 POST**。 |
| 超时 | 复用 `http_json(..., timeout=FDOWP_TIMEOUT)`，`FDOWP_TIMEOUT = HTTP_TIMEOUT`（25 s）；REST notes 分页最多 5 页（500 条）。 |
| 错误语义 | **不静默 0**：HTTP/解析/GraphQL errors/空 notes（0 条）/只有 system note 都抛错 → `status="error"` + `errors[]` 非空；单面异常不拖垮其它面（`collect_faces` 既有兜底，脚本 rc 仍 0）。 |
| 输出字段 | `issue{iid,title,state,updated_at,user_notes_count}`、`source`（`rest-v4+pat` / `graphql-get-anon` / `graphql-get+pat` / `fixture`）、`token_source`、`total_notes`、`human_notes`、`system_notes`、`last_note{id,author,created_at}`（非 system 末条）、`new_notes[]`（`created_at >= since` 的非 system note）、`changed`（有新 note 或 issue `updated_at >= since`）、`items[]`（每条含 id/author/created_at/system/body_head 200 字）。 |
| 报告接入 | `FACE_LABEL["fdowp"] = "面 7 fd.o wayland-protocols #343"`；`face_digest` 输出 notes 计数 / 窗内新 note id / 末条时间与作者；`render_report` 自动生成 §0 第 7 行与原始字段 JSON 块。 |
| 改动范围 | 仅新增常量/`collect_fdowp`/`_fdowp_*`、`FACES`/`FACE_LABEL`/`face_digest`/`collect_faces` 各一行接入，以及自检 fixture 与断言；**未改其它 face 的采集逻辑**。 |

`fdowp` fixture 形状（`--fixture DIR/fdowp.json`；与 selftest 一致）：

```json
{
  "issue": {"iid": "343", "title": "t", "state": "opened",
            "updated_at": "2026-12-08T20:18:36.000Z", "user_notes_count": 3},
  "notes": [
    {"id": 1, "author": {"username": "agx"}, "created_at": "2026-11-30T07:52:53Z",
     "system": false, "body": "a"},
    {"id": 4, "author": {"username": "xuqianhui"}, "created_at": "2026-12-04T06:31:08Z",
     "system": true, "body": "changed the description"},
    {"id": 2, "author": {"username": "xuqianhui"}, "created_at": "2026-12-04T09:11:15Z",
     "system": false, "body": "b"},
    {"id": 3, "author": {"username": "FredFunk"}, "created_at": "2026-12-08T20:18:36Z",
     "system": false, "body": "c"}
  ]
}
```

（`_fdowp_notes` 同时接受 REST/GraphQL 原始字段 `author:{username}`、`created_at`/`createdAt`、gid 形式 id 并去重排序。）

---

## 2. selftest 读数与阴性对照（离线 fixture）

命令（原始输出存 `out/comm-monitor-20261219/selftest.txt`）：

```
$ python3 scripts/comm-monitor.py --selftest
```

读数：**`selftest: 8/8 通过`，rc=0**（7 项正例/既有守卫 + 2 条阴性对照中的 fdowp 断言并入阴性2，总数保持 doctor §57 期望的 8/8）：

- `[PASS] ① 七面齐全且没有被判 error（botreview rc=3=attention）；fdowp #343 notes 4（human 3/system 1），窗内新=[3 FredFunk]，末条=newest`
  — fdowp 阳性 fixture：`total_notes=4`、`human_notes=3`、`system_notes=1`、`last_note=FredFunk@2026-12-08T20:18:36Z`、`new_notes=[3]`、`changed=True`；system note（id=4）被排除出人类末条/新 note。
- `[PASS] ②`-`⑥` 既有 mail/gitlab/lore/botreview/报告骨架断言全部保持通过（报告 §0 现为七行、七个 json 块）。
- `[PASS] 阴性1 lore 字节 +7 ⇒ new_items 命中且 delta=7（rc 仍 0）`（既有阴性对照保留）。
- **阴性对照（fdowp 空 notes）**：`[PASS] 阴性2 单面 error 只污染该面 + fdowp 空 notes ⇒ status=error（不得静默 0 假绿；rc 仍 0）`
  — 读数 `statuses={'mail': 'ok', 'gitlab': 'error', 'salsa': 'ok', 'forge': 'ok', 'lore': 'ok', 'botreview': 'attention', 'fdowp': 'error'}`、`fdowp_errors=['notes 为空（0 条）—— 不静默当 0，按 error']`、`total_notes is None`。
- 另存独立空 fixture 演示：`out/comm-monitor-20261219/fixture-neg3.json`（目录 `fixture-neg3-empty-fdowp/`，fdowp `notes: []`）⇒
  `fdowp status=error errors=['notes 为空（0 条）—— 不静默当 0，按 error'] total=None`，**非假绿**。
- 离线 `--fixture` 全链路演示：`out/comm-monitor-20261219/fixture-demo.json` / `fixture-report.md`（§0 表含面 7 行）。
- `scripts/doctor/57-comm-monitor.sh` 现查：A1 ok、A2 `--selftest 8/8 绿` ok、A3 ok、A4 只读无外发通道 ok（rc=0）。

原始 selftest 输出：

```text
[PASS] ① 七面齐全且没有被判 error（botreview rc=3=attention）；fdowp #343 notes 4（human 3/system 1），窗内新=[3 FredFunk]，末条=newest — statuses={'mail': 'ok', 'gitlab': 'ok', 'salsa': 'ok', 'forge': 'ok', 'lore': 'ok', 'botreview': 'attention', 'fdowp': 'ok'} fdowp total=4 human=3 last={'id': 3, 'author': 'FredFunk', 'created_at': '2026-12-08T20:18:36Z'} new=[3]
[PASS] ② mail 窗口 4 封（投递面优先：seq101 Date 旧仍计入）/ 可动作 2（100+101 都 To 我）/ Sent 1 — window=4 actionable=['100', '101'] sent=1 stale101=[{'mailbox': 'INBOX', 'seq': '101', 'date': 'Mon, 07 Dec 2026 03:00:00 +0000', 'frm': 'old@example.org', 'subject': 'before window', 'message_id': '<c@d>', 'from_self': False, 'self_in_to_cc': True, 'actionable': True, 'date_in_window': False, 'stale_date': True}]
[PASS] ③ gitlab 对象数=len(GITLAB_OBJECTS) 且 changed=[phosh#1165] — count=9 changed=['phosh#1165']
[PASS] ④ lore 7 线程、new_items=[]（字节数相同 = 零新件） — new=[]
[PASS] ⑤ botreview rc=3 原样带出且解析到「未处理 3」 — rc=3 status=attention
[PASS] ⑥ 报告骨架含 §0 七行 + 七面 json 块 — len=10138
[PASS] 阴性1 lore 字节 +7 ⇒ new_items 命中且 delta=7（rc 仍 0） — rc=0 new=['wcn7861-v2'] delta=7
[PASS] 阴性2 单面 error 只污染该面 + fdowp 空 notes ⇒ status=error（不得静默 0 假绿；rc 仍 0） — rc=0 statuses={'mail': 'ok', 'gitlab': 'error', 'salsa': 'ok', 'forge': 'ok', 'lore': 'ok', 'botreview': 'attention', 'fdowp': 'error'} fdowp_errors=['notes 为空（0 条）—— 不静默当 0，按 error']
selftest: 8/8 通过
```

---

## 3. live 只读读数（#343 现查；只读 GET）

采集方式：直接调用 `scripts/comm-monitor.py` 的 `collect_fdowp(since=2026-12-07T04:10:19Z)`（只发只读 GET，不跑其它面），
原始 JSON 存 `out/comm-monitor-20261219/fdowp-live.json`。

| 字段 | 读数 |
|---|---|
| status / source / token | `ok` / `rest-v4+pat` / `tokens.env:GITLAB_TOKEN_FREEDESKTOP` |
| issue | #343，`state=opened`，`user_notes_count=20`，`updated_at=2026-12-18T21:00:47.603Z`，title `Navigation/“back” intent on touchscreens: is there a protocol-level answer?` |
| notes 总数 | **21**（其中 **human 20**、**system 1**）——与 12-19 报告读数一致 |
| 最后一条 note | **id 3867715 / author `Quackdoc` / created_at `2026-12-18T21:00:47.587Z`** |
| 窗内（since 2026-12-07T04:10:19Z）新 note | 5 条：`3841524` FredFunk 2026-12-08T20:18:36.606Z（r69 曾漏分诊的那条）、`3842658` xuqianhui 12-09T06:02:06Z、`3842962` agx 12-09T09:08:34Z、`3843583` xuqianhui 12-09T13:18:47Z、`3867715` Quackdoc 12-18T21:00:47Z |
| changed | `true`；errors `[]` |

无 PAT 回退路径同样实跑（只读匿名 GET GraphQL，`out/comm-monitor-20261219/fdowp-live-graphql-anon.json`）：
`source=graphql-get-anon`，同样读到 **21 条（human 20 / system 1）**，末条 `3867715 Quackdoc 2026-12-18T21:00:47Z`，与 REST 一致。

> 说明：GraphQL 的 issue `state` 枚举是 `OPEN`（归一为 `open`），REST 是 `opened`；notes 计数与末条一致，不影响分诊。

---

## 4. 零外发 / 只读声明

- 本轮**零外发**：未对 fd.o / GNOME / 任何 GitLab 发 POST/PUT/PATCH/DELETE，未评论 issue、未改描述、未开 MR、未 push、未发任何邮件。
- 新代码只调用 `urllib.request.urlopen` 的默认 **GET**（`http_json` / `http_bytes` 既有只读件）；GraphQL 亦用 **GET `?query=`**，代码中没有 `data=` / POST 构造。
  `scripts/doctor/57-comm-monitor.sh` A4 已核：`ssh|fastboot|smtplib|sendmail` 命中 0；未触碰设备。

---

## 5. 产物清单

| 路径 | 说明 |
|---|---|
| `scripts/comm-monitor.py` | 新增 `fdowp` 面（常量、`_fdowp_rest/_fdowp_graphql/_fdowp_live/_fdowp_issue/_fdowp_notes/collect_fdowp`）、`FACES`/`FACE_LABEL`/`face_digest`/`collect_faces` 接入、selftest fixture + fdowp 阳性/空 fixture 阴性断言 |
| `out/comm-monitor-20261219/selftest.txt` | `--selftest` 原始输出（8/8 通过） |
| `out/comm-monitor-20261219/fdowp-live.json` | live REST+读取原始结果 |
| `out/comm-monitor-20261219/fdowp-live-graphql-anon.json` | 匿名 GraphQL GET 回退实跑结果 |
| `out/comm-monitor-20261219/fixture-demo/`、`fixture-demo.json`、`fixture-report.md` | `--fixture` 离线全链路演示（七面 + 报告骨架） |
| `out/comm-monitor-20261219/fixture-neg3-empty-fdowp/`、`fixture-neg3.json` | 空 fdowp notes 阴性对照原始输出（status=error） |
| `reports/artifacts/r134/B/` | 本轮证据副本 + gate 输出 |
| 本报告 | `reports/comm-monitor-fdo-face-20261219.md` |
