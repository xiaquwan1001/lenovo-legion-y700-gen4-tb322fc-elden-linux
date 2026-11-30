# D10 通信跟踪 · 2026-11-30（b 轮，常设 lane：**只读，零投递 / 零回帖 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口**：`2026-11-29T22:30Z` → `2026-11-30T00:45Z`（≈2 h 15 min）；读数时点 `2026-11-30T00:45Z`（本机 CST 08:45，UTC+8）。
> **上一轮全账**：`reports/comm-track-20261130.md`（其窗口 11-29T11:5xZ→22:2xZ，人类新回复 0；§9 父代理补记时点 ≈11-29T23:0xZ，**落在本窗口内**，其结论本轮独立复读，未采信）。
> **只读纪律**：本轮未发任何邮件/评论/MR，未改订阅，未改 `TASKS/`、未改任何共享 README、未 `git commit`。
> **写入面**：仅本文件（派工单指定）。

---

## §0 三行结论

1. **新的人类回复：0 条；新邮件：0 封**（USTC 三箱 `SINCE 30-Nov-2026` = **0/0/0**；Outlook 三箱窗口内 = **0**，最新受件 11-29T11:50Z）。七条内核线程末封全部 ≤ `2026-11-29T09:19Z`，六件 GNOME GitLab 对象的 `updated_at` 与上一轮**逐字相同**。
2. **wayland-devel `navigation-intent`：旧 MID 仍未进归档，归档里只有重发件**。线程导出 mbox = **1 封**，其 `Message-ID` = `<179595257914.1626367.8014580324938627817@mail.ustc.edu.cn>`；派工单点名的旧 MID `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>` 在归档中**无出现**（§2.2 给双向证据 + 反证对照）。**0 回复 / 1 参与者**。
3. **一个新发现（非新信）**：salsa `Mobian-team/.../qcom-linux` 上游在 `2026-11-29T18:19–18:30Z`（我方 issue `#61` 之后 5 h、窗口之前 4 h）有 tiol(`Marco Mattiolo`) + `a-wai` 的三枚 MR 活动（`!61` 合并、`!62`/`!63` 打开），**但 `#61` 仍 0 notes**；同一批活动把分支/payload 惯例暴露出来（`mobian-<soc>-<kver>` ← `wip/<user>/<kver>-<soc>` 走 MR），**可自答 `#61` 的问题一半**（§3 建议项 B）。另：`read-mail-ustc.py --replies-only` 的 `0` 是**工具缺陷**不是证据（§2.1）。

---

## §1 逐条状态总表（对象 / URL / 最新活动 UTC / 是否等我方 / 一句摘要）

### 1.1 邮箱两箱（通道级）

| 对象 | 通道 | 最新活动（UTC） | 等我方 | 一句摘要 |
|---|---|---|---|---|
| USTC 邮箱 | `mail.ustc.edu.cn:993` | **窗口内 0 封**（末封 = 11-29T15:24:12Z，libcamera 列表件） | 否 | `SINCE 30-Nov-2026`：INBOX **0** / `"Junk E-mail"` **0** / `"Sent Items"` **0**；keyring 本轮**可用**（上一轮的通道阻塞已解除） |
| Outlook 邮箱 | himalaya（XOAUTH2） | 收件箱 **11-29T11:50Z**；垃圾箱 **11-29T21:45Z**（营销件） | 否 | `--check` 全 PASS；三箱 25/1/2 封，**无 22:30Z 之后的件** |

### 1.2 内核 lore 七线程（`t.mbox.gz` 实取，数 `(?m)^From \S+`）

| 线程 | URL（首件 MID） | 封数 | 末封 UTC | 末封作者（人类?） | 等我方 | 一句摘要 |
|---|---|---|---|---|---|---|
| battmgr SDP **v3** | <https://lore.kernel.org/all/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/> | **25** | **11-29T09:19:17Z** | 我方（人） | 否 | 末封 = 我方 v3 本身；**0 回复**，等 power-supply 维护者（Sebastian Reichel） |
| dpu gamma LUT **v2 +ping** | <https://lore.kernel.org/all/20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn/> | **2** | **11-29T00:39:11Z** | 我方（人，ping） | 否 | ping 已发，0 人类回复（静默 1.0 天） |
| elden DTS **v10** | <https://lore.kernel.org/all/20261126052057.1544590-1-xiaqinghuan@mail.ustc.edu.cn/> | **4** | **11-26T05:30:05Z** | `sashiko-bot`（bot） | 否 | 末封 = sashiko `[Medium]`，等 Bjorn/Konrad |
| M6 DSI-PHY **v3** | <https://lore.kernel.org/all/20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn/> | **2** | **11-27T20:26:47Z** | Dmitry Baryshkov（**人**，R-b） | 否 | `Reviewed-by` 在手；等 Dmitry 的 drm 树取件 |
| dwc3 **v16** | <https://lore.kernel.org/all/20261125142309.3265777-1-xiaqinghuan@mail.ustc.edu.cn/> | **5** | **11-25T14:36:13Z** | `sashiko-bot`（bot） | 否 | 末封 = sashiko "no issues"；等 Thinh/Greg |
| pstore/ram **v1 +ping** | <https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/> | **4** | **11-25T09:07:09Z** | 我方（人，ping） | 否 | v1 起 ≈14 天零人类回复（ping 已发，不再重复） |
| ADSP fastrpc **v3 +ping** | <https://lore.kernel.org/all/20261111035731.940893-1-xiaqinghuan@mail.ustc.edu.cn/> | **8** | **11-25T02:23:28Z** | 我方（人，ping） | 否 | v3 后 0 人类回复（静默 4.9 天） |

> 判据：`t.mbox.gz` = 线程全集，封数与末封逐线程现取；**七条全部早于窗口起点 22:30Z ⇒ 窗口内新件 0**。

### 1.3 wayland-devel `navigation-intent`

| 对象 | URL | 最新活动（UTC） | 等我方 | 一句摘要 |
|---|---|---|---|---|
| 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2` | <https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/> | **11-29T11:42:59Z**（我方重发件 `Date:`） | **是（等列表方向意见，非欠动作）** | 归档 **1 封**（= 重发件，MID `…179595257914.1626367…`），**0 回复 / 1 参与者**；旧 MID `…179585895673…` **仍未进归档** |

### 1.4 GitLab / GitHub

> 口径：表中 `notes N` = issue/MR 对象的 `user_notes_count`（**不含 system note**）；`/notes` 端点会多出 system note（如 stevia `#127` 3 条全为 system）。
> GNOME 六件与上一轮 `updated_at` **逐字相同**（含毫秒）⇒ 窗口内 0 新活动。

| 对象 | URL | 最新活动（UTC） | 等我方 | 一句摘要（读数来源） |
|---|---|---|---|---|
| phoc `#125` back gesture | <https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125> | 11-28T09:42:12Z | 否 | `opened`，notes **13**，末条 = `xuqianhui1001`（我方）；等 guidog 定 "back" 层位 |
| phoc `!829`（Draft） | <https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829> | 11-28T09:42:08Z | 否 | `opened` `draft=True`，notes **2**，head `c2d2bf38` 未变 |
| phosh `!2005` power mode | <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005> | 11-27T08:24:39Z | 否 | `opened`，notes **3**，head `5300355a` |
| stevia `#127` | <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127> | 11-29T05:54:37Z（我方建帖） | 否 | `opened`，notes **3 但全为 system note**（2× “mentioned in commit”、1× “mentioned in merge request”）⇒ **人工评论 0**（issue 对象 `user_notes_count=0` 与上一轮一致 —— 该字段不计 system note；`/notes` 端点 3 条才含 system ⇒ 两种写法不矛盾） |
| stevia `!344` keypad backspace | <https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344> | 11-29T09:02:31Z | 否 | `opened`，notes **2**，head `32d3f319`；我方 09:02:31Z 已闭环 guidog 07:45Z 那条 |
| gmobile `!131` elden panel | <https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131> | 11-28T09:39:36Z | 否 | `opened`，notes **2**，head `4865aa8d` |
| salsa qcom-linux **issue `#61`** | <https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/work_items/61> | 11-29T13:01:48Z（我方建帖） | **是（等 `tiol` 答案）** | `opened`、**0 notes**（≈11.7 h 无回）；同仓上游 18:19–18:30Z 有 tiol/a-wai 的 MR 活动（`!61` 合并、`!62`/`!63` 打开），**均未触及 sm8750**；上游 `search=sm8750` 分支 = **0** |
| gitlab.com `mobian1/*`（23 仓） | <https://gitlab.com/groups/mobian1> | 群内 issue/MR `updated_after=11-28` = **0** | 否 | 群内我方 authored issue = **0**；Mobian 通道实际走 salsa，不在此 |
| `wayland-protocols` `#343`（fd.o） | <https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343> | 11-29T12:16:48Z（我方建帖） | 否 | `opened`、`user_notes_count=0`（notes 正文 401，见 §3-C） |
| hexagonrpc PR `#31` | <https://github.com/linux-msm/hexagonrpc/pull/31> | 11-29T00:26:47Z（我方回评审） | 否 | `open`，`review_comments=2`（末条 = 我方 00:26:47Z），head `a23886a1`；等 flamingradian 下一眼 |
| droidloom `#69` | <https://github.com/denialwm/droidloom/issues/69> | 11-28T01:55:36Z | 否 | `open`、**0 comments** |
| droidloom `#74` | <https://github.com/denialwm/droidloom/issues/74> | 11-29T02:36:46Z（我方建帖） | 否 | `open`、**0 comments** |
| droidloom `#75` | <https://github.com/denialwm/droidloom/issues/75> | 11-29T02:36:50Z（我方建帖） | 否 | `open`、**0 comments** |
| **patchwork** | <https://patchwork.kernel.org/api/1.2/patches/15033864/> | — | — | **不可用**：返回 Anubis「Making sure you're not a bot!」挑战页（HTTP 200 + 挑战体，非 JSON）⇒ **本面记「不可用」，不等于 0** |

---

## §2 五面原始命令 + 读数（逐条可复现）

### 2.1 面 1a — USTC 邮箱（`scripts/read-mail-ustc.py`，**不加 `--seen`**）

```bash
python3 ~/.local/bin/read-mail-ustc.py --days 2
```
读数：INBOX **33 封**（SINCE 28-Nov）、`"Junk E-mail"` **6 封**、`"Sent Items"` **11 封**；
INBOX 末 5 封 = `[10514]` 11-29 03:00Z USTC GitLab / `[10515..10518]` 11-29 15:24Z libcamera（Alain Cousinié）；
`Junk` 首件 = `[235]` **我方自己的** navigation-intent 重发件（11-29T11:42:59Z，被 USTC 标 SPAM 的正常现象）。
**窗口内（22:30Z 之后）无任何一封**。

```bash
python3 -c '...imaplib: SELECT each box; SEARCH SINCE "30-Nov-2026"...'   # 见 §4 第 3 条
```
读数：`INBOX select=OK SINCE 30-Nov count=0` / `"Junk E-mail" ... 0` / `"Sent Items" ... 0`。
⇒ **窗口起点（11-30 06:30 CST）之后三箱零封**，这是本轮"新信 0"的**主证据**。

**⚠ 工具缺陷（务必不要误读）**：`--days 8 --replies-only` 也返回 **0 封**，但 INBOX 里明明有
`[10489]` Dmitry 11-27 的 `Re: [PATCH v3] drm/msm/dsi/phy: …`。根因在 `~/.local/bin/read-mail-ustc.py:13-15`：
`OUR_IDS` 硬编码了 **2026-10 的 3 个 MID**，`--replies-only` 只拿它做匹配 ⇒ 11 月的补丁**永远匹配不上**。
**该开关当前不可作为"有没有人回"的判据**；本轮"0 回复"一律以 lore 线程 mbox（§2.2）与 GitLab/GitHub 读数为准。

### 2.2 面 2 — lore 归档七线程 + wayland「navigation-intent」

```bash
python3 /tmp/lore_threads.py     # 复用 ~/.local/bin/lore-query.py 的 Anubis PoW，逐 MID 取 t.mbox.gz
# 等价的裸命令（PoW 已解、cookie 在 /tmp/lore-cookies.txt 时）：
curl -sS -A 'Mozilla/5.0' -o t.mbox.gz 'https://lore.kernel.org/all/<MID>/t.mbox.gz'
gunzip -c t.mbox.gz | grep -c '^From '
```
读数（逐线程现取，见 §1.2 表）：

| 线程 | bytes | 封数 | 末封 |
|---|---|---|---|
| battmgr-v3 | 569039 | 25 | `Sun, 29 Nov 2026 17:19:17 +0800` = **11-29T09:19:17Z**，我方 |
| dpugamma-v2 | 13232 | 2 | `Sun, 29 Nov 2026 08:39:11 +0800` = **11-29T00:39:11Z**，我方 |
| elden-v10 | 36706 | 4 | `Thu, 26 Nov 2026 05:30:05 +0000`，sashiko-bot |
| dsi-phy-v3 | 21675 | 2 | `Fri, 27 Nov 2026 22:26:47 +0200` = **11-27T20:26:47Z**，Dmitry（人） |
| dwc3-v16 | 80011 | 5 | `Wed, 25 Nov 2026 14:36:13 +0000`，sashiko-bot |
| pstore-v1 | 33794 | 4 | `Wed, 25 Nov 2026 17:07:09 +0800` = **11-25T09:07:09Z**，我方 |
| adsp-v3 | 59371 | 8 | `Wed, 25 Nov 2026 10:23:28 +0800` = **11-25T02:23:28Z**，我方 |

**wayland-devel 归档核对（本轮重点）**：

```bash
# ① 线程页（HTTPS 200）
curl -sS -A 'Mozilla/5.0' -o wl-thread.html \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/'
# ② 线程导出 mbox（权威：逐封 Message-ID）
curl -sS -A 'Mozilla/5.0' -o wl-thread.mbox.gz \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/export/wayland-devel@lists.freedesktop.org-RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2.mbox.gz?thread=RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2'
gunzip -c wl-thread.mbox.gz | grep -E '^(Message-ID|Date|Subject|From):'
```
读数：导出 mbox **1704 B**、**1 封**，头部逐字：
```
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Date: Sun, 29 Nov 2026 19:42:59 +0800        # = 11-29T11:42:59Z
Message-ID: <179595257914.1626367.8014580324938627817@mail.ustc.edu.cn>
```
线程页统计：`0 comments`、`1 participants`、`Last active (days ago): 1`；页内 `grep -c 179585895673` = **0**。
⇒ **旧 MID `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>` 未进归档**（仍在 moderator 队列）；归档件 = 重发件，与 `SENT.md` 预判一致。

**反证对照（说明为什么不用 hyperkitty 的 MID 搜索做判据）**：
`https://lists.freedesktop.org/hyperkitty/search?mlist=wayland-devel@…&q=179585895673` → `0 messages`，
但对**已归档**的重发件 `q=179595257914` 同样 `0 messages`（而 `q=Back+/+navigation+intent` → `1 messages`）⇒
**hyperkitty 的全文索引不索引 MID 数字串**，MID 搜索的 0 无判别力；本报告的判据是导出 mbox + 线程页。
附带更正：上一轮写的重发 MID 尾段 `1626363` 应是 `1626367`（`Message-ID` 逐字见上）。

### 2.3 面 3 — patchwork：**不可用**

```bash
curl -sS -A 'Mozilla/5.0' -o pw.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/15033864/'
grep -oiE 'anubis|Making sure you.re a human' pw.out | sort -u
```
读数：`http=200 size=7043`，正文 = `<title>Making sure you&#39;re not a bot!</title>` + `/.within.website/x/xess/…`（Anubis）；
`project/linux-arm-msm/list/?q=` 同样 7043 B 挑战页。⇒ **API/列表两面都被 Anubis 拦，本面记「不可用」，不记 0**。

### 2.4 面 4 — GitLab

```bash
glab auth status                      # gitlab.com / git.ustc.edu.cn / gitlab.gnome.org 三段
glab auth status --hostname salsa.debian.org
glab auth status --hostname gitlab.freedesktop.org
```
读数如实：
- `gitlab.gnome.org` → `✓ Logged in … as xuqianhui1001 (keyring)`（但同段末尾 `! Invalid token provided in configuration file`）；
  **实测 `glab api --hostname gitlab.gnome.org` 可用**（走 keyring），notes 正文可读。
- `gitlab.com` → `✓ … as xiaquwan1001`，同样带 `! Invalid token…`；`glab api --hostname gitlab.com 'user'` → `{"username":"xiaquwan1001",…}` **可用**。
- **`salsa.debian.org`：`x salsa.debian.org has not been authenticated with glab`（无 token）** ⇒ 改用匿名 REST（issue 200、**notes 401**）。
- **`gitlab.freedesktop.org`：同样未认证（无 token）** ⇒ 匿名 REST（issue 200、**notes 401**）。

```bash
# GNOME（numeric project id 绕开 %2F；phoc=16763 phosh=16747 stevia=19269 gmobile=22559）
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/projects?per_page=100'
glab api --hostname gitlab.gnome.org 'projects/16763/issues/125'
glab api --hostname gitlab.gnome.org 'projects/16763/merge_requests/829'
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2005'
glab api --hostname gitlab.gnome.org 'projects/19269/issues/127'
glab api --hostname gitlab.gnome.org 'projects/19269/merge_requests/344'
glab api --hostname gitlab.gnome.org 'projects/22559/merge_requests/131'
glab api --hostname gitlab.gnome.org 'projects/16763/issues/125/notes?sort=desc&per_page=5'
```
读数：见 §1.4 六行（`updated_at` / `user_notes_count` / head sha 与上一轮**逐字相同**）；
六个 notes 端点的末条作者全部 = `xuqianhui1001`（我方）⇒ **0 条待答**。

```bash
# salsa 匿名（--noproxy '*' 必需，走代理 406）
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/issues?state=all&updated_after=2026-11-29T20:00:00Z'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/merge_requests?state=all&updated_after=2026-11-28T00:00:00Z&per_page=50'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/repository/branches?per_page=100'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/repository/branches?per_page=100&search=sm8750'
```
读数：issue `#61` = `opened`、`updated_at 2026-11-29T13:01:48.181Z`、`user_notes_count=0`、notes 端点 `{"message":"401 Unauthorized"}`；
Mobian-team 群 issue（`updated_after=11-29T20:00Z`）= **0**；MR 面 = 5 条且全部 `≤11-29T18:30:19Z`（`!34`/`!63`/`!62`/`!173`/`!61` merged）；
我方 fork 分支 52 条（`per_page=200` 现取），**无 `sm8750`/`sm87xx`/`elden` 分支**；上游仓 `search=sm8750` = **0 条**。

### 2.5 面 5 — GitHub（`gh`，非匿名 REST）

```bash
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"state=… updated=… head=… review_comments=…"'
gh api "repos/linux-msm/hexagonrpc/pulls/31/reviews"
gh api "repos/linux-msm/hexagonrpc/issues/31/comments"
for n in 69 74 75; do gh api repos/denialwm/droidloom/issues/$n --jq '"#\(.number) …"'; done
```
读数：PR `#31` `open updated=2026-11-29T00:26:47Z head=a23886a1 comments=0 review_comments=2`；
`reviews` = 2 条（`2026-11-28T16:55:55Z flamingradian COMMENTED` / `2026-11-29T00:26:47Z xiaquwan1001 COMMENTED`）；
issue comments = 0；droidloom `#69` `open 11-28T01:55:36Z comments=0`、`#74` `open 11-29T02:36:46Z comments=0`、`#75` `open 11-29T02:36:50Z comments=0`。
⇒ **窗口内 0 条新活动**（末条 = 我方 11-29T00:26:47Z）。

---

## §3 本轮欠动作（含需用户裁决项）

| # | 事项 | 类型 | 建议动作 | 依据 |
|---|---|---|---|---|
| **A** | **无一条"必须回复"**：七线程 + 六 GitLab + 四 GitHub 对象的末条全为我方/bot；无未答评审 | 结论 | 本轮不需要任何草稿；下一轮若出现，仍按三件必备（AI 披露 / 每条论断附可复现证据 / 逐条回应 reviewer）起草，**投递仍须用户按批放行** | §1 全表 |
| **B** | **salsa `#61` 的问题可自答一半 ⇒ 需用户裁决是否推进**（写操作：推分支/MR，属外部动作，本轮**未做**） | 需用户裁决 | 上游惯例现读出来 = 发布分支 `mobian-<soc>-<kver>`（如 `mobian-sm6350-7.3`），工作分支 `wip/<user>/<kver>-<soc>`，经 MR 合入（`!61` merged / `!62` `!63` opened）。若照此，我方可备 `wip/xuqianhui/7.3-sm8750` → `mobian-sm8750-7.3`。**是否要建 = 用户裁决**；`tiol` 11.7 h 未回，不宜催第二封 | `groups/Mobian-team/merge_requests?updated_after=11-28` + 上游分支清单（§2.4 末段） |
| **C** | **两处 notes 正文读不到**：salsa / gitlab.freedesktop.org 均 `401`（本机无这两个 host 的 glab 登录） | 阻塞（需用户） | 若需逐条正文（而非只有 `user_notes_count`），需用户为这两台建 PAT 并 `glab auth login --hostname …`（我**不代建、不代填**）。当前"#61 无回 / #343 无回"已由 issue 对象的 `user_notes_count=0` 支撑，不影响本轮结论 | §2.4 命令原文 |
| **D** | **patchwork 全面 Anubis**（API 与列表两面） | 阻塞（工具面） | 想恢复 patchwork 面，需一个带 PoW 的客户端；本机 `~/.local/bin/lore-query.py` 已有可复用实现（`solve()`/`pass-challenge`），但**新增/改脚本属主机侧写操作**，本轮只读未做 ⇒ 请裁 | §2.3 |
| **E** | **`read-mail-ustc.py --replies-only` 事实性失效**（`OUR_IDS` 硬编码 2026-10 三枚 MID） | 建议（工具） | 建议改为从 `Sent Items` 现取我方 MID（或接受 `--mid` 列表）；未改（只读轮）。**任何引用该开关 `0 封` 的历史结论都应视为无效读数** | §2.1 末段 + `read-mail-ustc.py:13-15` |
| **F** | **本文件会触发两道门禁**：`reports/README.md` 索引未含本文件（§31）⇒ FAIL；`reports/` 角度层无指针（§33）⇒ 判孤儿 FAIL | 需父代理处理（我**未**改共享 README/TASKS） | 两步机械操作：`python3 scripts/reports-index.py`；在 `TASKS/dim/D10.md` 追加一行指针（≤4 个报告名/行，去路径后 ≥8 字真用途句），例如：<br>`- comm-track-20261130-b.md — D10 通信跟踪 b 轮（只读）窗口内新信 0、旧 MID 仍未归档、salsa #61 无回。` | `scripts/doctor/31-reports-index.sh`、`scripts/doctor/33-reports-orphan.sh` 首部注释 |
| **G** | `navigation-intent` 旧 MID 仍在 moderator 队列 | 观察项 | **不催、不重发**；若之后被放行，列表会出现内容相同的第二份（机制上已被导出 mbox 证伪到本轮时点），无需动作 | §2.2 |

---

## §4 全部复现命令（只读；按面排列）

```bash
cd /home/xuqianhui/y700-elden

# ── 面1a USTC（read-mail-ustc.py，不加 --seen）
python3 ~/.local/bin/read-mail-ustc.py --days 2
python3 ~/.local/bin/read-mail-ustc.py --days 1 | grep -i '30 Nov'     # 无输出 ⇒ 30-Nov 零封
# 精确到窗口的三箱计数（imaplib 直查）
python3 - <<'EOF'
import imaplib, importlib.util
spec = importlib.util.spec_from_file_location("rm", "/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); spec.loader.exec_module(rm)
M = imaplib.IMAP4_SSL(rm.HOST, rm.PORT); M.login(rm.USER, rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    print(box, M.select(box)[0], len(M.search(None,'(SINCE "30-Nov-2026")')[1][0].split()))
M.logout()
EOF
timeout 10 secret-tool search --all service smtp     # keyring 本轮可用（上一轮的锁已解）

# ── 面1b Outlook
sh scripts/read-mail-outlook.sh --check
sh scripts/read-mail-outlook.sh --days 2 --mailbox all
sh scripts/read-mail-outlook.sh --days 2 --mailbox all | awk '/^# mailbox/{b=$3;next}{c[b]++}END{for(k in c)print k,c[k]}'

# ── 面2 lore（Anubis PoW 走 lore-query.py；脚本见 /tmp/lore_threads.py）
for mid in \
 20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn \
 20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn \
 20261126052057.1544590-1-xiaqinghuan@mail.ustc.edu.cn \
 20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn \
 20261125142309.3265777-1-xiaqinghuan@mail.ustc.edu.cn \
 20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn \
 20261111035731.940893-1-xiaqinghuan@mail.ustc.edu.cn ; do
  curl -sS -A 'Mozilla/5.0' -o /tmp/t.mbox.gz "https://lore.kernel.org/all/$mid/t.mbox.gz"
  printf '%s ' "$mid"; gunzip -c /tmp/t.mbox.gz | grep -c '^From '
done

# ── 面2 wayland-devel navigation-intent（归档核对）
T='https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org'
curl -sS -A 'Mozilla/5.0' "$T/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/" -o /tmp/wl-thread.html
grep -c 179585895673 /tmp/wl-thread.html        # 0 ⇒ 旧 MID 未进归档
curl -sS -A 'Mozilla/5.0' "$T/export/wayland-devel@lists.freedesktop.org-RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2.mbox.gz?thread=RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2" -o /tmp/wl.mbox.gz
gunzip -c /tmp/wl.mbox.gz | grep -E '^(Message-ID|Date):'   # 仅 1 封 = 重发件

# ── 面3 patchwork（Anubis ⇒ 不可用）
curl -sS -A 'Mozilla/5.0' -o /tmp/pw.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/15033864/'

# ── 面4 GitLab
glab auth status; glab auth status --hostname salsa.debian.org; glab auth status --hostname gitlab.freedesktop.org
glab api --hostname gitlab.gnome.org 'projects/16763/issues/125'                       # phoc #125
glab api --hostname gitlab.gnome.org 'projects/16763/merge_requests/829'               # phoc !829
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2005'              # phosh !2005
glab api --hostname gitlab.gnome.org 'projects/19269/issues/127'                       # stevia #127
glab api --hostname gitlab.gnome.org 'projects/19269/merge_requests/344'               # stevia !344
glab api --hostname gitlab.gnome.org 'projects/22559/merge_requests/131'               # gmobile !131
glab api --hostname gitlab.gnome.org 'projects/16763/issues/125/notes?sort=desc&per_page=5'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/issues?state=all&updated_after=2026-11-29T20:00:00Z'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/merge_requests?state=all&updated_after=2026-11-28T00:00:00Z&per_page=50'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/repository/branches?per_page=100'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/repository/branches?per_page=100&search=sm8750'
glab api --hostname gitlab.com 'groups/mobian1/issues?state=all&updated_after=2026-11-28T00:00:00Z'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'

# ── 面5 GitHub
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8]) \(.review_comments)"'
gh api "repos/linux-msm/hexagonrpc/pulls/31/reviews" | python3 -c 'import json,sys;[print(x["submitted_at"],x["user"]["login"],x["state"]) for x in json.load(sys.stdin)]'
for n in 69 74 75; do gh api repos/denialwm/droidloom/issues/$n --jq '"#\(.number) \(.state) \(.updated_at) \(.comments)"'; done
```

---

## §5 残余风险

1. **窗口只有 ≈2 h**（22:30Z→00:45Z），且与上一轮 §9 的复读时点（≈23:0xZ）重叠 ⇒ 本轮的"0"是**短窗**结论；不要把"0 新信"外推到全天。
2. **`--replies-only` 不可用**（§2.1/§3-E）：若某维护者只回我、不回列表，本轮只能靠"IMAP 窗口内零封"这一整体读数兜住（该读数成立，故风险已被覆盖到窗口边界）；但**任何更早的"0 回复"历史结论**若只凭该开关，应重查。
3. **salsa / fd.o 的 notes 正文读不到**（§3-C）：`#61`、`#343` 的"无回"来自 issue 对象 `user_notes_count=0`，不是逐条读正文。
4. **patchwork 不可用**（§3-D）：本轮没有任何 patchwork 状态（state/checks/series）读数；若某系列在 lore 有件但 patchwork 状态异常，本轮看不到。
5. **门禁副作用**（§3-F）：本文件落盘后 `check-doctor.sh` §31/§33 会在父代理补索引/指针前判红 —— 这是**预期内的**，不是仓库损坏。
6. **归档侧的时效性**：`navigation-intent` 的旧 MID 仍可能在之后被放行（moderator 队列），届时应复核是否出现双份。

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-b.md`（本文件，唯一写入面）
