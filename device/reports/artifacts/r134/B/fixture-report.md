# D10 通信巡检 — 机械读数骨架（2026-12-19T03:51:19Z 现查；窗口 since `2026-12-07T04:10:19Z`）

> 本文件由 `scripts/comm-monitor.py` 生成：**只有读数与原始字段，结论判断归 agent**。
> `--fixture out/comm-monitor-20261219/fixture-demo`：离线读数，不是现网。

## 0. 一页读数表

| 面 | status | 读数 |
|---|---|---|
| 面 1 USTC 三箱 | `ok` | 窗内 4（{'INBOX': 3, 'Sent Items': 1}），Sent 1，我方在 To/Cc 可动作 2，To/Cc=fixture |
| 面 2 gitlab.gnome.org | `ok` | 9 对象，changed=['phosh#1165']；组级 issues/MRs=0/0；token=fixture |
| 面 3 salsa.debian.org | `ok` | 3 对象，changed=[]；组级 issues/MRs=0/0；token=fixture |
| 面 4 gitlab.com / GitHub | `ok` | 3 gitlab 对象 + 2 GitHub 对象，changed=[]；mobian1 issues/MRs=0/0 |
| 面 5 lore 在飞线程 | `ok` | 7 线程，新件 []，缩水 [] |
| 面 6 bot-review 全树 | `attention` | rc=3（fixture），小结：71 个目标，未核 0，未投递 23（自述没投过，不计入未核），机器人结论 129 条（未处理 3：High 0 / Medium 3 / Low 0） |
| 面 7 fd.o wayland-protocols #343 | `ok` | #343 notes=4（human 3 / system 1），窗内新 note [3]，末条=2026-12-08T20:18:36Z@FredFunk |

## 1. 逐面原始字段

### 面 1 USTC 三箱（`mail`）

```json
{
 "face": "mail",
 "status": "ok",
 "errors": [],
 "notes": [
  "窗口 = 投递面优先（mailctl SINCE/INTERNALDATE 口径）；Date: 头仅作辅助注记（date_in_window/stale_date），不再按它丢行；seq = mailctl id"
 ],
 "to_cc_source": "fixture",
 "rows_total": 4,
 "window_count": 4,
 "window_by_mailbox": {
  "INBOX": 3,
  "Sent Items": 1
 },
 "sent_window_count": 1,
 "actionable": [
  {
   "mailbox": "INBOX",
   "seq": "100",
   "date": "Mon, 07 Dec 2026 04:18:14 +0000",
   "frm": "linux-fsdevel+help@vger.kernel.org",
   "subject": "Confirm subscription",
   "message_id": "<a@b>",
   "from_self": false,
   "self_in_to_cc": true,
   "actionable": true,
   "date_in_window": true,
   "stale_date": false
  },
  {
   "mailbox": "INBOX",
   "seq": "101",
   "date": "Mon, 07 Dec 2026 03:00:00 +0000",
   "frm": "old@example.org",
   "subject": "before window",
   "message_id": "<c@d>",
   "from_self": false,
   "self_in_to_cc": true,
   "actionable": true,
   "date_in_window": false,
   "stale_date": true
  }
 ],
 "window": [
  {
   "mailbox": "INBOX",
   "seq": "100",
   "date": "Mon, 07 Dec 2026 04:18:14 +0000",
   "frm": "linux-fsdevel+help@vger.kernel.org",
   "subject": "Confirm subscription",
   "message_id": "<a@b>",
   "from_self": false,
   "self_in_to_cc": true,
   "actionable": true,
   "date_in_window": true,
   "stale_date": false
  },
  {
   "mailbox": "INBOX",
   "seq": "101",
   "date": "Mon, 07 Dec 2026 03:00:00 +0000",
   "frm": "old@example.org",
   "subject": "before window",
   "message_id": "<c@d>",
   "from_self": false,
   "self_in_to_cc": true,
   "actionable": true,
   "date_in_window": false,
   "stale_date": true
  },
  {
   "mailbox": "INBOX",
   "seq": "102",
   "date": "Mon, 07 Dec 2026 05:00:00 +0000",
   "frm": "list@vger.kernel.org",
   "subject": "third-party thread",
   "message_id": "<e@f>",
   "from_self": false,
   "self_in_to_cc": false,
   "actionable": false,
   "date_in_window": true,
   "stale_date": false
  },
  {
   "mailbox": "Sent Items",
   "seq": "7",
   "date": "Mon, 07 Dec 2026 05:22:24 +0000",
   "frm": "xiaqinghuan@mail.ustc.edu.cn",
   "subject": "[PATCH v4] x",
   "message_id": "<g@h>",
   "from_self": true,
   "self_in_to_cc": false,
   "actionable": false,
   "date_in_window": true,
   "stale_date": false
  }
 ],
 "undated_dropped": []
}
```

### 面 2 gitlab.gnome.org（`gitlab`）

```json
{
 "face": "gitlab",
 "status": "ok",
 "errors": [],
 "notes": [
  "单对象走列表端点 iids[]=；判 MR 可合性必须带 token（匿名读数不可用）"
 ],
 "token_source": "fixture",
 "group": {
  "issues": {
   "count": 0,
   "items": []
  },
  "merge_requests": {
   "count": 0,
   "items": []
  }
 },
 "objects": {
  "phosh!2018": {
   "state": "opened",
   "updated_at": "2026-12-07T03:51:13.524Z",
   "notes": 0,
   "title": "t",
   "detailed_merge_status": "mergeable",
   "changed": false
  },
  "phosh#1165": {
   "state": "opened",
   "updated_at": "2026-12-07T05:00:00.000Z",
   "notes": 6,
   "title": "t",
   "changed": true
  },
  "phosh#1329": {
   "state": "opened",
   "updated_at": "2026-12-03T05:01:19.560Z",
   "notes": 8,
   "title": "t",
   "changed": false
  },
  "phoc#125": {
   "state": "opened",
   "updated_at": "2026-11-28T09:42:12.077Z",
   "notes": 13,
   "title": "t",
   "changed": false
  },
  "phoc!829": {
   "state": "opened",
   "updated_at": "2026-11-28T09:42:08.756Z",
   "notes": 2,
   "title": "t",
   "changed": false
  },
  "stevia!348": {
   "state": "merged",
   "updated_at": "2026-12-04T07:46:39.853Z",
   "notes": 1,
   "title": "t",
   "changed": false
  },
  "gmobile!131": {
   "state": "merged",
   "updated_at": "2026-11-30T14:52:41.922Z",
   "notes": 7,
   "title": "t",
   "changed": false
  },
  "p-m-s#26": {
   "state": "opened",
   "updated_at": "2026-11-30T23:48:37.802Z",
   "notes": 9,
   "title": "t",
   "changed": false
  },
  "p-m-s#143": {
   "state": "closed",
   "updated_at": "2026-11-30T14:49:53.282Z",
   "notes": 1,
   "title": "t",
   "changed": false
  }
 },
 "changed": [
  "phosh#1165"
 ],
 "object_count": 9
}
```

### 面 3 salsa.debian.org（`salsa`）

```json
{
 "face": "salsa",
 "status": "ok",
 "errors": [],
 "notes": [
  "组级 + 逐对象 issues（qcom-linux#61/#62、packaging-tools#3）"
 ],
 "token_source": "fixture",
 "group": {
  "issues": {
   "count": 0,
   "items": []
  },
  "merge_requests": {
   "count": 0,
   "items": []
  }
 },
 "objects": {
  "qcom-linux#61": {
   "state": "opened",
   "updated_at": "2026-12-03T03:18:25.977Z",
   "notes": 2,
   "title": "t",
   "changed": false
  },
  "qcom-linux#62": {
   "state": "opened",
   "updated_at": "2026-12-03T13:05:18.129Z",
   "notes": 2,
   "title": "t",
   "changed": false
  },
  "packaging-tools#3": {
   "state": "opened",
   "updated_at": "2026-12-04T04:07:10.188Z",
   "notes": 0,
   "title": "t",
   "changed": false
  }
 },
 "changed": [],
 "object_count": 3
}
```

### 面 4 gitlab.com / GitHub（`forge`）

```json
{
 "face": "forge",
 "status": "ok",
 "errors": [],
 "notes": [
  "gitlab.com mobian1 + ATL；GitHub droidloom / hexagonrpc（末条评论另取一次）"
 ],
 "token_source": "fixture",
 "gitlab_group": {
  "issues": {
   "count": 0,
   "items": []
  },
  "merge_requests": {
   "count": 0,
   "items": []
  }
 },
 "gitlab_objects": {
  "droid-juicer!46": {
   "state": "opened",
   "updated_at": "2026-12-03T13:57:37.646Z",
   "notes": 1,
   "title": "t",
   "changed": false
  },
  "ATL!368": {
   "state": "opened",
   "updated_at": "2026-12-06T11:13:24.795Z",
   "notes": 0,
   "title": "t",
   "changed": false
  },
  "ATL!369": {
   "state": "opened",
   "updated_at": "2026-12-06T11:19:34.116Z",
   "notes": 0,
   "title": "t",
   "changed": false
  }
 },
 "github": {
  "droidloom#106": {
   "state": "open",
   "comments": 1,
   "updated_at": "2026-12-07T12:15:50Z",
   "title": "t",
   "last_comment": {
    "user": "xiaquwan1001",
    "created_at": "2026-12-07T12:15:50Z"
   }
  },
  "hexagonrpc#31": {
   "state": "open",
   "comments": 0,
   "updated_at": "2026-11-29T00:26:47Z",
   "title": "t"
  }
 },
 "changed": []
}
```

### 面 5 lore 在飞线程（`lore`）

```json
{
 "face": "lore",
 "status": "ok",
 "errors": [],
 "notes": [
  "只看 /t.mbox.gz 字节数（gzip ⇒ 不解压，msgs=0 是已知假象）；UA=git/2.53.0"
 ],
 "watch_file": null,
 "rows": [
  {
   "name": "wcn7861-v2",
   "msgid": "20261205050048.2994538-1-x@mail.ustc.edu.cn",
   "last_bytes": 23527,
   "http": 200,
   "bytes": 23527,
   "delta": 0,
   "new": false
  },
  {
   "name": "m8-mdss-v6",
   "msgid": "20261202090933.3989092-1-x@mail.ustc.edu.cn",
   "last_bytes": 11802,
   "http": 200,
   "bytes": 11802,
   "delta": 0,
   "new": false
  },
  {
   "name": "elden-dts-v10",
   "msgid": "20261126052057.1544590-1-x@mail.ustc.edu.cn",
   "last_bytes": 14092,
   "http": 200,
   "bytes": 14092,
   "delta": 0,
   "new": false
  },
  {
   "name": "elden-dts-v10-delta",
   "msgid": "20261206140441.3420706-1-x@mail.ustc.edu.cn",
   "last_bytes": 8079,
   "http": 200,
   "bytes": 8079,
   "delta": 0,
   "new": false
  },
  {
   "name": "m11-pstore-v1",
   "msgid": "20261116040049.434247-1-x@mail.ustc.edu.cn",
   "last_bytes": 11276,
   "http": 200,
   "bytes": 11276,
   "delta": 0,
   "new": false
  },
  {
   "name": "battmgr-a2-v3",
   "msgid": "179591275081.1950356.3705166610865085128@mail.ustc.edu.cn",
   "last_bytes": 135325,
   "http": 200,
   "bytes": 135325,
   "delta": 0,
   "new": false
  },
  {
   "name": "m2-p3-dpu-gamma-v2",
   "msgid": "20261117052046.32092-1-x@mail.ustc.edu.cn",
   "last_bytes": 5628,
   "http": 200,
   "bytes": 5628,
   "delta": 0,
   "new": false
  }
 ],
 "thread_count": 7,
 "new_items": [],
 "shrunk_items": []
}
```

### 面 6 bot-review 全树（`botreview`）

```json
{
 "face": "botreview",
 "status": "attention",
 "errors": [],
 "notes": [
  "rc 原样带出：0=全绿 1=未处理 High 3=未处理 Medium/Low 2=扫描不完整",
  "sent-mids 归属缓存用临时副本：bot-review-check.py 会追加写它，不能污染仓内台账"
 ],
 "mode": "fixture",
 "rc": 3,
 "summary": "小结：71 个目标，未核 0，未投递 23（自述没投过，不计入未核），机器人结论 129 条（未处理 3：High 0 / Medium 3 / Low 0）"
}
```

### 面 7 fd.o wayland-protocols #343（`fdowp`）

```json
{
 "face": "fdowp",
 "status": "ok",
 "errors": [],
 "notes": [
  "fd.o wayland/wayland-protocols #343（项目 2891）：有 PAT 走 REST v4 GET，无 PAT 回退匿名 GraphQL GET；只读，不发任何东西"
 ],
 "token_source": "fixture",
 "source": "fixture",
 "issue": {
  "iid": "343",
  "title": "t",
  "state": "opened",
  "updated_at": "2026-12-08T20:18:36.000Z",
  "user_notes_count": 3
 },
 "total_notes": 4,
 "system_notes": 1,
 "human_notes": 3,
 "last_note": {
  "id": 3,
  "author": "FredFunk",
  "created_at": "2026-12-08T20:18:36Z"
 },
 "new_notes": [
  {
   "id": 3,
   "author": "FredFunk",
   "created_at": "2026-12-08T20:18:36Z"
  }
 ],
 "changed": true,
 "items": [
  {
   "id": 1,
   "author": "agx",
   "created_at": "2026-11-30T07:52:53Z",
   "system": false,
   "body_head": "a"
  },
  {
   "id": 4,
   "author": "xuqianhui",
   "created_at": "2026-12-04T06:31:08Z",
   "system": true,
   "body_head": "changed the description"
  },
  {
   "id": 2,
   "author": "xuqianhui",
   "created_at": "2026-12-04T09:11:15Z",
   "system": false,
   "body_head": "b"
  },
  {
   "id": 3,
   "author": "FredFunk",
   "created_at": "2026-12-08T20:18:36Z",
   "system": false,
   "body_head": "c"
  }
 ]
}
```

