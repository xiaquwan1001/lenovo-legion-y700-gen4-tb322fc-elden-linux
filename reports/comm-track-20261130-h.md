# D10 通信跟踪 · 2026-11-30（h 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际 UTC）**：`2026-11-30T03:23:47Z` → 读数末点 `2026-11-30T03:49:41Z`（≈26 min）。
> 起点 = 上一轮全账 `reports/comm-track-20261130-g.md` 的读数末点。
> **时钟核对**：本地 `date -u` = `2026-11-30T03:49:41Z` vs lore HTTP `date: Mon, 30 Nov 2026 03:49:42 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信 / 未评论 / 未开 MR / 未改订阅 / 未改 `TASKS/` / 未改任何共享 README / 未 `git commit`。
> **写入面**：仅本文件。**一处误触已还原**：`python3 scripts/reports-index.py --help` 在该脚本里**不是 help 而是生成**（脚本无 argparse，`--help` 落到默认写分支），它把 `reports/README.md` 重写成 895 篇（新增的是**别 lane 的未跟踪件** `reports/voice-bridge-partial-20261130.md`）；已用 `git checkout -- reports/README.md` 立刻还原，`git status` 现无该文件改动（见 §3-8）。
> **取数复用**既有脚本（`~/.local/bin/lore-query.py`、`~/.local/bin/read-mail-ustc.py`、`scripts/read-mail-outlook.sh`）/ `/tmp/d10h_lore.py`（本轮新建，只在 /tmp）+ 内联 curl / `gh`；未新增仓库脚本。
> **凭据**：GNOME PAT 经 `secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org` 读取（55 B），**未写入本文件或任何文件**。**fd.o 无任何 token**（`secret-tool … host gitlab.freedesktop.org` = 0 B）。

---

## §0 三行结论

1. **本轮出现窗口内唯一的人类新信，且是本话题的「第一条人类回复」**：Outlook `4915`（`2026-11-30T03:41:44Z` = `11:41 CST`，仍 unread）`Yves Auxier (@orowith2os) <gitlab@gitlab.freedesktop.org>` / `Re: wayland-protocols | Navigation/“back” intent on touchscreens: is there a protocol-level answer? (#343)`，正文即 fd.o `wayland-protocols#343` 的 `note_3817974`（`2026-11-30T03:41:42.673Z`）：「**应该做成 threshold-based（像 Android 那样）以支持更动态的流程**」「**不应该绑在 xdg-shell 上，可以更通用**」⇒ **需我方动作 = 是（答复属写操作，本 lane 不做）**；同时 wayland-devel 邮件面仍是 `0 comments / 1 participants`，即**人类回复落在 GitLab issue 面、不在邮件面**。
2. **其余全部逐字零增量**：dwc3 v17 仍 **5 封 / 83658 B / 末封 sashiko `01:35:30Z`**、`Reviewed-by`/`Tested-by`/`Acked-by`/`Reported-by` **全 = 0**（`Signed-off-by` 3）；Greg `linux-usb` 末封仍 `11-29T16:52:26Z`、Thinh 仍 `11-25T02:49:23Z`（二人窗口内仍 0 封，与 g 轮更正一致）；droidloom `#79/#69/#74/#75` 与 issue/PR/release/commit 全无新件；salsa `#61` 仍 1 note 且**是我方**（`03:11:32Z`）、fork heads 仍 **53**、**无新 pipeline**（`1226187` 仍是末条，`updated 03:13:37Z` < 窗口起点）；GNOME 七件 `updated_at` 逐字未变、最新人类 note 仍全是我方；hexagonrpc `#31` 仍 `open/unstable`、2 条 inline 评论、`DCO success` + 其余 `action_required`。
3. **两处口径修正**：① **g 轮漏了 fd.o `#343` 这一行**（`comm-track-20261130-b/-d/-e/-f` 都有，g 的 §1.7 只剩 wayland-devel + patchwork）——本轮恢复，且正是这一行在本轮抓到人类回复；② `#343` 之前「notes=0」的读数**到 `03:41:42Z` 为止是对的**，本轮首次变 1；**fd.o 的 note 正文可匿名读到**（`/-/issues/<iid>/discussions.json` 一次 200 / 2960 B 拿到 `orowith2os` + 时间 + 全文），但该路径**间歇性落 Anubis**（`03:49Z` 复取 = 「Making sure you're not a bot!」，`/notes` API 恒 `401`）⇒ 正文结论由**邮件正文 + 那一次 JSON 读数**两个独立来源互证。

---

## §1 逐条状态表（「读数」列一律为原始输出值；与 g 轮相同者标「= g」）

### 1.1 必查点 1 — dwc3 v17（cover MID `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`）

| 项 | 本轮读数（03:44–03:45Z） | 增量 |
|---|---|---|
| 线程 `t.mbox.gz` | `content-type=application/gzip`，**gz 28060 B → 解压 83658 B**，**`msgs=5`**（`^From ` 计数）；逐封：`[1] Mon, 30 Nov 2026 09:26:02 +0800 -3`、`[2] 09:26:03 -4`、`[3] 09:26:01 -2`、`[4] 09:26:00 -1`（我方）、`[5] Mon, 30 Nov 2026 01:35:30 +0000 sashiko-bot <sashiko-outbox-240210@kernel.org>` | **= g（0 新）** |
| 整线程 trailer 扫描（解压后全文，大小写不敏感） | `reviewed-by` **0** · `tested-by` **0** · `acked-by` **0** · `reported-by` **0** · `closes:` **0** · `link:` **0** · `co-developed-by` **0** · `suggested-by` **0** · `signed-off-by` **3** | **= g（四类全 0）** |
| 线程 From 清单 | `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` ×4 + `sashiko-bot@kernel.org` ×1 | 0 位人类评审者 |
| **Thinh Nguyen**（`f:Thinh.Nguyen`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-25T02:49:23Z`** — `Re: [PATCH] usb: dwc3: skip extcon lookup for fixed-role mode`（`awZKeWuFsccOiJCC@vbox`） | **= g**（静默 ≈5.8 天） |
| **Greg KH**（`f:gregkh`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-29T16:52:26Z`** — `Re: [PATCH] USB: hso: fix skb leak on device close and teardown`（`2026112954-sedan-unstamped-3781@gregkh`） | **= g**（静默 ≈10 h 57 m） |
| 归档复核 | 沿 g 的 13/13（`linux-usb` 5/5、`linux-devicetree` 4/4、`linux-arm-msm` 4/4）；本轮未复扫（hex 未变 ⇒ 无重新入档） | = g |
| 静默时长 | cover `01:26:00Z` → `03:49:41Z` = **143 min** | +26 min，仍属正常 |

**结论**：v17 唯一外部反馈仍是机器人「no issues」（不得当审核背书、不得在 vN 覆盖信里引用，沿 e/f/g 口径）；**我方欠动作 = 无**。两位主审窗口内均无 `linux-usb` 发文 ⇒「静默」主因是**主审不在线**（g 轮已更正 f 轮旁证，本轮复核确认）。

### 1.2 必查点 2 — denialwm/droidloom（`gh` 登录态 `xiaquwan1001`，keyring）

| 对象 | 读数 | 增量 |
|---|---|---|
| `#79` | `open` `updated=2026-11-30T01:12:14Z` `comments=1`；评论逐条仅 `7265933108 xiaquwan1001 2026-11-30T01:12:14Z` | **= g**（维护者 0 回；现龄 ≈2 h 37 m） |
| `#69` | `open` `2026-11-28T01:55:36Z` `c=0`（Graphical Android IMEs…） | = g |
| `#74` | `open` `2026-11-29T02:36:46Z` `c=0`（Host OSK keys are dropped…） | = g |
| `#75` | `open` `2026-11-29T02:36:50Z` `c=0`（Key injection forwards raw evdev codes…） | = g |
| 新 issue（`state=all&sort=created&desc` 前 8） | `#79 2026-11-30T01:05:47Z` · `#78 11-29T10:08:14Z` · `#77 11-29T08:39:55Z` · `#76 11-29T06:57:21Z` · `#75` · `#74` · `#73 11-28T20:48:08Z` · `#72 closed` | **= g（无新件）** |
| 新 PR | `search?q=repo:denialwm/droidloom+type:pr` ⇒ `total_count=0` | = g（结构性 0） |
| 新 release | 仅 `Droidloom pacman packages 2026-09-11T13:09:20Z` | = g |
| 仓状态 | `pushed_at=2026-11-30T00:53:24Z`、`open_issues_count=36`；`commits?since=2026-11-30T03:23:47Z` ⇒ **`0`** | 窗口内 0 提交 |

### 1.3 必查点 3 — salsa `Mobian-team/devices/kernels/qcom-linux` `#61` + fork

| 项 | 读数 | 增量 |
|---|---|---|
| `#61` 主体 | `state=opened` `author=xuqianhui` `created=2026-11-29T13:01:48.181Z` `updated=2026-11-30T03:11:32.250Z` `user_notes_count=1` | **= g**（1 note 仍是我方自答） |
| `#61` note（`/-/issues/61/discussions.json`，http **200** / 8737 B，`discussions` 长度 **1**） | `created=2026-11-30T03:11:32.187Z author=xuqianhui system=False`，正文开头「Update: the branch is now pushed and available for review. \* **Branch**: …/tree/mobian-sm8750-7.2 (fork of this project, 48bccc69) \* **Base**: your `v7.2.15` tag (497791a0) \* **Content**: 3 commits, 184 files changed (+41197 / -719)」 | = g（**维护者 0 回**） |
| fork 分支 | `git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git` ⇒ `48bccc6970e08dd51b4dd5874a0a37704d5278c5 refs/heads/mobian-sm8750-7.2`；**heads 总数 53**；fork `last_activity_at=2026-11-30T03:09:26.564Z` | **= g（53 未变，无新 push）** |
| **新 pipeline** | `GET /projects/120653/pipelines?per_page=6` ⇒ **只有 1 条**：`id=1226187 status=failed ref=mobian-sm8750-7.2 sha=48bccc69 created=2026-11-30T03:09:27.955Z updated=2026-11-30T03:13:37.792Z` | **= g（无新 pipeline；该条在窗口起点前 10 min 就结束了）** |
| 组级活动（`Mobian-team`） | `groups/Mobian-team/issues?state=all&updated_after=2026-11-30T03:23:47Z` ⇒ `[]`；`.../merge_requests` 同 ⇒ `[]` | 窗口内 0 |
| 上游仓 `88694` commits | `since=2026-11-30T00:00:00Z` ⇒ `n=0` | 上游未动 |

> **口径提醒（照任务要求）**：fork `mobian-sm8750-7.2` 的 CI 红**已定因**（Mobian 打包面 × Debian 通用 salsa-ci 的 `build`/`build i386`/`build source` 脚本失败，非内容问题），见 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`。**本轮不把「红」当新问题**，只记「有没有新 pipeline」= 没有。

### 1.4 必查点 4 — gitlab.gnome.org（PAT 55 B；直连 `200`，本轮**未切节点**）

| 对象 | `state` / `updated_at` / `user_notes_count` / `sha` | notes 总条数（含 system）与**最新一条** | 增量 |
|---|---|---|---|
| phosh `!2013` | `opened` / `2026-11-30T00:38:37.779Z` / **0** / `bc6975ae` | **2** 条，全 system（`00:38:42.292Z` mentioned in commit、`00:38:44.170Z` added 1 commit）；pipelines 仍 `1155582 manual bc6975ae 00:45:02Z` + 两条旧 sha `2eb4ffc9` 的 `canceled` | **= g（无新 pipeline、0 人类 note）** |
| phoc `#125` | `opened` / `2026-11-28T09:42:12.077Z` / **13** | **20** 条；末 3：`11-28T08:50:53.677Z guidog`(人) → `11-28T09:40:36.516Z`(sys) → **`11-28T09:42:12.057Z xuqianhui1001`(人，我方)** | **= g** |
| phoc `!829` | `opened` / `2026-11-28T09:42:08.756Z` / **2** / `c2d2bf38` | **8** 条；末 3：`09:40:45.673Z`(sys) / `09:40:54.705Z`(sys) / **`09:42:08.734Z xuqianhui1001`(人)** | **= g** |
| phosh `!2005` | `opened` / `2026-11-27T08:24:39.948Z` / **3** / `5300355a` | **7** 条；末 3：`11-24T06:46:10`(sys) / `11-24T06:53:31`(sys) / **`11-27T08:24:39.881Z xuqianhui1001`(人，AI 披露)** | **= g** |
| stevia `#127` | `opened` / `2026-11-29T05:54:37.698Z` / **0** | **3** 条，全 system（`05:54:57.509Z` / `05:55:04.409Z` / `06:01:27.756Z`） | **= g** |
| stevia `!344` | `opened` / `2026-11-29T09:02:31.779Z` / **2** / `32d3f319` | **4** 条；末 3：`11-29T06:01:40.767Z`(sys) → **`11-29T07:45:58.731Z guidog`(人，对方)** → **`11-29T09:02:31.752Z xuqianhui1001`(人，我方)** | **= g**（仍等 guidog） |
| gmobile `!131` | `opened` / `2026-11-30T01:29:59.259Z` / **2** / `4865aa8d` | **7** 条；末 3：`11-28T09:39:36.240Z`(sys) → `11-28T09:40:15.485Z xuqianhui1001`(人) → **`2026-11-30T01:29:59.294Z xuqianhui1001`(sys，标题改写 = 父代理 T29 动作，非第三方)** | = g |
| GNOME 组聚合（窗口） | `groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T03:23:47Z` ⇒ `[]` / `[]` | — | 窗口内 0/0 |

### 1.5 必查点 5 — GitHub `linux-msm/hexagonrpc` PR `#31`

| 项 | 读数 | 增量 |
|---|---|---|
| PR 主体 | `state=open` `updated=2026-11-29T00:26:47Z` `sha=a23886a1` `mergeable=true` `mergeable_state=unstable` `review_comments=2` `issue_comments=0` | **= g** |
| reviews（逐条） | `COMMENTED flamingradian 2026-11-28T16:55:55Z` → `COMMENTED xiaquwan1001 2026-11-29T00:26:47Z` | = g |
| inline review comments（**2** 条） | `flamingradian 2026-11-28T16:55:55Z hexagonrpcd/hexagonfs.c:452`、`xiaquwan1001 2026-11-29T00:26:47Z hexagonrpcd/hexagonfs.c:452` | = g |
| check 状态 | check-runs 仅 **`DCO completed/success`**；combined status `state=pending n=0`；workflow runs 最新 5 条全 `Build+test completed/action_required`（`46206410234 2026-11-29T00:26:45Z`、`45932485832 11-27T03:09:14Z`、`45931859495 11-27T03:02:53Z`、`45930247762 11-27T02:45:58Z`、`45928503504 11-27T02:28:11Z`） | **= g（首贡献者待维护者点批准）** |

### 1.6 必查点 6 — 邮件（USTC + Outlook）

| 通道 | 读数（原始） | 窗口内新信 |
|---|---|---|
| USTC keyring | 可用（`read-mail-ustc.py` 取密码成功，未锁） | — |
| USTC `INBOX` | `ALL=10521`；`SEARCH SINCE 30-Nov-2026` ⇒ **`['10519','10520','10521']`**：`10519 Mon, 30 Nov 2026 00:36:02 -0000 Patchwork <patchwork@linuxtv.org> [linux-media] Patch notification: 2 patches updated` · `10520 Mon, 30 Nov 2026 01:35:30 +0000 sashiko-bot@kernel.org Re: [PATCH v17 0/3]…` · `10521 Mon, 30 Nov 2026 09:39:14 +0800 Jie Gan <jie.gan@oss.qualcomm.com> Re: [PATCH 0/2] … TNOC AMBA periphid` | **0**（末封 `01:39:14Z` < 窗口起点） |
| USTC `"Junk E-mail"` | `ALL=240`；`SINCE 30-Nov` ⇒ **`[]`** | 0 |
| USTC `"Sent Items"` | `ALL=413`；`SINCE 30-Nov` ⇒ `['410','411','412','413']`（= 09:26 CST 那 4 封 v17） | **0 发信** |
| Outlook `--check` | **6/6 PASS**（himalaya 在位 / XOAUTH2 `len=1420` / inbox·junk·sent 三箱 SELECT） | 通道正常 |
| **Outlook inbox（窗口内 1 封）** | `4915  *  2026-11-30 11:41  Yves Auxier (@orowith2os)  Re: wayland-protocols \| Navigation/“back” intent on touchscreens: is there a protocol-level answer? (#343)`（`*` = unread；`11:41 CST = 03:41Z`） | **★1 封 = 人类** |
| Outlook 其余箱 | inbox 次新仍是 `4912/4909 11:13 Debian GitLab …Failed pipeline…48bccc69`（= `03:13Z`，窗口前）、`4905 GNOME Discourse [Summary] 09:58`；junk 首条 `161 GoRaven 2026-11-30 05:45`（= `11-29T21:45Z`）；sent 窗口内 **0 行** | 无新 |

**`4915` 逐字判读（`himalaya message read`，**未加** `--seen` ⇒ 该信仍 unread；官方 help：「The read leaves the flags of the message alone, unless `--seen` is given」）**：

```
Date:     Mon, 30 Nov 2026 03:41:44 +0000
From:     Yves Auxier (@orowith2os) <gitlab@gitlab.freedesktop.org>
Subject:  Re: wayland-protocols | Navigation/“back” intent on touchscreens: is there a protocol-level answer? (#343)

Yves Auxier commented: https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343#note_3817974

If done with a new protocol or an upgrade, it should be threshold-based to allow more dynamic
workflows and visuals imo (like Android does).

It also shouldn't be tied to xdg-shell imo. It can be more generic than that.
```

- **是否需我方动作 = 是**：这是本话题（`Back / navigation intent`）**第一条人类回复**，且给了两条明确设计方向（threshold-based；不要绑 `xdg-shell`）。答复/回帖属写操作，**本 lane 不做**，交父代理裁决（§2-A）。
- 交叉核对（同一条 note 的第二个独立来源）：`03:47Z` 通过 `/-/issues/343/discussions.json`（http **200** / 2960 B）读到 `created=2026-11-30T03:41:42.673Z author=orowith2os system=False`，正文与邮件正文**逐字一致**；`03:49Z` 再取同一路径变成 Anubis 挑战页（见 §3-3）。
- `#343` issue 对象读数：`iid=343 state=opened author=xuqianhui created=2026-11-29T12:16:32.171Z updated=2026-11-30T03:41:42.707Z user_notes_count=1`，`web_url=https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343`；我方在该项目的 issue/MR 清单 = **仅此 1 条 issue、0 条 MR**（`author_username=xuqianhui`）。

### 1.7 必查点 7 — wayland-devel 两 MID + patchwork

| 项 | 读数 | 增量 |
|---|---|---|
| wayland-devel 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2` | HTTP `200 / 19217 B`；正文含 **`0 comments`**、**`1 participants`**；线程内唯一 message 链接 = `…/message/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/`（`200 / 14391 B`） | **= g（仍 0 回复）** |
| 归档条数（按主题检索，比 MID 检索可靠） | `hyperkitty/search?mlist=wayland-devel@…&q=navigation intent on touchscreens` ⇒ **`1 messages`**，命中正文含「Note: I sent this before my subscription was approved…」⇒ **归档里那 1 封就是重发件** | 新增可用判据 |
| 旧 MID `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>` | **未进归档**（归档该主题仅 1 封，且是重发件版本）；`/message/<旧 MID>/` 仍 `404`（该部署不按 MID 解析，故以「主题检索 = 1 封」为准） | **仍未进归档**（沿「先等」口径不重发） |
| 重发件 MID `<179595257914.1293829.15127854622255335514@mail.ustc.edu.cn>` | 在归档（其唯一 message 页 200）；`0 comments / 1 participants` | = g（0 回复） |
| patchwork kernel.org | `api/1.2/patches/?submitter=…` ⇒ HTTP `200 / 7046 B`，`grep -c anubis` = **7** | **仍 Anubis（记「通道不可用」≠ 0 读数）** |

---

## §2 需父代理决策项

| # | 事项 | 类型 | 建议 / 待选 |
|---|---|---|---|
| **A** | **★`wayland-protocols#343` 首条人类回复（`orowith2os`，`03:41:42Z`）**：① 要求 **threshold-based**（引 Android 作类比，"更动态的 workflows/visuals"）；② **不要绑 `xdg-shell`**，应更通用 | **需决策（写操作，本 lane 不做）** | 三选一：(a) **在 fd.o issue 面回一条**（推荐——人类回复就在这面，回在邮件面对不上号）：致谢 + 明确问两件可执行的事（阈值语义 = 边缘距离/速度/时间窗？通用载体 = 独立 `wp_navigation_intent` 还是给现有 `wp_pointer/gesture` 加事件？），并说明我方会先出 RFC 草案再讨论协议面；**必须带 AI 披露 + 逐条回应**（三件必备口径）；(b) 只在 wayland-devel 邮件面回（不推荐：那边 0 参与者，且与 human 所在面错位）；(c) 先不动，等第二条意见。**若走 (a)，正文可由 agent 起草，但投递需用户当批放行** |
| **B** | **g 轮漏行更正**：fd.o `wayland-protocols#343` 在 b/d/e/f 轮都有独立行，g 轮 §1.7 只剩 wayland-devel + patchwork ⇒ 若父代理只读 g 轮会以为该对象不存在；本轮正是它抓到人类回复 | 记账/口径更正 | 建议后续 D10 的必查清单**显式包含 fd.o `#343`**（与 GNOME 七件同级），并纳入「新信判读」（它是 GitLab 通知进 Outlook 的，不是邮件列表信） |
| **C** | `#343` 正文读取通道：`/-/issues/<iid>/discussions.json` **可匿名 200**（拿到作者/时间/全文），但**间歇落 Anubis**（`03:49Z` 变挑战页），`/notes` API 恒 **401**；fd.o **无 PAT**（`secret-tool … host gitlab.freedesktop.org` = 0 B） | 工具面结论 + 可选阻塞 | 结论不依赖它（邮件正文已给全文）。若以后要稳定读 fd.o 正文：需用户为 `gitlab.freedesktop.org` 建 PAT（**我不代建、不代填**）；否则沿用「先试 `discussions.json`，落到 Anubis 就以邮件通知为准」 |
| **D** | dwc3 v17：静默 **143 min**，0 人类评审、四类 trailer 全 0；Greg 末封 `11-29T16:52:26Z`、Thinh 末封 `11-25T02:49:23Z`（二人窗口内 0 封） | 观察项 | **不催**。口径：两位主审都不在线，静默与内容无关；若到 `2026-12-01T01:26Z`（投出 24 h）仍 0，再考虑一次性 polite ping（需用户放行投递） |
| **E** | salsa `#61`：仍 1 note（我方 `03:11:32Z`，分支 `48bccc69` / 3 commits / 184 files / +41197 −719 / base `v7.2.15` tag `497791a0`），维护者 0 回；**无新 pipeline、无新 push（heads 仍 53）** | 观察项 | 静默 ≈38 min（相对 03:49Z）。等 `tiol`/Thomas Goirand 就「建上游 `mobian-sm8750-7.2` 分支 / in-tree vs quilt」表态；CI 红已定因，不再当新问题 |
| **F** | GNOME 七件全静默（`updated_at` 逐字未变；最新人类 note 仍是我方 `11-29T09:02:31Z` / `11-28T09:42:12Z`；组内窗口 0/0） | 观察项 | 无动作 |
| **G** | hexagonrpc `#31`：5 条 run 全 `action_required`，`DCO success`，combined `pending n=0`，`flamingradian` 未再评审 | 观察项 | 等维护者点批准；不 ping |
| **H** | patchwork kernel.org 仍 Anubis（7046 B / 7 处） | 阻塞（沿袭） | dwc3 / TNOC / elden / battmgr / pstore / fastrpc 的 `state/delegate/checks` 全盲；修法属写操作 |
| **I** | **本文件落盘后两道门禁会红（我未改共享文件）**：实测 `python3 scripts/reports-index.py --check` ⇒ `reports/README.md 过期：重新跑 scripts/reports-index.py`；`python3 scripts/reports-orphan-check.py --check` ⇒ `[gate] 判据刻度 = all：有指针 99.9% / 孤儿 1 篇`，孤儿清单 = **`voice-bridge-partial-20261130.md`**（**别 lane 的未跟踪件**，不是本轮文件） | 需父代理处理 | 修法：`python3 scripts/reports-index.py`（会顺带收进别 lane 的 `voice-bridge-partial`）+ 在 `TASKS/dim/D10.md` 追加单行指针，建议内容：<br>`- comm-track-20261130-h.md — D10 通信跟踪 h 轮（只读）：人类新信 1 = fd.o wayland-protocols#343 首条回复（orowith2os 03:41:42Z，threshold-based / 不绑 xdg-shell）；dwc3 v17 仍 5 封 4 类 trailer 全 0（Greg/Thinh 窗口内 0 封）；salsa #61 维护者 0 回、无新 pipeline。` |
| **J** | 本 lane 未做、也不应做：`#343` 回帖、dwc3 ping、salsa CI 修复/改名/开 MR、订阅变更 | 边界声明 | 全部属写操作，需用户按批放行 |

---

## §3 残余风险

1. **窗口仅 ≈26 min**（`03:23:47Z` → `03:49:41Z`）。所有「0」均为分钟级结论，**不可外推全天**。
2. **`#343` 的时间落在窗口起点后 18 min**（`03:41:42Z`），比本轮首次取数（`03:43:49Z`）早 2 min ⇒ 属「刚好赶上」；若下一轮起点取 `03:49:41Z`，该条不会重复计入。
3. **fd.o 正文通道间歇**：`/-/issues/343/discussions.json` 一次 `200`（2960 B）后复取即 Anubis 挑战页；`/notes` = `401`。本轮结论靠「邮件正文 + 那一次 JSON」双源互证，**不受单一通道抖动影响**；但下一轮若两者都不通，只能记「通道不可用」。
4. **Hyperkitty 不索引 Message-ID**：`search?q=<MID>` 对**重发件**也返回 `0 messages`（`/tmp/hk_new.html` 9755 B，「Sorry no email could be found」）⇒ 不能拿 MID 检索判「是否入档」。本轮改用**主题检索条数**（= 1 封，正文含重发件独有开场白）作为判据，比 g 轮的 `/message/<MID>/` 404 更硬；但严格说这只是「归档里该主题只有 1 封」，未逐字比对 Message-ID 头（该部署无 `/raw` 出口，`/raw` = 404）。
5. **Outlook 两封同题 CI 通知**（`4912`/`4909`，`03:13Z`）仍未读正文（避免改已读态），其与父/子 pipeline 的一一对应未查；它们均在窗口前，不影响本轮计数。
6. **patchwork 覆盖不对称**：kernel.org（soc/qcom）挡、linuxtv 未复扫 ⇒ 若 v17 或 TNOC 被标 `changes-requested`/`superseded`，本轮看不到（只能靠 lore 邮件面判断）。
7. **salsa 写面未碰**：`jobs/<id>/trace` 仍 401（无 token），fork CI 的定因结论引自父代理 `reports/mobian-fork-ci-diagnosis-20261130.md`／`PITFALLS #794`，本 lane **未独立复核**该结论（只核了「没有新 pipeline」这一事实）。
8. **★本 lane 的唯一越界动作（已自愈，须记账）**：`03:49:50Z` 执行 `python3 scripts/reports-index.py --help` 判断有无只读模式时，该脚本**无 argparse**，把 `--help` 当默认模式 ⇒ **写出了 `reports/README.md`**（`报告总数 894→895`，新增项是别 lane 未跟踪的 `voice-bridge-partial-20261130.md`）。`03:50:05Z` 已 `git checkout -- reports/README.md` 完全还原，`git status` 现无该文件改动；`git diff --stat` 剩下的 4 个文件（`TASKS/dim/D10.md`、`TASKS/next/T69.md`、`packaging/…/elden-vosk-bridge`、`patches/…/V3-SEND.md`）**均非本 lane 所改**（进 lane 前即存在）。**教训：该脚本只认 `--check` / `--stdout`，别用 `--help` 探测。**
9. **门禁副作用**：本文件落盘后 §31/§33 会在父代理补索引/指针前判红——**预期内**，非仓库损坏。

---

## §4 原始命令（可复现，节选）

```bash
# 时钟
curl -sI --noproxy '*' https://lore.kernel.org/all/ | grep -i '^date:'; date -u +%FT%TZ
# ⇒ date: Mon, 30 Nov 2026 03:49:42 GMT  /  2026-11-30T03:49:41Z

# 1) dwc3 v17 线程 + trailer 扫描（t.mbox.gz，Anubis PoW；脚本只在 /tmp）
python3 /tmp/d10h_lore.py
# ⇒ gz_bytes=28060 bytes=83658 msgs=5；[5] 2026-11-30T01:35:30Z sashiko-outbox-240210@kernel.org
# ⇒ reviewed-by 0 / tested-by 0 / acked-by 0 / reported-by 0 / signed-off-by 3

# 1b) 主审活跃度
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3Agregkh&x=A'        # 首条 2026-11-29T16:52:26Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3AThinh.Nguyen&x=A'  # 首条 2026-11-25T02:49:23Z

# 2) droidloom
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'
gh api repos/denialwm/droidloom/issues/79/comments --jq '.[]|"\(.id) \(.user.login) \(.created_at)"'
for i in 69 74 75; do gh api repos/denialwm/droidloom/issues/$i --jq '"#\(.number) \(.state) \(.updated_at) c=\(.comments)"'; done
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"#\(.number) \(.state) \(.created_at)"'
gh api 'search/issues?q=repo:denialwm/droidloom+type:pr' --jq .total_count            # 0
gh api repos/denialwm/droidloom/releases --jq '.[]|"\(.name) \(.published_at)"'      # 仅 2026-09-11
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T03:23:47Z' --jq length      # 0

# 3) salsa #61 + fork + pipeline（匿名）
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/issues/61/discussions.json'   # 200 / 8737 B / 1 discussion
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git | grep 8750              # 48bccc69…；总 53
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git | wc -l
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=6'   # 仅 1226187 failed 03:09:27Z→03:13:37Z
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653'                        # last_activity_at 03:09:26.564Z
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/issues?state=all&updated_after=2026-11-30T03:23:47Z'          # []
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/88694/repository/commits?since=2026-11-30T00:00:00Z'                     # n=0

# 4) GNOME（PAT from secret-tool；直连 200，未切节点）
TOK=$(secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org)
for p in 16747/merge_requests/2013 16763/issues/125 16763/merge_requests/829 16747/merge_requests/2005 \
         19269/issues/127 19269/merge_requests/344 22559/merge_requests/131; do
  curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p"
  curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p/notes?per_page=100&sort=asc"
done
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2013/pipelines?per_page=10'
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/groups/World%2FPhosh/issues?state=all&updated_after=2026-11-30T03:23:47Z'

# 5) hexagonrpc
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8]) \(.mergeable_state) \(.review_comments)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/reviews --jq '.[]|"\(.state) \(.user.login) \(.submitted_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/comments --jq '.[]|"\(.user.login) \(.created_at) \(.path):\(.line)"'
gh api "repos/linux-msm/hexagonrpc/commits/a23886a1e4b5b62de30b20cf78740af99e360c67/check-runs" --jq '.check_runs[]|"\(.name) \(.status)/\(.conclusion)"'
gh api 'repos/linux-msm/hexagonrpc/actions/runs?per_page=5' --jq '.workflow_runs[]|"\(.id) \(.name) \(.status)/\(.conclusion) \(.created_at)"'

# 6) 邮箱
python3 - <<'EOF'   # read-mail-ustc 模块：INBOX/Junk/Sent 各 ALL + SINCE 30-Nov-2026 + BODY.PEEK 头
EOF
sh scripts/read-mail-outlook.sh --check
sh scripts/read-mail-outlook.sh --days 1 --mailbox all
# 读单封（不改已读态：不加 --seen；himalaya help 原文 “leaves the flags alone, unless --seen is given”）
FIX=$(mktemp /tmp/himfix.XXXXXX); sed 's|mailbox\.alias\.sent = "Sent Items"|mailbox.alias.sent = "Sent"|' \
  ~/.config/himalaya/config.toml > "$FIX"; himalaya -c "$FIX" message read -m inbox 4915

# 7) wayland-devel 两 MID + patchwork + fd.o #343
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/wd3.html -w '%{http_code} %{size_download}\n' \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/'   # 200 19217 / 0 comments / 1 participants
curl -sS --noproxy '*' -A 'Mozilla/5.0' -G --data-urlencode 'mlist=wayland-devel@lists.freedesktop.org' \
  --data-urlencode 'q=navigation intent on touchscreens' 'https://lists.freedesktop.org/hyperkitty/search'                      # 1 messages（= 重发件）
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/pwk2.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'; grep -c anubis /tmp/pwk2.out   # 200 7046 / 7
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'                                  # 200 4883 / notes=1
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343/discussions.json'                                 # 200 2960（一次）→ 之后 Anubis

# 门禁（只读）
python3 scripts/reports-index.py --check      # reports/README.md 过期（rc=1）
python3 scripts/reports-orphan-check.py --check --list   # 孤儿 1 篇 = voice-bridge-partial-20261130.md（别 lane 未跟踪件）
```

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-h.md`（本文件，唯一写入面）
