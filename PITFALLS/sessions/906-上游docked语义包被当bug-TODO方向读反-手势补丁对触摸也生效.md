# #906 把上游 docked 的「整语义包」当 bug 修 + 把 TODO 的判据方向读反 + 手势补丁不分输入类型

## 结论

「docked 打开就撤屏幕键盘」**不是缺陷**，是上游 `phosh_docked_manager_set_enabled()` 的**语义包**之一；
「拖过 1/4 强制收尾」这类「让鼠标也能用手势」的补丁在 `end-swipe` 里**不区分输入类型**，会静默改掉手指行为。
两件都属「立项本身有问题」，2026-12-11 因此把 H41 作废、在役 phosh 从 elden8 降回 elden7。

## 判据（可复跑）

- **语义包**：`v0.59.0 src/docked-manager.c:300-311` 一处函数里同时改 `button-layout` / `auto-maximize` /
   `screen-keyboard-enabled` / `is-phone`(/gtk4) —— 四行是同一个「当桌面用」语义，拆一条出来修就是改语义。
   判别法：**改动点的上下三行是否也在改同类东西**；是 ⇒ 先证明上游认为它有 bug（issue/文档），否则不是 bug。
- **TODO 方向**：`src/mode-manager.h:52-58` 的 `PHOSH_MODE_DOCKED_*_MASK` 用 hw-flags 计算「**当前是否算 docked**」，
   `/* TODO: Use phoc-device-state for keyboard detection */` 挂在这个 mask 上 ⇒ 方向是「**进 docked 之前**判断键盘」。
   把它拿去当「进 docked 之后撤不撤 OSK」的门 = 方向读反。判别法：TODO 所在**定义处**（不是引用处）决定方向。
- **手势补丁必须分输入类型**：`HdySwipeTracker` 的 `end-swipe` 对指针与触摸共用；
   任何「指针不够快所以按距离判」的补丁都会连触摸一起改（本例：手指慢拖 25% 松手也关窗）。
   判别法：`grep -n 'GdkDevice\|input_type\|event->' <补丁文件>` 命中 0 条而补丁声称只影响鼠标 ⇒ 回归面未评估。
- **验收设计要能看见手势补丁的回归**：H41③「手指零回归」只列了「拖卡片/拖抽屉/OSK 下滑/短按」，**不含「拖 25% 松手」**
   ⇒ 判据结构性看不见该回归（参见技能 `criterion-self-proof` 的「夹具/取数键自伤」类）。

## 后果与处置

- 在役 phosh elden8（含这两枚）降回 elden7：`573e57e1…`、`dpkg -V` 空、`1×phoc+1×phosh`、greetd active。
- 两枚补丁目录标 `WITHDRAWN.md`（不编、不部署、不投）。
- 若要向上游说话，形状是 **issue**（"docked with a pointer only should not disable the OSK toggle"）+ device-state 正解，
  不是本地补丁；按用户「不再做下游改动」只登记不立项。

## 指针

`reports/h41-review-r79-20261211.md`（判词 + 读数 + 正负对照）、`reports/phosh-elden8-r77-20261211.md`（原件）、
`reports/ux-upstream-vs-downstream-r78-20261211.md`（同为「上游已有」的判据）。
