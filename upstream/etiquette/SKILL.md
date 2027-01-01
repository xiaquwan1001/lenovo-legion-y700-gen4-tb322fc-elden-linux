---
name: "upstream-pr-etiquette"
description: "向 World/Phosh/*（phosh/phoc/p-m-s/stevia/gmobile）及 GitHub/Codeberg 仓提 issue/MR/PR 前的投前自查：落点、长度硬线、PR/Issue 正文取舍、AI 腔口径与评审回复分类。"
version: 3
created: "2026-11-30"
updated: "2026-12-27"
---
## When to Use
准备向 `gitlab.gnome.org/World/Phosh/*`（phosh / phoc / phosh-mobile-settings / stevia / gmobile）、
`gitlab.freedesktop.org`（wayland-protocols 等）或 GitHub/Codeberg 仓（linux-msm/*、libssc 等）提 **issue / MR / PR**，
或收到维护者（guidog 等）「太啰嗦 / 放错地方 / 不要 AI」类回复时。PR/Issue 正文取舍见 §7。

- **统一门禁（2026-12-18 起）**：外发前最后一步必须跑
  `upstream-gate check --draft ... --channel gitlab --kind issue|mr --repo ...`
  （规则号 U1–U26 以 `upstream-gate` / `cpg` 为准，本技能是 GNOME 域细则）。
- **内核邮件列表不适用本技能**：用 `upstream-kernel-style`（文风）+ `upstream-mail-ustc`（通道/归档）。
  三者共用规则只在此定义一次：AI 披露 = 本文 §4；外发放行 = 本文 §6；PR/Issue 正文取舍 = 本文 §7；邮件长度/回信风格 = kernel-style。

触发证据 = 6 周内 4 次点名（`phoc!820` 2026-10-18、`phosh!2005` 11-14、`phoc!829` 11-28、`phosh!2013` 11-30）；
数字与逐字原话见 `device/archive/20261219-reports-old/upstream-context-mining-20261130.md`。

## Procedure

### 1. 投前 6 问（答案写进 issue/MR 首段，不是写在心里）
1. **落点**：这块属于哪个组件/哪一层？（shell / phoc / p-m-s / gmobile / iio-sensor-proxy / hwdb / 内核驱动 / 协议层）
   - distro/机型定制、开关、面板类 → 默认 **p-m-s**（`phosh!2013`、`phosh!1614` 两次原话）。
   - 设备数据（cutout/面板/触觉/传感器标定）→ 默认 **gmobile**（`phoc!562`「Let's indeed move this to gmobile」）。
   - 合成器/输入路由/窗口语义 → phoc；shell UI → phosh。
   - **「back 在 Linux 没有概念」类**：任何依赖新语义的功能，先到协议层（wayland-protocols / wayland-devel）立概念（`phoc!829` 11-28）。
2. **为什么需要**：一句用户可见收益或回归防护；答不出「main motivation」就别提（`phosh!1560`）。
3. **复用了什么**：列出仓内已有 API/manager/基类（文件名:行）；`grep` 过再写（`phosh!1963` 连问 5 次「Why can't you use…」）。
4. **长度**：描述 ≤ **1200 字符 / 30 行**（同仓 merged 中位 95–189 字符；我们历史 883–3934）。
5. **人工过一遍**：逐字读，删掉营销句、自造术语、四级标题模板（`## Problem/## Root cause/...`）。
6. **MR 需要拆分干净主题**：一个 MR 只做一件事；无关缩进/空白/格式/类型/reflow 改动一律回退，行为改动与机械重构/prep 分 MR（或至少分独立 commit）；CI 的 allow_failure 不得当绿。维护者原话见 `phoc!838` note 2976364/2976365（"unrelated indent changes" / "make the MR really about one thing only"）与 `phosh!2005` note 2969347/2969348。

### 1.6 投前查重（**硬门，2026-12-01 加；不跑必重工**）

> 事故：`p-m-s#143`（2026-11-30 开）被 `guidog` 关闭 —— 「See **#26**, it should have everything you ask here.
> It also links to a (closed) draft MR.」而 **#26 是 2023-05-23 由他自己开的同题 issue**，还连着
> 已关闭的 draft `!78 Draft: Create new Applications panel`（2023-10-05）。根因 = 我们的 issue 面扫描
> 只看「**最近 100 条（按 updated_at）**」，三年前提出、后来没人动的 issue 根本不在样本里。

**规则**：开 issue 或 MR 之前，**必须**跑一次全量查重，四条同时满足：

| # | 要求 | 为什么 |
|---|---|---|
| 1 | **时间范围 = 不限**（仓创建至今，可回溯到 2010 年代），不是「2020 后」也不是「近 3 年」 | 同题老 issue 常因无人推进而 `updated_at` 极旧，正是被窗口过滤掉的那批 |
| 2 | **`state=all`，必须翻 closed** | 标准答案往往就是「See #NN（closed）」；关闭的 draft MR 也是既有设计意图 |
| 3 | **同义词 ≥ 3 组**（例：`force-adaptive` / `adaptive` / `mobile friendly`；`back gesture` / `navigation` / `edge swipe`） | 我们与维护者的用词不一致是漏查主因 |
| 4 | **issue 与 MR 两边、**且**邻近仓都要查**（p-m-s↔phosh↔phoc↔gmobile） | 功能常先在他仓实现，或反过来 |

**工具（已内置）**：

```bash
HTTPS_PROXY=127.0.0.1:7890 ~/y700-elden/kernel/upstream/scripts/upstream-context-mining.py \
  --project World/Phosh/phosh-mobile-settings --find "force-adaptive,adaptive,mobile friendly"
# 有命中 ⇒ rc=1，并列出「类型/号/创建日期/最后活动/状态/标题」；命中里有同题件 ⇒ 去那件里补充，不开新件。
```

**命中之后怎么写**：不开新 issue，去老件里**增量发言**（只说「现在缺什么、我能补什么」）；
若老件已给出设计意图，只问**剩下的未知**，并把「我已读过 #NN / !NN」写在首句（证明不是重复劳动）。

### 2. 三句式「先问后写」模板（新功能必须先发 issue，再写代码）
```
I'd like to add <一句话功能> to <组件 X>, because <用户可见问题 / 为什么不是别的层>.
Before writing code I wanted to ask: is <X> the right place for this, or should it
live in <Y> (e.g. p-m-s / gmobile / protocol layer)?  If yes, I'd put it in <具体位置>.
```
- 只问一个决定，不夹带实现细节与长论证；≤ 6 行。
- 实例：`phosh/shell/patches/phosh-appmenu-20261130/pms-placement.md`（p-m-s 落点，27 行草稿）。
- 投前用 §1.6 的全量查重硬门（`--find "同义词1,同义词2,同义词3"`，state=all、不限时间）；要看**被拒理由**再叠 `--n 20 --state closed --quotes`。

### 3. 评审回复四分类自查（每次外发前逐条打勾）
| 类别 | 症状（维护者会怎么说） | 自查动作 |
|---|---|---|
| **归属错误** | 「niche feature for distros」「should be in p-m-s」「why on phosh rather than …」「move this to gmobile」 | 回到 §1-1，改组件而不是在错的地方辩护 |
| **没复用框架** | 「any reason for not reusing this?」「why can't you use <getter>?」「you can just assume the schema exists」 | `grep -n` 出 3 个候选 API，写明用哪个、为什么 |
| **描述太长 / 噪声** | 「blurp」「less verbose」「cut down the noise」「is it AI created?」 | 压到 ≤1200 字符：删背景综述、删自证过程、留 why + 复用了什么 + 测试结果 |
| **缺测试 / 缺证据** | 「add a test」「could you add a screenshot」「backtrace?」 | 贴截图（`grim`）、`coredumpctl` 栈、CI job 链接、复现命令 3 行内 |

### 4. AI 披露口径（**按官方 GenAI 政策**，不是猜测；全仓唯一口径）
政策出处：`phosh#1353`（LLM policy）→
`https://codeberg.org/Phosh/phosh-dev-site/pulls/15`「Add contributing guidelines」
（`content/docs/development/contributing-guidelines.md`，2026-10-29 更新；PR 虽仍 open，维护者以它为准，立即执行）。
五条原文要点逐字版见 `device/archive/20261219-reports-old/upstream-issues-mining-20261130.md` §0：

1. **所有 genAI 使用必须披露**：写明工具与「AI 辅助到什么程度」；`Assisted-by:` 行要加到
   **相关 commit 与 MR 描述**（不是只加 commit）。
2. **人必须能完全解释提交的代码** —— 离开 AI 就讲不清 ⇒ 不要提交。
3. issue/讨论可用 AI，但**必须人工复查并删冗余**（政策点名「genAI very good at being overly verbose and including noise」）。
4. **禁止 AI 生成媒体**（图/视频/音频）；文本与代码可以。
5. 许可必须站得住（DCO 强要求）。

执行口径（本仓补充，只收紧不放松）：
- `Assisted-by: pi coding agent (LLM)` —— commit 尾 + MR 描述末尾**各一行**；**不写**免责段落/AI 腔长文。
- 证据只用真机产物（`grim` 截图、`coredumpctl` 栈、CI job），不用生成图。
- 内核邮件列表用 `upstream-kernel-style` §7 的一句话版（同样只是此口径的收紧形态，不是另一套规则）。
- DCO/`Signed-off-by` 用于内核补丁或项目明确要求 DCO 的贡献；[原线程纯讨论](upstream-mail-ustc/SKILL.md#1-内核原线程回信)不因标题有 `[PATCH]` 就要签署。fdo 等非内核上游 MR 不要求签名。禁止助手代签。
- 投前自查加一句：**「不看 AI 输出，我能口述每处改动的为什么吗？」** 不能 ⇒ 回去读懂再投。

### 5. 评审回复归档（每次回帖后 1 行）
在 `device/drafts/upstream/review-log.md` 追加：`日期 | MR | 类别(四分类之一) | 维护者原话片段 | 我们改了什么`。
下次投前把同类历史行读一遍 —— 这就是「把每次评审回复变成 checklist」的机械部分。

### 6. 外发放行口径
- **P2（准备件、证据、脚本、草案）一律自主做**。
- **外发（issue/MR/comment）必须经人工润色 + 精简并逐字确认**，三件前提缺一不可：
  AI 披露（§4）/ 可复现证据（§3）/ 逐条回应（§3）。
- 单件是否放行/暂 hold 属动态状态，以当前会话用户裁决与草稿目录记录为准，**不写死在技能里**。
- 待发件统一放 `<topic>/drafts/upstream/polish-pack-<日期>/`：README 操作单 + 可整段粘贴的描述 + 待发 comment + 润色清单。

### 7. PR/MR 正文与 Issue 正文取舍（决策材料，不是开发日志）

判据一句话：**正文是给「没看过你代码的人」做合并决定用的**，删掉一句后维护者仍能判断该不该合 ⇒ 删；
删了就不能判断 ⇒ 留（改了什么 / 为什么需要 / 行为契约 / 怎么验证 / 风险与未修项）。
发前对每句做「删掉还能不能判断」测试；过程数据、可复现哈希、设备现场状态、重复内容全部留白。

**PR/MR 正文该留（5 类）**：
1. **问题动机**：为什么需要（1–3 句，关联 issue/现象）。
2. **方案概述**：改了什么、放哪、边界在哪（不展开修订史）。
3. **行为契约**：调用方/用户可观察到的行为变化与明确取舍。
4. **已知未修**：明确「不在这修」并指向 issue。
5. **验证摘要**：测试通过 + 关键设备结果，压到 1–3 行（通过/失败 + 关键数字）；署名 `Assisted-by:` 一行。

**PR/MR 正文不该留（6 类）**：
1. **过程叙事**：`force-pushed` / `history rewritten` / `correction to previous comment` / 「之前的树未推」。
2. **逐条回复复述**：评论里已经回复过的确认/修复说明，正文不再重抄。
3. **commit 拆分细节**：`Commits` 标签页自动可见；正文不写「最后一枚拆成三个主题」。
4. **自证材料**：sha256 全值、逐项字节数/B 数、`remaining 14 warnings are pre-existing`、`reviewed and edited by the author`、
   构建产物细节/时间戳/设备当前跑的是哪版——维护者可自行复现，或合并后即过时。
5. **替维护者下结论**：无权判定 review 线程失效（`On the review thread: it no longer applies`）。
6. **LLM 免责声明堆叠**：一行 `Assisted-by` 足够，不在正文和每条评论里重复长免责。

**Issue 正文该留（问题陈述，不是方案汇报）**：
1. **现象**：设备、固件、关键日志/报错（只贴关键几行）。
2. **复现步骤**：最小可复现路径。
3. **期望 vs 实际**。
4. **影响**：导致什么（如 DSP resets the device / open_sync hangs）。
5. **已排查**（可选）：排除了什么。

**Issue 正文不该留**：解决方案细节、测试数据、commit 计划（属于 PR 或评论）；正文只给现象 + 位置 + 未修声明。
（2026-12-27 实例：`linux-msm/hexagonrpc#33` 是 Issue 正面样本；PR #31 / audioreach-topology #99 的 PR 正文按上述 5 类精简，
设备详细数字/逐条回复放评论。）

## 触发词

触发词：又长又啰嗦被维护者点名、guidog 批评、MR 被关、该放哪个组件、先问后写、blurp、AI 披露、上游风格。

## Verification
1. `~/y700-elden/kernel/upstream/scripts/upstream-context-mining.py --selftest` → `selftest: ok`。
2. 新 MR 描述：`awk 'END{print NR}'` ≤ 30 且 `wc -m` ≤ 1200；首段含「放哪 + 为什么」。
3. 新功能类：issue 已存在且含 §2 三句式（贴链接进 MR 描述）。
4. `device/drafts/upstream/review-log.md` 对最近一次回帖有对应行。
5. 统一门禁：`upstream-gate check ...` rc=0（receipt 落 `~/.pi/agent/state/upstream-gate/receipts/`）。
6. 干净主题自查：MR diff 无无关缩进/格式/类型/reflow churn，单主题（行为改动与机械重构已拆 commit/MR）；`--files-changed` / `--topic-count=1` 与实际 diff 一致。
