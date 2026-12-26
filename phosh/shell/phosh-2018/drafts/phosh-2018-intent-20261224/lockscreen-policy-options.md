# 默认锁屏策略：设想方案（留给上游 guido 裁定）

- 背景（实测，见 `phosh/shell/phosh-2018/reports/phosh-2018-intent-device-test-20261224.md` §2 #11）：`suggestion-inhibited` 默认 `FALSE` 时，锁屏亮屏仍 Claim 加速度计并运行 suggestion 状态机；按钮被锁屏层遮挡不可见，无泄漏，但传感器保持 Claim。
- 本仓不预设结论；以下方案供 guido 选，代码当前默认 = 方案 A，且已通过 `suggestion-inhibited` 属性支持方案 B，无需改 core 默认。

## 方案 A：保持默认 FALSE（现状）

- 行为：core 不硬编码锁屏；shell 不设置属性时锁屏仍 Claim 并跑建议状态机，按钮被锁屏层遮挡。
- 利：core 无产品策略；shell/下游可按需要设置属性；改动面 0。
- 弊：锁屏期间传感器持续 Claim、建议定时器空转（功耗/无谓采样）。

## 方案 B：shell 策略层在锁屏时置 `suggestion-inhibited=TRUE`（推荐备选）

- 行为：shell 在 `PHOSH_STATE_LOCKED` 时置属性 TRUE → core 释放传感器并清建议（mode 不变）；解锁后恢复。
- 利：复用 P1 已有 shell 策略注入点与 shell-state 监听，不改 core、不硬编码锁屏；与“横屏全屏 app 抑制”同一语义。
- 弊：需要 shell 明确锁屏/overview 策略口径（P1 已在 shell 层排除 locked/overview，扩展一处状态输入即可）；需真机补一条锁屏 release/resume 读数。

## 方案 C：仅隐藏锁屏按钮（不改 Claim）

- 行为：只在按钮可见性判断里排除锁屏态。
- 弊：传感器仍 Claim、建议仍运行，功耗问题不变，且与 P0 “按钮不重复 shell 检查”的去重原则冲突；不建议。

## 待 guido 确认的问题

1. 默认锁屏是否应释放传感器/停止建议（选 A 还是 B）？
2. 若选 B，是否希望由 phosh shell 直接做，还是由下游/发行版策略置属性？
