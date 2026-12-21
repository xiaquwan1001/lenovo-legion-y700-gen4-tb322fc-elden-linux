# r71 / lane c — 真人审阅者「AI 辅助回复」风格矩阵 + 本轮回信草稿

> 2026-12-09（第七十一轮 lane c，mail-io）。**零外发**：未发任何邮件、未贴任何 GitLab note；
> `versions/send-log.tsv` sha 未变（门禁 `common/零实发` 已核）。只读面 = USTC IMAP（`BODY.PEEK`）、
> 只读 GitLab API（`PRIVATE-TOKEN` 从 `~/.config/pi-auto/tokens.env` 读取，**不落任何文件**）。
> 判据来源 = 本机信箱原文 + fd.o API note 原文 + 仓内既有取证报告；每条给指针，无指针的不写。

## 0. 一页读数

| 项 | 读数 |
|---|---|
| 覆盖真人 | **7**（Konrad Dybcio / Krzysztof Kozlowski / Luiz Augusto von Dentz / Guido Günther / Fred Funk / Mis012 / RAOF），未覆盖 4 人逐条给原因（§4） |
| 本轮真人新信 | **2**：Konrad `2026-12-09T10:50:08Z`（USTC 信箱 seq 11915，MID `<508c4ad6-5582-43a3-8d44-ed514d4bbc08@oss.qualcomm.com>`）；agx `2026-12-09T09:08:34Z`（GitLab note `3842962`） |
| 已发判定 | Fred Funk 那封**已于 2026-12-09T06:02:06Z 由用户发出**（note `3842658`，正文 = `out/wayland-343-20261209/reply-fredfunk.txt`，仅硬折行差异）⇒ 本轮**不改写、不再发** |
| 本轮草稿 | **2** 封落盘（guido / konrad-conditional），均 `msg-style-check.py --reply` **GREEN** |
| 收尾 ack 判定 | **Konrad 那封不回**（理由 §2.1）；备而不发的 ≤4 行版本留在 `out/mail-r71/konrad-ack/` |
| 实发 | **0** |

## 1. 矩阵（一个真人一行）

| 角色 / 在跟线程 | 硬门三件态度（AI 披露 / 可复现证据 / 逐条回应） | 自己写过的风格信号（行数·问候·引用·谢谢） | 明确给过我方的格式意见（逐字） | 我方该守的机械规则 | 证据指针 |
|---|---|---|---|---|---|
| **Konrad Dybcio** — `drm/msm` + qcom DTS 主审；在跟：`sm8750-lenovo-elden` camera PMIC（v1）、wcn7861、GMU/DP 系列 | 披露：**默许但不喜欢啰嗦**——他要的是「按数据调过的模型」，不是免责段落；证据：他对我们带披露的 06:04Z 回信只答「Good, thank you」，未要求删披露行。证据：要求把「实测分位」当论据（他自己引用 10k 封语料统计） | 自有正文中位 **4 行 / 123 字符**、p90 10 行；**0 封**问候开场、**0 处** meta 套话、**0 封**顶部回复、**100% interleaved**（n=139 封）。本轮 ack 全文 2 行：「Good, thank you. …」+ 签名 `Konrad`，无问候、无引用 | 「**Your LLM keeps generating overly chatty comments again and again. Please tune it.** I don't know, grab last 10_000 messages from LKML and ask it to follow the style and keep that as a skill/memory.」(2026-12-08)；「**Don't write anyhting that isn't directly relevant.** … **Don't add anything that isn't actually useful.**」(2026-12-01) | R7 自有正文 ≤12 行；R8 无问候；R9 无 meta/客套；R10 逐段交错；R11 注释块 ≤2 行；commit message ≤20 行 / ≤75 列；驱动里禁产品名 | `<508c4ad6-5582-43a3-8d44-ed514d4bbc08@oss.qualcomm.com>`；`reports/konrad-lkml-style-r61-20261208.md:96-101`；`~/.pi/agent/skills/software-development/upstream-kernel-style/SKILL.md` §1/§7 |
| **Krzysztof Kozlowski** — devicetree/binding 主审；在跟：`wcn7861-bt` binding（v2/v4/v5） | 披露：**没有表态**（该线程我们没带披露）；证据：他两次要求「只发代码 + 理由」，v5 单补丁至今无披露行（`reports/wcn7861-krzysztof-thread-r70-20261209.md` §5.2 残留 A）。证据：他要「可核坐标」（diff 行 / message 行），不要叙述 | 3 封回复形状一致：**引用被答句 → 1–3 段 → `Best regards, Krzysztof`**；段均 1–2 行；不寒暄、不解释流程、不写「以后会」。K-3 全文 4 行 | 「**Drop this part, irrelevant.**」「**Do not put to commit msgs obvious things**, like that you built some C code or run completely standard and expected process like checking bindings with dtschema.」(K-1)；「**Same comments as before.**」「**Why are you adding to commit msg obvious build commands?**」(K-3)；「you were told multiple times you send too many versions the same day」(K-2) | 回信走 R10 交错 + `In-Reply-To` 指他那一封；**不写构建/测试命令叙述**（R3 机检）；同系列每 UTC 日只一版（`scripts/send-rate.py`）；「Same comments」= 逐条给关闭坐标 | `<cdf8bf24-de60-47d8-ba6c-2d84a4eabe17@kernel.org>`、`<aaf06f08-845e-4db1-b73d-cfa853d456c8@kernel.org>`、`<20261209-manipulative-cinnamon-lizard-0afd8c@quoll>`；`reports/wcn7861-krzysztof-thread-r70-20261209.md` §2/§3 |
| **Luiz Augusto von Dentz** — BlueZ/`net/bluetooth` 主审；在跟：`wcn7861-bt` v4/v5 | 披露：**无表态**（他那封只有一句 + 一个链接）；证据：他把「该改什么」外包给 sashiko 报告链接，等于要求证据可点开 | 3 行自有正文：一句「Sashiko flagged a couple of problems with this one:」+ 空行 + 一条 URL；**无问候、无致谢、无引用回复**，签名是 `-- ` + `Luiz Augusto von Dentz`（Gmail 风格）。引用方式是**整封 bottom-quote 后再答**（不是顶部回复） | 无格式指令，只有一条内容指令（逐字）：「**Sashiko flagged a couple of problems with this one:**\n\nhttps://sashiko.dev/#/patchset/20261207052222.211349-1-xiaqinghuan%40mail.ustc.edu.cn」 | 回他只答「他那句指向的问题怎么关」，不复述补丁；≤12 行；引用块保留在答句上方（他的阅读顺序）；bot 结论要**先说哪几条成立/不成立** | `<CABBYNZKHtV2cmnQLw=JUZQf9FVt2d3sBQp79J3kcxBja3RP2Ow@mail.gmail.com>`（IMAP seq 11277，`2026-12-07T20:27:54-0500`）；`reports/comm-lane-r63-20261208.md:36` |
| **Guido Günther (@agx)** — wayland-protocols / phosh / phoc；在跟：**#343 navigation intent**（note `3842962` 现等我们答）、phosh 面 `!2013` | 披露：**协议仓未反对**（我方 #343 8 条 note 中 5 条带披露行、3 条是 1 行短答；他继续技术讨论、未提 AI）；但 **phosh 仓有硬政策**：人必须能完全解释提交内容、`Assisted-by:` 一行、删冗余。证据：他要「答案先行 + 短」——他的回复全是 1–2 段直答 + 一个直问句 | 回复 3–8 行、**引用 `>` 后逐段答**（`3828383` 用嵌套引用拆我方一句）；**无问候**（直接 @ 人或直接否定句）；不用「谢谢」；反复用疑问句推进（「why wouldn't it…」「would we have…」）。`3828425` 全文 2 行：指出链接 404 + 「I don't think they're super useful」 | 「**@xuqianhui1001 you need to really put a human in the loop and cut down on on the noise** on these in your issues and pull requests, **take inspiration from existing ones** … **reading the blurp takes a lot of time**. You'd also be better off **asking *first*** where these things should go」(phosh `!2013`, 2026-11-30T06:51:23Z)；「**I don't think the gesture itself should be part of the protocol at all.** … The protocol should just express the intend "go forward", "go backward".」(note `3818251`) | 问题**先答后问**：第一行就是答案（R8/R10）；一段只答一个问题；不夹带实现细节；issue/MR 描述 ≤1200 字符（技能 upstream-pr-etiquette §1-4）；披露用一行 `Assisted-by:`/尾句，不写免责段 | note `3818251`、`3828435`、`3828425`、`3842962`；`archive/20261219-reports-old/upstream-verbosity-targets-20261130.md:290`；`reports/d10-monitor-r69-20261209.md:64` |
| **Fred Funk (@FredFunk)** — KDE/KWin Plasma Mobile 开发者；在跟：**#343** 合作方 | 披露：**未反对**（我方案 `3842658` 带「Drafted with an AI assistant」；他未再回） | 1 封 note：3 段、无问候、无签名；第一段就贴自己 kwin MR 链接（证据先行）；末句给承诺「I'd be happy to collaborate and work an example implementation in kwin.」 | 无格式意见，只有内容承诺（逐字）：「It would be nice if the protocol would provide live feedback, so that apps can animate the back/forward gesture while you're swiping it.」 | 回他 = 「给结论 + 给落点（note 编号）+ 给下一步在哪个仓起草」；≤12 行；**不再追发第二封**（§3.5） | note `3841524`（`2026-12-08T20:18:36Z`）；我方答 note `3842658`；`out/wayland-343-20261209/reply-fredfunk.txt` |
| **Mis012** — android_translation_layer 维护者（`access_level 50`，能 merge）；在跟：ATL `!368`（libandroid `AKeyEvent_getAction`/`AInputEvent_getDeviceId`） | 披露：**未表态**（我方 `4421398970` 带「written by me, reviewed by my coding agent (pi)」，他未再回）；证据：他自己用 `backtick` 给精确机制名（`LINKER_DIE_AT_RUNTIME=`），等于要求对方按同一精度回答 | 1 行正文、**无问候、无签名、无谢谢**；用 `` ` `` 标代码标识符；句式 = 陈述句给既有机制（「exists, which installs stubs so the program only crashes if it actually tries to use those functions」） | 无显式格式意见；行为信号 = **只回最小信息**（一句话推翻我方前提，不解释） | 回他：先承认他对的机制，再给「机制 ≠ API」的可核证据（文件:行）；一句一断言；不写长辩护 | note `4418760836`（`2026-12-07T18:43:23Z`）；`reports/atl-368-review-r59-20261208.md:140`；`out/atl-gap-r69/mr368-notes.json` |
| **RAOF（Christopher James Halse Rogers）** — Mir/wayland-protocols 常驻评审；在跟：**#343** | 披露：未表态；证据：他要求「先读已有件」——第一封就指向 `!526` | 3–4 段、**逐段引用后答**（`3828383` 把被否的那句原文引回来再打）；会连问 2–3 个直问句；无问候、无致谢 | 「**Why do we need to involve the compositor here?**」「It's not clear to me why this even needs to be tied to toplevel rather than delivered to whichever client has focus」(note `3821031`) | 同一设计问题被问第二次时，**引用原句 + 给场景而不是给主张**；答案要能同时覆盖「触摸屏坐标同空间、client 本可自己解析」这条反对 | note `3821031`、`3828383`；`archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md` |

## 2. 逐人判读（为什么规则长这样）

### 2.1 Konrad Dybcio —— 本轮那封 ack：**不回**

- 原文（seq 11915，`Date: Wed, 9 Dec 2026 11:50:08 +0100` = 10:50Z，`In-Reply-To: <179679625835.4019180.14963105166187788552@mail.ustc.edu.cn>`）：
  > Good, thank you. Your contributions are very welcome, but
  > the untuned model was difficult to work with.
  >
  > Konrad
- 判 **不回**，三条理由：
  1. **他没有问任何问题**：全文是「确认 + 欢迎 + 一句结论」，属收尾 ack。回一句「谢谢/知道了」正是 R9b 判红的那类整行客套（人类回复里 4.6%，我们曾 50%）。
  2. **他关心的事实已在上一封给全**（10k 封语料、分位、四条硬线），并且已经**落进机检**（`msg-style-check.py --reply` R7–R10 + 技能 §7）——再复述一遍就是「again and again」的 chatty 形态，正是他 12-08 点名的那件事。
  3. **他本人的分布里 `0` 封以问候开场**：即便要回，也只能是 ≤4 行、无问候、无客套、只给新事实。备件在 `out/mail-r71/konrad-ack/reply-conditional.txt`（4 行，GREEN），**未发**。
- 什么情况下才回：他再提问、或 v6 的 patch 需要他重看时（那时回信带的是 diff 坐标，不是客套）。
- 证据指针：`out/mail-r71/konrad-ack/meta.txt`、`reports/konrad-lkml-style-r61-20261208.md:96-101`、`out/mail-20261209/reply-konrad/reply.txt`（我方 06:04Z 那封，已被他 ack）。

### 2.2 Krzysztof Kozlowski —— 判据是「逐条给关闭坐标」，不是「解释我们改了流程」

他在 12-05 与 12-09 三次说同一件事：删无关段、别写构建命令、同系列别一天多版。r70 已把三条做成可核关闭表
（`reports/wcn7861-krzysztof-thread-r70-20261209.md` §2 第三列，逐条指到 diff 行/正文行）。
落进机检的只有一条：R3（`dt_binding_check|checkpatch|dtbs_check … passes` → WARN），依据是他的 K-1 ②。
**未落机检的一条**（本轮记录）：他要求 message 里不写「我跑了什么流程」的自我叙述——这条目前靠人读，因为无法机械区分。

### 2.3 Luiz von Dentz —— 他的回信形状 = 「一句话 + 一个链接」，禁止长辩护

我方 wcn7861 v4 被 sashiko 打了 3 条 `[Medium]`，他的全部指令就是那句 + 链接。回他的正确形状 =
先说哪几条成立/不成立（逐条给坐标），再给 v5 的处置，**不要复述补丁做了什么**。
证据指针：`reports/comm-lane-r63-20261208.md:36`、IMAP seq 11277 原文。

### 2.4 Guido Günther —— 协议仓与 phosh 仓两套口径，不能串

- **协议仓（#343）**：他只要设计与「为什么不能更简单」。我方 8 条 note 里 5 条带披露行（另 3 条是 1 行短答），他从未反对 ⇒ 披露按「一行、放尾句」即可（本轮草稿最后一行）。
  长度上他自己给过反面教材：我们 `3831233` 那封 21 行（LKML 人类回复 p90 = 22 行），他之后两条 note 都只回 1–3 段 -
  ⇒ 本轮草稿压到 12 行（p75）。
- **phosh 仓**：政策是硬的（`phosh#1353` → codeberg `phosh-dev-site` PR 15）：`Assisted-by:` 一行、人必须能完全解释、删冗余。
- 他问 GU 的两个问题（前缀 `xdg_`/`wp_`、per-surface vs per-toplevel）**至今未答**（note `3831233` 提出，`3828425`/`3828435`/`3842962` 都绕开了）⇒ 本轮草稿末段用一行重提，不加压、不催。

### 2.5 Fred Funk —— **已发**，不再追发

- 已发证据：note `3842658`（`2026-12-09T06:02:06.070Z`，author `xuqianhui`），正文与 `out/wayland-343-20261209/reply-fredfunk.txt`
  **逐字相同**（仅硬折行差异，脚本比对）；用户侧记账见 `TASKS/HUMAN.md:66`（H28「✅ 你已发」）。
- 下一封的必要性判断：**不需要**。他的手势问题已在 `3842658` 得到回答（手势/进度留合成器、可用性中段判定、
  逐帧进度出范围、kwin 侧另案一起起草），他也没有再问；再发一封只会踩「把同一件事说两遍」和 R9。
  触发再联系的条件（写进 STATUS）＝ ① 他回帖提出 kwin 侧具体需求；② Draft MR 开出来后需要他在 KWin 侧验证。

### 2.6 Mis012 —— 一句话推翻我方前提，回答必须同精度

note `4418760836` 用 1 行指出 `LINKER_DIE_AT_RUNTIME=` 已能装 stub。我方 `4421398970` 的答法是「承认 +
给两处不可达的行级证据 + 说明机制不是 API」，9 行 1133 字符 —— 这是本项目唯一一次「按他的精度答完」的样本，
可当模板用。证据指针：`out/atl-368-r59/readback-notes.json`。

### 2.7 RAOF —— 与 agx 同一条反对线，答 agx 时要顺带关掉他的问题

`3828383` 的「Clients can already handle gestures like these on their own surfaces … Why do we need to involve the
compositor here?」与 agx `3842962` 的「why wouldn't it track the gesture too」是**同一个疑问的两面**。
本轮草稿因此用「保留边缘（reserved edge）由合成器判定 + 应用本可自己跟踪的表面则不需要协议」两句同时关掉两条线。

## 3. 机械规则落点（矩阵第 5 列的出处）

| 规则 | 判据来源 | 机检/文档落点 |
|---|---|---|
| 回信 ≤12 自有正文（硬停 22） | LKML 10,000 封人类回复 p75/p90 | `scripts/msg-style-check.py --reply` R7 |
| 无问候开场 | 人类 15% | 同上 R8 |
| 无 meta/客套（`hope this helps`/`let me know`/`happy to`…） | 人类 4.6%，我们曾 50% | 同上 R9/R9b |
| 逐段交错，不顶部回复 | 人类 1.7% 顶部回复 | 同上 R10 |
| 注释块 ≤2 行（带寄存器值才放宽） | 人类注释块中位 1 行、61% ≤2 | 技能 §7 R11；`msg-style-check.py` R1（阈值 .c ≥5 / .dts ≥4） |
| 披露一行、不写免责段 | 人类 1.3/1000 封 vs 我们 150/1000 | 技能 §7「AI disclosure」+ 本轮草稿末行 |
| 同系列每 UTC 日一版 | Krzysztof K-2、Marcel 点名 | `scripts/send-rate.py` |
| 通用驱动禁产品名 | Konrad 12-01 逐字 | `msg-style-check.py` PRODUCT_NAMES 判红 |
| issue/MR 描述 ≤1200 字符 / ≤30 行 | phosh merged 中位 95–189 字符 | 技能 upstream-pr-etiquette §1-4、§2.1 |

## 4. 未覆盖的人 + 为什么

| 人 | 为什么没进矩阵 | 现有指针（下次取证从这开始） |
|---|---|---|
| **Dmitry Baryshkov** | 仓内对他的「格式意见」只有二手转述（「注释该进 commit message」，2026-11-11），没有逐字原文可核 ⇒ 按本报告纪律（每条要指针）不写成行 | `reports/主机侧-B17-20261117.md:47`；下次取证 = `mailctl.py --account ustc inbox --days 60` 逐封筛 `dmitry.baryshkov` |
| **Marcel Holtmann** | 他只出现过「版本频率」这一条（nt36536-ts 一天 v1–v5），且该句是**旁证转述**（`patchwork 15045552` comments），不是本机原文 | `reports/mail-style-audit-20261208.md` §5 末行；`archive/20261219-reports-old/upstream-status-refresh-20261204.md:30` |
| **Loic Poulain** | 只一轮问答（wcn7861 `2/2` fallback），他没问题格式意见，也没有第二封 ⇒ 风格样本不足 3 封，写了就是编 | `out/mail-20261209/reply-loic/reply.txt`（我方答）、`TASKS/HUMAN.md:64`（H21 已发） |
| **Rob Clark** | 仓内只有「他合入了什么」的记录，没有他对我方文字的意见 | `archive/20261219-reports-old/mail-lists-subscription-20261013.md:86` |

## 5. 本轮产物与复现命令（全部只读）

```bash
# 1) Konrad 那封原文（BODY.PEEK，不置 \Seen）
python3 scripts/mailctl.py --account ustc show 11915 | sed -n '/^Subject:/,$p' | tail -12

# 2) #343 note 列表（token 从既有通道读，不落盘）
set -a; . ~/.config/pi-auto/tokens.env; set +a
curl -s -H "PRIVATE-TOKEN: ${GITLAB_TOKEN_FREEDESKTOP}" \
  'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343/notes?per_page=100&sort=asc' \
  | python3 -c 'import json,sys; [print(n["id"],n["created_at"],n["author"]["username"]) for n in json.load(sys.stdin)]'

# 3) 草稿自检
python3 scripts/msg-style-check.py --reply out/mail-r71/wayland343-guido/reply.txt        # GREEN 12 行
python3 scripts/msg-style-check.py --reply out/mail-r71/konrad-ack/reply-conditional.txt  # GREEN 4 行

# 4) 零实发
sha256sum -c .pi/plans/2026-12-09-第七十一轮/sendlog.sha
```

## 6. 边界与残余风险

1. **零实发**：本轮只读写信箱（`BODY.PEEK`）与只读 GitLab API；两个草稿都停在 `out/`。
2. **已发/未发判定靠两处交叉**：note `3842658` 的 author+时间+正文比对，与 `TASKS/HUMAN.md:66` 的用户记账；
   `versions/send-log.tsv` 不记 GitLab note，所以**不能**用它反证「没发」。
3. `[未核实]` agx 的对「前缀 / per-surface vs per-toplevel」的沉默是否等于回避：他只回了设计与链接问题，
   也可能是在等 toolkits 意见（他 11-30 说过「wait for some more feedback」）⇒ 草稿末段只重提、不催。
4. `[未核实]` Fred Funk 是否读到我方 `3842658`：GitLab 无已读回执，只能等他回帖。
5. `[口径差异，不影响判定]` 派单写 agx 那封为 `09:08:37Z`，fd.o API 的 `created_at` 是 `2026-12-09T09:08:34.369Z`
   （差 3 s = 通知/入库时刻 vs 创建时刻），本报告一律用 API 值；证据查询按 note id `3842962` 最稳。
6. 披露口径按人分：协议仓（fd.o/GNOME）= 一行尾句；内核邮件列表 = 技能 §7 那一句。
   **代写正文 ≠ 可投递**：两封草稿都需用户按批放行后才发（`out/mail-r71/STATUS.tsv` 已列）。
