# 第四十三轮（2026-12-07）PLAN —— 文档下沉第 8 刀 / D10 r44

> 交接 brief 的剩余项：① D10 常设（窗口起点 `2026-12-07T00:39:12Z`，bot-review 间隔 ≥30 min）；
> ② T84 剩 meson 真构建与上机验收（都要人/root，不做）；③ 可选文档下沉（`TASKS/dim/*.md` 长行）；
> ④ T82 只等上游/§7 名额。
>
> 时间轴约束（硬）：r43 bot-review 跑在 `00:39:12Z` ⇒ 本轮最早 `01:09:12Z` 才可再跑；
> 故顺序 = 先做文档下沉（纯本地、无网络写面），用 `auto_timer` 到点再跑 D10 r44 的网络只读 lane。

## lane 表

| lane | 目标 | 执行者 | 写面（互斥） | gate | 资源 |
|---|---|---|---|---|---|
| **a** 文档下沉第 8 刀 | `TASKS/dim/D10.md`「复扫轮次读数」表行保留最后 4 行（r40–r43），早期 5 行（12-04 c/d/e/f + 12-05 r36，≈9.2 KB）逐字下沉到 `TASKS/sessions/2026-12-07-D10轮次读数下沉-b.md`，原处留指针行；顺带把 r40–r43 四行移到表内（纯搬移，不改字） | L0（本地） | `TASKS/dim/D10.md`、`TASKS/sessions/2026-12-07-D10轮次读数下沉-b.md`、`.pi/plans/2026-12-07-第四十三轮/checks/` | `bash gate.sh --lane a` | 纯本地 |
| **b** D10 r44 巡检 | 窗 `2026-12-07T00:39:12Z → 现查时刻`：USTC 三箱 + GNOME/Mobian/GitHub 对象 + lore 7 线程 + bot-review 全树一次（距 r43 ≥30 min） | L0（只读） | `reports/d10-monitor-r44-20261207.md`（新建）、`TASKS/dim/D10.md`（只追加 1 行表行） | `bash gate.sh --lane b` | 网络只读，串行 |

**顺序**：a（本地）→ 等 ≥`01:09:12Z` → b → 收尾。
**禁止**：任何 lane 不得 SMTP / 不得 issue·MR 评论 / 不得 push；设备零写入。

## 判据

- **a**：① `TASKS/dim/D10.md` 字节下降 ≥20%（27 102 → 17 848 B，−34%）；② 指针行
  `⟪已下沉（第 8 刀）…下沉-b.md…⟫` 在盘；③ 归档件含 5 行逐字原文（§「早期轮次读数表行」）；
  ④ 多重集回找 `lines_kept.py` `missing=0` ⇒ rc=0；⑤ 阴性对照：删归档件一行 ⇒ `missing≥1` 且 rc=1。
- **b**：窗口起止、六面数字结论、`rc=N`、需动作清单、零外发自查行；`TASKS/dim/D10.md` 追加行指向报告。

## 收尾（L0）

`bash gate.sh --all`、`~/.pi/agent/bin/docs-health --brief`、`scripts/check-doctor.sh` ⇒ FAIL=0；
`scripts/reports-orphan-check.py --check` rc=0；`git commit` 后交棒。
