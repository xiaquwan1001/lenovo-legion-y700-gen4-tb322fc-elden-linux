# phosh!2018 P0：intent 驱动 claim/可见性 + 异步竞态/旧缓存修复（2026-12-24）

> 状态：**已 push 到 fork branch/MR head `7da0e3d7`（含 P1）；P0/P1 离线 + 真机核心路径 PASS；MR !2018 描述已于 2026-12-24T08:09Z 更新为本文口径（外发记录见下）**。
> 基线：`World/Phosh/phosh!2018` 远端 branch `rotation-suggestion` = `aed8d787`（2026-12-08）。
> 本地提交：`563876e6`（父 `aed8d787`）；补丁 `0001-rotation-manager-drive-suggestion-claim-from-intent.patch`。
> 本地工作树：`/tmp/phosh-2018-20261224`（`git@gitlab.gnome.org:xuqianhui1001/phosh.git` clone）。
> **P1 跟进（2026-12-24）**：本地提交 `7da0e3d7`（父 `563876e6`），补丁 `0002-shell-inhibit-rotation-suggestions-for-landscape-fullscreen-apps.patch`；**离线源码/单测/构建 + 真机核心路径 PASS（释放 sensor+清建议+恢复，mode 不变；全量 meson test 已补跑：46/50（4 项为环境缺口，基线同失败，见 P1 device test 报告 §4））**，详见 `phosh/shell/phosh-2018/reports/phosh-2018-p1-offline-20261224.md` 与 `phosh/shell/phosh-2018/reports/phosh-2018-p1-device-test-20261224.md`。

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
   - `update_rotation_suggestion()` 在 `!claimed` 时 reset、不读缓存 orientation；`on_accelerometer_orientation_changed` 在未 claim 时直接返回。依据 iio-sensor-proxy 3.9：Claim 回复延迟到首读数、Release 不清缓存属性（见 `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`）。
   - `set_orientation_locked()` 改为总是 `claim_or_release_accelerometer()`，仅解锁时 `match_orientation()`。

## 验证读数

- 构建/单测：`bash phosh/scripts/build-phosh-fork-tests.sh /tmp/phosh-2018-20261224` → rc=0；ninja `[993/993]`；`rotate-button-geometry OK`、`rotation-suggestion OK`（2/2，Fail 0）；`RESULT: PASS`；日志 `/tmp/phosh-2018-build.log`（无 warning/error 行）。
- `git diff --check` rc=0；改动 6 文件 +199/−66（`src/rotate-button.c` `src/rotation-manager.c` `src/rotation-manager.h` `src/rotation-suggestion.c` `src/rotation-suggestion.h` `tests/test-rotation-suggestion.c`）。
- 真机（2026-12-24，见 `phosh/shell/phosh-2018/reports/phosh-2018-intent-device-test-20261224.md`）：临时部署 P0 件 `ff4d7ea6…` 到设备，实测 hold 300.4–300.5 ms / expire 5.002–5.008 s、inhibit 在 suggest 释放+清建议且不改 mode、sensor 档忽略 inhibit、orientation-lock/blank 立即 Release、在飞 Claim 翻转被 `Ignoring stale claim result` 丢弃且无泄漏、未锁屏按钮 154×154 px 可见、锁屏默认仍 claim/建议但按钮被遮挡；测试后已恢复原版 phosh `8f6dc44b…` 并撤 divert/hold/debug env。
- 物理旋转机身触发（left-up/right-up/bottom-up 与按钮 tap）已补测 PASS（见 §6）；偶发方向滞后未归因（§6.3）。

## 待用户/后续确认

1. MR 描述已按 `phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/mr-description.md` 更新到 !2018（2026-12-24T08:09:49Z，upstream-gate rc=0，receipt `receipt-mr2018.json`，回读与草稿一致 remote 1199B/local 1200B；records.tsv 已落账）。
2. 默认锁屏策略留给上游 guido 裁定；本仓只列设想方案：`phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/lockscreen-policy-options.md`（A 保持默认 FALSE / B shell 锁屏置 inhibited / C 不推荐）。
3. 后续：① 人工物理旋转补测 orientation 变化/抖动翻转；② 独占横屏全屏 app 前台由 shell/activity 层计算 `suggestion-inhibited`：**P1 已接线（commit `7da0e3d7`，见下 §P1），真机核心路径已 PASS（2026-12-24）**；③ iio 3.9-1 同 tick Claim+Release 可挂 25 s 超时（已观察未归因）。

## P1（2026-12-24 离线）：shell 层接 `suggestion-inhibited`

> 状态：**离线源码 + 单测 + chroot 构建通过；真机核心路径 PASS（2026-12-24，见 `phosh/shell/phosh-2018/reports/phosh-2018-p1-device-test-20261224.md`）；全量 meson test 已补跑：46/50（4 项为环境缺口，基线同失败，见 P1 device test 报告 §4）**。
> 提交：`7da0e3d7`（父 `563876e6`）；补丁 `0002-shell-inhibit-rotation-suggestions-for-landscape-fullscreen-apps.patch`；报告 `phosh/shell/phosh-2018/reports/phosh-2018-p1-offline-20261224.md`。

1. **判定口径（只在 shell 层计算，不写进 rotation-manager core）**
   - 抑制条件 = **存在 activated（前台）且 fullscreen（独占全屏）的 toplevel**，且**主显示器可见区域为横屏**，且 shell **未锁屏、未展开 overview**。
   - 横屏 = 由主显示器 `width/height` 与当前 transform 推导可见宽高（`phosh_rotation_suggestion_is_landscape(width, height, tilted)`）：竖屏手机面板（如 720×1440）仅 transform 90/270 时为横屏；原生横屏面板（平板/外接）NORMAL 即横屏、tilted 后为竖屏。degenerate 尺寸不算横屏。
   - **为什么不把 maximized 算进去**：phosh 会把普通应用最大化，若 maximized 也抑制，横屏下几乎所有普通 app 都看不到旋转建议按钮（误伤普通桌面）；因此只认独占 `fullscreen`。
   - **为什么排除 locked/overview**：锁屏/overview 覆盖时外协议里的 toplevel 可能仍标 `activated`，排除可避免误触发；锁屏默认策略仍维持 P0 的“交给用户裁”，不在 P1 改默认。
   - **不改变 mode**：shell 只调用 `phosh_rotation_manager_set_suggestion_inhibited()`，无任何 `set_mode()` 调用；`SENSOR_SUGGEST` 档保持不变，由 core 按 inhibited 清建议并释放 claim，`SENSOR` 自动旋转档仍不受 inhibited 影响。
2. **改动点**
   - `src/rotation-suggestion.{c,h}`：新增纯函数 `phosh_rotation_suggestion_is_landscape()`、`phosh_rotation_suggestion_should_inhibit()`（无 phosh 对象依赖，可单测）。
   - `src/shell.c`：`update_rotation_suggestion_inhibited()` 遍历 `PhoshToplevelManager` 计算策略并写 `suggestion-inhibited`；接入 `toplevel-added`、每个 toplevel 的 `notify::activated`/`notify::fullscreen`、`notify::num-toplevels`（关闭移除）、`notify::shell-state`（锁屏/overview）、主显示器 `configured`（transform/尺寸变化）、primary monitor 切换及 rotation manager 创建；用 toplevel 数据标记避免重复连接。
   - `tests/test-rotation-suggestion.c`：新增 8 个用例（共 20 个 subtest）：monitor-landscape、inhibit-fullscreen-landscape、no-inhibit-without-fullscreen、no-inhibit-in-portrait、no-inhibit-when-not-activated、no-inhibit-when-locked-or-overview、inhibit-restore（TRUE/FALSE 切换与离开恢复）、inhibit-keeps-mode（hint 跟随 inhibited 翻转；mode 不被改动由 shell 层无 `set_mode` 调用保证）。
3. **离线验证读数**
   - `bash phosh/scripts/build-phosh-fork-tests.sh /tmp/phosh-2018-20261224` → rc=0；ninja `[993/993]`；meson test `2/2 OK`（Fail 0）；`rotation-suggestion` TAP `1..20` 全 `ok`（含新增 8 个）；`rotate-button-geometry OK`；`RESULT: PASS`；原始日志 `/tmp/phosh-2018-p1-build.log`（复核重跑 `/tmp/phosh-2018-p1-build-recheck.log`；脚本默认只跑 `rotation-suggestion` 与 `rotate-button-geometry` 两个目标，**全量 meson test 已补跑：46/50（4 项为环境缺口，基线同失败，见 P1 device test 报告 §4）**）。
   - `git diff --check` rc=0；改动 4 文件 +306/−1（`src/rotation-suggestion.c` `src/rotation-suggestion.h` `src/shell.c` `tests/test-rotation-suggestion.c`）。
4. **真机结果与残项（明确）**
   - **真机核心路径 PASS（2026-12-24）**：横屏全屏 app 前台时 `inhibited=1/claimed=0` + `Released`；关闭后 `inhibited=0/claimed=1` + `Claimed` + 建议恢复；mode 保持 `SENSOR_SUGGEST`；`RESULT=PASS`、`restore=OK`。证据：`phosh/shell/phosh-2018/reports/phosh-2018-p1-device-test-20261224.md`、`phosh/reports/artifacts/phosh-2018-p1-device-test-20261224T071312Z/`。
   - **未逐个真机验证**（单测覆盖）：锁屏/overview/无 toplevel/最大化 app/竖屏全屏不误抑制；`SENSOR` 档 inhibited 不改变 claim。
   - `PhoshToplevelManager` 目前不对外发 `toplevel-changed`（只在 configured 变化时发），本轮按 overview 既有做法直接连每个 toplevel 的 `notify::activated`/`notify::fullscreen`，未改 toplevel-manager 信号面。
   - 焦点/全屏属性变化到 `suggestion-inhibited` 翻转仅在 shell 事件循环内同步完成，无额外防抖；真实 app 切换瞬间若出现一帧抑制/恢复抖动，需真机日志复核（未证实）。
   - P1 `7da0e3d7` 已 push 到 `origin/rotation-suggestion`；MR !2018 描述更新待用户批准。
