# D10 通信跟踪 · 2026-11-30（j 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际 UTC）**：`2026-11-30T04:08:15Z`（= i 轮 `reports/comm-track-20261130-i.md` §0 的读数末点）→ 读数末点 `2026-11-30T04:46:08Z`（≈38 min）。
> **时钟核对**：本地 `date -u` = `2026-11-30T04:46:08Z` vs lore HTTP `date: Mon, 30 Nov 2026 04:46:09 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信 / 未回帖 / 未评论 / 未开 MR / 未改订阅 / 未改 `TASKS/` / 未改任何共享 README / 未 `git commit`。**唯一写入面 = 本文件**。
> **取数复用**既有脚本（`~/.local/bin/lore-query.py`、`~/.local/bin/read-mail-ustc.py`、`scripts/read-mail-outlook.sh`、`gh`）+ `/tmp/d10i_lore.py`（i 轮建立的通用四线程版，**本轮未新建任何脚本**）。
> **凭据**：GNOME PAT 经 `secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org` 读取（**55 B**），**未写入本文件或任何文件**；fd.o 仍**无任何 token**。
> **禁止项遵守**：**未**执行 `scripts/reports-index.py --help`（只跑 `--check`）。

---

## §0 三行结论

1. **本轮（≈38 min）九项必查全部零增量**：**零人类新信、零新评审、零新 pipeline、零新 commit**；四类「负向确认」全部与 i 轮**逐字相同** —— fd.o `#343` 仍 `user_notes_count=1` / `updated_at=2026-11-30T03:41:42.707Z`（**第 4 轮连续确认无第二条回复**），dwc3 v17 仍 `msgs=5` / 四类 trailer 全 0，salsa `#61` 仍 1 note（我方）、pipeline 仅 `1226187 failed`、heads 53，GNOME 七件 7/7 未变 + 组聚合 `0/0`。
2. **iris v4l2 线程（D10 新增必查项）仍停在 v3**：`t.mbox.gz` **gz 16939 B → 57949 B / `msgs=7`**，末封 = v3 cover `2026-11-28T02:36:28Z`；`linux-media` 倒序首条仍是 v3（`02:36:43Z`）；patchwork linuxtv `175036` **`state=under-review` / `check=success` / delegate `bryan.odonoghue@linaro.org` (`0xB0D`)** 三件逐字未变，v2 `175033` 仍 `superseded` ⇒ **v3 后 0 人类回复（静默 ≈50.2 h）**。
3. **两条通道口径变化要记账**：① **GNOME 直连 `--noproxy '*'` 本轮 7/7 全 406**（此时代理节点已是 `香港WAP-优化2`，i 轮「直连即 200」不再成立）⇒ **改走 `-x http://127.0.0.1:7890` 后 7/7 全 200**，七件读数因此仍是一手 `notes` 正文而非推断；② **fd.o `discussions.json` 连续第 2 轮 Anubis**（200 / 7432 B / 7 处），`#343` 正文仍读不到，结论继续只靠 `notes`+`updated_at`+Outlook 三信号。patchwork **kernel.org 仍 Anubis**（200 / 7043 B / 7 处，记「通道不可用」≠ 0 读数）。

---

## §1 逐条状态表（九项一项不落；「读数」列一律为原始输出值；「= i」= 与 i 轮逐字相同）

### 1.1 必查 ① — fd.o `wayland-protocols#343`：**有没有第二条回复？→ 没有**

| 项 | 本轮读数（04:41–04:42Z） | 增量 |
|---|---|---|
| `GET /api/v4/projects/wayland%2Fwayland-protocols/issues/343` | HTTP **200 / 4883 B**；`iid=343` `state=opened` `author=xuqianhui` `created=2026-11-29T12:16:32.171Z` **`updated=2026-11-30T03:41:42.707Z`** **`user_notes_count=1`** | **= i（三个关键字段逐字未变 ⇒ 无第二条回复）** |
| `/-/issues/343/discussions.json` | HTTP **200 / 7432 B**，正文仍是 **Anubis 挑战页**（`grep -c -i anubis` = **7**） | **连续第 2 轮不可用**（h 轮曾一次性 200、i 轮起 Anubis） |
| Outlook inbox 最新 | **`4915 * 2026-11-30 11:41 Yves Auxier (@orowith2os)  Re: wayland-protocols \| Navigation/… (#343)`**（= `03:41Z`）—— **其后无任何 inbox 条目** | **= i（0 新；`#343` 无第二条通知）** |
| 判读 | 三信号同向（`notes=1` / `updated_at` 停在 `03:41:42.707Z` / Outlook 无更新通知） | **第二条人类回复 = 无** |

**结论**：**#343 仍只有 1 条人类回复** ⇒ 不触发「追加回帖」分支；i 轮 §2-A 的决策（要不要投出既有草稿）**原样挂起**，草稿 `out/mail-20261130/fdo-343-reply.md` 仍在位。

### 1.2 必查 ② — iris v4l2 线程（`linux-media`）

| 项 | 读数 | 增量 |
|---|---|---|
| 线程 `t.mbox.gz`（v1 cover `<20261127152024.2149804-1-…>`；v2/v3 两个 MID 解析回同线程） | `ct=application/gzip`，**gz 16939 B → 57949 B**，**`msgs=7`**；逐封：`[1]` 我方 `-4/4`、`[2]` 我方 `-1/4`(cover)、`[3]` 我方 `-3/4`、`[4]` 我方 `-2/4`（均 `Fri, 27 Nov 2026 23:20:2x +0800`）、`[5]` **`Fri, 27 Nov 2026 16:04:09 +0000 Bryan O'Donoghue <bod@kernel.org>`** `<6505dda0-…@kernel.org>`、`[6]` 我方 v2 cover `11-28T08:37:37+0800`、`[7]` 我方 v3 cover `11-28T10:36:28+0800` | **= i（字节/封数/逐封作者逐字相同）** |
| **末封** | **`2026-11-28T02:36:28Z`（v3 cover `<20261128023628.24408-1-…>`）= 线程末封** | = i |
| v3 之后是否有人回 | **没有**。`linux-media` 倒序检索（`?q=iris colorspace&x=A`）首条仍是 `[PATCH v3] media: iris: fill in a default colorspace for decoded formats` **`2026-11-28T02:36:43Z`** | **0 人类回复（静默 ≈50.2 h）** |
| 线程 trailer | `reviewed-by=0` `tested-by=0` `acked-by=0` `reported-by=0` `signed-off-by=6` | = i（唯一人类评审仍是 Bryan `11-27T16:04:09Z`） |
| patchwork linuxtv **`175036`** | **`state=under-review`**、**`check=success`**、`archived=false`、`date=2026-11-28T02:36:28`、`name=[v3] …`、`delegate = id 68966 bryan.odonoghue@linaro.org (0xB0D)`、`series = 34987` | **= i（三件全未变）** |
| 我方提交者全量（前 12） | `175036 under-review`（v3）· `175033 superseded`（v2）· `174913/174907/174910 changes-requested`（v1 三封）· `168139/168136 new`（camss v2 10-31）· `167839/167842/167848 new`（camss 10-29）· `167575/167572 rejected`（camss v2 10-28） | = i |

**结论**：维护者最后人类消息仍是 **Bryan 的 v1 评审（11-27T16:04:09Z）**；**我方欠动作 = 无**（等 Bryan 对 v3 表态，不催）。

### 1.3 必查 ③ — dwc3 v17（cover `<20261130012603.189458-1-…>`）+ 两位主审活跃度

| 项 | 本轮读数 | 增量 |
|---|---|---|
| 线程 `t.mbox.gz` | `ct=application/gzip`，**gz 28060 B → 83658 B**，**`msgs=5`**；`[1]` `-3`、`[2]` `-4`、`[3]` `-2`、`[4]` `-1`（四封全 `Qianhui Xu`，`Mon, 30 Nov 2026 09:26:0x +0800`）、`[5]` **`sashiko-bot@kernel.org` `Mon, 30 Nov 2026 01:35:30 +0000` `<sashiko-outbox-240210@kernel.org>`** | **= i（封数/字节/末封逐字相同，0 新）** |
| 四类 trailer | **`reviewed-by` 0 · `tested-by` 0 · `acked-by` 0 · `reported-by` 0**；另 `signed-off-by` **3** | **= i（四类全 0）** |
| 线程 From 清单 | `Qianhui Xu` ×4 + `sashiko-bot@kernel.org` ×1 | 0 位人类评审者 |
| **Greg KH**（`f:gregkh`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-29T16:52:26Z`** — `Re: [PATCH] USB: hso: fix skb leak on device close and teardown`（`2026112954-sedan-unstamped-3781@gregkh`）；次条 `16:42:09Z`、三条 `14:07:00Z`（**均非我方 v17 线程**） | **= i（窗口内 0 封）** |
| **Thinh Nguyen**（`f:Thinh.Nguyen`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-25T02:49:23Z`** — `Re: [PATCH] usb: dwc3: skip extcon lookup for fixed-role mode`（`awZKeWuFsccOiJCC@vbox`） | **= i（静默 ≈5.8 天）** |
| 静默时长 | cover `01:26:00Z` → `04:46:08Z` = **200 min** | +38 min，仍属正常 |

**结论**：v17 唯一外部反馈仍是机器人「no issues」（**不得当审核背书、不得在 vN 覆盖信里引用**）；**我方欠动作 = 无，不催**。

### 1.4 必查 ④ — denialwm/droidloom（`gh` 登录态 `xiaquwan1001`）

| 对象 | 读数 | 增量 |
|---|---|---|
| `#79` | `open` `updated=2026-11-30T01:12:14Z` `comments=1`；评论仅 `7265933108 xiaquwan1001 2026-11-30T01:12:14Z` | **= i（维护者 0 回；现龄 ≈3 h 34 min）** |
| `#69` | `open` `updated=2026-11-28T01:55:36Z` `c=0` | = i |
| `#74` | `open` `updated=2026-11-29T02:36:46Z` `c=0` | = i |
| `#75` | `open` `updated=2026-11-29T02:36:50Z` `c=0` | = i |
| 新 issue（`state=all&sort=created&desc` 前 8） | `#79 2026-11-30T01:05:47Z`（最新）· `#78 11-29T10:08:14Z` · `#77 11-29T08:39:55Z` · `#76 11-29T06:57:21Z` · `#75` · `#74` · `#73 11-28T20:48:08Z` · `#72 closed` | **= i（无新件）** |
| 新 PR | `search?q=repo:denialwm/droidloom+type:pr` ⇒ **`total_count=0`** | = i（结构性 0） |
| 新 release | 仅 `packages 2026-09-11T13:09:20Z` | = i |
| 仓状态 / 新 commit | `pushed_at=2026-11-30T00:53:24Z`、`open_issues_count=36`；`commits?since=2026-11-30T04:08:15Z` ⇒ **`0`** | **窗口内 0 提交** |

### 1.5 必查 ⑤ — salsa `Mobian-team/devices/kernels/qcom-linux` `#61` + fork

| 项 | 读数 | 增量 |
|---|---|---|
| `#61` 主体 | HTTP 200 / 4298 B；`state=opened` `author=xuqianhui` `created=2026-11-29T13:01:48.181Z` `updated=2026-11-30T03:11:32.250Z` `user_notes_count=1` | **= i** |
| `#61` `discussions.json` | HTTP **200 / 8737 B**（字节数 = i）；JSON 顶格 list，**长度 1**；唯一 note `id=839158 created=2026-11-30T03:11:32.187Z author=xuqianhui system=False` | **= i（1 note 仍是我方自答；维护者 0 回，已 94 min）** |
| **pipeline** | `GET /projects/120653/pipelines?per_page=6`（200 / 323 B）⇒ **只有 1 条**：`1226187 failed ref=mobian-sm8750-7.2 sha=48bccc69 created=2026-11-30T03:09:27.955Z updated=2026-11-30T03:13:37.792Z` | **= i（无新 pipeline）** |
| fork heads | `git ls-remote --heads` ⇒ `48bccc6970e08dd51b4dd5874a0a37704d5278c5 refs/heads/mobian-sm8750-7.2`；**heads 总数 53** | **= i（53 未变，无新 push）** |
| fork `last_activity_at` | `2026-11-30T03:09:26.564Z`（`/projects/120653`，200 / 2108 B） | = i |

> **口径提醒**：fork CI 红**已定因**（Mobian 打包面 × Debian 通用 salsa-ci 的 `build`/`build i386`/`build source` 失败，非内容问题），见 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`。本轮仍**不把「红」当新问题**，只记「有没有新 pipeline」= **没有**。

### 1.6 必查 ⑥ — gitlab.gnome.org 七件（PAT 55 B；**直连 406 ⇒ 本轮改走 `-x http://127.0.0.1:7890`，7/7 全 200**）

| 对象 | `state` / `updated_at` / `user_notes_count` / `sha` | notes 总条数与**末 3 条** | 增量 |
|---|---|---|---|
| phosh `!2013`（16747） | `opened` / `2026-11-30T00:38:37.779Z` / **0** / `bc6975ae` | **2** 条，全 system（`00:38:42.292Z`、`00:38:44.170Z`）；pipelines 仍 `1155582 manual bc6975ae`(created `00:38:44.487Z` / updated `00:45:02.402Z`) + `1155581/1155580 canceled 2eb4ffc9` | **= i** |
| phoc `#125`（16763） | `opened` / `2026-11-28T09:42:12.077Z` / **13** | **20** 条；末 3：`11-28T08:50:53.677Z guidog`(人) → `09:40:36.516Z xuqianhui1001`(sys) → **`11-28T09:42:12.057Z xuqianhui1001`(人，我方)** | = i |
| phoc `!829`（16763） | `opened` / `2026-11-28T09:42:08.756Z` / **2** / `c2d2bf38` | **8** 条；末 3：`09:40:45.673Z`(sys) / `09:40:54.705Z`(sys) / **`09:42:08.734Z xuqianhui1001`(人)** | = i |
| phosh `!2005`（16747） | `opened` / `2026-11-27T08:24:39.948Z` / **3** / `5300355a` | **7** 条；末 3：`11-24T06:46:10.656Z`(sys) / `06:53:31.610Z`(sys) / **`11-27T08:24:39.881Z xuqianhui1001`(人)** | = i |
| stevia `#127`（19269） | `opened` / `2026-11-29T05:54:37.698Z` / **0** | **3** 条，全 system（`05:54:57.509Z` / `05:55:04.409Z` / `06:01:27.756Z`） | = i |
| stevia `!344`（19269） | `opened` / `2026-11-29T09:02:31.779Z` / **2** / `32d3f319` | **4** 条；末 3：`11-29T06:01:40.767Z`(sys) → **`11-29T07:45:58.731Z guidog`(人，对方)** → **`11-29T09:02:31.752Z xuqianhui1001`(人，我方)** | = i（仍等 guidog） |
| gmobile `!131`（22559） | `opened` / `2026-11-30T01:29:59.259Z` / **2** / `4865aa8d` | **7** 条；末 3：`11-28T09:39:36.240Z`(sys) → `11-28T09:40:15.485Z xuqianhui1001`(人) → **`2026-11-30T01:29:59.294Z xuqianhui1001`(sys，标题改写 = 父代理 T29 动作，非第三方)** | = i |
| 组聚合（窗口） | `groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T04:08:15Z` ⇒ **`0` / `0`**（两组均 HTTP 200） | — | **窗口内 0/0** |

> **通道备注（本轮新记账）**：`--noproxy '*'` 直连时**七件 7/7 = HTTP 406 / 0 B**（此时 `127.0.0.1:9090/proxies/节点选择` 的 `now` 已是 `香港WAP-优化2`，**i 轮记录的「直连即 200」本轮不成立**）；改 `-x http://127.0.0.1:7890` 后 **7/7 全 200**（`19269/issues/127` 探针 200 / 4464 B）。⇒ 判据：**406 = 出口未走代理，不等于 token 失效**（PAT 长度仍 55 B）。

### 1.7 必查 ⑦ — GitHub `linux-msm/hexagonrpc` PR `#31`

| 项 | 读数 | 增量 |
|---|---|---|
| PR 主体 | `open` `updated=2026-11-29T00:26:47Z` `sha=a23886a1` `mergeable=true` `mergeable_state=unstable` `review_comments=2` | **= i** |
| reviews（逐条） | `COMMENTED flamingradian 2026-11-28T16:55:55Z` → `COMMENTED xiaquwan1001 2026-11-29T00:26:47Z` | = i |
| inline review comments（2 条） | `flamingradian 2026-11-28T16:55:55Z hexagonrpcd/hexagonfs.c:452`、`xiaquwan1001 2026-11-29T00:26:47Z hexagonrpcd/hexagonfs.c:452` | = i |
| check / runs | check-runs 仅 **`DCO completed/success`**；workflow runs 最新 5 条全 `Build+test completed/action_required`（`46206410234 2026-11-29T00:26:45Z`、`45932485832 11-27T03:09:14Z`、`45931859495 11-27T03:02:53Z`、`45930247762 11-27T02:45:58Z`、`45928503504 11-27T02:28:11Z`） | **= i（首贡献者待维护者点批准）** |

### 1.8 必查 ⑧ — 双邮箱（USTC + Outlook）

| 通道 | 读数（原始） | 窗口内新信 |
|---|---|---|
| USTC 登录 | `read-mail-ustc.py` `get_pw()` 成功（keyring 未锁）；`IMAP4_SSL mail.ustc.edu.cn:993` 登录 OK | — |
| USTC `INBOX` | **`ALL=10521`**；`SEARCH SINCE 30-Nov-2026` ⇒ **`['10519','10520','10521']`**，`BODY.PEEK` 头：`10519 Mon, 30 Nov 2026 00:36:02 -0000 Patchwork <patchwork@linuxtv.org> [linux-media] Patch notification: 2 patches updated` · `10520 Mon, 30 Nov 2026 01:35:30 +0000 sashiko-bot@kernel.org Re: [PATCH v17 0/3] …` · `10521 Mon, 30 Nov 2026 09:39:14 +0800 Jie Gan <jie.gan@oss.qualcomm.com> Re: [PATCH 0/2] … TNOC AMBA` | **0**（末封 `10521` = `01:39:14Z` < 窗口起点 `04:08:15Z`；`ALL` 天花板 = `10521` ⇒ 无漏检） |
| USTC `"Junk E-mail"` | **`ALL=240`**；`SINCE 30-Nov` ⇒ **`[]`** | 0 |
| USTC `"Sent Items"` | **`ALL=413`**；`SINCE 30-Nov` ⇒ **`['410','411','412','413']`**（= 09:26 CST 那 4 封 v17） | **0 发信** |
| Outlook `--check` | **6/6 PASS**（himalaya 在位 / XOAUTH2 `len=1420` / inbox·junk·sent 三箱 SELECT） | 通道正常 |
| **Outlook inbox**（`--days 1 --mailbox all`） | 最新 5：**`4915 * 2026-11-30 11:41 Yves Auxier (@orowith2os) Re: wayland-protocols | …(#343)`**（= `03:41Z`）· `4912 11:13 Debian GitLab Failed pipeline 48bccc69` · `4909 11:13` 同 · `4905 09:58 GNOME Discourse [Summary]` · `4891 11-29 19:50 GitLab PAT created` | **0**（`4915` 之后无任何新条目） |
| Outlook junk | 首条仍 `161 2026-11-30 05:45 GoRaven …`（= `11-29T21:45Z`，窗口前） | 0 |
| Outlook sent | **空**（`--mailbox all` 的 sent 段落 0 行） | 0 发信 |
| ★必查①的结论来源 | Outlook 无 `#343` 新通知 **+** issue API `notes=1` / `updated_at` 未变 | 一致 |

### 1.9 必查 ⑨ — patchwork kernel.org 是否仍 Anubis

| 项 | 读数 | 增量 |
|---|---|---|
| patchwork **kernel.org** | `api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20` ⇒ HTTP **200 / 7043 B**（**非 JSON**），`grep -c -i anubis` = **7**，正文 `<title>Making sure you&#39;re not a bot!</title>` | **仍 Anubis（记「通道不可用」≠ 0 读数）** |
| patchwork **linuxtv**（对照） | 同轮 `patches/175036/` 200 / 15696 B、`patches/?submitter=…` 200 / 23852 B ⇒ **正常** | 覆盖不对称继续存在 |

---

## §2 需父代理决策 / 需处理项（只列真需要的）

| # | 事项 | 类型 | 建议 / 待选 |
|---|---|---|---|
| **A** | **fd.o `#343` 回帖草稿仍挂起（承 h/i 轮）**：草稿 `out/mail-20261130/fdo-343-reply.md`（3529 B）在位，**本轮第 4 次确认无第二条人类回复** ⇒ 「等第二条意见再回」的收益已为 0 | **需决策（写操作，本 lane 不做）** | 三选一：(a) **投出既有草稿**（推荐；回在同一 issue 面才对得上号，投递需**用户当批放行**）；(b) 先按 reviewer 两条方向（threshold-based / 不绑 `xdg-shell`）出 RFC 草案再回；(c) 继续等。**约束**：`#343` **正文本轮仍读不到**（`discussions.json` 连续 2 轮 Anubis、`/notes` 恒 401、fd.o 无 PAT）⇒ 草稿若引用对方原话，只能引用 h 轮那两次独立读数 |
| **B** | **本文件落盘后索引门禁会变红**：进 lane 前实测 `reports-index.py --check` = **`reports/README.md 是最新的（901 篇）`**、`reports-orphan-check.py --check` = **`CHECK OK: all 刻度 0 孤儿（901 篇…）`**（**当前是绿的**）；本文件为第 902 篇 | 需父代理跑一条命令 | 修法：`python3 scripts/reports-index.py`（**不要**用 `--help` 探测）；建议同时在 `TASKS/dim/D10.md` 追加单行指针：<br>`- comm-track-20261130-j.md — D10 通信跟踪 j 轮（只读，≈38 min）：九项零增量；fd.o #343 第 4 轮确认无第二回复（notes=1、updated_at 03:41:42.707Z 逐字未变）；iris v4l2 v3 后 0 人类回复（175036 under-review/check=success）；dwc3 v17 仍 5 封/四类 trailer 全 0（Greg 11-29T16:52:26Z、Thinh 11-25T02:49:23Z）；salsa #61 无新 pipeline/heads 53；GNOME 七件静默（直连 406 ⇒ 走 7890 代理）；hexagonrpc #31 仍 action_required；patchwork kernel.org 仍 Anubis。` |
| **C** | **GNOME 通道口径变了**：`--noproxy '*'` **7/7 = 406**（节点已是 `香港WAP-优化2`），`-x http://127.0.0.1:7890` **7/7 = 200** | 需确认 lane 标准写法 | 建议把本 lane 的 GNOME 取数固定为「**带 `-x http://127.0.0.1:7890`；406 先查是否漏了代理，再怀疑 token/节点**」，并回填 `TASKS/dim/D10.md` 的 11-30 通道节（现文写「直连 406 ⇒ 切节点才 200」，本轮实测**切节点后直连仍 406**，需更正为「必须走代理端口」）。**本条属更正，不是新阻塞** |
| **D** | **父代理中途转来的「cell 挂载读数」疑似投错 lane**：内容为 `getenforce` / `/proc/self/mounts` 327 行 / `droidloom` 92 行（`/sys/class` 41、`/sys/devices` 20、`/dev/socket` 13、`/vendor/lib64` 10、零散 8） | 需确认归属 | 与 D10 九项无交集；已按指示在 **§5 附录**给出「削减量 / 对现有功能风险 / 能否当阴性对照」三组分析（纯推理，**本 lane 无设备、未复核原始行**）。若本意发给 mount 削减 / droidloom 沙箱 lane，请以那边为准，本附录只作转呈 |

**观察项（无动作，合并记账）**：dwc3 v17 静默 200 min / 0 人类评审 / 四类 trailer 全 0；salsa `#61` 94 min 0 回；droidloom `#79` 3 h 34 min 0 回；iris v3 静默 50.2 h；hexagonrpc `#31` 仍 `action_required`。

---

## §3 残余风险

1. **窗口仅 ≈38 min**（`04:08:15Z` → `04:46:08Z`）。所有「0」均为分钟级结论，**不可外推全天**；尤其 dwc3（美西时段）与 iris（Bryan 在 +01 时区）在窗口内本就大概率静默。
2. **fd.o `#343` 的「无第二条回复」是负向结论**，依赖 `user_notes_count=1` + `updated_at` 停在 `03:41:42.707Z` + Outlook 无新通知。`updated_at` 未动可排除「只改描述/加标记不发 note」的情形，但**正文读不到**（Anubis/401，连续 2 轮）⇒ 若对方在正文里编辑了技术条件而无 note，本轮不可见。
3. **iris 线程判据的边界**：lore 把 v1/v2/v3 并成同一线程（三个 MID 的 `t.mbox.gz` 字节/封数完全相同），且 v2/v3 均为单补丁、线程里只出现 cover。故「末封 = v3 cover」等价于「v3 之后无人回」，但严格说只覆盖 lore 的归并结果；缓解证据 = `linux-media` 倒序检索首条仍是 v3（`02:36:43Z`）。
4. **GNOME 406 的口径风险**：本轮 406 是「漏走代理」而非权限问题。若下一轮有人据此判定「PAT 失效/账号被限」，会得出错误结论。已在 §2-C 要求更正 `TASKS/dim/D10.md` 11-30 通道节（**本 lane 不改共享文档**）。
5. **patchwork 覆盖不对称**：kernel.org 仍 Anubis、linuxtv 正常 ⇒ dwc3 v17、TNOC、elden、battmgr、pstore、fastrpc 的 `state/delegate/checks` 本轮**全盲**，只能靠 lore 邮件面判断；若其中某系列被标 `changes-requested`/`superseded`，本报告看不到。
6. **salsa 写面未碰**：`jobs/<id>/trace` 仍 401（无 token）。CI 红定因结论引自 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`，本 lane **未独立复核**该结论，只核了「没有新 pipeline」这一事实。
7. **Outlook `4912`/`4909` 两封同题 CI 通知**（`03:13Z`，窗口前）仍未读正文（避免改已读态），与父/子 pipeline 的一一对应未查；不影响本轮计数。
8. **索引门禁**：本文件落盘后 `reports/README.md` 会变「过期」（进 lane 前实测 **901 篇 / 0 孤儿 / 绿**，本文件为第 902 篇）⇒ **预期内**，非仓库损坏。
9. **§5 附录无一手读数**：全部数字由父代理在 cell 内测得，本 lane 无设备访问权、未复核，也**未**执行任何 `mount`/`umount`/`getenforce` 类命令。其中的「风险」「阴性对照」判断是**结构性推理**（据 droidloom 仓库与 sysfs/socket/图形链的耦合方式），不是实测结论。

---

## §4 原始命令（可复现，节选）

```bash
# 时钟
date -u +%FT%TZ                                              # 2026-11-30T04:46:08Z
curl -sI --noproxy '*' https://lore.kernel.org/all/ | grep -i '^date:'   # date: Mon, 30 Nov 2026 04:46:09 GMT

# ① fd.o #343（两条通道）
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
#   ⇒ 200 / 4883 B / state=opened / updated=2026-11-30T03:41:42.707Z / user_notes_count=1
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/j_fdo343d.json -w '%{http_code} %{size_download}\n' \
  'https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343/discussions.json'
grep -c -i anubis /tmp/j_fdo343d.json                          # 200 / 7432 / 7  ⇒ 仍 Anubis

# ②③ lore 四线程（脚本 i 轮已建，本轮未新建）
python3 /tmp/d10i_lore.py     # dwc3-v17: gz 28060 / 83658 B / msgs=5 / [5] 01:35:30Z sashiko-bot
                              # iris-v1|v2|v3: gz 16939 / 57949 B / msgs=7 / [7] 11-28T10:36:28+0800
                              # trailers: reviewed-by=0 tested-by=0 acked-by=0 reported-by=0
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-media/?q=iris+colorspace&x=A'   # 首条 v3 2026-11-28T02:36:43Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3Agregkh&x=A'          # 首条 2026-11-29T16:52:26Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3AThinh.Nguyen&x=A'    # 首条 2026-11-25T02:49:23Z
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/'                    # 200 / 15696 / under-review / check=success
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=12'   # 200 / 23852

# ④ droidloom
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'
gh api repos/denialwm/droidloom/issues/79/comments --jq '.[]|"\(.id) \(.user.login) \(.created_at)"'
for i in 69 74 75; do gh api repos/denialwm/droidloom/issues/$i --jq '"#\(.number) \(.state) \(.updated_at) c=\(.comments)"'; done
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"#\(.number) \(.state) \(.created_at)"'
gh api 'search/issues?q=repo:denialwm/droidloom+type:pr' --jq .total_count            # 0
gh api repos/denialwm/droidloom/releases --jq '.[]|"\(.tag_name) \(.published_at)"'  # packages 2026-09-11
gh api repos/denialwm/droidloom --jq '"pushed=\(.pushed_at) open_issues=\(.open_issues_count)"'
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T04:08:15Z' --jq 'length'    # 0

# ⑤ salsa #61 + fork
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'   # 200/4298 notes=1
curl -sS --noproxy '*' 'https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/issues/61/discussions.json'      # 200/8737 list len 1
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=6'                              # 仅 1226187 failed
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653'                                                   # last_activity 03:09:26.564Z
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git > /tmp/j_heads.txt; wc -l < /tmp/j_heads.txt   # 53
grep 8750 /tmp/j_heads.txt                                                                   # 48bccc69… refs/heads/mobian-sm8750-7.2

# ⑥ GNOME 七件（PAT from secret-tool；★必须带 -x 代理，直连 = 406）
TOK=$(secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org)            # len 55
for p in 16747/merge_requests/2013 22559/merge_requests/131 16763/merge_requests/829 16763/issues/125 \
         16747/merge_requests/2005 19269/merge_requests/344 19269/issues/127; do
  curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p"
  curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p/notes?per_page=100&sort=asc"
done
curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2013/pipelines?per_page=10'
for k in issues merge_requests; do curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" \
  "https://gitlab.gnome.org/api/v4/groups/World%2FPhosh/$k?state=all&updated_after=2026-11-30T04:08:15Z"; done   # 0 / 0
# 反例（本轮实测）：--noproxy '*' 时 7/7 = 406 / 0 B，即使 9090 的 now 已是 香港WAP-优化2
curl -sS --max-time 10 'http://127.0.0.1:9090/proxies/节点选择' | python3 -c "import json,sys;print(json.load(sys.stdin)['now'])"

# ⑦ hexagonrpc #31
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) upd=\(.updated_at) sha=\(.head.sha[0:8]) mergeable=\(.mergeable) ms=\(.mergeable_state) rc=\(.review_comments)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/reviews --jq '.[]|"\(.state) \(.user.login) \(.submitted_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/comments --jq '.[]|"\(.user.login) \(.created_at) \(.path):\(.line)"'
gh api "repos/linux-msm/hexagonrpc/commits/a23886a1e4b5b62de30b20cf78740af99e360c67/check-runs" --jq '.check_runs[]|"\(.name) \(.status)/\(.conclusion)"'
gh api 'repos/linux-msm/hexagonrpc/actions/runs?per_page=5' --jq '.workflow_runs[]|"\(.id) \(.status)/\(.conclusion) \(.created_at)"'

# ⑧ 邮箱
sh scripts/read-mail-outlook.sh --check                            # 6/6 PASS
sh scripts/read-mail-outlook.sh --days 1 --mailbox all             # inbox 最新 4915 (11:41) / junk 161 / sent 空
python3 - <<'EOF'   # USTC：三箱 ALL 计数 + SEARCH SINCE 30-Nov-2026 + BODY.PEEK 头（不改已读态）
import importlib.util, sys
spec = importlib.util.spec_from_file_location("rm","/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); sys.argv=["x"]; spec.loader.exec_module(rm)
M = rm.imaplib.IMAP4_SSL("mail.ustc.edu.cn", 993); M.login("xiaqinghuan@mail.ustc.edu.cn", rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    M.select(box, readonly=True)
    t,d = M.search(None,'ALL'); t,d2 = M.search(None,'(SINCE "30-Nov-2026")')
    print(box, len(d[0].split()), [i.decode() for i in d2[0].split()])
M.select("INBOX", readonly=True)
for i in ["10519","10520","10521"]:
    print(i, M.fetch(i,'(BODY.PEEK[HEADER.FIELDS (DATE FROM SUBJECT)])')[1][0][1].decode('utf-8','replace').replace('\r\n',' ')[:140])
M.logout()
EOF
# ⇒ INBOX 10521 ['10519','10520','10521'] / "Junk E-mail" 240 [] / "Sent Items" 413 ['410','411','412','413']

# ⑨ patchwork kernel.org Anubis
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/j_pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'
grep -c -i anubis /tmp/j_pwk.out                                # 200 / 7043 / 7

# 门禁（只读；禁用 --help）
python3 scripts/reports-index.py --check                        # 进 lane 前：reports/README.md 是最新的（901 篇）
python3 scripts/reports-orphan-check.py --check                 # 进 lane 前：CHECK OK: all 刻度 0 孤儿（901 篇）
```

---

## §5 附录 — 父代理中途转来的 cell 挂载读数（**非 D10 九项之一，纯转呈 + 推理，本 lane 无设备/未复核**）

> 来源：父代理 2026-11-30 运行中转向消息（cell 内现场读数）。本节**不含**本 lane 任何一手测量；本 lane **未**执行 `mount`/`umount`/`getenforce`/`/proc/self/mounts` 类命令。归属见 §2-D。

### 5.1 读数与削减量

| 组 | 条目数 | 占 `droidloom` 相关行 | 占全部 327 行 |
|---|---:|---:|---:|
| `/sys/class` | 41 | 44.6 % | 12.5 % |
| `/sys/devices` | 20 | 21.7 % | 6.1 % |
| `/dev/socket` | 13 | 14.1 % | 4.0 % |
| `/vendor/lib64` | 10 | 10.9 % | 3.1 % |
| 其余零散 | 8 | 8.7 % | 2.4 % |
| **`droidloom` 合计** | **92** | 100 % | **28.1 %** |

- 前三组（sysfs 61 + socket 13 + graphics 10）= **74 行**，占 `droidloom` 相关行的 **80.4 %**、占全部挂载的 **22.6 %**。
- 削减上限：**327 → 253 行（−74，−22.6 %）**；若连零散 8 条一并去掉 = **327 → 235（−92，−28.1 %）**。
- `getenforce` = **Disabled** ⇒ 削减后不会出现「挂载成功但被 SELinux policy 拒」的二义性，读数干净（对阴性对照是**有利条件**）。

### 5.2 三组对现有功能的耦合风险

1. **`/sys/class` + `/sys/devices`（61 行）= sysfs 桥** — **风险：低，可作阴性对照首选。**
   性质 = 只读、单文件级、目标路径固定；上层（宿主 App / compositor）按需读 `backlight`、`power_supply`、`thermal`、`net`、`drm` 之类。缺一条的失败模式是**该路径 ENOENT / 功能静默丢失**，而不是整链崩溃；且「谁在用」可由 `grep` 宿主侧 open 路径直接判定。⇒ **适合单独砍一半做对照实验**（例：先只砍 `/sys/devices` 那 20 条，保留 `/sys/class` 41 条）。
   注意：`/sys/class` 41 条里若含 **`/sys/class/net`**，会连带影响网络枚举（droidloom 的 netd/代理面）；若含 **`/sys/class/drm`**，会影响显示枚举。**砍之前应先按二级子目录分组列清单**，别按「41 条」一刀切。

2. **`/dev/socket`（13 行）= Android 守护通信面** — **风险：高，不宜当阴性对照。**
   socket 是**连接语义**：缺一个 → `connect()` 失败 → 上层要么 hard-fail 要么无限重试，两种都**不产生可判读的「轻微降级」**。且该组混合了 binder/属性/logd 类与可能的图形侧（gralloc/allocator/vndservicerd）通道，**失败归因困难**（砍掉后黑屏，无法区分是 socket 缺失还是图形驱动缺失）。⇒ 只能作为「已知会坏」的**正对照**，不能作阴性对照。

3. **`/vendor/lib64`（10 行）= 图形驱动 blob（Vulkan/GLES/EGL 链）** — **风险：高，且是硬依赖，绝不能当阴性对照。**
   缺 → `dlopen()` 返回 NULL → EGL/Vulkan 初始化失败 → 应用直接黑屏或 abort。由于是**硬依赖 + 失败非静默**，它与「削减是否安全」这个问题的答案强耦合，会把两个变量混在一起。

### 5.3 建议的阴性对照设计（若这条真要走 mount 削减 lane）

- **对照组**：只砍 `/sys/devices`（20 条）或 `/sys/class` 的子集，**保留** `/dev/socket` 13 与 `/vendor/lib64` 10。
- **判据**：图形链（合成器出帧 + EGL 初始化）+ sysfs 桥（`backlight`/`power_supply` 读数）**两组指标同时**不变 ⇒ 才可宣称「砍 sysfs 组不影响现有功能」。
- **不要**用「应用能启动」当唯一判据：`/vendor/lib64` 缺失时很多应用会先在 llvmpipe/软件路径上「看起来能启动」，掩盖真实耦合。
- `getenforce` = Disabled 使结论可外推到「SELinux 不介入时的净效果」；若目标设备实际是 Enforcing，本结论**不可直接迁移**。

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-j.md`（本文件，唯一写入面）
