---
name: "upstream-kernel-style"
description: "内核补丁投递的「人话、不冗余、不泄漏产品/平台名、不加无用东西」风格门（判据源头 = Konrad Dybcio 2026-12-01 原话）。写/改 commit message、cover letter、准备外发前自查，以及对在飞系列做风格审计时使用。触发词：too verbose、irrelevant、产品名泄漏、AI 腔、commit message 太长。机器检查 = scripts/msg-style-check.py。"
version: 1
created: "2026-12-01"
updated: "2026-12-01"
---
## When to Use
写或改任何要发往内核邮件列表的 commit message / cover letter 时；
reviewer 批「too verbose / irrelevant / is it AI created?」时；
在通用驱动代码里想写板名/机型/SoC 名时。**背景与权限澄清**：Konrad 对「建设性投递」本身是许可的
（见 `reports/upstream-watch-20261201.md`），他反对的只有两件事——AI 式啰唆、在通用代码里塞产品/平台特例。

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

### 3. 禁用词/句式表（AI 腔与自夸，机器检查见 scripts/msg-style-check.py）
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

### 6. 本项目真实正/反例
| 例 | 出处 | 要点 |
|---|---|---|
| 反例（啰唆） | `reports/upstream-verbosity-targets-20261130.md` | `phoc!820` 3368 字符/82 行/3 个 `##` 被点名「less verbose (is it AI created?)」；`phosh!2013` 3934 字符被批「reading the blurp takes a lot of time」——数量级超标（20–23×维护者中位） |
| 反例（AI boilerplate） | `reports/upstream-issues-mining-20261130.md` | 「continue without AI, this is too verbose… don't want to talk to AI」；v2 记录「Remove the AI boilerplate」——AI 段落要删，不是要改写 |
| 正例（简洁） | `reports/upstream-readiness-audit-20261201.md` 及 phosh 三仓统计（同 `upstream-verbosity-targets-20261130.md` §0） | merged 描述常态 = 4 行 / ~186 字符；我们合格件 = why + 复用 API + 测试结果三段式，无标题模板 |

## 投前机器自查
```bash
scripts/msg-style-check.py <file.patch>          # 单补丁
scripts/msg-style-check.py patches/upstream/<dir>/   # 整系列
scripts/msg-style-check.py --selftest            # 内置 5 例
```
退出码：0 = 绿；1 = 有判红项；2 = 仅判 warn。判红必须改完再投，warn 逐条人工裁决。

## 定期抽检 cadence（2026-12-01 立）

- **频率**：每次「在飞系列」有新 review/拒信/撞车事件后，以及每轮查漏补缺轮收尾时，跑一次抽检；
  长期无事件则**每 7 天**例行一次。
- **命令**：
  ```bash
  timeout -k 5 60 python3 scripts/style-calibration.py collect --from-local   # 离线，仓内证据
  timeout -k 5 300 python3 scripts/style-calibration.py report --top 5 --out reports/style-calibration-<date>.md
  python3 scripts/style-calibration.py --selftest   # 改过分类规则后必跑
  ```
- **台账** = `versions/style-calibration.tsv`（date/source/reviewer/category/my_snippet/rule/status）。
  **判据：新批评 24 h 内进台账**（source 列必须指回可核文件:行或 MID）；
  **同 category 重复 ≥2 次必须升级**成 `scripts/msg-style-check.py` 机检规则或本技能硬线，
  不能只留人工判据。
- 联网抽检（lore t.mbox.gz）失败时降级为 `--from-local`，降级记录写进当日报告，不算阻塞。

## 外发收尾
发完按 `AGENTS.md` 外发策略报备（MID/链接/日志/lore 复核写进对应 `SENT.md`）；
被批 verbose 后重发时，cover 里加一行 `interdiff` 说明删了什么。
