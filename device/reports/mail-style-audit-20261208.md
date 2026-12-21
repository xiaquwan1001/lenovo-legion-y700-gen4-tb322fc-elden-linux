# 2026-12-01..12-08 已发出邮件风格回审

> 判据 = 上游维护者反复提的「不要啰唆、不要频繁、要精准」。触发原话两条：
> Konrad Dybcio 2026-12-08 *"Your LLM keeps generating overly chatty comments again and again"*；
> Krzysztof Kozlowski / Marcel Holtmann 点名版本太频。
> **本报告只读不写**：没有发信、没有改动任何已发出的信。唯一代码改动 = `scripts/msg-style-check.py`（只加规则 + 扩 selftest）。
>
> 复现入口（每个数字都能落到一条命令）：
> ```bash
> python3 scripts/send-rate.py --stats --days 8
> awk -F'\t' '$1>="2026-12-01" && $1<"2026-12-09" {n+=$5;c++} END{print c,n}' versions/send-log.tsv
> python3 scripts/msg-style-check.py --reply <file>          # 逐封回信
> python3 scripts/msg-style-check.py --selftest               # 25 例，退出码 0
> ```
> 语料与分位表（r61 留下的，未重取）：`out/konrad-style-tuning-20261208/corpus/{percentiles.json,records.jsonl.gz,stats.json}`。

---

## 0. 一页结论

| 项 | 值 |
|---|---|
| 窗口内**真发出** | **35 次投递 / 89 封**（`versions/send-log.tsv`，全 `Result: 250`）+ **1 封台账漏登**（`re-widgets-mark-brown`，lore 有档、`Sent Items` 有 MID）= **90 封** |
| dry-run（不计） | `out/mail-20261202/logs/dry-run-*.txt` 9 份、`out/mail-20261203/logs/dry-run-0004-dwc3.txt`、`out/mail-20261204/logs/dry-run-panel-v3-low-reply.txt`，共 **11 份** |
| 可落盘复核正文 | **69 / 90 封**（缺的 21 封 = nt36536-ts v1/v2/v3，同一目录被 v4 覆盖） |
| 回信：中位自有行数 / 字符（本报告口径，去引用/去落款/去披露） | **13 行 / 799 字符**（n=14） |
| cover letter：中位自有行数 / 字符 | **22 行 / 1363 字符**（n=8） |
| 单补丁 commit message：中位 | **10 行 / 591 字符**（n=39） |
| **超 LKML 人类 p86 的封数（同类对照，唯一正确口径）** | **回信 5/10（按字符）/ 2/10（按行）**，最大 p89.3；cover **0/9**（最大 p74.2）；单补丁 **0/72**（最大 p76.6） |
| 超 p86 的封数（r61 用的「全体人类消息」池） | 4 封按行 / 5 封按字符，**其中 4 封是 cover** —— 见 §2.2，这是口径错误 |
| 检查器**漏判** | 修掉 **3 封**（loic / mathieu / sashiko），剩 **4 条**列成清单未修（其中 2 条需裁定） |
| 检查器**误红** | 修掉 **2 封**（m1u6-merge、panel-4of4-B 的 R7 只由样板行触发），另有 **2 封**在临界（gregkh 11 行、gopikrishna-withdraw 12 行） |
| 重写示范 | **5 封**（§4） |
| selftest | 22 → **25 例，全 PASS，退出码 0** |

**一句话结论**：这 8 天真正越界的是**回信**（同类分位最高 p89.3 / p90.1，5/10 超人类 p86，11/14 被检查器判 warn），
不是 cover、更不是单补丁 message；而 r61 报告把 cover 判成 p86/p95 是**拿 cover 去比全体人类消息**造成的
口径错误（同类对照只有 p43–p74）。下一版该改的是**回信**（长度 + 开头客套 + 逐条结构）。

---

## 1. 逐封表

### 1.1 清点口径

- **真发出**判据：`versions/send-log.tsv` 有行 **且** 对应 `logs/sent-*.txt` 里 `Result: 250`（或 manual 行 + `SENT.md`/`Sent Items` 的 MID）。dry-run 的 `logs/dry-run-*.txt` 里写 `Dry-OK … Result: OK`，全表另列不计。
- 正文落盘位置：补丁系列 = `patches/upstream/<系列>/[v<N>-]0000-cover-letter.patch` + 各 `000N-*.patch`；回信 = `out/mail-<日期>/re-*.txt` / `reply-*.txt` / `d-round/*.txt`。
- 度量函数与 `scripts/msg-style-check.py` 的 own-text 口径一致：去引用 `>` 行、去 `--`/`---` 之后、去 `Regards,/姓名` 落款、去 AI 披露段（≥5 行的合并段只截披露行）。
- **只有 69/90 有正文**：`nt36536-ts` v1/v2/v3 共用 `patches/upstream/nt36536-ts-20261201/`，三版被 v4 覆盖（同源 21 封无法逐字复核，只能按 v4 计量）。

### 1.2 回信（n=14，唯一越界的一类）

`checker` 列 = 改后 `scripts/msg-style-check.py --reply` 的命中规则；`pct` 列 = §2 的**同类**百分位。

| 发出 (UTC) | 对象 | 行 | 字符 | 段 | 披露 | 问候 | meta | 顶回 | 列表项 | checker | 同类 pct（行/字符） |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 12-01 13:08 | konrad（pcie vdda 认收） | 6 | 350 | 2 | ✓ | ✓ | 0 | 0 | 0 | R8 | 无档 |
| 12-01 13:08 | luca（flash-led 撤回） | 13 | 747 | 2 | ✓ | ✓ | 0 | 0 | 0 | R7,R8 | 无档 |
| 12-01 13:12 | gregkh（dwc3 撤回） | 6 | 375 | 1 | ✓ | ✗ | 0 | 0 | 0 | GREEN | 无档 |
| 12-02 00:31 | mark-brown（widgets） | 16 | 899 | 5 | ✓ | ✓ | 0 | 0 | 0 | R7,R8 | **p89.3 / p89.9** |
| 12-02 01:42 | coresight-owner（订阅催批） | 14 | 805 | 4 | ✗ | ✓ | 0 | 0 | 0 | R7,R8 | 无档（列表未归档） |
| 12-02 15:18 | srinivas（widgets） | 16 | 1017 | 2 | ✓ | ✗ | 0 | 0 | 0 | R7 | **p85.7 / p90.1** |
| 12-02 15:18 | krzysztof（ts 频率） | 16 | 995 | 3 | ✓ | ✗ | 0 | 0 | 2 | R7 | **p84.3 / p89.2** |
| 12-02 15:18 | mathieu（coresight） | 13 | 799 | 2 | ✓ | ✗ | 0 | 0 | 0 | R7,R9b | 无档（不在 lore 池） |
| 12-03 14:37 | loic（camss 四答） | 17 | 909 | 3 | ✓ | ✓ | **2** | 0 | 4 | R7,R8,R9 | **p84.3 / p86.6** |
| 12-03 14:50 | gopikrishna（remoteproc 合流） | 12 | 602 | 2 | ✓ | ✓ | 0 | 0 | 0 | R8 | p73.9 / p76.5 |
| 12-03 14:52 | neil（panel 4/4 撤回） | 11 | 593 | 3 | ✓ | ✓ | 0 | 0 | 0 | R8 | p70.7 / p76.1 |
| 12-04 06:30 | gopikrishna（撤件） | 8 | 401 | 3 | ✓ | ✗ | 0 | 0 | 0 | GREEN | p66.3 / p64.8 |
| 12-04 09:04 | neil（sashiko [Low]） | 16 | 960 | 5 | ✓ | ✓ | **2** | 0 | 2 | R7,R8,R9b | **p88.1 / p90.1** |
| 12-05 14:59 | marcel（频率道歉） | 18 | 1285 | 5 | ✓ | ✗ | 0 | 0 | 0 | R7 | 无档（lore 只收到拆开的 2 封 2L/5L） |

合计：**11/14 判 warn**，3 绿；问候 8/14（57%，人类 15%）；meta 套话 2/14 命中词表、另有 2 封整行客套；
顶回 **0/14**（这一窗口没人写顶部回复——但也没人写过引用，**R10 本窗口是空跑**）；
AI 披露 13/14（87% 的回信带披露段，人类 1.3/1000）。

### 1.3 cover letter（n=8，逐个都在人类分布内）

| 发出 | 系列 | 行 | 字符 | 披露 | 并列清单项 | 同类 pct（行） |
|---|---|---|---|---|---|---|
| 12-01 14:03 | aw88461 v3 (0/2) | 22 | 1433 | ✓ | 0 | **p74.2** |
| 12-01 18:39 | panel v2 (0/4) | 25 | 1449 | ✓ | 3 | p58.9 |
| 12-02 17:09 | panel v3 (0/4) | 22 | 1299 | ✓ | 3 | p43.3 |
| 12-02 17:09 | mdss v6 (0/3) | 22 | 1363 | ✓ | 3 | p32.5 |
| 12-05 09:59 | wcn7861-bt v1 (0/2) | 15 | 934 | ✗ | 0 | p23.2 |
| 12-05 13:00 | wcn7861-bt v2 (0/2) | 23 | 1245 | ✗ | 5 | p40.5 |
| 12-06 22:04 | elden dts delta (0/1) | 20 | 1341 | ✓ | 0 | p43.3 |
| 12-08 08:39 | aw86927 v5 (0/6) | 21 | 1433 | ✓ | 0 | p53.8 |

（同类 pct = 该封在 `percentiles.json['us']` 的 analyze2 行数 → 人类 **cover** 池的分位；该行数含 git shortlog+diffstat，
与人类侧同函数所以可比，但**绝对行数**不要和「作者散文行数」混引，见 §2.2。8 封全部 < p86。）

### 1.4 单补丁 commit message（n=39，全部在人类中位附近）

`p50 = 10 行 / 591 字符`，最长 23 行（mdss v6 3/3）。**没有一封超同类 p86（30 行 / 1 763 字符）**。
→ 与 r61 §3 第 7 条一致：**这一面本来就没问题，不要连带砍**。

| 系列 / 单件 | 行 p50 | 字符 p50 | 最长 |
|---|---|---|---|
| aw88461 v3（2 枚） | 7 | 483 | 9 行 / 611 |
| panel v2 v3（各 4 枚） | 10 | 546 | 14 行 / 802 |
| mdss v6（3 枚） | 12 | 771 | 23 行 / 1377 |
| nt36536-ts v4/v5（各 7 枚） | 10 | 604 | 13 行 / 892 |
| wcn7861-bt v1/v2/v4（5 枚） | 9 | 542 | 10 行 / 686 |
| elden dts delta（1 枚） | 14 | 830 | — |
| aw86927 v5（6 枚） | 8 | 497 | 16 行 / 971 |
| 独立单件（8 枚） | 13 | 844 | 16 行 / 1056 |

---

## 2. 与 LKML 基准对照

### 2.1 人类基准（`records.jsonl.gz` 现算，非转述）

```bash
python3 - <<'EOF'
import gzip, json, re
rows = [json.loads(l) for l in gzip.open(
    'out/konrad-style-tuning-20261208/corpus/records.jsonl.gz', 'rt')]
hum = [r for r in rows if not r['bot'] and not r['us']]        # n=20148
def cls(r):                       # 用 email 自带的 reply/patch 判据，不要只靠 Subject 前缀
    if r['reply']: return 'reply'
    if r['patch']:
        return 'cover' if re.search(r'\[PATCH[^\]]*\s0/\d+\]', r['subj']) else 'patch'
    return 'other'
for c in ('cover', 'patch', 'reply'):
    v  = sorted(r['own_lines'] for r in hum if cls(r) == c)
    ch = sorted(r['own_chars'] for r in hum if cls(r) == c)
    q  = lambda a, p: a[int(round(p * (len(a) - 1)))]
    print(c, len(v), [q(v, p) for p in (.5, .75, .86, .9)], q(ch, .5), q(ch, .86))
EOF
```
（实跑输出：`cover 1052 [31,53,78,94] 1698 4373` / `patch 9555 [13,22,30,36] 744 1763` /
`reply 9270 [7,12,18,21] 274 902`。**只用 Subject 前缀分类会把非补丁邮件算进 patch 池**，得到 `patch 9826 / p86=31`，本报告一律用上面的 email-flag 版。）

| 类（全窗，人类 n=20 148） | 自有行数 p50 / p75 / p86 / p90 | 自有字符 p50 / p86 |
|---|---|---|
| **cover（0/N）** n=1 052 | 31 / 53 / **78** / 94 | 1 698 / 4 373 |
| **单补丁（1..N/N）** n=9 555 | 13 / 22 / **30** / 36 | 744 / 1 763 |
| **回信（Re:）** n=9 270 | 7 / 12 / **18** / 21 | 274 / 902 |

主窗（12-04 04:55Z .. 12-08 03:33Z，n=9 491）同口径只差 1–2 行，结论不变。
这三行就是本报告全部「p86」的出处；**同一封邮件必须比同一类**。

### 2.2 ⚠️ 对 r61 报告的一处口径更正

`reports/konrad-lkml-style-r61-20261208.md` §3 的「cover letter 中位 **p86**、最差 **p95.5**」是把我们的
cover 放进了**全体人类消息池**（p50=10 行 / 552 字符）算的，而不是放进**人类 cover 池**（p50=31 行）。
复算（`percentiles.json['us']` 的 `own_lines` × `records.jsonl.gz` 的同类分布）：

| 类 | n | r61 口径（全体人类消息）中位 pct / 最大 | **同类口径**中位 pct / 最大 | 结论 |
|---|---|---|---|---|
| cover | 9 | 85.2 / **95.4** | **43.3 / 74.2** | r61 高估约 40 个分位点 |
| 单补丁 | 72 | 50.1 / 79.8 | 34.6 / 74.0 | 一致 |
| 回信 | 10 | 71.5 / 78.5 | **84.3 / 89.3**（5/10 字符超 p86、2/10 行超 p86） | r61 **低估**约 13 个分位点 |

后果是**优先级被排反了**：r61 把最紧的规则（R12「cover 对准 14 行」）压在 cover 上，
而 cover 实际上在人类 cover 的 p43–p74；真正到 p84–p90 的是回信。人类 cover 的中位是 31 行（含 shortlog+diffstat），
拿它去对「补丁 message 中位 14 行」是两类混算。

> 口径保留：`percentiles.json` 的 `own_lines` 含 git shortlog 与 diffstat（同一封 aw88461 v3 cover：表里 53 行，
> 去掉 shortlog+diffstat 后 22 行）。人类侧同一函数也含，所以 pct 本身可比；但**绝对行数**不能和
> 「作者散文中位」混着引用。§1.3 的「行」列是去 shortlog 后的作者散文。

### 2.3 逐项指纹对照

| 指标 | 人类（回信域） | 我方 14 封回信 | 判 |
|---|---|---|---|
| 自有行数中位 | 7（p86=18） | **13**（p86 以上 2 封） | ✗ 越界 |
| 自有字符中位 | 274（p86=902） | **799**（同类 p86 以上 **5** 封，最大 p90.1） | ✗ 越界 |
| 问候开场 | 15.0% | **8/14 = 57%** | ✗ |
| meta 套话 | 4.6% | 4/14 = 29%（词表）+ 2/14 整行客套 | ✗ |
| 顶部回复 | 1.7% | 0/14（也 0 引用） | ✓（本窗口空跑） |
| 并列清单项 ≥3 | — | 3/14（loic 4 项、srinivas 2、sashiko 2） | 中性 |
| 注释块 cmt_max | 中位 1，61% ≤2 | 38 封带注释，中位 6，最长 11 | ✗（Konrad 点名的面） |
| 单补丁 message | 中位 13 行 / 744 | 10 行 / 591 | ✓ 偏短，别动 |
| cover letter | 中位 31 行 | 22 行 | ✓ 偏短，别动 |

---

## 3. 检查器回放：漏判与误红

### 3.1 复现

```bash
python3 scripts/msg-style-check.py --reply out/mail-20261203/m4c-loic-reply.txt   # 改后：R7,R8,R9
python3 scripts/msg-style-check.py --selftest                                     # 25 例 PASS / rc=0
git diff --stat scripts/msg-style-check.py   # 1 file changed, 91 insertions(+), 8 deletions(-)
```

### 3.2 误红（判了但人不该判）——已修

| # | 现象 | 根因 | 修法 |
|---|---|---|---|
| F1 | `m1u6-merge-reply.txt`（14 行）与 `panel-v3-4of4-reply-B.txt`（13 行）被 R7 判 warn，但作者正文只有 **12 / 11** 行 | 只把 `--`（两短横）当签名分隔；我方回信一律写 `---`，于是**强制的 AI 披露段 + `Regards,/姓名`** 被算成正文，每封多 4–5 行 | ① `---` 也认，且只在「尾部 ≤6 行且含披露或落款」时才算分隔线（避免把 .md 草稿里的水平线当分隔而静默截断）；② 尾部落款（`Regards,` + 姓名）单独剥 |
| F2 | 同上，另一层 | 披露段是政策样板，与作者啰唆无关 | 新增 `_drop_disclosure_paragraphs()`：段首 2 行内出现披露标记且段 ≤5 行 → 不计正文 |
| F3 | 报文里印出 `15%%`、`4.6%%` | 该条 `findings.append` 没有 `%` 格式化参数，`%%` 没转义 | 去掉多余 `%` |

临界提示：`reply-0004-dwc3-usb-psy-name-withdraw.txt` 改前 11 行、`withdraw-m1u6-pas.txt` 改前 12 行
（R7 门槛就是 12）——**再多个一行样板就假红**。修后分别为 6 / 8 行，离界很远。

### 3.3 漏判（人该判红但没判）——已修 3 封

| # | 文件 | 该红的原因 | 漏判根因 | 修法 |
|---|---|---|---|---|
| M1 | `out/mail-20261203/m4c-loic-reply.txt` | `"Sorry for the late reply, and thanks for reading it. Point by point:"` 是典型开场客套 | 词表里既没有 `sorry for the late reply`，也没有 `thanks for reading` | R9 词表补 4 类：`sorry for the (late reply\|delay\|noise\|churn)`、`sorry about that`、`apologies for the …`、`thanks for (reading\|reviewing\|looking at it)` |
| M2 | `out/mail-20261202/d-round/4-mathieu-poirier.txt` | 末段 `feel\nfree to ignore` 跨行折行 | 逐行匹配：折行把 `feel free` 切断（回信是 75 列硬折行，**这是系统性缺陷**） | 匹配前 `re.sub(r"\s+", " ", …)` 归一空白 |
| M3 | `out/mail-20261202/d-round/4-mathieu-poirier.txt`、`out/mail-20261204/panel-v3-sashiko-low-reply.txt` | 整行只有 `Thanks for the clarification.` / `Thanks for the review.` —— Konrad 点名的那类填充句 | `R9_META_LIMIT = 1`（命中 >1 处才报）把它放过了 | 新增 **R9b**：整行只有客套话（`^(thanks\|thank you\|cheers\|sorry\|apologies)…` 且 ≤40 字符）→ **单条也判 warn** |

另把 R9 的捕获组改成非捕获组：原来 `findall` 返回元组，报文里 `", ".join({h[0] …})` 只能印出第一组（实测印成 `, the`）。

### 3.4 漏判——未修，列清单（每条：文件 + 行 + 建议规则 + 反例）

| # | 位置 | 现象 | 建议规则 | 反例 / 为什么没自动修 |
|---|---|---|---|---|
| U1 | `scripts/msg-style-check.py` `R9_META_LIMIT = 1` | 只有**一处** meta 套话的回信仍然绿（`feel free to ignore` 单独出现时） | 阈值降到 `0`（命中即 warn） | 需要裁定：人类回信 4.6% 带 meta，Konrad 自己也写 `Sorry, this is slop`（是认错不是客套）。降低阈值会连带判到「承认错误」类句子 → **请裁定** |
| U2 | `COVER_MAX_LINES = 30`（第 118 行） | 8 封 cover 全绿，但人类 cover 中位 31 行/单补丁中位 13 行——**这两个阈值不来自实测**（30 行 ≈ 单补丁 p86，用在 cover 上等于放行） | 按类分阈值：cover 用人类 cover p86=78 行或 p75=53；单补丁用 p86=30（现值） | 会让 12-01 的两封 53 行 cover 从 GREEN 变 warn；属规则语义变更 → **请裁定** |
| U3 | `--reply <dir>` | 把 `SENT.md`、`APPROVAL-REQUEST.md`、`reply-krzysztof-rate.md` 这类内部文档当回信扫（同一封 marcel 回信：.md 包壳算 32 行，真正文 18 行） | 只扫 `re-*.txt` / `reply-*.txt`，或要求文件首行是 `To:`/`Subject:` | 修法会改变 CLI 契约（技能里已写「按单文件调用」），但**目录模式仍会假红** |
| U4 | R10 顶部回复 | 本窗口 14 封回信**全是无引用**写法，R10 从未被真实数据触发 | 无引用回信（`qlines == 0` 且正文 >12 行）应单独提示「没逐段交错引用」 | 新规则需要人类对照数据（人类 5 600/9 491 是 no-quote，即不引用其实很常见）→ 反例太强，不宜加 |

### 3.4b L0 裁定（2026-12-08，第六十三轮）

| # | 裁定 | 理由（一句） | 落地 |
|---|---|---|---|
| U1 | **不降**，`R9_META_LIMIT` 保持 1 | 「单处 meta」是礼貌不是填充；降成 0 会连带判红认错句（Konrad 自己写 `Sorry, this is slop`），反例就在语料里 | 无改动 |
| U2 | **采纳，但方向纠正**：不是「GREEN→warn」，而是旧值 30 本来就把**人类 p75 以上**的 cover 判 RED（过度严，等于放行单补丁口径去打 cover） | 阈值得按类标定：人类 cover 中位 31 / p75 53 / p86 78 | `COVER_MAX_LINES` 30→**78**（p86，RED）+ 新增 `COVER_WARN_LINES`=**53**（p75，WARN）；单补丁仍走 `BODY_MAX_LINES` |
| U3 | 不采纳 | 改 `--reply <dir>` 的 CLI 契约收益低，目录模式误红可由 `re-*.txt`/`reply-*.txt` 命名自律避免 | 无改动 |
| U4 | 不采纳 | 人类 5 600/9 491 封回信本身就不引用，加规则会大面积误红 | 无改动 |

**U2 的判别力自证**：`--selftest` 22 → **28 例**（新增 `cover 60 行 ⇒ WARN`、`cover 80 行 ⇒ RED`，外加本 lane 已加的 3 例），全 PASS；
阴性对照 = 把两个常量改回 30 后跑 `--selftest` ⇒ **FAIL**（60 行 cover 从 WARN 变 RED），说明新例真的咬住了阈值。

### 3.5 改动与自检

- `git diff --stat scripts/msg-style-check.py` → `1 file changed, 91 insertions(+), 8 deletions(-)`；**没有放宽任何既有 RED**，退出码语义不变（0 绿 / 1 红 / 2 warn）。
- selftest **22 → 25 例**（`--selftest` 打印 25 行 `[ok]` + 1 行 `PASS`），全 PASS，`echo $?` = **0**。新增 3 例都是**能判死修复**的：
  - `reply NEG 披露+落款不计长`：10 行正文 + 3 行披露 + 落款 → 期望绿（回退 F1/F2 即 FAIL，改前算 16 行）；
  - `reply POS 折行套话`：`feel\nfree` + `let me\nknow` → 期望红（回退空白归一即 FAIL）；
  - `reply POS 整行客套`：`Thanks for the review.` 单独一行 → 期望红（回退 R9b 即 FAIL）。

---

## 4. 重写示范（只写进报告，**原文件未动**）

规则：一段一件事、删开场客套、删结尾套话、删「我们会改流程」的自我叙述、把列表压成散文、保留全部技术事实。

### 4.1 `marcel-send-rate`（18 行 / 1285 字符 → **7 行 / 约 330 字符**）

> 原（节选，全文见 `out/mail-20261205/reply-krzysztof-rate.md`）
> ```
> You're right, and apologies — that was our mistake, twice over: v1 went out at
> 01:59Z and v2 at 05:00Z the same day, with an identical recipient set.
>
> It wasn't a decision to ignore the feedback; our send path had gates for content,
> recipients and sign-off, but nothing that looked at how often a given person had
> already received a version that day. That is now a hard gate on our side: one
> send per recipient domain, per mailing list and per patch series per UTC day, and
> a same-day respin of an already-sent series is rejected before it can leave the
> machine. The check is driven off the send logs, so it cannot be skipped by
> forgetting to record something.
>
> For this series specifically: nothing is being sent today, and I won't send
> another version unless there is something substantive for you to look at. For
> reference, v2's only behavioural change was the binding example …
> ```

重写：

```
You're right: v1 went out at 01:59Z, v2 at 05:00Z the same day, same recipients.
Our send path had no rate gate; it now rejects a same-day respin of an
already-sent series, driven off the send logs.

Nothing is going out today. v2's only behavioural change is the binding example
(max-speed 8000000 -> 3200000, matching qca_get_baudrate_value()); the driver
patch is byte-identical to v1. Next post only with something substantive.
```

删掉的：`apologies — that was our mistake, twice over`、第 2 段整段流程自述（3 句）、结尾 `I'll resend only when…`（与第 2 段重复）。保留的：时间戳、门禁机制一句、v2 差异一句。

### 4.2 `loic-camss`（17 行 / 909 字符 → **9 行 / 约 470 字符**）

原结构 = `Hi Loic,` + `Sorry for the late reply, and thanks for reading it. Point by point:` + 4 项编号 + `No v3 has been sent…` + 落款。

```
Point by point:

1. Walk shape: taken, no change.
2. -ENOTUNIQ is worse than a loud error -- it hits the plain break at
   camss-video.c:284-285, so the walk ends and the helper returns 0 with nothing
   started, stopped or logged. Every entity on the walk has one sink pad
   (camss-vfe.h:22-24, camss-csid.h:21-23).
3. Two enabled source links on a VFE is Bryan's pixel-path series; I won't guess
   its shape here.
4. v3, if wanted now: three lines at 284 -- treat -ENOLINK as end of pipeline,
   return any other error -- so -ENOTUNIQ fails in video_start_streaming.
   v2 still applies to current master.
```

删掉的：`Hi Loic,`、`Sorry for the late reply, and thanks for reading it.`、`Regards, Qianhui`。
四项编号保留（真并列，human 也这么写）；每项压到 2 行以内。

### 4.3 `mark-brown-widgets`（16 行 / 899 字符 → **8 行 / 约 480 字符**）

原首段 5 行解释自己的失误 + `Sorry about that.` + 第 2 段再讲一遍「三者无依赖」+ 第 3 段链接 + 第 4 段再讲一遍证据。

```
You're right: three unrelated binding patches sent as three separate mails, but
I left the "n/3" numbering on and sent no cover letter, so it looked like a
series with a missing head. Re-sent as a standalone [PATCH] with its own
recipient list (unchanged content):
https://lore.kernel.org/all/20261202003154.1321334-1-xiaqinghuan@mail.ustc.edu.cn/

The claim: sound/soc/qcom/common.c:198 reads "widgets" via
snd_soc_of_parse_audio_simple_widgets(); qcom,apq8016-sbc-sndcard.yaml already
documents it; qcom,sm8250.yaml does not.
```

删掉的：`Hello Mark,`、`Sorry about that.`、第 2 段整段（「The three have no interdependency…」与首段重复）、
第 4 段的「The content is unchanged from the patch you replied to」（已在第 1 段说过）。

### 4.4 `srinivas-widgets`（16 行 / 1017 字符 → **8 行 / 约 430 字符**）

原 = 一段 6 行枚举 5 个 in-tree DTS 行号（`grep` 输出）+ 一段 10 行讲本地消费方 + 结尾二选一提问。

```
You're right: "widgets" appears in five in-tree DTs, all msm8916 boards under
qcom,apq8016-sbc-sndcard; no DT using qcom,sm8250.yaml declares it.

My consumer is a local sm8750-sndcard node; qcom,sm8250.yaml:157 sets
additionalProperties: false, so that node fails dtbs_check while "widgets" is
undocumented. I'll carry the binding change in the board series that adds the
consumer. If a real consumer under this binding lands later, should the property
be documented in qcom,sm8250.yaml alongside it, or in a board-specific binding?
```

删掉的：5 个文件行号的清单（`grep -rln` 一行可复现，不必抄进来）；
`Auditing the DTs:` 这类开场；`That DT is not upstream, and` 的解释性从句。

### 4.5 `neil-sashiko-low`（16 行 / 960 字符 → **8 行 / 约 470 字符**）

原 = `Hi,` + 披露段（3 行）+ `Thanks for the review.` + 2 个 `- [Low] …` 条目（带 4 个文件行号） + 1 段 [Medium] 处置 + `Would you prefer …?`

```
- [Low] "overly broad locking claim": agreed, scope it to the four drm_panel
  helpers. Four panel drivers still read the flags without follower_lock
  (backlight ->update_status() path); the message should say no more than that.
- [Low] stale follower_lock doc: agreed (include/drm/drm_panel.h).
- [Medium] v2 race: addressed in v3 -- the four helpers take follower_lock
  before reading the state.

v4 respin of the single patch, or a follow-up for the two doc fixes? No v4 sent
yet.
```

删掉的：`Hi,`、`Thanks for the review.`、披露段（改放 trailer 一句，见 §5 R3）、
四个 `panel-*.c:NNN` 行号（`grep follower_lock` 可复现，且它们随基线漂移）。

**共同模式**（5 封都是同一套）：
① 开场 `Hi X,` + 一句 `Sorry for…/Thanks for…` → 删；
② 把「我为什么会错」讲成 3–5 行叙事 → 压成 1 行事实；
③ 同一件事在首段和末段各说一遍 → 留一处；
④ 文件行号清单抄进正文 → 留可复现命令，不抄；
⑤ 「我们会改流程/下次一定」自我承诺 → 删（对方要的是这一封的行为，不是承诺）。

---

## 5. 结论：下一版怎么改稿

**改稿顺序按「同类分位」排，不按 r61 的全体池**（§2.2）：

| 优先级 | 面 | 证据 | 动作 |
|---|---|---|---|
| **P0** | **回信长度** | 同类 p50 = p84.3 行 / p86.6 字符；5/10 超 p86 字符；最长 18 行 / 1285 字符 | 先把「≤12 行 / ≤600 字符」当硬线（人类 p86 字符 = 902，我方中位已 799）；长度超线就按 §4 的五条模式压 |
| **P0** | **回信开场** | 问候 8/14 = 57%（人类 15%）；整行客套 2 封 + 词表 meta 4 封 | 删 `Hi X,`、`Thanks for the review.`、`Sorry for the late reply`；第一行就是内容 |
| **P1** | **注释块** | `percentiles.json['us']`：38 封带注释，`cmt_max` 中位 **6**、最长 **11**；人类中位 **1**、61% ≤2 | Konrad 2026-12-08 点名的面。检查器 R1 的阈值是 `.c ≥5 行 / .dts ≥4 行`（且含寄存器引用即豁免），**比 LKML 实测中位 1 行宽得多**，所以这 8 天 R1 全绿而 Konrad 仍在抱怨 → 阈值待重定（同类口径：人类注释块 p50=1、p75=4） |
| **P1** | **AI 披露位置** | 13/14 回信带披露段（人类 1.3/1000），且占 3–4 行 | 压成 trailer 一句 `Prepared with AI assistance; reviewed and edited by me.`（检查器已不计长度，但读者仍要读） |
| **P2** | **cover letter** | 同类 p43–p74，**低于**人类中位 | **不要再压**；r61 的 R12 按错误基线定的，建议改为「对准人类 cover p50=31 行 / 单补丁 13 行」的分类阈值 |
| **P2** | **单补丁 message** | 同类 p34.6，中位 10 行 / 591 字符，人类 13 / 744 | **保持现状**，别被 R12 连带砍短 |
| — | **版本频率** | 12-02 一天 nt36536-ts 发了 v1–v5（03:40Z/06:14Z/09:10Z 三连），Marcel 已点名 | `scripts/send-rate.py` 的「同域/同列表/同系列每 UTC 日一次」已是硬门（12-05 起），本轮无需改 |

**检查器侧待裁定两条**（§3.4 U1、U2）：`R9_META_LIMIT` 要不要降到 0；`COVER_MAX_LINES` 要不要按类拆阈值
（cover 78 / 单补丁 30）。两条都改变判红语义，不在本轮擅自动。

---

## 6. 边界与残余

- 未发信、未改任何已发出的信；未 `git commit`；未碰 `TASKS/**`、`INDEX.md`、`PITFALLS/**`、`.pi/pending/ledger.jsonl`；未碰设备。
- 台 1 封漏登：`re-widgets-mark-brown`（12-02 00:31 批）在 `versions/send-log.tsv` **无行**，但 lore 有档
  （`percentiles.json` 里 `02 Dec 2026 08:33 1115 21 Re: [PATCH 3/3] …`）、`Sent Items` 有 MID ⇒ 已计入 90 封。
  **建议**（不在本轮写）：补一行 `--record`。
- 21 封（nt36536-ts v1/v2/v3）无独立正文可核，只能按同一个 v4 目录计量。
- 披露段是否算「正文」是度量口径问题：本报告与检查器都把它排除；若上游读者算进去，各封回信 +3–4 行。
- `records.jsonl.gz` 是 r61 留下的派生数据（原始 275 MB mbox 已删）；本报告的人类基准**复算自该派生件，未重取语料**。
