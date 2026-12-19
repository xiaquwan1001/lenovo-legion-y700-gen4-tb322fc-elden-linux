# PLAN: lane-device-automation — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §2 行 `T80`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

两条工具缺口已上机验收通过：`device-ctl kill-by-name`（`rc 3→0→1`，真杀、零命中不假绿，selftest 87/87）、
`a11y-click.py`（rc 表 0/1/2/5/6 + **rc=7 = 坐标系未声明拒绝点击**，selftest 19/19，`PITFALLS #861`）；
第四十四轮把 `a11y-click` 接进统一入口 `device-ctl`（**selftest 95/95**），上机正负控四档全命中；
**余 = 3 项工具缺口 + 撕屏取证/音色听感（归人 H7）**。

## 2. 开放项清单

- ① `a11y-act` 白名单只放 `phosh` / `phosh-osk-stevia` ⇒ 关不掉第三方窗口（上一轮退回 `kill`）；本轮 `kill-by-name` 补了「杀」，
  但「按语义操作第三方 app 节点」仍无入口。源：`TASKS/next/T80.md`「★2026-12-03 AT-SPI 语义点选试点」节「工具缺口 2 条」。
- ② 控件级点按未覆盖：`elden-osk-flow-target` 子节点 `extents` 的 x/y 恒 0（`text box [0,0,868,34]`、`button '关闭' [0,0,36,30]`）
  ⇒ **只有 window/frame 一级矩形可信**；按控件级点按需宿主侧再叠「控件在窗口内的布局」，本轮不做、无可靠来源。源：「★2026-12-07 第四十四轮」节末段。
- ③ OSK/layer surface 触摸注入不可用：注入触摸点打不动 layer-shell 上的键（`#755`）⇒ 该面只能用 AT-SPI 语义动作绕过。源：「★2026-12-01 OSK 侧四个真手指项转机器判据」节。
- ④ 顶栏标定一类「已知弱项」维护：`device-regression.sh` 第 6 项按 grab.png 的 IHDR 取帧方向、每方向各自标定（竖屏 `(W/2,20)`、无窗态 `(10,112,112)`），
  换壁纸/主题会 FAIL ≠ 桌面坏。源：「★2026-12-03 判据修正」节 + `archive/20261219-reports-old/device-regression-20261130.md`。
- ⑤ 归人面（不在本 lane 执行）：撕屏取证（`grim` 单帧 92–400 ms，60 fps 级取证做不到）与音色听感。源：「★2026-12-06 第三十六轮」末句。

## 3. 判据

- 统一入口自检常绿：`bash scripts/device-ctl --selftest` → **95/95 PASS**（`a11y-click` 的 rc 7/5 不被吞、缺 NAME rc=2、`--dry-run` 不调桩）。
- 回归入口：`bash scripts/device-regression.sh --selftest`（49/49）+ `--quick`（9 PASS / 0 FAIL）+ `--ui`（10 PASS / 0 FAIL）。
- 语义纪律（`AGENT-OPS §3` 硬线）：设备验证一律走 `scripts/device-ctl`；**语义不得降级**（`grab` 成功 ≠ 桌面正常、`assert-window` ≠ 输入链通）；
  `screenshot` 只证出帧、`topbar-color` 只证「帧与标定一致」；`windows` 空输出判 SKIP 不是 FAIL。
- 坐标系硬门：AT-SPI `extents` **不是屏幕坐标** ⇒ 无 `--origin` 必须 rc=7 且一条 tap 都不发（`PITFALLS #861`）。
- 写文件纪律：设备写文件一律 `device-ctl put`（0 字节源 rc=2 拒绝 + 原子 mv），禁 `ssh 'cat > f'`（`PITFALLS #800`）。
- 设备侧守护进程一律按 `PITFALLS #804` 模板（`setsid timeout -k 2 <TTL>` + 按进程组杀 + 回报 `cleanup=ok|failed`）。

## 4. 指针

- 源：`TASKS/next/T80.md`（原行「6 类真空」表 + P1 接入 + 第三/四十四轮各 ★ 节）。
- 报告：`archive/20261219-reports-old/device-automation-inventory-20261130.md`、`archive/20261219-reports-old/device-ctl-20261130.md`、`archive/20261219-reports-old/device-regression-20261130.md`、
  `archive/20261219-reports-old/atspi-probe-20261130.md`、`archive/20261219-reports-old/t80-atspi-pilot-20261203.md`、`reports/t80-a11y-click-r36-20261206.md`、`reports/a11y-click-r44-20261207.md`。
- 件：`scripts/device-ctl`、`scripts/a11y-click.py`、`scripts/device-regression.sh`、`scripts/gtk4-row-probe.sh`、`scripts/osk-flows.sh`、`scripts/gesture-apk-flows.sh`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §2（T80 行）、§5-A（T80→H7 已并）。

需人片 → `TASKS/HUMAN.md`（待裁决组）：撕屏取证 + 音色听感（报告 §2 T80 行 ＋C 片 = 现有 **H7**）。
