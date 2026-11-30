# D10 通信跟踪 · o 轮（2026-11-30 06:37–06:46Z / 本地 14:37–14:46）

> **纪律**：本轮**只读 + 起草**。未发信（未调用 `send-mail-ustc.py`、未用 smtp）、未回帖、未评论、未开 MR、未改订阅、未 commit。
> 写入面 = 本文件 + `out/mail-20261130/fdo-343-substance-short-draft.md`（新草稿）+ `TASKS/dim/D10.md` 末尾追加一行（只追加）。
> **窗口**：`2026-11-30T05:48:43Z`（m 轮读数末点）→ `2026-11-30T06:45Z`（本轮读数）。上一轮 n 轮 `reports/comm-track-20261130-n.md` 已读，未重复其已记内容。
> **凭据**（值未落盘）：fd.o `secret-tool lookup server freedesktop` = 55 B、GNOME `service glab:gitlab.gnome.org` = 55 B、salsa `server debian` = 54 B，三面本轮 API 全 200（`/api/v4/user` 类响应正常）。
> **时钟核对**：本地 `date -u` = `2026-11-30T06:37:40Z`；lore 返回 `2026-11-30T06:43:53Z` 生成时间 ⇒ 一致。

---

## §0 三行结论

1. **本轮有一处真增量（而且是前几轮都没记到的）**：fd.o `wayland-protocols#343` 的 note 数**从 1 变 2**（`updated_at` 从 `03:41:42.707Z` → `06:21:35.478Z`），第二条 **作者是我们自己**（`xuqianhui`，`06:21:35.463Z`，正文一句 "a reasonable suggestion. I will reconsider it"）⇒ **实质回复仍未投出**，正文见 §3-A；同时**另一处被漏记的增量为零**：GNOME/salsa/droidloom/hexagonrpc/lore 全线程本轮仍零新件（§5 逐项）。
2. **发现一条前几轮错记的「无增量」**：`[PATCH v3] drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable` 上 **Dmitry Baryshkov 已于 2026-11-27T20:26:52Z 给 `Reviewed-by:` 并加 `Cc: <stable@vger.kernel.org>`**（邮件 UID 10489，`To:` 直指我方），而 l/m 轮台账写「DSI-PHY 无新动静」⇒ **该条应从「无动静」改为「已拿维护者 Rb、未进树」**（§5.6，附 tree 复核）。
3. **salsa 面的路径错误本轮修好**：n 轮用的 `mobian/issues/61` 不存在；真实 path = **`Mobian-team/devices/kernels/qcom-linux`**（project id **88694**），`#61` 仍 1 note（我方 `03:11:32Z`）。

---

## §1 邮箱（USTC `xiaqinghuan@mail.ustc.edu.cn`，`read-mail-ustc.py --days 3 --limit 40`）

**读数**：`INBOX` 全库 `ALL=10521`（天花板 UID = 10521，与 m 轮相同 ⇒ **窗口内 0 封新信**）；`SINCE 30-Nov-2026` = `10519/10520/10521`（三封皆窗口前）；`SINCE 29-Nov` = 15 封（10507–10521）；窗口 `SINCE 27-Nov` 共 66 封，脚本按 `--limit 40` 打印前 40。`"Junk E-mail"` `ALL=240`，`SINCE 30-Nov` = `[]`。

### 1.1 需要动作的人类信

| # | 时间（UTC） | 发件人 | 主题 | 现状 | 我方动作 |
|---|---|---|---|---|---|
| — | — | — | — | **本轮窗口内 0 封新人信** | 无 |
| 10512 | 2026-11-29T02:56:32Z | 教务系统 `<jw@ustc.edu.cn>`（董兰芳老师） | 计算机图形学理论和应用课程测验通知 | 正文：闭卷，**11月30日 9:45–12:00，GT-B111** | **非项目面**，但与人的时间冲突：截至本轮读数（本地 14:4x）该时段**已过**。仅登记，不做项目动作 |

### 1.2 n 轮已列的 2 封：本轮逐封复核（是否已有变化）

| # | 原结论（n 轮） | 本轮读到的原文/新证据 | 变化 |
|---|---|---|---|
| 10493 `Pengyu Luo <mitltlatltl@gmail.com>`，`2026-11-28T05:56:59Z`（`+0800 13:56`） | 同意我方接管 DTS 系列；不需 `Co-developed-by`，引用其原投稿即可 | **我方已于 `2026-11-29T00:28:45Z` 回信**（Sent 404，正文原话："I will not add a Co-developed-by tag then; the cover letter will keep a reference to your original submission ("[PATCH v2 0/2] Introduce Lenovo Legion Y700 Gen4", 2026-07-26)…"）；此后他**0 封新信**（INBOX 天花板 10521 无其新件） | **闭环**，无新动作。唯一残留义务 = v9 cover 里那句 reference（属 DTS 系列任务，不属通信 lane） |
| 10521 `Jie Gan <jie.gan@oss.qualcomm.com>`，`2026-11-30T01:39:14Z`（`+0800 09:39`） | 「You're welcome to fix the issue」= 接受我方 withdraw 重复系列 | 原文逐字：**"You're welcome to fix the issue. Thanks for your work on this. / Please don't hesitate to fix any issues you find in the future."**（我方 `2026-11-27T13:23` 的 withdraw 请求被全文引用在其上方） | **无变化，无需回复**；台账记该 TNOC 系列已撤（我方 2/2 与上游 1/4、3/4 重复） |

### 1.3 自动/机器人（无需回复，登记备查）

`10484/10485/10490` Patchwork Integration（iris v1 三封 3/3 的 CI 回执）· `10488/10519` Patchwork linuxtv「N patches updated」· `10520` `sashiko-bot` dwc3 v17 自动 review · `10497/10501/10502/10509/10510` wayland-devel 订阅确认链（已 confirm 过）· `10492/10494/10495/10496/10498–10500/10503–10508/10511/10513/10514` USTC GitLab `netease-mini-player`/`pi-context-meter` 流水线失败通知（非我方待办）· `10491` Microsoft 帐户「新应用连接」通知 · junk 里 `234` Nicolas Dufresne / `235–240` libcamera 列表件（我方 235 是自己那封被误判）。

> **口径**：本轮**未**用 `send-mail-ustc.py`，也未用任何其它发信路径；`imas`/SMTP 只做过 `SEARCH`/`FETCH(BODY.PEEK)`（只读）。

---

## §2 GitLab 三面

### 2.1 fd.o — `wayland-protocols#343`（navigation/back intent）

| 项 | 本轮读数（06:38Z / 06:44Z 取） | 增量 |
|---|---|---|
| `GET /projects/wayland%2Fwayland-protocols/issues/343`（`--noproxy '*'`） | HTTP **200 / 4882 B**；`state=opened`、`created_at=2026-11-29T12:16:32.171Z`、**`updated_at=2026-11-30T06:21:35.478Z`**、**`user_notes_count=2`** | **↑ 有变**（m 轮：`03:41:42.707Z` / `1`） |
| `GET …/issues/343/notes?sort=asc` | HTTP **200 / 1540 B**，2 条：`3817974` `2026-11-30T03:41:42.673Z` `orowith2os`（人）；**`3818137` `2026-11-30T06:21:35.463Z` `xuqianhui`（人，= 我方）** | **+1 条，是我方自答，不是对方新回复** |
| `GET /wayland/wayland-protocols/-/issues/343/discussions.json` | HTTP **200 / 5173 B**、`grep -ci anubis` = **0** ⇒ 连续 5 轮 Anubis 后**本轮恢复可读**（长度也从 7458 掉到 5173，说明是真页面不再是挑战页） | **通道恢复**（口径更正，见 §6-③） |
| 我方 API POST 通道 | n 轮及其上一轮实测 **400**：`{"message":"400 Bad request - Note {:base=>[\"Your comment has been recognized as spam. Please, change the content to proceed.\"]}"}`（`06:08:45Z` 全文版、`06:08:56Z` 中长版两次都 400） | **仍未解除**（账号 `2026-11-29T11:39:58Z` 建、邮箱已确认、2FA 开） |

**判读（区分证据等级）**：
- *直接证据*：`3818137` 的 `author.username = xuqianhui`、`created_at = 06:21:35.463Z`、正文只有一句；GitLab 不为自己的评论发通知 ⇒ Outlook 侧最新仍是 `03:41Z` 那封 orowith2os（§5.5）。
- *推断*：该句**不是任何 agent 会话投出的**——两次 agent POST 都在 `06:08:45/56Z` 拿到 400，且该正文在全部 `.pi/sessions/*.jsonl` 与子代理 transcript 里**均无出现**（`grep -r "reconsider it"` 只命中本轮我自己的推理日志）。合理解释 = **用户本人在 Web UI 手发**（置信度中）。
- *结论*：**对方没有新回复**；我方**有了一个占位确认，但没有实质答复**。实质内容仍卡在 spam 风控 ⇒ §3-A。

### 2.2 GNOME — `World/Phosh/phosh` `!2013` + 相关 issue

全部经 `-x http://127.0.0.1:7890`（直连本轮未测，j 轮起口径 = 被拦先换代理/节点，不怀疑 PAT）。

| 对象 | `state` / `updated_at` / `user_notes_count` / `sha` | notes | 增量 |
|---|---|---|---|
| **phosh `!2013`**（`app-grid-button: Add "Mark/Unmark as Mobile Friendly" menu entries`，project 16747，MR id 139974） | `opened` / **`2026-11-30T00:38:37.779Z`** / **0** / `bc6975ae`；`merge_status=can_be_merged`、`detailed_merge_status=mergeable`、`has_conflicts=false`、`blocking_discussions_resolved=true` | **2 条，全 system**：`00:38:42.292Z` mentioned in commit、`00:38:44.170Z` added 1 commit `bc6975ae` | **零增量**（= m 轮逐字）。仍无维护者 review；现龄 ≈ 6.0 h |
| 相关 issue：项目内搜 `mobile+friendly`（`groups/World%2FPhosh/issues?search=`） | 唯一命中 **phosh `#698`**（`Fetaure Request: Display scale in top menu`，作者 `dasoe`，`closed`，`updated_at=2025-03-21T19:35:17Z`，4 notes，末条 `guidog` 2025-03-21） | 与 !2013 无引用关系（MR 描述里 `Closes/Related to #N` = **0 处**；再搜 `force-adaptive` = **`[]`**） | **无「相关 issue」可跟**（口径更正，§6-④） |

> 结论：`!2013` **无人回应**，我方欠动作 = 无（不催，6 h 属正常）。phosh 组聚合窗口内 `issues=[]`/`merge_requests=[]`（`updated_after=05:48:43Z`，两个端点 HTTP 200）。

### 2.3 salsa.debian.org — Mobian 面（**本轮先修路径**）

**路径查对**（任务指定命令）：`GET /api/v4/projects?search=mobian&per_page=50` ⇒ HTTP **200 / 257369 B / 50 条**。真实命名空间不是 `mobian`，而是 **`Mobian-team/...`**；kernel 面在 **`Mobian-team/devices/kernels/`** 组（9 个项目）：

| id | path | open issues | last_activity_at |
|---|---|---|---|
| **88694** | **`Mobian-team/devices/kernels/qcom-linux`** ← 我方 `#61` 所在 | **20** | **`2026-11-30T03:11:32.841Z`** |
| 73406 | `…/sunxi64-linux` | 18 | 2026-11-24T02:38:35Z |
| 73402 | `…/rockchip-linux` | 2 | 2026-11-24T09:06:20Z |
| 73411 | `…/librem5-linux` | 1 | 2026-11-25T08:29:39Z |
| 120653 | `xuqianhui/qcom-linux`（= 我方 fork，`forked_from_project = 88694`） | 0 | `2026-11-30T03:09:26.564Z` |

⇒ **n 轮的 `mobian/issues/61` 路径不存在**（`mobian` 不是顶层 group），所以「API 返回空」是**路径错**，不是「无数据」。

| 项 | 本轮读数 | 增量 |
|---|---|---|
| `#61`（`projects/88694/issues/61`） | HTTP **200 / 4297 B**；`opened`、`created=2026-11-29T13:01:48.181Z`、**`updated=2026-11-30T03:11:32.250Z`**、`user_notes_count=1`、`author=xuqianhui` | **零增量** |
| `#61` notes | **1 条**：`839158` `2026-11-30T03:11:32.187Z` `xuqianhui`（我方「branch is now pushed…48bccc69…3 commits/184 files」）；**维护者 0 回**（现龄 3.5 h） | **零增量** |
| 我方在该项目的 MR / issue | `issues?author_username=xuqianhui&state=all` ⇒ **1**（`#61`）；`merge_requests?author_username=xuqianhui&state=all` ⇒ **0** | 结构性 0，无新件 |
| 项目近期活动 | 按 `updated_at` 倒序：`#61` `03:11:32Z`（我方）→ `#57` `2026-11-12T12:34:18Z`（`erebion`，hexagonrpcd 崩溃）→ 其余更早 | **0 新件** |
| fork pipeline / heads | `pipelines` ⇒ **1 条**：`1226187 failed push mobian-sm8750-7.2 48bccc69 created 03:09:27.955Z updated 03:13:37.792Z`；`git ls-remote --heads` = **53** | **零增量**（红已定因，见 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`，不重开） |

---

## §3 待回复项：对方原话摘录 + 我方要点

### A. fd.o `#343` ← `orowith2os`（`2026-11-30T03:41:42.673Z`，note 3817974）【唯一待回复项】

**对方原话（逐字，两段）**：
> "If done with a new protocol or an upgrade, it should be threshold-based to allow more dynamic workflows and visuals imo (like Android does)."
>
> "It also shouldn't be tied to xdg-shell imo. It can be more generic than that."

**我方要点**（对应两条，各 1 短段；均已在草稿里）：
1. **threshold-based**：同意，且这正是我欠规格的地方 —— 提议写成 `(distance, velocity, time window)` 三元组，而非「边缘 N px 内起手即算」，参照 Android `ViewConfiguration` 的 `EDGE_SLIP_THRESHOLD` / `EDGE_SWIPE_THRESHOLD`；并主张**把这套阈值报给客户端**，让应用能用自己的手势先抢占。
2. **不绑 xdg-shell**：同意 —— 独立 `wp_navigation_intent_v1` global + 每 `wl_surface` 一个对象（形状同 `wp_fractional_scale_v1` / `wp_content_type_v1`），无 shell 依赖；Xwayland / layer-shell / 嵌套合成器可各自实现或忽略。
3. **反向提一个问题**（不猜）：协议是「合成器判定为导航后只发一次」，还是也要暴露「边缘手势进行中 / 已取消」的迁移，交给 toolkit 自己套阈值？—— 这个答案决定 XML 怎么写。

**当前状态**：`06:21:35Z` 已有一句占位确认（我方），**上面三点实质内容未投出**；API POST 400 spam 仍在（§2.1）。

### B. GNOME / salsa / droidloom / hexagonrpc / lore
**0 项待回复**：全部为我方末条 + 等对方（见 §5）。无「对方提问未答」的存量。

---

## §4 草稿（`out/mail-20261130/`，文件名带 `-draft`）

| 文件 | 用途 | 为何要新写 |
|---|---|---|
| `out/mail-20261130/fdo-343-reply.md`（3529 B，m 轮起在位，**未改**） | #343 全文版（两点 + 两个反问 + next step） | 已连续两版 400 spam |
| **`out/mail-20261130/fdo-343-substance-short-draft.md`（本轮新增）** | #343 **短版实质回复**（≈110 词，纯 ASCII 标点，无 markdown 小标题、无链接） | 实测「短到一句」能过 Akismet（`3818137` 就是一例）；长/中长两版都 400 ⇒ 先投短版，全文版留 Web UI 用。三件必备仍在（AI 披露 / 可复现论点 / 逐条回应） |

**投递建议（留给放行方决定，本轮不动手）**：① 优先 **Web UI 手贴**（已登录会话不受新账号 Akismet 判定影响）；② 若走 API，只贴短版；③ 投完后 `SENT.md` 记 MID/note id + 原始响应。

---

## §5 零增量证明（逐项列出，含未在任务清单但属常查面的）

### 5.1 dwc3 v17（`linux-usb`，cover `<20261130012603.189458-1-…>`）
`t.mbox.gz` HTTP 200 / **28060 B** / 展平 **83658 B** / **`msgs=5`**；From 清单 = `Qianhui Xu` ×4（`Mon, 30 Nov 2026 09:26:0x +0800`）+ `sashiko-bot@kernel.org`（`01:35:30 +0000`）；`Reviewed-by/Tested-by/Acked-by/Reported-by` **各 0**（`grep -ci '^Reviewed-by:' = 0`）。cover `01:26:00Z` → `06:45Z` = **静默 319 min（5.3 h）**。**0 新件**。

### 5.2 iris v4l2-compliance（`linux-media`，v1 cover `<20261127152024.2149804-1-…>`）
同线程三 MID 归并：`msgs=7`（我方 ×6 + `Bryan O'Donoghue` `Fri, 27 Nov 2026 16:04:09 +0000`）；末封仍 = 我方 v3 cover `Sat, 28 Nov 2026 10:36:28 +0800` = **`2026-11-28T02:36:28Z`**；`Reviewed-by` = 0。**静默 52.1 h，0 人类回复**。（patchwork `175036` 本轮未复查——不属本轮任务项，且 i/l/m 轮已连续三读 `under-review`/`check=success`。）

### 5.3 droidloom（`gh` 登录态 `xiaquwan1001`）
`#79`（Rotation stretches display）`open` `updated=2026-11-30T01:12:14Z` `comments=1`（唯一 = 我方 `01:12:14Z`）⇒ **维护者 0 回**，现龄 5.5 h。按 `updated_at` 倒序前 6：`#79 01:12:14Z`、`#6 2026-11-29T22:25:48Z c=2`（NixOS support request，上游新件，非我方）、`#77 10:53:22Z c=1`、`#78 10:08:14Z c=0`、`#40 11-29T09:57:15Z c=1`、`#76 06:57:21Z c=0`。**我方项 0 增量**。

### 5.4 hexagonrpc `#31`（GitHub）
`open` `updated_at=2026-11-29T00:26:47Z` `review_comments=2`（末条我方）`comments=0` `mergeable_state=unstable` ⇒ **无变化**，末活动 **30.3 h**（首贡献者等维护者点 CI 批准）。

### 5.5 双邮箱（Outlook 侧，用于交叉验证 fd.o）
`scripts/read-mail-outlook.sh --days 1`：inbox 首条 = **`4915 | 2026-11-30 11:41 | Yves Auxier (@orowith2os) Re: wayland-protocols | Navigation/…(#343)`**（= `03:41Z`），其后 `4912/4909` 为 salsa pipeline 失败（11:13）、`4905` GNOME Discourse Summary、再往后全是 11-29 的建号回执 ⇒ **06:21Z 那条没有通知**（符合「自己评论不通知」）⇒ 交叉印证 §2.1 判读。junk 首条 `161 | 2026-11-30 05:45`（窗口前）。

### 5.6 ★被前几轮漏记的一条：`drm/msm/dsi/phy` v3 已拿维护者 `Reviewed-by`

| 项 | 证据 |
|---|---|
| 邮件 | UID **10489**，`Fri, 27 Nov 2026 22:26:47 +0200`（= `20:26:47Z`），`From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>`、**`To: Qianhui Xu`（直指我方，非列表广播）**，主题 `Re: [PATCH v3] drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable` |
| 原话（逐字） | 引用我方 v3 全文后追加：`Cc: <stable@vger.kernel.org>` / 空行 / **`Reviewed-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>`** / `--` / `With best wishes` / `Dmitry` |
| lore 复核 | `?q="PLL_SYSTEM_MUXES"&x=A` ⇒ 该线程最新一条 = `2026-11-27T20:26:52Z`（同一封），**之后 3 天 0 新件**；v3 本体 = `2026-11-26T05:21:10Z` |
| 是否进树 | `drm/msm` **`msm-next`**（`2026-11-28T15:05:32Z`）与 **`msm-fixes`**（`2026-11-25T05:31:48Z`）的 `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c`：`PLL_SYSTEM_MUXES` 只在 `417`/`439` 行（bias helper 内），`dsi_7nm_phy_enable()` 体内 **0 处** ⇒ **未进树** |
| 台账影响 | l/m 轮「DSI-PHY 无新动静」应读作「**已拿 Rb、未进树**」；`TASKS/dim/D10.md` 常查清单**缺这一项**（现清单 = iris / dwc3 / wl2868c / coresight / TNOC / camss / WCN7861），建议加入 |

> 另注：同一批 INBOX 里的 `10486 Bryan O'Donoghue Re: [PATCH 1/3] media: iris: report a platform bus_info prefix`（`11-27T16:04:09Z`）就是 §5.2 线程里那条唯一人类评审，已由我方 v3 作答，**不是新件**。

---

## §6 矛盾 / 缺证

1. **n 轮「我方回帖仍未发出」现在只对一半**：`06:21:35Z` 确实有一条我方 note 落库（`3818137`），但正文只有一句占位、**不是** `fdo-343-reply.md` 的内容。n 轮记的「POST = 400 spam」在 `06:08:45/56Z` 两次都可复现；`06:21Z` 那条**不是经 API POST 来的**（无 agent 会话含该正文）⇒ 最可能是用户 Web UI 手发（**推断**，无法从服务器侧取证）。
2. **salsa 路径**：n 轮 `mobian/issues/61` 为空 = **路径错**，不是「通道不可用」。正确为 `Mobian-team/devices/kernels/qcom-linux`（88694）。
3. **fd.o `discussions.json` 通道口径**：j–m 连续 5 轮 Anubis（200/7458 B），**本轮 200/5173 B 且 `anubis` 计数 0** ⇒ 应记「间歇被挡」而非「恒定不可用」。
4. **phosh `!2013` 的「相关 issue」不存在**：MR 描述 0 处 `Closes/Related to #N`，项目内搜 `force-adaptive` = `[]`；`mobile friendly` 唯一命中 `#698` 是 2025 年已关的 display-scale 请求，与此 MR 无关。⇒ 任务里「相关 issue 的新 note」本轮**无可查对象**（不是没查）。
5. **缺证**：patchwork（kernel.org 侧）本轮未查（不属任务项，且历史多轮 Anubis）；`iris 175036` 本轮未复查 state/checks（同上）。
6. **未复核项**：GNOME 直连（`--noproxy '*'`）本轮未探（按指派一律走 `-x 7890`），故不对「406 是否复发」下结论。

---

## §7 下一步（只列真值得做的）

1. **投 #343 短版实质回复**——放行方二选一：Web UI 手贴（推荐）/ API 只贴短版；投完 `SENT.md` 记 note id。
2. **把 dsi/phy v3 的 `Reviewed-by` 收进交付物**：v4（或直接等 Dmitry pick）时把 `Reviewed-by: Dmitry Baryshkov` 与 `Cc: stable` 落进 commit trailer；台账常查清单补这一线程。
3. **salsa `#61` 催不催**：现龄 3.5 h、维护者 0 回，**不催**；下次复查只读 `updated_at`/`user_notes_count` 两字段即可。
4. **D10 常查清单增补**（父代理决定）：`[PATCH v3] dsi/phy PLL_SYSTEM_MUXES`（`msm-next` 是否进树）。

---

### 附：本轮命令→端点对照（可复现）

```
read-mail-ustc.py --days 3 --limit 40        # INBOX/Junk/Sent 三个 box
IMAP SEARCH SINCE 30-Nov / 29-Nov / ALL      # 天花板 UID 核对
curl --noproxy '*' -H "PRIVATE-TOKEN: $FDO"  gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/{issues/343,issues/343/notes?sort=asc}
curl --noproxy '*'                            gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343/discussions.json
curl -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $GNOME"  gitlab.gnome.org/api/v4/projects/{16747,16763,19269,22559}/…
curl -H "PRIVATE-TOKEN: $SALSA"               salsa.debian.org/api/v4/{projects?search=mobian,groups/Mobian-team%2Fdevices%2Fkernels/projects,projects/88694/issues/61(+notes),projects/120653/pipelines}
curl -A UA lore.kernel.org/all/<MID>/t.mbox.gz   # dwc3 v17 5 封 / iris 7 封
gh api repos/{denialwm/droidloom/issues/79,linux-msm/hexagonrpc/pulls/31}
curl --noproxy '*' -H "PRIVATE-TOKEN: $FDO"   gitlab.freedesktop.org/api/v4/projects/drm%2Fmsm/repository/files/…dsi_phy_7nm.c/raw?ref={msm-next,msm-fixes}
```
