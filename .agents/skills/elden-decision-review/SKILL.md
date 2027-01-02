---
name: elden-decision-review
description: y700-elden 接续或收尾时登记、复查 taskboard 后续上机项，或准备停下来等用户授权、任务板 ready=0、报告写“待裁”或技术路线难选时使用。倒查依赖、证据和硬约束，区分可自决、需补证、局部阻塞与必须由人处理的动作。
---

# 先核实阻塞，再决定是否问人

用户只要复盘或只读分析时，给出结论，不实施候选方案。收到推进任务时，在既有权限内选择、执行和验证；本 skill 不授予新权限，也不能绕过本仓硬断言。

## 从结果倒查依赖

在仓根执行，先看现态与在途改动，再查与目标相关的任务和决策正文：

```bash
cd "$(git rev-parse --show-toplevel)" || exit 1
git status --short --branch
git log -8 --oneline
taskboard list --cwd "$PWD" | awk 'index($0, "[需后续上机]")'
taskboard list --cwd "$PWD" --ready
taskboard list --cwd "$PWD" --state doing
taskboard list --cwd "$PWD" --state review-required
taskboard list --cwd "$PWD" --state blocked
taskboard list --cwd "$PWD" --new
python3 -IB device/scripts/check-hw-queue.py
```

- 对同一目标按 **要证明的结果 ← 必需输入或前一步 ← 本次证据** 倒查。用 `taskboard show <id>` 核正文、写入范围和验收条件；查同一主题的最新 `reports/`、`pitfalls/` 和 Git 历史找后继或替代结论。
- 约束原文以 Git 中的 Markdown 正文为准：[项目手册](../../../AGENTS.md)、所属主题的决策 `reports/<事项>-decision-YYYYMMDD.md`、[踩坑总索引](../../../device/pitfalls/PITFALLS-INDEX.md)（检索用 `device/scripts/pitfall query`）。

## 待测登记

1. 每轮对照验收项与本轮真机证据。只做离线、QEMU、生产清点或只测部分场景，不能替代候选实测。仍需上机就登记；纯文档、纯宿主且无设备验收项不造卡。受单卡只读或禁改板约束的子任务须列出遗漏项，由父会话在收单时登记。
2. 查本工作区非终态卡，按目标和验收范围复用原卡。用 `taskboard show <id>` 核对，`taskboard update <id> --title … --acceptance …` 保留 `[需后续上机]` 和原验收，补实测分子/分母、失败、缺项、下一步和恢复条件。`acceptance` 限 4096 字节（UTF-8），合并重复进度，分轮证据留在专题报告。已结的离线卡不能替代上机待测卡。
3. 没有对应卡才新建。写清实际目标、权限、风险、失败恢复和证据。稳定键按验收目标取，不按轮次取；命中终态卡就核对后建明确后继。

```bash
taskboard create "[需后续上机] ${HW_TITLE:?}" --cwd "$PWD" --draft \
  --key "${HW_KEY:?}" --require device:y700 \
  --spec "${HW_SPEC:?}" --acceptance "${HW_ACCEPTANCE:?}"
```

4. 优先派能取得真机证据的任务，可批量选卡，独立离线工作并行。核对 `taskboard check <id>` 和 `dispatch --dry-run`，实际操作按[上机边界](../../../device/reports/unattended-device-decision-20261231.md)执行。
5. 收尾前 `taskboard show <id>` 回读，确认标记、未测范围和恢复条件仍在；汇报卡号及下一步。写入失败要明说，不能只写报告当成登记。接续、前置变化或 `ready=0` 时都查标记，含 `new` 草稿；能补前置先补，满足准入且在授权内就推进。只有真机证据满足验收才按通过结单，失败或部分实测仍需保留可跟踪的缺项或后继。
