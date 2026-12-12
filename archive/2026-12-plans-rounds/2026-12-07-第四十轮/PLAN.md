# 第四十轮（2026-12-07）PLAN —— D10 常设巡检（r40）+ D10 台账轮次读数下沉

> 轮次需求（pi-auto 交接 brief）：① 常设 D10 通信 lane（只读巡检 + bot-review 全扫一次，勿连跑）；
> ② T57 收口/裁决；③ 文档下沉；④ T82 余项（等上游）；⑤ §49 A4 等 H14 人肉重启。
> 本轮实际取 ①②③ 三条自主动作，④⑤ 明确「等外部/人等」，只做现查核对。
> 零外发范围：无 SMTP、无 MR/issue 评论、无 push、未碰设备写面（lane a 只读设备/网络）。

## lane 表

| lane | 目标 | 执行者 | 写面（互斥） | gate | 资源 |
|---|---|---|---|---|---|
| **a** D10 r40 巡检 | 窗 `2026-12-06T14:52Z → 现查时刻`：USTC 三箱 + GNOME/Mobian/GitHub 对象 + lore 在飞线程 + bot-review 全树扫一次（≥30 min 间隔） | researcher（只读子代理） | `reports/d10-monitor-r40-20261207.md`（新建）、`TASKS/dim/D10.md`（**只追加 1 行表行 + 1 条 ★注**） | `bash gate.sh --lane a` | 网络只读，串行 ≤1 req/s |
| **b** D10 台账下沉 | 把 `TASKS/dim/D10.md` 的**早期轮次表行**（保留最后 6 轮 + 全部 ★注与规则）逐字搬进 `TASKS/sessions/2026-12-07-D10轮次读数下沉.md`，搬走处留一行指针；判据 = 多重集回找 | worker/L0（l0 自做机械切片） | `TASKS/dim/D10.md`、`TASKS/sessions/2026-12-07-D10轮次读数下沉.md`（新建）、`reports/doc-trim6-20261207.md`（新建） | `bash gate.sh --lane b` | 纯本地 |

**顺序**：a 先跑完（它会往 D10.md 追加新行）⇒ b 再切（切片按 a 之后的现态，基线 = `.pi/plans/2026-12-07-第四十轮/baseline/D10.md` 的 sha256，a 只追加不删 ⇒ 基线多重集仍成立）。

**禁止**：任一 lane 不得 `git add`/`git commit`（L0 收尾统一提交）；不得改 `scripts/`、`TASKS/README.md`、`TASKS/HUMAN.md`、`patches/**`。

## lane a 判据（gate A）

1. `reports/d10-monitor-r40-20261207.md` 在盘，含窗口起止（`2026-12-06T14:52Z` 与 `→` 终点）、`零外发` 声明。
2. 报告含五面读数小节：邮件 INBOX / GitLab+GitHub 对象 / lore 在飞线程 / bot-review 全扫 / 需动作清单（每面一行数字结论）。
3. 报告含一行 `bot-review` 读数，形如 `rc=N`（N ∈ 0/1/2/3）与「未处理」「未核」计数。
4. `TASKS/dim/D10.md` 末尾出现 r40 行，且该行指向上面这份报告文件名。
5. 报告不含任何「已发送/已评论/已 push」的外发动作自述（零外发自查行）。

## lane b 判据（gate B）

1. 下沉件在盘，头部写清来源、搬走区间（原文行号）、基线 sha256、回滚命令。
2. **多重集回找**：`checks/lines_kept.py <baseline>/D10.md TASKS/dim/D10.md TASKS/sessions/2026-12-07-D10轮次读数下沉.md` rc=0（丢一行必红）。
3. `TASKS/dim/D10.md` 字节数 < 基线 47 022 B 的 70%（下沉有实际收益，不只是换行）。
4. 搬走处指针行数量 = 搬走的块数（`⟪已下沉：…⟫` 或等价一行指针），且 D10.md 仍保留最后 6 轮表行与全部 ★注。
5. `reports/doc-trim6-20261207.md` 在盘，含搬走行号清单、字节数、sha256 对照、回滚命令、`docs-health` 读数。
6. 阴性对照：`checks/lines_kept.py` 对「故意删一行的临时副本」rc=1（门自身有判别力，脚本内做）。

## 收尾（L0）

- 跑 `bash gate.sh --all`、`~/.pi/agent/bin/docs-health --brief`、`scripts/check-doctor.sh`（或项目等价入口）⇒ FAIL=0。
- T57 处置：按 `TASKS/next/T57.md` 末节已有裁决（属性面/内核面全阴性、`maps fd 复读 1181` 暂缓、`libbinder` 重编超 2026-11-28 裁决）写「本轮处置 = 收口为取证完成、不再投新采集」并同步 `TASKS/NEXT.md` 短表行。
- T82 现查：只核「13 缺 schema 等上游 12 / 5 wontfix-binding」是否仍成立，不改件。
- §49 A4：等 H14（人肉重启）——只写现态，不动。
