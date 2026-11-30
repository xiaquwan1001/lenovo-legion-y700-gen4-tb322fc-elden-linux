# D10 通信跟踪 · 2026-11-30（d 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际）**：`2026-11-30T01:36:00Z` → 读数时点 `2026-11-30T01:49Z`（≈13 min）。
> **窗口口径校正（必读）**：派工单写「窗口 = 2026-11-30T01:50Z → 现在」，但**本机时钟读数 01:45–01:49Z**，
> 并与外部 HTTP `Date:` 交叉核对**逐秒一致**（`curl -sI https://lore.kernel.org/all/` ⇒ `date: Mon, 30 Nov 2026 01:45:48 GMT`
> vs 本地 `date -u` `2026-11-30T01:45:49Z`）⇒ **不是时钟漂移**，是窗口起点写得比现实早 ~1–14 min。
> 故本轮以**上一轮全账 `reports/comm-track-20261130-c.md` 的读点 01:36Z** 为基线（保守、不漏），窗口内事件均已覆盖。
> **上一轮全账**：`reports/comm-track-20261130-c.md`（窗口 00:45Z→01:36Z）。
> **只读纪律**：本轮未发信/未评论/未开 MR/未改订阅/未改 `TASKS/`/未改任何共享 README/未 `git commit`。
> **写入面**：仅本文件。临时脚本只落 `/tmp/`（`lore_check_d.py`、`lore_tnoc_d.py`，均为 c 轮 `/tmp/lore_threads_c.py` 的取数变体）。

---

## §0 三行结论

1. **新信 2 封，且两封都「对我们要紧但不欠动作」**：
   ① `[10520]` **sashiko-bot 对 dwc3 v17 的自动评审 = 「found no issues」**（01:35:30Z，In-Reply-To = v17 cover）；
   ② `[10521]` **Jie Gan（Qualcomm，人）回复我们 11-27 的「撤系列」信 = 接受撤稿并欢迎后续提交**（01:39:14Z，TNOC periphid 系列）。
2. **v17 状态更新为 5 封**（4 我方 + 1 sashiko）；三列表归档复核 **12/12 我方 + 1 sashiko（仅 `linux-usb`，符合其 `Cc:`）**。
   **Thinh / Greg = 0 回**，投出仅 ~23 min ⇒ **不催**。
3. **其余对象零变化**：droidloom `#79/#69/#74/#75`、phosh `!2013`、GNOME 群六件 + 群聚合、salsa `#61`、fd.o `#343`、
   hexagonrpc `#31`、gitlab.com `mobian1`、wayland-devel 线程、USTC Junk/Sent、Outlook 三箱——**逐条读数与 c 轮相同**。
   droidloom 侧**无 release 57**（仓内最新提交仍是 `Package release 56` @00:53:07Z，且仓**无版本 tag**，只有 `packages` 一个 tag）、**无新 PR / 无新 issue**（`#79` 仍是编号最大者）。

---

## §1 逐条状态表

### 1.1 必查点 1 — dwc3 v17（cover MID `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`）

| 项 | 读数 | 判读 |
|---|---|---|
| 线程封数（`t.mbox.gz`） | **5 封**（c 轮 4 封） | 新增 1 封 = sashiko |
| 我方封 | 4（`-1` 01:26:00Z / `-2` :01 / `-3` :02 / `-4` :03，全 `Qianhui Xu`） | 与 `patches/upstream/dwc3-v17-20261130/SENT.md` 一致 |
| **sashiko** | `[10520]` `Date: Mon, 30 Nov 2026 01:35:30 +0000`，MID `<sashiko-outbox-240210@kernel.org>`，`In-Reply-To` = cover | 正文逐字：**“Sashiko has reviewed this 3-patch series and found no issues.”** + 链接 `https://sashiko.dev/#/patchset/20261130012603.189458-1-…` ⇒ **无待办技术项** |
| **Thinh Nguyen** | **0 封** | 投出 ~23 min，**不催**（v16→v17 只差元数据；其历史响应 ≥ 数日） |
| **Greg KH** | **0 封** | 同上 |
| 归档复核 | `linux-usb` / `linux-devicetree` / `linux-arm-msm` × `-1..-4` **12/12 OK**（逐 MID 取 `raw`，真 mboxrd 报文）；sashiko 回复在 **`linux-usb` = OK**，另两列表 **404（预期：其 `To/Cc` 只含 us + `linux-usb`）** | 13/13 应有件到齐 |
| 邮箱侧 | `[10520]` 在 `INBOX`（未加 `--seen`，未置已读） | 列表信未被判 SPAM |

**结论**：v17 目前唯一外部反馈 = 机器人「无 issue」；人类维护者静默，属正常早期。**欠动作 = 无。**

### 1.2 必查点 1b（口径要求）— `--replies-only` 复核

`read-mail-ustc.py --days 3 --replies-only` ⇒ 三箱均 **0 封**（`=== INBOX : 0 封（SINCE 27-Nov-2026）=== [replies-only]` 等三行）。
**该开关仍是事实性失效**（`read-mail-ustc.py:13-15` 的 `OUR_IDS` 硬编码 2026-10 三个 MID）⇒ 本轮两封新信**它不是判据**，
真正判据 = `INBOX SINCE 30-Nov-2026` 直查（3 封：`10519/10520/10521`）+ 逐封 `BODY.PEEK[HEADER.FIELDS …]` 读 `In-Reply-To`。

### 1.3 必查点 2 — denialwm/droidloom

| 对象 | 最新活动（UTC） | 等我方 | 一句摘要 |
|---|---|---|---|
| `#79`（含我方候选修复评论 `7265933108`） | **01:12:14Z**（= 我方评论，**未变**） | 否 | `open`、`comments=1`（唯一一条是我方 `xiaquwan1001`）；issue 建于 01:05:47Z，现龄 ≈44 min ⇒ **维护者 0 回，正常** |
| `#69` | 11-28T01:55:36Z | 否 | `open`、`c=0`（与 c 轮逐字相同） |
| `#74` | 11-29T02:36:46Z | 否 | `open`、`c=0` |
| `#75` | 11-29T02:36:50Z | 否 | `open`、`c=0` |
| **release 57?** | 仓内最新提交 = **`2026-11-30T00:53:07Z Package release 56`**；`since=01:00Z` 提交列表 = **`[]`**；`/tags` 仅 **`packages`** | — | ⇒ **无 release 57**（该仓用 commit 复写 "Package release N"，非 release 对象） |
| **新 PR / 新 issue?** | `/issues?state=all&sort=created&desc` 前 8 = `72..79`，**编号最大仍是 `#79`**（其后无他人新建） | — | ⇒ **我们 `#79` 之后无人跟进**（无新 issue、无新 PR、无评论） |

### 1.4 必查点 3 — phosh `!2013`

| 项 | 读数 | 判读 |
|---|---|---|
| 状态 / 时间 | `opened`、`created 00:38:32Z`、**`updated 00:38:37Z`（未变）** | 无新活动 |
| review | `user_notes_count=0`；`/notes` 仍只有 2 条 **system**（`mentioned in commit` 00:38:42Z、`added 1 commit` 00:38:44Z） | **0 人类评审意见** |
| head / 合并性 | `sha bc6975ae`、`detailed_merge_status=mergeable`、`reviewers=[]` | 与 c 轮相同 |
| pipeline | `head_pipeline.status = manual`（fork `41528` / pipeline `1155582`：19 success + `abi-compliance-checker`(manual,阻塞) + `unit-test:native-alpinelinux-edge`(manual, allow_failure)） | **phosh 常态**（`!2001/!2008/!2012` 同为 `manual`）⇒ 非我方异常，**不手动 play**（属写操作，未授权） |

### 1.5 必查点 4 — 常设对象（通道 + 列表 + 六件 + 三站点）

| 对象 | 窗口内读数 | 等我方 | 摘要 |
|---|---|---|---|
| USTC `INBOX` | **3 封** `SINCE 30-Nov-2026` = `10519/10520/10521` | 否 | `10519` = c 轮已记的 linuxtv patchwork 通知（投递 00:45:27Z）；`10520/10521` = 本轮新信 |
| USTC `"Junk E-mail"` | **0 封** | 否 | v17 的列表件与 sashiko 回复均未入垃圾箱 |
| USTC `"Sent Items"` | **4 封**（`410..413` = v17 四封） | — | **本轮无任何发信** |
| Outlook（`--check` 6/6 PASS） | **0 封** | 否 | inbox 最新 `2026-11-29 19:11` CST、junk 最新 `2026-11-30 05:45` CST（=11-29T21:45Z 营销件）、sent 最新 `11-28 12:03` ⇒ 窗口（09:36 CST 后）零封 |
| lore 七线程（除 v17） | **封数与末封时间与 c 轮逐字相同** | 否 | battmgr-v3 **25**（末 11-29T09:19:17Z 我方）· dpugamma-v2 **2**（11-29T00:39Z 我方 ping）· elden-v10 **4**（11-26T05:30Z sashiko-bot）· dsi-phy-v3 **2**（11-27T20:26Z Dmitry R-b）· dwc3-v16 **5**（11-25T14:36Z sashiko-bot）· pstore-v1 **4**（11-25T09:07Z 我方 ping）· adsp-v3 **8**（11-25T02:23Z 我方 ping） |
| lore **新增第 8 条**（TNOC periphid，派工单未列，本轮由新信引出） | **6 封**，末封 = Jie Gan 01:39:14Z | 否 | 见 §1.6 |
| GNOME 六件 | 逐件 `updated_at` **全部未变** | 否 | phoc `#125` notes 13（11-28T09:42:12Z）· phoc `!829` notes 2（11-28T09:42:08Z，head `c2d2bf38`）· phosh `!2005` notes 3（11-27T08:24:39Z）· stevia `#127` notes 0（11-29T05:54:37Z）· stevia `!344` notes 2（11-29T09:02:31Z，head `32d3f319`）· gmobile `!131` notes 2（见下） |
| GNOME 群聚合 | `updated_after=01:36Z` ⇒ **issues 0 / MRs 0** | 否 | 窗口内 GNOME 侧零活动 |
| gmobile `!131` | `updated 01:29:59Z`（title 改写，**派工单已认领为父代理所为 ⇒ 不报异常**）；notes 仍 **2**；head `4865aa8d`、pipeline `success` | 否 | 唯一未答项仍是 guidog 11-28 的「AI 生成？」——**我方 11-28T09:40Z 已答**，等其回应 |
| salsa `qcom-linux` `#61` | `open`、`updated 11-29T13:01:48Z`、`user_notes_count=0` | **是（等 `tiol`）** | 静默 ≈12.8 h；`Mobian-team` 群 `updated_after=11-30T00:00Z` ⇒ issues **0** / MRs **0** |
| fd.o `wayland-protocols` `#343` | `open`、`updated 11-29T12:16:48Z`、`user_notes_count=0` | 否 | 无回（notes 正文仍 401，见 §3-F） |
| hexagonrpc `#31` | `open`、`updated 11-29T00:26:47Z`、head `a23886a1`、`rc=2 c=0` | 否 | 无新活动 |
| gitlab.com `mobian1` | `updated_after=11-29T00:00Z` ⇒ issues **0** | 否 | 零活动 |
| wayland-devel `navigation-intent` 线程 | 线程页 **`0 comments / 1 participants`**（页面 200 / 19217 B） | 等列表方向意见（非欠动作） | 仍只有我方那一封；旧 MID `…179585895673…` 仍未进归档（c 轮已记） |
| patchwork kernel.org（soc/qcom 面） | `api/1.2/patches/?submitter=…` ⇒ **200 / 7042 B，含 7 处 `anubis`** | — | **仍不可用**（≠ 0 读数）；dwc3/elden/battmgr/pstore/fastrpc/TNOC 的 `state/delegate/checks` 本轮仍看不到 |
| patchwork linuxtv（media 面） | 我方最新 5 贴：`175036 under-review`（11-28T02:36:28Z）· `175033 superseded` · `174913/174907/174910 changes-requested` | 否 | 与 c 轮逐字相同 |

### 1.6 新信 2 详录

**`[10520]` sashiko-bot（bot，非人）— v17 干净通过**

```
Date: Mon, 30 Nov 2026 01:35:30 +0000
From: sashiko-bot@kernel.org
To: "Qianhui Xu" <xiaqinghuan@mail.ustc.edu.cn>   Cc: linux-usb@vger.kernel.org
Subject: Re: [PATCH v17 0/3] usb: dwc3: support two connectors sharing one HS data bus
Message-ID: <sashiko-outbox-240210@kernel.org>
In-Reply-To: <20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>
References: <20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>
body: Sashiko has reviewed this 3-patch series and found no issues.
      Sashiko AI review · https://sashiko.dev/#/patchset/20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn
```
判读：**仅归档于 `linux-usb`**（其 `Cc:` 只有该列表 ⇒ `linux-devicetree`/`linux-arm-msm` 取 raw 得 404 属**正确**）。
注意：**bot「无 issue」≠ 维护者审核**，不改变「等 Thinh/Greg」的状态；也不构成任何可对外引用的批准。

**`[10521]` Jie Gan（Qualcomm，人）— TNOC periphid 撤系列被接受**

```
Date: Mon, 30 Nov 2026 09:39:14 +0800            # = 01:39:14Z
From: Jie Gan <jie.gan@oss.qualcomm.com>
Subject: Re: [PATCH 0/2] arm64: dts: qcom: sm8750: describe the TNOC AMBA periphid
In-Reply-To: <179578582079.1094405.15142623585619157958@mail.ustc.edu.cn>   # 我方 11-27T13:23:40Z 的撤稿信
Cc: Bjorn Andersson / Konrad Dybcio / Rob Herring / Krzesimir… (devicetree, linux-arm-msm, lkml)
引文 = 我方整封撤稿说明（含 AI 披露段，逐字保留）
正文：You're welcome to fix the issue. Thanks for your work on this.
      Please don't hesitate to fix any issues you find in the future.
      Thanks, Jie
```
判读：**接受我方「作为重复件撤回」（其 `[PATCH 0/4] Fix the TraceNoC probe issue on QCOM platform`，series 1214623 为载体）**，
并欢迎后续再提交。**不欠动作**（礼貌致谢类，无需回信；且本轮禁止外发）。
TNOC 线程现 6 封全貌：我方 `0/2`(11-27T11:31:56Z→19:31:56+0800)、`1/2`、`2/2` + sashiko `Re: 2/2`(11-27T11:41:59Z) + 我方撤稿(11-27T13:23:40Z) + Jie 致谢(01:39:14Z)。

---

## §2 原始命令 + 读数（可复现）

### 2.1 USTC 三箱（不加 `--seen`；窗口精确计数 + 逐封头）

```bash
python3 ~/.local/bin/read-mail-ustc.py --days 2            # 三箱清单（[10519..10521] / Junk 6 封均 11-29 / Sent 15 封）
python3 - <<'EOF'
import imaplib, importlib.util
spec = importlib.util.spec_from_file_location("rm", "/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); spec.loader.exec_module(rm)
M = imaplib.IMAP4_SSL(rm.HOST, rm.PORT); M.login(rm.USER, rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    M.select(box, readonly=True)
    print(box, M.search(None,'(SINCE "30-Nov-2026")')[1][0].split())
M.select('INBOX', readonly=True)
for n in (b'10520', b'10521'):
    print(M.fetch(n, '(BODY.PEEK[HEADER.FIELDS (DATE FROM TO CC SUBJECT MESSAGE-ID IN-REPLY-TO REFERENCES)])')[1][0][1].decode())
    print(M.fetch(n, '(BODY.PEEK[TEXT])')[1][0][1].decode('utf-8','replace'))
M.logout()
EOF
python3 ~/.local/bin/read-mail-ustc.py --days 3 --replies-only   # 三箱 0 封（开关失效，见 §1.2）
```
读数：`INBOX [10519 10520 10521]` / `Junk []` / `Sent [410 411 412 413]`。

### 2.2 Outlook

```bash
sh scripts/read-mail-outlook.sh --check                 # 6/6 PASS（himalaya + XOAUTH2 len=1420 + 三箱 SELECT）
sh scripts/read-mail-outlook.sh --days 2 --mailbox all  # inbox 最新 11-29 19:11 / junk 11-30 05:45 / sent 11-28 12:03
```

### 2.3 lore 八线程（`t.mbox.gz` 现取，`(?m)^From \S+` 计数）

```bash
python3 /tmp/lore_threads_c.py      # c 轮脚本，THREADS 含 dwc3-v17；PoW 由 lore-query.py 的 solve() 过
# 等价裸命令（需先过 Anubis）：
curl -sS -A 'Mozilla/5.0' -o t.mbox.gz 'https://lore.kernel.org/all/<MID>/t.mbox.gz'
gunzip -c t.mbox.gz | grep -c '^From '
```
读数：`dwc3-v17 83658 B / 5 封 / 末封 30 Nov 01:35:30Z sashiko-bot`；其余七条 = c 轮原值（25/2/4/2/5/4/8）。

### 2.4 v17 归档 12/12 + sashiko 1 封定域复核

```bash
python3 /tmp/lore_check_d.py     # 对 3 列表 × {cover..-4, sashiko-outbox-240210} 逐 MID 取 raw（PoW 后判 raw[:4]==b"From"）
```
读数：`linux-usb: cover..-4 全 OK + sashiko OK` / `linux-devicetree: cover..-4 全 OK + sashiko 404` / `linux-arm-msm: 同上 404`。

### 2.5 TNOC 线程（新信溯源）

```bash
python3 /tmp/lore_tnoc_d.py      # t.mbox.gz(MID 20261127113158.932414-1-…)，6 封逐封 Date/From/Subject
```

### 2.6 GitLab（GNOME 七件 + 群聚合）

```bash
for p in "16747/merge_requests/2013" "16763/issues/125" "16763/merge_requests/829" \
         "16747/merge_requests/2005" "19269/issues/127" "19269/merge_requests/344" "22559/merge_requests/131"; do
  glab api --hostname gitlab.gnome.org "projects/$p" | jq -r '[.references.full,.state,.updated_at,.user_notes_count]|@tsv'; done
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013/notes?sort=desc&per_page=10'
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/issues?state=all&updated_after=2026-11-30T01:36:00Z'
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/merge_requests?state=all&updated_after=2026-11-30T01:36:00Z'
```

### 2.7 GitHub / salsa / fd.o / wayland-devel

```bash
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'
gh api 'repos/denialwm/droidloom/issues/79/comments?per_page=50' --jq '.[]|"\(.id) \(.created_at) \(.user.login)"'
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"\(.number) \(.created_at)"'
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T01:00:00Z' --jq '.[]|"\(.commit.author.date) \(.commit.message[0:70])"'
gh api 'repos/denialwm/droidloom/tags?per_page=5' --jq '.[].name'
gh api 'repos/denialwm/droidloom/releases?per_page=5' --jq '.[]|"\(.tag_name) \(.published_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8]) rc=\(.review_comments)"'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/issues?state=all&updated_after=2026-11-30T00:00:00Z'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/merge_requests?state=all&updated_after=2026-11-30T00:00:00Z'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
glab api --hostname gitlab.com 'groups/mobian1/issues?state=all&updated_after=2026-11-29T00:00:00Z'
curl -sS --noproxy '*' -A 'Mozilla/5.0' \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/' \
  | grep -oE '[0-9]+ (comments|participants)' | sort -u      # ⇒ 0 comments / 1 participants
```

### 2.8 patchwork 两面

```bash
curl -sS -A 'Mozilla/5.0' -o /tmp/pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'
grep -c anubis /tmp/pwk.out      # 7 ⇒ 挑战页（kernel.org 面仍不可用）
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/?project=1&submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=5'
```

---

## §3 欠动作 / 需裁决

| # | 事项 | 类型 | 建议动作 | 依据 |
|---|---|---|---|---|
| **A** | **sashiko 对 v17 报「no issues」**（01:35:30Z） | 观察项 | **不做任何对外动作**：bot 结论不可当审核背书，也不宜在 vN 覆盖信里引用；继续等 Thinh/Greg。若要留痕，可写进 `TASKS/dim/D10.md` 指针（我未改） | §1.6 |
| **B** | **Jie Gan 接受 TNOC 撤稿**（01:39:14Z，「welcome to fix the issue」） | 观察项（已闭环） | **不欠回信**：属致谢类确认，回信只会制造噪声；我们仍需的只有「TNOC bind 计数」证据（已在撤稿信里给出）。**TNOC periphid 这条线可判「已收口（让位给 series 1214623）」** | §1.6 |
| **C** | **droidloom `#79`**：维护者 44 min 未回 | 观察项 | **不催**（上游 00:53Z 仍在推 `Package release 56`，活跃但未答）；如需加速可选「等 24 h 后再 ping」 | §1.3 |
| **D** | **无任何「必须回复」的人来信** | 结论 | 本轮**不需要任何草稿**；若后续出现评审，仍按三件必备（AI 披露 / 每条论断附可复现证据 / 逐条回应），**投递须用户按批放行** | §1 全表 |
| **E** | **patchwork kernel.org 仍 Anubis**（7042 B 挑战页） | 阻塞（工具面） | c 轮已提：`lore-query.py` 的 `solve()` 可复用做 PoW 客户端；**新增/改脚本属写操作，请裁**（缺它则 dwc3/TNOC/elden/battmgr/pstore/fastrpc 的 `state/delegate/checks` 全盲） | §2.8 |
| **F** | **salsa / fd.o 的 notes 正文仍 401** | 阻塞（需用户） | `#61`、`#343` 的「无回」靠 `user_notes_count=0` 支撑，不影响判定；要正文需用户自建 PAT 并 `glab auth login --hostname …`（**我不代建、不代填**） | §1.5 |
| **G** | **本文件落盘会触发两道门禁**：`reports/README.md` 索引未含本文件（§31）、`reports/` 无角度层指针（§33） | 需父代理处理（我**未**改共享 README / `TASKS/`） | `python3 scripts/reports-index.py`；在 `TASKS/dim/D10.md` 追加：<br>`- comm-track-20261130-d.md — D10 通信跟踪 d 轮（只读）：v17 sashiko 无 issue / TNOC 撤稿获 Jie Gan 接受 / droidloom #79 待答。` | `scripts/doctor/31-reports-index.sh`、`33-reports-orphan.sh` |
| **H** | salsa `#61` 等 `tiol` 已 ≈12.8 h | 观察项（沿袭 c 轮裁决项） | 继续静默则处置（自答 / 转 MR / 搁置）仍需用户裁决，**本轮不变** | §1.5 |
| **I** | `navigation-intent` 旧 MID 仍在 moderator 队列 | 观察项 | **不催、不重发** | §1.5 |

---

## §4 残余风险

1. **窗口仅 ≈13 min**（且派工单给的起点 01:50Z 比实际读点还晚 ⇒ 已按 c 轮读点 01:36Z 起算，见文首「窗口口径校正」）。所有「0」都是分钟级结论，**不可外推全天**。
2. **`read-mail-ustc.py --replies-only` 事实性失效**（`OUR_IDS` 硬编码 2026-10）；本轮「有无回复」以 lore `t.mbox.gz`、逐封 `In-Reply-To`、patchwork/GitHub/GitLab API 为判据。
3. **patchwork 覆盖不对称**：linuxtv（media）通、kernel.org（soc/qcom）挡 ⇒ 若某 soc 系列被标 `changes-requested`，本轮我看不到。
4. **sashiko 「no issues」的语义边界**：它是自动评审，**不是** Reviewed-by，不能作为「v17 已过审」的依据；且其覆盖只到 `linux-usb`。
5. **TNOC 撤稿的 patchwork 侧残留**：kernel.org 面不可读 ⇒ 无法确认我方 `[PATCH 0/2] …TNOC periphid` 在 patchwork 里是否已被标 `superseded`/`withdrawn`（写操作，本轮未做）。
6. **`gmobile !131` 的 title 改写归属**：派工单已认领为父代理所为，故本轮不报异常；但 notes 仍停在 **2**（guidog 的「AI 生成？」+ 我方 11-28 答复），**该问句仍在等对方**，不是等我们。
7. **门禁副作用**：本文件落盘后 `check-doctor.sh` §31/§33 会在父代理补索引/指针前判红——**预期内**，非仓库损坏。
8. **工作树并发写入（非本会话）**：开工时 `tools/voice-stt/voice-stt.sh` 已为 `M`；读数末尾（01:50:27Z / 01:50:43Z）又出现未跟踪项 `packaging/elden-userland/extra/usr/local/bin/elden-voice-input` 与 `.../usr/share/applications/elden-voice-input.desktop` ⇒ **另有 lane 在并发写 voice-stt 打包面**。本会话**只**新增 `reports/comm-track-20261130-d.md`，其余均未 touch。

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-d.md`（本文件，唯一写入面）
