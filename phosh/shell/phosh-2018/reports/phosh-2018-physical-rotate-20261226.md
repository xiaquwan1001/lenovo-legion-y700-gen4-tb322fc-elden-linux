# phosh !2018 rework（b92b97a5）物理旋转 + 真实触摸按钮测试（2026-12-26）

**结论（诚实记录）**：物理旋转多方向多次（用户现场操作）**未出现旋转按钮**，真实触摸按钮路径**未完成**；同时抓到一条**代码级根因（静态已确认、待修后复测）**：
`on_accelerometer_orientation_changed()` 只调用 `match_orientation(self)`，**漏调 `update_rotation_suggestion(self)`**，因此物理传感器事件永远不会进入 suggestion（此前自动测试用 gdb 直接注入 `phosh_rotation_suggestion_set_orientation()`，绕过了这个回调，掩盖了缺口）。

- 被测件：`device/out/phosh-2018-rework-20261226/phosh-2018-rework-b92b97a5`（sha256 `d59c020d0d730da656eb56aaff86f17425aa792afa977411973c0dbe63c0845f`），部署到 `/usr/libexec/phosh`（divert + hold）。
- 设备：TB322FC/elden，Linux 槽 `_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。
- 证据目录：`phosh/reports/artifacts/phosh-2018-rework-device-20261226/physical-20261226/`（截图 01/03/05/07/09、setup/inspect/sensor/restore 日志、`12b-phys-mon2-raw.log`）。
- 测试状态：**未解（侧缺陷）/ 未完成（真实触摸按钮）**；本轮未改代码、未外发；设备已恢复 stock。

## 1. 过程与读数（用户现场物理操作）

| 步 | 状态/读数 | 证据 |
|---|---|---|
| 部署 + 解锁 + 置档 | `new_phosh_pid=114845`，sha=`d59c020d…`，`STATE mode=2 claimed=1 desired=1 lock=0 inhibited=0 blanked=0 shell=0`，`transform=270`（横屏），桌面截图 | `physical-setup.log`, `01-before-rotate.png` |
| 第 1 次物理旋转（多方向） | 用户反馈无按钮；日志显示 13:01:43/13:01:45 `orientation-lock` 又被切回 `true`（`Claiming accelerometer: 0` / `Released accelerometer`），期间 `claimed=0`、`SUGG orient=(null)`、`BUTTON transform=0` | `02-after-physical-rotate.log`, `03-after-physical-rotate.png` |
| 第 2 次（重建准备） | 重新置 `lock=0`、`claimed=1`、`shell=0`；第 2 次采集因启动命令重定向写错（被 `>/dev/null` 覆盖）没采到 monitor 日志；用户反馈仍无按钮；只读探测确认 `iio-sensor-proxy` 正常、`AccelerometerOrientation="bottom-up"` | `04..09-*.log/png`, `10-sensor-probe.log` |
| 第 3 次（带逐行传感器采集） | 用户左右多次旋转；`monitor-sensor` 明确记录 `Accelerometer orientation changed: right-up / normal / bottom-up / right-up / normal / right-up`（传感器有事件）；同时 `busctl ... AccelerometerOrientation = "right-up"`；但 phosh `SUGG orient=(null)`、`BUTTON transform=0` 始终不变，journal 无 suggestion/rotate 日志 | `11-start-sensor-capture.log`, `12-final-hardware-rotate-evidence.log`, `12b-phys-mon2-raw.log` |

## 2. 代码级根因（静态已确认，待专项修 + 上机复测）

- 文件：`/tmp/phosh-2018-rework-20261226/src/rotation-manager.c`（重做分支 head `b92b97a5`，对应 `phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/patches/0002-rotation-manager-Add-a-sensor-suggest-mode.patch`）。
- 现状（约 541–552 行）：
  ```c
  on_accelerometer_orientation_changed (PhoshRotationManager *self, ...)
  {
    if (!self->claimed)
      return;
    match_orientation (self);   /* ← 只做自动旋转匹配 */
  }
  ```
- 缺失：`update_rotation_suggestion (self);`（同文件已有该函数，`on_accelerometer_claimed()` 里调用过）。因此 `PhoshRotationSuggestion` 只在 claim 完成那一刻被喂一次当时缓存方向，之后传感器方向变化不再喂入；`hold 300ms / expire 5s` 路径在真实传感器事件下永远不触发。
- 为什么此前自动测试没暴露：`phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh` 的 `inject-orient` 用 gdb 直接调用 `phosh_rotation_suggestion_set_orientation($rm->suggestion, "left-up")`，绕过了 `on_accelerometer_orientation_changed`；真实旋转走 sensor-proxy 属性通知 → 漏调，故 `SUGG` 恒 `(null)`。
- 判据建议（修后复测）：真实旋转时 `phosh_dbus_sensor_proxy_get_accelerometer_orientation()` 变化后 ≤300 ms，journal/state 应出现 `SUGG orient=right-up|left-up`、`BUTTON transform=1|3`，5 s 无操作回 `(null)`；真实触摸点击按钮后 journal `Rotation suggestion N accepted` + 屏幕 transform 切换。

## 3. 设备恢复与校验（已恢复 stock，读回）

读回原文 `13-restore-verification.log`：

| 项 | 读数 |
|---|---|
| `/usr/libexec/phosh` sha256 | `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`（= stock） |
| phosh 进程数 | `1`（pid `144844`） |
| divert / hold | `divert=0`；`hold=iio-sensor-proxy,libssc-bin,libssc2`（无 phosh） |
| greetd / failed units | `active` / `0` |
| orientation-lock / transform | `true`（= 测试前原值）/ `Transform: 270`（= 测试前） |
| `.phoshdebug` / 残留 / `G_MESSAGES_DEBUG` | 已删；`leftovers=` 空；phosh environ `G_MESSAGES_DEBUG` 计数 `0`（`systemctl --user unset-environment` 清过用户管理器环境） |

## 4. 待后续专项

1. 修复 `on_accelerometer_orientation_changed()` 补调 `update_rotation_suggestion()`（并检查 `set_mode` / `blank` / `inhibit` 相关路径是否也需要喂入），重跑单测与重做件构建。
2. 重测物理旋转 → 按钮出现（300 ms hold / 5 s expire）+ 真实手指点击接受；顺带覆盖锁屏/overview/竖屏全屏/maximized 等 inhibit 边界。
3. 修正 `phosh-2018-rework-device-test.sh` 的 `cleanup` orientation-lock 写回路径（旧写法 `dbus-run-session` 写不到在线会话总线，见既有设备报告 §4）。
