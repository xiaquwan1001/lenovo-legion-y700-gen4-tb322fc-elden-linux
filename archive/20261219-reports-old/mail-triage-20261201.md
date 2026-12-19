# 邮件巡检报告 2026-12-01 — 重点找否定类回信
> **2026-12-05 精简第二轮**：本主题前序 18 篇已出仓 → `~/elden-cache/trim2/20261205/reports/`（台账 `versions/trim2-20261205.tsv`；回滚 `scripts/trim2-20261205-rollback.sh`）。

## §0 通道状态与窗口

- **keyring：已解锁 ✓**。`git credential fill`（`smtp.ustc.edu.cn:465` / `xiaqinghuan@mail.ustc.edu.cn`）取到密码；`himalaya account list` = 仅 `outlook`（xuqianhui1001@outlook.com，XOAUTH2 via `ortie token show`，本次实际拉数成功，未重复重试）。
- **USTC 通道**：himalaya **未配置** USTC 账号（`~/.config/himalaya/config.toml` 只有 outlook）；用项目既有只读脚本 `python3 ~/.local/bin/read-mail-ustc.py --days 6`（IMAP `mail.ustc.edu.cn:993`，`BODY.PEEK` 只读，**不标已读/不删/不移**）拉 INBOX / "Junk E-mail" / "Sent Items"；重点信再用一次性脚本 `BODY.PEEK[]` 取正文（脚本存 /tmp/peek2.py、peek3.py，均为 PEEK）。
- **窗口**：SINCE 2026-11-25（脚本窗口 6 天，覆盖任务要求的 3–5 天）；三处计数 INBOX 318 / Junk 71 / Sent 77。
- **outlook（第二邮箱）**：近窗口无任何针对我们补丁的回信（只有 GitLab/Discourse 通知、Google 安全告警）；Junk 亦无关（营销类）。
- **重要换道说明**：USTC 本机无 IMAP 客户端配置是已知形态；本轮读通，非坑。

## §1 表格（相关信件；无关列表流量不逐封列）

| # | 时间 (UTC/本地) | 来自 | Subject | 分类 | 对应我方哪枚 | 关键原文 | 建议 |
|---|---|---|---|---|---|---|---|
| 1 | 12-01 13:52 CET | Luca Weiss (fairphone) | Re: [PATCH 2/3] dt-bindings: leds: qcom,spmi-flash-led | **REJECT** | 0002 spmi-flash-led（MID `<20261201120403.2467722-1-…>`，In-Reply-To 相符） | "All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree." | 见 §2-1 |
| 2 | 12-01 14:02 CET | Konrad Dybcio (Qualcomm) | Re: [PATCH 1/3] dt-bindings: pci: qcom,pcie-sm8550: vdda-supply | **REJECT** | 0001 pcie vdda（MID `<20261201120357.2465896-1-…>`） | "Sorry, this is slop. If you want this to be ultra-correct, you can restrict the requested regulator lists per platform in the driver, but that brings no practical benefit" | 见 §2-2 |
| 3 | 12-01 14:03:45 CST | postmaster@mail.ustc.edu.cn | 系統退信 | **BOUNCE** | aw88461 v3 0/2（cover） | `RCPT TO (wangweidong.a@awinic.com) said 554 RCPT … dosn't exist` | 从 To 里去掉该死地址；其余收件人已收（详见 §2-3） |
| 4 | 12-01 14:03:46 | 同上 | 系統退信 | **BOUNCE** | aw88461 v3 1/2 | 同上 554 | 同上 |
| 5 | 12-01 14:03:47 | 同上 | 系統退信 | **BOUNCE** | aw88461 v3 2/2 | 同上 554 | 同上 |
| 6 | 12-01 06:03 UTC ×3 | alsa-devel-bounces | Your message … awaits moderator approval | **HOLD** | aw88461 **v3** 三封（1/2、2/2 及 cover 同批被扣；判据 "The sender is in the nonmember hold list"） | held until moderator review | 订阅 alsa-devel（Sent Items 已有 `subscribe`+confirm 记录，11-29）或改用 lore 直接投递确认订阅生效后重发 |
| 7 | 12-01 12:38 UTC | sashiko-bot | Re: [PATCH] dt-bindings: usb: snps,dwc3: usb-psy-name | NEUTRAL | 0004 dwc3（MID `<20261201123018.2965784-1-…>`） | "Sashiko has reviewed this patch and found no issues." | 忽略 |
| 8 | 11-30 23:57 UTC | sashiko-bot | Re: [PATCH v2 2/2] ASoC: aw88461 | NEUTRAL（bot 意见一条） | aw88461 v2 2/2 | "[Medium] incomplete TXEN and volume reset in aw88461_down()" | 非 maintainer 意见；v3 已发出未改该函数——记入台账，若出 v4 再评估 |
| 9 | 12-01 ×5 | sashiko-bot | Re: nt36536 v1/v2 各枚 | NEUTRAL | nt36536 0/4–4/4 两版 | 机器审（subject 匹配，正文未逐封读） | 忽略 |
| 10 | Junk 区 | — | 全为营销/通知 | NEUTRAL | 未匹配 | — | 忽略 |

## §2 否定类逐封展开

### 2-1 REJECT：0002 spmi-flash-led（Luca Weiss）— **必须处理**
- 原文（IMAP UID 10590，MID `<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`，In-Reply-To `<20261201120403.2467722-1-xiaqinghuan@mail.ustc.edu.cn>`）：
  > All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree.
- **影响判断（已独立复核）**：取 torvalds/master `drivers/leds/flash/leds-qcom-flash.c`（28117 B，raw.githubusercontent.com），`grep -n "battery\|supply"` **零命中** ⇒ 我们声称驱动消费的三个属性（`power-supplies`、`qcom,battery-current-limit-microamp`、`qcom,battery-voltage-min-microvolt`）在主线驱动里确实不存在。Luca 是对的，patch 前提错误。
- **建议**：**withdraw**（不再推 v2）；该补丁核心引用错误，与「AI 披露 + 每条论断附可复现证据」三件前提直接冲突，须回信认错并说明复核流程会怎么改。这条同时要进 PITFALLS/台账（发送前 claim 核对流程失效）。

### 2-2 REJECT：0001 pcie vdda-supply（Konrad Dybcio）— **必须处理**
- 原文（UID 10591，MID `<b03f2c03-821e-428c-9ea7-8556c62dc9e5@oss.qualcomm.com>`，In-Reply-To `<20261201120357.2465896-1-…>`）：
  > Sorry, this is slop. If you want this to be ultra-correct, you can restrict the requested regulator lists per platform in the driver, but that brings no practical benefit
- **影响判断**：语气否定（"slop"），语义 = 不打算收；给了出口（在驱动里按平台限制 regulator 列表）但明说 "no practical benefit"。属「表态拒绝 + 不要求重做」。
- **建议**：只回一句认收 + 说明将放弃该 binding 补法；不出 v2。与 2-1 同信回或分别短回均可。

### 2-3 BOUNCE ×3：awinic 域收件人死地址 — **必须处理**
- 三封退信（UID 10560/61/62，postmaster@mail.ustc.edu.cn，14:03:45–47，恰为 aw88461 v3 三封发送后 35–40 s）：收件人 `wangweidong.a@awinic.com`，`Host awinic.com(106.11.232.132) RCPT TO said 554 RCPT … dosn't exist`。
- **影响判断**：仅 To 里这一位失败；列表地址（alsa-devel 等）已被 SMTP 接受（250），且 lore 复核线未受影响。非系列投递失败。
- **建议**：后续任何 aw88461/awinic 相关邮件**删除该 To**（或先换有效联系人）；补一条 `mail-rcpt-check`/发信脚本黑名单。

### 2-4 HOLD：aw88461 v3 被 alsa-devel 扣审 — **建议处理**
- 原文（UID 10558 等，×3，06:03 UTC）："The message is being held because: The sender is in the nonmember hold list."
- **影响判断**：v3 三封全被 hold；说明 11-29 的 `subscribe`+confirm **尚未生效**（或该地址仍列 hold）。v2 的两封当时似已通过（列表里见过 v2 的回复流），故只影响 v3 传播。
- **建议**：查订阅确认状态；若已确认仍被 hold，等 moderation 结果即可，不必重发。

### 2-5 sashiko bot（NEUTRAL，含一条 [Medium]）
- 10588（0004）："Sashiko has reviewed this patch and found no issues." —— 忽略。
- 10552（aw88461 v2 2/2）："Should aw88461_down() also clear AW88461_TXEN … and restore AW88461_VOLUME to 1023 …?" —— bot 技术质疑，非 maintainer；未阻塞，但若 aw88461 出 v4 需正面回应（逐条回应规则适用）。

## §3 必须回/必须处理 vs 可忽略

**必须回/必须处理**
1. 0002 spmi-flash-led：回信承认 claim 错误、说明补丁放弃（建议同轮做独立 claim 核对流程整改）。
2. 0001 pcie vdda：短回认收，不再推。
3. awinic 死地址：从收件人清单移除并进脚本黑名单。
4. alsa-devel 订阅状态：核实 confirm 是否生效，避免 v4 再进 hold。
5. （台账）Luca/Konrad 两封 REJECT 与三封 BOUNCE 落 `out/mail-20261202/SENT.md` 附件记录。

**可以忽略**
- sashiko-bot 全部（7 封，其中 0004 为无问题结论）。
- Junk 区全部、outlook 的 GitLab/Discourse 通知、Google 安全告警。
- libcamera/alsa 列表流量（非我方补丁）。

## §4 通道坑与残留

- himalaya 无 USTC 账号配置 ⇒ USTC 侧只能走 `read-mail-ustc.py`（本轮正常）；若未来 keyring 锁，IMAP 与 `git send-email` 同时失效，勿重试。
- 三封退信正文为 big5/GBK HTML，解码有 mojibake，但 554 判据原文为 ASCII 可读，证据有效。
- sashiko-bot nt36536 五封未逐封读正文（bot 模式高度一致，风险低）；alsa-devel hold 的第三封对应关系按时间同批推断（cover 未被点名但同 554 失败的是 awinic 收件人、hold 是列表侧，两条线互不冲突）。
- 未跑 `git status` 之外的写操作；`git status --porcelain` = 仅本报告（archive/20261219-reports-old/mail-triage-20261201.md）。

## 分类计数
REJECT 2 · REWORK 0 · BOUNCE 3 · HOLD 3 · NEUTRAL 8（sashiko 7 + Junk 汇总 1 条目）· REPLY-NEEDED 0（人类来信中 Luca/Konrad 未直接提问，但礼貌上应回应，归入 REJECT 处理）。
