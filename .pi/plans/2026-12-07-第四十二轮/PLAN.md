# 第四十二轮（2026-12-07）PLAN —— T84 MR 2/3+3/3 接线 / D10 r43

> 交接 brief 的剩余项：① D10 常设（窗口起点 `2026-12-07T00:08:58Z`，bot-review 间隔 ≥30 min）；
> ② T84 MR 2/3（rotation-manager 接线）与 3/3（按钮层表面）。文档下沉本轮不做（价值低于 T84）。
>
> 时间轴约束（硬）：r42 bot-review 跑在 `00:08:58Z` ⇒ 本轮最早 `00:38:58Z` 才可再跑；
> 故顺序 = 先做 T84 本地实现（无网络写面），到点再跑 D10 r43 的网络只读 lane。

## lane 表

| lane | 目标 | 执行者 | 写面（互斥） | gate | 资源 |
|---|---|---|---|---|---|
| **a** T84 MR 2/3 | `rotation-manager.c` 接线：`suggested-transform` 只读属性 + 锁定时保 claim 第三态 + 解锁/blank/mode OFF 复位；`phosh_rotation_manager_get_suggested_transform()` 公有 getter | L0（本地） | `build/phosh-fork-1156439`（fork 分支，本地提交）、`reports/t84-mr-progress2-20261207.md`、`TASKS/next/T84.md` | `bash gate.sh --lane a` | 纯本地 |
| **a** T84 MR 3/3 | 按钮层表面 `PhoshRotateButton`（GTK3 `GtkButton` 版）+ 几何纯函数 + 几何单测 + `shell.c` 面板生命周期接线 | L0（本地） | 同上 + `reports/t84-mr-progress3-20261207.md` + `scripts/check-phosh-fork-syntax.sh` | `bash gate.sh --lane a` | 纯本地 |
| **b** D10 r43 巡检 | 窗 `2026-12-07T00:08:58Z → 现查时刻`：USTC 三箱 + GNOME/Mobian/GitHub 对象 + lore 7 线程 + bot-review 全树一次（距 r42 ≥30 min） | L0（只读） | `reports/d10-monitor-r43-20261207.md`（新建）、`TASKS/dim/D10.md`（只追加 1 行表行） | `bash gate.sh --lane b` | 网络只读，串行 |

**顺序**：a（本地）→ 等 ≥00:38:58Z → b → 收尾。
**禁止**：任何 lane 不得 SMTP / 不得 issue·MR 评论 / 不得 push / 不得 `git add`（fork 仓外）；设备零写入。

## 判据

- **a**：① `reports/t84-mr-progress{2,3}-20261207.md` 在盘；② fork 分支 `rotation-suggestion` 含 4 笔提交
  （`b1e7d6b`、`0a29faa`、`1731790`、`42f3ac8`，subject 含 rotation/shell）；③ 几何单测 `g_test_run()` 全 ok；
  ④ `scripts/check-phosh-fork-syntax.sh` 对 `rotate-button.c`/`rotate-button-geometry.c`/`rotation-manager.c`/`shell.c` 全 OK；
  ⑤ 阴性对照：语法门对注入错拼的副本判 FAIL、几何单测对改错映射的副本 abort。
- **b**：窗口起止、六面数字结论、`rc=N`、需动作清单、零外发自查行；`TASKS/dim/D10.md` 追加行指向报告。

## 收尾（L0）

`bash gate.sh --all`、`~/.pi/agent/bin/docs-health --brief`、`scripts/check-doctor.sh` ⇒ FAIL=0；
`scripts/reports-orphan-check.py --check` rc=0；`git commit` 后交棒。
