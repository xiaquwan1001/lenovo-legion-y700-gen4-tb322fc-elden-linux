# D10 通信跟踪 · 2026-11-29 第二轮（lane A，只读）

> **窗口**：`2026-11-28T22:00:00Z` → `2026-11-29T02:5xZ`（约 **4 h 50 min**）。
> 起点取「上一轮报告切点（`reports/comms-track-20261129.md`，06:0x–06:3x CST = `22:0x–22:3xZ`）」与「2026-11-28T00:00Z」的**更晚者**，再向前多取 30 min 冗余 ⇒ **22:00Z**。
> **硬边界**：全程只读。本轮**零外发、零回帖、零 push、未改任何仓库文件**（唯一写入 = 本文件）。
> 判据：邮件用 `himalaya`（outlook）+ `read-mail-ustc.py`（USTC）；lore 用 `t.mbox.gz` 原始 mbox 解析；GitHub 用 `gh`（登录态）；GitLab 用 `curl --noproxy '*'`。

## 1. 结论速览（数字先行）

| 项 | 值 |
|---|---|
| outlook 三箱（inbox/junk/Sent）窗口内新信 | **0 / 0 / 0 封**（`--check` 5×PASS + `envelope search 'date:2026-11-28T22:00..'` 三箱均 `Page: 1, empty`） |
| USTC 三箱窗口内新信 | **5 封**（INBOX 3 + Sent Items 4，其中 2 封是我方窗口内自我动作的回执；尚无**新的人类 inbound**） |
| **窗口内新的人类 inbound（两套邮箱合计）** | **0 封** |
| 我方窗口内外发（非本 lane 所为，属既有 lane 的动作，仅记账） | **4 封**（`[403]` wayland-devel 订阅确认、`[404]` 回 Pengyu Luo、`[405]` battmgr ping、`[406]` dpu-gamma ping） |
| lore 8 线程（含 M3 v10/v11 两版） | 8 条中 **0 条有人类新回复**；窗口内唯一变化 = **我方 2 封 ping 已进归档**（`battmgr` 24 封 / `dpu gamma` 2 封，末封 = `2026-11-29T00:39:1xZ` 我方） |
| GitHub 4 对象 | droidloom `#65` 无变化（末条仍我方 `22:25:57Z`）；`#69` 无变化；**`#74`/`#75` 窗口内新建**（`02:36:46Z`/`02:36:50Z`）；**hexagonrpc PR `#31` = 首条人类评审已出现**（`flamingradian`，`2026-11-28T16:55:55Z`）+ 我方 `00:26:47Z` 已回并 push `a23886a` |
| GitLab | gmobile `!131` / phoc `!829` **可核**（`merge_requests?iids[]` 列表端点 200，见 §5.0）；两者 `updated_at` 仍 `11-28T09:39Z`/`09:42Z` ⇒ **窗口内无变化**；phoc `#125` 同；Mobian = `droid-juicer !46`（`11-23T11:10Z`）无变化 |
| 需我方回信的动作 | **0 项**（无人类新意见 ⇒ 本轮无需起草任何回信） |
| 需父代理/用户裁决 | **3 项**（§6：wayland-devel 归档未进 ⇒ 重发与否；hexagonrpc 首条人类评审的回复已到位但有 1 处需人确认；D10 台账回填） |

## 2. 通道自检（先证通道，再谈 0 封）

### 2.1 outlook（himalaya v3.0.0，账号 `outlook`）

```
$ timeout -k 5 120 sh scripts/read-mail-outlook.sh --check
[PASS] himalaya 存在: /usr/bin/himalaya
[PASS] XOAUTH2 token 可取 (ortie, len=1420)
[PASS] mailbox 'inbox' 可 SELECT
[PASS] mailbox 'junk' 可 SELECT
[PASS] mailbox 'sent' 可 SELECT
check: 全部通过          rc=0
```

- **配置缺陷已由用户修好**：`~/.config/himalaya/config.toml:15` 现为 `mailbox.alias.sent = "Sent"`（D10.md 记的 `"Sent Items"` 已作废；脚本对两种配置都兼容，本轮未动用户配置）。
- 边界复核（不是「切点算错」）——按窗口起点做服务器侧日期检索：

```
$ for mb in inbox junk sent; do timeout -k 5 90 himalaya envelope search -m "$mb" -s 50 'date:2026-11-28T22:00..'; done
### inbox  → Page: 1, empty
### junk   → Page: 1, empty      （Mailbox 解析成 'Sent' 正确）
### sent   → Page: 1, empty
```

- 对照：同口径 `--days 2 --mailbox all` **能列出 16 封**（最近 = `2026-11-28 16:50` 本地 = `08:50Z`，guidog 三封 `#125`/`!131`/`!829` 回信），全部早于 22:00Z ⇒ 与本轮 0 封自洽，不是静默漏信。

```
$ timeout -k 5 200 sh scripts/read-mail-outlook.sh --days 2 --mailbox all
# mailbox: inbox   → 4826 … 4779（16 行，最新 2026-11-28 16:50）
# mailbox: junk    → 空
# mailbox: sent    → 85 |2026-11-28 12:03| himalaya SMTP test ; 80 |2026-11-28 11:13| asking for account registry approval
```

### 2.2 USTC（本轮**通道恢复**，上一轮是 SKIP）

上一轮（`reports/comms-track-20261129.md` §1）记「无图形会话 ⇒ keyring 无凭据 ⇒ 读不了」。本轮**实测已解锁**：

```
$ timeout -k 5 10 secret-tool lookup host smtp.ustc.edu.cn:465
2CVp49E5Acb86Uf8          # 非空 ⇒ keyring 有凭据
$ timeout -k 5 120 python3 ~/.local/bin/read-mail-ustc.py --days 2     # rc=0
INBOX 56 封 / "Junk E-mail" 1 封 / "Sent Items" 32 封      # SINCE 27-Nov-2026（IMAP 服务器侧 SINCE）
```

- **边界复核**：脚本用 `M.search(None, '(SINCE "27-Nov-2026")')`（服务器侧，按 received date），窗口起点 `11-28T22:00Z` 落在 `SINCE 28-Nov` 之前 ⇒ 覆盖；逐封按 `Date:` 换算 UTC 过滤，见 §3。
- 通道选择按 D10 口径探明，未猜：`ls scripts | grep -i mail` → `read-mail-outlook.sh` / `mail-append-sent.py` / `mail-draft-check.py` / `mailbox-*.py`（**仓库里没有 USTC 读信脚本**），USTC 工具在 `~/.local/bin/read-mail-ustc.py`（`.pi/skills/upstream-mail-ustc/SKILL.md` §4 指的就是它）。
- **D10.md 口径纠错**：`himalaya accounts list` 在 v3.0.0 是**不存在的子命令**（`error: unrecognized subcommand 'accounts'`），现行是 `himalaya account list` → `outlook  imap,smtp  default`。

## 3. USTC 增量逐封（窗口 = ≥ `2026-11-28T22:00Z`）

| 箱 | seq | Date 原文字面 | UTC | 发件人 | Subject | 判 |
|---|---|---|---|---|---|---|
| INBOX | 10509 | `Sun, 29 Nov 2026 00:28:49 +0000` | `00:28:49Z` | `wayland-devel-bounces@lists.freedesktop.org` | The results of your email commands | 系统回执 |
| INBOX | 10510 | 同上 | `00:28:49Z` | `wayland-devel-request@lists.freedesktop.org` | **Welcome to the "wayland-devel" mailing list** | **状态变化：订阅已确认成功** |
| INBOX | 10511 | `Sun, 29 Nov 2026 02:00:07 +0000` | `02:00:07Z` | `USTC GitLab <gitlab@ustc.edu.cn>` | netease-mini-player pipeline | 噪音 |
| Sent | 403 | `Sun, 29 Nov 2026 08:28:39 +0800` | `00:28:39Z` | 我方 | `confirm a15e2def5…` | 我方动作（订阅确认） |
| Sent | 404 | `08:28:45 +0800` | `00:28:45Z` | 我方 | `Re: [PATCH v8 0/2] …sm8750-lenovo-elden…` | 我方动作（回 Pengyu Luo；非本 lane） |
| Sent | 405 | `08:39:10 +0800` | `00:39:10Z` | 我方 | `Re: [PATCH] power: supply: qcom_battmgr: do not report power_now on SM8750` | 我方 ping |
| Sent | 406 | `08:39:11 +0800` | `00:39:11Z` | 我方 | `Re: [PATCH v2] drm/msm/dpu: reject undersized gamma LUT blobs` | 我方 ping |

- **「新的人类 inbound = 0」的证据**：INBOX 窗口内 3 封全为 `*-bounces@`/`*-request@`/`@ustc.edu.cn` 机器信；无 `From:` 为个人地址的新信（区间内最后一位人类来信仍是 `[10493] Pengyu Luo 05:56:59Z`，早于窗口，已在 `reports/comms-track-20261128-d.md` 记账并已由 `[404]` 回掉）。
- **退信/DSN 面**：窗口内 **0 封** `mailer-daemon`/DSN；`Junk E-mail` 仍只有 1 封 2026-11-26 的旧 `Nicolas Dufresne` 讨论信（非退信）。
- **我方两封 ping 的内容已确认落到 lore**（不是只在 Sent Items 里）：见 §4 表 `battmgr` / `dpu gamma` 两行的末封 = `00:39:10Z` / `00:39:11Z`。

## 4. lore 线程（逐线程封数 + 末封 + 人类/机器/我方）

**方法（本轮新增的可用口径）**：lore 的 HTML 端点对我们 **403**（`/`、`/raw`、`/t.atom` 全 403 nginx，连已知存在的 MID 也 403 ⇒ **403 不代表「不在归档」**），而 **`t.mbox.gz` 正常 200** ⇒ 一律取 gz mbox 后本地解析 `Date:/From:/Subject:`，按 `^From ` 计封数。

| # | 线程（对象） | 线程 URL | 封数 | 末封 UTC | 末封发件人 | 人类回复？ | 窗口内新？ |
|---|---|---|---|---|---|---|---|
| 1 | **M2 A2 battmgr** `[PATCH] power: supply: qcom_battmgr…` | `all/20261027132949.242685-1-…/t.mbox.gz` | **24** | **`2026-11-29T00:39:10Z`** | **我方**（ping） | 有，但末条人类 = **Konrad Dybcio `2026-10-23T13:57:29Z`**（其后 21/22/23 也是我方 + 11-29 ping） | **是（我方 ping 已归档）** |
| 2 | **M2 P3 dpu gamma v2** | `all/20261117052046.32092-1-…` | **2** | **`2026-11-29T00:39:11Z`** | **我方**（ping） | **无人类（0）** | **是（我方 ping 已归档）** |
| 3a | **M3-DTS elden v10** | `all/20261126052057.1544590-1-…` | **4** | `2026-11-26T05:30:05Z` | `sashiko-bot@kernel.org` | **无人类（0）** | 否 |
| 3b | **M3-DTS elden v11** | —— | **0（未投递）** | —— | —— | —— | 否；`patches/upstream/elden-dts-v11-20261126/README.md` 首行：`# elden 板 DTS v11 备料（**只有 cover/changelog 文本，无 DTS 改动**，未投递）` |
| 4 | **M4 camss series 1197609 v2** `[PATCH v2 0/2] camss: CSID power-on unwind…` | `all/20261031041154.308030-1-…` | **11**（含 v1 3/3） | `2026-11-02T09:22:10Z` | **Loic Poulain**（人类） | **有**，末条人类即末封 | 否 |
| 5 | **M6 dsi-phy v3** | `all/20261126052049.1544229-1-…` | **2** | `2026-11-27T20:26:47Z` | **Dmitry Baryshkov**（`Reviewed-by` + `Cc: stable`） | **有**（已是 R-b，见 `reports/comms-track-20261128-b.md` §2.b） | 否 |
| 6 | **M8 q28 dispcc（RFC）** `[RFC PATCH] clk: qcom: dispcc-sm8750: reset the MDSS blocks…` | `all/20261022140811.469417-1-…` | **5** | `2026-10-28T11:57:48Z` | **我方** | 有，末条人类 = **Taniya Das `2026-10-22T17:22:53Z`** | 否 |
| 7 | **M10 adsp nonsecure v3** `[PATCH v3] … mark the ADSP fastrpc node as non-secure domain` | `all/20261111035731.940893-1-…` | **8** | `2026-11-25T02:23:28Z` | **我方**（ping） | 有，末条人类 = **Konrad Dybcio `2026-11-09T14:16:40Z`** | 否 |
| 8 | **M11 pstore** `[PATCH 0/2] pstore/ram: refuse zones overlapping the initrd` | `all/20261116040049.434247-1-…` | **4** | `2026-11-25T09:07:09Z` | **我方**（ping） | **无人类（0）** | 否 |

命令（逐条，均套 `timeout -k 5 40`）：

```
curl -sS -o /tmp/lore-<tag>.mbox.gz -w '%{http_code} %{size_download}\n' -L \
     https://lore.kernel.org/all/<MID>/t.mbox.gz          # 8/8 → http=200（sizes: 133800/5628/12819/38556/9360/17336/11276/18838）
gzip -dc /tmp/lore-<tag>.mbox.gz | grep -c '^From '       # 封数：24/2/4/11/2/8/4/5
python3 /tmp/parse.py …                                   # 拆 Date/From → UTC 排序，取末封与末条人类
```

**投递闸门结论**：`battmgr` 与 `dpu gamma` 两封 `00:39Z` 的 ping **已进归档**（线程 `t.mbox.gz` 200 且末封就是它们）⇒ 上一轮遗留的「ping 是否真到列表」一项由本轮闭合，无需重发。

## 5. GitHub / GitLab（逐对象现态）

### 5.0 本轮新增工具事实（重要，影响「可核」判定）

| 事实 | 证据 |
|---|---|
| **gitlab.gnome.org 的 MR 单资源端点恒 `406`**（走代理/`--noproxy '*'`/HTTP1.1/带 UA 都一样），但 **issue 端点 `200`** | `curl --noproxy '*' .../projects/World%2FPhosh%2Fgmobile/merge_requests/131` → `http=406 bytes=0`；同前缀 `.../phoc/issues/125` → `http=200 bytes=1816` |
| ⇒ **MR 并非不可核**：改用**列表端点 + `iids[]`** 即可拿到全部字段 | `.../merge_requests?iids%5B%5D=131&state=all` → `http=200 bytes=2175`；`.../phoc/merge_requests?iids[]=829&state=all` → `http=200 bytes=3152` |
| GNOME 网页版 = **Client Challenge 图片 CAPTCHA**（Firefox 渲染 `title="Client Challenge"`），notes 正文 API `401` | 见 `…/notes?sort=desc` → `HTTP 401`；browserfetch 渲染结果 |
| lore **`/raw`、`/t.atom`、线程 HTML 全 403**（含已知 MID），只有 `t.mbox.gz` 通 | `all/oj34ljpmx…/raw` → 403 bytes=146；`all/oj34ljpmx…/t.mbox.gz` → **200 bytes=9360** |

### 5.1 GitLab

| 对象 | 现查（逐字） | 变化 | 窗口内？ |
|---|---|---|---|
| gmobile `!131` | `state=opened`、`draft=false`、`detailed_merge_status=mergeable`、`sha=4865aa8de663…`、`user_notes_count=2`、`updated_at=2026-11-28T09:39:36.213Z` | 无 | 否 |
| phoc `!829` | `state=opened`、**`draft=true`**（`work_in_progress=true`）、`detailed_merge_status=draft_status`、`sha=c2d2bf38e362…`、`notes=2`、`updated_at=2026-11-28T09:42:08.756Z` | 无 | 否 |
| phoc `#125` | `state=opened`、`user_notes_count=13`、`updated_at=2026-11-28T09:42:12.077Z`；**notes 正文 401 不可读** | 无 | 否 |
| Mobian（对象名纠偏） | **`Mobian-team/mobian-recipes` `!46` 不是我们的对象**（命中 2022 年 `draft: slip-streaming build-local *.deb`，closed）；我们的是 **`mobian1/droid-juicer` `!46`** = `configs: add Lenovo Legion Y700 Gen4 (TB322FC)`，`state=opened`、`draft=false`、`detailed_merge_status=mergeable`、`sha=ea9fe3d5c3bb…`、`user_notes_count=0`、`updated_at=2026-11-23T11:10:29.562Z` | 无（0 note 已维持 6 天） | 否 |

### 5.2 GitHub（`gh`，登录态）

| 对象 | 现查 | 变化 | 窗口内？ |
|---|---|---|---|
| droidloom `#65` | `closed`、`comments=4`、末条 **我方** `xiaquwan1001` `2026-11-28T22:25:57Z`、`updated_at=2026-11-28T22:25:57Z` | 无（上游自 `17:02:27Z` 关单后 0 新表态；末条仍是我们的重测回报） | **在窗口内，但是「我方评论」** —— 已在 `reports/comms-track-20261129.md` §3 报备，本轮无新增 |
| droidloom `#69` | `open`、`comments=0`、`updated_at=2026-11-28T01:55:36Z` | 无 | 否 |
| droidloom `#74` | `open`、`comments=0`、`created=updated=2026-11-29T02:36:46Z`（`xiaquwan1001`） | **新建** | **是** |
| droidloom `#75` | `open`、`comments=0`、`created=updated=2026-11-29T02:36:50Z`（`xiaquwan1001`） | **新建** | **是** |
| hexagonrpc PR `#31`（仓库 = **`linux-msm/hexagonrpc`**） | `state=open`、`draft=false`、`mergeable=true`、`mergeable_state=unstable`、`+1163/−81`、`13 files`、`7 commits`、`review_comments=2`、`issue comments=0`、head `a23886a1e4b5…`、`updated_at=2026-11-29T00:26:47Z`、check runs 唯一 `DCO` = `success` | **有实质变化**：首条**人类**评审 `flamingradian` `2026-11-28T16:55:55Z`；我方 `00:26:47Z` 已回并 push `a23886a`；体量 `+1279/−81/17 文件/6 提交` → `+1163/−81/13 文件/7 提交` | 评审 `16:55:55Z` **早于**窗口起点（但**从未进过任何 D10 报告**：`reports/comms-track-20261127.md` 记 `reviews=[]`/`comments=[]`，`reports/comms-track-20261129.md` §2 根本没列 PR#31）；我方回复 `00:26:47Z` **在窗口内** |

**PR #31 评审原文（inline，`hexagonrpcd/hexagonfs.c:452`）**：

> `flamingradian`（`2026-11-28T16:55:55Z`）：*"So... you want a new file type (`hexagonfs_overlay_ops`) which is so complex that it can't even be contained within hexagonfs (`hexagonrpcd/overlay.c`), and you want it used in the entire filesystem because it's the only one with writing. Can you maybe look at the existing file types instead?"*

**我方回复（`2026-11-29T00:26:47Z`，`in_reply_to=4728000684`）**：改用既有 `hexagonfs_mapped_ops`（补 `write`/`fsync`），弃 `hexagonfs_overlay_ops`，push `a23886a`；并逐条说明 `hexagonfs_mapped_ops` 现在如何报告可写。

## 6. 我方欠动作 / 需父代理或用户执行

| # | 项 | 类型 | 建议动作 | 草稿/证据路径 |
|---|---|---|---|---|
| 1 | **wayland-devel 归档仍未进**：订阅已确认（`INBOX[10510]` `00:28:49Z`），但我方 `2026-11-28T09:42Z` 那封 `Back / navigation intent on touchscreens…`（MID `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>`）在 lore **三个前缀全 404**、`lists.freedesktop.org` 月索引无 2026 月份（归档面停在 `2025-May`） | **需用户裁决** | 二选一：① 等 mailman 审核（`INBOX[10497]` 有 `awaits moderator approval`，`09:49:42Z`）；② **以订阅者身份重发**（现在发不再需要审核）。本 lane **不重发** | 原文 `out/mail-20261128/navigation-intent-01.txt`；复核命令见 §7 |
| 2 | **hexagonrpc PR #31 首条人类评审**已由别 lane 回复并 push `a23886a`，但 D10 台账未记 | 仅登记（+父代理核对是否需要补一条 PR 描述更新） | 在 `TASKS/dim/D10.md` 记：`flamingradian 2026-11-28T16:55:55Z` 评审「别新建 file type，复用既有」→ 我方 `00:26:47Z` 已按此重构（`+1163/−81/13/7`，`DCO` 绿，`mergeable_state=unstable` 仍因首次贡献者需 maintainer 点 run） | `gh api repos/linux-msm/hexagonrpc/pulls/31/comments`（本文件 §5.2） |
| 3 | **D10 台账回填（本 lane 不改 `TASKS/`）** | 需另一 lane | ① USTC 通道**已恢复**（keyring 解锁）⇒ 作废上一轮「SKIP」；② `himalaya accounts list` 是错命令，现行 `himalaya account list`；③ `mailbox.alias.sent` 现值 `"Sent"`（用户已修）；④ lore **HTML/`raw` 端点 403，只有 `t.mbox.gz` 可用**；⑤ **gitlab.gnome MR 单资源 406，但 `merge_requests?iids[]` 列表端点 200**（本轮据此才核到 `!131`/`!829`，别再写「不可核」）；⑥ 本报告需在 `TASKS/dim/D10.md` 或 `TASKS/NEXT.md` §4.0a T37 行挂指针（否则 `reports-orphan-check.py` 会判孤儿） | 本文件 |
| 4 | droidloom `#74`/`#75` 窗口内新建（我们自己的 issue，`02:36Z`） | 仅登记 | T55 已挂；无需动作，等维护者表态 | <https://github.com/denialwm/droidloom/issues/74> / `75` |
| 5 | `M3-DTS v11` | 仅登记 | **仍未投递**（备料目录只有 cover/changelog 文本）；T7 口径「等真实修订触发」不变 | `patches/upstream/elden-dts-v11-20261126/README.md` |
| 6 | M6 dsi-phy v3 的 `Reviewed-by: Dmitry Baryshkov` + `Cc: stable` | 仅登记（已在前序报告记过） | 下版带 trailer；本轮无新增动作 | `reports/comms-track-20261128-b.md` §2.b |

**无需起草任何回信**：两套邮箱窗口内人类 inbound = 0，lore 8 线程人类新回复 = 0 ⇒ 本轮 `out/` 下**未新增任何草稿**（唯一可能用到的草稿是 §6.1 的重发，原文本已在 `out/mail-20261128/navigation-intent-01.txt`）。

## 7. 未闭环 / 诚实边界

1. **本 lane 只读**：4 封窗口内外发（`[403]`–`[406]`）**不是本 lane 发的**，是同一会话里其他 lane 的动作；我只做「读回 + 归档复核」，不对其内容背书。
2. **`gitlab.gnome.org` notes 正文仍不可读**（`401`），所以 `!131`/`!829`/`#125` 只能给「计数 + 时间戳」，**不能**判断最新一条 note 是谁写的（计数 2 / 2 / 13 与上一轮相同 ⇒ 无新增 note，这个推论成立；但「末条是谁」未核）。
3. **`lists.freedesktop.org` wayland-devel 月归档索引无 2026 年目录**（索引末项 `2025-May`）⇒ 「fdo 侧也没归档」这一条**只能算弱证据**（可能只是索引页过期），强证据仍是 lore 三前缀 404 + 端点自证可用。
4. **lore 封数是 `^From ` 计行**，对 mbox 转义（正文里以 `From ` 开头的行）理论上可能多计；本轮 8 条线程的计数与上一轮报告逐字一致或只 +1（`battmgr`/`dpugamma` 各 +1 我方 ping），未出现异常跳变 ⇒ 采信。
5. **`bs4`/搜索面未做**：lore 列表级 `?q=` 页被 Anubis 挡（`200` 但是 "Making sure you're not a bot" 页），所以本轮的 8 条线程是**按已知 MID 直取**，不是全量搜索 ⇒ 若有我们不知道的新线程，本轮发现不了。
6. **patchwork 未查**（历史口径：Anubis 挑战页，HTTP 200 非 JSON）⇒ M4-c 的 `1197609` series 现态（`new`/`Changes Requested`）本轮没有独立复核。
7. 本报告的 `reports/` 孤儿风险：`reports-orphan-check.py` 需从 `TASKS/` 或 `PITFALLS/` 引用；本 lane 不写 `TASKS/`，已在 §6.3 登记给父代理。

## 8. 收尾

- 本文件 = 本轮唯一写入；**未改任何其它仓库文件、未外发、未回帖、未推 MR、未碰设备**。
- `收尾:` D10 第二轮（`22:00Z→02:5xZ`）两套邮箱人类新信 **0**、lore 8 线程人类新回复 **0**、GitLab 3 项无变化、GitHub 有 2 类真变化（droidloom `#74/#75` 新建 + hexagonrpc PR#31 首条人类评审已被我方 `a23886a` 处置）；**通道全部自证可用**（outlook 5×PASS、USTC keyring 恢复、lore `t.mbox.gz` 200、GNOME MR 列表端点 200）；**遗留 3 项待裁决**（§6.1 wayland-devel 归档/重发、§6.2 台账、§6.3 D10 文档回填）。

## 9. 附录：一次成批复核（本文件所有数字的复跑脚本，`2026-11-29T02:58:35Z` 实测）

```
$ timeout -k 5 120 sh scripts/read-mail-outlook.sh --check            → check: 全部通过
$ himalaya envelope search -m <inbox|junk|sent> 'date:2026-11-28T22:00..'  → 三箱均 "Page: 1, empty"
$ gzip -dc /tmp/lore-<tag>.mbox.gz | grep -c '^From '
    battmgr=24  dpugamma=2  eldenv10=4  camss=11  dsiphyv3=2  adsp=8  pstore=4  dispcc=5
$ curl --noproxy '*' '…/api/v4/projects/World%2FPhosh%2Fgmobile/merge_requests?iids%5B%5D=131&state=all'  → 200
$ curl --noproxy '*' '…/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests?iids%5B%5D=829&state=all'      → 200
$ curl -L 'https://lore.kernel.org/{all,wayland-devel,lkml}/<navigation-intent-MID>/t.mbox.gz' → 404 / 404 / 404
$ gh api repos/linux-msm/hexagonrpc/pulls/31 → open  rev_c=2  +1163-81  f=13  c=7  upd=2026-11-29T00:26:47Z
```

> 工作区状态：`git status --porcelain` = **2 个未跟踪文件** —— 本文件 + `reports/droidloom-52-remainder-20261129.md`（**另一 lane 的产物，非本 lane 写入**）；暂存区 0 项。

## 8. 父代理处置（2026-11-29 11:4x CST）

- **§6.1 wayland-devel**：按用户裁决「只是待审核就先等」⇒ **不重发**。证据：USTC INBOX `[10497]` `Sat, 28 Nov 2026 09:49:42 +0000`（= `Your message to wayland-devel@lists.freedesktop.org awaits moderator approval`），订阅确认 `[10510]` `Sun, 29 Nov 2026 00:28:49 +0000`（Welcome）。下轮观察点 = 该 MID 在 lore 出现与否。
- **§6.2 hexagonrpc PR #31**：父代理 `gh api repos/linux-msm/hexagonrpc/pulls/31` 复核 = `open/mergeable=true/unstable`、`+1163/−81`、13 文件/7 提交、`head a23886a`；review comments = `flamingradian 2026-11-28T16:55:55Z` + 我方 `2026-11-29T00:26:47Z`。结论：回复已到位，无需补动作。
- **§6.3 D10 回填**：已在 `TASKS/dim/D10.md` 追加「2026-11-29 二轮复扫」段（含本节裁决）。
