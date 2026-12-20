# progress-trim-mail-20261220 PLAN —— 各路线进度整理 + 文档精简 + 维护者邮件现查 + 过时脚本淘汰

**最后核实**：2026-12-20｜**状态**：active
**BASE** = `2f33375670`｜**扁平**：1 层（lane 直接列在下面，不设 lane-lead）
**约束**：不碰 peer 未提交文件；零外发；设备只读；只写本轮自有文件。

## 本轮目标

| 项 | 本轮 | 判据（腿） |
|---|---|---|
| ① 内核维护者邮件现查 | 做 | `K1` |
| ② 用户态 forge 现查 | 做 | `U1` |
| ③ 文档/脚本精简审计与执行 | 做 | `D1` |
| ④ 路线进度总览 + 文档精简落地 | 做 | `P1`/`E1` |

## lane 表（文件互斥）

| lane | 范围（只改这些） | 做什么 | 验收 |
|---|---|---|---|
| **K** | `reports/maintainer-mail-kernel-20261220.md`、`out/maintainer-mail-20261220/kernel/**` | 只读查内核邮件/patchwork/lore 维护者新回复 | K1：报告在 + 含 Thinh/Bryan/aw88461 三关键词 + 无外发动作 |
| **U** | `reports/maintainer-mail-userland-20261220.md`、`out/maintainer-mail-20261220/userland/**` | 只读查 GNOME/fd.o/ATL/Salsa/GitHub 状态 | U1：报告在 + 含 phosh!2005/pms!418/hexagonrpc 关键词 |
| **D** | `reports/doc-script-audit-20261220.md`、`out/doc-script-audit-20261220/**` | 只读审计文档体量/过时脚本候选 | D1：报告在 + A 类计数 + 不改门的声明 |
| **P** | `INDEX.md`、`TASKS/sessions/2026-12-20-*`、`DEVICE/README.md`、`TASKS/HUMAN.md`、`TASKS/UPSTREAM.md`、`reports/progress-consolidated-20261220.md`、`.pi/plans/progress-trim-mail-20261220/**` | 汇总进度、下沉旧 §0、归档已办 HUMAN 行、修 SSOT | P1：sink 验证 rc=0 + 文档体量 + HUMAN 在办计数 |
| **E** | 上述路径 | 退役 6 脚本 + 台账 + 生成索引 + doc-assets 门 | E1：6 件 `# RETIRED` + tsv 47 行 + `check-doc-assets` rc=0 |

## 硬约束

- 腿一律 `legs/<域><n>-<名>.sh` 一个文件；`gate.sh` 只 source gatekit。
- 写面已声明在 `expected-paths.txt`；不碰 peer 未提交文件。

## 验收

1. `bash .pi/plans/progress-trim-mail-20261220/gate.sh` 汇总 PASS>0 且 FAIL=0。
2. `gateplan check .pi/plans/progress-trim-mail-20261220` 无 FAIL。
