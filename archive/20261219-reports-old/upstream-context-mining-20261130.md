# 上游语境提取：guidog 的批评到底该怎么落实（T79，2026-11-30）

> 触发：`World/Phosh/phosh!2013` 于 2026-11-30T06:51:23Z 被 **guidog** 关闭并点名批评（原文逐字见 §0.3）。
> 本文件 = T79 的**证据与数字层**；可执行清单在技能 `.pi/skills/upstream-pr-etiquette/SKILL.md`。
> 取样可复现：`scripts/upstream-context-mining.py`（本轮新增，`--selftest` 离线自检）。
> 全部事实来自 GitLab API 只读 GET；无任何上游写操作。

---

## 0. 结论（数字先行）

### 0.1 我们的 MR 描述长度 = 同仓常态的 5–20 倍

| 我们的 MR | 状态 | 描述字符 | 行 | 同仓 merged 中位（>50 字符样本） | 倍数 |
|---|---|---|---|---|---|
| `phosh!2013` | **closed（被点名）** | **3934** | 53 | 189 | **20.8×** |
| `phoc!820` | merged | **3368** | 82 | 166 | **20.3×**（phoc 全样本最大值） |
| `stevia!344` | opened | 1508 | 19 | —（见 §2.2） | — |
| `phoc!829` | opened / Draft | 1315 | 17 | 166 | 7.9× |
| `phosh!2005` | opened | 883 | 16 | 189 | 4.7× |
| `gmobile!131` | opened | 376 | 5 | —（同域先例 `!129` 622） | 0.6×（合格） |

同仓 merged 常态（各仓最近 30 条）：phosh 中位 **155** 字符、phoc **95**、p-m-s **108**；剔除 `Signed-off-by` 单行发布件后 >50 样本中位 189 / 166 / 168。
**结论不是「我们写得不好」，而是「我们长了 4–20 倍，维护者必须读完才能判断」** —— 这正是「reading the blurp takes a lot of time」。

### 0.2 「重复出现的纠正」频次（三仓 167 条 MR、273 条维护者正文 note，按命中 MR 数）

| 类别 | 命中 MR 数 | 代表原话（逐字） |
|---|---|---|
| **归属/层级**（该放哪个组件/哪一层） | **17** | 「This is a niche feature for **distros**, nothing that would clutter the shell. If at all it could be in **p-m-s** in an apps panel.」(`phosh!2013`)；「Let's indeed **move this to gmobile**」(`phoc!562`) |
| **提交信息规范**（DCO / `Fixes:` / squash） | **10** | 「the commit message needs a [`Signed-off-by:`]」(phosh!1868)；「please add `Closes: …` to the commit message」(phosh!1995) |
| **要证据**（截图 / backtrace / 复现步骤） | 6 | 「Could you add a screenshot of the UI?」(phosh!1963)；「`echo bt \| coredumpctl gdb` is often already sufficient」(p-m-s!69) |
| **复用现有框架** | 5 | 「Any reason for **not reusing** this?」(phosh!1963)；「Why can't you use direct getters like `phosh_top_panel_get_state`?」(同) |
| **命名/风格跟仓内一致** | 3 | 「can we drop the `Just` here and have the naming like the other quick settings … Same for filenames, please just **follow what other parts of the codebase does**」(phosh!1963) |
| **太长 / 噪声** | 3 | 「make this **less verbose** (is it AI created?)」(phoc!820)；「cut down on the **noise**」(phosh!2013) |
| **人工把关 / 先问后写** | 3 | 「put a **human in the loop**」「better off **asking first**」(phosh!2013)；「please continue **without AI**」(phoc!820) |
| **动机先行**（why，不是 how） | 3 | 「**What would be the main motivation?**」(phosh!1560)；「Could you clarify **why this should be done on phosh rather than** the iio-sensor-proxy side?」(phosh!1614) |

⇒ **≥3 次的四条隐性设计哲学**：① 落点是**层级问题**，先问再写；② 复用现有 API/框架，别新造轮子；③ 先答「为什么需要」，不是「我怎么做」；④ 文字必须像仓内既有条目（短、无 AI 腔、命名一致）。
「commit_msg / evidence」是**流程硬门**，不是哲学，但同样被反复提 ⇒ 清单里必须逐条自查。

### 0.3 针对我们（xuqianhui1001）的点名时间线 —— 6 周内 4 次，属系统性而非偶发

| 日期 | 位置 | 原话（逐字） |
|---|---|---|
| 2026-10-18 | `phoc!820`（已 merged） | 「please make this **less verbose (is it AI created?)** … Edit: And please **continue without AI**, this is too verbose. **We're happy to help with the code but don't want to talk to AI.**」 |
| 2026-11-14 | `phosh!2005`（opened） | 「**Can we continue without AI from here** as this is **far too verbose**.」 |
| 2026-11-28 | `phoc!829`（Draft） | 「there is **no concept of "back" in Linux**. You need to establish that on a **Wayland protocol level/toolkits first**.」 |
| 2026-11-30 | `phosh!2013`（closed） | 「**niche feature for distros** … could be in **p-m-s** in an apps panel … put a **human in the loop** and **cut down on the noise** … **take inspiration from existing ones** … better off **asking *first***」 |

对照：`phosh!1995`（非我们，merged）11-30 也被同一维护者写「please address these small issues **without AI** in the future as it avoids the verbosity these LLMs usually insert」⇒ 该仓对 AI 腔的容忍度已到零。

---

## 1. 方法（可复现）

```bash
# 取样 + 分类（三仓 × merged/closed 各 30 条；note 逐 MR 拉取并缓存）
export UCM_CACHE=/tmp/ucm-cache
TOKEN=$(secret-tool lookup host gitlab.gnome.org)   # 必须走代理；--noproxy '*' 会空响应
scripts/upstream-context-mining.py --project World/Phosh/phosh --n 20 --state closed --quotes
scripts/upstream-context-mining.py --project World/Phosh/phoc  --n 20 --state merged --quotes
scripts/upstream-context-mining.py --project World/Phosh/phosh-mobile-settings --n 20 --state merged
scripts/upstream-context-mining.py --project World/Phosh/phoc --self-notes 820   # 单 MR 全文
scripts/upstream-context-mining.py --selftest                                    # 离线自检
```

- 「维护者 note」判据 = 作者既不是 MR 作者、也不是 bot，且非系统事件（`changed the description`/`mentioned in`/`Compare with previous version` 等，正则见脚本 `SYSTEM_BODY`）。
- 分类用**语义短语正则表**（脚本 `CATEGORIES`），不是关键词硬匹配；每条命中都保留原文引用，可人工复核。
- 本轮统计口径：3 仓 × 30 merged + 30/30/17 closed = **167 条 MR**、**273 条维护者正文 note**、**86 份 note 缓存**。
- 局限（诚实标注）：样本 = 最近 30 条（非全历史）；「作者≠MR 作者」只是维护者的近似（贡献者也会提同类意见）；正则分类会把少量上下文误判（例如 release 提交里的 `Fixes:` 字样）。

---

## 2. 长度与格式基线（我们的 MR 该长什么样）

### 2.1 三仓 merged 分布（最近 30 条，本轮现算）

| 仓 | 中位（全部） | 中位（>50 字符） | 最大 | 最大那条是谁 |
|---|---|---|---|---|
| phosh | 155 | 189 | 2476（!1966 screenshot QS，被拆成 ≤1 屏 + 分节） | 贡献者 |
| phoc | 95 | 166 | 3368（**!820 我们的**） | 我们 |
| phosh-mobile-settings | 108 | 168 | 774 | 维护者 |

### 2.2 merged 描述的写法共性（抽样阅读结论）

- 首段 = **一句话为什么**（「Otherwise we might end up with an active toggle although there's…」「This makes it easier for people to figure out that this is available.」），不是架构综述。
- 第二段起最多 1–3 个短段；有 `Closes:`/`Fixes:`/`Helps:` 指向 issue；结尾 `Signed-off-by:`（贡献者）/ `Part-of:`（系列）。
- **没有**「## Problem / ## Root cause / ## Solution / ## Testing / ## Risk」这种模板化四级标题（!1966 与 phoc!820 是唯二例外，前者被维护者要求改短）。
- 截图/backtrace 是**加分项**（`p-m-s!69`：「Thanks for the screenshot.」），但文字仍要短。

---

## 3. 四条隐性设计哲学（每条都可落到「投前一句话自检」）

| # | 哲学 | 证据 | 投前自检句 |
|---|---|---|---|
| 1 | **落点先于代码**：distro/机型定制 ≠ shell 功能；能力缺失先看是不是别的组件该做 | `phosh!2013`（p-m-s）、`phoc!562`（→ gmobile）、`phosh!1614`（→ iio-sensor-proxy/hwdb/udev）、`phosh!1429`（→ `PhoshSystemModal::constructed`） | 「我把它放在 X 层，因为 Y；这是对的位置吗？」（写进 issue 再写代码） |
| 2 | **复用 > 新造**：仓里已有的 getter/manager/基类先用 | `phosh!1963` 连续 5 条（`ScreenshotManager`、`phosh_top_panel_get_state`、`g_signal_connect_object`）、`p-m-s!193`（`MsTweakSetting` 基类） | 「我复用了 X（文件:行）；不新造 Y」 |
| 3 | **动机先行**：先答 why，再答 how；缺动机的 MR 直接转 Draft | `phosh!1560`（I'm a bit on the fence … main motivation?）、`phosh!1614`（why on phosh rather than…）、`phoc!458`（why does the transform matter here at all?） | 首段只有一句：修什么用户可见问题 / 防什么回归 |
| 4 | **像仓里人写的**：命名、句式、commit message 抄最近的 merged | `phosh!1868`（Signed-off-by）、`phosh!1963`（drop `Just`，follow filenames）、`phoc!820`（follow commit message/comment style）、`p-m-s!193`（HACKING：`char` not `gchar`） | 「我的标题/命名能在同仓最近 10 个 merged 里找到同构的一条」 |

---

## 4. 「以后到底怎么调整」（把用户的四条建议变成制度）

| 用户建议 | 落地形态（本轮已做 / 待做） | 判据 |
|---|---|---|
| ① 读**决策痕迹**而非文档：merged/closed MR + issue 标签各取 20–30 条，记「接受/拒绝的理由关键词」 | **已做**：`scripts/upstream-context-mining.py` + 本文 §0.2 频次表（167 MR / 273 note）；issue 标签面未采（**待做**：`/issues?labels=` 统计 + closed issue 维护者回复 20 条） | 脚本可重跑；表里每个数字能点回 MR URL |
| ② 找**重复出现的纠正**：同一个词 ≥3 次 = 隐性设计哲学 | **已做**：8 类 ≥3（placement 17 / commit_msg 10 / evidence 6 / reuse 5 / naming 3 / verbosity 3 / human 3 / motivation 3）⇒ 收敛成 §3 四条哲学 | 频次表 + 每条 1 条逐字引用 |
| ③ 提 PR 前用**一句话对齐**（在 issue 里问落点） | **已做模板**：技能 `upstream-pr-etiquette` §2（三句式：落点 / 原因 / 是否可行）；**已实例化**：`patches-userland/phosh-appmenu-20261130/pms-placement.md`（p-m-s 落点 issue 草稿，27 行） | 新功能类 MR 的 issue 里必须先有这一句，才有代码 |
| ④ 把每次评审回复**归档成 checklist**（归属错误 / 复用 / 描述太长 / 缺测试） | **已做**：技能 §3 四分类自查表（每类含「症状 → 自检命令 → 常见维护者原话」）；**待做**：把历史评审回复按四类归档进 `patches-userland/upstream/review-log.md`（新增回帖时追加一行） | 每次回帖后 1 行归档；下个 MR 投前逐条打勾 |

### 4.1 ★更正（2026-11-30 17:x）：项目已有书面 GenAI 政策，本节早先口径偏保守

后续在 issue 面挖到 **`phosh#1353`「LLM policy」** → guidog 指向
**`https://codeberg.org/Phosh/phosh-dev-site/pulls/15`「Add contributing guidelines」**（PR open，head `91925bb5…`）：
政策要求 **`Assisted-by:` 同时写进 commit 与 MR 描述**、人工须能完全解释代码、禁止 AI 生成媒体。
⇒ 下面「GitLab 正文不写 AI」**改为「正文末一行 `Assisted-by:`（不写段落）」**；其余（不写 AI 腔长文、人工重写）不变。
原文与五条要点：`archive/20261219-reports-old/upstream-issues-mining-20261130.md` §0。

### 4.2 原早先口径（保留作沿革，已被上节取代）

维护者**明确要求「不要 AI」**（`phoc!820` 2026-10-18、`phosh!2005` 2026-11-14、`phosh!2013` 2026-11-30），
而项目 `AGENTS.md` 2026-10-31 条要求**上游发信必须如实披露 AI 辅助**。两者只在内核邮件列表侧不冲突（那里披露是被接受的做法），**在 phosh/phoc/p-m-s GitLab 侧冲突**。

本轮采用的**折中口径**（待用户裁决，已写进技能 §4）：
- **内核邮件列表**：保留披露（按 `AGENTS.md`，作者本人校对 + 可复现证据 + 逐条回应）。
- **World/Phosh/* GitLab**：正文**不写** AI 段落、不出现「As an AI / I used an AI assistant」，只保留 commit 尾 `Assisted-by:`（一行，维护者未反对过 `Assisted-by:`，反对的是长文与「talk to AI」式叙述）；**文字由人重写并逐字过**，不用生成稿直接投。
- 若维护者直接问：如实回答（不撒谎），但答复控制在一句。

---

## 5. 本轮配套产物（同一批次）

| 产物 | 内容 | 复核 |
|---|---|---|
| `scripts/upstream-context-mining.py` | 语义提取脚本（缓存 + `--selftest` + `--self-notes`） | `--selftest` = ok；本轮 167 MR 实跑 |
| `.pi/skills/upstream-pr-etiquette/SKILL.md` | 投前 5 问 / 三句式问路模板 / 四分类自查 / 长度硬线 / 披露口径 | 技能索引制：本轮新建，需 `/reload` 后出现在技能表 |
| `patches-userland/upstream/mr-style-audit-20261130.md` | 在跑 4 个 MR 的长度/风格审计 + 重写草案（`rewrites/`） | 4 条 MR 现长度 883/1315/1508/376；草案 705/956/767 字符 |
| `patches-userland/phosh-appmenu-20261130/pms-placement.md` | `!2013` 功能按 p-m-s 路线重估 + 先问 issue 草稿（27 行） | p-m-s 无 apps 面板（`d7e91a7`，20 个 stack page）；`force-adaptive` 在 p-m-s 0 处引用 |
| `archive/20261219-reports-old/device-automation-inventory-20261130.md`、`scripts/device-ctl` | 设备自动化盘点 + 统一控制 CLI（见该报告） | `device-ctl --selftest` 8/8 PASS；实机 `ps phosh` / `grab` 通过 |

---

## 6. 仍未做（下一轮显式待办）

1. **issue 标签面**：`/issues?labels=` 分布 + 20 条 closed issue 的维护者回复（本脚本目前只挖 MR）。
2. **评审回复归档**：把已发生的 30+ 条我方 MR 回帖按四类归档成 `review-log.md`（需逐条读，非机械）。
3. **在跑 MR 收敛的投递**：4 份重写草案需要用户逐字确认后，才动上游描述（**先问再改**：改描述前在 MR 里说一句「我会把描述压到 X，是否 OK」）。
4. **`!2013` 功能复活**：等 p-m-s 落点 issue 回复，再决定是否做 apps 面板那一栏。
