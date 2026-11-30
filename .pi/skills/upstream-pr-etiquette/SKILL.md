---
name: "upstream-pr-etiquette"
description: "向 World/Phosh/*（phosh/phoc/p-m-s/stevia/gmobile）提 issue/MR 前的投前自查：落点先问、长度硬线、复用现有 API、人工把关与 AI 腔口径，以及评审回复四分类归档。触发词：又长又啰嗦被维护者点名、guidog 批评、MR 被关、该放哪个组件、先问后写、blurp、AI 披露、上游风格。"
version: 1
created: "2026-11-30"
updated: "2026-11-30"
---
## When to Use
准备向 `gitlab.gnome.org/World/Phosh/*`（phosh / phoc / phosh-mobile-settings / stevia / gmobile）提 **issue 或 MR**，
或收到维护者（guidog 等）「太啰嗦 / 放错地方 / 不要 AI」类回复时。
触发证据 = 6 周内 4 次点名（`phoc!820` 2026-10-18、`phosh!2005` 11-14、`phoc!829` 11-28、`phosh!2013` 11-30）；
数字与逐字原话见 `reports/upstream-context-mining-20261130.md`。**内核邮件列表不适用本技能**（那里有独立披露纪律）。

## Procedure

### 1. 投前 5 问（答案写进 issue/MR 首段，不是写在心里）
1. **落点**：这块属于哪个组件/哪一层？（shell / phoc / p-m-s / gmobile / iio-sensor-proxy / hwdb / 内核驱动 / 协议层）
   - distro/机型定制、开关、面板类 → 默认 **p-m-s**（`phosh!2013`、`phosh!1614` 两次原话）。
   - 设备数据（cutout/面板/触觉/传感器标定）→ 默认 **gmobile**（`phoc!562`「Let's indeed move this to gmobile」）。
   - 合成器/输入路由/窗口语义 → phoc；shell UI → phosh。
   - **「back 在 Linux 没有概念」类**：任何依赖新语义的功能，先到协议层（wayland-protocols / wayland-devel）立概念（`phoc!829` 11-28）。
2. **为什么需要**：一句用户可见收益或回归防护；答不出「main motivation」就别提（`phosh!1560`）。
3. **复用了什么**：列出仓内已有 API/manager/基类（文件名:行）；`grep` 过再写（`phosh!1963` 连问 5 次「Why can't you use…」）。
4. **长度**：描述 ≤ **1200 字符 / 30 行**（同仓 merged 中位 95–189 字符；我们历史 883–3934）。
5. **人工过一遍**：逐字读，删掉营销句、自造术语、四级标题模板（`## Problem/## Root cause/...`）。

### 2. 三句式「先问后写」模板（新功能必须先发 issue，再写代码）
```
I'd like to add <一句话功能> to <组件 X>, because <用户可见问题 / 为什么不是别的层>.
Before writing code I wanted to ask: is <X> the right place for this, or should it
live in <Y> (e.g. p-m-s / gmobile / protocol layer)?  If yes, I'd put it in <具体位置>.
```
- 只问一个决定，不夹带实现细节与长论证；≤ 6 行。
- 实例：`patches-userland/phosh-appmenu-20261130/pms-placement.md`（p-m-s 落点，27 行草稿）。
- 投前用 `scripts/upstream-context-mining.py --project <proj> --n 20 --state closed --quotes` 看同类 issue/MR 被拒的理由。

### 3. 评审回复四分类自查（每次外发前逐条打勾）
| 类别 | 症状（维护者会怎么说） | 自查动作 |
|---|---|---|
| **归属错误** | 「niche feature for distros」「should be in p-m-s」「why on phosh rather than …」「move this to gmobile」 | 回到 §1-1，改组件而不是在错的地方辩护 |
| **没复用框架** | 「any reason for not reusing this?」「why can't you use <getter>?」「you can just assume the schema exists」 | `grep -n` 出 3 个候选 API，写明用哪个、为什么 |
| **描述太长 / 噪声** | 「blurp」「less verbose」「cut down the noise」「is it AI created?」 | 压到 ≤1200 字符：删背景综述、删自证过程、留 why + 复用了什么 + 测试结果 |
| **缺测试 / 缺证据** | 「add a test」「could you add a screenshot」「backtrace?」 | 贴截图（`grim`）、`coredumpctl` 栈、CI job 链接、复现命令 3 行内 |

### 4. AI 披露口径（本仓特有冲突，按此执行）
- **World/Phosh/* GitLab**：正文**不写** AI 段落/「as an AI」叙述；commit 尾保留一行 `Assisted-by: pi coding agent (LLM)`；
  文字必须由人重写过（维护者反对的是「talk to AI」式长文与 AI 腔，未反对 `Assisted-by:`）。
- **内核邮件列表**：仍按 `AGENTS.md` 2026-10-31 条如实披露（作者本人校对 + 可复现证据 + 逐条回应）。
- 被直接问到时如实回答，一句话，不展开。
- 用户裁决优先：若用户改口径，改本节 + `reports/upstream-context-mining-20261130.md` §4.1。

### 5. 评审回复归档（每次回帖后 1 行）
在 `patches-userland/upstream/review-log.md` 追加：`日期 | MR | 类别(四分类之一) | 维护者原话片段 | 我们改了什么`。
下次投前把同类历史行读一遍 —— 这就是「把每次评审回复变成 checklist」的机械部分。

## Verification
1. `scripts/upstream-context-mining.py --selftest` → `selftest: ok`。
2. 新 MR 描述：`awk 'END{print NR}'` ≤ 30 且 `wc -m` ≤ 1200；首段含「放哪 + 为什么」。
3. 新功能类：issue 已存在且含 §2 三句式（贴链接进 MR 描述）。
4. `patches-userland/upstream/review-log.md` 对最近一次回帖有对应行。
