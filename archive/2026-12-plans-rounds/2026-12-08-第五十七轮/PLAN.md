# 第五十七轮（2026-12-08）PLAN —— 把 Konrad 风格清单里剩余的 3 处在飞补丁改掉（备料，零外发）

> 来源 = `reports/konrad-style-feedback-r55-20261208.md` §2：#4（wcn7861 binding 里解释 `btqca.c` 内幕的那句）、
> #5（aw86927 v5-0005 的代码注释与 commit message 逐句重复）、#6（aw86927 v5-0006 行内注释复述紧邻代码）。#7 已发不改、#8 外部件不动。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **a** | 三处删改 + 重跑各自风格门/自检；备份原件可回退 | L1 worker（`custom.ustc-pool/ustc-glm`） | 三个补丁、`reports/konrad-style-p1-apply-r57-20261208.md`、`out/konrad-p1-r57/`（备份） | `gate.sh --lane a` |

## 判据

- ① 三处各给「改前/改后」行数与最终文本；② `msg-style-check.py` 三件改后 **GREEN**（读数照抄）；③ wcn7861 `gate.sh --selftest` / `--selftest-minitems` PASS；④ aw86927 v5 目录的 `SEND.sh --dry-run` 仍 1 封（不能因为改文本破坏 dry-run 断言）；⑤ 备份 + 回退一行；⑥ 明写零外发；⑦ 不许把寄存器语义**整体删掉**（#5 的要求是「二选一保留」，不是删除事实）。

## 边界

- 只改这三个补丁 + 备份 + 报告；不动已发系列、外部件、v4 目录；不发送；不碰 `TASKS/`。
