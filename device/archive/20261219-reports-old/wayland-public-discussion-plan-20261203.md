# wayland 公开讨论投放方案（2026-12-03）

- 任务：**评估并给出「公开讨论投放方案」**，服务 `wayland/wayland-protocols` #343（导航/back intent）与后续 XML RFC。
- 本轮性质：**零外发**（未发信、未订阅、未评论、未建 MR、未 push、未改 GitLab 设置、未碰设备）。
- 写面：本文件 + `out/wayland-discussion-20261203/`（原始 API/网页/归档输出；`curl` 时间基准 = 2026-12-03 约 10:00–11:30 UTC，本机响应头 `Date: Wed, 03 Dec 2026 …`）。
- 前置件：`archive/20261219-reports-old/wayland-protocols-issue-20261129.md`、`archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md`、`archive/20261219-reports-old/wayland-343-redescription-20261203.md`。
- 与另一 lane 的接缝：本文件**不定 XML 形状**，只定「XML 用哪种形式进哪个渠道」（§1.4）。

---

## 0. 一句话结论

**主渠道 = GitLab（wayland-protocols issue/MR），邮件列表 = 次级（同一线程续写，不新开）**；
**发信地址保持 `xiaqinghuan@mail.ustc.edu.cn`（已订阅 wayland-devel），Outlook 只继续当 GitLab 通知邮箱，不要重新订阅**；
「等 GTK/Qt/Mutter/KWin/Sway/phoc 意见」= **不要群 @ 六位维护者**，而是（a）在 #343 里点名请 GUI-side 维护者各一人，（b）开一条 `Draft:` MR 让 `New Protocol / Needs acks / Needs implementations` 标签把自动通知送给**项目**而不是个人。

---

## 1. 渠道结论（先哪个、为什么，带上游证据）

### 1.1 上游书面规则：新协议 = MR，issue 只用于「还只是个想法」

`README.md`「Protocol development procedure」（原文，`out/wayland-discussion-20261203/README.md`）：

> To propose a new protocol, create a GitLab merge request adding the relevant files and
> `meson.build` entry to the repository with the explanation and motivation in the commit message. […]
> **If the new protocol is just an idea, open an issue on the GitLab issue tracker.** If the protocol
> isn't ready for complete review yet and is an RFC, **create a merge request and add the "Draft:"
> prefix in the title.** […] Please include a `Signed-off-by` line at the end of the commit […]

⇒ 我们的阶段（agx/RAOF 已给出形状、XML 在写）**已经越过「just an idea」**，书面规则直接指向 **`Draft:` MR**。

### 1.2 `staging/` 准入对邮件讨论的要求：**没有**

`GOVERNANCE.md`（同目录留档）逐条核对：

| 条款 | 原文要点 | 是否要求邮件列表 |
|---|---|---|
| §2.3.1–2.3.3 | 「A new protocol may be proposed by submitting a **merge request**」；「An **indefinite discussion period** … with a **minimum duration of 30 days beginning from the time when the MR was opened**」 | **否**——讨论期从 **MR 打开**起算，不是从邮件起算 |
| §2.2.2/2.2.5 | `xdg`/`wp` 需 **≥3 members ACK**；`ext` 需 **≥2** | 否 |
| §2.2.4 | `xdg`/`wp` 需 **≥3 开源实现**（1 client + 2 server 或 2 client + 1 server）；`ext` 需 **1 client + 1 server** | 否 |
| §2.2.8 | 需 **≥1 个 member project 深审**（作者自己的评审不算） | 否 |
| §2.5 | **非成员**提 `staging/`/`stable/` 协议 **应有 member project 当 sponsor**；「The member projects shall provide a sponsor for a non-member project upon request」 | 否（但这是我们必须解决的一条，见 §3.1） |
| §3.1–3.2 | **NACK 只能由 MEMBERS.md 列出的 point-of-contact 表达**；非 PoC 在「issue、MR **或 mailing list thread**」提 NACK ⇒ 至少警告、可 ban ≥3 个月 | 邮件只是**并列**场所，不是必需场所 |

> **对我们的直接影响（推断，非上游原话）**：我们不是 member ⇒ 我们拿不到 ACK、也不能自己喊 NACK。
> 「等 GTK/Qt/Mutter/KWin/Sway 意见」的真实价值 = 争取 **一个 member 愿意当 sponsor** + 避免被 PoC NACK。
> 因此渠道选择应以「**member 的 PoC 实际在哪里出现**」为准 —— 见 §1.3 实测。

### 1.3 实测：最近合入的协议是怎么走的（**0/6 有邮件线程**）

`mr-merged-proto.json`（`state=merged`，`order_by=merged_at`，per_page=100）里筛「新协议/搬运」六件，逐件取 description + notes：

| MR | 标题 | 创建→合并 | 描述里的 URL | 指向 mailing list？ | 形态 |
|---|---|---|---|---|---|
| `!531` | xx-image-capture-color-management-v1: new protocol | 09-16 → 09-30 | 1 条 = 本仓 `!448` | **否** | 「This is the experimental version of !448」+ SoB |
| `!487` | experimental: Add xx-cutouts protocol（**agx 本人提**） | 01-16 → 02-03 | 1 条 = 本仓 `!372` | **否** | 「This is a copy of !372 adjusted for the experimental namespace」 |
| `!465` | New experimental xx-keyboard-filter protocol | 2025-11-12 → 12-16 | 1 条 = 本仓 `!427` | **否** | 「This is split off from !427 because it introduces a new protocol」+「### The problem」 |
| `!499` | experimental: add xx fractional scale v2 protocol | 04-15 合并 | 2 条 | **否** | — |
| `!525` | xx-hotkey-v1: global hotkey protocol | 07-24 → 09-10 | 5 条 = Hyprland / niri / vicinae / ghostty / OBS 的 PR | **否** | 模板 checklist + 「## Why a wayland protocol rather than the portal?」；**92 条人类 note** |
| `!542` | Add a new ext-foreign-buffer protocol（Canonical/Mir，**直上 staging**） | 10-05 → 未合并 | 1 条 = `github.com/canonical/mir/pull/5274` | **否** | staging 直提，无邮件 |

`ext-data-control` 的引入提交（`staging/ext-data-control` 唯一提交 `1f5f2b50`，2024-10-25，Neal Gompa）正文也只写「This is a straight port from wlr-data-control-unstable-v1 to ext-, as it has not changed in five years and has near-universal compositor adoption.」+ `Signed-off-by:` ⇒ **无邮件线程**。

**结论**：`wayland-protocols` 的实际惯例 = **MR 是唯一的正式讨论与准入场所**；README/GOVERNANCE 全文**没有任何一句要求新协议先发邮件**；邮件线程在近期合入件里出现的频率 = 0/6。
（保留：这只覆盖 2024-10 → 2026-11 的可取证样本；更早年代的惯例未取证，见 §7。）

### 1.4 因此：投放顺序（可执行）

1. **先改 #343 的描述**（不是发新帖、不是发邮件）：把 guidog 12-03 的两分法（`nav-back`/`nav-forward` intent 事件 vs 手势留在 toolkit）写成最终陈述 —— 文本 = `archive/20261219-reports-old/wayland-343-redescription-20261203.md` §3 那版，走 `scripts/send-approval.sh --request` 用户二次核对。**理由**：#343 是全部三位回复者（agx/RAOF/orowith2os）当前实际在场的地方，也是他们通知邮件的落点（实测：agx/RAOF 的 note 全部落到 Outlook）。
2. **再开一条 `Draft:` MR**（README 明文：RFC ⇒ `Draft:` 前缀）：`Draft: staging: add wp-navigation-intent-v1 protocol`，XML + `meson.build` + `staging/navigation-intent/README`，commit 带 `Signed-off-by:`（近期 13 枚提交 **12/13 带 SoB**，`Acked-by`/`Reviewed-by` = **0** ⇒ ACK 不是靠 trailer，见 §4.2）。
3. **邮件列表只做「同一线程的续写」**：`git send-email --to=wayland-devel@lists.freedesktop.org --in-reply-to=<179604552716.3138881.13356503855686901493@mail.ustc.edu.cn>`（该 MID 已在归档，实测 `lore.freedesktop.org/wayland-devel/<MID>/raw` = 200）。**不新开线程、不群发邀请** —— 新开线程会分裂讨论，而 11-30 那封已经承诺「后续不再在本线程分叉」（`out/mail-20261130/wayland-devel-nav-reply-short.txt`）。

### 1.5 GitLab 面的两条硬约束（本轮新证据）

- **MR 模板 = 标签自动化，不是文本模板**：`.gitlab/merge_request_templates/New protocol.md`（留档 `mr-template-new-protocol.md`）全文只有

  ```
  #### Requirements for merging
  - [ ] Review
  - [ ] Implementations
  - [ ] ACKs from members

  /label ~"New Protocol" ~"In 30 day discussion period" ~"Needs acks" ~"Needs implementations" ~"Needs review"
  ```

  现行合入件有两种写法（`!546` 勾选并逐条填实现与 ACK；`!525` 只勾 Implementations）⇒ **两种都可行，逐条填实现/ACK 更好**。
  ⇒ 标签的意义 = **被 label 订阅的项目维护者会收到通知**，这比手动 @ 个人更符合「等项目方发言」。
- **issue 面没有模板、且我们的账号不能设标签**（2026-11-29 三试静默失败：`POST /issues`+`PUT add_labels` 均 200 但 `labels: []`）。
- **MR 标题 `Draft:` 是活的惯例**：opened MR 样本 15 条里 5 条带 `Draft:`（`Draft: staging: add xdg-overlay-surface protocol`、`Draft: Promote xx-zones to staging as ext-zones`、`Draft: Add experimental client-requested capture exclusion p…` 等）；merged 样本里 `draft=0` ⇒ **合入前必须去掉 `Draft:`**。

---

## 2. 订阅与 From 地址：确定动作（命令级）

### 2.1 本机地址与渠道现状（实测）

| 面 | 读数 | 证据 |
|---|---|---|
| himalaya 唯一账号 = outlook | `email = "xuqianhui1001@outlook.com"`，`display-name = "Qianhui Xu"`；IMAP `outlook.office365.com:993`，SMTP `smtp-mail.outlook.com:587`，**OAuth2（`ortie token show -a microsoft-imap-smtp`）** | `~/.config/himalaya/config.toml`（口令/token 未打印） |
| himalaya 能收 | INBOX 467 封（`--page-size 500` 读完） | `himalaya envelope list -a outlook` |
| **Outlook 里有 GitLab 通知** | `#343` 的 agx（2 封）/RAOF（2 封）提醒全在 INBOX；`From: … <gitlab@gitlab.freedesktop.org>`、`To: xuqianhui1001@outlook.com` | envelope 5109/5113/5117/5004 |
| **Outlook 里没有任何邮件列表信件** | INBOX/Junk/存档 三处 `grep -i 'freedesktop|mailman|wayland-devel|lists\.'` = **0 命中** | `out/wayland-discussion-20261203/`（本轮） |
| **wayland-devel 订阅在 USTC 别名上，已完成** | `-request` 的 `Subject: subscribe` → 确认信 → `Subject: confirm <token>` → **`Welcome to the "wayland-devel" mailing list`** | USTC IMAP UID 10501 / 10502 / 10509 / **10510**（正文全文留档 `ustc-wayland-msgs.txt`）；台账 `versions/mail-subscriptions.tsv` 第 31 行 = `confirmed` |
| 该列表**要求成员身份**才能发帖 | 非成员发帖被 hold，理由逐字：**「The message is not from a list member」** | USTC IMAP UID **10497**（`Your message to wayland-devel@… awaits moderator approval`） |
| 我们的 USTC 邮件真实过 DKIM/DMARC | 归档原文头：`Authentication-Results: mail.freedesktop.org; dkim=pass header.d=mail.ustc.edu.cn; … dmarc=pass (Used From Domain Record) header.from=mail.ustc.edu.cn policy.dmarc=quarantine` | `thread-t.mbox`（`lore…/<MID>/t.mbox.gz` 解出） |
| GitLab fdo 账号 = **active**，note 可读可写 | `GET /api/v4/user` → `id=1271298 xuqianhui state=active`（建号 2026-11-29T11:39:58Z）；`GET issues/343/notes`（PAT）= **200**，其中我方 note **5 条**在册（今天无 spam 吞帖） | `whoami.json`、`notes343-auth.json` |

### 2.2 关于「订阅读列表」——先说不可行

`curl https://lists.freedesktop.org/mailman/listinfo/wayland-devel` = **200，但没有订阅者列表**。该页只是 Mailman 2.1.29 的迁移告示（页内唯一链接 = `https://lists.freedesktop.org/postorius/lists/wayland-devel.lists.freedesktop.org/`，正文「moved to Mailman 3」）。Postorius 1.3.13 的列表页对匿名只给 owner 地址 + 订阅表单，`/mailman3/…` = 404 ⇒ **无法公开验证「某个地址是否已订阅」**。
⇒ 结论：**只能用行为学证据**（Welcome 回执 + 归档里我方署名命中），这两条本轮都拿到了（§2.1）。

### 2.3 确定动作（**全部只给命令，本轮一条都没执行**）

**A. 结论：不需要重新订阅。** 订阅 = `xiaqinghuan@mail.ustc.edu.cn`，已确认；**发信 From 就用它**。
（理由：非成员发帖会被 moderation hold —— 这是我们 11-28 实测踩到的唯一硬阻塞；换 Outlook 反而要先重订阅一次，且 Outlook 从未收到过任何 mailman 邮件，说明该箱从未参与过列表。）

**B. 只有当「USTC 别名哪天失效」才需要的备用命令**（写在这里备用，不要现在跑）：

```bash
# 1) 发起订阅（邮件通道；fdo Mailman 3 的邮件订阅在 11-28 实测可用）
printf 'To: wayland-devel-request@lists.freedesktop.org\nSubject: subscribe\n\nsubscribe\n' \
  | $EDITOR -   # 检查 From = xuqianhui1001@outlook.com 后用 himalaya message send 发出

# 2) 确认：回信正文含 `confirm <token>`；把那一行原样作为 Subject 再发一次
#    （11-28/29 我方实测：Subject: confirm <40hex> → 「Confirmed」+「Welcome to the "wayland-devel" mailing list」）
printf 'To: wayland-devel-request@lists.freedesktop.org\nSubject: confirm <TOKEN>\n\n' | …

# 3) 网页通道（备用）：https://lists.freedesktop.org/postorius/lists/wayland-devel.lists.freedesktop.org/
#    匿名可直接提交「Your email address + Subscribe」；登录后订阅是 pre-verified/pre-confirmed（免 3 天 token，见 PITFALLS 里 linaro #NNN 的同类定因）
```

**C. 观测地址（Outlook 侧）确定动作**：Outlook 已经是 #343 通知的落点，**保持现状**即可；若要更稳，把 GitLab 通知加过滤规则（真人 UI 操作，agent 不改设置）。

**D. 若要向列表发信（走 USTC，已在 11-30 跑通）**：

```bash
python3 ~/.local/bin/send-mail-ustc.py out/mail-<日期>/<file>.txt --send   # smtp.ustc.edu.cn:465，Message-ID 保真
```

---

## 3. 收件人表（项目 / 人 / handle / 依据 URL）

### 3.1 依据的最高层：MEMBERS.md 就是「谁对项目有发言权」的唯一真源

`MEMBERS.md`（留档，全文 21 行；项目 = GTK/Mutter、KWin、mesa、Mir、Qt、Smithay/Cosmic、Weston、wlroots/Sway、Chromium）：

| 成员项目 | point-of-contact（**逐字**含邮箱与 handle） |
|---|---|
| **GTK/Mutter** | Jonas Ådahl `<jadahl@gmail.com>` `@jadahl`；Carlos Garnacho `<carlosg@gnome.org>` `@carlosg` |
| **KWin** | Vlad Zahorodnii `<vlad.zahorodnii@kde.org>` `@zzag`；David Edmundson `<david@davidedmundson.co.uk>` `@davidedmundson`；Xaver Hugl `<xaver.hugl@kde.org>` `@Zamundaaa` |
| **Qt** | Eskil Abrahamsen Blomfeldt `<eskil.abrahamsen-blomfeldt@qt.io>` `@eskilblomfeldt` |
| **wlroots/Sway** | Simon Ser `<contact@emersion.fr>` `@emersion`；Simon Zeni `<simon@bl4ckb0ne.ca>` `@bl4ckb0ne` |
| Mir | Christopher James Halse Rogers `<raof@ubuntu.com>` `@RAOF`；Alan Griffiths |
| Weston | Pekka Paalanen `<pekka.paalanen@collabora.com>` `@pq`；Derek Foreman `@derekf` |
| Smithay/Cosmic | Victoria Brekenfeld `<wayland@drakulix.de>` `@drakulix` |
| mesa | Daniel Stone `@daniels`；Mike Blumenkrantz `@zmike` |
| Chromium | Fangzhou Ge `@fangzhoug`；Nick Yamane `@nickdiego`；Max Ihlenfeldt `@mihlenfeldt` |

**关键：`phoc` / `phosh` 不在成员表内**（`grep -icE 'phosh|phobile|mobile' MEMBERS.md` = 0）。
⇒ **我们的直接上游（agx）不是 wayland-protocols 的 PoC**：他能在 #343 说「手势该留在 toolkit」，但**不能替我们投 ACK**，他也不能替我们投 NACK（§3.2）。

### 3.2 handle 逐个验活（fdo `GET /api/v4/users?username=`，`gitlab-users-verified.tsv`）

| handle | id | 真名 | state | URL |
|---|---|---|---|---|
| `jadahl` | 1007 | Jonas Ådahl | active | <https://gitlab.freedesktop.org/jadahl> |
| `carlosg` | 263 | Carlos Garnacho | active | <https://gitlab.freedesktop.org/carlosg> |
| `eskilblomfeldt` | 13386 | eskilblomfeldt | active | <https://gitlab.freedesktop.org/eskilblomfeldt> |
| `zzag` | 6478 | Vlad Zahorodnii | active | <https://gitlab.freedesktop.org/zzag> |
| `davidedmundson` | 976 | David Edmundson | active | <https://gitlab.freedesktop.org/davidedmundson> |
| `Zamundaaa` | 10324 | Xaver Hugl | active | <https://gitlab.freedesktop.org/Zamundaaa> |
| `emersion` | 1798 | Simon Ser | active | <https://gitlab.freedesktop.org/emersion> |
| `bl4ckb0ne` | 9835 | Simon Zeni | active | <https://gitlab.freedesktop.org/bl4ckb0ne> |
| `pq` | 489 | Pekka Paalanen | active | <https://gitlab.freedesktop.org/pq> |
| `Drakulix` | 13096 | Victoria Brekenfeld | active | <https://gitlab.freedesktop.org/Drakulix> |
| `RAOF` | （`/users?username=RAOF` = 200；MEMBERS.md 逐字列名） | Christopher James Halse Rogers | — | <https://gitlab.freedesktop.org/RAOF> |
| `agx` | 1856 | Guido Günther | active | <https://gitlab.freedesktop.org/agx> |

（注：MEMBERS.md 写 `@eskilabrahamsen` 风格未给 handle，fdo 上的实名 handle = `eskilblomfeldt`；写 `@Drakulix` 大小写以 API 返回为准。）

### 3.3 项目 → 具体该看的人（**每人两条独立证据**）

| 项目 | 该看的人 | 证据 1（角色/所有权） | 证据 2（近期实际活动） |
|---|---|---|---|
| **GTK** | `@jadahl`（首选，一人就够） | `GNOME/gtk` `docs/CODEOWNERS`：`# Wayland` → `gdk/wayland @jadahl`（`gtk-CODEOWNERS`，行 58–59） | `gdk/wayland` 近 100 提交作者榜：Benjamin Otte 48、**Carlos Garnacho 14**、Matthias Clasen 12、Vlad Zahorodnii 3、**Jonas Ådahl 2** |
| **Mutter** | `@jadahl` + `@carlosg` | MEMBERS.md 里 **GTK/Mutter 是同一个成员项目**，PoC 就是这两位 | `mutter src/wayland` 近 100 提交：**Jonas Ådahl 22、Carlos Garnacho 16**；`mutter.doap` 维护者含二者 |
| **KWin** | `@Zamundaaa`（主），`@zzag` 备 | MEMBERS.md KWin PoC | `kwin src/wayland` 近 100 提交：**Xaver Hugl 40、Vlad Zahorodnii 29**；`src/wayland/protocols` 提交：**Xaver Hugl 9、Vlad Zahorodnii 7**；Zamundaaa 在 2891 近期 MR 有 11 条 note、且是 `!499`（xx-fractional-scale-v2）作者 |
| **Sway / wlroots** | `@emersion` | MEMBERS.md `wlroots/Sway` PoC | `!546`（`ext-transient-output: new protocol`，**非成员→staging 的现成范本**）作者就是 emersion，并同题为 wlroots 开了 `wlroots/wlroots!5490` 实现 |
| **Qt** | `@eskilblomfeldt` | MEMBERS.md Qt 的唯一 PoC | **未取证**：Qt 在 2891 的 note/评审活动 = 0（`EskilAbrahamsen`/`eskilblomfeldt` 在 11 个近期 MR 的 note 计数均 0）；KDE GitLab 对 `qt/*` 全 404 + 网页 302 到 sign_in，`code.qt.io` 上该 marker 文件 Path not found ⇒ **Qt 侧的仓与人无法在本机取证**（§7） |
| **phoc / phosh（我们自己的上游）** | `@guidog` / fdo `@agx`（= Guido Günther，`agx@sigxcpu.org`） | phoc/phosh 成员表 `access_level=50`（Owner）= `barthalion`、**`guidog`**、`root`（GNOME API `members/all`） | phoc 近期提交作者几乎全为 Guido Günther；他已在 #343 发言 3 次（note 3818251/3818255/3819264/3828435）；他本人提过 `!487 xx-cutouts` |
| **（建议追加）Weston** | `@pq` | MEMBERS.md Weston PoC | `pq` = 近期 merged MR 人类 reviewer 第一名（`mr-recent-activity.tsv`：`!555/!534/!541/!530/!483` 共 5 件）；`!483` 有 9 条 note 里含 `pq` |
| **（建议追加）Smithay/Cosmic** | `@Drakulix` | MEMBERS.md PoC | `!546` notes 中逐条评审 scale 语义（「Something like `pixels` would be less ambiguous imo」） |
| **（同族竞件，必须盯）Mir** | `@RAOF` | MEMBERS.md Mir PoC | #343 里 3 次提问（3821031 / 3828383）；`!526`（`Add extensions that let a client react to global input triggers.`，作者 `rancell`）= RAOF 点名的同族件，**opened、只有 2 条 note** |

### 3.4 怎么「送到他们面前」而不显得群 @（这决定成败）

1. **让标签替你送信**：`!557`（2026-12-01 开）与 `!546` 一开就带
   `In 30 day discussion period / Needs acks / Needs implementations / Needs review / New Protocol`
   （API 实读 `labels`）⇒ 订阅这些 label 的项目方会收到通知。用模板自带的 `/label …` 行即可，**不要手写 @ 名单**。
2. **#343 描述末尾一句「谁的意见是阻塞项」**，只列 GUI-side 三家各一人（建议：`@jadahl`（GTK+Mutter 同体）、`@Zamundaaa`（KWin）、`@emersion`（wlroots/Sway））。
   **依据 = agx 11-30 note 3819264 原话**：他不确定 back 是 per-surface 还是 per-toplevel，**建议等 toolkit 维护者意见** —— 这句话就是我们去点名的合法理由，写进正文可以防止被读成「拉人站队」。
3. **不要 @ Qt**：Qt 在本仓近期零活动（§3.3），@ 了只会显噪声；Qt 的意见改由 `Draft:` MR + label 通知触达。
4. **sponsor 请求走 `-owner`，不走公开群发**：`wayland-devel-owner@lists.freedesktop.org` 是页面上给出的 list owner 地址（`postorius-wayland-devel.html` 逐字），或直接向一位 member 私下开口 —— 这是 GOVERNANCE §2.5.5「The member projects shall provide a sponsor for a non-member project upon request」赋予我们的权利。**建议 sponsor 候选 = `@pq`（Weston）或 `@emersion`（wlroots/Sway）**：前者是近期最活跃的评审者，后者正为非成员路径做样板（`!546`）。**这仍属外发，需放行。**

---

## 4. 观测方案（一行命令 + 频率 + 判据）

### 4.1 一条命令（2026-12-03 实测通过，输出 = `时间 TAB 作者`）

```bash
FDO=$(secret-tool lookup server freedesktop); MID=179595257914.1626367.8014580324938627817@mail.ustc.edu.cn; \
{ curl -sS -H "PRIVATE-TOKEN: $FDO" 'https://gitlab.freedesktop.org/api/v4/projects/2891/issues/343/notes?per_page=100&sort=asc' \
  | jq -r '.[]|select(.system==false)|"\(.created_at)\tGL\t\(.author.username)"'; \
  curl -sS "https://lore.freedesktop.org/wayland-devel/$MID/t.atom" \
  | python3 -c 'import sys,re
s=sys.stdin.read()
for e in re.findall(r"<entry>(.*?)</entry>",s,re.S):
    print(re.search(r"<updated>(.*?)</updated>",e).group(1), "ML", re.sub(r"&\w+;","",re.search(r"<name>(.*?)</name>",e).group(1)), sep="\t")'; } \
| sort | grep -vi -E 'xuqianhui|Qianhui Xu'
```

实测输出（12 条 GL 人类 note + 1 条 ML 第三方回信；`emersion`/`jadahl`/`Zamundaaa` 一旦出现即在表内）：
```
2026-11-30T03:41:42.673Z  GL  orowith2os
2026-11-30T07:09:01Z      ML  Guido Gnther
2026-11-30T07:52:53.305Z  GL  agx
…
2026-12-03T10:06:46.090Z  GL  agx
```

**频率**：并入既有 30 min 节拍（`~/.config/systemd/user/ci-watch.timer` = `OnUnitActiveSec=30min`）；或新建同形状 timer。
**判据**：出现 **非我方、非 bot** 的新行 ⇒ 当轮必须逐条回应（三件前提照旧）。

### 4.2 人类 vs bot/CI 的区分（三面各有判据，不靠猜）

| 面 | 人类 | 机器 |
|---|---|---|
| GitLab #343 notes | `select(.system==false)`（本轮 13 条全 `system==false`，其中我方 5 条） | `system==true` 的 label/assign/merge 事件 |
| 邮件列表 | `t.atom` 的 `<author><name>`；判 bot：地址匹配 `-(request|owner|bounces|confirm)\b`、`Auto-Submitted:`（本仓已有正则：`scripts/mail-sub-check.py:60-62 LIST_ALIAS_RE`） | Mailman moderation/Welcome 通知（我方 USTC UID 10497/10501/10502/10509/10510 全是机器件） |
| 邮箱 | Outlook INBOX 里 `From: … <gitlab@gitlab.freedesktop.org>` 且 Subject 以人名开头 = 人类 note 转发；`GNOME GitLab / Debian GitLab` + `Failed pipeline` = CI | 同上 |

> **一条必须记住的不对称（实测）**：**人类在 GitLab 上说话（12 条 note / 邮件列表 1 条）**，
> 而 **我们的 mailman 机器件全部落到 USTC、GitLab 通知全部落到 Outlook**。
> ⇒ 观测必须**两面都扫**（上面那条命令就是为这个不对称写的）；只看 Outlook 会漏 ML，只看 USTC 会漏 GL。

### 4.3 归档查询 URL 模板

| 用途 | 模板 | 实测 |
|---|---|---|
| 线程（人类回复计数） | `https://lore.freedesktop.org/wayland-devel/<MID>/t.mbox.gz` → `zcat | grep -c '^From mboxrd'` | 200 / 4 封（同 PITFALLS #814 的 lore 判据，**但域名是 `lore.freedesktop.org`，不是 `lore.kernel.org`**） |
| 单封原文（投递复核） | `https://lore.freedesktop.org/wayland-devel/<MID>/raw` | 200（4779 B，含 `dkim=pass header.d=mail.ustc.edu.cn`） |
| 线程 Atom（增量观测） | `https://lore.freedesktop.org/wayland-devel/<MID>/t.atom` | 200（大写 `/T.atom` = **404**，必须小写） |
| 全文检索 | `https://lore.freedesktop.org/wayland-devel/?q=f%3Axiaqinghuan` | 200，命中我方 3 封（public-inbox，有搜索！`hyperkitty` 的 `/search`、`/api/*` 在本部署 **全 404**，别再试） |
| hyperkitty（人类可读页） | `https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/<TOKEN>/` 与 `…/2026/12/` | 200 / 200 |
| fdo MR notes（匿名） | REST `…/issues/343/notes` 匿名 = **401**；**带 PAT = 200** | 修正 2026-12-01 的「只能 GraphQL」：PAT 通道可用（`secret-tool lookup server freedesktop`） |

> 顺带修正：**GraphQL 取 #343 notes 的写法不可复现** —— 本轮实测 `notes` 字段在 `WorkItem` 类型上不存在（`Field 'notes' doesn't exist on type 'WorkItem'`），`...WorkItemWidgetNotes` 匿名调用报 `Fragment … was used, but not defined`。以 REST+PAT 为准。

### 4.4 MR 侧（RFC 贴出后追加）

```bash
FDO=$(secret-tool lookup server freedesktop); curl -sS -H "PRIVATE-TOKEN: $FDO" \
 'https://gitlab.freedesktop.org/api/v4/projects/2891/merge_requests/<IID>/notes?per_page=100&sort=asc' \
 | jq -r '.[]|select(.system==false)|"\(.created_at)\t\(.author.username)"'
```
附加判据：`GET …/merge_requests/<IID>` 的 `labels` 变化（`Needs acks` 去掉 = 有 member ACK；出现 `Nacked` = 被 member 否掉 ⇒ 立刻停手上报）。

---

## 5. 两份可直接用的文本模板

长度硬线（`scripts/upstream-context-mining.py --n` 同源判据 + 各仓 merged 描述实测中位数：phoc 147、p-m-s 111、gtk 268、fdo 新协议 MR ~1300 字符）⇒ **本文两份都 ≤150 词**。

### 5.1 邮件（续写既有线程；纯 ASCII；`--in-reply-to` 必填）

```
To: wayland-devel@lists.freedesktop.org
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Subject: Re: Back / navigation intent on touchscreens: protocol, keysym, or toolkit?
In-Reply-To: <179604552716.3138881.13356503855686901493@mail.ustc.edu.cn>
References: <179595257914.1626367.8014580324938627817@mail.ustc.edu.cn> <179604552716.3138881.13356503855686901493@mail.ustc.edu.cn>

Hi all,

following up on this thread: Guido's split between nav intent events and the gesture
itself is now the shape of the proposal, and it is discussed in one place,
https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343 .

Open question there that only toolkit and compositor maintainers can answer: is the
"is back possible right now" state per toplevel or per surface? The client publishes it,
the compositor needs it before a gesture completes, so it cannot be inferred from focus.

I'll post a Draft: MR with the XML once that is settled.

--
Assisted-by: pi coding agent (LLM); proofread by the author.
```

（正文 **86 词**，不含标题/地址/披露行；`[RFC PATCH]`/`--rfc`/`git send-email` 的取舍见 §5.3。）

### 5.2 MR（`Draft:` 标题 + 模板 checklist）

标题：`Draft: staging: add wp-navigation-intent-v1 protocol`

```
Compositors already claim edge swipes as a global gesture, so the touch sequence never
reaches the client and "go back" has nowhere to go. This adds one intent event on
xdg_toplevel plus an optional "is this possible now" state the client publishes, so a
compositor can fall back (e.g. close) only when the client says there is nothing to go
back to. Gesture recognition, thresholds and whether to claim the sequence stay
compositor/toolkit policy; see #343.

Prior art: !526 (input triggers). Implementations: phoc + GTK (in progress).

Assisted-by: pi coding agent (LLM); proofread by the author.

#### Requirements for merging
- [ ] Review
- [ ] Implementations
  - [ ] phoc: TBD
  - [ ] GTK: TBD
- [ ] ACKs from members
  - [ ] TBD

/label ~"New Protocol" ~"In 30 day discussion period" ~"Needs acks" ~"Needs implementations" ~"Needs review"
```

（正文 **87 词** + 尾注/模板，整块 21 行；`Draft:` 前缀 = README 的 RFC 规则；合入前去掉。）

### 5.3 格式与礼仪判定（逐条，含出处）

| 问题 | 判定 | 依据 |
|---|---|---|
| 邮件 `[RFC PATCH]` 还是 `[PATCH]`？ | **都不是**，用 `Re:` 续写；**等真有 XML 要评审时**才开 `subject [RFC PATCH 0/1] …` | 我们的 11-30 回信就是纯 `Re:`（`out/mail-20261130/wayland-devel-nav-reply-short.txt`）；README 把 RFC 归到 **MR 的 `Draft:`**，不是邮件系列 |
| 要不要 `git send-email --rfc`？ | 续写信 **不要**（`--in-reply-to` 即可）；未来 XML 系列用 `--rfc` 会给主题加 `[RFC]`，与本仓 `Draft:` 惯例重复，且我们**无 patch 序号**（单文件）⇒ 不推荐 | 11-30 实测：`send-mail-ustc.py` + 保真 Message-ID 即可，`--in-reply-to` 语义够用 |
| 要不要附 XML？ | **续写信不附**；XML 进 MR（wayland-scanner 要能吃：GOVERNANCE §2.2.1.1） | README/GOVERNANCE 把 XML 的落点定在仓库 + `meson.build` |
| 要不要先发 issue 问一声？ | **已经发过**（#343，11-29），本轮的「先问后写」= **改 #343 描述 + 在其中点名要 GUI-side 意见**，而不是再开新件 | 技能 §2「三句式先问后写」；#343 就是那封「先问」 |
| 描述长度 | MR 正文 ≤150 词 / ≤30 行；#343 描述按 `archive/20261219-reports-old/wayland-343-redescription-20261203.md` §3 收紧 | 实测中位数：phoc **147**、p-m-s **111**、gtk **268** 字符；`phoc!829` 现在 **1315 字符 / 17 行** ⇒ 超技能线 ≤1200，需再压 |
| AI 披露口径（**各仓不同，别混用**） | **phosh/phoc**：`Assisted-by:` 加在 **commit 与 MR 描述**（政策原文逐字：「Add `Assisted-by:` lines to the relevant commits and the merge request description」，`phosh-contrib-guidelines.md` 行 13–15，PR `phosh-dev-site!15` 仍 open、维护者按它执行）<br>**GTK**：必须披露，但**禁止** commit 里的 `Co-authored-by:`/`Assisted-by:` trailer —— 原文：「Do not include trailers like “Co-authored-by:” or “Assisted-by:” in commit messages, since they serve as free advertising for AI companies.」⇒ 在 GTK 只写在 **issue/MR 描述**里；且维护者被要求「**不要把评审意见喂给 LLM**」<br>**wayland-protocols / 内核列表**：本仓口径 `Assisted-by: pi coding agent (LLM)` + 作者校对（无官方 GenAI 政策 ⇒ 用更严的自己那条） | `gtk-CONTRIBUTING.md` 行 277–316；`phosh-contrib-guidelines.md` §GenAI |
| 不要 AI 腔 | 三仓同一句话在等我们：guidog「genAI very good at being overly verbose and including noise」；GTK 维护者「Reject comments and feedback that appear to be LLM/GenAI output」；fdo `!525` 里**有人当场指认**「Just letting know that this was written by AI」，维护者 `daniels` 回「Just because you use an LLM for translation, doesn't mean you're a bot.」⇒ **删营销句、删自证、删四级标题模板**，正文只留 why + 复用了什么 + 待答问题 | `notes525.json`（2026-07-28 `4strodevv` / 07-29 `daniels`） |
| 是否 CC 具体人 | **MR：不 CC**，用模板 `/label` 行；**#343：最多 3 个 handle**（jadahl / Zamundaaa / emersion），且必须挂在一句具体问题上；**邮件：不 CC**（列表即广播） | §1.5 标签自动化；§3.4 |

---

## 6. 风险与对策

| # | 风险 | 实测/证据 | 对策（确定动作） |
|---|---|---|---|
| R1 | **用 Outlook 发列表信 = 立刻掉进 moderation hold**，且需重新订阅 | 11-28 从 USTC（**当时未订阅**）发信即被 hold，理由逐字「The message is not from a list member」（USTC UID 10497）；Outlook 从未收到任何 mailman 邮件 ⇒ 从未订阅 | **From 保持 `xiaqinghuan@mail.ustc.edu.cn`**（已 confirmed）；不引入第二身份 |
| R2 | Outlook 的**回复链会污染** | Outlook Sent 里既有真实回复也有 HTML：`回复: phosh | overview: …(#1329)`、`asking for account registry approval`（`Content-Type: text/html; charset=gb2312`） | 列表/协议面**一律纯 ASCII + 纯文本**（11-29/30 两封的做法：dry-run 里「非 ASCII 字符: 无（纯 ASCII ✅）」）；HTML 件只用于 GNOME 网页提交回执，不进列表 |
| R3 | DKIM/DMARC：换域名可能被拒 | 归档头证明 USTC 件 `dkim=pass … dmarc=pass … policy.dmarc=quarantine`（`thread-t.mbox` 4/4 封全 pass）；**Outlook 的 DKIM 无法本机验证**（本机没有从 outlook.com 发给任何邮件列表的留存件）⇒ **未取证**（§7） | 不换域名 = 该风险归零；真要换，先向 `-request` 发一封测试信并按 `t.mbox.gz` 计数复核，别裸投长文 |
| R4 | **GitLab 账号与邮箱不一致 → note 归属混乱** | fdo 账号 `xuqianhui`（id 1271298，`public_email` = 空、`bio` 空）；GNOME 侧提交身份 = `Xu Qianhui <xuqianhui1001@mail.ustc.edu.cn>`（phoc contributors）；邮件身份 = `xiaqinghuan@mail.ustc.edu.cn`；GNOME 通知收件 = `xuqianhui1001@outlook.com` | 接受现状但在**文本里自证身份**：披露行用「proofread by the author」+ 单一 `From:`；**不要**为对齐而新建第二账号（11-29 建号当天即被 spam 过滤，账号信誉只能用时间换） |
| R5 | **fd.o API 把我们的帖当 spam**（11-30 三版全 `400 "recognized as spam"`） | `TASKS/next/T74.md` 记录 + `out/mail-20261130/SENT.md`「API + PAT 三版全部 400；网页畅通」 | 写面（评论/MR）继续走**网页**；**本轮复核**：当前 PAT 读 `notes` = 200 且我方 5 条 note 均未被删/未进 pending ⇒  spam 判定是**当时对该写请求**的行为，未被推翻；投递前仍**先试一次 API，失败立即转网页**，不重试第三次（避免触发新 hold） |
| R6 | **非成员无 ACK 能力**（结构性风险） | GOVERNANCE §2.2.2（≥3 ACK）+ §2.5（非成员应有 sponsor）+ MEMBERS.md 无 phosh/phoc | 提 sponsor 请求（§3.4，走 `-owner`/私下）；同时把实现清单做出来（§2.2.4 的 ≥3 实现比 ACK 更可控） |
| R7 | **同族竞件先落地** | `!526`（`Add extensions that let a client react to global input triggers.`，`rancell`，opened，仅 2 条 note，2026-07-29）被 RAOF 在 #343 点名 | 观测加 `!526` 的 notes/labels（§4.4 命令换 IID）；#343 描述里保留「Prior art: !526」一句，正面处理而非回避 |
| R8 | 30 天讨论期被误解为「等 30 天就有结果」 | GOVERNANCE §2.3.3：「indefinite … **minimum** 30 days beginning from the time when the MR was opened」；label `In 30 day discussion period` 目前 opened MR = 162 件 | 时间预算按「月」计；本轮**不承诺时间**，MR 描述不写 ETA |
| R9 | Qt 侧完全取不到证 → 以为「Qt 没意见」= 沉默同意 | Qt 在 2891 近期 note = 0；KDE GitLab `qt/*` 全 404、网页 302；`code.qt.io` marker 文件 Path not found | 记为「未取证」（§7）；`Draft:` MR + label 通知即视为已通知 Qt，**不假装拿到 Qt 的沉默当同意** |

---

## 7. 还是空白的取证项

| # | 空白 | 需要什么才能补 |
|---|---|---|
| G1 | **Qt wayland 维护者的实际活动面**：`@eskilblomfeldt` 只有 MEMBERS.md 一条证据 | KDE GitLab 上 `qt/*` 的可信 project id（带 PAT 或真人浏览器），或 Qt 的 bug tracker 账号；本机现在只有 404/302 |
| G2 | **`phoc#125` / `phoc!829` 的可公开分享 URL** | `gitlab.freedesktop.org/phosh/phoc/-/issues/125` 与 `…/merge_requests/829` 均 **302 → /users/sign_in**；fdo API 也 404，GNOME 侧才是 200（`World/Phosh/phoc` id=16763）。⇒ 需要**真人浏览器**确认 fdo 路径是否只是迁移遗留，再决定 #343 里用哪串（`archive/20261219-reports-old/wayland-343-redescription-20261203.md` §2 已判「坏」，成因未定） |
| G3 | **列表的 `subscription_policy` 到底是不是「非成员必 hold」** | 只有行为学证据（11-28 hold + 订阅后不再 hold）；Postorius 设置页需登录，Mailman REST 不公开（`/mailman3/` 404）。⇒ 需列表 owner 答复，或登录后截图 |
| G4 | **Outlook → lists.freedesktop.org 的 SPF/DKIM/DMARC 表现** | 需要一次真实投递（本轮禁止外发），或从 Microsoft 365 侧取域记录 |
| G5 | **2024 年之前（无 experimental/ 时代）新协议是否先走邮件** | 样本只到 2024-10；再往前需要翻 `lore.freedesktop.org/wayland-devel` 老归档与 `git log`（本轮未做） |
| G6 | **AGL/Emersion 的 ack 是否已经隐含在 `!546`** | 该 MR 描述里 `ACKs from members` 勾了 `wlroots`；**ACK 的正式表达方式（note 里写 "ACK"？label？）没有文档**，需要读几条 ACK note 原文确认 |
| G7 | **是否已有 member 愿意 sponsor 我们** | 只能靠外发询问（需放行）；在此之前 `staging/` 路线上的 ACK 都拿不到 |

---

## 附：本轮留档清单（`out/wayland-discussion-20261203/`）

`README.md` `GOVERNANCE.md` `MEMBERS.md` `mr-template-new-protocol.md` `labels.json`/`labels2.json` ·
`mr-merged-proto.json`（合入件筛选）`mr-recent-merged.json` `wp-opened.json` `mr-{465,487,499,525,531,536,542,550,546,555}.json` `mr546.json` ·
`notes343-auth.json`（PAT 读 343 notes，13 条）`notes525.json`（92 条人类 note 的评审样本）`mr-recent-activity.tsv`（近期 MR 人类评审者计数）`gitlab-users-verified.tsv` ·
`ustc-wayland-msgs.txt`（Mailman 机器件全文，UID 10497/10501/10502/10509/10510/10602/10606）·
`listinfo-wayland-devel.html` `postorius-wayland-devel.html` `hk-thread.html` `lore-wd-index.html` `pi-*.html` `t.atom` `thread-t.mbox{,.gz}` `dkim-outlook-test.txt` ·
`gtk-CONTRIBUTING.md` `gtk-CODEOWNERS` `gtk-wayland-commits.json` `mutter-wayland-commits.json` `mutter-tree.json` `kwin-proto-commits.json` `phoc-tree.json` `phosh-contrib-guidelines.md` `sway-CONTRIBUTING.md` `wlroots-CONTRIBUTING.md` ·
`wlroots5490.json` `wlroots-12103-mr5107.json` `pms26.json` `whoami.json` `fdo-signoff-survey.txt`

> 更正一处：上一稿曾把 `wlroots!5107` 当作 #343 相关的 xdg-nav-lookup 件；本轮 API 实测 fdo `wlroots/wlroots!5107` = `input-method-v2 cleanups`（tokyo4j，2025-07-06，merged）⇒ **与本主题无关**，`archive/20261219-reports-old/wayland-343-redescription-20261203.md` §4 里那条「wlroots!5107 (xdg-nav-lookup)」的指称需在下一轮核对来源（可能来自已删除的 GitHub PR）。本报告不引用它。

**未做**：`TASKS/**`、`INDEX.md` 与其他 report **一字未动**；未 commit/push；未订阅、未发信、未评论、未建 MR、未改 GitLab 设置、未碰设备。
