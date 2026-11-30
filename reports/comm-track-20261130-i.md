# D10 通信跟踪 · 2026-11-30（i 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际 UTC）**：`2026-11-30T03:49:41Z` → 读数末点 `2026-11-30T04:08:15Z`（≈19 min）。
> 起点 = h 轮（`reports/comm-track-20261130-h.md`）的读数末点。
> **时钟核对**：本地 `date -u` = `2026-11-30T04:08:15Z` vs lore HTTP `date: Mon, 30 Nov 2026 04:08:16 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信 / 未回帖 / 未评论 / 未开 MR / 未改订阅 / 未改 `TASKS/` / 未改任何共享 README / 未 `git commit`。**写入面 = 仅本文件**。
> **取数复用**既有脚本（`~/.local/bin/lore-query.py`、`~/.local/bin/read-mail-ustc.py`、`scripts/read-mail-outlook.sh`、`gh`）+ `/tmp/d10i_lore.py`（本轮新建，只在 `/tmp`，通用多线程版，改写自 h 轮 `/tmp/d10h_lore.py` 的硬编码版本）；未新增仓库脚本。
> **凭据**：GNOME PAT 经 `secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org` 读取（**55 B**），**未写入本文件或任何文件**；fd.o 仍**无任何 token**。
> **禁止项遵守**：**未**执行 `scripts/reports-index.py --help`（照任务禁令；只用 `--check`）。

---

## §0 三行结论

1. **本轮（≈19 min）零人类新信、零新评审、零新 pipeline**：九项必查逐条复扫，**唯一变化的是「fd.o `#343` 仍停在 1 条 note」这一负向确认**——`#343` **没有第二条人类回复**（issue API `user_notes_count=1`、`updated_at=2026-11-30T03:41:42.707Z` 与 h 轮**逐字相同**；Outlook inbox 最新仍为 `4915` = 那条首回复 `03:41Z`，**其后无任何 fd.o 通知**）⇒ 三轮独立读数一致。
2. **dwc3 v17 逐字零增量**：`t.mbox.gz` 仍 **gz 28060 B → 解压 83658 B / `msgs=5`**，末封仍 `2026-11-30T01:35:30Z sashiko-bot`；**四类 trailer `reviewed-by`/`tested-by`/`acked-by`/`reported-by` 全 = 0**（`signed-off-by` 3）；Greg `linux-usb` 末封仍 `2026-11-29T16:52:26Z`、Thinh 仍 `2026-11-25T02:49:23Z`（二人窗口内仍 0 封）⇒ **静默 ≈162 min，主因仍是两位主审都不在线**。
3. **iris v4l2 线程（D10 ★新增必查项）已复核，v3 之后 0 人类回复**：v1 cover 线程 `msgs=7`（我方 v1 四封 + **Bryan O'Donoghue `11-27T16:04:09Z` 唯一人类评审** + v2 cover + v3 cover），**末封 = v3 cover `2026-11-28T02:36:28Z`**，`linux-media` 该主题按时间倒序首条仍是 v3（`02:36:43Z`）⇒ 无更晚消息；patchwork linuxtv `175036` **`state=under-review` 未变**（`check=success`，delegate `bryan.odonoghue@linaro.org`），v2 `175033` 仍 `superseded`。

---

## §1 逐条状态表（九项一项不落；「读数」列一律为原始输出值；「= h」= 与 h 轮逐字相同）

### 1.1 必查 1 — fd.o `wayland-protocols#343`：**有没有第二条人类回复？→ 没有**

| 项 | 本轮读数（04:04–04:08Z） | 增量 |
|---|---|---|
| `GET /api/v4/projects/wayland%2Fwayland-protocols/issues/343` | HTTP **200 / 4883 B**；`iid=343 state=opened author=xuqianhui created=2026-11-29T12:16:32.171Z `**`updated=2026-11-30T03:41:42.707Z`**` user_notes_count=`**`1`** | **= h（两条关键字段逐字未变 ⇒ 无第二条回复）** |
| `/-/issues/343/discussions.json` | HTTP **200 / 7458 B** 但正文是 **Anubis 挑战页**（`<title>Making sure you&#39;re not a bot!</title>`，`grep -c -i anubis` = **7**）⇒ **本轮此路径不可用** | **通道退化**（h 轮曾一次性 200 / 2960 B）→ 按任务口径**以 Outlook 通知为准** |
| Outlook inbox 最新 | **`4915  *  2026-11-30 11:41  Yves Auxier (@orowith2os)  Re: wayland-protocols \| Navigation/…  (#343)`** —— 与本轮之前**完全相同**，**没有更晚的 `#343` 通知** | **= h（0 新）** |
| 判读 | 三个独立信号（issue API `notes=1`、`updated_at` 停在 `03:41:42.707Z`、Outlook 无更新通知）**同向** ⇒ **第二条人类回复 = 无** | 无需进 §2-A 的「追加回帖」分支 |

**结论**：**#343 无第二条人类回复** ⇒ 不触发「追加回帖」讨论；h 轮的 §2-A 决策（要不要回第一条回复）**仍未处理，仍待父代理/用户**（草稿 `out/mail-20261130/fdo-343-reply.md` 3529 B 仍在位，见 §2-A）。

### 1.2 必查 2 — iris v4l2 线程（`linux-media`，★D10 新增必查项）

| 项 | 读数 | 增量 |
|---|---|---|
| v1 cover 线程 `t.mbox.gz`（`<20261127152024.2149804-1-xiaqinghuan@mail.ustc.edu.cn>`） | `ct=application/gzip`，**gz 16939 B → 解压 57949 B**，**`msgs=7`**；逐封：`[1] 11-27T23:20:24+0800 我方 -4/4`、`[2] 23:20:21 我方 -1/4(cover)`、`[3] 23:20:23 我方 -3/4`、`[4] 23:20:22 我方 -2/4`、`[5] `**`Fri, 27 Nov 2026 16:04:09 +0000 Bryan O'Donoghue <bod@kernel.org>`**`、`[6] 11-28T08:37:37+0800 我方 v2 cover`、`[7] `**`11-28T10:36:28+0800 我方 v3 cover`** | 新增必查项，首次以「整线程封数」形态落账 |
| **v3 之后是否有人回？** | **没有**。线程**末封 = v3 cover `2026-11-28T02:36:28Z`**；`linux-media` 按时间倒序检索（`q=iris colorspace&x=A`）首条仍是 `[PATCH v3] media: iris: fill in a default colorspace for decoded formats` `2026-11-28T02:36:43Z` ⇒ **归档里该系列没有任何晚于 v3 的消息** | **0 人类回复**（v3 静默 ≈49.5 h） |
| 线程 trailer | `reviewed-by=0 tested-by=0 acked-by=0 reported-by=0 signed-off-by=6` | 唯一人类评审 = Bryan `11-27T16:04:09Z`（内容级意见，已由 v2/v3 消化） |
| **patchwork linuxtv `175036`（v3）state 是否变？** | **`state=under-review` 未变**；`check=success`；`archived=false`；`date=2026-11-28T02:36:28`；`delegate=bryan.odonoghue@linaro.org` (`id 68966`)；`series=34987` (`[v3] …`, version 3) | **= 未变**（c 轮以来同一读数） |
| patchwork linuxtv 提交者全量（前 12 条） | `175036 under-review`（v3）· **`175033 superseded`**（v2）· `174913/174907/174910 changes-requested`（v1 三封）· `168139/168136/167839/167842/167848 new`（camss, 10-31/10-29）· `167575/167572 rejected`（camss v2） | v2 `superseded` 复核确认（与 D10 记录的更正一致） |
| v2/v3 各自 MID 取 `t.mbox.gz` | 两个 MID 都**解析回同一线程**（`gz 16939 / 57949 B / msgs=7`，逐字同 v1）⇒ lore 按主题把三版并成一线程，**不另开新线** | 方法学：判「v3 后有无人回」以**本线程末封 + 倒序检索首条**双证 |

**结论**：买方/维护者**最后人类消息仍是 Bryan 的 v1 评审**（11-27T16:04:09Z），v2→v3 是我方自演进；**我方欠动作 = 无**（等 Bryan 对 v3 表态）。

### 1.3 必查 3 — dwc3 v17（cover MID `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`）

| 项 | 本轮读数 | 增量 |
|---|---|---|
| 线程 `t.mbox.gz` | `ct=application/gzip`，**gz 28060 B → 解压 83658 B**，**`msgs=5`**；`[1] 09:26:02 -3`、`[2] 09:26:03 -4`、`[3] 09:26:01 -2`、`[4] 09:26:00 -1`（四封全 `Qianhui Xu`）、`[5] `**`Mon, 30 Nov 2026 01:35:30 +0000 sashiko-bot@kernel.org`** | **= h（封数/字节/末封逐字相同，0 新）** |
| 四类 trailer | **`reviewed-by` 0 · `tested-by` 0 · `acked-by` 0 · `reported-by` 0**；另 `signed-off-by` **3** | **= h（四类全 0）** |
| 线程 From 清单 | `Qianhui Xu` ×4 + `sashiko-bot@kernel.org` ×1 | 0 位人类评审者 |
| **Greg KH**（`f:gregkh`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-29T16:52:26Z`** — `Re: [PATCH] USB: hso: fix skb leak on device close and teardown`（`2026112954-sedan-unstamped-3781@gregkh`）；次条 `16:42:09Z` `Re: [NOTE] usb: dwc3: qcom: .shutdown …`（**仍非我方 v17 线程**） | **= h（窗口内 0 封）** |
| **Thinh Nguyen**（`f:Thinh.Nguyen`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-25T02:49:23Z`** — `Re: [PATCH] usb: dwc3: skip extcon lookup for fixed-role mode`（`awZKeWuFsccOiJCC@vbox`） | **= h（静默 ≈5.8 天）** |
| 静默时长 | cover `01:26:00Z` → `04:08:15Z` = **162 min** | +19 min，仍属正常 |

**结论**：v17 唯一外部反馈仍是机器人「no issues」（**不得当审核背书、不得在 vN 覆盖信里引用**，沿 e/f/g/h 口径）；**我方欠动作 = 无，不催**。

### 1.4 必查 4 — denialwm/droidloom（`gh` 登录态 `xiaquwan1001`）

| 对象 | 读数 | 增量 |
|---|---|---|
| `#79` | `open` `updated=2026-11-30T01:12:14Z` `comments=1`；评论逐条仅 `7265933108 xiaquwan1001 2026-11-30T01:12:14Z` | **= h（维护者 0 回；现龄 ≈176 min）** |
| `#69` | `open` `2026-11-28T01:55:36Z` `c=0` | = h |
| `#74` | `open` `2026-11-29T02:36:46Z` `c=0` | = h |
| `#75` | `open` `2026-11-29T02:36:50Z` `c=0` | = h |
| 新 issue（`state=all&sort=created&desc` 前 8） | `#79 2026-11-30T01:05:47Z` · `#78 11-29T10:08:14Z` · `#77 11-29T08:39:55Z` · `#76 11-29T06:57:21Z` · `#75` · `#74` · `#73 11-28T20:48:08Z` · `#72 closed` | **= h（无新件）** |
| 新 PR | `search?q=repo:denialwm/droidloom+type:pr` ⇒ **`total_count=0`** | = h（结构性 0） |
| 新 release | 仅 `Droidloom pacman packages 2026-09-11T13:09:20Z` | = h |
| 仓状态 / 新 commit | `pushed_at=2026-11-30T00:53:24Z`、`open_issues_count=36`；`commits?since=2026-11-30T03:49:41Z` ⇒ **`0`** | **窗口内 0 提交** |

### 1.5 必查 5 — salsa `Mobian-team/devices/kernels/qcom-linux` `#61` + fork

| 项 | 读数 | 增量 |
|---|---|---|
| `#61` 主体 | `state=opened` `author=xuqianhui` `created=2026-11-29T13:01:48.181Z` `updated=2026-11-30T03:11:32.250Z` `user_notes_count=`**`1`** | **= h** |
| `#61` `discussions.json` | HTTP **200 / 8737 B**（**字节数与 h 轮相同**）；JSON 为**顶格 list，长度 1**；唯一 note `id=839158 created=2026-11-30T03:11:32.187Z author=xuqianhui system=False`，正文开头「Update: the branch is now pushed and available for review. \* \*\*Branch\*\*: …」 | **= h（1 note 仍是我方自答；维护者 0 回）** |
| fork 分支 | `git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git` ⇒ `48bccc6970e08dd51b4dd5874a0a37704d5278c5 refs/heads/mobian-sm8750-7.2`；**heads 总数 53** | **= h（53 未变，无新 push）** |
| **新 pipeline** | `GET /projects/120653/pipelines?per_page=6`（200 / 323 B）⇒ **只有 1 条**：`1226187 status=failed ref=mobian-sm8750-7.2 sha=48bccc69 created=2026-11-30T03:09:27.955Z updated=2026-11-30T03:13:37.792Z` | **= h（无新 pipeline；该条在窗口起点前 36 min 就结束了）** |
| fork `last_activity_at` | `2026-11-30T03:09:26.564Z` | = h |

> **口径提醒（沿任务要求）**：fork `mobian-sm8750-7.2` 的 CI 红**已定因**（Mobian 打包面 × Debian 通用 salsa-ci 的 `build`/`build i386`/`build source` 脚本失败，非内容问题），见 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`。**本轮不把「红」当新问题**，只记「有没有新 pipeline」= **没有**。

### 1.6 必查 6 — gitlab.gnome.org 七件（PAT 55 B；**直连 200，本轮未切节点**）

| 对象 | `state` / `updated_at` / `user_notes_count` / `sha` | notes 总条数与**最新一条** | 增量 |
|---|---|---|---|
| phosh `!2013` | `opened` / `2026-11-30T00:38:37.779Z` / **0** / `bc6975ae` | **2** 条，全 system（`00:38:42.292Z`、`00:38:44.170Z`）；pipelines 仍 `1155582 manual bc6975ae 00:45:02.402Z` + `1155581/1155580 canceled 2eb4ffc9` | **= h（无新 pipeline、0 人类 note）** |
| phoc `#125` | `opened` / `2026-11-28T09:42:12.077Z` / **13** | **20** 条；末 3：`11-28T08:50:53.677Z guidog`(人) → `09:40:36.516Z xuqianhui1001`(sys) → **`11-28T09:42:12.057Z xuqianhui1001`(人，我方)** | **= h** |
| phoc `!829` | `opened` / `2026-11-28T09:42:08.756Z` / **2** / `c2d2bf38` | **8** 条；末 3：`09:40:45.673Z`(sys) / `09:40:54.705Z`(sys) / **`09:42:08.734Z xuqianhui1001`(人)** | **= h** |
| phosh `!2005` | `opened` / `2026-11-27T08:24:39.948Z` / **3** / `5300355a` | **7** 条；末 3：`11-24T06:46:10.656Z` / `06:53:31.610Z` / **`11-27T08:24:39.881Z xuqianhui1001`(人)** | **= h** |
| stevia `#127` | `opened` / `2026-11-29T05:54:37.698Z` / **0** | **3** 条，全 system（`05:54:57.509Z` / `05:55:04.409Z` / `06:01:27.756Z`） | **= h** |
| stevia `!344` | `opened` / `2026-11-29T09:02:31.779Z` / **2** / `32d3f319` | **4** 条；末 3：`11-29T06:01:40.767Z`(sys) → **`11-29T07:45:58.731Z guidog`(人，对方)** → **`11-29T09:02:31.752Z xuqianhui1001`(人，我方)** | **= h（仍等 guidog）** |
| gmobile `!131` | `opened` / `2026-11-30T01:29:59.259Z` / **2** / `4865aa8d` | **7** 条；末 3：`11-28T09:39:36.240Z`(sys) → `11-28T09:40:15.485Z xuqianhui1001`(人) → **`2026-11-30T01:29:59.294Z xuqianhui1001`(sys，标题改写 = 父代理 T29 动作，非第三方)** | = h |
| GNOME 组聚合（窗口） | `groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T03:49:41Z` ⇒ **`0` / `0`** | — | **窗口内 0/0** |

> **门槛备注**：本轮 `gitlab.gnome.org` **直连即 200**（七件对象 + notes + pipelines + 组聚合全部 200），**未触发 403/406**，故**未执行** bettbox 切节点命令（保留在 §4 供下次被拦时用）。

### 1.7 必查 7 — GitHub `linux-msm/hexagonrpc` PR `#31`

| 项 | 读数 | 增量 |
|---|---|---|
| PR 主体 | `state=open` `updated=2026-11-29T00:26:47Z` `sha=a23886a1` `mergeable=true` `mergeable_state=unstable` `review_comments=2` | **= h** |
| reviews（逐条） | `COMMENTED flamingradian 2026-11-28T16:55:55Z` → `COMMENTED xiaquwan1001 2026-11-29T00:26:47Z` | = h |
| inline review comments（**2** 条） | `flamingradian 2026-11-28T16:55:55Z hexagonrpcd/hexagonfs.c:452`、`xiaquwan1001 2026-11-29T00:26:47Z hexagonrpcd/hexagonfs.c:452` | = h |
| check 状态 | check-runs 仅 **`DCO completed/success`**；workflow runs 最新 5 条全 `Build+test completed/action_required`（`46206410234 2026-11-29T00:26:45Z`、`45932485832 11-27T03:09:14Z`、`45931859495 11-27T03:02:53Z`、`45930247762 11-27T02:45:58Z`、`45928503504 11-27T02:28:11Z`） | **= h（首贡献者待维护者点批准）** |

### 1.8 必查 8 — 邮箱（USTC + Outlook）

| 通道 | 读数（原始） | 窗口内新信 |
|---|---|---|
| USTC keyring / 登录 | `get_pw()` 成功（`pw_len=16`，未锁）；`IMAP4_SSL mail.ustc.edu.cn:993` 登录 OK | — |
| USTC `INBOX` | **`ALL=10521`**（`last=10521`）；`SEARCH SINCE 30-Nov-2026` ⇒ **`['10519','10520','10521']`**：`10519 Mon, 30 Nov 2026 00:36:02 -0000 Patchwork <patchwork@linuxtv.org> [linux-media] Patch notification: 2 patches updated` · `10520 Mon, 30 Nov 2026 01:35:30 +0000 sashiko-bot@kernel.org Re: [PATCH v17 0/3] …` · `10521 Mon, 30 Nov 2026 09:39:14 +0800 Jie Gan <jie.gan@oss.qualcomm.com> Re: [PATCH 0/2] … TNOC AMBA` | **0**（末封 `01:39:14Z` < 窗口起点 `03:49:41Z`） |
| USTC `"Junk E-mail"` | **`ALL=240`**（`last=240`）；`SINCE 30-Nov` ⇒ **`[]`** | 0 |
| USTC `"Sent Items"` | **`ALL=413`**（`last=413`）；`SINCE 30-Nov` ⇒ **`['410','411','412','413']`**（= 09:26 CST 那 4 封 v17） | **0 发信** |
| Outlook `--check` | **6/6 PASS**（himalaya 在位 / XOAUTH2 `len=1420` / inbox·junk·sent 三箱 SELECT） | 通道正常 |
| **Outlook inbox**（`--days 1 --mailbox all`） | 最新 5 条：**`4915 * 2026-11-30 11:41 Yves Auxier (@orowith2os) Re: wayland-protocols | …(#343)`**（= `03:41Z`，**h 轮已记**） · `4912 11:13 Debian GitLab Failed pipeline 48bccc69` · `4909 11:13` 同 · `4905 09:58 GNOME Discourse [Summary]` · `4891 11-29 19:50 GitLab PAT created` | **0**（`4915` 之后无任何新条目 ⇒ **`#343` 无第二条通知**） |
| Outlook junk | 首条仍 `161  2026-11-30 05:45 GoRaven …`（= `11-29T21:45Z`，窗口前） | 0 |
| Outlook sent | **空**（`--mailbox all` 的 sent 段落 0 行） | 0 发信 |
| ★**必查 1 的结论来源** | Outlook 无 `#343` 新通知 **+** fd.o issue API `notes=1`/`updated_at` 未变 ⇒ **无第二条人类回复** | 一致 |

### 1.9 必查 9 — patchwork kernel.org 是否仍 Anubis + wayland-devel navigation-intent 重发件是否还在归档

| 项 | 读数 | 增量 |
|---|---|---|
| patchwork **kernel.org** | `api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date` ⇒ HTTP **200 / 7046 B**（**非 JSON，是挑战页**），`grep -c anubis` = **7** | **仍 Anubis（记「通道不可用」≠ 0 读数）** |
| wayland-devel 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2` | HTTP **200 / 19217 B**；正文含 **`0 comments`**、**`1 participants`** | **= h（仍 0 回复）** |
| 主题检索（比 MID 检索可靠） | `hyperkitty/search?mlist=wayland-devel@…&q=navigation intent on touchscreens` ⇒ HTTP 200 / 13894 B，**`1 messages`**；`grep -c 'before my subscription'` = **1** ⇒ **归档里那 1 封就是重发件**（含重发件独有开场白「Note: I sent this before my subscription was approved…」） | **重发件仍在归档**（= h 判据） |
| 旧 MID `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>` | `/message/<旧 MID>/` ⇒ **HTTP 404**；且归档该主题仅 1 封（= 重发件）⇒ **旧 MID 仍未进归档** | **仍未进归档**（沿「先等审核」口径，不重发） |
| 重发件 MID `<179595257914.1293829.15127854622255335514@mail.ustc.edu.cn>` | `/message/<重发 MID>/` ⇒ **本轮 HTTP 404**（**与 h 轮记录的 200 / 14391 B 不一致**） | **读数差异，见 §3-4**；结论不受影响（以「主题检索 = 1 封 + 正文含重发开场白」为准） |

---

## §2 需父代理决策项

| # | 事项 | 类型 | 建议 / 待选 |
|---|---|---|---|
| **A** | **h 轮遗留仍未处理**：fd.o `wayland-protocols#343` 首条人类回复（`orowith2os` `03:41:42Z`：① threshold-based；② 不绑 `xdg-shell`）**要不要回**。草稿**已在位**：`out/mail-20261130/fdo-343-reply.md`（3529 B，mtime `11-30 12:01 CST`）。**本轮确认无第二条回复**，所以「等第二条意见再回」这一选项的收益已降为 0 | **需决策（写操作，本 lane 不做）** | 三选一：(a) **投出既有草稿**（推荐，人类回复在 fd.o issue 面，回在同一面才对得上号；投递需**用户当批放行**）；(b) 先按 reviewer 两条方向出 RFC 草案再回（牺牲响应速度）；(c) 继续等。**注意**：`#343` 正文现**读不到**（`discussions.json` 落 Anubis、`/notes` 401、fd.o 无 PAT）⇒ 若草稿要引用对方原话，只能引用 h 轮已读到的两次独立读数 |
| **B** | **fd.o 正文通道本轮已退化**：`/-/issues/343/discussions.json` 由 h 轮的一次 200 / 2960 B 变成 **Anubis 挑战页（200 / 7458 B）**；`/notes` API 恒 401；fd.o **无 PAT** | 工具面结论 + 可选阻塞 | 结论**不依赖**它（issue API 的 `notes`/`updated_at` + Outlook 通知已足）。若要稳定读 fd.o 正文：需用户为 `gitlab.freedesktop.org` 建 PAT（**我不代建、不代填**） |
| **C** | **本文件落盘后 `reports/README.md` 索引门禁会红**（进 lane 前实测 `scripts/reports-index.py --check` = **`reports/README.md 是最新的（898 篇）`**、`reports-orphan-check.py --check` = **`0 孤儿（898 篇全部有角度层合规指针）`**，即**当前是绿的**；本文件是第 899 篇） | 需父代理处理 | 修法：`python3 scripts/reports-index.py`（**不要**用 `--help` 探测）+ 在 `TASKS/dim/D10.md` 追加单行指针，建议内容：<br>`- comm-track-20261130-i.md — D10 通信跟踪 i 轮（只读，≈19 min）：零人类新信；fd.o #343 确认**无第二条回复**（notes=1、updated_at 逐字未变、Outlook 无新通知）；iris v4l2 v3 后 0 人类回复（175036 仍 under-review）；dwc3 v17 仍 5 封 / 四类 trailer 全 0（Greg 11-29T16:52:26Z、Thinh 11-25T02:49:23Z）；salsa #61 维护者 0 回、无新 pipeline、heads 仍 53；GNOME 七件全静默；hexagonrpc #31 仍 action_required。` |
| **D** | **iris v4l2 线程的必查项已按新清单执行**：v1 cover 线程 `msgs=7`、末封 = v3 cover `11-28T02:36:28Z`、patchwork `175036` 仍 `under-review`、v2 `175033` 仍 `superseded` | 记账（新清单首轮落地） | 建议把「iris 线程：线程封数 + **末封** + patchwork state」三件固定为本 lane 的常规读数（本轮已给出可复现命令，见 §4-2） |
| **E** | dwc3 v17 静默 **162 min**、0 人类评审、四类 trailer 全 0；Greg 末封 `11-29T16:52:26Z`、Thinh 末封 `11-25T02:49:23Z`（两人窗口内 0 封） | 观察项 | **不催**。若到 `2026-12-01T01:26Z`（投出 24 h）仍 0，再考虑一次性 polite ping（需用户放行投递） |
| **F** | salsa `#61`：1 note（我方 `03:11:32Z`）、**无新 pipeline**、heads 仍 53；GNOME 七件 `updated_at` 逐字未变；hexagonrpc `#31` 仍 `action_required`；droidloom 四件无变化 | 观察项（合并记账，避免刷屏） | 无动作 |
| **G** | patchwork **kernel.org** 仍 Anubis（7046 B / 7 处） | 阻塞（沿袭） | dwc3 / TNOC / elden / battmgr / pstore / fastrpc 的 `state/delegate/checks` 全盲；修法属写操作 |
| **H** | 本 lane 未做、也不应做：`#343` 回帖投递、dwc3 ping、salsa CI 修复/改名/开 MR、订阅变更 | 边界声明 | 全部属写操作，需用户按批放行 |

---

## §3 残余风险

1. **窗口仅 ≈19 min**（`03:49:41Z` → `04:08:15Z`）。所有「0」均为分钟级结论，**不可外推全天**。
2. **fd.o `#343` 的「无第二条回复」是负向结论**，依赖三点：issue API `user_notes_count=1`、`updated_at` 停在 `03:41:42.707Z`、Outlook 无新 `#343` 通知。若对方**只改 issue 描述/加标记而不发 note**，`user_notes_count` 不变但 `updated_at` 会动 —— 本轮 `updated_at` 未动 ⇒ 该情形也可排除。但**正文**本轮读不到（Anubis/401，见 §2-B），下一轮若仍如此，只能继续依赖计数类读数。
3. **iris 线程的「末封」判据**：lore 把 v1/v2/v3 并成**同一线程**（三个 MID 的 `t.mbox.gz` 字节数与封数完全相同），且线程里 v2/v3 **只出现 cover、不出现各自 1/1 补丁**（该系列 v2/v3 都是单补丁）；因此「末封 = v3 cover」等价于「v3 之后无人回」，但**严格说**它只覆盖 lore 的线程归并结果，未逐封枚举 v3 补丁的独立 Message-ID。缓解证据 = `linux-media` 按时间倒序检索首条仍是 v3（`02:36:43Z`）。
4. **重发件 `/message/<MID>/` 读数与 h 轮冲突**：h 轮记「重发件 MID 页 200 / 14391 B」，本轮同一个 URL = **404**；旧 MID 也 404（= h）。该 Hyperkitty 部署**不按 MID 稳定解析**（h 轮 §3-4 已记为已知坑），故本轮结论改用「**主题检索 = 1 messages + 正文含重发件独有开场白**」，**不依赖 MID 页 HTTP 码**。若下游要用 MID 做硬判据，需换 mailman `pipermail`/`/raw` 出口（本部署 `/raw` 404）。
5. **patchwork 覆盖不对称**：kernel.org（soc/qcom 等）**仍 Anubis**、linuxtv 正常 ⇒ 若 dwc3 v17 或 TNOC 被标 `changes-requested`/`superseded`，本轮**看不到**（只能靠 lore 邮件面判断）。
6. **salsa 写面未碰**：`jobs/<id>/trace` 仍 401（无 token），CI 红定因结论引自 `reports/mobian-fork-ci-diagnosis-20261130.md`／`PITFALLS #794`，本 lane **未独立复核**该结论（只核了「没有新 pipeline」这一事实）。
7. **Outlook 两封同题 CI 通知**（`4912`/`4909`，`03:13Z`）仍未读正文（避免改已读态），其与父/子 pipeline 的一一对应未查；它们在窗口前，不影响本轮计数。
8. **索引门禁**：本文件落盘后 `reports/README.md` 会变「过期」（进 lane 前实测是 **898 篇 / 0 孤儿 / 绿**，本文件为第 899 篇）⇒ **预期内**，非仓库损坏；请父代理跑 `python3 scripts/reports-index.py`（**勿用 `--help`**）。
9. **`/tmp/d10i_lore.py` 是 scratch**（不入库，与 h 轮 `/tmp/d10h_lore.py` 同处理）；命令全文已固化在 §4，随时可重建。

---

## §4 原始命令（可复现，节选）

```bash
# 时钟
date -u +%FT%TZ                                              # 2026-11-30T04:08:15Z
curl -sI --noproxy '*' https://lore.kernel.org/all/ | grep -i '^date:'   # date: Mon, 30 Nov 2026 04:08:16 GMT

# 1) fd.o #343（两条通道）
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'   # 200 4883 / notes=1 / updated 03:41:42.707Z
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/i_fdo343.json -w '%{http_code} %{size_download}\n' \
  'https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343/discussions.json'                        # 200 7458 但 Anubis（grep -c anubis = 7）

# 2) iris v4l2 线程（v1/v2/v3 三个 MID 都取 t.mbox.gz；脚本只在 /tmp）
python3 /tmp/d10i_lore.py        # 通用版：四条线程一次跑完
#   iris-v1/v2/v3 → gz_bytes=16939 bytes=57949 msgs=7 ct=application/gzip
#   [5] Fri, 27 Nov 2026 16:04:09 +0000 | Bryan O'Donoghue <bod@kernel.org>
#   [7] Sat, 28 Nov 2026 10:36:28 +0800 | Qianhui Xu | <20261128023628.24408-1-…>   ← 末封 = v3 cover
#   trailers: reviewed-by=0 tested-by=0 acked-by=0 reported-by=0 signed-off-by=6
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-media/?q=iris+colorspace&x=A'      # 首条 = v3 2026-11-28T02:36:43Z
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/'                       # 200 15696 / state=under-review / check=success / delegate bryan.odonoghue
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=12'
                                                                                                     # 175036 under-review / 175033 superseded / 174913,174907,174910 changes-requested

# 3) dwc3 v17 线程 + 主审活跃度
python3 /tmp/d10i_lore.py        # dwc3-v17 → gz 28060 / 83658 B / msgs=5；[5] 2026-11-30T01:35:30Z sashiko-bot
                                 # trailers: reviewed-by=0 tested-by=0 acked-by=0 reported-by=0 signed-off-by=3
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3Agregkh&x=A'             # 首条 2026-11-29T16:52:26Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3AThinh.Nguyen&x=A'       # 首条 2026-11-25T02:49:23Z

# 4) droidloom
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'
gh api repos/denialwm/droidloom/issues/79/comments --jq '.[]|"\(.id) \(.user.login) \(.created_at)"'
for i in 69 74 75; do gh api repos/denialwm/droidloom/issues/$i --jq '"#\(.number) \(.state) \(.updated_at) c=\(.comments)"'; done
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"#\(.number) \(.state) \(.created_at)"'
gh api 'search/issues?q=repo:denialwm/droidloom+type:pr' --jq .total_count                          # 0
gh api repos/denialwm/droidloom/releases --jq '.[]|"\(.name) \(.published_at)"'                     # 仅 2026-09-11
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T03:49:41Z' --jq length                     # 0

# 5) salsa #61 + fork + pipeline（匿名）
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/issues/61/discussions.json'  # 200 8737 / list len 1
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git > /tmp/i_fork.txt; wc -l < /tmp/i_fork.txt   # 53
grep 8750 /tmp/i_fork.txt                                                                           # 48bccc69… refs/heads/mobian-sm8750-7.2
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=6'        # 仅 1226187 failed 03:09:27.955Z→03:13:37.792Z
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653'                            # last_activity_at 2026-11-30T03:09:26.564Z

# 6) GNOME 七件（PAT from secret-tool；本轮直连 200，未切节点）
TOK=$(secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org)                    # len 55
for p in 16747/merge_requests/2013 22559/merge_requests/131 16763/merge_requests/829 16763/issues/125 \
         16747/merge_requests/2005 19269/merge_requests/344 19269/issues/127; do
  curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p"
  curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p/notes?per_page=100&sort=asc"
done
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2013/pipelines?per_page=10'
for k in issues merge_requests; do curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" \
  "https://gitlab.gnome.org/api/v4/groups/World%2FPhosh/$k?state=all&updated_after=2026-11-30T03:49:41Z"; done   # 0 / 0
# 被拦时才用（本轮未触发）：
# curl -X PUT http://127.0.0.1:9090/proxies/节点选择 -d '{"name":"香港WAP-优化2"}'

# 7) hexagonrpc PR #31
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) upd=\(.updated_at) sha=\(.head.sha[0:8]) mergeable=\(.mergeable) ms=\(.mergeable_state) rc=\(.review_comments)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/reviews --jq '.[]|"\(.state) \(.user.login) \(.submitted_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/comments --jq '.[]|"\(.user.login) \(.created_at) \(.path):\(.line)"'
gh api "repos/linux-msm/hexagonrpc/commits/a23886a1e4b5b62de30b20cf78740af99e360c67/check-runs" --jq '.check_runs[]|"\(.name) \(.status)/\(.conclusion)"'
gh api 'repos/linux-msm/hexagonrpc/actions/runs?per_page=5' --jq '.workflow_runs[]|"\(.id) \(.name) \(.status)/\(.conclusion) \(.created_at)"'

# 8) 邮箱
sh scripts/read-mail-outlook.sh --check                                              # 6/6 PASS
sh scripts/read-mail-outlook.sh --days 1 --mailbox all                               # inbox 最新 = 4915 (11:41) / sent 空
python3 - <<'EOF'   # USTC：三箱 ALL 计数 + SEARCH SINCE 30-Nov-2026 + BODY.PEEK 头（不改已读态）
import importlib.util, sys
spec = importlib.util.spec_from_file_location("rm","/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); sys.argv=["x"]; spec.loader.exec_module(rm)
M = rm.imaplib.IMAP4_SSL("mail.ustc.edu.cn", 993); M.login("xiaqinghuan@mail.ustc.edu.cn", rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    M.select(box, readonly=True)
    t,d = M.search(None,'ALL'); t,d2 = M.search(None,'(SINCE "30-Nov-2026")')
    print(box, len(d[0].split()), [i.decode() for i in d2[0].split()])
M.logout()
EOF
# ⇒ INBOX 10521 ['10519','10520','10521'] / "Junk E-mail" 240 [] / "Sent Items" 413 ['410','411','412','413']

# 9) patchwork kernel.org Anubis + wayland-devel 归档
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/i_pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'
grep -c -i anubis /tmp/i_pwk.out                                                      # 200 7046 / 7
curl -sS --noproxy '*' -A 'Mozilla/5.0' -w '%{http_code} %{size_download}\n' -o /tmp/i_wd.html \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/'   # 200 19217 → 0 comments / 1 participants
curl -sS --noproxy '*' -A 'Mozilla/5.0' -G --data-urlencode 'mlist=wayland-devel@lists.freedesktop.org' \
  --data-urlencode 'q=navigation intent on touchscreens' -o /tmp/i_hk.html 'https://lists.freedesktop.org/hyperkitty/search'
grep -o '[0-9]* messages\?' /tmp/i_hk.html | head -3; grep -c 'before my subscription' /tmp/i_hk.html    # 1 messages / 1
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /dev/null -w '%{http_code}\n' \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/message/179585895673.2877352.14872169215361909869@mail.ustc.edu.cn/'   # 404（旧 MID）
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /dev/null -w '%{http_code}\n' \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/message/179595257914.1293829.15127854622255335514@mail.ustc.edu.cn/'   # 404（重发件 MID，与 h 轮的 200 不一致）

# 门禁（只读；禁用 --help）
python3 scripts/reports-index.py --check            # 进 lane 前：reports/README.md 是最新的（898 篇）
python3 scripts/reports-orphan-check.py --check     # 进 lane 前：0 孤儿（898 篇全部有角度层合规指针）
```

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-i.md`（本文件，唯一写入面）
