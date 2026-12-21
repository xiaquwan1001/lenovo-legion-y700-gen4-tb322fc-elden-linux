# WCN7861 BT binding × Krzysztof Kozlowski —— 往来全账 / 风格偏好 / v5 投前裁定

> 第七十轮 lane e（2026-12-09）。**零外发**：没有 `git send-email`、没有 `--send`、没有改订阅；
> 只读 IMAP（`EXAMINE` + `BODY.PEEK`，不置 `\Seen`）+ lore + patchwork API。
> 本文件是唯一写盘产物（另有 `out/wcn7861-krzysztof-r70/**` 的证据副本）。

---

## 0. 三条结论（先看这个）

1. **这封信属于 v4，但不是 12-07 收到的。** 他本人的 `Date:` = **2026-12-09T08:04:03Z**，
   MID `<20261209-manipulative-cinnamon-lizard-0afd8c@quoll>`，`In-Reply-To` = 我方 v4 cover
   `<20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn>`。
   用户贴文里的 `On Mon, Dec 07, 2026 at 01:22:22PM +0800` 是**被引用的我方 v4 邮件**的时间戳，不是他的发信时间。
2. **v5 已经把他 12-05 起的三条意见全部关掉**（build 命令行 / 无关 schema 段 / fallback 论证），
   `msg-style-check` = **GREEN**，`grep` 对 `dt_binding_check|make |checkpatch|build` **零命中**。
   v5 侧唯一未决项**不是他的意见**，而是「单补丁没有 AI 披露」这一政策口径（需用户一句话，见 §6②.6）。
3. **仓内「不另发答 Krzysztof 的回信」裁决还在**（`TASKS/UPSTREAM.md:159`，逐字见 §6①，原文写的是 **v4** 而非 v5），
   但它的前提「v4 的 commit message 即答案」**已被这封信否证** ⇒ 建议改为：**12-10 回一封 ≤6 行事实答复**
   （12-09 的 7 个频率键已被 `reply-loic`/`konrad-style-tuning`/`aw86927` 占满，今天机械上发不出去；
   12-10 现查 7 键全 `clear`），补丁仍按 B17 = **12-15** 投。

---

## 1. 证据面（能不能回查）

| 面 | 读数 | 判 |
|---|---|---|
| IMAP INBOX（只读） | seq **11855/11856**（Coremail 双份），`Received: Wed, 09 Dec 2026 16:04:12 +0800` = **08:04:12Z** | 已落地本机信箱 |
| lore 归档 | `https://lore.kernel.org/all/20261209-manipulative-cinnamon-lizard-0afd8c@quoll/`，归档时刻 `2026-12-09T08:04:07Z` | **已进 archive**（列表侧有档） |
| patchwork（v4 = `15060414`） | `comments/` 至 `08:46Z` 仍只有 2 条：bluez bot `12-07T16:54:06`、Luiz `12-07T20:27:54` | 他这封**尚未**进 patchwork |
| 本机落盘副本 | `out/wcn7861-krzysztof-r70/lore/krzk-20261209-v4-reply.eml`（69 行，含全头） | 逐字可比 |

原始头（节选，`krzk-20261209-v4-reply.eml:13-35`）：

```
Date: Wed, 9 Dec 2026 09:04:03 +0100
From: Krzysztof Kozlowski <krzk@kernel.org>
To: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Cc: Marcel Holtmann, Luiz Augusto von Dentz, linux-bluetooth@vger.kernel.org,
    Bartosz Golaszewski, Rob Herring, Krzysztof Kozlowski <krzk+dt@>, Conor Dooley,
    Balakrishna Godavarthi, Rocky Liao, devicetree@, linux-arm-msm@, linux-kernel@
Subject: Re: [PATCH v4] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861 fallback
Message-ID: <20261209-manipulative-cinnamon-lizard-0afd8c@quoll>
In-Reply-To: <20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn>
```

---

## 2. 往来全账（按时间；含我方两封，因为它们是这封信的语境）

| # | UTC | 谁 | MID | 原文要点（≤3 行） | v5 是否已消解（指针） |
|---|---|---|---|---|---|
| K-1 | 2026-12-05T14:48:37Z | Krzysztof（v2 `1/2`） | `<cdf8bf24-de60-47d8-ba6c-2d84a4eabe17@kernel.org>` | ①「You cannot use the same compatible… **but then why it cannot use same fallback since driver code is THE SAME?**」<br>②「**Drop this part, irrelevant.**」（指向「failed to match any schema / regulator requirements go unchecked」那段）<br>③「**Drop this part.** Do not put to commit msgs obvious things, like that you built some C code or run completely standard and expected process like checking bindings with dtschema.」（指向 `make dt_binding_check … passes.`） | **3/3 已关**：①→v5 就是同一 fallback（`0001-*.patch:40-47` oneOf pair + `:7-8` 文句、无 hci_qca hunk）；②→v5 正文无该句（v2/v3 在 `0001:9-10`）；③→v5 无该句（v2/v3 在 `0001:16`，v4 回归在 `:12-13`） |
| K-2 | 2026-12-05T14:50:58Z | Krzysztof（v2 `2/2`） | `<aaf06f08-845e-4db1-b73d-cfa853d456c8@kernel.org>` | 「v1 was sent three hours before. I think you just keep ignoring our feedback - **you were told multiple times you send too many versions the same day.**」 | **机制上已关**：`scripts/send-rate.py` 同域/同列表/同系列族 1 次/UTC 日硬门；v4（12-07）→ v5（12-15）间隔 8 天 |
| O-1 | 2026-12-05T14:59:41Z | 我方 | `<10d5f287.84f69.1a246b7c84a.Coremail.xiaqinghuan@mail.ustc.edu.cn>` | 只答频率：「sincerely sorry about the overlook… i'll make it less frequency」（小写、无引用、无技术内容） | 反面样本（§4 S7） |
| O-2 | 2026-12-05T15:15:23Z | 我方 | `<678ca3bd.84fb7.1a246c62a6e.Coremail.xiaqinghuan@mail.ustc.edu.cn>` | 只答频率（「one send per list and per series per UTC day…」）；`In-Reply-To` 仍是 `aaf06f08` ⇒ **K-1 那条线程至今没有我方回复**；`Subject: Re: Re:` | 反面样本（§4 S7） |
| K-3 | **2026-12-09T08:04:03Z** | Krzysztof（v4） | `<20261209-manipulative-cinnamon-lizard-0afd8c@quoll>` | ①「**Same comments as before.**」<br>②「**Why are you adding to commit msg obvious build commands? Can you send code without building it? No, you cannot.**」<br>（引用块 = v4 正文 `0001:7-13` 逐字，见 §5.1） | ②→v5 已无（见 §5.2）；①→指向 K-1 三条，均已在 §2 关闭 |

**该系列其余版本（v1 / v3）他零回复**：`lore-search 'wcn7861'` 与 `'qcom,wcn7850-bt'` 两次现查、
加上 INBOX 近 700 封逐封 `From` 过滤，除上表 3 封外无第 4 封（v3 从未投出，见
`patches/upstream/wcn7861-bt-v3-20261205/README.md:32-38`）。

---

## 3. 风格偏好清单（每条：他的原话 → 我方据以改过的证据）

| # | 偏好 | 原话（出处） | 我方据此改过 |
|---|---|---|---|
| S1 | **commit message 里不写构建/测试命令** | 「Do not put to commit msgs obvious things, like that you built some C code or run completely standard and expected process like checking bindings with dtschema.」（K-1 `/all/cdf8bf24-…/`）＋「Why are you adding to commit msg obvious build commands?」（K-3） | 机器规则 **R3**：`scripts/msg-style-check.py:47-51`（`dt_binding_check|checkpatch|dtbs_check … passes` → WARN），落地 commit `b7f8029254`（2026-12-07T15:01Z）。回放：v4 → `WARN: R3 …:11`；v2 → `WARN: R3 …:15`；**v5 → GREEN** |
| S2 | **只发代码与理由**，不要「我做了哪些流程」的自我叙述 | 「Can you send code without building it? No, you cannot.」（K-3）＋「Drop this part, irrelevant.」（K-1） | v5 正文 **8 行 / 3 段 / 74 列**（`msg-style-check` 读数），只剩「为什么是 fallback（2 行）」+「为什么 firmware-name 要两条（3 行）」 |
| S3 | **无关背景段直接删**（schema 校验/regulator 未检查 ≠ 硬件事实） | 「Drop this part, irrelevant.」（K-1 ②） | v2/v3 的 `0001:9-10` 整段在 v4 起随「不新建 yaml」一起消失；v5 无该句 |
| S4 | **fallback 必须论证到「同驱动」层** | 「why it cannot use same fallback since driver code is THE SAME?」（K-1 ①） | v5 把这条答成「我们确实用同一个 fallback」：`0001-*.patch:40-47`（`oneOf` → `items: [qcom,wcn7861-bt, qcom,wcn7850-bt]`）+ `:7-8`。论证素材（`qca_device_data` 4 字段、`of_match_device()` 顺序匹配、`qcom,wcn6755-bt` 先例）= `archive/2026-12-21-old-reports/wcn7861-reply-draft-r34-20261206.md` §1.2–1.4 |
| S5 | **发版频率**：同日同系列只给一版 | 「v1 was sent three hours before… too many versions the same day.」（K-2）；旁证（**别的系列**）：nt36536-ts 线程 2026-12-02T11:15:26Z「Five versions sent within one day. **Slow down, I drop your patches from DT Patchwork.**」（patchwork patch `15045552` comments；仓内指针 `archive/20261219-reports-old/upstream-status-refresh-20261204.md:30`）——注意：这句**不是**本系列的话，别混引 | `send-rate.py` 硬门；12-09 现查 7 键已满（`reply-loic` 03:23Z 等），12-10 现查 7 键 clear；v5 = 12-15 |
| S6 | **「Same comments as before」= 上一版每条都要关掉，并用代码回答，不用邮件解释** | K-3 第一句 | 本轮把 K-1 三条做成可核关闭表（§2 第三列，全部指到 diff 行/正文行）；v5 正文不含任何「我们会改流程」的承诺句 |
| S7 | **回信形状**：短、引用被答句、逐段交错、`Best regards,` 收尾；不客套不澄清流程 | 他自己的 3 封全是这个形状（引用块 + 1–3 段 + 「Best regards, Krzysztof」）；对照我方 12-05 两封：小写、无引用、`Re: Re:`、只讲流程 | `scripts/msg-style-check.py --reply` 的 R7–R10；本报告 §6① 草案按 R10 写了「交错版」，实测 **6 行自有正文 / GREEN** |
| S8 | （**我方吸收，非他原话**）commit message 不写版本史 | 无直接原话；依据 = K-1「Drop this part」+ K-3「Same comments」+ K-2 频率三条合力 | v3 cover 的 `Changes in v3:` 只留 2 条（`v3/0000-cover-letter.patch:17-21`）；**v4/v5 完全没有 `Changes in vN:`**（`grep -nE 'Changes in v' v5/0001-*.patch` = 0） |

**同一陷阱的现存样本（下一次别再犯）**：K-1 ② 要求删掉的那段，在**从未投出的** v3 cover 里又原样出现了一次——
`v3/0000-cover-letter.patch:11-13`「so board devicetrees validate and the regulator requirements are checked
instead of being skipped as unmatched」。v5 无 cover（单补丁），所以这次没踩；但**若将来加 cover，这段不能再写**。

**必须说清的一条**（防止编造）：**binding 形状（`oneOf`/`items` vs `enum`）在本线程没有他的原话**。
v5 用 `oneOf`+`items` 的依据是树内先例 `qcom,wcn6750-bt.yaml` 对 `qcom,wcn6755-bt` 的写法
（`archive/2026-12-21-old-reports/wcn7861-reply-draft-r34-20261206.md` §1.4 贴了原文），**不是**他的偏好。
反方向还有 sashiko 的 `[Medium]`（`versions/bot-review-handled.tsv:182`）引 `writing-bindings.rst`
「DON'T add fake fallback compatibles」——这条冲突就是未决的 **H19**，别写成「他已经同意 oneOf」。

---

## 4. 裁定：这封信是 **v4** 触发的（三重独立比对）

1. **引文逐字节相同**（脚本比对，`IDENTICAL: True`）：把 v4 补丁正文第 7–13 行取出，与用户贴文的引用块
   （去掉 `> ` 前缀）比较 ⇒ 完全一致；其中 `qca/hmtbtfw%02x.tlv`、`dt_binding_check passes on qcom,wcn7850-bt.yaml`
   这两串**只存在于 v4**（v5 已改写）。
2. **时间戳对齐**：贴文引用头 `On Mon, Dec 07, 2026 at 01:22:22PM +0800` == v4 `0001-*.patch:3`
   `Date: Mon, 7 Dec 2026 13:22:22 +0800` == MID 前缀 `20261207052222`（v4 = `20261207052222.211349-1`）。
3. **他的元数据**：`In-Reply-To: <20261207052222.211349-1-…>`（§1 原始头）⇒ 线程挂在 v4 cover 上。
   v5 甚至到 12-08 才出件，`v5-prep` 的时间戳是 2026-12-07 20:45:55 +0800（12:45:55Z），且**不带**被引用的那句。

⇒ 触发版本 = **v4**（patchwork `15060414`）。因此 `PLAN.md:43` 写「2026-12-07T05:22Z 后 Krzysztof 回信」的方向对，
但要把「回信的 Date」记成 **2026-12-09T08:04:03Z**（否则会误判成「12-07 就回过、已被 v5 答完、可以沉默一周」）。

## 5. v5 是否已完全满足他这两条

### 5.1 「Same comments as before」逐条对账（= §2 K-1 的 ①②③）

| 他 12-05 的三条 | v4（被这封信打的版本） | v5（现待发件） | 判 |
|---|---|---|---|
| ① fallback 论证 | 已改 fallback（`v4:39-46`） | 同（`v5:40-47`），且 commit msg 写明「the driver needs no new match entry」（`v5:8`） | 已关 |
| ② 删「failed to match any schema…」段 | 已随独立 yaml 删除而消失 | 无该句 | 已关 |
| ③ 删 `make dt_binding_check … passes.` | **回归**：`v4:12-13`「dt_binding_check passes on qcom,wcn7850-bt.yaml, and the pairing shows up in the example.」 | **已删**：`v5:7-14` 无该句；`grep -nE 'dt_binding_check\|make \|checkpatch\|build'` ⇒ NONE；`msg-style-check` ⇒ **GREEN**（v4 回放是 `WARN: R3 …:11`） | 已关 |

结论：**他这两条（重复意见 + build 命令）在 v5 上已经闭合**，不需要再改 commit message 的措辞。

### 5.2 还剩什么（都不是他的意见；逐字给改法）

**残留 A（政策口径，需用户一句话）：v4/v5 单补丁没有任何 AI 披露。**
v1–v3 的 cover 都带（`wcn7861-bt-20261205/0000-cover-letter.patch:30-32`、`v3-20261205/0000-cover-letter.patch:33-37`），
v4/v5 单补丁**没有**（`grep -nE 'AI|LLM|Assisted' v5/0001-*.patch` = 0；`v5/README.md`/`GATES.md` 也未记「故意去掉」）。

v5 commit message 原文（`0001-*.patch:12-19`）：

```
Also require two entries there: the driver reads firmware-name as an array
of two strings and falls back to the WCN7850 rampatch when only one is
given. File names are bare because the driver prepends "qca/" to each one.

Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
---
 .../net/bluetooth/qcom,wcn7850-bt.yaml        | 26 ++++++++++++++++---
 1 file changed, 22 insertions(+), 4 deletions(-)
```

建议替换（**只动 `---` 之后**，commit message 一字不改 —— 正合他「message 要干净」的要求；
沿用 v1–v3 的位置惯例，并删掉旧句里「ran the checks quoted in the commit messages」，因为检查句已按他要求删了）：

```
---
 .../net/bluetooth/qcom,wcn7850-bt.yaml        | 26 ++++++++++++++++---
 1 file changed, 22 insertions(+), 4 deletions(-)

*** AI-assistance disclosure ***
This patch was prepared with the help of an LLM coding assistant.  The
author reviewed every line and checked every claim against the tree; the
design decisions and any errors are the author's.
```

风险：`---` 之后的文字由 `git mailinfo` 当 comment 丢弃，`SEND.sh` 的门 3 已断言 `mailinfo OK`，
但改后必须重算 `BASELINE.tsv:7` 的 sha 与 `send-approval` 指纹（§6②.4）。

**残留 B（可选，一行）：** `v5:14`「File names are bare because the driver prepends "qca/" to each one.」
可压成 `File names are bare: the driver prepends "qca/" to each one.`（省 3 词）。不是他的意见，别为它改。

**风险 C（无原话，标 `[未核实]`）：** 他这句「Same comments」可能还含「binding 提交里不要讲 driver 行为」
这层（v5 仍有两处：`:9-10`、`:12-14`）。他没有列举 ⇒ 不能当成已确认意见去改；列入 §6③ 的应对口径即可。

---

## 6. 下一步

### ① 现在要不要回信？——仓内裁决原文 + 我的建议

**裁决还在，逐字（`TASKS/UPSTREAM.md:159`，2026-12-09T16:4x CST 现查）：**

> 配套口径：**不另发答 Krzysztof 的回信**（v4 的 commit message 即答案，且同日四键已满 ⇒ 再发即「same day
> multi-version」形态）。

同口径另见 `patches/upstream/wcn7861-bt-v4-20261206/SENT.md:33`。**注意两件事**：
- 原文写的是 **v4**，不是派单/PLAN 转述的「v5 的 commit message 即答案」；
- 该裁决作于 12-07，**前提已被这封 12-09 的信否证**（他明确说 v4 的 message 里还有 build 命令）。

**建议（只给建议 + 草案，不投递）：12-10 回一封 ≤6 行事实答复。** 理由与硬读数：
- 他问的是**直问句**（"Why are you adding…?"），且 12-05 已经说过一次「you just keep ignoring our feedback」；
  v5 要到 **12-15** 才发，中间 6 天沉默 = 第二次「ignoring」的风险。
- **12-09 今天发不出去**（机械事实，非判断）：`send-rate.py --check --date 2026-12-09 …` ⇒
  `❌ 拒发：7 个频率键在 2026-12-09 已用满（devicetree@, gmail.com, holtmann.org, kernel.org,
  linux-arm-msm@, linux-bluetooth@, linux-kernel@）`（占用者 = `reply-loic` 03:23:58Z、
  `konrad-style-tuning` 06:04:38Z、`aw86927` 06:07:26Z）。
- **12-10 七个键全 `clear`**（§9 命令），一封回信不与 12-15 的 v5 抢键。
- 回信走**同一线程**：`In-Reply-To: <20261209-manipulative-cinnamon-lizard-0afd8c@quoll>`，
  Cc 照他的 12 个地址（lore 的 mailto 链接已把清单列全）。

草案（交错版，`out/wcn7861-krzysztof-r70/reply-draft-20261210.interleaved.body.txt`，`msg-style-check --reply` = **GREEN 6 行**）：

```text
> Same comments as before. Why are you adding to commit msg obvious build
> commands?

The dt_binding_check sentence is gone; the "failed to match any schema"
paragraph went with the separate binding.  What is left says why the pair
is a fallback and why firmware-name needs two entries.

> why it cannot use same fallback since driver code is THE SAME?

Answered by the patch: qcom,wcn7861-bt matches through qcom,wcn7850-bt,
no new driver match entry.

Next post 2026-12-15, no other change.
```

（正文后按 §5.2 残留 A 的披露段收尾；**不写**道歉、不写「以后会改流程」——`reports/mail-style-audit-20261208.md:363` 模式⑤。）

**若不回**（用户可裁）：条件 = 12-15 投出 v5 后 **48 h 内**必须跟进一次，否则同一句
「ignoring our feedback」会有第三份记录（前两份 = K-2 与 12-05 的 `archive/2026-12-21-old-reports/comm-lane-r34-20261206.md:78`）。

### ② 12-15（B17）实发前必改项（文件 + 行）

| # | 项 | 位置 | 判据 |
|---|---|---|---|
| 1 | 当日重跑 preflight，产出 `PREFLIGHT_OK` 收据 | `v5/SEND.sh:4`（门 0 要求 receipt **< 24 h**）；现收据 `…20261208T050808Z` 且 `VERDICT: FAIL`（G8 当日性，`v5/GATES.md:67-75`） | 12-15 现查 9 键 clear（§9）；重跑后 `grep '^PREFLIGHT_OK wcn7861-bt-v5-20261208'` 有行 |
| 2 | 频率/收件人表对齐 | `out/mail-20261209/CALENDAR.tsv:19` 的 Cc **缺 `brgl@kernel.org` 与 `Rocky Liao`**（`v5/SEND.sh:31-33` 与实际 13 RCPT 都有） | 以 `SEND.sh` 为准；否则用日历行重算频门会漏算 `bgdev.pl`。**该文件不在本 lane 写面，交 L0** |
| 3 | 任何正文改动 → 重算 sha + 指纹 | `v5/BASELINE.tsv:7`（记 `cd8f43f1…890d`）、`send-approval` 内容指纹 | 改后 `sha256sum` 与 BASELINE 一致 + `gate.sh`/`msg-style`/`send-preflight` 三绿 |
| 4 | H19 未裁（设计层） | `versions/bot-review-handled.tsv:182`（`76d382fd`）；改回点 `v5/README.md:26-31`（oneOf→enum、复活 `hci_qca` 表项、`EXPECT=1`→2 枚+cover） | 裁前不发（README:5 已写死） |
| 5 | 披露口径（残留 A） | `v5/0001-*.patch:19` 之后插 4 行（§5.2 逐字） | 若采纳，须走 #3 的重算 |
| 6 | 投出后补账 | 照 `v4/SENT.md:24-30` 的 lore/patchwork 双面表写 `v5/SENT.md` | lore 200 + patchwork 新 id |

### ③ 若他 12-15 之后**再提**「same comments」的应对口径（5 行）

1. 先把他点名的那句原封引用回来，答在引用下面；**不解释流程、不道歉、不写「以后会」**。
2. 每条给一个**可点开的关闭坐标**（commit message 行 / diff 行 / 已投 MID），给不出就承认没关。
3. 若某条我们不打算改，一句话说取舍与**谁受损**（例如「保留 driver 行为一句，因为不说清 `minItems: 2` 的理由就得让 reviewer 自己反推」）。
4. 一封只答一次：**同一版不因措辞再 respin**（除他明确要求），补丁改动只随实质 review 走。
5. ≤12 行自有正文、无问候开场、`In-Reply-To` 指他那封、Cc 与他的收件面一致（否则列表侧算未答）。

---

## 7. 本轮纠正的仓内事实错误（都会影响下一版判断，请 L0 决定是否落 SSOT）

| # | 旧结论 | 实测 | 证据 |
|---|---|---|---|
| 1 | `scripts/read-mail-ustc.py`（派单写的收信入口） | **不存在**；等价入口 = `scripts/mailctl.py`（`inbox/show/lore/lore-search`） | `ls scripts/` |
| 2 | 「12-05 两封回信 `To:` 只给 Krzysztof、**无 Cc 列表 ⇒ 列表侧无档**」 | **错**。实际头有全 Cc（Marcel/Luiz/4 列表/…），且两封**都在 lore**：`/all/10d5f287…/`、`/all/678ca3bd…/` | `archive/2026-12-21-old-reports/comm-lane-r34-20261206.md:78`、`archive/2026-12-21-old-reports/wcn7861-reply-draft-r34-20261206.md:239` vs `out/wcn7861-krzysztof-r70/lore/ours-20261205-reply-*.eml` + lore 现查 |
| 3 | 「不另发答 Krzysztof 的回信（**v5** 的 commit message 即答案）」 | 原文是 **v4**；且该裁决的前提已被 12-09 的信否证 | `TASKS/UPSTREAM.md:159`、`v4/SENT.md:33` |
| 4 | 派单要求读 `TASKS/dim/D2.md` 的 WCN7861 段 | D2 **没有** WCN7861 条目（`grep -in wcn7861 TASKS/dim/D2.md` = 0 命中）；WCN7861 的开放项目前只在 `TASKS/UPSTREAM.md` 与 `versions/bot-review-handled.tsv` | 现查 |

另记一条**真实缺陷**（不是错误结论，是漏项）：我方 12-05 两封回信**都** `In-Reply-To: aaf06f08`（频率那封），
所以 K-1 的技术问题在它自己的线程里**至今零回复**；且 `Subject: Re: Re:`。

---

## 8. 未核实 / 残余风险

1. `[未核实]` **他「Same comments」到底还剩几条**：他只列举了 build 命令一条；其余按 K-1 反推。
   风险 = v5 若仍触到他没写出来的那层（binding 里讲 driver 行为），12-15 后会第三次被点名（§5.2 风险 C）。
2. `[未核实]` **v5 的 `firmware-name` 语义没有真机读数**（本 lane 只做文档/diff 层）：`minItems: 2`
   的驱动依据来自 `versions/bot-review-handled.tsv:183`（`hci_qca.c:2779` → `btqca.c:823-841`），未在 WCN7861 上验证。
3. patchwork 侧他 12-09 这封**尚未入库**（`15060414/comments/` 仍 2 条，08:46Z）⇒ 12-10 回信后
   别指望 patchwork 上能看到往来；核对一律以 lore 为准。
4. 他的 MID 域是 `@quoll`（无 TLD），`lore-fetch-raw.py` 对该 MID 的 `/raw` 仍 404，
   **但 lore 页面已 200 且 `lore-search` 命中** ⇒ 归档成立；raw 拿不到属该域的限制，不是未归档。
5. 12-15 的「唯一可行日」来自 `out/mail-20261209/CALENDAR.tsv:17-19`（12-09..17 每天被 `linux-kernel@` 占）；
   若 12-15 前日历再改期，本报告 §6② 的第 1、2 项要跟着重算。

---

## 9. 复现命令（全部只读）

```bash
# 1) 他这封信的原文（本机只读副本 + 头）
python3 scripts/mailctl.py show 11855 > /tmp/krzk-1209.eml     # BODY.PEEK，不置 \Seen
sed -n '13,35p' /tmp/krzk-1209.eml

# 2) lore 归档核对（页面 200 + 命中）
python3 scripts/mailctl.py lore-search 'cinnamon-lizard'
python3 scripts/mailctl.py lore all '20261209-manipulative-cinnamon-lizard-0afd8c@quoll'

# 3) 引文归属（v4 正文 == 贴文引用块）
python3 - <<'EOF'
p="patches/upstream/wcn7861-bt-v4-20261206/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch"
print("\n".join(open(p).read().split("\n")[6:13]))
EOF

# 4) v5 是否还有 build/test 句
grep -nE 'dt_binding_check|make |checkpatch|build|Changes in v' \
  patches/upstream/wcn7861-bt-v5-20261208/0001-*.patch        # 期望：无输出
python3 scripts/msg-style-check.py patches/upstream/wcn7861-bt-v5-20261208/0001-*.patch   # GREEN
python3 scripts/msg-style-check.py patches/upstream/wcn7861-bt-v4-20261206/0001-*.patch   # WARN: R3 :11
python3 scripts/msg-style-check.py --reply out/wcn7861-krzysztof-r70/reply-draft-20261210.interleaved.body.txt  # GREEN 6 行

# 5) 频率门
python3 scripts/send-rate.py --check --date 2026-12-09 --series reply-krzysztof-same-comments \
  --to "Krzysztof Kozlowski <krzk@kernel.org>" \
  --cc "Marcel Holtmann <marcel@holtmann.org>,Luiz Augusto von Dentz <luiz.dentz@gmail.com>,linux-bluetooth@vger.kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"
#   ⇒ 7 键全 BLOCKED（今天发不出去）
python3 scripts/send-rate.py --check --date 2026-12-10 --series reply-krzysztof-same-comments \
  --to "Krzysztof Kozlowski <krzk@kernel.org>" --cc "…同上…"          # ⇒ 7 键全 clear

# 6) 12-15 九键复核（v5）
python3 scripts/send-rate.py --check --date 2026-12-15 --series wcn7861-bt-v5-20261208 \
  --to "Marcel Holtmann <marcel@holtmann.org>,Luiz Augusto von Dentz <luiz.dentz@gmail.com>,linux-bluetooth@vger.kernel.org" \
  --cc "Bartosz Golaszewski <brgl@kernel.org>,Rob Herring <robh@kernel.org>,Krzysztof Kozlowski <krzk+dt@kernel.org>,Conor Dooley <conor+dt@kernel.org>,Balakrishna Godavarthi <quic_bgodavar@quicinc.com>,Rocky Liao <quic_rjliao@quicinc.com>,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"
#   ⇒ 9 键全 clear
```

---

## 10. 产物清单

| 路径 | 说明 |
|---|---|
| `reports/wcn7861-krzysztof-thread-r70-20261209.md` | 本文件 |
| `out/wcn7861-krzysztof-r70/lore/krzk-20261205-1of2.eml` | K-1 全文（IMAP BODY.PEEK 副本） |
| `out/wcn7861-krzysztof-r70/lore/krzk-20261205-2of2.eml` | K-2 全文 |
| `out/wcn7861-krzysztof-r70/lore/krzk-20261209-v4-reply.eml` | K-3 全文（本轮被处理的那封） |
| `out/wcn7861-krzysztof-r70/lore/ours-20261205-reply-{a,b}.eml` | 我方 12-05 两封（反面样本） |
| `out/wcn7861-krzysztof-r70/lore/1.raw` | bluez CI 对 v4 的 22 项 PASS 回执（证明 v4 的 SubjectPrefix 已 PASS） |
| `out/wcn7861-krzysztof-r70/reply-draft-20261210{,.interleaved}.body.txt` | 12-10 回信草案两版（**未发**，均 `msg-style-check --reply` GREEN） |
| `out/wcn7861-krzysztof-r70/subagent-report.md` | 回执（≤20 行） |
