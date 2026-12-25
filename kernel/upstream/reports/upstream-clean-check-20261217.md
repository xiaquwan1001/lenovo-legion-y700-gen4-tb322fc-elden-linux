# 干净上游补丁门（upstream-clean-check）— 机制落地（2026-12-17，r127 lane A）

> 用户第 1 项交办：**建立对上游补丁的干净检查机制**。
> 本文 = 定义 → 规则映射、复用清单、正负例读数、真实系列实跑表、已知边界、回退方案。
> 机制件 = `scripts/upstream-clean-check.py`（判据）+ `scripts/send/preflight.sh` 的 **G9**（接线）。
> 原始读数 = `reports/artifacts/r127/UPSTREAM-CLEAN-GATE/01..05*.log`；
> 全量逐目录表 = `out/upstream-clean-gate-20261217/sweep-90.tsv`。

## 0. 结论（一行）

干净口径已变成**可离线机判的门**：`scripts/upstream-clean-check.py`（纯 stdlib、`--series/--patch/--selftest`、
rc 0 绿 / 1 红 / 2 仅 warn 或环境错）27 例自测全过、4 个在飞系列实跑 **3 个 WARN（rc=2）+ 1 个 RED（rc=1，真命中）**、
90 个 `patches/upstream/*` 目录实跑 **85 WARN / 5 RED**；已作为 **G9** 接进 `scripts/send/preflight.sh`
（判红即拒发、叙述项缺项只 warn、`--clean-strict` 可升红、`--no-clean-check` 可一键回退），
`preflight --self-test` 5/5 与 `scripts/send/selftest.sh` pass=20 fail=0 均未破。

## 1. 用户定义 → 规则映射表

级别口径：**RED = 客观违规（要避开项 + prep/feat/patch 混枚 + 本地私有改动）**，直接判红；
**WARN = 必填叙述项缺项**，默认只记不拦（`--strict-narrative` / preflight `--clean-strict` 时判红）；
另有 `info`（不参与判定）。每个规则都在 `--selftest` 里有至少一个对照例（见 §4）。

| 用户定义 | 规则 id | 级别 | 机判口径（可复现） |
|---|---|---|---|
| **干净①** prep/feat/patch 分离：一枚不得混 prep-only 与功能改动 | `mix-prep-feat` | RED | 同枚既声明 prep/机械改动（`purely mechanical`/`no functional change`/`refactor`/`cleanup`/`prep`…）**又**带「新增用户可见能力」措辞（`adds support for` / `new sysfs` / `introduces a new api`…） |
| 同上 | `mix-prep-fix` | RED | 同枚既声明 prep/机械改动又带 `Fixes:` trailer 或 summary 以 fix 动词开头 |
| **干净①** feat 与 fix/patch 分开 | `mix-feat-fix` | RED | 同枚既带 `Fixes:` **又** summary 以 `add/introduce/implement/enable` 开头（`add missing …` 豁免），**或**同枚新增文件 |
| 同上（message↔diff 自相矛盾） | `prep-diff-interface` | RED | 声明 `purely mechanical`/`no functional change` 而 diff 新增对外接口面（`EXPORT_SYMBOL*` / `module_param` / `debugfs_create_*` / `proc_create` / `DEVICE_ATTR*` / 新 `config XYZ`） |
| 同上（系列层顺序） | `series-order` | WARN | 系列里 prep/cleanup 枚排在 fix 枚之前（口径 = aw88461 v2 cover「fixes 1-5 first, cleanups 6-11 after」） |
| 同上（分类） | 输出每枚 `class=COVER|FIX|FEAT|PREP|PATCH` | 读数 | 分类取 summary（去掉 `[PATCH …]` 与子系统前缀）的起始动词 + `Fixes:`/prep 声明 |
| **干净②** 能复用现有框架就复用（不在通用代码里塞板级特例） | `private-product-in-diff` | RED | 通用内核代码路径（`drivers/ sound/ net/ fs/ kernel/ mm/ include/ …`，排除 `arch/*/boot/dts/**` 与 `Documentation/devicetree/bindings/**`）的新增行出现产品/机型串（**词表复用 `msg-style-check.py` 的 `PRODUCT_NAMES`**）；`Copyright` 行豁免 |
| 干净②（残留面） | — | 说明 | 「该用框架却自造」不可机判；本源仍归 `archive/20261219-reports-old/upstream-policy-20261013.md` 三问门 + 人审（已有 `scripts/patch-claim-check.sh` 管 claim 证据面） |
| **干净③** 交代测试环境 | `narr-test-env` | WARN（strict→RED） | 消息含板/内核版本/defconfig/qemu/`make …`/`dtbs_check`/`dmesg`/cold POR 等环境记号；**cover letter 可为整系列提供**（`info: cover-evidence`） |
| **干净④** 引用原代码分析问题（file:line / 符号 / 引用） | `narr-origin-code` | WARN（strict→RED） | 消息含 `file:line`、`foo()` 符号、全大写宏/寄存器名、或 `*.c/.h/.yaml/.dts/.dtsi` 文件名 |
| **干净⑤** 改了什么 | `narr-what-changed` + `empty-message` | WARN / RED | 正文 ≥4 词且（summary+正文）带改动/意图动词；空主语或正文 <4 词 ⇒ `empty-message` **RED**（空夹具不得绿） |
| **干净⑥** 测试结果（命令 + 数字） | `narr-test-results` | WARN（strict→RED） | 同时有「实测数字」（`N of M` / `rc=` / `returned N` / `0x…` / 带量纲数）与「命令/过程」（make/dtbs_check/v4l2-compliance/dmesg/playback/boot/POR）；缺哪半就报哪半；cover 可提供 |
| **干净⑦** 回退 / 降级策略 | `narr-rollback` | WARN（strict→RED） | 消息含 `rollback/revert/fall back/fallback/degrade/opt-out/no-op/quirk/graceful`；**prep-only 枚豁免**（机械改动无「降级」可言） |
| **干净⑧**（可选）现有框架解决不了时，附带询问上游如何定义问题形状 | `framework-question` | WARN | 消息声明框架解决不了（`framework cannot` / `cannot be expressed` / `no way to express`…）但**没有**形状提问段（`how should/would you…` / `what shape` / `RFC`） |
| **要避开①** 复述维护者意见（除非回答问题） | `parrot-quote` | RED（分体裁） | commit message（非 cover）：`as … said/wrote` + ≥5 词引文，或 `>` 引文行 ⇒ RED；**cover letter = 回信体裁 ⇒ 只在「引文多于自有正文」或「引文后无回答」时判红**，否则 `info`（回答语境） |
| 同上（有维护者原文时） | `parrot-reviewer` | RED | `--reviewer <来信>` 或系列内 `REVIEWER.txt`：message 与维护者自有行有 ≥`PARROT_N_RED`（5）词逐字重合（**复用 `mail-style-audit.py` 的 M1 机器**） |
| **要避开②** 无测试数据的断言（works/passes 无命令数字） | `assertion-no-data` | RED | 非 trailer 正文出现 `works/passed/tested/verified/usable…`（`passes/passed` 只在测试语境或句末算，避「passed the review」「client passes X」）**且**全篇零测试证据（无实测数字、无运行命令；`file:line`/sha 不算测数据）；`Tested-by:` trailer 不扫 |
| **要避开③** 补丁携带本地私有改动 | `local-path` | RED | 改动或引用本仓私有路径：`patches/local/`、`patches-userland/`、`out/…`、`reports/…`、`versions/*.tsv`、`TASKS/`、`.pi/`、或 diff 路径落在 `out/ reports/ logs/ patches/ versions/ …` 前缀 |
| 同上 | `local-config` / `local-home-path` | RED | `config.elden` / `.config.local`；绝对家目录 `/home/<user>/`、`/root/` |
| 同上 | `non-upstream-fixture` | RED / WARN | 新增 `.log/.b64/.dtb/.o/.ko/.rej/.orig/.bin/.json/.tsv/.csv` 夹具 ⇒ RED；二进制 hunk ⇒ WARN；**linux-firmware 类（改动面含 `WHENCE`）豁免**（`info: firmware-tree`） |
| **要避开④** 超前宣称尚未发布的补丁（无 MID/commit 证据） | `unpublished-claim` | RED | `upstream/mainline … merged/applied/accepted/queued/landed` 或 `will be sent/posted/submitted` 而无 MID(`<…@…>`)/URL/commit sha；**「merged in v7.x」按已发布版本口径豁免** |
| 非上游件 | `not-for-upstream` | info 跳过 | 主语带 `[NOT-FOR-UPSTREAM]`（本地回移件）⇒ 不按上游干净口径判 |
| 系列面 | `cover-missing` | WARN | >1 枚真补丁而无 cover letter（`0000`/`cover`） |

## 2. 复用清单（不复制）

| 复用对象 | 怎么用 | 为什么 |
|---|---|---|
| `scripts/msg-style-check.py` → `PRODUCT_NAMES` | `importlib` 载入（同 `mail-style-audit.py` 的做法），`private-product-in-diff` 直接用它判通用代码里的机型串 | 机型词表只有一份；改一处两边同步 |
| `scripts/mail-style-audit.py` → `ANCHOR_STRONG_RE` / `ANCHOR_WEAK_RE` | 判「有无实测数字」的弱锚点词表 | 锚点口径就是 M4/M5 那一套，不另立 |
| `scripts/mail-style-audit.py` → `PARROT_N_RED` / `tokens` / `flatten` / `shingle_spans` / `thread_own_lines` | `parrot-reviewer` 的逐字复述判据（M1 同一台机器，阈值 5 词） | 逐字复述只有一种定义 |
| 既有门面（不重复判） | 风格门 R1–R6 仍归 preflight **G5**；claim 证据面仍归 **G2** (`patch-claim-check.sh`)；apply/checkpatch 仍归 G1/G3 | 单一职责；本脚本只在 `--selftest` 与输出里给读数，不做二次判定 |
| 系列件发现口径 | 与 `scripts/send/preflight.sh` 一致：根 `*.patch` 优先，空则回退 `series/*.patch` | 门与实际发送面必须是同一组件 |

未复制的部分（新规则）：prep/feat/patch 分类与混枚、本地私有改动面、超前宣称、断言-无测数据、
框架提问条款、叙述项五件套 —— 既有脚本里没有对应规则，故新增（见 §1 表，逐条可核）。

## 3. 接口

```sh
scripts/upstream-clean-check.py --series patches/upstream/<dir>   # 系列（根 *.patch，空则 series/*.patch）
scripts/upstream-clean-check.py --name <n> --patch a.patch [--patch b.patch ...]
        [--reviewer <维护者来信>] [--strict-narrative] [--selftest]
```
- 退出码：**0 绿 / 1 有判红 / 2 仅 warn 或环境错**（环境错打印 `ERROR:`；与 `msg-style-check.py`/`mail-style-audit.py` 同口径）。
- 输出含逐枚 `class=`，`   RED: [rule] <patch>: detail` / `   WARN: …` / `   info: …`，末两行 `counts: red=N warn=M`、`VERDICT: RED|WARN|GREEN`（preflight 只解析 VERDICT 行，与 G5 同法）。
- 系列目录里若放 `REVIEWER.txt` / `reviewer.txt` / `reviewer.eml` 会自动开 `parrot-reviewer`。

### 3.1 接入现有框架：preflight **G9**（最小新门）

- `scripts/send/preflight.sh`：新增 `G9 upstream-clean-check`（在 G8 之后、verdict 之前），
  **G1–G8 语义与 receipt 格式一行未动**；`usage()` 头部注释补 G9 段与两个新开关。
- 判：`VERDICT: RED`（rc=1）⇒ `[FAIL] G9`，`FAIL=1`（拒发）；rc=2 且 `VERDICT: WARN` ⇒ `[warn] G9`（写进 receipt，不计入 verdict）；
  rc=2 无 VERDICT（脚本/环境异常）或脚本缺失 ⇒ `[warn]`（不把发送路径变红）。
- 新开关：`--clean-strict`（把「必填叙述项缺项」也判红，上行硬门用）、`--no-clean-check`（跳过 G9，回退开关）。
- 读数（原样见 `reports/artifacts/r127/UPSTREAM-CLEAN-GATE/04-preflight-g9.log`）：
  `bash -n` 通过；`preflight --self-test` **5/5**；wcn7861-bt-v6 探针 ⇒ `[FAIL] G9` + `VERDICT: FAIL`（rc=1）；
  m8-mdss-v8 探针 ⇒ `[warn] G9` 10 条 warn + `VERDICT: OK`（rc=0）；同件 `--clean-strict` ⇒ rc=1；`--no-clean-check` ⇒ G9 不出场（rc=0）。
  （探针 receipt 落在 `reports/artifacts/send-preflight/`，不在本 lane 白名单 ⇒ 跑完即删。）
- `scripts/send/selftest.sh`：**未改**（它不调 `preflight`，无需改），实跑 **pass=20 fail=0 rc=0**。

## 4. 正负例读数（`--selftest`）

命令：`timeout -k 5 120 python3 scripts/upstream-clean-check.py --selftest` → **27 例 [ok]，rc=0**（原样见 `01-selftest.log`）。
负例 = **21** 条（≥8 要求；每条「坏值必红」除叙述项类按设计 rc=2），正例 = **6** 条。
空夹具：`neg16-empty-series` 用子进程验 CLI `--series <空目录>` ⇒ **rc=2 且无 `VERDICT: GREEN`**（空夹具不得 PASS）。

| 例 | 期望 | 实测 | 命中规则 |
|---|---|---|---|
| positive-clean（干净模板：prep/feat/fix 分离 + 测试环境 + file:line 定位 + 改了什么 + 命令+数字 + 回退） | 0 | 0 | — |
| positive-framework-asked（声明框架解决不了 + 附问形状段） | 0 | 0 | — |
| positive-prep-refactor（prep 重构：新抽象 + 「no functional change for existing I2C devices」） | 0 | 0 | —（钉住不误伤真 prep） |
| positive-fixes-missing（`add missing X` + `Fixes:`） | 0 | 0 | —（钉住不误伤修） |
| positive-series-cover（多枚 + cover 提供测试证据 + fix 在前 cleanup 在后） | 0 | 0 | — |
| positive-cover-quote-answered（cover 引维护者原话并逐条回答） | 0 | 0 | —（回答语境不判 parrot） |
| neg1-prep-feat-mix | 1 | 1 | mix-prep-feat |
| neg2-prep-fix-mix | 1 | 1 | mix-prep-fix |
| neg3-feat-fix-mix | 1 | 1 | mix-feat-fix |
| neg4-prep-diff-interface（声明无功能改动但 diff 加 EXPORT_SYMBOL） | 1 | 1 | prep-diff-interface |
| neg5-local-path（引用 `patches/local/`） | 1 | 1 | local-path |
| neg6-local-config（`config.elden`） | 1 | 1 | local-config |
| neg7-home-path（`/home/<user>/…`） | 1 | 1 | local-home-path |
| neg8-private-product-diff（drivers/ 下加 `/* Redmi K90 … */`） | 1 | 1 | private-product-in-diff |
| neg9-non-upstream-fixture（新增 `out/foo.log`） | 1 | 1 | local-path + non-upstream-fixture |
| neg10-parrot-quote（`As Konrad said, "…13 词…"`） | 1 | 1 | parrot-quote |
| neg11-parrot-reviewer（`--reviewer` 5 词逐字重合） | 1 | 1 | parrot-reviewer |
| neg12-assertion-no-data（`This works and passes all tests.` 零测数据） | 1 | 1 | assertion-no-data |
| neg13-unpublished-claim（`already merged upstream` 零 MID/sha） | 1 | 1 | unpublished-claim |
| neg14-unpublished-future（`will be sent next week`） | 1 | 1 | unpublished-claim |
| neg15-empty-message（正文为空） | 1 | 1 | empty-message |
| neg16-empty-series（空目录，CLI 子进程） | 2 | 2 | （无 VERDICT: GREEN） |
| neg17-narrative-missing-warn（缺环境/结果/回退） | 2 | 2 | narr-test-env/results/rollback |
| neg18-narrative-missing-strict（同上 + `--strict-narrative`） | 1 | 1 | 同三条升红 |
| neg19-framework-question-warn（声明框架解决不了但没问形状） | 2 | 2 | framework-question |
| neg20-series-order（prep 排在 fix 前） | 2 | 2 | series-order |
| neg21-what-changed-no-verb（正文无改动/意图动词） | 2 | 2 | narr-what-changed |

## 5. 真实系列实跑表

命令：`timeout -k 5 60 python3 scripts/upstream-clean-check.py --series patches/upstream/<dir>`（原样见 `02-real-series.log`）。

| 系列 | 枚数（含 cover） | 分类读数 | red | warn | rc | 判读 |
|---|---|---|---|---|---|---|
| `elden-dts-v13-20261209` | 1 | FEAT 1 | 0 | 3 | **2** | 干净面 OK：无私有改动/无混枚/无禁区断言。缺：测试环境、测试结果（有寄存器数 `0x3d6c000…` 但无运行命令/过程）、回退策略 —— 都是叙述项，按设计只 warn |
| `m8-mdss-v8-20261213` | 4（cover+3） | FEAT 2 / PATCH 1 / COVER | 0 | 10 | **2** | 干净面 OK；3/3 有冷启数字（5/9 POR、15/15）故 test-results 不 warn；**注意 0001 在 cover 里提供了系列测试环境/结果，cover 自身仍 warn**；10 条 warn 全为 `narr-*` |
| `aw88461-v2-20261220` | 12（cover+11） | FIX 4 / FEAT 1 / PREP 1 / PATCH 5 / COVER | 0 | 7 | **2** | cover 带板测（`Board test: … .config …`、`returned 0`）⇒ 经 `cover-evidence` 供整系列（1 行 info）；0011「Purely mechanical」被判 PREP 且**免 rollback 检查**；余 7 枚缺回退策略 warn；fixes 1–5 在 cleanups 6–11 之前 ⇒ 系列顺序合规 |
| `wcn7861-bt-v6-20261215` | 1 | FEAT 1 | **1** | 2 | **1** | **真命中**（非假红）：commit message 写 `The fallback is usable:` 而全篇无实测数字/运行命令（唯一锚点是先例 sha `86029c6025292`，不算测数据）⇒ `assertion-no-data`。**注（r129）：该系列已于 00:45:29Z 实发，属已发历史件，本地件不改**；若再出 v7 则加一句可复现实测（例：`dt_binding_check` 输出/DTS 实例）或删掉「usable」改陈述事实 |

全量扫（`patches/upstream/*` 全部 90 个有补丁目录，逐目录 `--series`）：

| 指标 | 值 |
|---|---|
| 目录数 | 90 |
| rc=2（仅 warn） | 85 |
| rc=1（判红） | 5 |
| 判红规则分布 | `assertion-no-data` 4、`local-path` 1 |
| warn 规则分布 | narr-test-env 124、narr-test-results 196、narr-rollback 203、cover-missing 19、series-order 1 |

5 个判红（逐条判读，逐目录表 `out/upstream-clean-gate-20261217/sweep-90.tsv`）：
`m3-dwc3-v7-20261106`（0003「usable」无测数据）、`m4-camss-v2-20261031`（cover「pipeline still works」无测数据）、
`phoc-im-keyboard-grab-2026-10-18`（「keeps working」无测数据）、`t69-a830-diff-20261208`（message 引用 `patches-userland/` 私有路径）、
`wcn7861-bt-v6-20261215`（见上）。**5 条均为真命中**（断言无测数据 / message 带私有路径），无需改判据。

## 6. 假红修复记录（守则：「假红要修或登记已知边界+反例」）

第一版在 90 目录扫出 32 个 RED / 10 类规则；逐条判读后**修掉 7 类假红**，每类都在 `--selftest` 留了正例钉住：

| 假红 | 真实反例（原读数） | 修法 | 钉住它的正例 |
|---|---|---|---|
| prep 重构「no functional change」被 diff 结构行判红 | `nt36536-ts-20261201/0001`（搬 bus ops 抽象，明说 no functional change for existing I2C devices）、`camss-20261209/v3-0001`、`m6-b5-v2-20261102/0001` | 撤掉「diff 加控制流」判据（prep 重构本来就要加代码）；改为 `prep-diff-interface`：只认「声明无功能改动却新增对外接口面」 | `positive-prep-refactor` |
| prep+feat 混枚误伤 prep 重构的主语 `add … abstraction` | `nt36536-ts 0001`、`m6-b5-v2 0001` | `mix-prep-feat` 只在 prep 声明 + **用户可见能力措辞**（`adds support for`/`new sysfs`/`introduces a new api`…）时判红 | `positive-prep-refactor`、`neg1` |
| feat+fix 混枚误伤 `add missing X` + `Fixes:`（修） | `coresight-moduletable-20261127`（2 枚）、`novatek-nt36536-panel` ×2、`m6-dsi-phy` ×3 | `mix-feat-fix` 只看 **summary 起始动词**且 `missing` 豁免；`support …` 不算新能力（`aw88461 0003`） | `positive-fixes-missing` |
| 复述维护者误伤**回答语境**的 cover 引文 | `wl2868c-v12`（引 Rob/Mark 并逐条回答）、`m3-dwc3-v7`（`Krzysztof … wrote: "…"` 后作答） | cover = 回信体裁：只在「引文多于自有正文」或「引文后无回答」判红；非 cover 仍判红；且引文扫描排除 trailer（`Fixes: ("…subject…")` 不再误伤） | `positive-cover-quote-answered`、`neg10` |
| 断言无测数据误伤「普通动词用法」与 trailer | `v4l2-compliance-iris 0002`「client **passes** V4L2_COLORSPACE_DEFAULT」、`m3-dwc3` superseded「device tree that **passed** the review」、`m6-dsi-phy`「**Tested-by:** …」、`wcn7861-bt-20261205`「make dt_binding_check … **passes**」（有命令） | `passes/passed` 只在测试语境或句末算；`Tested-by:` trailer 不扫；测证据收 `PROCEDURE_RE`（命令也算） | `neg12`（零命令零数字仍红）、90 目录扫回落 |
| 产品串误伤非内核/版权行 | `wayland-navigation-intent`（phoc：`Copyright © 2026 the y700-elden…`） | 只扫**通用内核代码路径**、跳过 `Copyright` 行 | `neg8`（drivers/ 里 `/* Redmi K90 … */` 仍红） |
| 非上游夹具误伤 linux-firmware 载荷 | `linux-firmware-sm8750-tplg-20261208`（新 `.bin` + WHENCE） | 改动面含 `WHENCE` ⇒ 判为 firmware-tree，豁免夹具规则（`info: firmware-tree`）；内核补丁的二进制 hunk 降为 warn | `neg9`（`out/foo.log` 仍红） |
| 超前宣称误伤「merged in v7.3」（已发布版本） | `novatek-nt36536-panel v2/v3` cover「since it was **merged in v7.3**」 | 匹配后看后文：`in/since/as of/into v<N>` ⇒ 豁免；无 MID/sha 的「已合入/将发布」仍红 | `neg13`、`neg14` |
| `narr-what-changed` 误伤「主语给改动、正文给理由」的常规写法 | `novatek panel 0002`、`coresight-moduletable 0002`、`aw88461-followup 0004` | 改动动词扫 summary+正文，词表补 `resolve/configure/attach/reject/prepare/setup/select…` | `neg21` |

**仍登记的已知边界（不修，留待裁）**：
1. 「复述维护者意见」在无 `--reviewer` 且 message 不用引号/`>` 时**判不到**（改述式复述只有 M1 逐字机器能抓）；
   当前机器口径 = 引文形态 + `--reviewer`/`REVIEWER.txt` 逐字重合，其余靠人审。
2. `narr-origin-code` 较宽（宏名/文件名即算定位）⇒ 90 目录扫 0 命中；它的阴性面留在 `neg17`（无符号时告警）。
   若要更严（必须 `file:line` 或 `foo()`），会把大量「引用宏名即可定位」的 binding/DTS 补丁判 warn —— 属待裁的口径选择。
3. 「干净② 复用现有框架」的语义面（该用子系统框架却自造）不可机判，仍归三问门 + 人审；本门只拦「通用代码里塞机型串」这一可判子面。
4. 断言词表（`works/tested/usable…`）是英文词法判据：同义改写（「behaves correctly」）判不到；非英语消息不适用。
5. `prep-diff-interface` 只认接口面（EXPORT_SYMBOL/Kconfig/module_param/debugfs/sysfs）；「声明无功能改动但实际改了行为」的普通 C 改动判不到（那是真假红高发区，故意不判）。
6. `not-for-upstream` 只看主语标记 `[NOT-FOR-UPSTREAM]`；`patches/local/**` 不在扫面内（本脚本只按 `--series`/`--patch` 给件跑）。

## 7. 下一步 / 待裁

| # | 事项 | 需要谁裁 |
|---|---|---|
| 1 | **叙述项缺项是否升为硬门**：现状默认 WARN（4 个在飞系列全是 WARN，不拦发送），`--clean-strict` 可整单升红。要「发前必填五件套」就把 G9 默认改成 strict —— 会把 elden-dts v13(12-21)、m8 v8(12-18)、aw88461 v2(12-20) 全部挡下，需用户裁决 | 用户/父代理 |
| 2 | ~~wcn7861-bt-v6 的 `assertion-no-data`~~ ⇒ **2026-12-17 r129 已核**：该系列已于 2026-12-17T00:45:29Z 实发（`SENT.md`/MID `<20261217004529.1011194-1-…>`），实发件不可回改；本次 RED 是**已发历史件**的真命中（扫描时误标「在飞」）。本地补丁与实发件保持一致不修改；若将来再出 v7 才按「加实测数据或改陈述」改。 | 已登记（r129） |
| 3 | `narr-origin-code` 是否收紧到 `file:line` / `foo()`（§6 边界 2） | 用户/父代理 |
| 4 | 是否把 `--with-clean` 之类并入 `send-gate.sh check` 的文档面（本轮只动 preflight；gate.sh 未改） | 父代理（收口时统一） |
| 5 | 在飞系列逐条补「回退/降级策略」一句（203 条 warn 里绝大多数是它） | 各系列负责人 |

## 8. 回退方案

- **一键跳过本门**：`scripts/send/preflight.sh --no-clean-check ...`（G9 不出场，其余 G1–G8 不变）；已在探针 4 实测。
- **整门退回**：在 `scripts/send/preflight.sh` 删掉 `G9` 段（搜索 `# G9 干净上游补丁`）与两个开关即可复原；
  `scripts/send/selftest.sh` 与 `preflight --self-test` 不依赖 G9（本轮实测两者在改动前后同读数）。
- **只降级判红面**：把 G9 的 `1)` 分支从 `FAIL=1` 改成 `say "[warn]..."` 即整门退化为「只记不拦」。
- 判据脚本独立可删：`scripts/upstream-clean-check.py` 无仓内写副作用（只读补丁、`--selftest` 在 `tempfile.mkdtemp` 里造夹具并清理），删除不影响任何其它门。
