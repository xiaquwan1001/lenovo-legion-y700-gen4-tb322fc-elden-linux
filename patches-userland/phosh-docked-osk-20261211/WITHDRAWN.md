WITHDRAWN — 2026-12-11（第七十九轮复核）

结论：本补丁**不编、不部署、不投上游**。判词与依据 = `reports/h41-review-r79-20261211.md`。

`g_settings_set_boolean (a11y, "screen-keyboard-enabled", !enable)` 是上游 docked 的**定义性语义包**之一
（`v0.59.0 src/docked-manager.c:300-311` 同一函数里同时改 `button-layout` / `auto-maximize` / `screen-keyboard-enabled` /
`is-phone`）：用户显式打开 Docked = 「我把它当桌面用」，撤屏幕键盘是其中一个面，不是缺陷。

本补丁的问题：
1. 用 `PHOSH_MODE_HW_KEYBOARD`（chassis 是 laptop/desktop）作门，本机 handset ⇒ 该位恒 0 ⇒ 等价于「本机 docked 永不撤 OSK」，
   即永久删掉一条上游语义；
2. 把 `src/mode-manager.h:52-58` 的 TODO（决定**是否进** docked）当作「进后撤不撤 OSK」的门 —— 方向读反；
3. 它自述的已知缺口（平板外接键盘不被 chassis 反映）恰是它想覆盖的场景 ⇒ 在目标场景里也失效。

正解 = device-state 路线（TODO 原文），走 issue/MR 而不是本地补丁；按用户「不再做下游改动」只登记不立项。
新坑登记 = `PITFALLS #906`。
