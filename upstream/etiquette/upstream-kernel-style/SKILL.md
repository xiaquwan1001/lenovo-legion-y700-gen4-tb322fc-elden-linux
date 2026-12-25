---
name: "upstream-kernel-style"
description: "内核补丁 commit message/cover letter/回信风格门：人话、不冗余、不泄漏产品名、不加无用东西、不像 chatbot 附和（Konrad Dybcio + Marco Giunta 判据），含机器检查。"
version: 4
created: "2026-12-01"
updated: "2026-12-25"
---
## 触发词

触发词：too verbose、chatty、irrelevant、产品名泄漏、AI 腔、commit message 太长、回信太长、
parroting、复述对方原话、"you're right"、chatbot、validating its user、只表态不改代码。
机器检查命令统一列在文末「投前机器自查」。

## When to Use
写或改任何要发往内核邮件列表的 commit message / cover letter 时；
reviewer 批「too verbose / irrelevant / is it AI created?」时；
在通用驱动代码里想写板名/机型/SoC 名时。**背景与权限澄清**：Konrad 对「建设性投递」本身是许可的，
他反对的只有两件事——AI 式啰唆、在通用代码里塞产品/平台特例。

> **统一门禁（2026-12-18 起）**：投前跑 `upstream-gate check --draft <patch> --channel kernel-mail --kind patch`
> （或 `--kind cover/reply`），它已包装本技能的 `msg-style-check.py` / `mail-style-audit.py`。
> AI 披露总口径 = `upstream-pr-etiquette` §4；外发通道/归档 = `upstream-mail-ustc`。

## 判据源头（逐字，2026-12-01）
> Please re-read all of the above and replace it all with something more human consumable.
> Don't write anyhting that isn't directly relevant.
> Don't write something product (Redmi) specific in sensor specific code.
> Don't write something platfrom (RPi) specific in sensor specific code.
> Don't add anything that isn't actually useful.

## Procedure

### 1. commit message 形状（硬线）
```
<subsystem>: <一句话，做什么>（≤ 75 字符，祈使句，不加句号）

<为什么。≤ 3 句：问题是什么 → 为什么这样修 → 有何取舍>

<实测数字/证据：寄存器值、示波/日志行、前后对比；没有数字就写复现命令，≥1 行>

<trailer：Signed-off-by / Fixes / Cc / Assisted-by（按 AI 披露纪律）>
```
- **总行数**（`Subject:` 之后到 `---` 之前）：单补丁 ≤ **20 行**；修复类 ≤ 12 行更好。
- **行长 ≤ 75**；段落 ≤ 3；禁空段。
- 每一句都要能回答「删掉这句，reviewer 会缺什么信息？」——答不出就删。
- 数字优先：有寄存器/延迟/字节量就写数字，不写「significantly improves」。

### 2. cover letter
- **默认不写 cover letter**：单补丁系列不需要（内容写进 commit message 即可）。
- 多补丁系列 cover ≤ **30 行**，且只含三样：整个系列做什么、各补丁一句分工、
  `interdiff`/版本变更（≤ 5 条，只留影响 reviewer 阅读顺序的）。
- 禁在 cover 里复述每枚补丁的 commit message。

### 3. 禁用词/句式表（AI 腔与自夸，机检 = `msg-style-check.py`）
| 级别 | 词/句式 |
|---|---|
| 判红 | `aims to`、`it is worth noting`、`comprehensive`、`robust`、`seamlessly`、`we are excited`、`leverage`、`delve`、`In order to`（改 `to`）、`Note that`、`This patch` 开头（主语用 subsystem）、`This commit`、`enhance`、`various`、`utilize` |
| 判红（结构） | `####` 四级标题、任何 markdown 表格行（`|…|`）、emoji、`## Problem/## Root cause/## Solution` 模板段、结尾重复 summary 的「总结段」、Changes in vN 列表里无信息量的「misc fixes/cleanups」 |
| 判 warn | 形容词断言不带数字（significant(ly)、greatly、improve、optimize、better、modern、clean up）连续 ≥ 2 处且无实测行 |

### 4. 产品/平台泄漏规则（判据 = Dybcio 第 3/4 句）
- **`drivers/**` 里的通用驱动**（sensor/phy/usb/sound/codec/iio/regulator 类）：不得出现
  板名/机型名/整机厂商名/SoC 名作为**行为分支**——`Redmi`、`Xiaomi`、`Lenovo`、`Y700`、`elden`、
  `TB322FC`、`RPi`/`Raspberry Pi`、`OnePlus`、`annibale` 等一律不许出现在驱动逻辑、注释、printk 里。
- **合理位置只有两处**：`compatible` 字符串表（`of_device_id`/`i2c_device_id`）与 board 级 DTS/bindings
  （`arch/*/boot/dts/**`、`Documentation/devicetree/bindings/**`）。binding 里出现板名是合理的。
- **确实需要按硬件变体区分时**，正确做法 = 通用属性（`device_property_read_*`）或上游已有的
  quirk/revision 机制（如 `of_machine_is_compatible` 仅限确有先例处），从 DT 数据里读，不在代码里写死名字。
- 反问句自查：「如果明天这驱动跑在另一块板上，这个 if/注释还成立吗？」不成立 = 泄漏。

### 5. 「不加无用东西」（判据 = Dybcio 第 5 句）
新增以下任何一项，必须在 commit message 里有一行回答**「谁用它」**，答不出就不加：
新导出符号（`EXPORT_SYMBOL*`）、新 Kconfig 选项、新 debugfs/procfs 节点、新 module_param、
新头文件宏、成段的「背景科普」注释。禁 speculative scaffolding（「以后可能用到」不是理由）。

### 6. 本项目正/反例
GNOME 域（phoc/phosh）的啰唆反例与合格件三段式统计见 `upstream-pr-etiquette`「When to Use」触发证据；
内核域按 §7 的长度统计硬线执行。

## 7. Length and tone hard lines (measured on LKML, 2026-12-08)

Trigger: Konrad, 2026-12-08 — "Your LLM keeps generating overly chatty comments again
and again. Please tune it. grab last 10_000 messages from LKML and ask it to follow the
style". The numbers below replace impressions; every rule names the statistic behind it.

Corpus: 10,000 consecutive LKML messages, 2026-12-04 04:55 .. 2026-12-08 03:33 UTC, cut
from 21,208 fetched messages (lore.kernel.org `?q=d:...&x=m`, dedup by Message-ID).
Groups: human n=9,491, bot (sashiko/lkp/syzbot/kernelci) n=489, ours n=91.
Reproduce: `device/out/konrad-style-tuning-20261208/`（本地运行产物，未入库；tools/lore_mbox.py fetch、
analyze2.py features、percentile.py rank；输出 corpus/stats.json）。

| measure | human | bot | ours |
|---|---|---|---|
| own lines, all msgs (median / p90) | 10 / 35 | 34 / 165 | 10 / 26 |
| own chars, all msgs (median) | 552 | 1,904 | 542 |
| reply own lines (median / p75 / p90) | 7 / 12 / 22 | 33 / 82 / 147 | 10 / 10 / 20 |
| reply own chars (median) | 277 | 1,718 | 418 |
| replies with <= 5 own lines | 35.5% | 1.4% | 50% (n=4) |
| greeting opener in replies | 15.0% | 33.9% | 25% |
| meta phrasing in replies | 4.6% | 0% | 50% (n=4) |
| top-posted replies | 1.7% | 0% | 50% (n=4) |
| added comment block (median / p75 / p90) | 1 / 4 / 7 | 2 / 4 / 8 | 3 / 3 / 3 |
| comment blocks <= 2 lines | 61.2% | 50.5% | 37.5% |
| patch own lines (median) | 14 | 25 | 10 |
| the reviewer who filed this (Konrad Dybcio, n=139) | 4 own lines / 123 chars, p90 10 lines, 0 greeting, 0 meta, 0 top-post, 100% interleaved | | |
| length percentile of cover letters | - | - | p86 median, p95 worst |

Rules, each tied to its statistic:

- **R7 reply length**: <= 12 own lines (human p75), hard stop 22 (p90). 71% of human
  replies are <= 10 lines and the median is 7 lines / 277 chars. A reply that needs more
  than 22 lines is a patch or a cover letter, not a mail.
- **R8 no greeting opener**: 85% of human replies start with content, not `Hi`/`Hello`.
  Delete the opening line; the first line is the answer.
- **R9 no meta phrasing**: `hope this helps`, `let me know`, `feel free`, `happy to`,
  `would you prefer`, `any thoughts?` — 4.6% of human replies, 50% of ours measured.
  Ask the actual question in one sentence instead of inviting feedback.
- **R10 interleave, never top-post**: 1.7% of human replies top-post; per-paragraph
  interleaving is the norm. Quote the sentence being answered, answer below it, no
  closing paragraph after the last quote.
- **R11 comment block length**: <= 2 lines (human median block is 1 line, 61% are <= 2);
  body comments above that only when they carry register values, bit numbers or a
  vendor-documented sequence, and then never restate what the commit message says.
  Inline comment that paraphrases the next two lines of code: delete it.
- **R12 cover letter**: aim at the human patch median (14 own lines). 0/N letter states
  what the series does, one line per patch, what changed since vN; nothing else. Our
  letters sit at p86 of LKML length, the worst at p95 (3,053 chars / 53 lines) — that
  is the "again and again" surface Konrad keeps hitting.
- **AI disclosure**: one sentence near the trailer, not a paragraph（口径见 `upstream-pr-etiquette` §4）。
  Measured word rate for disclosure/meta blocks: humans 1.3 per 1,000 messages, ours 150 per 1,000 —
  a three-line disclosure paragraph is itself the chatty signal being complained about.

Machine check: `msg-style-check.py --reply <file|dir>` (R7-R10; rc 0 green / 2 warn)
alongside the commit-message gate (R1-R6). Quoted examples inside `"..."` or backticks are
not counted as our own phrasing. R7-R10 只管长度与套话，
**回信像不像人写的看 §8**（`mail-style-audit.py`）。

## 8. 回信给人看（2026-12-10，判据 = Marco Giunta 投诉原文）

Trigger: Marco Giunta, 2026-12-10 17:57 +0100，对 aw88461 v3 的三封回信：

> But you clearly replied to me by copy-pasting your agent's output: I can't help but
> notice my *exact* wording parroted back, and the classic LLM "you're right" multiple
> times.  Your replies read like a chatbot validating its user, not an actual human
> engaging with a review.  Please don't treat me like Sashiko.
> ... how you, in your own words, "reviewed every line and checked every claim".

关键事实：那三封回信当时**过了 R7-R10 全部门**（各 10/12/12 行自有正文、无问候开场、
无 "hope this helps"、非顶回）——`msg-style-check.py --reply` 判 GREEN。也就是说
**长度门管不住这件事**：它们短，但短得像 chatbot。§7 管「多长」，本节管「像谁写的」。

判据表（机器判的 M1-M5/M7/M8 由 `mail-style-audit.py` 执行，M6 出人工清单）：

| # | 形态 | 为什么错 | 机检 |
|---|---|---|---|
| M1 | 复述 reviewer 原词（≥ 5 词逐字重合） | 他在给你讲问题，你再讲一遍 = 没听懂或没动手 | RED |
| M2 | `you are right` / `you are correct` 一族 | 说的是「我承认你对」而不是「我改了什么」；删掉零损失 | RED（单次即判） |
| M3 | 感谢/道歉 ≥ 3 次 | 一封里说一次足够；堆叠 = 在演礼貌 | RED |
| M4 | `reviewed every line` / `checked every claim` 这类全称保证 | **无人能核**，而 reviewer 会直接拿这句反问「那怎么没查出来？」 | WARN（无任何可核指针则 RED） |
| M5 | 改动断言 ≥ 2 且 0 个锚点 | 只有表态没有东西可看（commit / 文件:行 / 宏名 / URL 都没有） | RED |
| M6 | reviewer 有 ≥ 2 条待答项，回信 0 编号 0 引用 | 不逐条回答 = 没回答 | WARN + 人工清单 |
| M7 | `understood` / `i'll keep it brief` / `from now on` / `thanks for your patience` | 承诺改流程而不谈代码，是 "validating its user" 的典型句式 | RED（≥ 2） |
| M8 | 回信里写 `commit <本地 sha>` / 贴带时间戳的原始日志行 | reviewer 没有你的本地树，无法 review 本地 commit；原始 dump 是 agent 输出形态（Thinh 2026-12-18 原话：I can't review commits in your local tree … agent output wastes reviewers' time） | RED |

写法（照做就能过门）：

- **披露句写「查了什么」，不写「都查过了」**。反例（我们现在模板里就有一句）：
  "I reviewed every line and checked every claim against the tree" —— 这正是 Marco 逐字引回的那句。
  正例："I checked the I2SEN bit in SYSCTRL against aw88261.h and the ACF dump; the
  whitelist removal is in 0007."
- **逐条编号对答**：reviewer 的 `1./2./3.` 对应我们的 `1./2./3.`，每条给落点（补丁号/commit/文件:行）。
- **附和一次都不写**：直接写「改了什么」；真不同意就说「不采纳，理由是…」。
- **零过程承诺**：不在邮件里谈「以后怎么发」，要谈就把频度写进 cover 的版本变更。
- **落点必须 reviewer 拿得到**：投到列表的补丁编号 / Message-ID / 公开 URL / 上游文件:行；
  **不写本地 commit hash**（reviewer 没有你的树），**不贴带时间戳的日志/kprobe dump**
  （写成一句结论 + 1 行可复现命令或报告路径；要对方 review 代码就投 vN 系列到列表）。

退出码：0 绿 / 1 有判红 / 2 仅 warn 或 M1-M6 因缺 `--thread` 跳过（跳过**不算绿**）。
校准（2026-12-10）：三封被投诉回信 = 旧门 3/3 GREEN、新门 2 红 1 warn；B14 Konrad 回信 = 两门都 GREEN；
2026-12-10 19:30 那封一句话回复（`understood,i'll keep it brief …`）= 新门 RED(M7)。

## 投前机器自查（本技能唯一命令清单）
```bash
S=~/y700-elden/kernel/upstream/scripts
$S/msg-style-check.py <file.patch>                    # 单补丁（commit message，R1–R6）
$S/msg-style-check.py --reply <reply.txt>             # 回信（R7–R10 长度/问候/meta/顶回）
$S/msg-style-check.py <patches/dir>/                  # 整系列
$S/msg-style-check.py --selftest                      # 内置 5 例
$S/mail-style-audit.py --thread <reviewer 原信> <reply.txt>   # M1–M8 + 基座 R7–R10
$S/mail-style-audit.py <回信目录>/                            # 批跑（M2/M7 跨封合计）
$S/mail-style-audit.py --thread <reviewer 原信> --checklist   # 人工清单（不漏项）
$S/mail-style-audit.py --selftest                             # 变异对照（规则承重性）
```
退出码：0 = 绿；1 = 有判红项；2 = 仅判 warn（或缺 `--thread` 跳过，跳过不算绿）。判红必须改完再投，warn 逐条人工裁决。

## 定期抽检 cadence（2026-12-01 立）

- **频率**：每次「在飞系列」有新 review/拒信/撞车事件后，以及每轮查漏补缺轮收尾时，跑一次抽检；
  长期无事件则**每 7 天**例行一次。
- **命令**：
  ```bash
  S=~/y700-elden/kernel/upstream/scripts
  timeout -k 5 60 python3 $S/style-calibration.py collect --from-local   # 离线，仓内证据
  timeout -k 5 300 python3 $S/style-calibration.py report --top 5 \
    --out ~/y700-elden/device/reports/style-calibration-$(date +%Y%m%d).md
  python3 $S/style-calibration.py --selftest   # 改过分类规则后必跑
  ```
- **台账** = `kernel/upstream/versions/style-calibration.tsv`（date/source/reviewer/category/my_snippet/rule/status）。
  **判据：新批评 24 h 内进台账**（source 列必须指回可核文件:行或 MID）；
  **同 category 重复 ≥2 次必须升级**成 `kernel/upstream/scripts/msg-style-check.py` 机检规则或本技能硬线，
  不能只留人工判据。
- 联网抽检（lore t.mbox.gz）失败时降级为 `--from-local`，降级记录写进当日报告，不算阻塞。

## 外发收尾
发完报备（MID/链接/日志/lore 复核写进对应 `SENT.md`）；
被批 verbose 后重发时，cover 里加一行 `interdiff` 说明删了什么。
