# 邮件分诊 2026-12-11 — USTC 邮箱窗口 2026-12-10T00:00:00Z → 2026-12-11T01:50Z

> **性质：零外发。** 本轮没有跑 `send-mail-ustc.py … --send`、没有 `send-approval.sh --request`、
> 没有动 `versions/send-log.tsv`；只读 IMAP + 写草稿。改动面仅 `reports/mail-triage-20261211.md`
> 与 `out/mail-r74/reply-*.txt`（另一子代理的 `gates-*` / `approval-summary.md` 未触碰）。

## §0 一句最要紧的

**Marco Giunta 12-10T16:40Z 已经回过一封带技术线索的信，到本轮（12-11T01:50Z）已 9 h 无人处理**；
他给的是 `commit 8b9cb258abf6`（aw88261 complete the start at trigger time）与我们 trigger 里 work item 的
关系 —— 这是「某人已回但没人处理」的那一条。同一线程 12-10T09:57Z 那封的三条意见里，第 1、2 条
（DVDD 非 optional、reset 缺失跳过脉冲）**目前只有补丁没有回信**，第 3 条（AI 用法）由用户 11:30Z
网页邮箱一句话回复过，该封 `mail-style-audit` 判 **RED(M7)**。

## §1 通道与读数

| 项 | 读数 |
|---|---|
| 账号/通道 | USTC `mail.ustc.edu.cn:993`，`imaplib` + `BODY.PEEK`（只读，不置 `\Seen`，不删不移） |
| 三处邮箱 | `INBOX` / `"Junk E-mail"` / `"Sent Items"` |
| 服务端搜索 | `SINCE 10-Dec-2026` ⇒ 702 / 44 / 5 = **751 封**（含 12-09 晚本地时区残差） |
| **窗口内封数** | 按 `Date:` 头规范化到 UTC 后 ≥ `2026-12-10T00:00:00Z` = **575 封** |
| 拉取命令 | `timeout -k 5 120 python3 scripts/mailctl.py inbox --days 2 --mailbox all` → `/tmp/r74-inbox.txt`（1207 行，rc=0） |
| 线程匹配 | 自写只读头扫描（`BODY.PEEK[HEADER.FIELDS (MESSAGE-ID IN-REPLY-TO REFERENCES FROM TO CC SUBJECT DATE LIST-ID)]`，脚本在 `/tmp/r74_scan.py`，**未落仓库**）：命中「`mail.ustc.edu.cn` 出现在 In-Reply-To/References」或「To/Cc 是我们地址」= **18 条**，其中窗口内 13 条 |
| lore 复核 | Marco 16:40 那封在 `lore.kernel.org/all/` 命中（`2026-12-10T16:40:28Z`）；12-09 三封与 12-10 三封回信此前已复核进档（`patches/upstream/aw88461-followup-20261210/SENT.md` §4） |
| 退信面 | **0 封** `postmaster` / `Mail delivery failed` / `Undelivered` |
| 列表 hold 面 | **0 封** `awaits moderator approval` / `nonmember hold` |

### 分类计数（575 封）

| 分类 | 封数 | 说明 |
|---|---|---|
| 待回(reviewer) | **3** | Marco ×2（09:57 / 16:40）＋ Dmitry（12:17） |
| 退信(bounce) | **0** | 死地址 `wangweidong.a@awinic.com` 自 12-10 起未再触发 |
| 我方gitlab通知 | **0** | 窗口内无 GitLab/Salsa 通知（Mobian #61 详见 §2-6，走网页直查） |
| 需人裁 | **1** | Gopikrishna（q6v5_pas，我方 12-04 已撤回） |
| 订阅/无关 | **562** | 订阅列表流量 + bot（sashiko / patchwork-bot / b4 / bluez.test.bot）+ 钓鱼 1 封 |
| 我方自发件 | **9 条记录 = 5 封**（Sent 5 + INBOX 回环 4） | 4 封本仓脚本发（01:14 camera、07:38/39 aw88461 ×3），1 封网页邮箱手发（11:30） |

## §2 需处理项逐封（一行一封）

| UTC | 发件人 | Subject | 分类 | 需回 | 一句话判定 |
|---|---|---|---|---|---|
| 12-10 09:57 | Marco Giunta | Re: [PATCH v3 2/2] ASoC: codecs: aw88461 | 待回(reviewer) | 是（并入 16:40） | 三条意见：DVDD 非 optional、reset 缺失跳过脉冲（两条已出补丁 0011/0012，12-11 被判 defer 到下一系列）、AI 用法质疑（11:30 只答了这条，且判 RED） |
| 12-10 12:17 | Dmitry Baryshkov | Re: [PATCH] qcom: add audioreach tplg … TB322FC | 待回(reviewer) | 是 | 要求改投 `audioreach-topology` 的 PR，linux-firmware 这件等于被退回 |
| 12-10 16:40 | Marco Giunta | Re: Re: [PATCH v3 2/2] ASoC: codecs: aw88461 | 待回(reviewer) | 是 | 给了 aw88261 trigger 拆分的 commit 与 lore 链接，问我们的 trigger work item 是否同病 |
| 12-10 05:30 | Gopikrishna Garmidi | Re: [PATCH] remoteproc: qcom_q6v5_pas: Release DTB firmware | 需人裁 | 建议不回 | 只贴自己更早（10-22）的同 hunk 系列链接；我方 12-04 已撤回 |
| 12-10 11:30 | Qianhui Xu（我方） | Re: Re: [PATCH v3 2/2] ASoC: codecs: aw88461 | 我方 | — | 网页邮箱手发一句话回复，非本仓脚本、无发送日志；已被 Marco 16:40 越过 |
| 12-10 01:14 | Qianhui Xu（我方） | Re: [PATCH 1/1] … describe camera PMIC inputs | 我方 | — | 回 Konrad 12-09 的意见（`In-Reply-To` = `<6da2fa7e-…@oss.qualcomm.com>`）；此后无新意见 |
| 12-10 07:38–07:39 | Qianhui Xu（我方） | Re: [PATCH v3 0/2]、1/2、2/2 | 我方 | — | r73 三封回信（MID 与 `SENT.md` §1 逐字一致），已在 lore 归档 |

## §3 重点线程逐条判

### 3-1 Marco 16:40Z（新，未处理）— **最优先**

> 「Regarding the trigger-scheduled work item: you may want to look at this thread, which Mark just
> applied for aw88261. It deals with hosts that only start the bit clock at trigger time, so it may be
> related to your case … commit 8b9cb258abf6 ("ASoC: codecs: aw88261: complete the start at trigger time")」

已独立读到该线程（`mailctl lore linux-sound <b4-ty MID>` 取回 + v2 patch 讨论原文）。事实链：
aw88261 v2 把 start **在 PLL lock check 处切开** —— PWDN、I2S/PLL 配置、boost 留在 DAPM；lock check、
AMPPD、SYSST 校验、feedback、unmute 移到 trigger 期的 unmute（`.mute_stream` + `.mute_unmute_on_trigger`），
原因是一批 SM8750/AudioReach DPCM 主机在 `PRE_PMU` 时**还没有位时钟**（aw88261 报 `start failure (-1)`）。

`aw88461` 的形状：`.trigger` 只置 `running`（`aw88461.c:479`），`aw88461_start()` 由 work item 在
`aw88461_active()`（= DAPM powered && running，`:274`、`:583`）成立时才跑，所以 `:296` 的 lock 轮询
**也不会早于 trigger**。差别只有一处：我们把 pre-clock 那段也放在 work item 里（好处 = atomic PCM 也能用，
`.trigger` 里没有 I2C）。**回法一行**：说明这个等价关系 + 承认「DAPM 无 trigger 上电」这条路径在本驱动
未做播放回归（只有 probe），会在设备上测，然后给结果或一枚对齐拆分点的增量补丁。

### 3-2 Marco 09:57Z（部分未答）

> 「1. You mentioned using devm_regulator_get_enable_optional() for dvdd. Use devm_regulator_get_enable()
> instead, as aw88261 does. DVDD is always present on this chip」
> 「2. If you make reset-gpios optional in the binding, switch to devm_gpiod_get_optional() for amp->reset …
> Then you can e.g. skip the reset toggle and its sleep delays when the reset GPIO is absent, as aw88399 does.」
> 「3. … you clearly replied to me by copy-pasting your agent's output … Please don't treat me like Sashiko.
> … how you, in your own words, "reviewed every line and checked every claim"」

现状：第 1、2 条已出件为 `0011`（`devm_regulator_get_enable()`）与 `0012`（`aw88461_hw_reset()` 无 RSTN 时早退），
门禁全绿；**2026-12-11 这两枚被 lane c 判 defer**，现落在
`patches/upstream/aw88461-followup-20261210/deferred/`（理由：晚于 H35 授权的 11 枚、整套 cover 需 0/10 → 0/12 重导、
同系列族两版间隔 ≥2 天）⇒ **补丁未发、也没有任何回信说明这两条**；
第 3 条由用户 11:30Z 一句话回复（`understood,i'll keep it brief and concise,and check the draft twice before sending…`），
`mail-style-audit` 判 **RED(M7)**。**回法一行**：在 3-1 的回信里用两行交代 0011/0012 的落点
（`aw88461.c:641` / `aw88461.c:110`），不在信里谈流程。

### 3-3 我方 11:30Z 那封（事实核对，别重复发）

`Message-ID: <730ae763.93068.1a25fb7e213.Coremail.xiaqinghuan@mail.ustc.edu.cn>`、`Date: 2026-12-10 19:30:16 +0800`、
Coremail webmail 生成（非 `send-mail-ustc.py`，`out/mail-r73/…/logs/` 里没有它的发送日志，`versions/send-log.tsv` 无此行）。
⇒ 台账口径应写成「1 封手发，未进台账」，不能让下一轮误以为「三封之后又发了一封脚本件」。

### 3-4 Dmitry Baryshkov 12:17Z（linux-firmware tplg）

> 「Please submit the pull request to the audioreach-topology itself, otherwise this topology file can get
> out-of-sync very easy. Maintainers of that repo will provide an update to the linux-firmware on the next release.」

按字面执行 = **这件 linux-firmware 撤回**、改投 `github.com/linux-msm/audioreach-topology` 的 PR。
该仓布局已核（现查 `gh api`）：根下 per-SoC 目录（`sm8250/`、`nord/`、`qianpu…`）+ `CMakeLists.txt` 的
`TPLGS` 列表；我们的 m4 源在仓内 `scripts/audio-tplg/SM8750-Lenovo-Y700-Gen4.m4`，载荷 sha256
`c6fffdbc…73eb42`（18236 B，与设备件同值）⇒ **PR 内容确定 = 新增 `sm8750/SM8750-Lenovo-Y700-Gen4.m4` + TPLGS 一行**。
`TASKS/UPSTREAM.md` N4 行仍写「等 linux-firmware 维护者」⇒ **台账要改口**（我无权改 TASKS，见 §4）。
**回法一行**：说明 PR 会带 m4 + TPLGS 条目、这件撤回不再重投（草稿已写）。

### 3-5 Gopikrishna Garmidi 05:30Z（q6v5_pas DTB firmware）

> （引我方 12-03 信）「I would prefer to keep the earlier one … If you think your form should win, please say so and I will withdraw ours.」
> 他的回复正文只有：`https://lore.kernel.org/lkml/20261022-b4-qcom_pas_dtb_fw_release-v1-1-d92d84a05544@oss.qualcomm.com/` + `Thanks,`

他给的是 10-22 的 b4 系列（**比我们的 10-27 早 5 天**）。我方 12-04T06:30Z 已按「不值得同 hunk 开第二个系列」
撤回（MID `<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>`，Cc 含他本人），他这封大概率是**与撤回信交叉**。
**回法一行**：不回（回了是纯噪声）；若 L0 判断要给闭口，用一句：
`Ours is withdrawn (<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>), your series stands.`

### 3-6 Mobian issue #61

窗口内 **0 封**相关邮件；现查 salsa 页面（`web_fetch`）读数 = `1 Participant`、activity 里只有我方 note
⇒ **维护者仍无回复**（末条我方 note 12-07T12:52Z）。追评草稿在 `out/mobian-r73/issue-61-followup-draft.md`，**未发**；
这属非邮件通道，按「需人裁」上报（§4）。

### 3-7 Krzysztof / Konrad 线程

窗口内对**我方**的发言 **0 封**。旧线程现状（不入待办，供对照）：
Konrad 12-09 对 `sm8750-lenovo-elden: describe camera PMIC inputs` 的意见已由我方 12-10T01:14Z 回掉
（`In-Reply-To: <6da2fa7e-0952-4908-8445-33e0b6720417@oss.qualcomm.com>`），此后静默；
Krzysztof 最近两次对我方的意见是 12-05 `wcn7861-bt` v2 binding、12-09 `wcn7850-bt: add WCN7861 fallback`
（v4/v5 线，见 `patches/upstream/wcn7861-bt-v5-20261208/`），窗口内无新增。

### 3-8 aw88461 系列是否有人提前发话

窗口内只有 Marco 两封；Mark Brown 12-04 已把 v3 收进 `broonie/sound for-7.5`
（`Applied to … for-7.5`，`Message-Id: <179640777102.164407.13557782868356909997.b4-ty@b4>`），
与 Marco「treat my comments as incremental patches on top, rather than as a v4」的口径一致 ⇒ 12 枚增量系列方向没错。

### 3-9 退信 / 死地址 / hold

窗口内 0 封退信、0 封 hold。`wangweidong.a@awinic.com`（黑名单 `upstream-554-doesnt-exist`）自 12-10
三封回信删掉后未再触发（对照 12-01 的 9 封退信）⇒ **PITFALLS #808 的修法有效**；12-10 的 19:30 手发件
也只回了正文没带收件面问题。

## §4 回信草稿（`out/mail-r74/`）

| 草稿 | 收件人 | 自有正文 | 门读数（逐门） | 处置 |
|---|---|---|---|---|
| `reply-marco-trigger.txt` | Marco（To）＋ 11 个原 Cc | 17 行 | `mail-style-audit --thread …/12493.eml` → **GREEN rc=0**（锚点强 8、附和 0、感谢 0、过程表态 0）；`msg-style-check.py --reply` → **WARN rc=2**（仅 R7 17>12，硬停 22）；`send-mail-ustc.py` dry-run → 12 RCPT、纯 ASCII、`In-Reply-To`/`References` 四级链齐 | L0 可直接发（§5-1） |
| `reply-dmitry-tplg.txt` | Dmitry（To）＋ linux-firmware / Srinivas / arm-msm | 6 行 | `mail-style-audit` → **GREEN rc=0**（强锚点 3：路径 + 字节数 + sha256）；`msg-style-check --reply` → **GREEN rc=0**；dry-run 纯 ASCII | L0 可直接发（§5-1） |

两封都：开头无问候、逐条引用对答、末尾一句 AI 披露（写「查了什么」，不写「都查过了」）、零流程承诺。
`reply-marco-trigger.txt` 的 R7 WARN 是**长度**而非文风（两处技术对答 + 披露句压到 12 行会丢锚点），按技能 §7
「warn 逐条人工裁决」保留，仍低于 p90=22 硬停。

## §5 建议动作

### 5-1 L0 可直接发（回信类 = 非新补丁，`.pi/AGENT-OPS.md` §7「默认允许、发完报备」）

1. **`reply-marco-trigger.txt`**（回 16:40 那封）—— 时间敏感项，越早越好；发完把 MID/日志/`lore` 复核写进
   `out/mail-r74/SENT.md`（或 `patches/upstream/aw88461-followup-20261210/SENT.md` 增节）。
2. **`reply-dmitry-tplg.txt`**（回 12:17 那封）—— 撤回声明 + 改投声明，短、无争议。
3. 频率面：两封都是回复，按 §7 ③「答复不受 ①② 限，只按地址 ≤3 封/天」；12-10 已向
   `marco_giunta@outlook.it` 发 3 封（手发那封未进台账）⇒ 今日额度按「已用 1」计也要留意，**单封发、不串发**。

### 5-2 必须进 `TASKS/HUMAN.md`（人裁）

| # | 事 | 为什么不是 L0 能定 |
|---|---|---|
| H-a | **audioreach-topology PR**（新增 `sm8750/*.m4` + TPLGS） | 新上游仓、不在 §7 的 ATL 常设授权内；且要用 GitHub 身份 `xiaquwan1001` 对外发 MR |
| H-b | **aw88461 增量系列何时发**（含 12-11 被 defer 的 0011/0012，凑齐后整套重导） | 属「内核补丁」，须 `send-approval.sh --request` + 用户批；且要看 linux-sound 7 天 ≤2 的节奏余量与同族 ≥2 天间隔 |
| H-c | **binding 是否把 `dvdd-supply` 加进 aw88461 的 `required:`** | schema API 变更（`README.md` §6 遗留，未决） |
| H-d | **Mobian issue #61 追评**（非邮件通道，草稿已备） | 二次追问牵动「是否开 MR / 以哪条 LTS 为基」，属路线决定 |
| H-e | **19:30 手发件是否补进 `versions/send-log.tsv`** | 台账口径问题；我无权改 `versions/` |

### 5-3 明确不做

- Gopikrishna 不回（我方撤回已发；回了是列表噪声）。
- 不重发任何 aw88461 回信（19:30 那封虽判 RED，但**再发一封「更正」等于第二次刷屏**；正确做法是 3-1 那封
  用内容把话题推进，而不是解释上一封）。

## §6 复现

```sh
# 1) 窗口内清单（服务端 SINCE + 本地按 Date 头过滤到 UTC）
timeout -k 5 120 python3 scripts/mailctl.py inbox --days 2 --mailbox all > /tmp/r74-inbox.txt   # rc=0，1207 行
# 2) 头部扫描（只读 PEEK，脚本 /tmp/r74_scan.py 未落仓库）→ /tmp/r74_hdrs.jsonl（751 条）
# 3) 线程匹配（In-Reply-To/References 含 mail.ustc.edu.cn，或 To/Cc 是我们）→ 18 条
# 4) 逐封正文（只读）
timeout -k 5 120 python3 scripts/mailctl.py show 12323            # Marco 09:57
timeout -k 5 120 python3 scripts/mailctl.py fetch 12493 -o /tmp/r74eml/12493.eml   # Marco 16:40
# 5) 风格门
timeout -k 5 120 python3 scripts/mail-style-audit.py --thread /tmp/r74eml/12493.eml \
        out/mail-r74/reply-marco-trigger.txt                       # GREEN rc=0
timeout -k 5 120 python3 scripts/mail-style-audit.py --thread /tmp/r74eml/uid-1723414341.eml \
        out/mail-r74/reply-dmitry-tplg.txt                         # GREEN rc=0
timeout -k 5 120 python3 scripts/msg-style-check.py --reply out/mail-r74/reply-marco-trigger.txt   # WARN rc=2（仅 R7）
timeout -k 5 120 python3 ~/.local/bin/send-mail-ustc.py out/mail-r74/reply-marco-trigger.txt       # dry-run（未加 --send）
# 6) aw88261 那条线索
timeout -k 5 180 python3 scripts/mailctl.py lore linux-sound 179685900079.65207.10591789349078820177.b4-ty@b4 -o /tmp/r74lore
timeout -k 5 180 python3 scripts/mailctl.py lore linux-sound 20261014163842.13124-1-tvlad744@gmail.com \
        20261017100217.1451-1-tvlad744@gmail.com -o /tmp/r74lore2
```

## §7 残留风险（诚实记录）

1. **562 封「订阅/无关」是机器归类**（判据 = `List-Id` 存在 / bot 发件人 / 无我们地址），**未逐封读正文**。
   漏判子类 = 「To 是列表、Cc 也没有我们，但正文点名我校某个补丁」的评审；本轮三重匹配（IRT/References/To/Cc）
   未命中，但严格证否做不到。
2. **`Sent Items` 只覆盖 5 封**：若用户还在别的客户端（如手机）发过信，本窗口不会显示 ⇒ 「我方发了几封」的
   计数只能保证「≥5」，不保证「=5」。
3. **收件面事实沿用旧结论**：`wangweidong.a@awinic.com` 仍应从任何 aw88461/awinic 收件人清单里删（本轮 0 退信
   只证明 12-10 那三封删对了，不证明别处已修）。
4. **`out/mail-r74/approval-summary.md` 与 `gates-20261211T014445Z.txt` 是另一子代理的产物**，本轮未读其结论，
   若与本报告的「12 枚系列未发」冲突，以它的门读数为准（那是发送面，不是收信面）。

---

## 附录 A — 窗口内全部 575 封逐封表

> 列：UTC 时间 | 发件人 | Subject（截断 74 字符）| 分类 | 需不需要我回 | 一句话判定 | 箱（I=INBOX / J=Junk / S=Sent）。
> 排序按 `Date:` 规范化后的 UTC 时间。分类口径见 §1；562 行「订阅/无关」的判据写在判定列里。

| UTC | 发件人 | Subject | 分类 | 需回 | 一句话判定 | 箱 |
|---|---|---|---|---|---|---|
| 12-10T00:04 | Linus Torvalds <torvalds@linux-foundation.org> | Re: [PATCH] readdir: use a kernel buffer for getdents64 callbacks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T00:41 | Radek Podgorny <radek@podgorny.cz> | Re: [PATCH v5 0/4] Bluetooth: find an RPA peer's connection parameters by  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T00:52 | Radek Podgorny <radek@podgorny.cz> | [PATCH v6] Bluetooth: find an RPA peer's connection parameters by its iden | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T00:59 | Andrii Nakryiko <andrii.nakryiko@gmail.com> | Re: [PATCH bpf-next v4 00/10] kallsyms: Add KALLSYMS_QUERY_BY_NAME and KAL | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T01:14 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: describe camera PMI | 我方 | — | 我方实发件（本仓脚本发出的 4 封之外，01:14 与 11:30 两封为手发） | S |
| 12-10T01:36 | Shaya Klechevsky <shaya.klechevsky@gmail.com> | LE HID device cannot reconnect during discovery (directed advertising drop | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T01:56 | Samuel Wu <wusamuel@google.com> | Re: [PATCH bpf-next v4 00/10] kallsyms: Add KALLSYMS_QUERY_BY_NAME and KAL | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T02:16 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v2] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T02:28 | Tianyou Li <tianyou.li@intel.com> | [RFC PATCH] fs/namespace: publish a copied mount tree in one mount_lock se | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:00 | Showta Ishizaki <zakinko@snowrabbit.org> | [PATCH 0/3] fs/ntfs3: volume label fixes and nocase stream names | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:00 | Showta Ishizaki <zakinko@snowrabbit.org> | [PATCH 1/3] fs/ntfs3: do not let a long volume label wrap its length | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:00 | Showta Ishizaki <zakinko@snowrabbit.org> | [PATCH 2/3] fs/ntfs3: count the stream name in d_hash and d_compare | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:00 | Showta Ishizaki <zakinko@snowrabbit.org> | [PATCH 3/3] fs/ntfs3: clear the old label when caching a new one | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:00 | Showta Ishizaki <zakinko@snowrabbit.org> | [PATCH] fs/ntfs3: create a symlink to a directory as a directory | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:33 | Eric Yun Lin Chiang <ericyunlinchiang@gmail.co | Re: [PATCH 0/2] fuse: fix data loss when writeback races a write-through e | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:36 | fiizemanperez02@icloud.com | Re: [PATCH v4] man/man2: introduce man page for file_getattr/file_setattr  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:47 | Shirong Zhao <shxzhaosr@163.com> | [PATCH 0/3] fs/ntfs3: validate $LogFile redo/undo data ranges | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:47 | Shirong Zhao <shxzhaosr@163.com> | [PATCH 1/3] fs/ntfs3: validate redo/undo ranges in log records | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:47 | Shirong Zhao <shxzhaosr@163.com> | [PATCH 2/3] fs/ntfs3: bound the fixed-size open attribute entry read | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:47 | Shirong Zhao <shxzhaosr@163.com> | [PATCH 3/3] fs/ntfs3: reject short redo/undo data for fixed-size operation | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:49 | Chris Down <chris@chrisdown.name> | Re: [PATCH 1/4] mm/migrate: preserve PG_dropbehind across folio migration | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:49 | Chris Down <chris@chrisdown.name> | Re: [PATCH 2/4] mm/filemap: clear PG_dropbehind on lookup under the folio  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:49 | Chris Down <chris@chrisdown.name> | Re: [PATCH 3/4] mm/filemap: don't drop dropbehind folios with interrupts d | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T03:49 | Chris Down <chris@chrisdown.name> | Re: [PATCH 4/4] mm/fadvise: drop folios under writeback on POSIX_FADV_DONT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T04:19 | GitHub pull_request - opened <github@alsa-proj | conf: USB-Audio: Add Poly Voyager Focus 2 (USB cable) to the IEC958 blackl | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T05:00 | bluez.test.bot@gmail.com | RE: [v1] Bluetooth: MGMT: Fix discoverable timeout not disabling Inquiry S | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T05:25 | bluez.test.bot@gmail.com | RE: Bluetooth: Fix discoverable timeout and broadcast sink QoS | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T05:27 | bluez.test.bot@gmail.com | RE: Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T05:30 | Gopikrishna Garmidi <gopikrishna.garmidi@oss.q | Re: [PATCH] remoteproc: qcom_q6v5_pas: Release DTB firmware after loading  | 需人裁 | 否(建议不回) | Gopikrishna 只贴自己更早（10-22）同 hunk 系列链接；我方 12-04 已撤回（MID 179636582424…）⇒ 不回，台账记一条；若要回，文本见报告 §4-3 | I |
| 12-10T05:30 | bluez.test.bot@gmail.com | RE: tty: support IOCB_NOWAIT for reads and writes | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T05:35 | bluez.test.bot@gmail.com | RE: [v6] Bluetooth: find an RPA peer's connection parameters by its identi | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T05:37 | bluez.test.bot@gmail.com | RE: net: don't linger when no task waits for the close | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T06:03 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v11 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T06:03 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v11 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T06:03 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v11 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T06:04 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v11 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T06:04 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v11 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T06:04 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v11 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T06:21 | David Crawshaw via B4 Relay <devnull+david.exe | [PATCH v2 0/3] fuse: fix data loss when writeback races a write-through ex | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T06:21 | David Crawshaw via B4 Relay <devnull+david.exe | [PATCH v2 1/3] fuse: update i_size before unlocking the EOF folio in write | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T06:21 | David Crawshaw via B4 Relay <devnull+david.exe | [PATCH v2 2/3] selftests/fuse: test a write extending the file beside writ | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T06:21 | David Crawshaw via B4 Relay <devnull+david.exe | [PATCH v2 3/3] selftests/fuse: test a multi-page write extending the file  | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T07:38 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH v3 0/2] ASoC: aw88461: add the Awinic AW88461 speaker amplifier | 我方 | — | 我方自发件在 INBOX 的回环副本（真源 = Sent Items） | I |
| 12-10T07:38 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH v3 0/2] ASoC: aw88461: add the Awinic AW88461 speaker amplifier | 我方 | — | 我方实发件（本仓脚本发出的 4 封之外，01:14 与 11:30 两封为手发） | S |
| 12-10T07:38 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH v3 1/2] ASoC: dt-bindings: awinic,aw88395: add the AW88461 vari | 我方 | — | 我方自发件在 INBOX 的回环副本（真源 = Sent Items） | I |
| 12-10T07:38 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH v3 1/2] ASoC: dt-bindings: awinic,aw88395: add the AW88461 vari | 我方 | — | 我方实发件（本仓脚本发出的 4 封之外，01:14 与 11:30 两封为手发） | S |
| 12-10T07:39 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461 speaker a | 我方 | — | 我方自发件在 INBOX 的回环副本（真源 = Sent Items） | I |
| 12-10T07:39 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461 speaker a | 我方 | — | 我方实发件（本仓脚本发出的 4 封之外，01:14 与 11:30 两封为手发） | S |
| 12-10T07:48 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] readdir: use a kernel buffer for getdents64 callbacks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T07:49 | Bin Luo via B4 Relay <devnull+luob87709.gmail. | [PATCH] Bluetooth: ISO: set BT_LISTEN under lock in iso_listen_{bis,cis} | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T07:58 | bluez.test.bot@gmail.com | RE: Channel Sounding and RAP fixes | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T07:58 | bluez.test.bot@gmail.com | RE: [RFC,BlueZ,v4] l2cap-tester: Check compatible interval preferences | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T07:58 | bluez.test.bot@gmail.com | RE: [BlueZ] advertising: Allow ServiceData with no data | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T07:58 | bluez.test.bot@gmail.com | RE: AVRCP browsing fixes | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T08:08 | Kyuwon Cho <kyuwon.cho@skku.edu> | [PATCH v5 0/2] hfsplus: validate attribute key name length on every read p | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:08 | Kyuwon Cho <kyuwon.cho@skku.edu> | [PATCH v5 1/2] hfsplus: check the parent lookup after a node split | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:08 | Kyuwon Cho <kyuwon.cho@skku.edu> | [PATCH v5 2/2] hfsplus: validate attribute key name length on every read p | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:09 | Carlos Maiolino <cem@kernel.org> | Re: [PATCH] iomap: cap DIO reads at the last block of the file | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:12 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v12 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:12 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v12 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:12 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v12 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:12 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v12 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:12 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v12 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:12 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v12 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:17 | Customer Care <care@chinamailservice.com> | Scheduled suspension of your AWS account‍‌ | 订阅/无关 | 否 | 钓鱼/垃圾邮件（AWS 停号诈骗） | J |
| 12-10T08:33 | Takashi Iwai <tiwai@suse.de> | Re: [GIT PULL] ASoC fixes for v7.4-rc6 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:34 | 中国科大教学评论编辑部 <edureview@ustc.edu.cn> | 中国科大教学评论-教学质量文化专辑 | 订阅/无关 | 否 | 科大教学评论群发，与上游无关 | I |
| 12-10T08:37 | Gourav Kumar <gourav.kumar@oss.qualcomm.com> | Re: [PATCH v4 4/9] media: iris: migrate firmware loading to qcom_mdt_pas_l | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T08:41 | Takashi Iwai <tiwai@suse.de> | Re: [PATCH] ALSA: hda/realtek: Add quirk for Infinix ZERO BOOK 13 (0x2782: | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:42 | bluez.test.bot@gmail.com | RE: [BlueZ,RESEND,v2] gobex: Fix utf16 leak in g_obex_header_encode | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T08:48 | Andrey Albershteyn <aalbersh@kernel.org> | Re: [PATCH] fsverity: Hold inode lock while building the Merkle tree | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:49 | bluez.test.bot@gmail.com | RE: test: functional: Add GAP, OPP, HoG and LE Audio tests | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T08:52 | Christian Brauner <brauner@kernel.org> | Re: [PATCH 3/3] fs: return ERR_PTR() from iget_locked() and friends | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:58 | Zijun Hu <zijun.hu@oss.qualcomm.com> | [PATCH bluez v2] tools/test-runner: Add optional log path to -d for QEMU | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T08:59 | Customer Care <care@chinamailservice.com> | Scheduled suspension of your AWS account​‌ | 订阅/无关 | 否 | 钓鱼/垃圾邮件（AWS 停号诈骗） | I |
| 12-10T09:01 | Jack Yu <jack.yu@realtek.com> | RE: [PATCH] ASoC: rt1320-sdw: use ACPI SDCA init table on MSI MS-2631 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:05 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] fs/dax: do not replace existing shared DAX entry on read fault | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:05 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] fs/dax: do not replace existing shared DAX entry on read fault | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:16 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v13 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:16 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v13 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v13 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v13 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v13 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v13 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:18 | David Laight <david.laight.linux@gmail.com> | Re: [PATCH 3/3] seq_file: start with a 4K buffer regardless of PAGE_SIZE | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:18 | Matthieu Baerts <matttbe@kernel.org> | Re: [PATCH 6/6] selftests: net: test who waits for a close with SO_LINGER | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:18 | Matthieu Baerts <matttbe@kernel.org> | Re: [PATCH 6/6] selftests: net: test who waits for a close with SO_LINGER | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:24 | Zizhi Wo <wozizhi@huaweicloud.com> | Re: [PATCH] iomap: cap DIO reads at the last block of the file | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | David Laight <david.laight.linux@gmail.com> | Re: [PATCH 2/3] seq_file: let the opener choose the first buffer size | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Frédéric Danis <frederic.danis@collabora.com> | [PATCH BlueZ v7 0/5] client/btpclient: Security Level reporting | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Frédéric Danis <frederic.danis@collabora.com> | [PATCH BlueZ v7 1/5] device: Provide Security Level props when kernel supp | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Frédéric Danis <frederic.danis@collabora.com> | [PATCH BlueZ v7 2/5] org.bluez.Device: Make Security Level props optional | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Frédéric Danis <frederic.danis@collabora.com> | [PATCH BlueZ v7 3/5] client/btpclient: Add BTP_EV_GAP_SEC_LEVEL_CHANGED su | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Frédéric Danis <frederic.danis@collabora.com> | [PATCH BlueZ v7 4/5] device: Reset Security Level and Encryption Type on d | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Frédéric Danis <frederic.danis@collabora.com> | [PATCH BlueZ v7 5/5] client/btpclient: Suppress duplicate BTP security-lev | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:30 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] kernfs: refresh the inode before changing attributes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:31 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] kernfs: use the refreshed mode to drop setid on chown | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:33 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] kernfs: check the active count only before a node's first acti | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:33 | Roberto Sassu <roberto.sassu@huaweicloud.com> | Re: [PATCH v7 00/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:37 | Jiahao Li <lijiahao1@kylinos.cn> | [PATCH v1] openpromfs: fix out-of-bounds read in property_show | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:38 | Milan Zamazal <mzamazal@redhat.com> | [PATCH v5 0/4] softisp tuning script for LSC | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T09:38 | Milan Zamazal <mzamazal@redhat.com> | [SPAM] [PATCH v5 1/4] utils: tuning: Add softisp script | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:39 | Milan Zamazal <mzamazal@redhat.com> | [SPAM] [PATCH v5 2/4] libcamera: software_isp: Use specified LSC grid size | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:39 | Milan Zamazal <mzamazal@redhat.com> | [SPAM] [PATCH v5 3/4] ipa: softisp: Support any LSC table sizes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:39 | Milan Zamazal <mzamazal@redhat.com> | [PATCH v5 4/4] utils: tuning: Support variable softisp LSC size | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:46 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | [PATCH v3 0/3] include: linux: Split local changes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:46 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | [PATCH v3 1/3] include: linux: Move to subdir | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:46 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | [PATCH v3 2/3] utils: codegen: gen-formats: Support multiple fourcc header | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:46 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | [SPAM] [PATCH v3 3/3] include: linux: Move local changes to separate heade | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:55 | Christian Brauner <brauner@kernel.org> | Re: [PATCH v2] fsnotify: use rcu_access_pointer() to test the mark connect | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T09:57 | syzbot <syzbot+bf0634f9baaa60c04f8e@syzkaller. | [syzbot] [usb?] [fs?] possible deadlock in uvcg_color_matching_b_matrix_co | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T09:57 | Marco Giunta <marco_giunta@outlook.it> | Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461 speaker a | 待回(reviewer) | 是(并入 16:40 那封) | Marco 三条：dvdd 用非 optional 取电器、reset 缺失跳过脉冲、AI 用法质疑；19:30 只回了第 3 条的流程面 ⇒ 前两条落在增量系列 0011/0012 | I |
| 12-10T09:58 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] fs: mpage: account cgroup ownership after the folio is added t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:02 | Yongxing Mou <yongxing.mou@oss.qualcomm.com> | [PATCH] drm/msm/dp: don't change the plugged state from .detect() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T10:06 | David Laight <david.laight.linux@gmail.com> | Re: [PATCH v3 7/9] uaccess: Refuse and warn on user copies when current->m | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:07 | Christian Brauner <brauner@kernel.org> | Re: [PATCH v5 0/8] fs: Deferred inode reclaim | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:09 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] fs: fix sparse warnings in fs/filesystems.c | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:10 | Petr Mladek <pmladek@suse.com> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:11 | David Laight <david.laight.linux@gmail.com> | Re: [PATCH v3 9/9] uaccess: Move the NULL mm warning out of line | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:11 | Hans de Goede <johannes.goede@oss.qualcomm.com | [SPAM] Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from compute | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:11 | Greg KH <gregkh@linuxfoundation.org> | Re: [PATCH 3/3] seq_file: start with a 4K buffer regardless of PAGE_SIZE | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:13 | John Ogness <john.ogness@linutronix.de> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:14 | Ron Harel <rharel@drivenets.com> | [RFC] Delegating network namespace entry without CAP_SYS_ADMIN | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:18 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] eventfd: convert write to write_iter | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:19 | Christian König <christian.koenig@amd.com> | Re: [PATCH RFC] drm/msm: Add MSM_INFO_SET_CACHED_COHERENT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T10:21 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v14 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:21 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v14 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:21 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v14 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:21 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v14 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:21 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v14 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:21 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v14 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:25 | Christian Brauner <brauner@kernel.org> | Re: [PATCH v2] fat: flush with new writeback_inode() helper that sets I_SY | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:30 | David Laight <david.laight.linux@gmail.com> | Re: [PATCH 6/6] scripts/coccinelle: add check for ctl_table context in ext | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 00/10] AVRCP browsing fixes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 01/10] avrcp: Fix not checking browsing PDU parameter leng | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 02/10] avrcp: Fix listing media players up to item 0xfffff | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 03/10] avrcp: Fix byte order of ADDRESSED_PLAYER_CHANGED n | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 04/10] avrcp: Fix byte order of TRACK_CHANGED identifier | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 05/10] avrcp: Fix not browsing a player addressed before i | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 06/10] player: Fix crash on Search in a folder whose name  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 07/10] player: Fix missing Name of listed Now Playing item | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 08/10] avrcp: Fix NumberOfItems set from a reply for anoth | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 09/10] unit/test-media-player: Add test for stale NumberOf | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:32 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ v5 10/10] player: Fix Now Playing NumberOfItems when its cont | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:39 | David Laight <david.laight.linux@gmail.com> | Re: [PATCH 3/3] seq_file: start with a 4K buffer regardless of PAGE_SIZE | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:42 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | [SPAM] Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from compute | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:46 | Account Team <account@chinamailserve.com> | Your AWS account is scheduled for suspension​​ | 订阅/无关 | 否 | 钓鱼/垃圾邮件（AWS 停号诈骗） | I |
| 12-10T10:46 | Eric Yun Lin Chiang <ericyunlinchiang@gmail.co | Re: [PATCH v2 0/3] fuse: fix data loss when writeback races a write-throug | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:49 | Christian König <christian.koenig@amd.com> | Re: [PATCH] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:56 | Hans de Goede <johannes.goede@oss.qualcomm.com | [SPAM] Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from compute | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T10:56 | Joshua Krusell <js.shirin@gmail.com> | [PATCH BlueZ] policy: Keep AVRCP connected while either A2DP role is conne | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:11 | Andrea Mastellone via B4 Relay <devnull+artu72 | [PATCH RFC v2] Bluetooth: Add a default CE length for LE connection parame | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T11:27 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | [SPAM] Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from compute | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:29 | Hans de Goede <johannes.goede@oss.qualcomm.com | [SPAM] Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from compute | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:30 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461 speak | 我方 | — | 19:30 用网页邮箱手发的一句话回复（非本仓脚本、无发送日志）；mail-style-audit 判 RED(M7)，已被 Marco 16:40 那封越过 | I |
| 12-10T11:30 | Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn> | Re: Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461 speak | 我方 | — | 19:30 用网页邮箱手发的一句话回复（非本仓脚本、无发送日志）；mail-style-audit 判 RED(M7)，已被 Marco 16:40 那封越过 | S |
| 12-10T11:32 | Paolo Abeni <pabeni@redhat.com> | Re: [GIT PULL] bluetooth 2026-12-07 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:35 | Hans de Goede <johannes.goede@oss.qualcomm.com | [SPAM] Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from compute | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:37 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ RESEND v3 1/2] shared/att: Confirm indications without a regi | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:37 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH BlueZ RESEND v3 2/2] unit/test-gatt: Add test for indication withou | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:40 | Simon Mikuda <simon.mikuda@streamunlimited.com | [PATCH RESEND] Bluetooth: SMP: Pair without bonding when not bondable | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:41 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v15 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:41 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v15 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:41 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v15 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:41 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v15 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:41 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v15 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:41 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v15 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:43 | Hui Dong <donghui@xiaomi.com> | [RFC PATCH v3] mm/filemap: wait for the xarray lock instead of spinning on | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T11:54 | "David Hildenbrand (Arm)" <david@kernel.org> | Re: [PATCH] mm: make mm_count an atomic_long_t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T12:02 | "David Hildenbrand (Arm)" <david@kernel.org> | Re: [RFC PATCH 1/5] mm/madvise: add MADV_UNFREE to keep what is left after | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T12:08 | Barnabás Pőcze <barnabas.pocze@ideasonboard.co | Re: [PATCH 01/20] ipa: softisp: Emit setSensorControls from computeParams( | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T12:08 | "David Hildenbrand (Arm)" <david@kernel.org> | Re: [RFC PATCH v12 00/30] runfd: Staged PID 1 execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T12:15 | Julian Sun <sunjunchao@bytedance.com> | [RFC/Question] ext4: should writeback clear pre-existing dirty folios in e | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T12:17 | Dmitry Baryshkov <dmitry.baryshkov@oss.qualcom | Re: [PATCH] qcom: add audioreach tplg for Lenovo Legion Y700 Gen4 (TB322FC | 待回(reviewer) | 是 | Dmitry 要求改投 audioreach-topology PR、linux-firmware 这件撤回 ⇒ 草稿 out/mail-r74/reply-dmitry-tplg.txt | I |
| 12-10T12:18 | Mark Brown <broonie@kernel.org> | Re: [PATCH] ASoC: rt1320-sdw: use ACPI SDCA init table on MSI MS-2631 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T12:22 | GitHub pull_request - edited <github@alsa-proj | ucm2: Qualcomm: nord: Add NORD RIDE and RRD HiFi conf | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T12:50 | Christian Brauner <brauner@kernel.org> | Re: [RFC PATCH v12 00/30] runfd: Staged PID 1 execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T13:04 | Christian Brauner <brauner@kernel.org> | Re: [regression] WOF compressed files broken in ntfs3 since 7.0-rc1; fixes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T13:14 | Christian Brauner <brauner@kernel.org> | Re: PROBLEM: listmount treats zero file descriptor as sentinel value | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T13:35 | Christian Brauner <brauner@kernel.org> | Re: [BUG] bpf: fs/xattr: bpf_set_dentry_xattr() hangs on path_link and on  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 01/32] proc: don't end /proc before the pids | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 02/32] readdir: use a kernel buffer for getdents64 callbacks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 03/32] readdir: fill a kernel buffer in getdents and copy it out af | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 04/32] readdir: fill a kernel buffer in compat getdents and copy it | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 05/32] readdir: fill a kernel buffer in old_readdir and copy it out | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 06/32] readdir: fill a kernel buffer in compat old_readdir and copy | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 07/32] alpha: fill a kernel buffer in osf_getdirentries and copy it | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 08/32] fat: fill a kernel buffer in the VFAT readdir ioctls and cop | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 09/32] selftests/filesystems: check that a faulting readdir stalls  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 10/32] readdir: add do_getdents() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 11/32] readdir: don't truncate getdents to a page | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 12/32] readdir: look for '/' while copying the name | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 13/32] readdir: don't check for signals in the actors | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 14/32] readdir: tell filesystems when the actor doesn't sleep | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 15/32] btrfs: don't buffer directory entries for actors that don't  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 16/32] kernfs: add kernfs_dir_next() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 17/32] kernfs: don't drop kernfs_rwsem for actors that don't sleep | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 18/32] proc: don't drop proc_subdir_lock for actors that don't slee | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 19/32] fs: add dir_pos_is_32bit() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 20/32] ext4: use dir_pos_is_32bit() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 21/32] nfs: use dir_pos_is_32bit() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 22/32] readdir: move a directory that was read to its end to a fixe | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 23/32] libfs: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 24/32] ext4: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 25/32] xfs: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 26/32] btrfs: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 27/32] kernfs: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 28/32] proc: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 29/32] ovl: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 30/32] ext2: mark a directory when it has ended | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 31/32] selftests/filesystems: check that a rewind brings a listing  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:01 | Christian Brauner <brauner@kernel.org> | [PATCH 32/32] selftests/filesystems: check where a directory read to its e | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:07 | Anton Protopopov <a.s.protopopov@gmail.com> | [PATCH vfs.bpf 0/3] bpf: Use the xattr kfuncs on six more inode hooks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:07 | Anton Protopopov <a.s.protopopov@gmail.com> | [PATCH vfs.bpf 1/3] bpf: Let sleepable LSM programs read xattrs on more ho | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:07 | Anton Protopopov <a.s.protopopov@gmail.com> | [PATCH vfs.bpf 2/3] bpf: Add a bpf_get_inode_xattr kfunc | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:07 | Anton Protopopov <a.s.protopopov@gmail.com> | [PATCH vfs.bpf 3/3] selftests/bpf: Test xattr kfuncs on new hooks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:07 | Anton Protopopov <a.s.protopopov@gmail.com> | Re: [BUG] bpf: fs/xattr: bpf_set_dentry_xattr() hangs on path_link and on  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 00/24] libcamera: New enumeration API | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 01/24] libcamera: sysfs: Add a devicePath() helper | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 02/24] libcamera: v4l2_subdevice: Derive the model na | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 03/24] libcamera: camera_sensor: Generate sensor IDs  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 04/24] libcamera: v4l2_device: Remove V4L2Device::dev | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [RFC PATCH v2 05/24] libcamera: device_enumerator: Add DeviceEnumerator::l | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 06/24] libcamera: Add the CameraDescriptor class | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 07/24] libcamera: pipeline_handler: Allow acquiring a | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 08/24] libcamera: pipeline_handler: Add survey() and  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 09/24] pipeline: rpi: Implement survey() and initiali | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 10/24] pipeline: uvcvideo: Make UVCCameraData::genera | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 11/24] pipeline: uvcvideo: Implement survey() and ini | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [RFC PATCH v2 12/24] pipeline: vimc: Implement survey() and initializeCame | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [RFC PATCH v2 13/24] libcamera: pipeline_handler: Add systemDevices() help | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 14/24] libcamera: pipeline_handler: Add survey() to t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [RFC PATCH v2 15/24] libcamera: camera_manager: Build the pipeline handler | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 16/24] libcamera: camera_manager: Create cameras from | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 17/24] libcamera: camera_manager: Add CameraManager:: | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 18/24] libcamera: camera_manager: Make CameraManager: | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 19/24] libcamera: camera_manager: Emit cameraAdded fo | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 20/24] libcamera: camera_manager: Initialise cameras  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 21/24] libcamera: pipeline_handler: Remove match() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 22/24] test: camera: Test enumeration and initialisat | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 23/24] Documentation: Describe the two-phase camera e | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:09 | Naushir Patuck <naush@raspberrypi.com> | [SPAM] [RFC PATCH v2 24/24] libcamera: camera_manager: Early check for in- | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:14 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v16 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:14 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v16 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:14 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v16 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:14 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v16 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:14 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v16 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:14 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v16 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:19 | Christian Brauner <brauner@kernel.org> | Re: [PATCH v2 1/4] userns: introduce capability bounding set for user name | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:23 | Rob Clark <rob.clark@oss.qualcomm.com> | Re: [PATCH] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:26 | Christian Brauner <brauner@kernel.org> | Re: CLONE_CLEAR_NNP (Re: [PATCH v2 1/4] userns: introduce capability bound | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:27 | Andy Shevchenko <andriy.shevchenko@intel.com> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:32 | Jan Kara <jack@suse.cz> | Re: [PATCH 4/5] fs: let a DONTCACHE writer that syncs the range itself ski | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:38 | "Liam R. Howlett (Google)" <liam@infradead.org | Re: [RFC PATCH 1/5] mm/madvise: add MADV_UNFREE to keep what is left after | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:43 | Rob Clark <rob.clark@oss.qualcomm.com> | Re: [PATCH] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:45 | Christoph Hellwig <hch@lst.de> | Re: [PATCH v7 00/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:47 | Christian König <christian.koenig@amd.com> | Re: [PATCH] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:50 | "Liam R. Howlett (Google)" <liam@infradead.org | Re: [RFC PATCH 0/5] mm/madvise: add MADV_UNFREE | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:52 | Keisuke Nishimura <keisuke.nishimura@inria.fr> | [PATCH] sched/cputime: Adjust children's user/system cputime after accumul | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:57 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [GIT PULL] bluetooth 2026-12-07 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T14:58 | Connor Abbott <cwabbott0@gmail.com> | [PATCH v2] drm/msm/a6xx: Create preemption counter record | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T14:59 | Rob Clark <rob.clark@oss.qualcomm.com> | Re: [PATCH] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:02 | Christoph Hellwig <hch@lst.de> | Re: [PATCH] fsverity: Hold inode lock while building the Merkle tree | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:14 | Andy Lutomirski <luto@amacapital.net> | Re: CLONE_CLEAR_NNP (Re: [PATCH v2 1/4] userns: introduce capability bound | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:19 | Christoph Hellwig <hch@lst.de> | Re: [PATCH v2 2/2] exportfs, xfs, nfsd: map a whole pNFS block layout in o | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:25 | Christoph Hellwig <hch@infradead.org> | Re: [PATCH RFC v3] iomap: don't stop zeroing for a fatal signal | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:27 | Christian Brauner <brauner@kernel.org> | Re: [PATCH v8 00/12] vfs: add O_CREAT/O_DIRECTORY to open*(2) | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:30 | Michal Hocko <mhocko@suse.com> | Re: [PATCH] mm: make mm_count an atomic_long_t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:30 | Abel Vesa <abel.vesa@oss.qualcomm.com> | [PATCH v2 0/2] drm/msm/a6xx: Set the GPU up again after hibernation | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T15:30 | Abel Vesa <abel.vesa@oss.qualcomm.com> | [PATCH v2 1/2] iommu/arm-smmu-qcom: Program the GPU PRR again after a rese | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T15:30 | Abel Vesa <abel.vesa@oss.qualcomm.com> | [PATCH v2 2/2] drm/msm/a6xx: Set the GMU up again when restoring from hibe | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T15:43 | Tvrtko Ursulin <tvrtko.ursulin@igalia.com> | Re: [PATCH] drm/msm: Check drm_sched_entity_init() return value | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:49 | Christoph Hellwig <hch@lst.de> | optimize iomap simple dio reads v3 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:49 | Christoph Hellwig <hch@lst.de> | [PATCH 1/2] iomap: don't call sb_init_dio_done_wq from the simple dio read | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:49 | Christoph Hellwig <hch@lst.de> | [PATCH 2/2] iomap: don't use struct iomap_iter for simple dio reads | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:55 | James Houghton <jthoughton@google.com> | Re: [PATCH v3 9/9] uaccess: Move the NULL mm warning out of line | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T15:58 | Jason Gunthorpe <jgg@ziepe.ca> | Re: [GIT PULL] Rust XArray for v7.5 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:01 | Petr Mladek <pmladek@suse.com> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:05 | Amir Goldstein <amir73il@gmail.com> | [PATCH 5.15.y] fsnotify: fix inode reference leak in fsnotify_recalc_mask( | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:07 | Linus Torvalds <torvalds@linux-foundation.org> | Re: [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:13 | Christian Brauner <brauner@kernel.org> | Re: [RFC PATCH] xattr: account for existing values on replacement | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:13 | John Ogness <john.ogness@linutronix.de> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:20 | Mark Brown <broonie@kernel.org> | Re: [PATCH v2 0/2] ASoC: SDCA: PDM data-port terminal support | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:21 | Christian Brauner <brauner@kernel.org> | Re: [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:30 | Christoph Hellwig <hch@lst.de> | always initialize ioends in the core iomap code v2 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:30 | Christoph Hellwig <hch@lst.de> | [PATCH 1/2] iomap: factor out a iomap_read_submit helper | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:30 | Christoph Hellwig <hch@lst.de> | [PATCH 2/2] iomap: move optional ioend initialization to the core | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:30 | Andrea Mastellone <artu72@gmail.com> | Re: [PATCH v5 1/1] Bluetooth: btusb: support larger LE packets on TP-Link  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:32 | Chandrashekar Devegowda <chandrashekar.devegow | [PATCH v9 1/2] Bluetooth: btintel: Add TOP silent reset hooks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:32 | Chandrashekar Devegowda <chandrashekar.devegow | [PATCH v9 2/2] Bluetooth: btintel_pcie: Add TOP silent reset support | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:40 | Marco Giunta <marco_giunta@outlook.it> | Re: Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461 speak | 待回(reviewer) | 是 | Marco 给出 aw88261 trigger 拆分线索（commit 8b9cb258abf6）；09:57 那封两条代码意见仍无实质回答 ⇒ 草稿 out/mail-r74/reply-marco-trigger.txt | I |
| 12-10T16:49 | Simon Gomez Arango <simongomezarango123@gmail. | [PATCH] Bluetooth: btusb: Set HCI_QUIRK_BROKEN_ENHANCED_SETUP_SYNC_CONN fo | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 00/39] test: functional: Add GAP, OPP, HoG and LE Audio te | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 01/39] doc/functional-gap: Document GAP test cases | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 02/39] doc/functional-testing: Reference functional-gap | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 03/39] doc/functional-obex: Document Object Push test case | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 04/39] doc/functional-hog: Document mouse and discovery te | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 05/39] doc/functional-bap: Document discovery and disconne | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 06/39] emulator: Report only devices with Inquiry Scan ena | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 07/39] test: functional: add GAP tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 08/39] gobex: Fix crash when the transport cannot take mor | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 09/39] test: functional: add Object Push tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 10/39] test: functional: add HoG mouse and discovery tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 11/39] test: functional: add BAP discovery and disconnecti | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 12/39] shared/bap: Fix QoS direction when synchronizing to | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 13/39] emulator: Synchronize to PA once the receiver scans | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 14/39] emulator: Report the BIGInfo of a new BIG to synchr | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 15/39] adapter: Power off the controller to switch its mod | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 16/39] device: Fix accepting profiles before connection is | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 17/39] bap: Synchronize again to a lost broadcast | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 18/39] doc/functional-bap: Document SMONO and broadcast AC | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 19/39] test: functional: add SMONO and broadcast AC 13/14  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 20/39] doc/functional-bap: Document unicast with HID test  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 21/39] test: functional: add unicast with HID test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 22/39] doc/functional-a2dp: Document A2DP with inquiry and | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 23/39] test: functional: add A2DP with inquiry and HoG tes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 24/39] doc/functional-hog: Document idle test case | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 25/39] test: functional: add HoG idle test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 26/39] doc/functional-bap: Document voice, mouse and power | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 27/39] test: functional: add voice, mouse and power cycle  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 28/39] emulator: Make receivers lose a broadcast on broadc | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 29/39] doc/functional-hog: Document restart test case | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 30/39] test: functional: add HoG restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 31/39] doc/functional-a2dp: Document A2DP and HoG restart  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 32/39] test: functional: add A2DP and HoG restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 33/39] doc/functional-bap: Document broadcast restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 34/39] test: functional: add broadcast restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:49 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 35/39] doc/functional-bap: Document unicast with inquiry t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 36/39] test: functional: add unicast with inquiry test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 37/39] doc/functional-gap: Document controller mode test c | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 38/39] test: functional: add controller mode test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v3 0/3] Bluetooth: Fix discoverable timeout and broadcast sink QoS | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v2 39/39] doc/test-functional: List the test cases | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v3 1/3] Bluetooth: MGMT: Fix discoverable timeout not disabling Inq | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v3 2/3] Bluetooth: ISO: Fix BIS receive QoS overwritten by the list | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:50 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v3 3/3] Bluetooth: ISO: Report the QoS of a broadcast from its BIGI | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:51 | Christian Brauner <brauner@kernel.org> | Re: optimize iomap simple dio reads v2 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:54 | Andy Lutomirski <luto@amacapital.net> | Re: [PATCH v2 1/4] userns: introduce capability bounding set for user name | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T16:58 | "David Hildenbrand (Arm)" <david@kernel.org> | Re: [RFC PATCH 1/5] mm/madvise: add MADV_UNFREE to keep what is left after | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:00 | James Houghton <jthoughton@google.com> | Re: [PATCH v3 7/9] uaccess: Refuse and warn on user copies when current->m | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:01 | Jan Kara <jack@suse.cz> | Re: [PATCH v7 03/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:04 | Jan Kara <jack@suse.cz> | Re: [PATCH 0/3] fs: Kconfig : help sections added for various variable | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:11 | Andrea Mastellone via B4 Relay <devnull+artu72 | [PATCH BlueZ] asha: Unregister endpoint when removing device | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T17:13 | Jan Kara <jack@suse.cz> | Re: [PATCH v2] fsnotify: use rcu_access_pointer() to test the mark connect | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:14 | Randy Dunlap <rdunlap@infradead.org> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Randy Dunlap <rdunlap@infradead.org> | Re: [PATCH] docs: filesystems: proc: Document the nbcon flag in /proc/cons | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v17 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v17 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v17 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v17 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v17 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:15 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v17 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:20 | Andy Lutomirski <luto@amacapital.net> | Re: [RFC] Delegating network namespace entry without CAP_SYS_ADMIN | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:25 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [PATCH RESEND] Bluetooth: SMP: Pair without bonding when not bondable | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v4 0/3] Bluetooth: Fix discoverable timeout and broadcast sink QoS | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v4 1/3] Bluetooth: MGMT: Fix discoverable timeout not disabling Inq | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v4 2/3] Bluetooth: ISO: Fix BIS receive QoS overwritten by the list | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v4 3/3] Bluetooth: ISO: Report the QoS of a broadcast from its BIGI | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 00/16] IFPC support for A6xx | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 01/16] drm/msm/a6xx: Name CP_ME_INIT ordinals | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 02/16] drm/msm/a6xx: Configure GMU WFI state | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 03/16] drm/msm/adreno: Use chip IDs for model helpers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 04/16] drm/msm/a6xx: Protect GMU DTCM in the A660-family CP_PROT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 05/16] drm/msm/a6xx: Program SP_DBG_ECO_CNTL ECO on A635 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 06/16] drm/msm/a6xx: Fix up some magic writes for A690 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 07/16] drm/msm/a6xx: Clear boot slumber before legacy GMU shutdo | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 08/16] drm/msm/a6xx: Expose GMU IFPC entry count in debugfs | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 09/16] drm/msm/a6xx: Add A6xx IFPC support | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 10/16] drm/msm/a6xx: Restore perf selectors after IFPC | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 11/16] drm/msm/a6xx: Add IFPC tables for Adreno 630 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 12/16] drm/msm/a6xx: Add IFPC tables for Adreno 640/680 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 13/16] drm/msm/a6xx: Add IFPC tables for Adreno 650 family | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 14/16] drm/msm/a6xx: Wire up IFPC on A615-family GPUs | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH v2 15/16] drm/msm/a6xx: Wire up IFPC on A690 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T17:45 | Konrad Dybcio <konradybcio@kernel.org> | [PATCH RFT v2 16/16] drm/msm/a6xx: Wire up IFPC on A623 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:17 | cochcoder <cochcoder@proton.me> | Re: [PATCH v5 1/1] Bluetooth: btusb: support larger LE packets on TP-Link  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:29 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v5 0/3] Bluetooth: Fix discoverable timeout and broadcast sink QoS | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:29 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v5 1/3] Bluetooth: MGMT: Fix discoverable timeout not disabling Inq | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:29 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v5 2/3] Bluetooth: ISO: Fix BIS receive QoS overwritten by the list | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:29 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v5 3/3] Bluetooth: ISO: Report the QoS of a broadcast from its BIGI | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:45 | Andrew Morton <akpm@linux-foundation.org> | Re: [PATCH] mm: make mm_count an atomic_long_t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:49 | Jarkko Sakkinen <jarkko@kernel.org> | Re: [RFC PATCH v12 00/30] runfd: Staged PID 1 execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T18:53 | Jarkko Sakkinen <jarkko@kernel.org> | Re: [RFC PATCH v12 00/30] runfd: Staged PID 1 execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:09 | Kyle Pepper <cochcoder@proton.me> | [RFC PATCH v5 0/2] Bluetooth: Load LE connection event length hints throug | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:09 | Kyle Pepper <cochcoder@proton.me> | [RFC PATCH v5 1/2] Bluetooth: Allow custom matching of synchronous LE even | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:09 | Kyle Pepper <cochcoder@proton.me> | [RFC PATCH v5 2/2] Bluetooth: Load LE connection event length hints throug | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:18 | Jarkko Sakkinen <jarkko@kernel.org> | Re: [RFC PATCH v12 00/30] runfd: Staged PID 1 execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:19 | Chris Mason <mason@kernel.org> | [PATCH 0/2] xfs: fix direct write retries after -EAGAIN | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:19 | Chris Mason <mason@kernel.org> | [PATCH 1/2] xfs: don't retry unaligned dio on every -EAGAIN | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:19 | Chris Mason <mason@kernel.org> | [PATCH 2/2] xfs: don't retry aligned dio after submitting data | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | cochcoder <cochcoder@proton.me> | Re: [PATCH RFC v2] Bluetooth: Add a default CE length for LE connection pa | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 0/8] serial: add atomic framed transmit with 8250 DMA and io_uri | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 1/8] uapi: serial: define framed transmit message ioctls | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 2/8] serial: core: add atomic framed transmit execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 3/8] serial: 8250: implement contiguous framed transmit | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 4/8] serial: 8250_dw: enable framed transmit on standard ports | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 5/8] serial: 8250: transmit complete frames with DMA | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 6/8] tty: forward io_uring commands to drivers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 7/8] io_uring: allow device commands to use unbound workers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:28 | James Hilliard <james.hilliard1@gmail.com> | [PATCH v2 8/8] serial: core: submit framed messages with io_uring | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:31 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v6 0/3] Bluetooth: Fix discoverable timeout and broadcast sink QoS | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:31 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v6 1/3] Bluetooth: MGMT: Fix discoverable timeout not disabling Inq | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:31 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v6 2/3] Bluetooth: ISO: Fix BIS receive QoS overwritten by the list | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:31 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v6 3/3] Bluetooth: ISO: Report the QoS of a broadcast from its BIGI | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:42 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [PATCH] Bluetooth: btusb: Set HCI_QUIRK_BROKEN_ENHANCED_SETUP_SYNC_CON | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:44 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v10 1/2] Bluetooth: btintel: Add TOP silent reset hooks | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:44 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH v10 2/2] Bluetooth: btintel_pcie: Add TOP silent reset support | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:46 | kessmeier@t-online.de | Intel 8265 (8087:0a2b) also affected by 3efdadae3a25 (Transport_Unit_Size  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:56 | Milan Zamazal <mzamazal@redhat.com> | [SPAM] [RFC PATCH 0/2] Primitive software ISP denoising | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:56 | Milan Zamazal <mzamazal@redhat.com> | [SPAM] [RFC PATCH 1/2] libcamera: software_isp: Denoising while debayering | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:56 | Milan Zamazal <mzamazal@redhat.com> | [RFC PATCH 2/2] test: Prefer unpacked formats | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T19:57 | Svechnikov Stanislav <svechnikovstanislav8@gma | [PATCH] fs/ntfs3: accept $BadClus:$Bad one cluster past volume end | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:06 | Swapnil Shinde <shindeswapnil028@gmail.com> | Re: [PATCH bluetooth-next v3] Bluetooth: btusb: Fix RTL8723DE warm reboot | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:20 | "David Hildenbrand (Arm)" <david@kernel.org> | Re: [PATCH RFC] mm/truncate: handle large folios in pagecache_isize_extend | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:31 | Andrea Mastellone <artu72@gmail.com> | Re: [PATCH RFC v2] Bluetooth: Add a default CE length for LE connection pa | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v1 0/2] Auto-accept pairing of coordinated set members | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v1 1/2] device: Add option to auto-accept pairing of set memb | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:34 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v1 2/2] test: functional: add BAP set pairing agent tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:37 | Jarkko Sakkinen <jarkko@kernel.org> | Re: [RFC PATCH v12 00/30] runfd: Staged PID 1 execution | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:39 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [PATCH bluetooth-next v3] Bluetooth: btusb: Fix RTL8723DE warm reboot | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:44 | Roberto Sassu <roberto.sassu@huaweicloud.com> | Re: [PATCH v7 00/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:52 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [PATCH RFC v2] Bluetooth: Add a default CE length for LE connection pa | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T20:59 | bluez.test.bot@gmail.com | RE: [RESEND] Bluetooth: SMP: Pair without bonding when not bondable | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:02 | bluez.test.bot@gmail.com | RE: [v9,1/2] Bluetooth: btintel: Add TOP silent reset hooks | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:02 | bluez.test.bot@gmail.com | RE: Bluetooth: btusb: Set HCI_QUIRK_BROKEN_ENHANCED_SETUP_SYNC_CONN for In | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:03 | Roberto Sassu <roberto.sassu@huaweicloud.com> | Re: [PATCH v7 03/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:04 | bluez.test.bot@gmail.com | RE: Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:07 | bluez.test.bot@gmail.com | RE: Bluetooth: Fix discoverable timeout and broadcast sink QoS | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:08 | bluez.test.bot@gmail.com | RE: [RFC,v2] Bluetooth: Add a default CE length for LE connection paramete | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:08 | bluez.test.bot@gmail.com | RE: Bluetooth: ISO: set BT_LISTEN under lock in iso_listen_{bis,cis} | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:10 | bluez.test.bot@gmail.com | RE: [v10,1/2] Bluetooth: btintel: Add TOP silent reset hooks | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 00/39] test: functional: Add GAP, OPP, HoG and LE Audio te | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 01/39] doc/functional-gap: Document GAP test cases | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 02/39] doc/functional-testing: Reference functional-gap | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 03/39] doc/functional-obex: Document Object Push test case | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 04/39] doc/functional-hog: Document mouse and discovery te | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 05/39] doc/functional-bap: Document discovery and disconne | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 06/39] emulator: Report only devices with Inquiry Scan ena | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 07/39] test: functional: add GAP tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 08/39] gobex: Fix crash when the transport cannot take mor | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 09/39] test: functional: add Object Push tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 10/39] test: functional: add HoG mouse and discovery tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 11/39] test: functional: add BAP discovery and disconnecti | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 12/39] shared/bap: Fix QoS direction when synchronizing to | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 13/39] emulator: Synchronize to PA once the receiver scans | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 14/39] emulator: Report the BIGInfo of a new BIG to synchr | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 15/39] adapter: Power off the controller to switch its mod | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 16/39] device: Fix accepting profiles before connection is | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 17/39] bap: Synchronize again to a lost broadcast | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 18/39] doc/functional-bap: Document SMONO and broadcast AC | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 19/39] test: functional: add SMONO and broadcast AC 13/14  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | bluez.test.bot@gmail.com | RE: Bluetooth: Load LE connection event length hints through MGMT | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 20/39] doc/functional-bap: Document unicast with HID test  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 21/39] test: functional: add unicast with HID test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 22/39] doc/functional-a2dp: Document A2DP with inquiry and | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 23/39] test: functional: add A2DP with inquiry and HoG tes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 24/39] doc/functional-hog: Document idle test case | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 25/39] test: functional: add HoG idle test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 26/39] doc/functional-bap: Document voice, mouse and power | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 27/39] test: functional: add voice, mouse and power cycle  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 28/39] emulator: Make receivers lose a broadcast on broadc | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 29/39] doc/functional-hog: Document restart test case | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 30/39] test: functional: add HoG restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 31/39] doc/functional-a2dp: Document A2DP and HoG restart  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 32/39] test: functional: add A2DP and HoG restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 33/39] doc/functional-bap: Document broadcast restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 34/39] test: functional: add broadcast restart test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 35/39] doc/functional-bap: Document unicast with inquiry t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 36/39] test: functional: add unicast with inquiry test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 37/39] doc/functional-gap: Document controller mode test c | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 38/39] test: functional: add controller mode test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:11 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | [PATCH BlueZ v3 39/39] doc/test-functional: List the test cases | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:13 | bluez.test.bot@gmail.com | RE: [v1] Bluetooth: MGMT: Fix discoverable timeout not disabling Inquiry S | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T21:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v18 0/5] Bluetooth: Periodic advertising and PAwR over MGMT | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v18 1/5] Bluetooth: hci: Add Periodic Advertising with Response | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v18 2/5] Bluetooth: MGMT: End an advertising command for its in | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v18 3/5] Bluetooth: MGMT: Add Add Periodic Advertising Paramete | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v18 4/5] Bluetooth: MGMT: Add Add Periodic Advertising Data com | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:17 | Roland Schober <rolandschober1968@gmail.com> | [RFC PATCH v18 5/5] Bluetooth: MGMT: Add PAwR subevent data and response r | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:19 | John Stultz <jstultz@google.com> | Re: [RFC PATCH 0/5] mm/madvise: add MADV_UNFREE | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:20 | "David Hildenbrand (Arm)" <david@kernel.org> | Re: [PATCH] mm: make mm_count an atomic_long_t | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:22 | Andrea Mastellone <artu72@gmail.com> | Re: [PATCH RFC v2] Bluetooth: Add a default CE length for LE connection pa | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:26 | Txema León <soy@txemaleon.com> | [PATCH BlueZ v2 1/2] avrcp: Complete the pending role on session loss | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:26 | Txema León <soy@txemaleon.com> | [PATCH BlueZ v2 0/2] Preserve AVRCP across A2DP role changes | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:26 | Txema León <soy@txemaleon.com> | [PATCH BlueZ v2 2/2] policy: Release AVRCP after the last A2DP role | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:32 | Kelvin Zhang <zhangkelvin@google.com> | [PATCH] iomap: mark iomap_folio_state allocations as __GFP_RECLAIMABLE | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:33 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [PATCH RFC v2] Bluetooth: Add a default CE length for LE connection pa | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:43 | Eric Biggers <ebiggers@kernel.org> | Re: [PATCH v7 00/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:51 | Roberto Sassu <roberto.sassu@huaweicloud.com> | Re: [PATCH v7 01/20] lib: Add TLV parser | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:52 | Kyle Pepper <cochcoder@proton.me> | [RFC PATCH v6 0/2] Bluetooth: Load LE connection event length hints | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:53 | Kyle Pepper <cochcoder@proton.me> | [RFC PATCH v6 1/2] Bluetooth: Handle HCI credit-only events separately | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T21:53 | Kyle Pepper <cochcoder@proton.me> | [RFC PATCH v6 2/2] Bluetooth: Load per-peer LE connection event length hin | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:10 | Viacheslav Dubeyko <slava@dubeyko.com> | Re: [PATCH v5 1/2] hfsplus: check the parent lookup after a node split | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:14 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] namei: don't count symlinks twice when a lookup restarts | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:14 | Luiz Augusto von Dentz <luiz.dentz@gmail.com> | Re: [RFC PATCH v6 0/2] Bluetooth: Load LE connection event length hints | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:24 | Christian Brauner <brauner@kernel.org> | Re: [PATCH 0/6] xfs: BPF data placement policy for zoned file systems | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:28 | Thomas Weißschuh <linux@weissschuh.net> | [PATCH 0/2] pidfs: Add assertions about historical versions of struct pidf | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:28 | Thomas Weißschuh <linux@weissschuh.net> | [PATCH 1/2] pidfs: Move the struct pidfd_info assertion to the toplevel | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:28 | Thomas Weißschuh <linux@weissschuh.net> | [PATCH 2/2] pidfs: Add assertions about historical versions of struct pidf | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:32 | Viacheslav Dubeyko <slava@dubeyko.com> | Re: [PATCH v5 2/2] hfsplus: validate attribute key name length on every re | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:34 | Christian Brauner <brauner@kernel.org> | Re: [PATCH bpf-next v4 00/10] kallsyms: Add KALLSYMS_QUERY_BY_NAME and KAL | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:39 | Daniel Golle <daniel@makrotopia.org> | [PATCH v5 0/4] device_schedule_reprobe(): core helper and conversions | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:39 | Daniel Golle <daniel@makrotopia.org> | [PATCH v5 1/4] driver core: add device_schedule_reprobe() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:39 | Daniel Golle <daniel@makrotopia.org> | [PATCH v5 2/4] wifi: iwlwifi: use device_schedule_reprobe() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:39 | Daniel Golle <daniel@makrotopia.org> | [PATCH v5 3/4] Bluetooth: hci_h5: use device_schedule_reprobe() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:40 | Daniel Golle <daniel@makrotopia.org> | [PATCH v5 4/4] Bluetooth: btintel_pcie: use device_schedule_reprobe() afte | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:49 | Joanne Koong <joannelkoong@gmail.com> | Re: [PATCH 1/2] iomap: factor out a iomap_read_submit helper | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T22:57 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH] hfsplus: hold vh_mutex while deleting an unlinked file on last clo | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:10 | Roberto Sassu <roberto.sassu@huaweicloud.com> | Re: [PATCH v7 00/20] fs: Introduce the Integrity Digest Cache | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:16 | netdev-bot+sashiko@kernel.org | Re: [PATCH 3/6] net/smc: don't wait when no task waits for the close | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T23:16 | netdev-bot+sashiko@kernel.org | Re: [PATCH 3/6] net/smc: don't wait when no task waits for the close | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T23:16 | netdev-bot+sashiko@kernel.org | Re: [PATCH 5/6] net/iucv: don't linger when no task waits for the close | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T23:16 | netdev-bot+sashiko@kernel.org | Re: [PATCH 5/6] net/iucv: don't linger when no task waits for the close | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T23:16 | netdev-bot+sashiko@kernel.org | Re: [PATCH 6/6] selftests: net: test who waits for a close with SO_LINGER | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T23:16 | netdev-bot+sashiko@kernel.org | Re: [PATCH 6/6] selftests: net: test who waits for a close with SO_LINGER | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-10T23:17 | Afonso Figuinha <afonso.figuinha@gmail.com> | [SPAM] Re: [PATCH v2 0/3] ipu3: Fix support for small sensors such as the  | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:17 | Afonso Figuinha <afonso.figuinha@gmail.com> | [SPAM] Re: [PATCH] ipa: ipu3: Don't set sensor controls from an unprepared | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:17 | Afonso Figuinha <afonso.figuinha@gmail.com> | [SPAM] Re: [PATCH 0/6] ipu3: Lens shading and black level fixes, OV9734 tu | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:27 | Shakeel Butt <shakeel.butt@linux.dev> | Re: [PATCH 0/3] kernfs: list directories without kernfs_rwsem | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:32 | Christian Brauner <brauner@kernel.org> | Re: [PATCH 0/2] kernfs: fix two races in __kernfs_new_node() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:35 | Hungyu Lin <dennylin0707@gmail.com> | [PATCH 0/2] proc: restrict access to /proc/<pid>/timers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:35 | Hungyu Lin <dennylin0707@gmail.com> | [PATCH 1/2] proc: restrict access to /proc/<pid>/timers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:35 | Hungyu Lin <dennylin0707@gmail.com> | [PATCH 2/2] proc: stop the timers file at a privileged execve() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:41 | Hungyu Lin <dennylin0707@gmail.com> | [PATCH v4 0/2] filelock: don't hand out a delegation that was just recalle | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:41 | Hungyu Lin <dennylin0707@gmail.com> | [PATCH v4 1/2] filelock: don't hand out a delegation that was just recalle | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:41 | Hungyu Lin <dennylin0707@gmail.com> | [PATCH v4 2/2] filelock: add a tracepoint for refused delegations | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 0/7] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 1/7] drm/gem: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 2/7] dma-buf: Add some cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 3/7] drm/gem: Use cleanup helpers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | J |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 4/7] drm/client: Use cleanup helpers | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 5/7] drm/prime: drm_gem_prime_mmap() cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 6/7] drm/prime: drm_gem_prime_handle_to_dmabuf() cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:42 | Rob Clark <robin.clark@oss.qualcomm.com> | [PATCH v3 7/7] drm/prime: drm_gem_prime_fd_to_handle() cleanup | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:51 | Joanne Koong <joannelkoong@gmail.com> | Re: [PATCH 2/2] iomap: move optional ioend initialization to the core | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:53 | Christian Brauner <brauner@kernel.org> | Re: [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:54 | Christian Brauner <brauner@kernel.org> | Re: [PATCH v2] iomap: only poll direct I/O that is a single bio | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:57 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] splice: clamp an over-reported sendmsg result in splice_to_soc | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-10T23:59 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] kernfs: don't take a failed id allocation for a wrap | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:05 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] iomap: cap DIO reads at the last block of the file | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:05 | Linus Torvalds <torvalds@linux-foundation.org> | Re: [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:10 | Christian Brauner <brauner@kernel.org> | Re: [PATCH] namespace: clear DCACHE_MOUNTED on live cant_mount dentries | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:20 | Jeff Xu <jeffxu@chromium.org> | [PATCH v3 0/2] mm: kasan: skip KASAN for GFP_HIGHUSER | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:20 | Jeff Xu <jeffxu@chromium.org> | [PATCH v3 1/2] mm: kasan: skip KASAN for GFP_HIGHUSER | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:20 | Jeff Xu <jeffxu@chromium.org> | [PATCH v3 2/2] mm/kasan/kunit: add page_alloc_skip_kasan test | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:22 | Christian Brauner <brauner@kernel.org> | Re: [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T00:50 | Linus Torvalds <torvalds@linux-foundation.org> | Re: [PATCH 00/32] readdir: copy directory entries from a kernel buffer | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 00/11] hfsplus/hfs: convert regular file I/O to iomap | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 01/11] iomap: add iomap_dio_end_io() helper | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 02/11] iomap: add iomap_dio_fallback_buffered_write() helper | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 03/11] hfsplus: move file related operations to file.c | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 04/11] hfsplus: rework hfsplus_get_block() logic | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 05/11] hfsplus: return -EIO from hfsplus_map_extent() if no exte | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 06/11] hfsplus: convert regular file I/O to iomap | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 07/11] hfs: don't flush mdb_work from hfs_file_fsync() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 08/11] hfs: move file related operations to file.c | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 09/11] hfs: rework hfs_get_block() logic | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 10/11] hfs: return -EIO from hfs_map_extent() if no extent cover | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:06 | Viacheslav Dubeyko <slava@dubeyko.com> | [PATCH v6 11/11] hfs: convert regular file I/O to iomap | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:16 | bluez.test.bot@gmail.com | RE: [BlueZ,v4,1/4] shared/bap: Remove broadcast sink PACs in bt_bap_remove | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-11T01:16 | bluez.test.bot@gmail.com | RE: [BlueZ,v2] a2dp: Don't suspend a sink stream on our own | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-11T01:28 | Xiao Yao <xiaokeqinhealth@126.com> | [PATCH BlueZ v2] device: Fix att_connect_cb error on ECONNABORTED | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:30 | Arun Raghavan <arun@arunraghavan.net> | Re: [PATCH BlueZ] asha: Unregister endpoint when removing device | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 0/8] kallsyms: Add KALLSYMS_QUERY_BY_NAME and KALLSYMS_QUERY_BY_ | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 1/8] Documentation: ioctl-number: Add PROCFS_IOCTL_MAGIC range 0 | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 2/8] module: Add module_kallsyms_query_name() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 3/8] bpf: Add bpf_kallsyms_query_name() | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 4/8] kallsyms: Add KALLSYMS_QUERY_BY_NAME ioctl to /proc/kallsym | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 5/8] kallsyms: Add KALLSYMS_QUERY_BY_ADDR ioctl to /proc/kallsym | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 6/8] docs/procfs: Document KALLSYMS_QUERY_* ioctls on /proc/kall | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 7/8] tools: Copy KALLSYMS_QUERY_* definitions to linux/fs.h | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:32 | Samuel Wu <wusamuel@google.com> | [PATCH v5 8/8] selftests/proc: Add KALLSYMS_QUERY_* ioctl tests | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
| 12-11T01:40 | bluez.test.bot@gmail.com | RE: Preserve AVRCP across A2DP role changes | 订阅/无关 | 否 | bot/自动审流量（sashiko·patchwork·b4） | I |
| 12-11T01:49 | Alison Schofield <alison.schofield@intel.com> | Re: [PATCH] fs/dax: do not replace existing shared DAX entry on read fault | 订阅/无关 | 否 | 订阅列表流量（非我方补丁） | I |
