# LANE b — 文档核实（researcher，只读）

> 账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/`。判据 = `PLAN.md` §2 lane b + `gate.sh --lane b`。

## 目标
出一份**可核**的核实清单 `reports/doc-verify-20261205.md`：每条结论都要 `file:line` + 可复现命令，**不改任何文档**（父代理裁定后执行）。

## 六项必做
1. **docs-health 唯一 FAIL**：`~/.pi/agent/bin/docs-health --brief` 报 `y700-elden/AGENTS.md` 11 KB > 10 KB。给**具体下沉方案**：哪些行段 → 移到 `~/.pi/agent/rules/*.md` 或项目 `.pi/AGENT-OPS.md`；列出待移行号区间、字节数、改后预估字节（目标 ≤10 KB 且不丢硬规则引用）。
2. **最近 3 轮会话 vs 文档**：`scripts/recent-sessions.sh 3` + `sessions/` 最新件，找两类偏差（会话做了文档没写 / 文档写了会话推翻）。以有实测证据的会话为准，逐条给证据路径。
3. **SSOT 死链现查**：对 `INDEX.md`、`reports/README.md`、`TASKS/README.md`、`SESSIONS/README.md`、`PITFALLS/README.md`、`PROGRESS.md`、`REPOS.md` 反引号路径做存在性检查，**只报真死链**（排除 `…`、`##`、`file:line` 这类书写形式）。
4. **数字对账**：`scripts/check-progress-counts.sh --selftest` rc；TASKS §0 表数字 vs `TASKS/G1.md`/`G2.md` 行内标记 vs `INDEX.md` §0 是否同源同值。
5. **超长行/重复段现值**：`INDEX.md` 行 82 那个日期块（lean-audit 记 5166 B）与 `PITFALLS/README.md` 索引正文重复（记 61.4 KB）——现算字节/行号，标注是否仍成立。
6. **事实抽样一致性**：`T107`（ATL 真墙① 已跨过）、`T57`（limbus 定因 = `Root_Detection`）、`G2 C9`（limbus 样本入表）三处在 `TASKS/**`、`reports/**`、`INDEX.md` §0 的说法是否一致；不一致逐条列「谁与谁矛盾 + 以谁为准 + 依据（时间序裁决 `INDEX.md` §2）」。

## 硬线
- **只读**：不改任何 md / 不跑生成器 / 不 commit；只允许新建 `reports/doc-verify-20261205.md`（必要时 `reports/artifacts/doc-verify-20261205/` 存原始输出）。
- 不写「大致/应该是」；拿不到证据就写「不可核 + 缺什么命令」。
- 命令一律套 `timeout -k`。

## 验收
`bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane b` → rc=0（报告 ≥2500 B、≥8 处 `file:line`、六项齐、含只读声明），把 rc 与关键数字写进报告末尾。
