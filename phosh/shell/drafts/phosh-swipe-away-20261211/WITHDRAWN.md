WITHDRAWN — 2026-12-11（第七十九轮复核）

结论：本补丁**不编、不部署、不投上游**。判词与依据 = `reports/h41-review-r79-20261211.md`。

- `phosh-swipe-away-20261211`：与已作废的 T126-A 同族（上游给鼠标的补偿是 hover ❌，`src/activity.c:507-527`）；
  且补丁在 `end-swipe` 里不区分输入类型 ⇒ 手指拖 25% 松手也会关窗（静默回归，H41③ 测不到）。
- `phosh-docked-osk-20261211`：改的是上游 docked 的**定义性语义包**（`docked-manager.c:300-311` 同时改
  `button-layout`/`auto-maximize`/`screen-keyboard-enabled`/`is-phone`）；`mode-manager.h:54` 的 TODO 方向是
  「决定是否进 docked」，不是「进后撤不撤 OSK」。正解是 device-state 路线，若要提上游走 issue 而不是本地补丁。

新坑登记 = `PITFALLS #906`。
