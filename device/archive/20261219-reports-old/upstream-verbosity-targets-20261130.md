# 上游「不 blurp」的量化靶子 — 工单 P（2026-11-30）

> 对象：`guidog`（Guido Günther）对 `phosh!2013` 的批评——「…otherwise I won't be able to respond on
> this in the future as **reading the blurp takes a lot of time**」（原文逐字，`phosh!2013` note
> 2026-11-30T06:51:23Z）。
> 本文件回答一个问题：**他说的「blurp」在数字上到底是什么**，好让手工润色有靶子而不是靠感觉。
> 全部数据来自 GitLab 只读 GET（`gitlab.gnome.org/api/v4`，`PRIVATE-TOKEN`）；无任何上游写操作。
> 取样 = 三仓各 **最近 20 条 merged MR**（`order_by=updated_at`），共 **60 条**。

---

## 0. 五个数字结论

**① 三仓 merged 描述的「常态」是 4 行、186–190 字符、首段 94–102 字符。**
>50 字符样本的字符中位 = **phosh 186 / phoc 167 / p-m-s 190**；行中位 = **4 / 4 / 4**（strip 后计行；父代理 2026-11-30 18:x 独立复算：`statistics.median` = 4/4/4，原稿写 3/3/1 偏低一间）；
>首段字符中位 = **94 / 102 / 100**。样本量 15/15/11（各仓 20 条中描述 >50 字符的条数）。

**② 我们的长是「数量级」的，不是「偏多」的。**
phoc 外部贡献者描述字符中位 **783.5** vs 维护者 **164** = **4.8×**；单条 `phoc!820` **3368** vs 维护者中位 164 = **20.5×**。
`phosh!2013` **3934** vs phosh 维护者中位 167.5 = **23.5×**。

**③ 「blurp」的五个结构特征在三仓 merged 里几乎不出现（分子/分母全给）：**

| 特征 | phosh | phoc | p-m-s | 合计 |
|---|---|---|---|---|
| ① 有「背景/历史」段（含 `## Problem` 类标题） | 0/20 (0%) | 1/20 (5%) | 0/20 (0%) | **1/60 (1.7%)** |
| ② 有「自证/过程」段（含 `## Testing` 类标题） | 1/20 (5%) | 1/20 (5%) | 0/20 (0%) | **2/60 (3.3%)** |
| ③ ≥3 个 `##` 标题 | 0/20 (0%) | 1/20 (5%) | 0/20 (0%) | **1/60 (1.7%)** |
| ④ 有列表 >5 项 | 0/20 (0%) | 0/20 (0%) | 0/20 (0%) | **0/60 (0%)** |
| ⑤ 有 >25 词的长句 | 0/20 (0%) | 0/20 (0%) | 1/20 (5%) | **1/60 (1.7%)** |

⇒ **「不 blurp」= 这五条基本为 0**。其中 ③④ 的 1 和 0 里，唯一同时踩 ①②③ 的 `phoc!820` **就是我们自己的**。

**④ 「一屏」= 600 字符 / 12 行 / 首段 180 字符 / 列表 ≤5 项 / `##` ≤2 个 / 单句 ≤25 词。**
按此硬线，60 条 merged 的通过率：字符 **56/60 (93%)**、行 **57/60 (95%)**、首段 **56/60 (93%)**、
列表 **60/60 (100%)**、标题 **59/60 (98%)**、长句 **59/60 (98%)**。
即：**守住这条线 = 落在同仓 93–100% 的分布里**，不牺牲任何一次 merge 机会。

**⑤ 超长的真实代价不是「被打回」，而是「他花时间读 + 他自己动手替你改」。**
`phoc!820` 3368 字符 / 82 行 / 3 个 `##`，被点名「less verbose (is it AI created?)」后 **仍然 merged**，
但维护者在 v2 里自己写：「**I've updated the MR to remove all the noise** so you have a good reference for
future contributions」。且该 MR **只有 1 次 `changed the description` 事件（13:03:10Z），早于他 13:09:26Z 的批评 6 分钟**——
即那 3368 字符是他**读完后原样合入**的。这正是「reading the blurp takes a lot of time」的成本形态。

---

## 1. 方法（可复现，命令原文）

```bash
# ① 项目自带工具：三仓各 20 条 merged（含短样本、维护者 note 分类）
export UCM_CACHE=/tmp/ucm-cache
TOKEN=$(secret-tool lookup host gitlab.gnome.org)      # 必须走代理（本机 http(s)_proxy）
for p in World/Phosh/phosh World/Phosh/phoc World/Phosh/phosh-mobile-settings; do
  scripts/upstream-context-mining.py --project $p --n 20 --state merged
done
# → 输出："描述长度：中位 186 / 167 / 190 字符（样本 15/15/11）"（见 §9.1）
```

```bash
# ② 取原始 description 落盘（本工单自建，只读；缓存 /tmp/verbosity/cache）
python3 - <<'PY'
import json, os, urllib.parse, urllib.request, subprocess
API="https://gitlab.gnome.org/api/v4"
TOK=subprocess.run(["secret-tool","lookup","host","gitlab.gnome.org"],
                   capture_output=True,text=True).stdout.strip()
for proj in ["World/Phosh/phosh","World/Phosh/phoc","World/Phosh/phosh-mobile-settings"]:
    enc=urllib.parse.quote(proj,safe="")
    req=urllib.request.Request(f"{API}/projects/{enc}/merge_requests"
        "?state=merged&per_page=20&order_by=updated_at", headers={"PRIVATE-TOKEN":TOK})
    d=json.loads(urllib.request.urlopen(req,timeout=40).read().decode())
    json.dump([{"iid":m["iid"],"author":m["author"]["username"],"title":m["title"],
                "desc":m.get("description") or ""} for m in d],
              open(f"/tmp/verbosity/{proj.replace('/','_')}.json","w"), ensure_ascii=False)
    print(proj, len(d))
PY
# → World/Phosh/phosh 20 merged / World/Phosh/phoc 20 merged / World/Phosh/phosh-mobile-settings 20 merged
```

```bash
# ③ 口径：字符=Python len(description)（= GitLab 存的 Unicode 码点数，中日韩按 1 计）；
#    行=count("\n")+1；首段=按 \n\n 切块后第一个非 "#" 开头的段落，空白折成单空格再计长。
#    判定脚本 /tmp/verbosity/rules.py（完整规则见 §4.0）。
python3 /tmp/verbosity/rules.py
```

**作者分组**：维护者 = `guidog | arun-mani-j | dos | pseudorandom-x`（工单指定名单）。
实测命中：phosh **17/20**（全是 `guidog`）；phoc **16/20**（`guidog` 14 + `dos` 2）；p-m-s **17/20**（全是 `guidog`）。三仓合计维护者 **50/60**。
**其余三人（`arun-mani-j`/`pseudorandom-x`）在本轮 60 条 merged 里 0 条**——三仓这个时间窗基本是 guidog 一人在合。

---

## 2. 三仓 merged 基线（N=20/仓）

### 2.1 总量与分布

| 仓 | 非空 | >50 字符 | 字符 p50（全部） | 字符 p50（>50） | 字符 p90（>50） | 最大 |
|---|---|---|---|---|---|---|
| phosh | 20/20 | 15/20 | 132.5 | **186** | 391.8 | 585（!1991，外部 michel） |
| phoc | 19/20 | 15/20 | 102.0 | **167** | 947.8 | 3368（!820，**我们**） |
| p-m-s | 19/20 | 11/20 | 89.5 | **190** | 732.0 | 774（!399，guidog） |

| 仓 | 行 p50 | 行 p90 | 行 max | 首段 p50（>50） | 首段 p90 | 首段 max |
|---|---|---|---|---|---|---|
| phosh | 3.0 | 9.0 | 12 | **94** | 158.8 | 314（!1991） |
| phoc | 3.0 | 8.8 | 82（!820） | **102** | 177.4 | 338（!811） |
| p-m-s | 1.0 | 5.1 | 27（!392） | **100** | 180.0 | 289（!399） |

> 口径说明：「全部」列含发布件单行 `Signed-off-by: Guido Günther <agx@sigxcpu.org>`（各仓 4–8 条，46 字符）。
> 这些会把 p50 拉低，所以**判定主线一律用「>50 字符」子集**。

### 2.2 「1–5 行」的短样本长什么样（这就是常态，不是极端值）

| MR | 字符/行 | 描述原文 |
|---|---|---|
| phosh!2000 | 41 / 1 | 「Cleanup while looking for something else.」 |
| phosh!1995 | 101 / 3 | 「`Fixes #1365.`」+「Wait for the 400ms top bar reveal before capturing; the 1s/3s/10s delays are unchanged.」 |
| phosh!1927 | 203 / 3 | 「This avoids makes the whole naming more consistent and we just need to fix up phoc afterwards.」/「I'd like to land this past 0.56 so we have a full cycle to spot any errors but I'm happy about any reviews.」 |
| phoc!818 | 72 / 1 | 「The view might have been unmapped since the idle callback was installed.」 |
| phoc!812 | 98 / 4 | 「Fix a sequence related leak, cleanup similar sequence code and fix a crash on fling」/「`Closes: #408`」 |
| p-m-s!403 | 12 / 1 | 「`Closes: #118`」（**全文就这一行，已 merged**） |
| p-m-s!407 | 142 / 4 | 「It's not built in g-c-c (lol bluetooth on a mainframe) so let's also not include it here.」+ S-o-b |

**句式模板（60 条里反复出现的三种）**：`为什么（1 句）` / `Fixes|Closes|Helps: <链接>` / `Signed-off-by:`。
没有「背景综述」「方案枚举」「测试流水」，也**没有一句自我介绍式的 how**。

### 2.3 长但被接受的 exception（说明规则是分布不是门禁）

| MR | 字符/行 | 为什么它没事 |
|---|---|---|
| p-m-s!392 | 732 / 27 | guidog 自己写的；内容是 **3 个勾选清单**（面板集合 / TODO / follow-up），最大列表 5 项，无 `##` 标题，正文是 roadmap 而非自证 |
| p-m-s!399 | 774 / 5 | guidog 自己写的；**5 行**，第一段 289 字符讲清 i18n 抽取的必要性，后面是 @ajonsson 的定向说明（grep 摘要 27 字符/句）|
| phoc!811 | 1339 / 25 | 外部 `David_Dharma`；长但**全是代码级复现**（贴 `g_hash_table_lookup(..., self)` vs `(..., sequence)` 对比），且含 `Fixes #434`；无 `##` 标题、无列表 >5 |
| phosh!1991 | 585 / 12 | 外部 `michel`；一段「Tested with Fedora rawhide mock builds … test suite 44/44」**单句客观陈述**，不是 `## Testing` 分节 |
| phosh!1966 | 2476 / 55 | 外部 `cynosure6`；**踩了 ②③④**（`### Testing`、4 个标题、7 项清单）仍然 merged，且 639/2476 = **25% 字符是 7 张截图 markdown**（`![image.png](/uploads/…)`）⇒ 截图不计入"文字量" |

⇒ **可接受的长**有三种：① 勾选清单式 roadmap（维护者自己写）；② 代码级复现（无可辩驳的技术内容）；
③ 截图（他明确说「Could you add a screenshot of the UI?」`phosh!1963`）。**不可接受的长 = 叙述性自证 + 分节模板。**

---

## 3. 维护者 vs 外部贡献者（差值）

| 仓 | 组 | n | >50 n | 字符 p50 | 行 p50 | 首段 p50（>50） |
|---|---|---|---|---|---|---|
| phosh | 维护者 | 17 | 12 | **167.5** | 3 | **92** |
| phosh | 外部 | 3 | 3 | **225** | 5 | **157** |
| phosh | **差值** | | | **+57.5（+34%）** | **+2** | **+65（+71%）** |
| phoc | 维护者 | 16 | 11 | **164** | 3 | **94** |
| phoc | 外部 | 4 | 4 | **783.5** | 16 | **136** |
| phoc | **差值** | | | **+619.5（+378%）** | **+13** | **+42（+45%）** |
| p-m-s | 维护者 | 17 | 8 | **227** | 1 | **112.5** |
| p-m-s | 外部 | 3 | 3 | **142** | 4 | **89** |
| p-m-s | **差值** | | | **−85（−37%）** | **+3** | **−23.5（−21%）** |

三点必须诚实标注：
1. **phoc 的 +378% 是单一离群值驱动的**：外部 4 条 = 80 / 361 / 1339 / **3368**，p50 落在 783.5 完全由
   `!820` 撑起来。剔除 `!820` 后外部 p50 = (361+1339)/2 = **850**，仍高，但「4.8×」这个说法只对中位成立、
   对均值不成立（外部均值 1253.8 vs 维护者 166.2）。
2. **p-m-s 方向是反的**：维护者 227 > 外部 142。原因 = p-m-s 的维护者记录里有 `!392`(732)/`!399`(774)
   两条 roadmap 长文，而外部 3 条都是 140–190 字符的小改动。⇒ **「维护者一定更短」不成立**；
   成立的是「**维护者从不写自证式分节文**」（§4 的 ①② 在维护者样本里 0 命中）。
3. 外部样本量 3–4 条/仓，**差值不能当强统计**，只能当量级参考。n=3 的中位 ≈ 排序中间那条，
   置信区间极宽。

**我们自己的 6 条（对照）**：

| MR | 状态 | 字符 | 行 | 首段 | `##` | 最大列表 | 最长句 |
|---|---|---|---|---|---|---|---|
| `phosh!2013` | closed（被点名） | **3934** | 53 | 375 | 5 | 5 | 37 词 |
| `phoc!820` | merged | **3368** | 82 | 151 | 3 | 0 | 16 词 |
| `stevia!344` | opened | 1508 | 19 | 11 | 0 | 4 | 42 词 |
| `phoc!829` | opened/Draft | 1315 | 17 | 154 | 2 | 2 | 33 词 |
| `phosh!2005` | opened | 883 | 16 | 154 | 0 | 0 | 15 词 |
| `gmobile!131` | opened | 376 | 5 | 64 | 0 | 0 | 24 词 |

---

## 4. 冗余度：判定规则 + 三仓百分比

### 4.0 五条判定规则（逐字写在下面，可复核）

| # | 规则 | 判定式（正则见 `/tmp/verbosity/rules.py`） |
|---|---|---|
| ① | **有「背景/历史」段** | 出现 `##/###` 标题匹配 `^(background\|history\|historical\|context\|problem\|motivation\|rationale\|why\|the (problem\|issue\|bug))`，**或**某段首行匹配 `^(previously\|in the past\|historically\|for (a long time\|years)\|since (19\|20)\d\d\|this has (always\|been)\|traditionally\|over the (years\|last))` |
| ② | **有「自证/过程」段** | 标题匹配 `^(test(ing\|s\| plan\| results)?\|how (i\|it was) test\w*\|verification\|validated\|investigation\|debug(ging)?\|implementation\|changes?\b\|notes?\|approach)`，**或**段首行匹配 `^(i (ran\|tested\|verified\|checked\|noticed\|found\|tried\|debugged\|built\|cross-built\|reproduced)\|tested (with\|on\|in\|by)\b\|verified (on\|with\|by)\b\|reproduc\w+\|steps to reproduce\|build: )` |
| ③ | **≥3 个 `##` 标题** | `^#{2,6}\s+\S` 的行数 ≥ 3 |
| ④ | **有列表 >5 项** | 连续列表行（`^\s*([-*+]\|\d+[.)])\s+\S`）的**最长 run** > 5（空行不打断，其它行打断） |
| ⑤ | **有 >25 词的长句** | 先删 ``` 代码块、**删 `^>` 引用块**（引用 issue 原文是允许的）、删行首标记，再按 `(?<=[.!?])\s+\|\n` 切句，任一句 `len(split()) > 25` |

**每条的 2 个实例（1 正 1 反）：**

- ① 正：`phoc!820` 首块就是 `## Problem`（1685 字符）。反：`phosh!1999` 开口即「We want to show the icon when the user pulled up to the top, not when they lift the finger.」——直接给 why，无背景铺陈。
- ② 正：`phoc!820` 的 `## Testing`（1272 字符 / 32 行）。反：`phosh!1991` 的「Tested with Fedora rawhide mock builds of 0.57.0 with this patch: builds and installs against libical 4.0.7, same compiler warnings as before, test suite 44/44.」——**一句事实，merged**。
- ③ 正：`phoc!820` = `## Problem` / `## Fix` / `## Testing`（3 个）。反：`p-m-s!399` 774 字符但 0 个 `##`。
- ④ 正：`phosh!1966`「### Previous review comments addressed」7 个 `- [x]` 项（**注意它 merged 了**）。反：`p-m-s!392` 3 个清单各 5/3/4 项——**5 项是上限的实证**。
- ⑤ 正：`p-m-s!399` 28 词句「To have those panels translated (and not have translators do double work) we need to get the i18n strings into our po file (as we can't set to gettext domains afaik).」（guidog 自己写的，merged）。反：`phoc!818` 全文 1 句 12 词。

### 4.1 百分比（分子/分母全给；三档分母，便于看清口径敏感性）

**phosh（20 条 merged）**

| 分母 | n | ①bg | ②self | ③h3 | ④list6 | ⑤>25词 |
|---|---|---|---|---|---|---|
| 全部 | 20 | 0/20 (0%) | 1/20 (5%) | 0/20 (0%) | 0/20 (0%) | 0/20 (0%) |
| >50 字符 | 15 | 0/15 (0%) | 1/15 (6.7%) | 0/15 (0%) | 0/15 (0%) | 0/15 (0%) |
| >250 字符 | 4 | 0/4 (0%) | 1/4 (25%) | 0/4 (0%) | 0/4 (0%) | 0/4 (0%) |

> ②的唯一命中 = `!1991`（外部 michel 的「Tested with…」单句）。③④⑤ 全 0。

**phoc（20 条 merged）**

| 分母 | n | ①bg | ②self | ③h3 | ④list6 | ⑤>25词 |
|---|---|---|---|---|---|---|
| 全部 | 20 | 1/20 (5%) | 1/20 (5%) | 1/20 (5%) | 0/20 (0%) | 0/20 (0%) |
| >50 字符 | 15 | 1/15 (6.7%) | 1/15 (6.7%) | 1/15 (6.7%) | 0/15 (0%) | 0/15 (0%) |
| >250 字符 | 4 | 1/4 (25%) | 1/4 (25%) | 1/4 (25%) | 0/4 (0%) | 0/4 (0%) |

> ①②③ 的唯一命中 **全是 `!820`（我们自己）**。也就是说：**phoc 仓库 20 条 merged 里，唯一的「blurp 结构」样本是我们**。

**phosh-mobile-settings（20 条 merged）**

| 分母 | n | ①bg | ②self | ③h3 | ④list6 | ⑤>25词 |
|---|---|---|---|---|---|---|
| 全部 | 20 | 0/20 (0%) | 0/20 (0%) | 0/20 (0%) | 0/20 (0%) | 1/20 (5%) |
| >50 字符 | 11 | 0/11 (0%) | 0/11 (0%) | 0/11 (0%) | 0/11 (0%) | 1/11 (9.1%) |
| >250 字符 | 3 | 0/3 (0%) | 0/3 (0%) | 0/3 (0%) | 0/3 (0%) | 1/3 (33%) |

**三仓合计（分母 60）**：① 1/60 = **1.7%**｜② 2/60 = **3.3%**｜③ 1/60 = **1.7%**｜④ 0/60 = **0%**｜⑤ 1/60 = **1.7%**。

### 4.2 长句阈值敏感性（说明 25 词这个线选得有理）

60 条 merged 的「单 MR 最长句词数」分布：**p50 = 11.5，p90 = 21，p95 = 24，max = 32**。

| 阈值 | 超线条数 |
|---|---|
| >20 词 | 6/60 (10%) |
| **>25 词** | **1/60 (1.7%)** |
| >30 词 | 1/60 (1.7%) |
| >35 词 | 0/60 (0%) |

---

## 5. 「一屏」的具体数字定义

| 项 | 硬线 | 依据（60 条 merged 的通过率） | 我们的现状 |
|---|---|---|---|
| **字符上限** | **≤ 600** | 56/60 = **93%**（phosh 20/20、phoc 18/20、p-m-s 18/20） | 3934 / 3368 / 1508 / 1315 / 883（仅 gmobile!131 376 合格） |
| **行数上限** | **≤ 12** | 57/60 = **95%**（20/20、18/20、19/20） | 53 / 82 / 19 / 17 / 16 |
| **首段字数上限** | **≤ 180** 字符（≈2 行 ≈25 词） | 56/60 = **93%**（19/20、18/20、19/20） | 375 / 154 / 154 / 151 / 11 / 64 |
| **列表最大项数** | **≤ 5 项**（且最多 1 个列表） | 60/60 = **100%** | !2013 = 5（合格）；!1966 = 7（超） |
| **`##` 标题数** | **≤ 2 个，默认 0** | 59/60 = **98%**（仅 phoc!820 有 3 个） | 5 / 3 / 2 / 0 / 0 / 0 |
| **单句词数** | **≤ 25 词** | 59/60 = **98%**（p90 = 21、p95 = 24） | 37 / 42 / 33 词（三条超） |
| 截图/URL 行 | **不计入字符预算** | `phosh!1966` 25% 字符是 uploads 链接，仍 merged；且维护者主动索要截图 | — |

**口语版一句话**：*一段「为什么」（≤180 字符）+ 一到两句「改了什么」（各 ≤25 词）+ `Fixes:/Closes:` 一行 +
`Signed-off-by:`/`Assisted-by:` 一行；总共不超过 12 行、600 字符、最多 5 项列表、最多 2 个小标题；
截图想贴就贴，不算字数。*

---

## 6. 反例拆解：维护者到底要求删哪一段（原文）

### 6.1 `phoc!820`（3368 字符 / 82 行 / 3 个 `##`，merged）— 唯一被**具体**指出该删什么的一条

| 段落 | 字符 | 行 | 维护者原话（逐字） | 处置结论 |
|---|---|---|---|---|
| `## Problem` | **1685** | 42 | 「…if we missed something **write a short sentence about it and add a `Fixes:` tag instead of a wall of text**」（guidog 2026-10-18T13:09:26Z） | **明确要求删**：整段崩塌式叙述 → 1 短句 + `Fixes:` |
| `## Fix` | 385 | 10 | 未被点名 | 可留（1 段技术说明） |
| `## Testing` | **1272** | 32 | 未被点名（但被总括为 "less verbose"） | 保留内核 3–5 行即可；A/B 表格 → 一句结论 |
| 「AI 说明/boilerplate」 | 描述里现为 0（无法复原历史） | — | 「And please **continue without AI, this is too verbose**. We're happy to help with the code but **don't want to talk to AI**.」；他的 v2 记录「**Remove the AI boilerplate**」 | **明确要求删**，且维护者亲自动手（**推断**：删的是描述里的 AI 段或 commit 尾部 boilerplate，API 无法确认是哪一处） |

补充事实（可复核）：该 MR 全程 **只有 1 次 `changed the description`（2026-10-18T13:03:10Z，作者本人）**，
发生在批评（13:09:26Z）**之前 6 分钟** ⇒ 那句「I've updated the MR to remove all the noise」清的是**分支/提交**里的
噪声（v2 记录：Remove the AI boilerplate / Add a test / Update commit message），**描述里的 3368 字符原样合入**。
所以「删哪段」在我们这条上只落实了「AI boilerplate」，`## Problem` 的 1685 字符**从未被压缩**——这也是为什么
六周后同类问题再犯（`phosh!2013`）。

### 6.2 `phosh!2013`（3934 字符 / 53 行 / 5 个 `##`，**closed**）— 没有逐段指令，只有总括判词

| 段落 | 字符 | 行 | 与 merged 常态的对照 |
|---|---|---|---|
| `## Problem` | 702 | 11 | 三仓 merged 里**没有**一条以「背景」开头（0/60 见 §4.1） |
| `## Solution` | **1191** | 18 | 常态是 1–3 句「改了什么」；这里把 API 细节、判断顺序、fail-safe 全写进描述 |
| `## Testing` | **1158** | 18 | 常态是「一句 tested with」或截图；这里 8 条静态检查 + 5 步运行时脚本 |
| `## Known limitations` | 627 | 7 | **三仓 merged 60 条里 0 条有此类段落**（自曝风险清单 = 反向自证） |
| `## AI disclosure` | 189 | 3 | 与「don't want to talk to AI」直接冲突（政策另见 `archive/20261219-reports-old/upstream-issues-mining-20261130.md` §0） |

维护者原话（逐字，含原文错字，2026-11-30T06:51:23Z）：
> 「This is a niche feature for distros, nothing that would clutter the shell. If at all it could be in p-m-s in
> an apps panel. @xuqianhui1001 you need to really put a human in the loop and **cut down on on the noise** on these
> in your issues and pull requests, **take inspiration from existing ones** - otherwise I won't be able to respond
> on this in the future as **reading the blurp takes a lot of time**. You'd also be better off **asking *first***
> where these things should go as it all safes us time.」

⇒ 「take inspiration from existing ones」= **对着 §2.2 的短样本抄结构**。他没有说「删哪段」，因为按他的判据
**这五段一段都不该存在**：3934 → 目标 ≤600，需要砍掉 **3334 字符（85%）**；其中 `Problem`+`Testing`+
`Known limitations`+`AI disclosure` = 2676 字符（**68%**）是**整段删除**，不是压缩。

### 6.3 `phosh!1966`（2476 字符 / 55 行）— ★更正：**没有找到**任何「要求把描述改短」的维护者 note

我逐条读了该 MR 的 **100 条 note**（`cache/World_Phosh_phosh-1966-notes.json`），用
`(?i)(descri|verbos|blurp|long|short|trim|cut|noise|wall of text|summary|sect)` 过滤，去掉系统事件后**只剩 2 条命中**：

1. guidog 2026-10-19：「Thanks for introducing a selection row. With that introduced could you **make the commit
   history recipe style rather than work log**… This makes sure the code stays bisectable.」← **讲的是 commit 顺序，不是描述长度**
2. 作者本人 2026-10-28 的技术回复。

⇒ 前一份报告（`archive/20261219-reports-old/upstream-context-mining-20261130.md` §2.1/§2.2）写的「!1966 被拆成 ≤1 屏 + 分节」「前者被
维护者要求改短」**在本轮取数中无法证实**；该条是**外部贡献者的 MR 以 2476 字符原样 merged**，
反而更适合当「长文也可能过关」的反证。已在 §8 记录为矛盾项。

---

## 7. 润色后怎么算达标：三条命令

放在草稿文件上跑（`$f` = 你要投的描述正文，UTF-8，文件末尾恰好一个换行）：

```sh
f=patches-userland/upstream/rewrites/phosh-2013.md

# ① 行数上限 ≤12
wc -l < "$f"

# ② 字符上限 ≤600（GitLab 存的是 Unicode 码点数；head -c -1 去掉末尾换行才同口径）
LANG=C.UTF-8 head -c -1 "$f" | wc -m

# ③ 首段字符上限 ≤180（跳过开头的 ## 标题块，取第一个正文段落，换行折空格后计长）
LANG=C.UTF-8 awk 'BEGIN{RS="";FS="\n"} /^[ \t]*#/{next} {gsub(/\n/," "); sub(/[ \t]+$/,""); print length($0); exit}' "$f"
```

**已实测校准**（用 `phosh!2013` 的原文落盘验证，三个命令输出与 API/Python 口径完全一致）：

```
$ f=/tmp/t2013.md
$ wc -l < "$f"                                          → 53      （Python: 3934 字符描述 = 53 行）
$ LANG=C.UTF-8 head -c -1 "$f" | wc -m                   → 3934    （Python len(description) = 3934）
$ LANG=C.UTF-8 awk 'BEGIN{RS="";FS="\n"} /^[ \t]*#/{next} …' "$f"  → 375  （§2.1 首段 375）
```

> 坑：直接 `wc -m < "$f"` 会多 1（文件末尾换行）；`LANG` 不是 UTF-8 时 awk/`wc -m` 按字节算，中文会翻 3 倍。

**可选：一条命令看全（含 5 项列表与 3 个标题的超线自检）**

```sh
LANG=C.UTF-8 python3 - "$f" <<'PY'
import re,sys
d=open(sys.argv[1]).read().rstrip("\n")
fp=next((re.sub(r"\s+"," ",b) for b in re.split(r"\n\s*\n",d.strip())
         if b.strip() and not b.strip().startswith("#")),"")
heads=len(re.findall(r"(?m)^#{2,6}\s+\S",d))
run=best=0
for l in d.split("\n"):
    run = run+1 if re.match(r"^\s*([-*+]|\d+[.)])\s+\S",l) else (run if not l.strip() else 0)
    best=max(best,run)
t=re.sub(r"```.*?```"," ",d,flags=re.S); t=re.sub(r"(?m)^\s*>.*$","",t)
t=re.sub(r"^\s*(#{1,6}|[-*+]|\d+[.)])\s*","",t,flags=re.M)
mw=max((len(s.split()) for s in re.split(r"(?<=[.!?])\s+|\n",t) if s.strip()),default=0)
for name,val,cap in (("字符",len(d),600),("行",d.count("\n")+1,12),("首段",len(fp),180),
                     ("列表项",best,5),("##标题",heads,2),("最长句(词)",mw,25)):
    print(f"{name:10s} {val:5d} / ≤{cap:<4d} {'PASS' if val<=cap else 'FAIL'}")
PY
```

---

## 8. 矛盾 / 缺证据

1. **`phosh!1966` 是否「被维护者要求改短」——查不到证据**（§6.3）。100 条 note 全读，唯一相关 note 讲的是
   commit 顺序。与既有报告 `archive/20261219-reports-old/upstream-context-mining-20261130.md` §2.1/§2.2 的说法**冲突，以本轮取数为准**。
2. **「维护者一定写得比外部短」不成立**：p-m-s 方向相反（维护者 227 > 外部 142，§3）。成立的只是
   「维护者从不写自证/背景分节」（维护者 **50 条**里 ①② 命中 **0/50**）。
3. **外部样本太小**：3/4/3 条/仓，中位差值的置信度低。phoc 的「4.8×」在剔除 `!820` 后变成 5.2×（850/164），
   但**均值倍数只有 7.5× 且方差极大**——不要拿单条倍数当结论。
4. **`phoc!820` 的旧描述文本无法复原**：GitLab API 只给当前 description + `changed the description` 系统事件，
   没有描述历史；所以「guidog 到底删了多少字符」**不可测**，只能确认「他删的是分支/提交，描述未变」。
5. **规则是分布不是门禁**：`phosh!1966`（2476 / 4 标题 / 7 项列表）与 `pms!392`（27 行）都 merged 了。
   §5 的硬线只能保证「落在 93–100% 的分布内」，不能保证「不踩线就一定过」。
6. **首段判定对「无标题 + 无空行」的描述会退化**：`stevia!344` 首段算出 11 字符（第一块是极短行），
   属于口径伪影，不代表它写得好。需要人工复核那一条。
7. **未覆盖的同类信号**：`phosh!1995`（描述仅 101 字符 / 3 行，merged）里 guidog 说的「be less verbose」
   指的是**代码注释**（「let's not repeat the duration in the comment and the value」），不是 MR 描述。
   ⇒ 「verbosity」批评有相当比例落在**代码注释/回帖**上，本报告的 5 个标志只覆盖描述面。
8. `dos` 作为 phoc 维护者在本样本内只有 **2 条** MR，`arun-mani-j`/`pseudorandom-x` 0 条
   ⇒ 「维护者分布」实质 ≈ 「guidog 50 条里占 48 条」的分布，不是多维护者的平均。

---

## 9. 原始输出

### 9.1 `scripts/upstream-context-mining.py`（三仓 merged，摘末尾统计行）

```
## World/Phosh/phosh — state=merged, 取 20 条
描述长度：中位 186 字符（样本 15，范围 101–585）；建议硬线 ≤ 1200 字符 / ≤ 30 行。

## World/Phosh/phoc — state=merged, 取 20 条
描述长度：中位 167 字符（样本 15，范围 72–3368）；建议硬线 ≤ 1200 字符 / ≤ 30 行。

## World/Phosh/phosh-mobile-settings — state=merged, 取 20 条
描述长度：中位 190 字符（样本 11，范围 89–774）；建议硬线 ≤ 1200 字符 / ≤ 30 行。
```

> 注：脚本自带建议「≤1200 字符 / ≤30 行」是 `max(1200, 中位*4)` 的经验值，**比本报告 §5 的 600/12 宽一倍**。
> 本报告采用更紧的 600/12，因为 §5 的分位数（p90 = 391.8/947.8/732；行 p90 = 9/8.8/5.1）支持收紧。

### 9.2 分布 + 阈值覆盖率（`python3 /tmp/verbosity/rules.py` 实跑输出）

```
### A. 中位数（chars/lines/fp），按作者组
-- World_Phosh_phosh  n=20
   全部   n=20 (>50: 15) chars p50 132.5 / >50 p50 186 | lines p50 3.0 | fp p50 86.0 / >50 fp p50 94
   维护者  n=17 (>50: 12) chars p50 123 / >50 p50 167.5 | lines p50 3 | fp p50 85 / >50 fp p50 92.0
   外部   n= 3 (>50:  3) chars p50 225 / >50 p50 225 | lines p50 5 | fp p50 157 / >50 fp p50 157
-- World_Phosh_phoc  n=20
   全部   n=20 (>50: 15) chars p50 102.0 / >50 p50 167 | lines p50 3.0 | fp p50 81.5 / >50 fp p50 102
   维护者  n=16 (>50: 11) chars p50 97.0 / >50 p50 164 | lines p50 3.0 | fp p50 65.0 / >50 fp p50 94
   外部   n= 4 (>50:  4) chars p50 783.5 / >50 p50 783.5 | lines p50 16.0 | fp p50 136.0 / >50 fp p50 136.0
-- World_Phosh_phosh-mobile-settings  n=20
   全部   n=20 (>50: 11) chars p50 89.5 / >50 p50 190 | lines p50 1.0 | fp p50 51.5 / >50 fp p50 100
   维护者  n=17 (>50:  8) chars p50 46 / >50 p50 227.0 | lines p50 1 | fp p50 46 / >50 fp p50 112.5
   外部   n= 3 (>50:  3) chars p50 142 / >50 p50 142 | lines p50 4 | fp p50 89 / >50 fp p50 89

### C. 阈值覆盖率
  chars<=600   合计 56/60 = 93%   (phosh 20/20; phoc 18/20; phosh-mobile-settings 18/20)
  lines<=12    合计 57/60 = 95%   (phosh 20/20; phoc 18/20; phosh-mobile-settings 19/20)
  fp<=180      合计 56/60 = 93%   (phosh 19/20; phoc 18/20; phosh-mobile-settings 19/20)
  maxlist<=5   合计 60/60 = 100%  (phosh 20/20; phoc 20/20; phosh-mobile-settings 20/20)
  heads<=2     合计 59/60 = 98%   (phosh 20/20; phoc 19/20; phosh-mobile-settings 20/20)
```

### 9.3 反例分段字符数（`(?m)^(#{2,6} .*)$` 切块）

```
== phosh!2013 total 3934        == phoc!820 total 3368          == phosh!1966 total 2476
  ## Problem          702         ## Problem         1685         ## Add screenshot…   345
  ## Solution        1191         ## Fix              385         ### Changes          689
  ## Testing         1158         ## Testing         1272         ### Previous review… 375
  ## Known limitations 627                                        ### Testing          976
  ## AI disclosure     189                                        images/urls 639 (25%)
```

### 9.4 数据缓存（可复查/重跑）

`/tmp/verbosity/cache/<project>-<iid>-mr.json`（description 原文）+ `…-notes.json`（全部 note，含系统事件），
`/tmp/verbosity/{World_Phosh_phosh,World_Phosh_phoc,World_Phosh_phosh-mobile-settings}.json`（20 条 MR 元数据），
`/tmp/verbosity/final.json`（含每条 MR 的 5 标志与最长句词数）。
