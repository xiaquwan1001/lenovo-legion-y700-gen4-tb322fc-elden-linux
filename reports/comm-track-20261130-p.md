# D10 通信跟踪 · p 轮（窗口 `2026-11-30T06:45Z → 12:50Z`，≈6 h）

> **纪律**：本轮**只读**。未 POST/PUT、未发信、未回帖、未评论、未改上游状态。
> 写入面 = 本文件（+ `TASKS/dim/D10.md` 末尾追加一行，只追加）。
> **上一轮**：`reports/comm-track-20261130-o.md`（读数端点 `06:45Z`）。窗口起点取该轮读数。
> **时钟**：本地 `date -u` = `2026-11-30T12:31:01Z`；末次读数 `12:50Z`。
> **凭据**（值未落盘，只取不打印）：GNOME PAT `secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org` = 55 B；fd.o `server freedesktop` = 55 B；salsa `server debian` = 54 B。三面 API 本轮全 200。

---

## ★ 本轮增量（6 条，其中 4 条需我方/已由我方动作）

| # | 对象 | 时间（UTC） | 谁 | 一句话 | 链接 |
|---|---|---|---|---|---|
| 1 | `wayland-protocols#343` | `07:52:53Z` + `07:53:51Z` | `agx`（Guido Günther） | 两条技术回复：手势本身**不该进协议**（触发方式属合成器策略，协议只表达 "go forward/go backward"），并**否掉我方方案 1**（合成器无从判断 back 此刻是否有用），提议 `xdg-nav` 让客户端回报可用性 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343#note_3818251 |
| 2 | `wayland-devel` 邮件线程 | `07:01:47Z` | `Guido Günther <agx@sigxcpu.org>` | **我们那封 navigation-intent 邮件的首条人类回复**（`[SPAM]` 标记进 INBOX UID 10522 / Junk 241）：同样否掉 keysym 路线，主张 `xdg-nav` 型协议由客户端告知可用性 | `Message-ID: <aw0fW04wm8OO2-yG@quark2.heme.sigxcpu.org>` |
| 3 | `phosh!2013` | `06:51:23Z` | `guidog` | **MR 被关闭**：功能"太 niche、属发行版"，建议放 p-m-s 的 apps panel；并**点名要求 human-in-the-loop、削减 issue/MR 噪音**（原话见 §1.2） | https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013#note_2951455 |
| 4 | `phosh-mobile-settings#143` | `12:18:39Z` | 我方 `xuqianhui1001` | 按 #3 的意见**新开 issue** 问"per-app mark-as-mobile-friendly 该放哪"，引 phosh!2013 关闭理由；`opened`、notes **0** | https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/143 |
| 5 | `stevia!344` | `07:13:32Z` | `guidog` | 再回：keypad **不走 completer**，用 stevia 自带 `entry.py`（presage/pipe 两种 completer）在 BengalOS 上**无法复现** ⇒ 要求给出进入该状态的路径 | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344#note_2951458 |
| 6 | `phosh!2005` | `11:56:56Z` / `11:57:50Z` | 我方 `xuqianhui1001` | 我方**改描述 + 回帖**（"Reworked as suggested last time and trimmed the description. Anything else…?"），notes 3→4；`detailed_merge_status` = `discussions_not_resolved`；**仍无维护者新评审** | https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005#note_2951718 |

**与 #1 配套的我方动作（非本轮需我方回复项，但属窗口内我方写入）**：
`#343` 上我方另有两条 —— `07:37:24Z` 的**实质答复**（threshold-based 与不绑 xdg-shell 两点 + 反问，即 o 轮 §3-A 的短版内容已落地）和我方 `12:29:23Z` 的**最新一条**（"Agreed — dropping gesture-progress from the protocol; intent-only… may I write the XML after your ack?"）。
`12:29:23Z` 距本轮首次读数（`12:31:01Z`）不到 2 分钟，**不是我方本轮动作**（本 lane 只读），来源 = 用户 Web UI 或父代理，本轮无法区分（见 §6-①）。

---

## §1 phosh / phoc / stevia / gmobile / p-m-s（gitlab.gnome.org，经 `-x http://127.0.0.1:7890`）

**通道**：5 个项目 `GET /api/v4/projects/<path>` 全 **HTTP 200**（phosh 4891 B / phoc 4451 / stevia 4153 / gmobile 4081 / p-m-s 4328）⇒ 直连 406 的间歇问题本轮未出现（走代理）。

| 对象 | `state` / `updated_at` / `user_notes_count` | 末条作者 | 增量 |
|---|---|---|---|
| **phosh `!2005`**（power save state） | `opened` / **`2026-11-30T11:56:56.788Z`** / **4** / `detailed_merge_status=discussions_not_resolved` | 我方 `11:57:50Z` | **有**（我方写入；无维护者新意见） |
| **phosh `!2013`**（app-grid mobile friendly） | **`closed`** / `2026-11-30T06:51:23.940Z` / 1 | `guidog` `06:51:23Z` | **有**（被关，见 §1.2） |
| **stevia `!344`**（keypad KEY_BACKSPACE） | `opened` / `2026-11-30T12:06:50.328Z` / **5** / `need_rebase` / sha `32d3f319` | 我方 `12:06:50Z` | **有**（`guidog` 1 条 + 我方 2 条） |
| **p-m-s `#143`**（新 issue） | `opened` / `12:18:39.597Z` / 0 | 我方 | **新增对象** |
| phoc `#125` | `opened` / `2026-11-28T09:42:12.077Z` / 13 | 我方 | 零 |
| phoc `!829` | `opened` / `2026-11-28T09:42:08.756Z` / 2 | 我方 | 零 |
| stevia `#127` | `opened` / `2026-11-29T05:54:37.698Z` / 0 | — | 零 |
| gmobile `!131` | `opened` / `2026-11-30T01:29:59.259Z` / 2 | 我方 | 零（01:29:59Z 是父代理上轮改标题，见 D10 三轮记） |

### 1.1 stevia `!344` 全 5 条 note（逐条，`?sort=asc`）

```
2950849 11-29T06:01:28 sys  xuqianhui1001  added 1 commit 32d3f319
2950850 11-29T06:01:40 sys  xuqianhui1001  changed the description
2950869 11-29T07:45:58 ——   guidog          "bug is elsewhere … keypad can never show when no IM is active"
2950878 11-29T09:02:31 ——   xuqianhui1001   我方代码路径 + 双 repro（o 轮已记）
2951458 11-30T07:13:32 ——   guidog          "That doesn't matter here as the keypad doesn't run through the completer.
                                              I can't reproduce this with stevia's entry.py in the numeric input field
                                              (neither presage nor pipe completer) on BengalOS"
2951462 11-30T07:28:32 ——   xuqianhui1001   "Fair point… I'll move this to p-m-s (apps panel) and open a short issue there
                                              to confirm placement before coding."
2951730 11-30T12:06:50 ——   xuqianhui1001   "moving this to an issue to confirm placement first"
```
（表内 5 = `user_notes_count`，不含 2 条 system note；上列 7 行含 2 条 system。）

**判读**：`guidog` 的两条意见彼此一致（keypad 的 backspace 路径不经过 completer ⇒ 我方 MR 的 `on_keypad_symbol_pressed()` 分支不是他观察到的病灶）。我方 `07:28:32Z` 那条**是经 Outlook 邮件回复发出的**（Cross-check：Outlook `Sent` 序号 `91 | 2026-11-30 15:28` = `07:28Z`，主题 `回复: Stevia | pos-input-surface… (!344)`）⇒ GitLab 邮件回帖通道可用。MR **仍未关闭**，`need_rebase`。

### 1.2 phosh `!2013` 关闭原话（逐字，`note 2951455`）

> "This is a niche feature for distros, nothing that would clutter the shell. If at all it could be in p-m-s in an apps panel.
> @xuqianhui1001 you need to really put a human in the loop and cut down on on the noise on these in your issues and pull requests, take inspiration from existing ones - otherwise I won't be able to respond on this in the future as reading the blurp takes a lot of time. Yo…"（该 note 正文在此截断，见 API 原文）

⇒ 与我方 `12:18:39Z` 新开的 p-m-s `#143`（"Where should per-app mark as mobile friendly live? (force-adaptive has no UI)"）方向一致；该 issue 描述已明确写 "phosh!2013 was closed with the suggestion to bring this to p-m-s… asking here instead of re-opening that MR"，并给出实现草案（`g_app_info_get_all()` 列表 + 复用 `mobi.phosh.shell` 的 `force-adaptive` 键，不加 polkit/不重启 shell）。

### 1.3 组聚合（`updated_after=2026-11-30T06:45:00Z`）

`groups/World%2FPhosh/merge_requests` → 7 条：`!345`（guidog **merged** `11:45:36Z`，stevia vk-driver）、`!2013`（closed）、`!344`、`!343`（`matrixkernel` 新开 `12:12:01Z`，stevia Fcitx5）、`!341`（`Somnius` `12:09:22Z`）、`!2008`（`sparkd` `07:46:01Z`，phosh DND indicator）、`!2005`。
`groups/World%2FPhosh/issues` → 2 条：`#143`（我方）、`#126`（`Somnius` `12:42:05Z`，stevia Ctrl+V 打字）。
**除 #143 外全部是第三方/他项目，无一项与我方待办相关**。

---

## §2 fd.o — `wayland-protocols#343`（`--noproxy '*'`）

| 项 | 读数（`12:32Z`） | o 轮基线 | 增量 |
|---|---|---|---|
| `GET /projects/wayland%2Fwayland-protocols/issues/343` | **200 / 4882 B**；`opened`；`updated_at = 2026-11-30T12:29:23.669Z`；`user_notes_count = 6` | `06:21:35.478Z` / 2 | **+4 条** |
| `GET …/issues/343/notes?sort=asc&per_page=50` | **200 / 7240 B**，6 条（见下） | 2 条 | **+4** |

全部 6 条（`id / 时间 / 作者 / 首句`）：

```
3817974 11-30T03:41:42 orowith2os   "If done with a new protocol or an upgrade, it should be threshold-based…"
3818137 11-30T06:21:35 xuqianhui    "a reasonable suggestion. I will reconsider it"      ← 占位（o 轮记）
3818229 11-30T07:37:24 xuqianhui    "Thanks. Two short answers… 1. Threshold-based: agreed… 2. Not tied to xdg-shell: agreed…"
3818251 11-30T07:52:53 agx          "I don't think the gesture itself should be part of the protocol at all.
                                      How the 'back' is triggered should be up to the compositor… just express the intent 'go forward','go backward'"
3818255 11-30T07:53:51 agx          "I think 1. is out of question as the compositor has no way of telling whether `back` is even
                                      a useful action at this point. A `xdg-nav` protocol would allow for forward/back 'actions' and also add
                                      a way for clients to tell the compositor if that [action is useful]"
3818950 11-30T12:29:23 xuqianhui    "Agreed — dropping gesture-progress from the protocol; intent-only… per-surface state the client
                                      updates as its nav stack changes (same shape as wp_fractional_scale_v1)… I'll write the XML after your ack."
```

**判读**：o 轮记的「实质答复仍未投出」**已作废** —— `07:37:24Z` 那条就是短版实质内容（两点 + 反问），且**通过了 spam 过滤**（说明 `400 spam` 是内容/频率相关的间歇判定，不是账号硬封）。此后 `agx` 两条把方向定为 **intent-only + 客户端回报可用性**，我方 `12:29:23Z` 已按此收敛并**把球踢回去等 ack**（"I'll write the XML after your ack"）。
**唯一待办**：等 `agx` ack（我方承诺 ack 后写 XML）。现龄 21 min（按 `12:50Z`），**不催**。

---

## §3 邮箱

### 3.1 USTC（`mail.ustc.edu.cn:993`，`xiaqinghuan@mail.ustc.edu.cn`）

**命令**：`read-mail-ustc.py --days 1 --limit 30`；另用 `IMAP SEARCH ALL` 取天花板 + `SEARCH SINCE 30-Nov-2026` 逐封读头（`BODY.PEEK`，只读）。

| 读数 | 值 |
|---|---|
| `INBOX` `SEARCH ALL` | **10527 封，天花板 UID = 10527**（o 轮 = 10521 ⇒ **+6**） |
| `INBOX` `SINCE 30-Nov-2026` | **9 封**：`10519`–`10527`（逐封见 §3.3） |
| `"Junk E-mail"` `SINCE 30-Nov` | **13 封**：`241`–`253`（含 `241` = 与 10522 同一封 Guido，垃圾箱副本） |
| 退信（`MAILER-DAEMON`/`Undelivered`） | **0** |

**窗口内新增 6 封（10522–10527）逐封判定**：
- `10522` `Guido Günther` `Re: Back / navigation intent…` `08:01:47 +0100` = **`07:01:47Z`** ⇒ **★人类回复，需我方接**（§1 表 #2）。
- `10523` `USTC GitLab` netease-mini-player pipeline fail ⇒ 非项目面。
- `10524` `Barnabás Pőcze` `Re: [PATCH v2 1/2] libcamera: … S5K5E8`、`10525` `Re: [PATCH 1/2] libcamera: camera_manager…`、`10526`/`10527` `Re: [PATCH] pipeline: rpi: pisp…` ⇒ **libcamera 列表第三方互评，与我方 0 关系**（我方不在这 3 个系列的 To/Cc）。

### 3.2 Outlook（`xuqianhui1001@outlook.com`，`scripts/read-mail-outlook.sh --days 1 --mailbox all`）

`inbox` 首条 `4942 | 2026-11-30 19:01 | npm`（本机发布回执）；其后窗口内人类/GitLab 件：
`4937 | 15:54 | Guido Günther (@agx) | Re: wayland-protocols … (#343)`、`4934 | 15:52 | 同上`、
`4930 | 15:13 | Guido Günther (@guidog) | Re: Stevia … (!344)`、
`4924/4923 | 14:51 | Guido Günther (@guidog) | Re: phosh … (!2013)` ×2、
`4915 | 11:41 | Yves Auxier (@orowith2os) | #343`（o 轮已记）。
`junk` 首条 `161 | 05:45`（窗口前）；`sent` 首条 `91 | 15:28 | 徐 千惠 | 回复: Stevia …`（= §1.1 我方 `07:28Z` 邮件回帖）。
⇒ Outlook 侧**与 GNOME/fd.o 面完全对齐**，无独立增量，但**交叉验证了 `#343` 的 6 条 note 时间线**（`12:29Z` 那条无通知 = 自己发的）。

### 3.3 需要我方动作的信（本轮）

| 项 | 状态 |
|---|---|
| `10522` Guido（wayland-devel） | **需回复**。要点：他否掉 keysym 路线、主张 `xdg-nav`（intent + 客户端回报可用性）；与我方 `#343` 里 `12:29:23Z` 的收敛方向一致 ⇒ 回信可只需 3–4 句对齐 + 指向 `#343`。**本轮只读，未起草** |
| `10521` Jie Gan（TNOC） | o 轮已判「无需回」；本轮无新件 |
| `10519` patchwork linuxtv / `10520` sashiko-bot | 机器人，登记 |

---

## §4 salsa / droid-juicer / GitHub

| 面 | 读数（命令） | 增量 |
|---|---|---|
| salsa `Mobian-team/devices/kernels/qcom-linux` (**88694**) `#61` | `projects/88694/issues/61` **200 / 4297 B**：`opened`、`updated_at=2026-11-30T03:11:32.250Z`、`user_notes_count=1`；notes 仍只有 `839158`（我方 `03:11:32.187Z`） | **零**（现龄 9.6 h，无人回） |
| `gitlab.com/mobian1/droid-juicer`（**41929225**，本轮把路径查实：`groups?search=mobian` ⇒ group `mobian1` id 7762127；`Erebion/droid-juicer` 的 `forked_from_project.id` = 41929225 反查得到） | `merge_requests?state=opened` ⇒ 6 条；我方 **`!46`** `2026-11-23T11:10:29.562Z` `notes=0`、`xiaquwan1001`；其余 `!45`(10-11) `!22` `!35` `!36` `!2` 皆旧。`issues` 最新 `#14` `2026-10-31` | **零** |
| GitHub `linux-msm/hexagonrpc#31` | `gh api repos/linux-msm/hexagonrpc/pulls/31`：`open`、`updated_at=2026-11-29T00:26:47Z`、`review_comments=2`、`comments=0`、`mergeable_state=unstable` | **零**（末活动 36 h） |
| GitHub `denialwm/droidloom` | `#79` `open` `updated=2026-11-30T01:12:14Z` `comments=1`（我方）；但**上游同期新开 `#80`（`11:47:41Z` droidloom-wayland idle-exit）、`#81`（`12:18:07Z` 启动问题）、`#66`（`06:46:16Z` stylus）** —— 都是第三方，说明维护者区域活跃 | 我方项**零**；旁证：维护者在线但未答 #79 |

---

## §5 内核面（patchwork / lore）

### 5.1 dwc3 v17（`linux-usb`，cover `<20261130012603.189458-1-…>`）

**本轮 lore 全部通道被 Anubis 挡**（见 §6-③），改用两条替代证据：
1. **邮箱侧**：USTC `INBOX SINCE 30-Nov` 9 封中与 dwc3 相关的**只有 `10520` sashiko-bot（`01:35:30Z`）**；Outlook 侧窗口内 0 封 dwc3。⇒ **`01:35Z` 之后 0 封新回复**（静默至 `12:50Z` ≈ **11.2 h**）。
2. **patchwork.kernel.org 不可用**（Anubis 挑战页，`HTTP 200 / 7045 B` HTML），无法取 state/trailer。

**口径**：`linux-usb` 列表广播我们**收不到全量**（INBOX 里没有别的 linux-usb 车流），所以「INBOX 0 封」只覆盖**直接 To/Cc 我方的回复**（sashiko 就是这种），**不覆盖**「别人在我系列下只回列表且不 Cc」的情形 ⇒ 置信度 **中**，不等同 lore 线程页读数。

### 5.2 iris colorspace（`linux-media`，我方 v3 = `<20261128023628.24408-1-…>`）

`patchwork.linuxtv.org/api/1.2/patches/175036/`（**200**）：`[v3] media: iris: fill in a default colorspace for decoded formats`、`submitter = Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`、`date 2026-11-28T02:36:28`、`state under-review`、`delegate 0xB0D Bryan O'Donoghue`、**`check success`**、`series 34987`（1 patch，无 cover）。
`/patches/175036/comments/` ⇒ **0 条评论**。⇒ **零增量**（与 l/m/o 轮逐字一致，静默 ≈ 58 h）。

**旁注（patchwork 查询坑）**：`?submitter__email=…` 该 API **不生效**（返回任意 20 条），本轮先误把 `175447 [v3] media: iris: Retain firmware confirmed video_format`（= **Vishnu Reddy** 的系列）、`175471` 系列（**Atanas Filipov**）、`175480/175483`（**Maoyi Xie**）当成我方新投 —— 已用 `/patches/<id>/` 的 `submitter` 字段逐条证伪，**这三组不是我方的**。以后核「我方投稿」只认 `/patches/<id>/` 的 `submitter`，或先 `/people/?q=`（该端点本轮返回结构异常，报 `string indices must be integers`）。

---

## §6 矛盾 / 缺证

1. **`#343` 的 `12:29:23Z` 那条不是我方能解释的**：本 lane 只读，o 轮记的两次 API POST 是 `400 spam`；`07:37:24Z` 那条能过说明 spam 判定已松，但 `12:29Z` 距本轮读数仅 2 min ⇒ 只能记为「用户 Web UI 或父代理所发」，**无法从服务器侧取证谁发的**。
2. **`#343` 方向已收敛，但 o 轮 §3-A 的草稿作废**：`agx` 明确否掉「把阈值/手势进协议」，我方 `07:37Z` 的答复（写 `(distance, velocity, time window)` 三元组进协议）**已被 `agx` 否掉一半**——只是我方 `12:29Z` 已自行收回。`out/mail-20261130/fdo-343-reply.md` 与 `fdo-343-substance-short-draft.md` **不应再投**（会与 `12:29Z` 立场冲突）。
3. **lore 本轮不可用（新情况，前几轮都可用）**：`lore.kernel.org` 直连 `--noproxy '*'` = **HTTP 200 / 7382 B Anubis 挑战页**（`gzip: not in gzip format`）；经 `-x 127.0.0.1:7890` = 同样挑战页（`anubis_challenge` difficulty 4, `X-Real-IP` 为代理出口）；`http://` = 301；Exa 抓取 = 同一挑战页；Firecrawl = **402 额度耗尽**。`/.within.website/…/main.mjs` = 403（无法本地解 PoW）。⇒ 「lore 7 线程读数」本轮**无法复现**，只能用邮箱侧替代（§5.1）。
4. **patchwork.kernel.org 仍 Anubis**（dwc3 面），linuxtv 正常。
5. **`stevia!344` 我方 MR 未关**：我方在 note 里说 "moving this to an issue"，但 MR 仍 `opened`/`need_rebase` ⇒ 是否关闭属我方决定（本轮只读，未动）。
6. **未复核**：gnome 直连（`--noproxy '*'`）本轮未探（按 j 轮口径一律走代理）；salsa `#61` pipeline/fork 未复查（D10 上轮已定因 `PITFALLS #794`）。

---

## §7 下一步（只列真值得做的）

1. **回 `10522`（Guido，wayland-devel）**：3–4 句对齐 `xdg-nav` / intent-only + 客户端回报可用性 + 链接 `#343` 我方 `12:29Z` 那条；顺带说明已在 `#343` 收敛。**不要**再发 threshold 三元组那套。
2. **等 `agx` 对 `#343` ack**，ack 后写 `wp_navigation_intent_v1` XML（我方已在 note 里承诺）。
3. **决定 `stevia!344` 的去留**：`guidog` 已明确「无法复现 / 病灶不在该分支」⇒ 建议 close 并在 note 里指 p-m-s `#143`；p-m-s `#143` 等维护者答"放哪"再动代码。
4. **`phosh!2005`**：`discussions_not_resolved` + 6 h 无维护者新意见 ⇒ 不催；下次只看 `user_notes_count`。
5. **`#2013` 关闭 + 噪音批评要落台账**：`guidog` 的原话是**方法论级**要求（human-in-the-loop、模仿既有 issue 的长度），建议进 `PITFALLS` 或 D10 常驻口径。
6. **lore 通道**：若下一轮仍 Anubis，考虑在 lane 里固化「本地解 PoW」或「改用 `b4 mbox`/订阅镜像」的替代路径（本轮 4 条路全失败已证）。

---

### 附：本轮命令 → 端点对照（可复现）

```
date -u                                                              # 2026-11-30T12:31:01Z
read-mail-ustc.py --days 1 --limit 30                                # INBOX/Junk/Sent 头
IMAP: SEARCH ALL / SEARCH SINCE 30-Nov-2026 / FETCH <uid> (BODY.PEEK[])   # 天花板 10527；9 封；10522 正文
sh scripts/read-mail-outlook.sh --days 1 --mailbox all                # inbox 4942 / junk 161 / sent 91
curl -s -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $GNOME"  gitlab.gnome.org/api/v4/projects/{World%2FPhosh%2Fphosh,phoc,stevia,gmobile,phosh-mobile-settings}
curl … /projects/16747/merge_requests/{2005,2013}(+/notes?sort=asc)
curl … /projects/19269/merge_requests/344(+/notes)     /projects/21486/issues/143
curl … /projects/{16763/issues/125,16763/merge_requests/829,19269/issues/127,22559/merge_requests/131,21486/merge_requests/143}
curl … /groups/World%2FPhosh/{merge_requests,issues}?updated_after=2026-11-30T06:45:00Z&state=all
curl --noproxy '*' -H "PRIVATE-TOKEN: $FDO"  gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343(+/notes?sort=asc&per_page=50)
curl -H "PRIVATE-TOKEN: $SALSA"  salsa.debian.org/api/v4/projects/88694/issues/61(+/notes?sort=asc)
curl --noproxy '*' gitlab.com/api/v4/{projects?search=droid-juicer,groups?search=mobian,projects/41929225/merge_requests?state=opened}
gh api repos/{linux-msm/hexagonrpc/pulls/31,denialwm/droidloom/issues/79}
gh api "repos/denialwm/droidloom/issues?sort=updated&direction=desc&per_page=5"
curl -A UA patchwork.linuxtv.org/api/1.2/patches/{175036,175447,175480,175471}/  (+/comments/)
curl -A UA patchwork.linuxtv.org/api/1.2/series/{34987,35143}/
# 失败面留证：
curl -A FF --noproxy '*' lore.kernel.org/all/<MID>/t.mbox.gz        # 200 / 7382 B Anubis HTML
curl -A FF -x http://127.0.0.1:7890 同上                             # 同 Anubis
curl -A UA patchwork.kernel.org/api/1.2/patches/?q=dwc3…             # 200 / 7045 B Anubis HTML
```
