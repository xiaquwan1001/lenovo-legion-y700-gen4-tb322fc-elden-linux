# D10 通信跟踪 · 2026-11-30（c 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口**：`2026-11-30T00:45:00Z` → 读数时点 `2026-11-30T01:36Z`（≈51 min；本机 CST 08:45→09:36，UTC+8）。
> **上一轮全账**：`reports/comm-track-20261130-b.md`（窗口 11-29T22:30Z→11-30T00:45Z，结论"新信 0 / 回复 0"）。
> **只读纪律**：本轮未发任何邮件/评论/MR，未改订阅，未改 `TASKS/`、未改任何共享 README、未 `git commit`。
> **写入面**：仅本文件（派工单指定）。临时脚本只落在 `/tmp/`（`lore_threads_c.py`、`lore_lists_c.py`，均为上一轮 `/tmp/lore_threads.py` 的复制变体）。

---

## §0 三行结论

1. **人类新回复：0 条**（八条 lore 线程 / 四 GitHub 对象 / 六 GNOME 对象 / salsa `#61` / fd.o `#343` 的末条全部 ≤ 窗口起点或为我方）。
   **新邮件：1 封**（`[10519]` Patchwork **linuxtv** 状态通知，`Date` 11-30T00:36:02Z、**投递** 11-30T00:45:27Z ⇒ 落在本窗口内）——内容不是人写的信，是 **iris colorspace v3 进入 `Under Review` 且被指派 delegate**。
2. **dwc3 v17 归档 12/12 独立复核通过，线程 4 封全为我方，0 回复**（投出后 ~19 min，属正常早期，**不催**）。
   `linux-usb` / `linux-devicetree` / `linux-arm-msm` × `-1..-4` 逐 MID 取 `raw` 全部返回 mboxrd 报文。
3. **两个新事实（不是新信）**：① `patchwork.linuxtv.org` 的 **`/api/1.2/` 面可用**（同实例的 HTML 面仍 Anubis）⇒ 首次拿到我方 media 系列的真实 state/delegate/checks；据此 `iris v3` = `under-review` + delegate `0xB0D (Bryan O'Donoghue)` + **12/12 checks success**。
   ② `gmobile !131` 的 `updated_at` 在 **11-30T01:29:59Z** 变了，变因是 **title 被 `xuqianhui1001` 改写**（system note）——**不是本会话做的**，需父代理确认归属（§3-A）。

---

## §1 逐条状态总表（对象 / URL / 最新活动 UTC / 是否等我方 / 一句摘要）

### 1.1 本轮必查点（派工单点名）

| 对象 | URL | 最新活动（UTC） | 等我方 | 一句摘要 |
|---|---|---|---|---|
| **dwc3 v17**（4 封） | cover <https://lore.kernel.org/all/20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn/> | 投出 **11-30T01:26:00–01:26:03Z**；线程末封 = 我方 3/3 01:26:03Z | 否 | 线程 `t.mbox.gz` = **4 封，全部我方**（`-1..-4`，无 In-Reply-To）⇒ **Thinh / Greg / sashiko 均 0 回**；三列表归档 **12/12** |
| **droidloom `#79`** | <https://github.com/denialwm/droidloom/issues/79> | **01:12:14Z**（我方候选修复评论 `7265933108`） | 否 | `open`、`comments=1`（唯一一条是我方）⇒ **维护者 0 回**；issue 建于 01:05:47Z，现龄 ≈31 min。上游同窗口 00:53:07Z 推了 `Package release 56`（活跃但未答） |
| **phosh `!2013`**（app-grid 标记项） | <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013> | 建于 **11-30T00:38:32Z**；`head_pipeline.updated_at` **00:45:02Z** | 否 | `opened`、`draft=False`、**notes 0**（无 review note）、head `bc6975ae`、`detailed_merge_status=mergeable`、无 reviewer/assignee；**pipeline 串 = `manual`**（19/21 success，仅 `abi-compliance-checker`[阻塞]与 `unit-test:native-alpinelinux-edge`[allow_failure] 两个 manual 作业待按 play）——**该形态是 phosh 常态**（`!2001`/`!2008`/`!2012` 同为 `manual`，`!2005` 为 `success`），非我方异常 |
| droidloom `#69` / `#74` / `#75` | `/issues/69` `/74` `/75` | 11-28T01:55:36Z / 11-29T02:36:46Z / 11-29T02:36:50Z | 否 | 三者均 `open`、**`comments=0`**、`updated_at` 与 b 轮逐字相同 |

### 1.2 邮箱（通道级）

| 对象 | 通道 | 窗口内 | 等我方 | 一句摘要 |
|---|---|---|---|---|
| USTC `INBOX` | `mail.ustc.edu.cn:993` | **1 封**（`[10519]`） | 否 | `SINCE 30-Nov-2026` = **1**；就是 iris 的 patchwork 通知（§2.1）。keyring 本轮可用 |
| USTC `"Junk E-mail"` | 同上 | **0 封** | 否 | `SINCE 30-Nov` = 0（v17 的列表件未被判 SPAM 到本箱） |
| USTC `"Sent Items"` | 同上 | **4 封** | — | = v17 的 `[410]..[413]`（09:26:00–09:26:03 CST），与 `patches/upstream/dwc3-v17-20261130/SENT.md` 一致 |
| Outlook | himalaya / XOAUTH2 | **0 封** | 否 | `--check` 6/6 PASS；三箱 `--days 2` 最新 = 收件箱 `2026-11-29 19:50`（=11-29T11:50Z）、垃圾箱 `2026-11-30 05:45`（=11-29T21:45Z，营销件）、已发送 `11-28 12:03` ⇒ 窗口（08:45 CST 之后）零封 |

### 1.3 内核 lore 八线程（`t.mbox.gz` 实取，`(?m)^From \S+` 计数）

| 线程 | 首件 MID（URL） | 封数 | 末封 UTC | 末封作者（人类?） | 等我方 | 一句摘要 |
|---|---|---|---|---|---|---|
| **dwc3 v17**（新） | <https://lore.kernel.org/all/20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn/> | **4** | **11-30T01:26:03Z** | 我方（人） | 否 | 0 回复；等 Thinh/Greg/sashiko |
| battmgr SDP v3 | <https://lore.kernel.org/all/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/> | 25 | 11-29T09:19:17Z | 我方（人） | 否 | 与 b 轮**逐字相同**；等 Sebastian Reichel |
| dpu gamma LUT v2 +ping | <https://lore.kernel.org/all/20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn/> | 2 | 11-29T00:39:11Z | 我方（人，ping） | 否 | 同上，静默 1.5 d |
| elden DTS v10 | <https://lore.kernel.org/all/20261126052057.1544590-1-xiaqinghuan@mail.ustc.edu.cn/> | 4 | 11-26T05:30:05Z | `sashiko-bot`（bot） | 否 | 等 Bjorn/Konrad |
| M6 DSI-PHY v3 | <https://lore.kernel.org/all/20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn/> | 2 | 11-27T20:26:47Z | Dmitry Baryshkov（**人**，R-b） | 否 | R-b 在手，等 drm 树取件 |
| dwc3 v16 | <https://lore.kernel.org/all/20261125142309.3265777-1-xiaqinghuan@mail.ustc.edu.cn/> | 5 | 11-25T14:36:13Z | `sashiko-bot` | 否 | 已被 v17 取代（v16 线程无新件） |
| pstore/ram v1 +ping | <https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/> | 4 | 11-25T09:07:09Z | 我方（人，ping） | 否 | 14.6 d 零人类回复 |
| ADSP fastrpc v3 +ping | <https://lore.kernel.org/all/20261111035731.940893-1-xiaqinghuan@mail.ustc.edu.cn/> | 8 | 11-25T02:23:28Z | 我方（人，ping） | 否 | 静默 5.0 d |

> 判据：`t.mbox.gz` = 线程全集。**除新增的 v17 外，七条封数与末封时间与 b 轮逐字相同 ⇒ 窗口内 0 新件。**

### 1.4 wayland-devel `navigation-intent`

| 对象 | URL | 最新活动（UTC） | 等我方 | 一句摘要 |
|---|---|---|---|---|
| 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2` | <https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/> | 11-29T11:42:59Z（我方重发件） | 等列表方向意见（非欠动作） | 导出 mbox 仍 **1 封**（MID `<179595257914.1626367.8014580324938627817@mail.ustc.edu.cn>`），`0 comments / 1 participants`；**旧 MID `…179585895673…` 仍未进归档**（`grep -c` = 0） |

### 1.5 GitLab / GitHub / patchwork

> 口径：`notes N` = 对象 `user_notes_count`（不计 system note）。

| 对象 | URL | 最新活动（UTC） | 等我方 | 一句摘要 |
|---|---|---|---|---|
| phoc `#125` | <https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125> | 11-28T09:42:12Z | 否 | `opened` notes **13**，末条 = 我方 |
| phoc `!829`（Draft） | <https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829> | 11-28T09:42:08Z | 否 | `opened` draft，notes **2**，head `c2d2bf38` |
| phosh `!2005` | <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005> | 11-27T08:24:39Z | 否 | `opened` notes **3**，head `5300355a`，pipeline `success` |
| stevia `#127` | <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127> | 11-29T05:54:37Z | 否 | `opened`，`user_notes_count=0`（`/notes` 3 条全 system） |
| stevia `!344` | <https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344> | 11-29T09:02:31Z | 否 | `opened` notes **2**，head `32d3f319` |
| **gmobile `!131`** | <https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131> | **11-30T01:29:59Z**（变因见右） | 否 | notes 仍 **2**（guidog 问"是否 AI 生成" + 我方 11-28T09:40Z 答复）；`updated_at` 变化 = **title 改写 system note**（`display-panels: Add Lenovo Legion Y700 Gen4` → `data: Add display panel for Lenovo Legion Y700 Gen4 (elden)`），作者 = `xuqianhui1001`，**非本会话** |
| salsa `qcom-linux` `#61` | <https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/work_items/61> | 11-29T13:01:48Z | **是（等 `tiol`）** | `opened`、`user_notes_count=0`（≈12.6 h 无回）；Mobian-team 群 issue（`updated_after=11-29T20Z`）= **0**、MR = **0**、上游仓 commits（`since=11-29T20Z`）= **0** |
| `wayland-protocols` `#343` | <https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343> | 11-29T12:16:48Z | 否 | `opened`、`user_notes_count=0`（notes 正文仍 401） |
| hexagonrpc PR `#31` | <https://github.com/linux-msm/hexagonrpc/pull/31> | 11-29T00:26:47Z | 否 | `open`，`review_comments=2`、`comments=0`，head `a23886a1` ⇒ 无新活动 |
| gitlab.com `mobian1/*` | <https://gitlab.com/groups/mobian1> | `updated_after=11-28` issues/MRs = **`[]`** | 否 | 群内零活动 |
| **patchwork（linuxtv，media 面）** | <https://patchwork.linuxtv.org/api/1.2/patches/175036/> | **11-30T00:36:02Z** 通知（state 变更） | 否 | `[v3] media: iris: fill in a default colorspace` = **`under-review`**、delegate **`0xB0D` Bryan O'Donoghue**、**checks 12/12 success**（11-28T04:26Z：checkpatch/build/abi/cocci/static/media-patchstyle…）、`comments` 端点 = `[]`（无评审正文） |
| patchwork（kernel.org，soc/qcom 面） | <https://patchwork.kernel.org/api/1.2/patches/> | — | — | **不可用**：`api/1.2/patches/?q=…` 仍返回 **7043 B** Anubis「Making sure you're not a bot」挑战页 ⇒ 记「不可用」，**不等于 0** |

---

## §2 原始命令 + 读数（可复现）

### 2.1 面 1a — USTC 三箱（`read-mail-ustc.py`，**不加 `--seen`**）

```bash
python3 ~/.local/bin/read-mail-ustc.py --days 2
# 精确窗口计数（imaplib 直查，readonly 不置 \Seen）
python3 - <<'EOF'
import imaplib, importlib.util
spec = importlib.util.spec_from_file_location("rm", "/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); spec.loader.exec_module(rm)
M = imaplib.IMAP4_SSL(rm.HOST, rm.PORT); M.login(rm.USER, rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    print(box, M.select(box, readonly=True)[0], len(M.search(None,'(SINCE "30-Nov-2026")')[1][0].split()))
M.logout()
EOF
```
读数：`INBOX 1 [10519]` / `"Junk E-mail" 0` / `"Sent Items" 4 [410 411 412 413]`。
**唯一新信** `[10519]` 全头 + `INTERNALDATE`（BODY.PEEK，不置已读）：

```
Date: Mon, 30 Nov 2026 00:36:02 -0000
From: Patchwork <patchwork@linuxtv.org>
Subject: [linux-media] Patch notification: 2 patches updated
Message-ID: <179599896280.15266.15693131165164168777@linuxtv.org>
INTERNALDATE: "30-Nov-2026 08:45:27 +0800"   # = 00:45:27Z，落在本窗口（起点 00:45:00Z）
body:  [v2] iris colorspace: was New -> now Superseded
       [v3] iris colorspace: was New -> now Under Review
```
⇒ 这解释了 b 轮为何报 "INBOX 0"：**`Date` 在 00:36Z、投递在 00:45:27Z**，上一轮读点 00:45:0xZ 尚未落地/未及读。

### 2.2 面 1b — Outlook

```bash
sh scripts/read-mail-outlook.sh --check          # 6/6 PASS（himalaya + XOAUTH2 token len=1420 + 三箱 SELECT）
sh scripts/read-mail-outlook.sh --days 2 --mailbox all
```
读数：inbox 最新 `4891|2026-11-29 19:50`（CST）= 11-29T11:50Z；junk `161|2026-11-30 05:45` = 11-29T21:45Z；sent 最新 11-28 12:03 ⇒ 窗口内 **0**。

### 2.3 面 2 — lore 八线程

```bash
# /tmp/lore_threads_c.py = 上一轮 /tmp/lore_threads.py 的复制，THREADS 增加 dwc3-v17
python3 /tmp/lore_threads_c.py
# 等价的裸命令（PoW 由 ~/.local/bin/lore-query.py 的 solve()/pass-challenge 过）：
curl -sS -A 'Mozilla/5.0' -o t.mbox.gz 'https://lore.kernel.org/all/<MID>/t.mbox.gz'
gunzip -c t.mbox.gz | grep -c '^From '
```
读数（逐线程现取）：`dwc3-v17 79893 B / 4 封 / 末封 30 Nov 09:26:03 +0800 我方`；其余七条 = b 轮原值（25/2/4/2/5/4/8 封，末封 11-29T09:19:17Z … 11-25T02:23:28Z）。
v17 线程逐封：`-3 09:26:02`、`-4 09:26:03`、`-2 09:26:01`、`-1 09:26:00`（全部 `Qianhui Xu`，**无第 5 封**）。

**v17 三列表归档 12/12 独立复核（`/tmp/lore_lists_c.py`，逐 MID 取 `raw`）**：

```bash
python3 /tmp/lore_lists_c.py
# 内部做的事（list ∈ linux-usb / linux-devicetree / linux-arm-msm，n ∈ 2..4）：
#   GET https://lore.kernel.org/<list>/20261130012603.189458-<n>-xiaqinghuan@mail.ustc.edu.cn/raw
```
读数：`linux-usb 2:OK 3:OK 4:OK` / `linux-devicetree 2:OK 3:OK 4:OK` / `linux-arm-msm 2:OK 3:OK 4:OK`；
抽验 `-2` 的 raw 首行 = `From mboxrd@z Thu Jan  1 00:00:00 1970` + `Authentication-Results: smtp.subspace.kernel.org; … smtp.remote-ip=202.38.64.46`（真报文，非挑战页）。
cover 由 `t.mbox.gz` 已证 ⇒ **12/12 与 `SENT.md` 一致**。

### 2.4 面 3 — patchwork 两面（本轮首次可用的一面 + 仍被拦的一面）

```bash
# A) linuxtv（media）：/api/1.2/ 可用，HTML 面仍 Anubis
curl -sS -A 'Mozilla/5.0' -o /dev/null -w '%{http_code} %{size_download}\n' \
  'https://patchwork.linuxtv.org/api/1.2/projects/?linkname=linux-media'          # 200 4205
curl -sS -A 'Mozilla/5.0' -o /dev/null -w '%{http_code} %{size_download}\n' \
  'https://patchwork.linuxtv.org/project/linux-media/patch/20261128023628.24408-1-xiaqinghuan@mail.ustc.edu.cn/'   # 200 7043 = 挑战页
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/?project=1&submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=50'
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/'              # v3 详情（state/delegate/series）
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/checks/'       # 12×success
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/comments/'     # []
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/174910/checks/'       # 11-27 系列：media-ci cherry-pick fail
# B) kernel.org（soc/qcom）：仍被 Anubis 拦
curl -sS -A 'Mozilla/5.0' -o /tmp/pw.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?q=dwc3%20two%20connectors'      # 200 7043 + anubis
```
读数（我方在 linuxtv `project=1` 的 31 贴，按日期倒序，**只列 media 相关**）：

| id | 日期 | state | delegate | check |
|---|---|---|---|---|
| 175036 | 11-28T02:36:28Z | **under-review** | `0xB0D` Bryan O'Donoghue | **success（12/12）** |
| （v2 同题） | 11-28T00:37:37Z | superseded | — | — |
| 174907 / 174910 / 174913 | 11-27T15:20:2xZ | changes-requested ×3 | `0xB0D` | **fail**（`media-ci`: *Failed to cherry-pick patch series*，11-27T16:46/16:51Z） |

> 11-27 那组三贴里 `1/3 bus_info prefix` 与 `3/3 crop rectangle` **至今无后继版本**；本仓 11-28 已有结论（`reports/v4l2-compliance-v2-20261128.md`）：1/3 与主线 `1facae9bc3c1` **逐字节重复**、3/3 已被主线重写取代 ⇒ **"撤"是既定决定**，其 `changes-requested` + CI cherry-pick 失败属**预期残留**（§3-C）。

### 2.5 面 4 — GitLab

```bash
glab auth status        # GNOME / gitlab.com 可用（keyring），salsa / fd.o 无 token（见 §4 残余风险）
# GNOME 六件（numeric id：phoc=16763 phosh=16747 stevia=19269 gmobile=22559）
for p in "16763/issues/125" "16763/merge_requests/829" "16747/merge_requests/2005" \
         "19269/issues/127" "19269/merge_requests/344" "22559/merge_requests/131"; do
  glab api --hostname gitlab.gnome.org "projects/$p"; done
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013'                     # phosh !2013
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013/notes'               # 2 条全 system
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013/pipelines'           # fork 41528 的 pipeline 1155582
glab api --hostname gitlab.gnome.org 'projects/41528/pipelines/1155582/jobs?per_page=50'      # 19 success + 2 manual
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/issues?state=all&updated_after=2026-11-30T00:45:00Z'
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/merge_requests?state=all&updated_after=2026-11-30T00:45:00Z'
glab api --hostname gitlab.gnome.org 'projects/22559/merge_requests/131/notes?sort=desc&per_page=10'   # 01:29:59Z title 变更
# salsa（匿名 REST，--noproxy 必需）
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/issues?state=all&updated_after=2026-11-29T20:00:00Z'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/merge_requests?state=all&updated_after=2026-11-29T20:00:00Z&per_page=50'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/repository/commits?since=2026-11-29T20:00:00Z'
# fd.o / gitlab.com
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
glab api --hostname gitlab.com 'groups/mobian1/issues?state=all&updated_after=2026-11-28T00:00:00Z'
glab api --hostname gitlab.com 'groups/mobian1/merge_requests?state=all&updated_after=2026-11-28T00:00:00Z'
```
读数要点：
- **phosh `!2013`**：`created 00:38:32Z`、`updated 00:38:37Z`、`sha bc6975ae`、`user_notes_count=0`（`/notes` 仅 2 条 system：mentioned-in-commit / added-1-commit）、`detailed_merge_status=mergeable`、`reviewers=[]`；
  `head_pipeline` = fork `41528` 的 `1155582`：`status=manual`，作业 21 个 = **19 success**、`abi-compliance-checker`(**manual, 阻塞**)、`unit-test:native-alpinelinux-edge`(manual, allow_failure)；
  对照：`!2001 guidog`、`!2008 sparkd`、`!2012 devrtz` 的 `head_pipeline.status` **同为 `manual`** ⇒ 常态，非我方缺陷；`!2005` 为 success。
- **GNOME 群聚合**：窗口内 issues = **0**；MRs = **1**，即 `gmobile!131` 的 01:29:59Z。
- **gmobile `!131`** 那条 system note 全文：`changed title from display-panels: Add Lenovo Legion Y700 Gen4 to data: Add display panel for Lenovo Legion Y700 Gen4 (elden)`（作者 `xuqianhui1001`）。
- **salsa**：`#61` `updated_at 11-29T13:01:48Z` / `user_notes_count=0`；群 issues/MRs/上游 commits（截至 11-29T20Z 之后）= **全 0**。

### 2.6 面 5 — GitHub

```bash
gh api repos/denialwm/droidloom/issues/79 \
  --jq '"#\(.number) \(.state) created=\(.created_at) updated=\(.updated_at) comments=\(.comments)"'
gh api 'repos/denialwm/droidloom/issues/79/comments?per_page=50' \
  --jq '.[] | "\(.id) \(.created_at) \(.user.login)"'
gh api repos/denialwm/droidloom/issues/comments/7265933108 --jq '.body' | head -25
for n in 69 74 75; do gh api repos/denialwm/droidloom/issues/$n --jq '"#\(.number) \(.state) \(.updated_at) c=\(.comments)"'; done
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T00:00:00Z&per_page=20' --jq '.[] | "\(.commit.author.date) \(.commit.message[0:60])"'
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8]) rc=\(.review_comments) c=\(.comments)"'
```
读数：`#79 open created=01:05:47Z updated=01:12:14Z comments=1`（唯一评论 id `7265933108`，`xiaquwan1001`，01:12:14Z = 我方候选修复：`composer-follow-latest-configure` 分支/补丁链接 + 3 tests 通过 + 明说未做设备侧 A/B）；
`#69/#74/#75` = `open` & `c=0`；droidloom 窗口内提交 = `2026-11-30T00:53:07Z Doctor Logix: Package release 56`（上游活跃，与 `#79` 无关）；
`hexagonrpc#31` = `open 11-29T00:26:47Z a23886a1 rc=2 c=0`（无新活动）。

---

## §3 欠动作 / 需用户裁决

| # | 事项 | 类型 | 建议动作 | 依据 |
|---|---|---|---|---|
| **A** | **`gmobile !131` 的 title 在 01:29:59Z 被 `xuqianhui1001` 改写**（`display-panels: Add Lenovo Legion Y700 Gen4` → `data: Add display panel for Lenovo Legion Y700 Gen4 (elden)`）——**本会话只读、未做此操作** | 需父代理确认 | 请确认是否父代理/其他 lane 所为：若是，本行只是记账；若**不是**，则说明我方账号另有会话在写 GitLab，需查明（凭据共享面）。title 语义本身无问题（更贴合 gmobile 的 `data/` 前缀惯例） | §2.5 notes 全文 |
| **B** | **无一条"必须回复"**：八 lore 线程 + 四 GitHub + 六 GNOME + salsa `#61` + fd.o `#343` 末条全为我方/bot；`phosh !2013` 0 review note | 结论 | 本轮不需任何草稿；若后续出现评审，仍按三件必备（AI 披露 / 每条论断附可复现证据 / 逐条回应）起草，**投递须用户按批放行** | §1 全表 |
| **C** | **`iris v3` 已 `under-review` + delegate `0xB0D`**；11-27 组 `1/3`、`3/3` 停在 `changes-requested` 且 `media-ci` cherry-pick 失败 | 观察项（不需动作） | 1/3（与主线 `1facae9bc3c1` 重复）与 3/3（主线已重写）既定结论是"撤"⇒ 现状态语义 = 已弃用。**若想清理**，需在 patchwork 上标 `superseded`（写操作/需登录，本轮未做，**是否要清理 = 用户裁决**，优先级低） | `reports/v4l2-compliance-v2-20261128.md` §1/§3 + §2.4 |
| **D** | **dwc3 v17 / droidloom `#79` 均 < 1 h，0 回** | 观察项 | **不催**。v17 v16→v17 只差元数据，Thinh/Greg 的历史延迟 ≥ 数日；`#79` 上游 22 min 前还在推 commit，未读属正常 | §1.1 |
| **E** | **patchwork kernel.org 仍 Anubis**（soc/qcom 面：dwc3、elden DTS、battmgr、pstore、fastrpc 的 state/checks 全看不到） | 阻塞（工具面） | 已找到**半边解法**：`patchwork.linuxtv.org` 的 `/api/1.2/` 可用（media 面已通），`patchwork.kernel.org` 的同一路径仍挑战。若要恢复 soc 面，需带 PoW 的客户端（`~/.local/bin/lore-query.py` 的 `solve()` 可复用）——**新增脚本/改工具属写操作，请裁** | §2.4 |
| **F** | **salsa / gitlab.freedesktop.org 的 notes 正文读不到**（`401`，本机无这两 host 的 glab 登录） | 阻塞（需用户） | 现结论靠对象级 `user_notes_count=0` 支撑（`#61`、`#343`），不影响本轮判定；要正文需用户自行建 PAT 并 `glab auth login --hostname …`（我**不代建、不代填**） | §2.5 |
| **G** | **本文件会触发两道门禁**：`reports/README.md` 索引未含本文件（§31）⇒ FAIL；`reports/` 角度层无指针（§33）⇒ 判孤儿 FAIL | 需父代理处理（我**未**改共享 README/TASKS） | 两步机械操作：`python3 scripts/reports-index.py`；在 `TASKS/dim/D10.md` 追加指针行，例如：<br>`- comm-track-20261130-c.md — D10 通信跟踪 c 轮（只读）：v17 归档 12/12 零回复、iris v3 转 under-review、droidloom #79 待答。` | `scripts/doctor/31-reports-index.sh`、`33-reports-orphan.sh` |
| **H** | `navigation-intent` 旧 MID 仍在 moderator 队列 | 观察项 | **不催、不重发** | §1.4 |

---

## §4 残余风险

1. **窗口仅 ≈51 min**：所有"0"都是短窗结论，不得外推全天；v17 的"0 回复"更是 19 min 的读数。
2. **`read-mail-ustc.py --replies-only` 仍事实性失效**（`OUR_IDS` 硬编码 2026-10 三个 MID，`read-mail-ustc.py:13-15`）⇒ 本轮"0 回复"一律以 lore `t.mbox.gz`、patchwork API、GitHub/GitLab 读数为判据，未使用该开关。
3. **patchwork 覆盖不对称**：linuxtv（media）已通；kernel.org（soc/qcom）仍 7043 B 挑战页 ⇒ dwc3/DTS/battmgr/pstore/fastrpc 的 `state/delegate/checks` **本轮无读数**，若某系列被标 `changes-requested` 我看不到。
4. **salsa / fd.o notes 正文 401**：`#61`、`#343` 的"无回"来自 `user_notes_count=0`，非逐条正文。
5. **salsa `#61` 的"等 `tiol`"已 ≈12.6 h**：若继续静默，处置（自答/转 MR/搁置）仍是 §3 里 b 轮的裁决项，未变。
6. **门禁副作用**：本文件落盘后 `check-doctor.sh` §31/§33 会在父代理补索引/指针前判红——**预期内**，非仓库损坏。
7. **`gmobile !131` title 变更来源未定**（§3-A）：在查清前，不能排除"我方账号存在另一写入方"。

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-c.md`（本文件，唯一写入面）
