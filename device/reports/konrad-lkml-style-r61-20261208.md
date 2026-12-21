# r61 / lane J — 按 LKML 实测语料调上游写作风格（回应 Konrad「chatty comments」，2026-12-08）

> 触发原话（Konrad Dybcio，2026-12-08）：*"Your LLM keeps generating overly chatty comments again and
> again. Please tune it. I don't know, grab last 10_000 messages from LKML and ask it to follow the style
> and keep that as a skill/memory."*
> 结论先行：**10,000 封真的拿到了**（不是退路），三分对照已做，规则已落进全局技能 + 全局 rules +
> `msg-style-check.py --reply`；回信稿 8 行 / 738 字符。**本轮未投递** —— 频率门挡在 `oss.qualcomm.com`
> （今日 00:39Z 已发 aw86927 v5），最早可发 = **2026-12-09 UTC 日界之后**。

---

## 0. 三件交付物在哪

| 交付 | 路径 | 状态 |
|---|---|---|
| 语料统计（脚本 + 派生数据 + 抽样） | `out/konrad-style-tuning-20261208/{tools,corpus}/` | 完成，raw mbox 已删（275 MB，sha256 记账可复取） |
| 技能（英文正文，可执行规则） | `~/.pi/agent/skills/software-development/upstream-kernel-style/SKILL.md` **§7** | 已改，v1→v2（备份在 `out/…/backup/SKILL.md.orig`） |
| 记忆硬线 | `~/.pi/agent/rules/cross-project.md` 末节「上游邮件/注释长度硬线」 | 已加 1 条（备份 `cross-project.md.orig`） |
| 机器检查 | `scripts/msg-style-check.py` **新增 `--reply` 模式（R7–R10）** | 已加 112 行、零删除；selftest 22 例 PASS（原 18 例全绿未动） |
| 回信稿（英文，8 行） | `out/konrad-style-tuning-20261208/reply.body.md` | 完成，`--reply` 自检 GREEN |
| 投递 | — | **未发**，见 §6 |

---

## 1. 语料：怎么拿到的、N 是多少、失败路径

### 1.1 可用配方（先探测再放大，全部实测）

| 路径 | 结果 |
|---|---|
| `curl https://lore.kernel.org/lkml/?q=…&x=m`（无浏览器 UA） | **403 nginx**（不是挑战页） |
| 带浏览器 UA 取 `/lkml/`、`/?q=…&x=A`、`/?q=…&x=m` | **200 + Anubis 挑战页**（`Making sure you're not a bot!`） |
| `GET ?q=…&x=m`（已过挑战 cookie） | 200 HTML，页面自己写 **`"x=m" ignored for GET requests, use download buttons below`** |
| `POST /lkml/` body=`q=…&x=m` 或 `z=results only` | **404 text/plain**（表单 action 是 `./`，但 POST 到 inbox 根不被接受） |
| `POST /lkml/?q=…` body=`z=results only` | 200 HTML（退回搜索结果页） |
| **`过 Anubis PoW` → `POST 空 body` 到 `/lkml/?q=<query>&x=m`** | **200 `application/gzip` = 真 mbox** ✅ |

实现 = `out/konrad-style-tuning-20261208/tools/lore_mbox.py`（复用 `~/.local/bin/lore-query.py` 的 PoW 解算与
cookie 罐；挑战 difficulty=4，4 轮内必过，单轮 11–82 ms）。**退路未启用**（不需要仓内素材兜底）。

### 1.2 实际语料

| 项 | 值 |
|---|---|
| 三次查询 | `d:20261201..20261201` (3,737 封 / 46 MB)、`d:20261202..20261205` (11,899 / 165 MB)、`d:20261206..20261208` (5,581 / 76 MB) |
| 原始 | **21,217 封**；按 Message-ID 去重后 **21,208 封** |
| 全窗 | 2026-12-01T00:00:15Z .. 2026-12-08T03:33:18Z（UTC） |
| **主窗（本文头条统计）** | **最近 10,000 封 = 2026-12-04T04:55:41Z .. 2026-12-08T03:33:18Z** |
| 三分组（主窗） | 人类 **9,491** / 机器人 **489** / 我方 **20** |
| 我方（全窗） | **91 封**（分位统计用全窗人类池 n=20,148） |
| 记账 | `corpus/manifest.json`（查询、每片 sha256、复现命令）、`corpus/raw-sha256.txt`；保留 `records.jsonl.gz`（逐封特征，2.7 MB）、`stats.json`、`percentiles.json`、`sample.mbox`（300 封随机人类首段）；**raw 275 MB 已删**（按 sha256 可重取） |

机器人判定 = `sashiko|*-bot|syzbot|lkp|patchwork|lore@|noreply|kernelci|0day|…`，主窗内实际 top：
`netdev-bot+sashiko@kernel.org` 287、`lkp@intel.com` 155、`tip-bot2@linutronix.de` 152、
`patchwork-bot+netdevbpf@kernel.org` 94、`bot+bpf-ci@kernel.org` 61、`sashiko-bot@kernel.org` 56。

口径说明（**重要，别混**）：全部长度统计用 **own-text**（剥掉 `>` 引用行、`-- ` 签名段与 trailer），
否则引用长的短回复会被量成「长邮件」。`chars`（含引用）只作副证。

---

## 2. 三分对照统计（主窗 N=10,000）

| 指标 | 人类 9,491 | 机器人 489 | 我方 20 |
|---|---|---|---|
| 自有正文行数 中位 / p90 | **10 / 35** | 34 / 165 | 10 / 26 |
| 自有正文字符 中位 | **552** | 1,904 | 542 |
| 段落数（空行分段） 中位 / p90 | 3 / 8 | 5 / 10 | 2 / 5 |
| **回复** 自有行数 中位 / p75 / p90 | **7 / 12 / 22** | 33 / 82 / 147 | 10 / 10 / 20 |
| **回复** 自有字符 中位 | **277** | 1,718 | 418 |
| 回复 ≤5 行占比 | 35.5% | 1.4% | 50%（n=4） |
| 回复 ≤10 行占比 | 71.1% | 12.2% | 75%（n=4） |
| **补丁** 自有行数 中位 | **14** | 25 | 10 |
| 补丁消息 vs 纯回复 中位字符 | 813 vs **1,555**(含引用)/277(own) | 1,483 vs 3,051 | — |
| 问候语开场（全部 / 仅回复） | 8.1% / **15.0%** | 26.0% / 33.9% | 5.0% / 25%（1/4） |
| `thanks` 出现（仅回复） | 47.7% | 71.2% | 50%（2/4） |
| meta 套话（hope this helps / let me know / feel free / would you prefer…） | **4.6%** | 0% | **50%（2/4）** |
| 引用风格（全部） | interleaved 3,639 / no-quote 5,600 / bottom 179 / **top 73** | 265/187/37/0 | 18 no-quote / **2 top-post** |
| 引用风格（**仅回复**） | interleaved 3,623 / bottom 174 / no-quote 203 / **top 71 = 1.7%** | 231/37/27/0 | **top 2/4 = 50%** |
| 新增代码注释块长度 中位 / p75 / p90 | **1 / 4 / 7** | 2 / 4 / 8 | 3 / 3 / 3 |
| 注释块 ≤2 行占比 | **61.2%** | 50.5% | 37.5% |
| 注释块 ≥6 行占比 | 13.6% | 15.8% | 12.5% |
| 补丁里带新增注释的比例 | 48.2% | 58.1% | 18.8% |

可直接读出的三条硬事实：

1. **回复是短文本**：人类回复中位 7 行 / 277 字符，71% ≤10 行，35.5% ≤5 行。同一天同一个人写补丁 message
   的中位是 14 行 —— 说明「评论通常 1–5 行」这个直觉在 LKML 上**成立（回复域），补丁域不成立**。
2. **机器人是反面样板**：机器人中位 34 行 / 1,904 字符、回复 33 行、64% 消息 >20 行、0.8% ≤5 行。
   谁的文字朝机器人分布移动，谁就在写「机器话」。**这正是我们被点名的那一类。**
3. **注释块中位 1 行**：真实内核补丁里一半以上的新增注释块 ≤2 行（61.2%），中位就是 1 行；
   ≥6 行的只有 13.6%，且几乎都带寄存器值/位号。

### 2.1 特别对照：抱怨者本人的分布（最硬的靶子）

`konrad.dybcio@oss.qualcomm.com` 全窗 **139 封，全部是回复**：

- 自有正文 **中位 4 行 / 123 字符**，p90 10 行；
- **0 封**以问候开场、**0 处** meta 套话、**0 封**顶部回复，**100% interleaved**。

即：他要求我们的，是他自己每天在做的（4 行 / 123 字符 / 逐段交错 / 不寒暄）。

---

## 3. chatty 指纹 top 项（我方 vs 人类）

我方分位（全窗人类池 n=20,148 为分母；逐封明细 = `corpus/percentiles.json`）：

| # | 指纹 | 我方实测 | 人类对照 | 判据强度 |
|---|---|---|---|---|
| 1 | **cover letter 长度** | 9 封 0/N：中位 **p86**，最差 **p95.5**（3,053 字符 / 53 行） | 补丁 message 中位 14 行 / 813 字符 | 强（分位、可复算） |
| 2 | **回复长度** | 10 封回复：中位 **p70.7**，最差 p77（1,130 字符 / 20 行） | 人类回复中位 7 行 / 277 字符 | 强 |
| 3 | **注释块长度** | 38 封带注释，`cmt_max` 中位 **5–6 行**（分位 p68），最长 **11 行**（p85） | 人类注释块中位 1 行、61% ≤2 行 | 强（就是 Konrad 点名的面） |
| 4 | **meta 套话** | 回复里 **2/4 = 50%**（"hope this helps"、"would you prefer…"、"let me know"） | 4.6% | 中（我方 n=4，但方向一致且与 bots 反向） |
| 5 | **顶部回复** | **2/4 = 50%**（全都是引用在下方、答复压在上面，含 `sincerely sorry about the overlook.thanks for your note.` 这类连空格都没有的整段） | 1.7% | 强（人类几乎不这么写） |
| 6 | **AI 披露/元信息块密度** | `disclosure`/`ai-assist`/`llm` 词频 **150/1000 封** | 1.3/1000 封 | 强（词频可复算） |
| 7 | **单补丁 message** | 中位 p50（595 字符） | 中位 813 | 反向证据：**这一面我们本来就没问题**，不要一刀切去砍 |

n-gram 面的结论（`stats.json.ngrams`）：人类 top-4gram 里最高频的是 `https lore kernel org`、
`stable vger kernel org`、`files changed insertions deletions` 这类**自动生成的行**，散文 4-gram 最高频是
`the end of the`、`on fri dec at` —— 即**没有稳定的「人类口头禅」可以模仿**。所以「学 LKML 风格」的
可操作落点不是词表，而是**长度分布 + 引用交错 + 不写元话**。我方 prose-only 独占 4-gram 全是
`wcn7861 … uart-attached bluetooth controller … ships its own firmware and pmu rails …`（同一句
在 cover + 2 枚补丁里各写一遍的痕迹，出现 2 次即在我方 196 条散文行里占 30+ 条）。

---

## 4. 落地：技能 / 记忆 / 机检改了什么

### 4.1 技能 `~/.pi/agent/skills/software-development/upstream-kernel-style/SKILL.md`（v1 → v2）

新增 **§7 "Length and tone hard lines (measured on LKML, 2026-12-08)"**（英文正文，含语料来源、复现命令、
上面那张三分对照表、Konrad 本人一行），以及 7 条**每条都带统计出处**的规则：

| 规则 | 内容 | 来自哪条统计 |
|---|---|---|
| R7 | 回复 ≤ **12** 自有行，硬顶 **22** | 人类回复 p75=12 / p90=22；71% ≤10 行 |
| R8 | 不写问候开场 | 85% 人类回复第一行即内容；Konrad 0/139 |
| R9 | 不写 meta 套话（hope this helps / let me know / feel free / would you prefer） | 人类回复 4.6% vs 我方 50% |
| R10 | 逐段交错引用，禁顶部回复 | 人类回复 1.7% 顶回；Konrad 0/139 |
| R11 | 注释块 ≤ **2** 行（带寄存器值/位号才行），且不得复述 commit message | 人类块中位 1 行、61% ≤2 行；我方中位 3、最长 11 |
| R12 | cover letter 对准人类补丁中位（14 行） | 我方 0/N 中位 p86、最差 p95 |
| — | AI 披露压成一句（放 trailer 区），不写成段 | 披露词频 150/1000 vs 人类 1.3/1000 |

同时把「触发词」补了 `chatty`/`回信太长`，「投前机器自查」补了 `--reply` 一行。

### 4.2 记忆 `~/.pi/agent/rules/cross-project.md`

放在全局（不放项目 `.pi/memory/MEMORY.md`）—— 判断依据：这条约束**不属 y700 设备事实，而是跨仓的上游
交流纪律**（跨项目 rules 现已是「判据可信度 / adb / 虚拟屏 / 边界条件 / 工作偏好」这类跨仓硬线的家）。
新增末节 `## 上游邮件/注释长度硬线（2026-12-08 立，判据 = 10,000 封 LKML 实测；规则书 = 技能 upstream-kernel-style §7）`，
正文 **1 条**（回信 ≤12 行 / 不寒暄 / meta 套话 / 交错引用 / 注释块 ≤2 行 / cover 对准 14 行 + 机检入口 + 报告指针）。

### 4.3 机器检查 `scripts/msg-style-check.py`（+112 行，**零删除，未放宽任何 RED**）

```
$ git diff --stat scripts/msg-style-check.py
 scripts/msg-style-check.py | 112 ++++++++++++++++++++++++++++++++++++++++++++
```
- 新增 `--reply <file|dir>` 模式 + `reply_findings()`：**R7** 自有行数 >12 warn / >22 `WARN(HIGH)`；
  **R8** 问候开场；**R9** meta 套话（>1 处才报）；**R10** 顶部回复。退出码语义不变（0 绿 / 2 warn）。
- 极性控制：selftest 从 18 例扩到 **22 例**（`reply POS 全命中` / `reply NEG 交错短回复` /
  `reply POS 顶部回复` / `reply NEG 引用在前作答在后`），**22/22 PASS**；原 R1–R6 的 18 例全绿未动。
- **抓到一个真阳性反转**：拿它检查本 lane 自己的回信稿时 R9 误报 —— 因为稿子把 `hope this helps`
  当**反例写在引号里**。已修（`"..."`/`` `...` `` 内的命中不计），并把该例留作验证：修前 WARN、修后 GREEN。
- 真实历史回信扫描（只报 warn，不阻断）：`out/mail-20261203/m4c-loic-reply.txt` 19 行 + 问候、
  `panel-v3-4of4-reply-A.txt` 20 行 + 问候、`out/mail-20261125/re-venkat-battmgr-v2.txt` 33 行 + 问候、
  `out/mail-20261130/fdo-343-reply.md` 48 行 —— 与本节统计方向一致。
  **已知噪声**：`--reply <dir>` 会把 `SENT.md`/`APPROVAL-REQUEST.md` 这类内部文档当回信扫，
  实用时按单文件调用（技能里已写）。

---

## 5. 回信稿

`out/konrad-style-tuning-20261208/reply.body.md` —— **8 行 / 738 字符**（≤8 行、≤900 字符双达标），
`msg-style-check.py --reply` 判 **GREEN**（自身即规则的正样本）。要点：真实语料与窗口 → 偏差在
cover/quotes/回复长度与注释块 → 3 条硬线 → 每条带分位、`--reply` 机检、技能路径 → AI 披露一句。
**未投**。

---

## 6. 投递状态：被频率门挡（不是内容问题）

```
$ python3 scripts/send-rate.py --check --to konrad.dybcio@oss.qualcomm.com
❌ 拒发：1 个频率键在 2026-12-08 已用满（oss.qualcomm.com）
  oss.qualcomm.com   BLOCKED   2026-12-08T00:39:32Z(aw86927-v5-prep-20261207)
```

- 原因：今日 00:39Z 已向该域投过 aw86927 v5（本 lane 之前）。
- 处置（按任务口径）：**只出稿、不投**，登记待办 = **最早 2026-12-09 UTC 日界之后**重跑
  `send-rate.py --check --to konrad.dybcio@oss.qualcomm.com` 与 `scripts/send-approval.sh --request`，通过后再发。
- 未写 `SENT.md`（本轮无发送事实，写了就是造假）。

其余边界：未 `git commit` 主仓、未 push、未改 `TASKS/`；本仓只写 `reports/` 与 `out/konrad-style-tuning-20261208/`
（技能与 rules 在 `~/.pi/agent/` 下，不在本仓）。

---

## 7. 结论与残余不确定性

- **结论**：Konrad 的抱怨在数据上可定位到三个具体面 —— cover letter 长度（p86/p95）、注释块
  （我方中位 3 行 vs 人类中位 1 行）、以及回复域的口吻（顶回 50%、meta 套话 50%、问候 25%）。
  单补丁 commit message 本来就在中位，**不要连带砍**。规则已按这些分位落进技能 §7 + 全局 rules +
  `--reply` 机检，回信稿按同一套规则写成 8 行。
- **残余**：① 我方样本小（主窗 20 封 / 全窗 91 封，回复仅 4/10 封）⇒ 回复域的比例数字（50%）是方向而非
  点估计，规则阈值一律取**人类分布分位**而不是「我方差值」，避免小样本过拟合；② 段落数受签名段污染，
  只作副证；③ n-gram 面被自动生成行（`Link:`/diffstat）主导，未做停机词组级别的进一步剥离。
