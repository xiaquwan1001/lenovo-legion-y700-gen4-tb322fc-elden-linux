# phosh !2018 夹具 F5a–F5e / F6 设备轮（2026-12-27）

- 被测件：`device/out/phosh-2018-rework-20261226/phosh-2018-rework-9889e244`（sha256 `d67e1875d7828df7b873e0a3bea8e672b52a590bd1ba1ef2ce60f210f97877d4`）
- 全量命令：`device/scripts/device-lock.sh -w 900 bash phosh/shell/phosh-2018/scripts/phosh-2018-fixture.sh --bin <bin> --bin-sha <sha>`
- 结论：**全量 12 用例（F0/F1/F2/F3/F4/F5a/F5b/F5c/F5d/F5e/F6/F7/F8）PASS，`RESULT=PASS` rc=0**；F8 恢复 stock 9/9。
- 证据：`phosh/reports/artifacts/phosh-2018-fixture-20261227T014601Z/`（`summary.txt`、`f5a-inhibit.log`、`f5b-maximized.log`、`f5c-overview.log`、`f5d-lockscreen.log`、`f5e-sensor-mode.log`、`f6-jitter.log`、`f6-jitter.json`、`f6-frames/`、`f7-log-clean.txt`、`restore-verification.log`、`f4-*` 等）
- P0-6 判红对照复跑（最终脚本版，缺陷件 `phosh-2018-rework-b92b97a5` sha `d59c020d…`，`--case F0,F1,F2,F3,F8`）：**`RESULT=FAIL` rc=1**，F1/F8 PASS，F2 三方向 `SUGG orient=(null)`、F3 无 suggestion/epoch；证据 `phosh/reports/artifacts/phosh-2018-fixture-20261227T015045Z/`。

## 新用例读数

| 用例 | 结果 | 关键读数 |
|---|---|---|
| F5a 横屏全屏 inhibit | PASS | transform 270 + 全屏 app ⇒ `inhibited=1 claimed=0 desired=0 SUGG=(null) BUTTON=0`，journal `Rotation suggestion inhibited: 1 (landscape: 1)`、`Claiming accelerometer: 0`/`Released accelerometer`；关 app ⇒ `inhibited=0 claimed=1` 且注入 `left-up` 再次出现建议；竖屏全屏（transform normal）记录为 `inhibited=0 claimed=1` + `inhibited: 0 (landscape: 0)`（仅记录，不判 PASS/FAIL） |
| F5b maximized | PASS | maximize app ⇒ `inhibited=0 claimed=1`，注入 `left-up` 出 `SUGG=left-up BUTTON=1`、Transform 仍 270；互斥自检 `inhibit_rule=PASS (fullscreen=1 maximized=0)` |
| F5c overview | PASS | 全屏 app 时 `inhibited=1`；`KEY_LEFTMETA` 进 overview ⇒ shell 位 `shell=16`（OVERVIEW）、`inhibited=0 claimed=1`；overview 内注入出建议（按代码现状记录）；退出 overview ⇒ `inhibited=1 claimed=0 shell=0`；关 app ⇒ `inhibited=0 claimed=1` |
| F5d 锁屏 blank/亮屏 | PASS（硬口径） | 亮屏注入 `left-up` 出建议；uinput-power（`--hold-ms 200`）⇒ `shell=2`（BLANKED）、`claimed=0 desired=0 SUGG=(null) BUTTON=0` + journal release；屏灭注入无建议；再按 power ⇒ `unblanked=1 claimed=1`。**记录项**：本次亮回后 `locked_bit=0`（blank 未置 LOCKED 位），亮回注入 `left-up` 出建议但非“锁屏亮屏”样本；策略 A/B/C 仍未裁决，不作 PASS/FAIL |
| F5e SENSOR 档 | PASS | `set-mode 1` + 注入 `left-up` ⇒ 自动旋转 `Transform: 90`、`SUGG=(null) BUTTON=0`、无 accepted/suggestion 行；切回 `set-mode 2` + transform 270 + 注入 `bottom-up` ⇒ `SUGG=bottom-up BUTTON=2`、Transform 仍 270 |
| F6 一帧抖动 | PASS | 全屏 app 前台↔退出窗口 journal 事件：`inhibit_on=1/inhibit_off=1`、`inhibit_flaps=0`、`nonzero_while_inhibited=0`、`transient_lt_1s=0`；静止阴性 3 s：`neg_control_flaps=0`；前后各 3 帧共 6 帧落盘 `f6-frames/` |

## 本轮新增/改动

- `phosh-2018-fixture.sh`：新增 F5a/F5b/F5c/F5d/F5e/F6 用例与 `--case` 白名单/dry-run 计划；F1 按需部署测试 app 与 `uinput-power`；restore/F8 残留清单纳入 `/tmp/phosh-2018-fixture-app.py`、`/tmp/phosh-2018-uinput-power`、app log；修复 restore 中 pkill 自匹配陷阱（pkill 单独一条 ssh，不与含目标文件名的 rm 合并）。
- 新增 `phosh/shell/phosh-2018/scripts/phosh-2018-fixture-app.py`（GTK4；`--mode fullscreen|maximize`）。
- `uinput-power` 走真实 ELF 执行（`$DEV_POWER --hold-ms 200`），不可 `sh $DEV_POWER`。
- F0 在上一轮异常恢复遗留 divert/hold 时会拒绝继续（`phosh-unexpectedly-held`），需先恢复 stock 再起整轮。

## 边界（仍未覆盖）

- 锁屏亮屏（LOCKED 位）注入策略样本未取得：本次 `uinput-power` blank 只置 `PHOSH_STATE_BLANKED`，亮回后 `locked_bit=0`；策略 A/B/C 仍待维护者裁决，F5d 只记录。
- F6 为 journal 事件级判据 + 6 帧落盘，不是逐帧（~16.7 ms）采集；单帧级闪现仍需批次 3 高帧率采集器（P1-7）。
- 真机物理旋转/手感/真电源键硬件按下仍属 L4/HIL 人工项。
