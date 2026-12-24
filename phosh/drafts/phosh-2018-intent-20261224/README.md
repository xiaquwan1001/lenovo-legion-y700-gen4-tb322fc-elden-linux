# phosh!2018 P0：intent 驱动 claim/可见性 + 异步竞态/旧缓存修复（2026-12-24）

> 状态：**已 push 到 fork branch/MR head `563876e6`；构建/单测 + 真机 P0 核心路径通过；MR 描述新草稿未发送（按用户要求先真机再考虑外发）**。
> 基线：`World/Phosh/phosh!2018` 远端 branch `rotation-suggestion` = `aed8d787`（2026-12-08）。
> 本地提交：`563876e6`（父 `aed8d787`）；补丁 `0001-rotation-manager-drive-suggestion-claim-from-intent.patch`。
> 本地工作树：`/tmp/phosh-2018-20261224`（`git@gitlab.gnome.org:xuqianhui1001/phosh.git` clone）。

## 改动

1. **意图输入 `PhoshRotationManager:suggestion-inhibited`**
   - 新增可读写属性与 `set/get_suggestion_inhibited()`；默认 `FALSE`。
   - 说明：这是 shell 策略输入，表示当前交互意图不要旋转建议（例如独占横屏全屏游戏/应用，或某天决定锁屏不提示）；**核心不再硬编码 `PHOSH_STATE_LOCKED`**。
   - `sensor-suggest` 下置 `TRUE`：清 suggestion + 释放传感器；不改 mode、不影响 `sensor` 自动旋转档。
   - 默认 `FALSE` 时锁屏亮屏也允许建议（若产品要保留默认锁屏隐藏，由 shell 策略置该属性，不改 core/button）。
2. **claim 条件与按钮可见性统一**
   - `claim_accelerometer_needed()`：`OFF`=否；`SENSOR`=未 blank 且未 orientation-lock；`SENSOR_SUGGEST`=`suggestion_enabled()`（mode + 未 lock + 未 blank + 未 inhibited）。
   - `PhoshRotateButton:is_visible()` 只跟随 `suggested-transform != NORMAL`；删掉按钮里的 `PHOSH_STATE_LOCKED|BLANKED` 重复判断与 shell-state 回调。
   - `phosh_rotation_suggestion_should_hint()` 增加 `inhibited` 参数，测试矩阵补 `no-hint-when-inhibited`。
3. **Claim/Release 异步竞态与旧缓存**
   - `claimed`（已确认）+ `desired_claim`（最后请求）+ `claim_serial`；每次 Claim/Release 递增 serial，`GWeakRef` 持对象，回调忽略过期 serial；在飞 Claim 期间状态变化可发 Release（旧代码 `claim==claimed` 早退会漏 Release）。
   - Claim 失败时重置 `desired_claim = claimed`，等下次状态变化重试（不循环重试）。
   - `update_rotation_suggestion()` 在 `!claimed` 时 reset、不读缓存 orientation；`on_accelerometer_orientation_changed` 在未 claim 时直接返回。依据 iio-sensor-proxy 3.9：Claim 回复延迟到首读数、Release 不清缓存属性（见 `phosh/reports/iio-sensor-proxy-contract-20261224.md`）。
   - `set_orientation_locked()` 改为总是 `claim_or_release_accelerometer()`，仅解锁时 `match_orientation()`。

## 验证读数

- 构建/单测：`bash phosh/scripts/build-phosh-fork-tests.sh /tmp/phosh-2018-20261224` → rc=0；ninja `[993/993]`；`rotate-button-geometry OK`、`rotation-suggestion OK`（2/2，Fail 0）；`RESULT: PASS`；日志 `/tmp/phosh-2018-build.log`（无 warning/error 行）。
- `git diff --check` rc=0；改动 6 文件 +199/−66（`src/rotate-button.c` `src/rotation-manager.c` `src/rotation-manager.h` `src/rotation-suggestion.c` `src/rotation-suggestion.h` `tests/test-rotation-suggestion.c`）。
- 真机（2026-12-24，见 `phosh/reports/phosh-2018-intent-device-test-20261224.md`）：临时部署 P0 件 `ff4d7ea6…` 到设备，实测 hold 300.4–300.5 ms / expire 5.002–5.008 s、inhibit 在 suggest 释放+清建议且不改 mode、sensor 档忽略 inhibit、orientation-lock/blank 立即 Release、在飞 Claim 翻转被 `Ignoring stale claim result` 丢弃且无泄漏、未锁屏按钮 154×154 px 可见、锁屏默认仍 claim/建议但按钮被遮挡；测试后已恢复原版 phosh `8f6dc44b…` 并撤 divert/hold/debug env。
- 未做：物理旋转机身触发的 orientation 变化/抖动/翻转（需人工）、按钮点击 tap；MR 描述未发。

## 待用户/后续确认

1. MR 描述更新草稿在 `phosh/drafts/phosh-2018-intent-20261224/mr-description.md`（intent 口径），**未发送**；待用户确认后再改 MR 描述/回帖。
2. 默认 `suggestion-inhibited=FALSE` 真机实测：锁屏仍 claim 传感器并跑建议定时器，但按钮被锁屏层遮挡不可见（报告 §2 #11）；若想默认锁屏省电/不提示，需要 shell 策略层接一个输入源（例如 shell-state→inhibited），不要写回 core 硬编码。
3. 后续：① 人工物理旋转补测 orientation 变化/抖动翻转；② 独占横屏全屏 app 前台由 shell/activity 层计算 `suggestion-inhibited`；③ iio 3.9-1 同 tick Claim+Release 可挂 25 s 超时（已观察未归因）。
