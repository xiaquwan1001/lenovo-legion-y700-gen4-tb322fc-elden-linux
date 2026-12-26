# phosh !2018 P0（suggestion-inhibited + Claim/Release 竞态）真机测试记录

- 日期：2026-12-24（CST）；设备：TB322FC/elden（root@192.168.7.1，Linux 在线）
- 被测件：本地 commit `563876e6`（父 `aed8d787`）chroot 构建 `/opt/elden/arm64-sid/build-phosh-fork/build/src/phosh`，sha256 `ff4d7ea646f467ff493b177e8287d7c0a859baabc3b8af388266fe310210b224`（10,907,664 B）
- 基线/回滚件：设备原版 phosh `0.59.0-1+b1`，`/usr/libexec/phosh` sha256 `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`（备份 `device/out/phosh-2018-20261224/orig-phosh-stock-8f6dc44b.bin`）
- 参考计划：`phosh/shell/phosh-2018/reports/phosh-1165-claim-policy-device-test-plan-20261224.md`（本记录为实跑读数，不改计划）
- 原始日志摘录：`phosh/reports/artifacts/phosh-2018-device-test-20261224/rotation-journal.txt`（172 行，sha256 `66000ecbc0f4f8e0c28853f12d37bd6f975c2330dc628f8b3f7f94184eb1ae52`）
- 状态：**P0 核心路径真机已验证；物理旋转触发的 orientation 变化未做（需人工旋转机身）；MR 描述/上游发言未发（按用户要求先真机再考虑外发）**。fork branch `rotation-suggestion` 在本轮开始前已 push 到 `563876e6`（MR !2018 head 已更新）。
- 物理旋转 + 按钮 tap 检测脚本（2026-12-24 新增）：`phosh/shell/phosh-2018/scripts/phosh-2018-physical-test.sh`（自动部署 P0/开 debug/置 SENSOR_SUGGEST+解锁+inhibit=0、轮询打印 journal、Ctrl-C 后保存读数并恢复原版）。
- **P1 离线跟进（2026-12-24）**：shell 层接 `suggestion-inhibited`（commit `7da0e3d7`，补丁 `phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/0002-shell-inhibit-rotation-suggestions-for-landscape-fullscreen-apps.patch`）离线源码/单测/构建 + **2026-12-24 真机核心路径 PASS**（`inhibited=1` 释放 sensor+清建议、离开恢复、mode 不变；证据 `phosh/shell/phosh-2018/reports/phosh-2018-p1-device-test-20261224.md`，`phosh/reports/artifacts/phosh-2018-p1-device-test-20261224T071312Z/`）；全量 meson test 已补跑：46/50（4 项为环境缺口，基线同失败，见 P1 device test 报告 §4）。本报告 §2/§6 的真机读数仍只属于 P0 件 `ff4d7ea6…`。

## 1. 方法与环境

- 设备基线只读实测：`phosh 0.59.0-1+b1`、`phoc 0.59.0-1`、`iio-sensor-proxy 3.9-1`、`libssc2 0.4.4-2.1`；启动时 `AccelerometerOrientation="right-up"`，`HasAccelerometer=true`，`orientation-lock=false`；无 phosh divert/hold。
- 部署：`device-ctl put` 二进制到 `/tmp`，设备侧跑 `phosh-install.sh --install`（`dpkg-divert` 到 `.dpkg-dist` + `apt-mark hold phosh`）；`systemctl restart greetd` 生效；测试后已恢复原版件并撤 divert/hold（见 §5）。
- 日志：临时写 `/home/xuqianhui1001/.phoshdebug`（`export G_MESSAGES_DEBUG=all`）→ 重启后 phosh `/proc/<pid>/environ` 确认含 `G_MESSAGES_DEBUG=all`，journal 可见 `phosh-rotation-*` debug 行；测后已删除并 `systemctl --user unset-environment G_MESSAGES_DEBUG`（见 §5）。
- 注入：`suggestion-inhibited`/mode 没有 D-Bus 导出；本轮用设备已装 `gdb` attach phosh（带 debug_info 未 strip），调用 `phosh_rotation_manager_set_mode()` / `set_suggestion_inhibited()` / `set_orientation_locked()` 注入；状态读数用 gdb 读 `PhoshRotationManager` 字段。gdb attach 会短暂停 phosh 主循环，**延迟读数只在 gdb 返回后无二次 attach 的窗口测**；`state` 读数本身会冻结定时器，下列延迟均取自 journal 时间戳。

## 2. 真机读数（journal 时间戳，CST）

| # | 场景 | 动作/读数 | 判读 |
|---|---|---|---|
| 1 | 启动默认 | 10:42:19.195 `Setting mode: 1`（sensor）+ `Claiming accelerometer: 1`；10:42:19.469 `Claimed accelerometer`（**274 ms**，SSC 首开） | 默认 sensor 档 claim 正常 |
| 2 | mode off -> suggest | 10:45:01.457 `Setting mode: 0` + `Claiming: 0`；10:45:01.462 `Released`（4.6 ms）。10:45:04.022 `Setting mode: 2` + `Claiming: 1`；.037 `Claimed`（15 ms）；.337 `Rotation suggestion: right-up`（**Claimed 后 +300.5 ms**）；映射并配置 `phosh rotate button` 48×48；10:45:09.345 `Rotation suggestion: none`（**5.008 s** 过期） | hold 300 ms / expire 5 s / 按钮映射可见链路成立 |
| 3 | suggest 下 inhibit 清活动建议 | 10:47:49.190 suggestion `right-up` + 按钮 mapped；10:47:51.081 `Rotation suggestion: none` → `Claiming: 0` → .085 `Released`（3.8 ms）。gdb 状态：`mode=SENSOR_SUGGEST, claimed=0, desired_claim=0, inhibited=1, orientation=NULL` | inhibit 不清 mode，先清建议再释放；状态一致 |
| 4 | inhibit 解除 | 10:47:53.518 `Claiming: 1`；.537 `Claimed`（19 ms）；.838 suggestion `right-up`（+300.5 ms）；10:47:55.054 none（5.002 s） | 重新 claim / hold / expire 正常 |
| 5 | sensor 档 inhibit 不影响 claim | gdb `set-inhibit 1/0` 期间 journal **0 条** Claiming/Released；状态 `mode=SENSOR, claimed=1, desired_claim=1, inhibited=1, serial=5` | 与 `claim_accelerometer_needed()` 一致（sensor 恒需要 sensor） |
| 6 | inhibit=true 时 sensor -> suggest | 10:47:02.996 `Setting mode: 2` + `Claiming: 0`；10:47:03.001 `Released`（4.8 ms） | suggest 档进入即按 inhibit 释放 |
| 7 | orientation-lock（gsettings） | `orientation-lock true`：10:47:14.437 `Claiming: 0`，.440 `Released`（3 ms）；状态 `claimed=0 desired=0 orientation_locked=1`。`false`：10:47:16.392 `Claiming: 1`，.400 `Claimed`（8 ms）；.700 suggestion `right-up`（**Claimed 后 +300.4 ms**）；21.702 none（5.002 s） | lock 贯穿所有档释放；未 claim 期间不产生 suggestion（旧缓存不采纳） |
| 8 | blank / unblank | 电源键 blank：10:49:44.413 `Shell state changed: 6` → suggestion none → `Claiming: 0` → .425 `Released`（12 ms）；状态 `blanked=1 claimed=0 desired=0`。unblank：10:49:52.543 `Shell state changed: 4` → `Claiming: 1`；.562 `Claimed`（19 ms）；.862 suggestion `right-up`（**+300 ms**）；状态 `blanked=0 claimed=1`、suggestion `right-up` | blank 立即释放；unblank 重 claim 后再按新/当前读数建议 |
| 9 | 在飞 Claim 遇状态翻转（P0 竞态修复） | 样本 1：10:50:15.295 `Claiming: 1`；.327 `Claiming: 0`；.328 `Ignoring stale claim result`；.330 `Released accelerometer`；状态 `claimed=0 desired=0 serial=24 orientation_locked=1`。样本 2：10:50:30.174 `Claiming: 1` → .184 `Claimed`（10 ms）→ .207 `Claiming: 0` → .210 `Released`（正常时序，未形成在飞）。另 4 次极速 queue（gdb 同 tick 调 Claim+Release）出现 iio Claim 回复挂起至 25 s 超时：`Failed to claim accelerometer: 已到超时限制`（全轮 `failed_claim=3`）、迟到成功回调共 4 次全部 `Ignoring stale claim result`，状态仍 `claimed=0 desired=0` | serial/weakref/desired_claim 保护在真机 iio 3.9-1 上生效：stale 结果被丢弃、无 claim 泄漏；快速翻转暴露 iio 延迟回复可挂 25 s（见 §4） |
| 10 | 未锁屏视觉（防假绿） | 解锁后触发 suggestion：active/expired 两张 grim（3040×1904）sha 不同；像素差 bbox `(154,256)-(307,410)` = **154×154 px**（= 48 逻辑 px × scale 3.2），diff>16 像素 **2606**、maxdiff **208**；按钮出现在左上/可见角，过期后消失。文件：`device/out/phosh-2018-20261224/logs/suggest-{active,expired}2.png` | 按钮不仅 mapped，且真在输出上渲染；过期隐藏 |
| 11 | 锁屏下 P0 默认行为（待用户裁） | 电源键 blank→unblank 后屏幕为锁屏（截图 `Slide up to unlock`；`loginctl LockedHint=no` 不可靠）。锁屏期间 10:49:52.543 `Claiming: 1`→.862 suggestion `right-up`；10:53:28.658 `Claimed`→.959 suggestion `right-up` 仍发生；按钮 mapped/configured 48×48 但锁屏截图上 active/expired 无按钮像素差（bbox 仅顶栏 78×28、maxdiff=1，按钮被锁屏层遮挡） | 默认 `suggestion-inhibited=FALSE` 下锁屏**仍 claim 并走建议状态机/定时器**（锁屏不显示按钮）；若产品要锁屏省电/抑制，需 shell 策略层接输入，见 §4 |

其他读数：本轮真机探索累计 `Claiming 1`=20、`Claiming 0`=19、`Claimed`=13、`Released`=19、`Ignoring stale claim result`=4（含多次 gdb 竞态注入）；超过测试计划的 ≤10 往返上限，属探索性测试的已知代价，后续不要在 3.9-1 上重复此类快速批次。

## 3. iio-sensor-proxy / 设备健康（测试结束时）

- `iio-sensor-proxy` 进程 running（comm 截断为 `iio-sensor-prox`，PID 1159；`ps -eo comm | grep -c "^iio-sensor-prox"` = 1；注意用完整 `iio-sensor-proxy` 会假 0）；`systemctl is-active` = active，SubState=running。
- CPU：5 s 内 user+sys 2 ticks（USER_HZ=100 ⇒ **0.4% 单核**），无自旋；`assertion rarray/sensor_device` 命中 **0**；无 iio coredump；`AccelerometerOrientation="right-up"` 仍可读；包版本仍为 `iio-sensor-proxy 3.9-1` / `libssc2 0.4.4-2.1`。
- 全轮 `Failed to claim accelerometer`=3（均来自 gdb 同 tick Claim+Release 造成的 iio Claim 超时，`Ignoring stale release result`=0）；无崩溃、无 phosh 重启。

## 4. 结论与未做/待裁

1. **已验证**：intent `suggestion-inhibited` 驱动 claim/可见性（suggest 档释放+清建议+不改 mode；sensor 档忽略 inhibit）；按钮只跟随 `suggested-transform != NORMAL` 且真实渲染（154×154 像素差）；Claim/Release 异步竞态用 serial + desired_claim + weakref 保护（真机 stale claim 被忽略，无泄漏）；未 claim 前不消费旧缓存（Claimed 后 +300 ms 才 suggestion）；blank/orientation-lock 立即 Release；hold 300 ms / expire 5 s（实测 300.4–300.5 ms / 5.002–5.008 s）。
2. **未做（需人工物理动作）**：机身物理旋转触发的 `AccelerometerOrientation` 变化（normal/left-up/bottom-up 及翻转/抖动/多点）；本轮设备静置恒为 `right-up`，没有伪造传感器读数。按钮点击（tap）也未做，仅验证可见/隐藏与 mapped/configured。
3. **待用户裁**：默认 `suggestion-inhibited=FALSE` 时，锁屏（blank 后 unblank 的 lockscreen）会继续 claim 传感器并产生 suggestion 状态/定时器，但按钮被锁屏层挡住不可见（§2 #11 实测）。若要求锁屏省电/不产出建议，需要 shell 策略层接线到 `suggestion-inhibited`（核心已不硬编码锁屏）。
4. **iio 观察（未归因）**：同 tick 连续 Claim+Release 时 iio 3.9-1 的 Claim 回复会挂到 25 s D-Bus 超时，随后还可能迟到成功；P0 代码能正确处理（超时失败重置 desired、迟到结果判 stale 丢弃）。是否属于 #437/#441 家族**待确认**，不据此改代码/上游发言。
5. **外发状态**：fork branch 已含 `563876e6`（MR !2018 head 更新）；MR 描述仍是旧口径，新描述草稿在 `phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/mr-description.md`（未发送）；无新评论/无上游信件。

## 5. 清理与回滚（已执行）

- `gsettings orientation-lock` 已回 `false`；custom phosh 移除后 `dpkg-divert --package elden-phosh-override --divert /usr/libexec/phosh.dpkg-dist --rename --remove /usr/libexec/phosh` 把原版件还原（注：`phosh-install.sh --uninstall` 直接 `--rename --remove` 时因目标仍存在报错，需先 `rm /usr/libexec/phosh`；本轮手工走了该两步）。
- 回滚后只读核对：`/usr/libexec/phosh` sha256 `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`（原版）、无 `.dpkg-dist`、`dpkg-divert --list | grep phosh` 无、`apt-mark showhold` 无 phosh；`systemctl restart greetd` 后 stock phosh 进程在位、`/proc/<phosh pid>/environ` 无 `G_MESSAGES_DEBUG`、user manager env 已 unset；`systemctl --failed` 空。
- 设备 `/tmp` 临时件（测试脚本/二进制/截屏/日志摘录）已删；本地回滚备份在 `device/out/phosh-2018-20261224/`（未入库）。

## 6. 2026-12-24 第二次真机测试：物理旋转 + 按钮 tap（用户执行，P0 件）

- 状态：**P0 物理旋转建议与按钮 tap 已上机验证可用；偶发方向滞后/过渡不匹配已观察未归因（见 §6.3）**。
- 运行：`phosh/shell/phosh-2018/scripts/phosh-2018-physical-test.sh`，产物目录 `phosh/reports/artifacts/phosh-2018-physical-test-20261224T064926Z/`（`rotation-journal.txt` 1531 行 / 180 KB，`summary.txt`）。
- 环境：被测 P0 件 `ff4d7ea6…`（commit `563876e6`），设备 `TB322FC/elden` 内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；注入 `mode=SENSOR_SUGGEST, claimed=1, desired=1, blanked=0, orientation_locked=0, suggestion_inhibited=0`。
- 恢复：`restore=OK stock_sha=8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`；`dpkg-divert`/`apt-mark hold` 已撤（核验输出 `0`/`0`），`orientation_lock_restored=false`，无 `/tmp/elden-phosh-physical-test.active`。

### 6.1 读数（日志 grep 计数）

| 指标 | 读数 |
|---|---|
| `Rotation suggestion: right-up` | **7** |
| `Rotation suggestion: left-up` | **6** |
| `Rotation suggestion: bottom-up` | **2** |
| `Rotation suggestion: none` | 11 |
| `Rotation suggestion N accepted`（按钮 tap） | **9**（accepted transform：1×4、2×2、3×3；每次 accepted 后日志出现 `Primary monitor ... transform is 1/2/3` 对应落地） |
| `Failed to claim accelerometer` / `Ignoring stale` / `Claiming` / `Released`（监视窗口内） | **0 / 0 / 0 / 0**（初始 Claim 在 START_EPOCH 之前；窗口内无 release/stale/失败） |
| 时间线示例 | 14:50:37.186 `right-up` → 37.980 accepted(3)；41.152 `bottom-up` → 43.362 accepted(2)；48.364 `left-up` → 49.917 accepted(1)；14:51:19.096 `right-up` → 22.340 accepted(3)；44.336 `right-up` → 45.684 accepted(3) |

- 每次 accepted 后按钮隐藏，下一次方向变化重新映射/配置 `phosh rotate button`（48×48）；建议方向 left-up/right-up/bottom-up 均 ≥2 次且与按钮 tap 一致。
- **`normal` 不产生 Rotation suggestion 是设计行为**：`src/rotation-suggestion.c` 明确 `normal` 与 `undefined` 永不成为 suggestion（代码注释 “A suggestion is the orientation reported by the sensor (`left-up`, `right-up` or `bottom-up`); `normal` and `undefined` never become one.”），本报告不把 normal 计入建议判据。
- 首轮运行 `20261224T063443Z` 未出读数：用户切换过快速设置的旋屏锁定开关，`claim=0/released` 导致传感器释放、无新方向事件；脚本已修（不再 `tail -500` 丢早期日志、监视中警示 `orientation-lock` 变化、结束时恢复原锁设置、提示中明确“SENSOR_SUGGEST 不会自动转屏/保持锁定开关关闭”）。

### 6.2 仍待/说明

- 本轮部署的是 P0 件，不含 P1 `suggestion-inhibited`（`7da0e3d7`）；P1 真机核心路径随后已单独验证 PASS（见 `phosh/shell/phosh-2018/reports/phosh-2018-p1-device-test-20261224.md`）。
- 物理旋转脚本只打印 phosh debug；P0 在 `SENSOR_SUGGEST` 档只写 `Rotation suggestion:`，`Orientation changed:` 仅在 `SENSOR` 档的 `match_orientation()` 打印（所以本轮 `Orientation changed` 计数为 0 属正常）。

### 6.3 用户观察（原样记录，未归因）

- 用户反馈：**“偶尔意图判断没跟上实际的方向，但功能可用”**。
- 日志可见的过渡/滞后样本：14:51:14.130 `left-up` → 14:51:14.528 `bottom-up`（0.398 s 内切换）；部分建议在 5 s 到期后 `none`，以及 tap 后需等下一次方向变化才重新出现（one suggestion one confirm 设计，`rotate-button.c`）。是否属于 iio 方向抖动/`hold=300 ms`+`expire=5 s` 设计窗口或按钮消费后同方向不再通知，**未证实**，后续如需优化另立任务。
