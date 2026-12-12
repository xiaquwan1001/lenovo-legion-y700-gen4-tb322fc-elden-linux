# 第五十八轮（2026-12-08）PLAN —— aw86927 v5 两封的段落数从 RED 修到 GREEN + 把「啰嗦」做成机检规则

> 来源：第五十七轮回执 = `aw86927 v5-0005/v5-0006` 的 `msg-style-check` 仍 **RED（段落 4 > 3）**（既有问题，非本轮引入；检查器只读 commit message）。
> 两封都在 H18 待放行清单里，**发前必须是 GREEN**。另一 lane 把 r55 建议的 R1/R3/R5 做成规则（warn 级，不改变既有 BLOCK 语义）。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **segments 压缩**：`v5-0005` / `v5-0006` 的 commit message 各自压到 **≤3 段**，寄存器/行为事实一条不许丢（可合并段、删空行、去重）；改后 `msg-style-check` 必须 **GREEN**，`SEND.sh --dry-run` 仍 7 封、7/7 mailinfo | L1 worker（`custom.ustc-pool/ustc-glm`） | 两个补丁、`reports/aw86927-v5-segments-r58-20261208.md`、`out/konrad-p1-r58/`（备份） | `gate.sh --lane a` |
| **B** | **规则化**：给 `scripts/msg-style-check.py` 加 **R1/R3/R5**（diff 内块注释长度 / 测试叙述句 / 「无影响」安抚句），一律 **warn** 级、不改既有 BLOCK 判定与退出码语义；自检含 NEG（每规则各造一例必命中）与 POS（干净样本不误报） | L1 worker（`custom.ustc-pool/ustc-glm`） | `scripts/msg-style-check.py`、`reports/msg-style-rules-r58-20261208.md` | `gate.sh --lane b` |

## 判据

- **A**：① 两件 `msg-style-check` 改后 GREEN（读数照抄，段落数=3 或更少）；② 事实保全：v5-0005 仍含 `BRK_BST_MD`/`bit 2`/`PLAYCFG3` 一类寄存器事实、v5-0006 仍含「close 后再重启」的后果；③ `SEND.sh --dry-run` 7 封、mailinfo 7/7、rc=0；④ 备份 + 回退一行；⑤ 明写零外发。
- **B**：① 三条规则各有独立自检用例（NEG 命中 / POS 不误报）；② 既有 `--self-test`（若有）改前/改后读数一致或更好；③ 对**当前全部在飞补丁**跑一遍，warn 命中逐条列出但**不改变** rc/VERDICT；④ 明写不改 BLOCK 语义。

## 边界

- A 只改两封的 commit message 文本；B 只改 `scripts/msg-style-check.py`；两者都零外发、不碰 `TASKS/`。
