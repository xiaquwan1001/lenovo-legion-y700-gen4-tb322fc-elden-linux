# 第四十四轮（2026-12-07）PLAN —— T80 a11y-click（extents→tap）/ D10 r45 / 门禁拆分

> 本轮需求（父会话给定）：**可以上机**、**不要发邮件**、**一个子代理用于拆分门禁**。
> 交接时点：第四十三轮收尾（`27ee03388a`）后无未落盘项；开放项按 `TASKS/NEXT.md` §4.0a 现查。
> 选面理由：`TASKS/next/T80.md` 的「真空②（GTK4 行激活）」候选 = `a11y-click`(extents→tap)，是**能上机验、
> 且减少人工依赖**的基础设施缺口；`device-ctl tap` 已在第二十八轮改成逻辑坐标（PITFALLS #849），
> 本轮只补「按 AT-SPI 名字取 extents ⇒ 中心点按」这一段，判据可正/负控。

## lane 表

| lane | 目标 | 执行者 | 写面（互斥） | gate | 资源 |
|---|---|---|---|---|---|
| **a** 设备自动化面 | `scripts/device-ctl a11y-click <NAME> [--app APP] [--first] [--yes]`（extents→中心→注入点按，逻辑坐标）+ 离线自检（含哨兵/歧义/无匹配/无 `--yes` 四类 NEG）+ **设备正控/负控** + `TASKS/next/T80.md` 结账 + 报告 | L0（设备单写者） | `scripts/device-ctl`、`reports/a11y-click-r44-20261207.md`、`TASKS/next/T80.md` | `bash gate.sh --lane a` | 设备（`device-lock` 串行） |
| **b** D10 r45 巡检 | 窗 `2026-12-07T01:12:48Z → 现查时刻`：USTC 三箱 + GNOME/Mobian/GitHub 对象 + lore 7 线程 + bot-review 全树一次（距 r44 ≥30 min）。**零外发** | L0（只读） | `reports/d10-monitor-r45-20261207.md`（新建）、`TASKS/dim/D10.md`（追加 1 行） | `bash gate.sh --lane b` | 网络只读，串行 |
| **c** 门禁拆分（本轮唯一子代理） | 把本轮单体 `gate.sh` 用 `scripts/round-gate-split.sh --write` 拆成 `gates/_common.sh` + `gates/{a,b,c}.sh` + 薄调度器，原件留 `gate.monolith.sh`；**只做拆分与形态自证，不改任何判据** | worker 子代理 | `.pi/plans/2026-12-07-第四十四轮/{gate.sh,gate.monolith.sh,gates/}`、`LANE-C.md` | `bash gate.sh --lane c` | 纯本地 |

**顺序**：a（实现+自检）→ b（≥`01:42:48Z`）→ c（依赖 a/b 的 lane 名单，最后跑；拆分动作可由
子代理在 a 进行中先做，但 lane c 的 gate 校验在收尾时跑）。

**禁止**：任何 lane 不得 SMTP / 不得 issue·MR 评论 / 不得 push；设备只做本 lane 声明的动作
（点按 + 只读查询），不写设备文件（除既有 `device-ctl` 日志目录）。

## 判据

- **a**：① `bash -n scripts/device-ctl` rc=0；② `--selftest` **全 PASS 且 ≥5 条 `a11y-click` 用例**；
  ③ `--help` 有 `a11y-click`；④ 报告含**正控**（点中 ⇒ 目标变化）与**负控**（同名不存在/哨兵 extents ⇒ 不点）原始读数；
  ⑤ **判据自证**：把 `A11Y_EXTENTS_SENTINEL` 变异的临时副本跑 `--selftest` **必须变红**。
- **b**：窗口起止、六面数字结论、`rc=N`、需动作清单、零外发自查行；`TASKS/dim/D10.md` 追加行指向报告。
- **c**：`scripts/round-gate-split.sh --check` rc=0；`gate.sh --list` = `a b c`；`gates/` 3 个 lane 入口；
  `gate.monolith.sh` 与原单体逐字相同（sha 对）；阴性对照：变异 `gates/` 副本 ⇒ `--check` rc=1。

## 收尾（L0）

`bash gate.sh --all`、`~/.pi/agent/bin/docs-health --brief`、`scripts/check-doctor.sh` ⇒ FAIL=0；
`python3 scripts/reports-orphan-check.py --check` rc=0；`git commit`；本仓 `TASKS/NEXT.md` §4.0a 的 T80 行更新。
