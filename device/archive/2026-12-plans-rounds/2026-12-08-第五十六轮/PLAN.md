# 第五十六轮（2026-12-08）PLAN —— 落地 Konrad 风格批评的 P0 三处删改（备料，零外发）

> 来源 = `reports/konrad-style-feedback-r55-20261208.md` §2 的 Top-3（#1 elden 6 行注释块 / #2 elden commit 15 行叙述段 / #3 wcn7861 测试叙述句）。
> 目标：把「下一版会改」变成「树里已经改了」，并重跑风格门与 dt_binding_check 证明没改坏。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **a** | 按 r55 清单落 P0 三处删改：① `elden-dts-delta-v2-prep-20261206/0001-*.patch` 的 diff 内 6 行注释压成一句 ② 同补丁 commit message 第 1 段（15 行）压到 2–3 句 ③ `wcn7861-bt-v5-prep-20261208/0001-*.patch` 删「dt_binding_check passes…」测试叙述句；改完重跑：`msg-style-check.py`（应 GREEN）、wcn7861 `gate.sh --selftest` + `--selftest-minitems`；elden 补丁做 `git apply --check` 级校验 | L1 worker（`custom.ustc-pool/ustc-glm`） | 三个补丁文件、`reports/konrad-style-p0-apply-r56-20261208.md` | `gate.sh --lane a` |

## 判据

- ① 三处删改各给「改前/改后行数」对照；② `msg-style-check.py` 改后 GREEN（读数照抄）；③ `git apply --check` 对 elden 补丁在干净树 rc=0（给树与命令）；④ wcn7861 两个自检 PASS；⑤ 备份原补丁到 `out/konrad-p0-r56/`（可回退）；⑥ 明写零外发。

## 边界

- 只改上述三个补丁与本报告；`v4` 目录、已发系列、外部件一律不动；不发送；不碰 `TASKS/`。
