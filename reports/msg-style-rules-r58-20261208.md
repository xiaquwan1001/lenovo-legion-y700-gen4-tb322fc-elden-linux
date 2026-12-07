# msg-style-check R1/R3/R5 规则化（r58 lane B）— 读数 + 一次真缺陷修复

> 轮次：第五十八轮 lane B（2026-12-08）。来源 = `reports/konrad-style-feedback-r55-20261208.md` §3 的
> R1（diff 块注释长度）/ R3（测试叙述句）/ R5（「无影响」安抚句）。
> 口径：**一律 warn 级**，不改既有 BLOCK 判定与退出码语义（0 绿 / 1 红 / 2 仅 warn）。
> **零外发。**

## 1. lane 交回时工具是**坏的**（本轮先修，如实记）

lane B 交回的工作树里 `scripts/msg-style-check.py` 直接 `NameError: name 'patch_paths' is not defined`：
重构时把 `def patch_paths(text)` 的定义行替换成了一个多余的 `def check_message(...)` 头，函数体留成了
`return re.findall(r"^\+\+\+ b/(\S+)", text, re.M)` ⇒ ① 少了 `patch_paths`；② 文件里出现**两个** `check_message`，
第一个引用未定义的 `text`。任何人跑该工具（含 `--selftest`）都是 traceback，**不是** warn。

修复（本会话，3 处）：

1. 删掉多余的头，恢复 `def patch_paths(text)`；
2. 真正的 `def check_message(name, subject, body, generic_driver)` 补 `body_start=1` 形参（`check_patch_file`
   已按 5 个位置参数调用它）；
3. **R3 正则判不出「pass cleanly」**：原式只认 `passes|passed|is clean`，自检用例 R3 NEG 因此 `expect=2 got=0`。
   改为认 `\bpass(es|ed)?\b|\bis clean\b|\bcleanly\b`（阴性用例反向证明了这条腿原本是哑的）。

## 2. 自检（12 例，一次全绿）

```
$ python3 scripts/msg-style-check.py --selftest
selftest: 真啰唆段判红           expect=1 got=1 [ok]
selftest: 产品名泄漏判红         expect=1 got=1 [ok]
selftest: 合法 board DT 不判红   expect=0 got=0 [ok]
selftest: 简洁段判绿             expect=0 got=0 [ok]
selftest: cover 的 shortlog 不计入正文 expect=0 got=0 [ok]
selftest: 无数字的形容词段判 warn expect=2 got=2 [ok]
selftest: R1 NEG: dts 4 行块注释判 warn   expect=2 got=2 [ok]
selftest: R1 POS: 含寄存器引用豁免        expect=0 got=0 [ok]
selftest: R3 NEG: 测试叙述句判 warn       expect=2 got=2 [ok]
selftest: R3 POS: 只报失败不判            expect=0 got=0 [ok]
selftest: R5 NEG: 「无影响」安抚句判 warn expect=2 got=2 [ok]
selftest: R5 POS: 正常行为描述不判        expect=0 got=0 [ok]
selftest: PASS                                   rc=0
```

新增 6 例 = 每规则各一对（NEG 必命中 / POS 不误报）；既有 6 例读数与改前一致（无回归）。

## 3. 全量回归：**不动既有判红面**

对 `patches/upstream/*/` 全部 **140** 个系列目录，逐目录跑「改前（`git show HEAD:` 版脚本）」与「改后」两遍，
比对退出码与 VERDICT 类别（原始表 = `out/konrad-p1-r58/sweep-baseline-vs-new.txt`）：

| 类别迁移 | 系列数 |
|---|---|
| `RED(1) → RED(1)` | **43**（集合逐一比对相同：`diff` 无输出） |
| `WARN(2) → WARN(2)` | 67 |
| `GREEN(0) → WARN(2)` | **17**（只多 warn） |
| `GREEN(0) → GREEN(0)` | 13 |
| `GREEN/RED 互翻` | **0** |

⇒ 机器判据：`RED 集合不变`、`无新增 RED`、`无 RED 被劝绿`。**BLOCK 语义未改**，只有新增 warn。

## 4. 已知局限（写清，不掩盖）

- R1 是纯正则、按 `^+` 行数连续注释块，**分不出「复述代码」与「说明为什么」**：`aw86927 v5-0006` 三处
  理由型注释（7/6/5 行）被命中 ⇒ 该封由 GREEN 变 WARN（处置见 `reports/aw86927-v5-segments-r58-20261208.md` §4，
  第五十九轮 lane A 压到 ≤4 行）。若后续这类误报持续，候选改法 = 对 `.c` 只判「注释首行含 `/*` 且整块与相邻
  代码行同缩进的复述型」或把阈值抬到 7/10 —— 需另立 lane，本轮不动阈值。
- R2/R4/R6（词袋复述、跨文件符号名、重复注释块）未做，仍留在 r55 报告 §3 的建议状态。
