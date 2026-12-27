# phosh !2018 夹具草案 — 人工批次 1（物理旋转 / 真实 tap / inhibit 边界）

> 性质：**host-only 草案**。本轮只读调研 + 新建本文件：**未接触设备**（无 ssh/adb/fastboot/device-ctl）、未改任何既有脚本/报告、未 git add/commit/push。
> 状态口径沿用仓内四词：**已具备 / 需补件 / 未上机 / 未证实 / 未解**；凡“未上机”的判据都不冒充已验证。
> 上游方案：`device/reports/fixture-test-platform-plan-20261226.md`（分层 L0–L4、等效输入判据、统一 runner 建议）。
> 对应人工批次：`device/reports/human-device-batches-20261226.md` 批次 1（`t-20261226-73a9f6`，slug `phosh-2018-physical`）。

## 0. 结论（数字先行）

- 批次 1 的 **6 个动作面**（四方向旋转注入 / 建议按钮出现与 300 ms hold + 5 s expire / 真实 tap 接受并换 transform / 锁屏与 overview 边界 / 横屏全屏与最大化边界 / `SENSOR` 档自动旋转）中，**5 个可软件等效机判（L1）**，**1 个（真实加速度计硬件通路 + 屏幕视觉角）保留未上机 / HIL**。
- **关键决策（3 条，本草案推荐）**：
  1. **旋转输入走 `net.hadess.SensorProxy` D-Bus 替身（方案 A）**，下称 *SensorProxy 替身*。理由不是“最像硬件”，而是**只有走这条路径才能暴露本次缺陷**：`phosh-2018-rework-device-20261226.md` §4 的 7/7 自动 PASS 是用 gdb 直接调 `phosh_rotation_suggestion_set_orientation()` 得到的，**绕过了** `on_accelerometer_orientation_changed()`（漏调 `update_rotation_suggestion()`，见 `phosh-2018-physical-rotate-20261226.md` §2）。夹具必须能对**缺陷件 `d59c020d…` 判红**，否则不是验收门。
  2. **触摸继续走 `uinput-touch`（`/dev/uinput` → libinput → phoc → GTK）**，把 `uinput-touch.c` 从“声明了 `ABS_MT_SLOT` 只用 slot 0”扩到真多点；点击坐标仍唯一来源于 `device-ctl` 的 `touch_native()`（PITFALLS #849）。
  3. **锁屏用 `uinput` 的 `KEY_POWER`（新增 `uinput-power`），不用 `loginctl lock-session`**（本机实测 `Access denied … interactive authentication`，属人工门；不得绕过）。
- **需设备窗口**：全部 L1 用例（部署被测件、重启 greetd、注入、读回）都需要；本草案只交付 P0/P1 的 host-only 部分可在无设备窗口先做（适配器骨架 + 离线自检）。
- **本轮新增联络点/未解 4 条**见 §7，其中 2 条是**需要裁决的产品口径**（锁屏策略 A/B/C；人工 runbook 的“竖屏全屏应 inhibited=1”与已提交代码相反），本草案只记录、不替产品侧决定。

## 1. 被测对象与既有事实（草案的事实底座）

| 项 | 值 / 出处 | 状态 |
|---|---|---|
| 被测件（当前 head） | `device/out/phosh-2018-rework-20261226/phosh-2018-rework-b92b97a5`，sha256 `d59c020d…c0845f`；**含 §2 已知缺口，不能用于判绿** | 已具备（只作判红/阴性基线） |
| 修后件 | 需在 `/tmp/phosh-2018-rework-20261226` 补 `update_rotation_suggestion(self)` 后重建（`NAME=phosh-2018-rework bash phosh/scripts/build-phosh-fork-tests.sh <树>`）；sha 由 env `BIN_SHA` 注入 | 需补件（另一任务） |
| stock 基线 | `/usr/libexec/phosh` sha `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e` | 已具备 |
| 设备基线 | Linux b 槽、内核 `7.4.0-rc6-debug-vk189-…g0c176e8fd5eb`、`Transform: 270`、`Scale: 3.199219`、逻辑 950×595、`orientation-lock` 测前 `true`、`apt-mark hold` 仅 `iio-sensor-proxy,libssc-bin,libssc2` | 已具备（每次现查，不用旧读数） |
| 旋转映射 | `orientation_to_transform()`：`normal→NORMAL(0)`、`left-up→90(1)`、`bottom-up→180(2)`、`right-up→270(3)`、`undefined`/未知→不映射 | 已具备（补丁 0002） |
| 建议状态机 | `PhoshRotationSuggestion` hold 300 ms / expire 5000 ms；`should_hint = suggestion_mode && !orientation_locked && !blanked` | 已具备（补丁 0002） |
| inhibit 口径 | `should_inhibit = activated && fullscreen && landscape && !locked && !overview`；**maximized 明确不算**（`rotate-button-geometry`… 见补丁 0004 的 docstring） | 已具备（补丁 0004） |
| 按钮 | `PhoshRotateButton`（GTK3 layer surface，`ZWLR_LAYER_SHELL_V1_LAYER_TOP`、`exclusive-zone 0`、`kbd-interactivity FALSE`），内含**纯 icon 的 `GtkButton`**（`object-rotate-right-symbolic`，无 label/无 accessible name）；`PHOSH_ROTATE_BUTTON_SIZE 48`、`EDGE_INSET = button_size` | 已具备（补丁 0003；a11y 可发现性**未证实**） |
| 已知缺口 | `on_accelerometer_orientation_changed()` 只调 `match_orientation()`，漏 `update_rotation_suggestion()` | 未解（待修，另一任务） |

## 2. 等效输入层选择

### 2.1 旋转：三方案对比 + 推荐

| 方案 | 做法（L 层） | 能证明 | 不能证明 | 设备侧代价 | 与本次缺陷的关系 |
|---|---|---|---|---|---|
| **A. `net.hadess.SensorProxy` D-Bus 替身**（推荐，P0） | 停 `iio-sensor-proxy` 服务（不是卸包），用设备侧 python3+Gio 起替身**抢占同一总线名** `/net/hadess/SensorProxy`，实现只读属性（`HasAccelerometer=true`、`AccelerometerOrientation`、`AccelerometerTilt`、`HasAmbientLight/Proximity=false`、`CompassHeading=-1.0`）+ 方法（`Claim*/Release*` 立即成功、不做 polkit）+ 按脚本发 `PropertiesChanged`；参数：方向序列、hold 时长、间隔、可注入抖动/滞后 | phosh 侧全链：GDBusProxy 属性通知 → `PhoshSensorProxyManager` → `on_accelerometer_orientation_changed` → `update_rotation_suggestion` → `PhoshRotationSuggestion`（300 ms/5 s）→ `suggested-transform` → `PhoshRotateButton` → `button_clicked` → `wlr-randr` transform；**L1** | daemon 侧语义（sender 引用计数、Claim 延迟回复到首读数、PropertiesChanged **只单播给 claim 者**、`orientation.c` 阈值离散化）、libssc/SSC 固件、内核 driver | 无需编译；停/起一个 systemd 服务 + `put` 一个 `.py`；恢复 = `systemctl start iio-sensor-proxy` + 读回 `HasAccelerometer` | **能判红**缺陷件（属性通知确实走到 `on_accelerometer_orientation_changed`）；这是唯一不依赖重建 phosh 又能复现缺陷的入口 |
| **B. libssc `measurement` 边界假源**（P1 保真度交叉验证） | 给 `iio-sensor-proxy` 加 `LD_PRELOAD` shim（`systemd-run --property=Environment=LD_PRELOAD=…` 或临时 drop-in），截 `ssc_sensor_*_open_sync/close_sync` 与 `measurement` 信号，喂合成样本（受 `ACCEL_MOUNT_MATRIX=-1,0,0;0,1,0;0,0,-1` 与 `orientation.c` 阈值 `35/35/5/20/70` 影响） | daemon 全链：引用计数、首读数延迟回复、单播 PropertiesChanged、`orientation.c` 离散化、phosh 全链；**L1** | SSC/QRTR/QMI、固件 sample-rate 与 `continuous` 流、libssc 同步等待真实路径 | 需重启 daemon 带 preload（drop-in 要能干净撤掉）+ 需 libssc 符号/结构体布局（`libssc2 0.4.4-2.1`，`/tmp/b34-fix/libssc044` 有源码） | 也能判红（经 daemon 属性通知）；但**放大**已知风险：3.9-1 有 #437/#441 竞态与 libssc 0.4.4 同步等待挂起（`iio-sensor-proxy-contract-20261224.md` §2.1/§2.2.4）——恢复动作一多就有卡住 daemon 的概率 |
| **C. 内核 IIO dummy**（不推荐） | 依赖 `CONFIG_IIO_SIMPLE_DUMMY`（本机设备内核**未证实**）+ udev 规则改 `IIO_SENSOR_PROXY_TYPE` 打 `iio-poll-accel`，并让 SSC accel 不被选中（需拆 `81-libssc-elden.rules` 的 `ssc-accel`） | daemon 的 iio-poll 驱动分支（700 ms 定时 + sysfs 读）+ 全链；**L1/L2 之间** | **本机真实通路**（本机 accel 走 SSC 而非 IIO）、内核 driver 本身 | 需模块存在 + 改 udev + 重启 daemon；且要同时屏蔽真实 SSC 设备，污染面最大 | 与本次 phosh 缺陷无关；对本机来说是“换了条驱动路径”，保真度不如 B，成本远高于 A |
| **D. gdb 白盒注入（现有 `inject-orient`）** | 直接调 `phosh_rotation_suggestion_set_orientation()` | phosh 状态机与 UI（白盒单测级） | **一切输入链路**（绕过了正是缺陷所在的回调） | 0 | **不能判红**——2026-12-26 的 7/7 PASS 就是它给的，是本次误判绿的直接原因。**保留为 L0/白盒快速回归，不纳入等效输入门** |

**推荐**：**A 为主判据（P0）；B 为 P1 保真度交叉验证（只在 A 全绿后跑一轮，用于证明“达emon 语义也过”）；C 不做；D 仅作白盒/排障，不进 acceptance**。

**方案 A 的实现要点（供 P0 写脚本时照做）**：
- 替身必须在 **system bus** 上抢 `net.hadess.SensorProxy`；抢名失败即退出（不能静默与真 daemon 并存）。真 daemon 先 `systemctl stop iio-sensor-proxy`，并等 `busctl --system status net.hadess.SensorProxy` 无 owner（超时 → 停手，不要 `kill -9` daemon 绕过）。
- 必须发 `org.freedesktop.DBus.Properties.PropertiesChanged`（GDBusProxy 靠它 notify）；建议**只发给声明过的 claim sender** 以贴近真语义（真 daemon 行为见 `iio-sensor-proxy-contract-20261224.md` §1.1：无 claim 不推新值），但把它做成可关的选项（`--unicast-to-claimers=false`）便于排障。
- `ClaimAccelerometer` 需**延迟到给出首个读数后**再回（真 daemon 语义）；否则 `on_accelerometer_claimed` 时序对不上。替身启动时先给一个初值（`normal`），再按脚本发变化。
- 参数化（env 或 `--script file`）：`orient=left-up,hold_ms=1200` 序列；`--jitter N`（同方向重复发 N 次以观察抖动/重复建议）；`--delay-ms`（模拟方向滞后）。
- **不要**在替身里做“自动 claim 应答成功但 claimed 状态不同步”的捷径：`claimed` 要由 phosh 自己的状态机转。
- 恢复必须读回：`systemctl is-active iio-sensor-proxy` = active、`busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer` = true、`ps -eo comm | grep -cx iio-sensor-pro`（comm 截断 15 字符，取值需先现查一次再写死）≥1。

### 2.2 触摸：uinput 多点扩展（不是新建通道）

- **现状（`phosh/scripts/tools/uinput-touch.c`）**：已声明 `ABS_MT_SLOT`（0..9）、`ABS_MT_TRACKING_ID`（-1..65535）、`BTN_TOUCH`/`BTN_TOOL_FINGER`、`INPUT_PROP_DIRECT`、`ABS_X/Y`；但 `touch_down/move/up` **只用 slot 0、tracking id 恒 1**，`swipe` 只是一串 move，无并发第二指。
- **本批需要的量**：单指 tap（点旋转按钮）+ 空白点（阴性）+ 可选“按住看 5 s expire 期间不误触发”。=> 现有 `tap` 够用；但任务要求把多点补上，作为批次 2（stevia 双指/长按/key-drag）的前置。
- **扩展设计（向后兼容，不改现有 CLI 语义）**：
  - 每个触点带 `slot` 与独立 `tracking_id`（`--slot N`，默认 0；`tracking_id` 自增不复用）；
  - 新增子命令 `uinput-touch multitouch <script>`：脚本行 `down SLOT X Y` / `move SLOT X Y` / `up SLOT` / `sleep MS`，`syn()` 后按需等待；退出时对仍按下的 slot 补 `up`；
  - 保留 `INPUT_PROP_DIRECT`，**不广告 EV_REL、不广告字母键**（避免被 phoc 判成硬件键盘压掉 OSK——同 `uinput-back.c` 的约束说明）；
  - 坐标单位仍是**面板原生像素**（`VS_W`/`VS_H` 显式传入），换算唯一实现留在 `device-ctl` 的 `touch_native()`。
- **坐标口径**：`device-ctl tap X Y` = **逻辑坐标**（本机横屏 1013×634 量级，实测基线逻辑 950×595）；换算按 `wlr-randr` 的 `mode/transform/scale` 现查现算；`Transform` 为 `FLIPPED_*` 时 `touch_native()` 明确报错（不猜）。
- **标定**：不靠人眼。一次 `wlr-randr` 现查 + 一次 `device-ctl tap` 后读 journal/状态（本轮按钮点击可自证）；phoc 的 `TouchPoints` D-Bus 若可用则作为独立标定，**未证实**是否在本机 phosh/phoc 版本暴露，P1 再评估（不阻塞 P0）。

### 2.3 锁屏：`uinput` `KEY_POWER`（明确不用 `loginctl`）

- **为什么不用 `loginctl lock-session`**：本机实测返回 `Access denied … interactive authentication`（人工门，`human-device-batches-20261226.md` §1 恢复基线里的明确记录）。不得依赖，也不得用 `systemctl`/dbus 直调绕过 polkit。此外 `device-ctl lock-state` 有已知假阴性（greeter/锁屏态下 `LockedHint=no`、`ScreenSaver.GetActive` 在 greeter 会话报权限错）。
- **做法**：新增 `uinput-power`（照 `uinput-back.c` 的形态：**只广告 `EV_KEY`+`EV_SYN`、只广告 `KEY_POWER`(116)**，不广告字母/enter/space、不设 `INPUT_PROP_DIRECT`、不广告 EV_REL；`UI_DEV_CREATE` 后 400 ms settle，发一次 press+release，然后 `UI_DEV_DESTROY`）。
- **判据不依赖 `LockedHint`**：断言面用两条更硬的读数——
  1. **journal**：phosh 的 shell state 变化（现有报告已用到 `Removing PHOSH_STATE_LOCKED` / `Shell state changed: 0`，锁屏方向对应 `Adding PHOSH_STATE_LOCKED` 一类行 —— 精确字符串**需在设备上先抓一次**再写死，见 §7 未解 4）；
  2. **gdb state**：`phosh_shell_get_state()` 的数值与 `p PHOSH_STATE_LOCKED` / `p PHOSH_STATE_BLANKED` / `p PHOSH_STATE_OVERVIEW` 的枚举值**运行时读取**，不硬编码位值。
- **风险与兜底**：logind 通过 udev/evdev 拾取 `KEY_POWER`（uinput 设备会被 `input_id` 打标），但同一次 `press+release` 与 phosh 的 `blank`/锁屏响应存在 0.4–1 s 级延迟；若 `uinput-power` 在本机不触发 `HandlePowerKey`（**未证实**），兜底顺序为：① 加 `--hold-ms` 延长按下时长；② 换 `uhid` 键盘只发 `KEY_POWER`（`phosh/scripts/tools/uhid-kbd.c` 已有骨架）；③ 仍不行则本项记 **未解（需人工按键）**，**不得**改用 `loginctl`/`systemd-inhibit` 冒充。

### 2.4 其余边界输入

| 边界 | 输入手段 | 备注 |
|---|---|---|
| overview | `device-ctl key 125`（`ydotool key 125:1 125:0`，= `KEY_LEFTMETA`）；备选 `uinput-super`（同 `uinput-power` 形态只广告 `KEY_LEFTMETA`） | ydotool 造的是键盘设备，**可能被 phoc 视为硬件键盘压掉 OSK**；本批不测 OSK，可接受，但需在证据里记一行 |
| 横屏全屏 app | 现有 GTK4 夹具 `io.elden.P1FullscreenTest`（`win.fullscreen()`），脚本内嵌 heredoc 复用 | 已有可用件 |
| 竖屏全屏 app | 同上 + `wlr-randr --output DSI-1 --transform 0` | 期望值有冲突，见 §7 未解 2 |
| maximized app | 新增 GTK4 变体 `win.maximize()`（同 app_id 不同 mode 或 `--maximize` argv） | 代码口径：**不抑制** |
| `SENSOR` 档 | `phosh-2018-state-ctl.sh set-mode 1`（gdb） | 真机入口是 quick-settings 长按循环；gdb 置档是既有测试约定，属 harness 捷径，证据里注明 |

## 3. 观察面与断言原语

| # | 观察面 | 读法 | 关键字段/字符串 | 现状 |
|---|---|---|---|---|
| O1 | phosh journal | `journalctl -b --since '@<START_EPOCH>' -o short-precise \| grep -E 'phosh\[[0-9]+\]'` | `Orientation changed: %s`、`Rotation suggestion: %s`（`none` 表示清空）、`Rotation suggestion %d accepted`、`Rotation suggestion inhibited: %d (landscape: %d)`、`Claiming accelerometer: 0|1`、`Claimed accelerometer`、`Released accelerometer`、`Setting mode: %d`、`Rotation manager mode: %d, has-builtin: %d`；禁用项：`Failed to claim accelerometer`、`Ignoring stale claim result`、`CRITICAL`/`assertion` | 已具备（需 `G_MESSAGES_DEBUG=all`，既有 `.phoshdebug` 方式） |
| O1a | **术语纠正** | `SUGG orient=` 与 `BUTTON transform=` **不是 journal 行**，是 `phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh` 内嵌 gdb harness（`/tmp/phosh2018-rew-ctl.sh`）的 `printf` 标签 | 建议：抽出的 `phosh-2018-state-ctl.sh` **保留同名标签**，这样历史报告与新证据可逐字对账；同时在草案/报告里显式写成“gdb state 标签” | 需补件（抽出宿主脚本） |
| O2 | 显示 transform | `wlr-randr --output DSI-1`（以 uid 1001 经会话总线/`XDG_RUNTIME_DIR`） | `Transform: 0|90|180|270`、`Scale: 3.199219` | 已具备 |
| O3 | rotate button 可见性/几何 | gdb `$rb->suggested_transform`（0=隐藏）、`gtk_widget_get_visible()`；**像素面**：`grim` 截图 + 宿主 python3+PIL 裁区域（同 `device-ctl assert-color` 的坐标口径 = PNG 像素，不是逻辑坐标） | 期望 bbox 来自 `phosh_rotate_button_anchor_for()` 的纯函数结果（`SIZE=48`、`EDGE_INSET=48`），**不硬编码“左上角”**（见 §7 未解 3） | 部分已具备（`device-ctl grab`/`assert-color`）；按钮专用断言需补件 |
| O4 | AT-SPI 找按钮 | `phosh/ux/scripts/atspi-probe.sh --app phosh --actions-only`（或 `--list`）；点按用 `--path … --apply`（精确 path，`atspi-probe.sh` 头注释支持的用法） | 按钮是**纯 icon 的 `GtkButton`**（无 label/无 accessible name）⇒ `--grep NAME` 大概率**匹配不到**；预期可行路线 = 在 `--app phosh` 的 push button 节点里按 `extents` 落进期望 bbox 的那个来定位 | **未证实**（layer surface 是否进 phosh 的 a11y 树、是否暴露 actions）。P0 阶段加一次只读探针用例决定走 AT-SPI 还是纯几何；**不可假定** |
| O5 | inhibit / claim / mode 状态 | gdb state（`mode/claimed/desired/lock/inhibited/blanked/shell`）+ journal 行 | 与 O1 交叉验证：`inhibited` 翻转必须有 journal 孪生行（只在值变化时 g_debug） | 已具备 |
| O6 | 一帧抖动 | P0：hibits 翻转窗口内 50 ms 轮询 gdb state（或 `journal` 计数）+ 翻转前后各 3 帧 `grim` 做像素 diff；P1：接批次 3 的高帧率采集器（`ext-image-copy-capture` 类，尚未部署） | P0 判据只能是“**无**短暂 `inhibited=1` 翻转 / 无 button 闪现（`suggested_transform` 不短暂非 0）”；**像素级“单帧”不可判**（`grim` 单帧 ~0.5 s） | 部分已具备（`ux-capture.sh` 帧序列可复用）；真一帧采样 **需补件**（批次 3 的采集器） |
| O7 | 进程/稳定性 | `ps -eo comm \| grep -cx phosh`（恒 1）、journal `CRITICAL`/`assertion` 计数=0、coredump 检查 | 禁止 `pgrep -x`/`pkill -x` | 已具备 |
| O8 | 恢复基线读回 | 见 §6 恢复读回清单 | — | 已具备（但 `orientation-lock` 写回入口需改，见 §5 坑） |

### 3.1 断言原语（建议命名，给 runner 用）

`assert_journal(RE, since)`、`assert_state(field=value…)`、`assert_transform(deg)`、`assert_button(hidden|visible_within_bbox)`、`assert_inhibit(0|1)`、`assert_claim(0|1)`、`assert_log_clean()`、`assert_pids(1)`、`assert_restore()`。
每条断言落一行 `KEY=VALUE` 到 `summary.txt`，与既有脚本的 `baseline=PASS` / `suggestion_accept=PASS` 风格一致（便于人读与机器 grep）。

## 4. 用例表（阳性判据 / 阴性对照 / 恢复）

约定：所有用例都在**同一轮设备窗口内**串行（`device-lock.sh -w 7200`）；每轮 `setup → baseline → action → settle → assert → negative → restore`；证据目录 `phosh/reports/artifacts/phosh-2018-fixture-<UTC>/`；**不使用旧报告读数**。

| id | 动作（层） | 阳性判据 | 阴性对照 | 恢复/读回 | 证据文件 |
|---|---|---|---|---|---|
| F0 前置/基线 | 只读（L0）：`device-lock --status`、`device-ctl who`、stock 只读基线（sha/pids/greetd/divert/hold/orientation-lock/wlr-randr/`apt-mark showhold`） | 全部等于**开工现查**的期望：sha=stock、pids=1、greetd active、divert=0、hold 仅 `iio-sensor-proxy,libssc-bin,libssc2`、记下 `orientation-lock` 原值、`Transform: 270` | 若设备不在线/非 Linux/现态 sha 非 stock 也非**被测件** ⇒ 拒绝继续（rc≠0） | — | `pre-state.txt`、`who.txt` |
| F1 部署+置档 | `phosh-install.sh --install` + `.phoshdebug` + `systemctl restart greetd`→等旧 phosh 退出、新 pid 唯一稳定（~15 s）；`wtype -k space` 解锁；会话总线 `gsettings orientation-lock false`；`state-ctl set-mode 2`；`wlr-randr --transform 270`（L1/L0） | 新 pid 唯一、`/proc/<pid>/exe` sha=`$BIN_SHA`、`debug_env=OK`、journal `Setting mode: 2`、基线 state `mode=2 claimed=1 inhibited=0 blanked=0 shell=0 SUGG=(null) BUTTON=0` | 若 `claimed=0` 或 `mode` 不是 2 ⇒ 先查 sensor 替身是否在服务（未起就停手，不继续走注入） | F1 自身即部署步骤；异常由 F8 兜底 | `f1-setup.log` |
| F2 四方向注入 | SensorProxy 替身依次发 `AccelerometerOrientation`：`left-up`、`bottom-up`、`right-up`、`normal`、`undefined`（每个方向 ≥2 次，含一次 `--delay-ms` 慢发）（L1） | `left-up/bottom-up/right-up` 各在 **≤300 ms**（注：判据取 `hold=300 ms` 后的稳定态，见 F3）产出 journal `Rotation suggestion: <orient>` + gdb `SUGG orient=<orient>` + `BUTTON transform=1|2|3`；`normal`/`undefined` **不产生**建议（`SUGG=(null)`、`BUTTON=0`） | ① **不旋转**（不发 `PropertiesChanged`）⇒ 全程无建议行；② **错误方向**（`normal`/`undefined`）⇒ 无建议；③ `orientation-lock=true` ⇒ `should_hint` 为假：`SUGG=(null)`、`claimed=0`（journal `Claiming accelerometer: 0`/`Released`）；④ **空白点**（详见 F4） | 每个方向后 `reset`（`state-ctl reset-sugg`）并等 6 s 回 `(null)/0` | `f2-inject.log`、`f2-journal.txt` |
| F3 300 ms / 5 s 时序 | 同 F2 单次 `left-up`，记录替身发 `PropertiesChanged` 的**设备侧单调时间戳**与 journal `Rotation suggestion:` 行的时间戳（`short-precise` 微秒级）之差（L1） | 出现延迟 ≤300 ms（口径 = hold 超时 + 调度；实测值落盘，**不与 300 ms 硬比到毫秒**，超过 500 ms 记 WARN 并落盘实测值）；5 s（`<=6 s`）后 `SUGG=(null)`、`BUTTON=0`、journal 再现 `Rotation suggestion: none` | 阴性：不注入时 6 s 窗口内**无** suggestion 行（排除“自己冒出来”） | 同上 | `f3-timing.tsv` |
| F4 真实 tap 接受 | 在 `BUTTON transform=N`（N=1/2/3 各一次）可见时，用 `device-ctl tap <逻辑X> <逻辑Y>`（uinput → libinput → phoc → GTK）；坐标来源见下（L1） | journal `Rotation suggestion <N> accepted` + `Rotating DSI-1 to <N>` + `wlr-randr` 读回对应 `Transform: 90|180|270` + `BUTTON transform=0`（接受后隐藏，一建议一确认） | ① **空白点**（`BUTTON transform=0` 时点同一坐标）⇒ **无** `accepted`、transform 不变；② **错误方向**（在 `left-up` 建议下点 `right-up` 的期望位置）⇒ 无 `accepted`；③ 无建议时点击任意空白 ⇒ 无 `accepted` | 每次接受后 `wlr-randr --transform 270` 复位 + `reset-sugg`；三轮结束基线 `Transform 270` | `f4-tap.log`、`f4-screenshots/0{1..n}.png` |
| F5a 横屏全屏 inhibit | `wlr-randr --transform 270` + `io.elden.P1FullscreenTest` 前台（已有夹具）（L1） | journal `Rotation suggestion inhibited: 1 (landscape: 1)` + `Claiming accelerometer: 0`/`Released accelerometer`；state `inhibited=1 claimed=0 desired=0`；`SUGG=(null)`、`BUTTON=0`；关闭 app ⇒ `inhibited: 0` + `claimed=1` + 建议可再次出现 | **竖屏全屏**（`--transform 0` + 全屏 app）⇒ 代码是 `landscape=FALSE`，期望 `inhibited=0`（见 §7 未解 2：与 runbook 文本相反，先只记录不判 PASS/FAIL） | 关闭 app、`stop_app`、`transform 270`、等 `Claimed accelerometer` | `f5a-inhibit.log` |
| F5b maximized | 新增 GTK4 maximize 变体前台（L1） | 代码口径：**不抑制** ⇒ `inhibited=0`、`claimed=1`，注入后建议仍出现 | 对照 F5a（全屏=1、最大化=0）二者**必须不同**，否则说明 inhibit 判据没接在 `fullscreen` 上（夹具自检） | 关闭 app、`transform 270` | `f5b-maximized.log` |
| F5c overview | `device-ctl key 125`（`KEY_LEFTMETA`）进 overview（L1） | 进 overview 后：若期间有全屏 app，`should_inhibit` 的 `!overview` 项使 `inhibited=0`；直接旋转时按 `should_inhibit`/`should_hint` 当前实现记录 `inhibited`/`claimed`/`SUGG` 实际值（**overview 不抑制建议**是代码现状，runbook 的“不应出现按钮”属期望冲突，见 §7 未解 2） | 退出 overview（再 key 125）后 state 回到基线 `shell=0`，`inhibited/claimed` 复原 | 退出 overview + 读回 `shell=0` | `f5c-overview.log` |
| F5d 锁屏（blank 与亮屏两档） | `uinput-power` 一次 press+release（L1） | **硬口径（可判）**：屏灭 ⇒ `PHOSH_STATE_BLANKED` 置位 ⇒ `claimed=0`、`desired=0`、`SUGG=(null)`、`BUTTON=0`、journal `Claiming accelerometer: 0`/`Released accelerometer`；亮回后 `claimed=1`；**此时注入 `left-up` 观察 lockscreen-on 是否出现建议**——按当前默认策略 A（`should_inhibit` 排除 locked、`should_hint` 不看 locked）**记录实际值，不判 PASS/FAIL**（见 §7 未解 1） | 阴性：未熄屏时同一次注入**应**出现建议（证明“无建议”不是链路断了） | 再按一次 `uinput-power` 亮屏 + 解锁（`device-ctl unlock`）+ 读回 `shell=0`、`claimed=1`、`Transform 270` | `f5d-lockscreen.log` |
| F5e `SENSOR` 档 | `state-ctl set-mode 1` → 注入 `left-up`（L1） | `SENSOR` 档走 `match_orientation`：屏幕**自动**旋转到 `Transform: 90`，`SUGG=(null)`、`BUTTON=0`（不是建议而是直接应用）；journal 无 `Rotation suggestion <N> accepted` | 切回 `set-mode 2` 后注入同一方向 ⇒ 只出建议、transform **不变**（判据互斥，可作两档语义对照） | `set-mode 2` + `transform 270` + `reset-sugg` | `f5e-sensor-mode.log` |
| F6 一帧抖动 | app 前台↔退出切换窗口内 50 ms 轮询 state + 翻转前后各 3 帧 `grim`（L1 + 像素面） | `inhibited` 位在窗口内**不出现** `1→0→1` 或 `0→1→0` 的中间翻转（计数 ≤1 次跳变）；`suggested_transform` 不出现 <1 个轮询周期的瞬时非 0；前后帧 diff 无“按钮残留”区域 | 阴性：静止（不切换 app）时同样轮询窗口 ⇒ 0 次跳变（证明判据不是噪声） | 关 app + 基线读回 | `f6-jitter.json`、`f6-frames/` |
| F7 进程/日志纪律 | 全程（L0） | `ps -eo comm \| grep -cx phosh` 恒 1；journal `CRITICAL`=0、`assertion`=0、`Failed to claim accelerometer`=0、`Ignoring stale claim result`=0；无 coredump | — | — | `f7-log-clean.txt` |
| F8 恢复读回 | 撤件 + 恢复（L0） | **8 项**：① `/usr/libexec/phosh` sha=`$STOCK_SHA`；② `phosh` pids=1；③ `greetd` active；④ `dpkg-divert --list \| grep -c elden-phosh-override`=0；⑤ `apt-mark showhold \| grep -cx phosh`=0（且仍含既有 3 个 hold）；⑥ `orientation-lock` = 开工原值（**会话总线写回**，见 §5 坑）；⑦ `wlr-randr` `Transform: 270`、`Scale: 3.219…`；⑧ 无残留 `/tmp` 件、`G_MESSAGES_DEBUG` 不在 phosh environ、`/home/xuqianhui1001/.phoshdebug` 已删；**加第 9 项（本批新增）**：`iio-sensor-proxy` active + `HasAccelerometer=true`（替身已撤） | 任一项不符 ⇒ `RESULT=FAIL` 且不掩盖（落 `restore-verification.log`） | — | `restore-verification.log` |

**按钮坐标怎么来（F4 的前置）**：不硬编码。P0 取两条来源之一并落盘：
- (a) `phosh_rotate_button_anchor_for(transform, monitor->width, monitor->height, 48)` 的**纯函数结果**经 gdb 调出（或直接 `p` 出的 `anchor`），再按 `wlr-randr` 的 transform/scale 换成逻辑坐标喂 `device-ctl tap`；
- (b) 截图里按期望区域做像素 diff 找按钮中心（`grim` 整帧 + 宿主 PIL；坐标空间 = PNG 像素，与逻辑坐标差 scale 与 transform 层，换算唯一走 `touch_native()` 的口径）。
- 若 (a)(b) 不一致 ⇒ 记 **未解（按钮实际落点与几何期望不符）**，不猜。

## 5. 夹具适配器需补的件与脚本落点

遵循主题分仓（不新建顶层目录，不写死家目录/序列号/单机路径；路径一律 `$(dirname "$0")`/仓根派生，可被 env 覆盖）：

| # | 件 | 现状 | 落点（新/改） | 关键 env | 备注 |
|---|---|---|---|---|---|
| A1 | SensorProxy D-Bus 替身（设备侧 python3+Gio） | 无 | **新** `sensors-userspace/scripts/sensorproxy-mock.py`（`--script`/`--jitter`/`--delay-ms`/`--unicast-to-claimers`/`--selftest`） | `SENSOR_MOCK_*` | `sensors-userspace/README.md` 已把 `scripts/` 列为预留落点 |
| A2 | 替身宿主包装（停/起真 daemon、put、跑、恢复读回） | 无 | **新** `sensors-userspace/scripts/sensorproxy-mock.sh`（`up`/`emit <orient>`/`down`/`status`）；内部走 `device-ctl` + `device-lock` | `TAB`、`LOCK_WAIT`、`DEV_UID=1001` | 必须idempotent：`down` 无条件 `systemctl start iio-sensor-proxy` 并读回 |
| A3 | `uinput-power`（只广告 `KEY_POWER`） | 无（有可照抄的 `uinput-back.c`） | **新** `phosh/scripts/tools/uinput-power.c` + `phosh/scripts/tools/uinput-power-build.sh`（默认 aarch64 `-static`，`--host` 编本机）；设备侧入口 `device-ctl power-key`（或 `--install-uinput-power`） | `CC`、`HOSTCC` | 只广告 `EV_KEY`+`EV_SYN`+`KEY_POWER`；不广告字母、不 `INPUT_PROP_DIRECT` |
| A4 | `uinput-touch` 多点扩展 | 单指/slot 0 | **改** `phosh/scripts/tools/uinput-touch.c`（`--slot`、新增 `multitouch <script>`，保留全部既有子命令）；构建/部署入口不变（`uinput-touch-build.sh` + `device-ctl --install-uinput`） | `VS_W`/`VS_H` | 向后兼容；本批只用单指，扩点服务批次 2 |
| A5 | gdb state harness（从 heredoc 抽出） | 内嵌在 `phosh-2018-rework-device-test.sh` | **新** `phosh/shell/phosh-2018/scripts/phosh-2018-state-ctl.sh`（保留 `STATE/SUGG/BUTTON` 标签；新增 `state-raw`、`enum-vals`（`p PHOSH_STATE_LOCKED` 等）、`button-anchor <transform>`）；旧脚本改为复用或暂时保留（本草案不改旧脚本） | `PHOSH_PID`（可选） | 抽出后才可被多条用例共享 |
| A6 | 批次 1 runner | 现有两脚本是“一次性整轮” | **新** `phosh/shell/phosh-2018/scripts/phosh-2018-fixture.sh`（`--case F0..F8`、`--bin`/`BIN_SHA` 必给、`--out`、`--no-deploy`、默认跑全套；内部 `trap cleanup EXIT`；证据 `phosh/reports/artifacts/phosh-2018-fixture-<UTC>/`） | `BIN`、`BIN_SHA`、`STOCK_SHA`、`OUT_ROOT`、`LOCK_WAIT`、`ATSPI_PROBE`、`DEV_UID`、`DURATION` | 不硬编码被测件 sha：无 `BIN_SHA` 直接退 2（防拿旧件冒充） |
| A7 | 按钮断言（截图/AT-SPI） | 部分有（`device-ctl grab`/`assert-color`、`atspi-probe.sh`） | **新** 小件：在 A6 内联，或 `phosh/shell/phosh-2018/scripts/phosh-2018-button-probe.sh`（先跑 AT-SPI `--actions-only`，失败则回落到期望 bbox + 像素 diff，并把走哪条路写进 summary） | `ATSPI_PROBE` | 结论需标注“AT-SPI 可用 / 回落几何” |
| A8 | 坑：`orientation-lock` 写回 | 既有脚本 cleanup 用 `runuser … dbus-run-session -- gsettings set`（另起总线，写不到在线会话 dconf —— 已在 rework 报告 §4 实测） | A6 统一改为**在线会话总线**：`setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings set … orientation-lock <原值>` 并读回 | `DEV_UID` | 旧脚本同一坑，**本草案不改既有脚本**，仅在 A6 里修正并记一行 |
| A9 | 缺口：`device-ctl` 的 a11y 路径 | `device-ctl` 里 `ATSPI_PROBE=${ATSPI_PROBE:-$ROOT/phosh/scripts/atspi-probe.sh}`，该文件已随分仓迁到 `phosh/ux/scripts/atspi-probe.sh`（**路径失效**） | 本草案不改 `device-ctl`；A6 显式 `export ATSPI_PROBE=$ROOT/phosh/ux/scripts/atspi-probe.sh`；修 `device-ctl` 默认值另开任务（记 §7 未解 4） | `ATSPI_PROBE` | `a11y-click.py` 同源失效（`phosh/scripts/a11y-click.py` → `phosh/ux/scripts/a11y-click.py`） |
| A10 | 证据目录 | 已有 `phosh/reports/artifacts/…` 约定 | `phosh/reports/artifacts/phosh-2018-fixture-<UTC>/`（设备轮）；host-only 自检 `phosh/reports/artifacts/phosh-2018-fixture-host-<UTC>/` | `OUT_ROOT` | 每次重新采集，不用旧读数 |

**复用（不重写）**：`device/scripts/device-ctl`（`who/ssh/put/grab/tap/key/unlock/lock-state/assert-color`）、`device/scripts/device-lock.sh`、`phosh/scripts/phosh-install.sh`、`phosh/ux/scripts/atspi-probe.sh`、`phosh/ux/scripts/ux-capture.sh`（帧序列）、`device/scripts/qemu-full-chain-smoke.sh`（本批不涉及引导链，不跑）。

## 6. 可软件等效 vs 真硬件 / HIL / L4（边界，不许混淆）

| 面 | 本草案能证明（层） | 明确**不能**证明 | 需要的非软件路径 |
|---|---|---|---|
| 四方向旋转建议链路 | phosh 侧：属性通知 → 回调 → 建议状态机 → 建议按钮 → `set_transform`（**L1**，替身/假源） | SSC → QRTR/QMI → libssc → `iio-sensor-proxy` → 内核 driver 的真实通路；固件 `continuous` 流真实方向与时序 | **HIL/未上机**：手转机身（真加速度计）或机械旋屏台（L3） |
| 建议按钮点击 | uinput → libinput → phoc → GTK → `button_clicked`（**L1**） | 真实触摸控制器/压力/接触面积/拇指舒适度/落点手感；屏幕玻璃层叠与遮挡的物理观感 | **L4 人工**：手感/观感；HIL 触摸机械不存在，不承诺 |
| 300 ms / 5 s 时序 | 从替身事件时间戳到 journal 的相对延迟（**L1**，含真实调度） | 固件/驱动引入的额外延迟（#441 类同步等待、首读数等待） | 真传感器路径实测（P1 方案 B 可逼近，但仍非固件） |
| inhibit 边界（全屏/竖屏/最大化/overview/锁屏） | 5 个壳状态 × 显示方向组合下的 `inhibited/claimed/SUGG/BUTTON` 读数（**L1**，gdb + journal 双面） | 亮屏锁屏策略是否符合上游意图（策略 A/B/C **未裁决**）；真电源键硬件通路（本草案用 uinput `KEY_POWER`） | 产品裁决（§7 未解 1/2）；真机电源键由人工批次保留 |
| 一帧抖动 | 50 ms 轮询下无“短命翻转”（**L1**，粒度受限于轮询） | 真正的单帧（~16.7 ms）级闪现 | **需补件**：高帧率采集器（批次 3 的件）；或保留人眼/录屏 L4 抽检 |
| 视觉角/按钮坐标 | 期望 bbox 与截图 diff（像素面） | “用户第一眼看到的是左上还是左下” | **L4 人工抽检**（runbook 的“左上”与实现“可见空间左下”口径冲突，§7 未解 3） |

→ **保留的人工项（L4）**：① 手转机身的真实加速度计通路（未上机/HIL）；② 手感/观感/按钮视觉位置的主观确认；③ 真电源键硬件按下（若 `uinput-power` 不触发，F5d 转人工按键）。

## 7. 未解 / 需裁决 / 发现的既有不一致（不替产品侧决定）

1. **【需裁决·产品】锁屏策略 A/B/C 未定**：`phosh-2018-rework-20261226.md` §4「未解（设计）」记 note 2975580 无维护者回复；本分支默认**策略 A**（`should_inhibit` 显式排除 `locked`，`should_hint` 不看 `locked`）。而人工 runbook 批次 1 把「锁屏 → 旋转 → **不应**出现建议按钮」当通过判据 —— 二者相反。本草案的处置：F5d 只对**屏灭（blanked）⇒ `claimed=0`/无建议**这一硬口径判 PASS/FAIL；「锁屏亮屏」只**记录实测**，等 A/B/C 裁决后再升级为判据。**不自行定策略**。
2. **【需裁决/一致性】“竖屏全屏应 `inhibited=1`”与已提交代码相反**：runbook §1 写「`--transform 0` + 全屏 app → 旋转 → 应 `inhibited=1`、无按钮」；补丁 0004 的 `should_inhibit` 要求 `landscape`，`is_landscape(1904,3040,tilted=FALSE)=FALSE`（其单测 `assert_false(is_landscape(720,1440,FALSE))` 同义）⇒ 竖屏全屏期望 `inhibited=0`。同理「overview → 不应出现建议按钮」也不在实现里（overview 只把 inhibit 排除掉，并未抑制建议）。本草案把这两条都当**阴性对照/记录项**，不写 PASS/FAIL；是否要改代码去满足 runbook 口径，需产品裁决（另一任务）。
3. **【未证实·疑似缺陷】按钮几何疑似把 px 喂给逻辑单位的 layer margin**：`phosh_rotate_button_update_placement()` 用 `monitor->width/height`（`src/monitor/monitor.c` 里是 wl_output mode 尺寸，即**像素**：本机 1904×3040）算 `anchor.x/y`，再原样传给 `phosh_layer_surface_set_margins()`（`src/layersurface.c` 直接进 `zwlr_layer_surface_v1_set_margin`，**不除 scale**，是合成器逻辑单位）。本机 `Scale: 3.199219`（逻辑 950×595）⇒ transform 270 分支因 `x=y=48` 巧合落对，但 **90/180 分支会给出 `x=1808`/`y=2944` 这类远超逻辑屏幕的值**，按钮可能贴边或落出可见区；现有单测 `test-rotate-button-geometry` 只测纯函数（喂像素级数字），**不覆盖 GTK/scale 层**。→ F4 必须对 1/2/3 三个建议方向都判一次“截图里能找到按钮 + 点得到”，不能只测 `left-up`（历史测试只接受了 `left-up`）。是否真有问题**需上机确认**（也可能 gtk-layer-shell 层自行换算）。
4. **【缺口·路径失效】** `device/scripts/device-ctl` 的 `ATSPI_PROBE`/`A11Y_CLICK` 默认路径仍指向 `phosh/scripts/atspi-probe.sh`、`phosh/scripts/a11y-click.py`；分仓后实际在 `phosh/ux/scripts/`。⇒ `device-ctl a11y-*` 现默认会找不到件。本草案只记录 + 用 env 顶住，不改 `device-ctl`。
5. **【未证实】`uinput-power` 能否触发 phosh 锁屏/熄屏**：logind 是否拾取 uinput 的 `KEY_POWER` 设备、phosh 走 `PHOSH_STATE_LOCKED` 还是 `BLANKED`、journal 精确字符串（现在只确知 `Removing PHOSH_STATE_LOCKED` / `Shell state changed: 0` 这两种行），都需设备上先只读抓一轮再写死。兜底见 §2.3，**不回落 `loginctl`**。
6. **【未证实】AT-SPI 能否看到 rotate button**：按钮是纯 icon `GtkButton`（无 accessible name），且是 layer surface。A7 需要一次只读探针定路。
7. **【未证实】方案 A 停 `iio-sensor-proxy` 的副作用**：`gsd-power` 等其它客户端会 `ClaimLight/ClaimProximity`（替身需应答成 no-op）；停服务窗口内 phosh 的 `claimed` 会先 Release 再随替身 Claim 重建 —— 应在 F1 之前做，别在 F2 中途停。
8. **【已知坑，沿用】** `orientation-lock` 必须用**在线会话总线**写回（A8）；`ps -eo comm` comm 截断 15 字符（`iio-sensor-pro`、`phosh-osk-stevi`）；`grim` 单帧 ~0.5 s、坐标空间是 PNG 像素非逻辑坐标；不得 `pgrep -x`/`pkill -x`。

## 8. 任务拆分（P0 / P1 / P2）

标注：**H** = 可 host-only 先做（无设备窗口）；**D** = 需设备窗口（`device-lock` + `device-ctl who` 在线 Linux）。

### P0（最小可判，先 host-only 后一轮设备窗口）

| # | 任务 | 窗口 | 验收命令 | 证据路径 |
|---|---|---|---|---|
| P0-1 | `sensors-userspace/scripts/sensorproxy-mock.py` + `--selftest`（私有 bus 上自证：抢名、属性、Methods、`PropertiesChanged` 单播/广播两模式） | **H** | `dbus-run-session -- python3 sensors-userspace/scripts/sensorproxy-mock.py --selftest`（rc=0，打印 `SELFTEST=PASS`） | `phosh/reports/artifacts/phosh-2018-fixture-host-<UTC>/p0-1-selftest.log` |
| P0-2 | `sensors-userspace/scripts/sensorproxy-mock.sh`（up/emit/down/status；`sh -n` 干净） | **H**（语法/自检）+ **D**（真跑） | `sh -n sensors-userspace/scripts/sensorproxy-mock.sh`；`device/scripts/device-lock.sh -w 1200 sh sensors-userspace/scripts/sensorproxy-mock.sh up && … emit left-up && … status && … down` | 同上 `p0-2-mock.log` |
| P0-3 | `phosh/scripts/tools/uinput-power.c` + build 脚本 + `device-ctl power-key` | **H**（交叉编）+ **D**（触发验证） | `sh phosh/scripts/tools/uinput-power-build.sh`（产 `phosh/out/tools/uinput-power`，`file` = aarch64 static）；`sh phosh/scripts/tools/uinput-power-build.sh --host && phosh/out/tools/uinput-power-host --list`（打印只广告 `KEY_POWER`） | `p0-3-*.log` |
| P0-4 | `phosh-2018-state-ctl.sh`（抽出 gdb harness；`state/state-raw/enum-vals/set-mode/set-lock/inject-orient/reset-sugg/click-button/button-anchor`） | **H**（`sh -n`）+ **D**（真跑） | `sh -n phosh/shell/phosh-2018/scripts/phosh-2018-state-ctl.sh`；设备上 `sh /tmp/phosh-2018-state-ctl.sh enum-vals` 能打出 `PHOSH_STATE_LOCKED/OVERVIEW/BLANKED` 数值 | `p0-4-*.log` |
| P0-5 | `phosh-2018-fixture.sh` 骨架（F0/F1/F8 + `trap cleanup EXIT` + 在线总线 `orientation-lock` 写回） | **H**（`bash -n` + `--dry-run`）+ **D** | `bash -n phosh/shell/phosh-2018/scripts/phosh-2018-fixture.sh`；`bash …/phosh-2018-fixture.sh --dry-run --bin <未给> ` 必 rc=2（缺 `BIN_SHA`） | `p0-5-*.log` |
| P0-6 | F2/F3：四方向注入 + hold/expire + 阴性 | **D** | `device/scripts/device-lock.sh -w 7200 bash -c 'BIN=… BIN_SHA=… bash phosh/shell/phosh-2018/scripts/phosh-2018-fixture.sh --case F0,F1,F2,F3,F8'`（要求 rc=0、`RESULT=PASS`；同时用**缺陷件 `d59c020d…`** 跑一次，**必须** `RESULT=FAIL` 且失败点落在 `SUGG orient=(null)`） | `phosh/reports/artifacts/phosh-2018-fixture-<UTC>/{summary.txt,f2-inject.log,f2-journal.txt,f3-timing.tsv,f8-restore-verification.log}` |
| P0-7 | F4：真实 tap 接受（三方向 + 空白点/错误方向阴性） | **D** | `… --case F4`（rc=0；`suggestion_accept=PASS` ×3；`blank_tap=NO_ACCEPTED`；`wrong_dir=NO_ACCEPTED`） | `phosh/reports/artifacts/phosh-2018-fixture-<UTC>/{f4-tap.log,f4-screenshots/}` |
| P0-8 | F7 + F8（进程/日志/恢复 9 项） | **D** | 同上全案最后一屏 `RESULT=PASS` 且 `f8` 9/9 读回 | `…/{f7-log-clean.txt,restore-verification.log,summary.txt}` |

**P0 收口判据**：一轮设备窗口内 `F0,F1,F2,F3,F4,F7,F8` 全 PASS（修后件），且**缺陷件跑同套必 FAIL**（证明夹具是门不是橡皮图章）。

### P1（保真度 + 覆盖补齐，需补件/可能需新包）

| # | 任务 | 窗口 | 验收命令 | 证据路径 |
|---|---|---|---|---|
| P1-1 | F5a/F5b/F5c/F5e（横屏全屏 / maximized / overview / `SENSOR` 档） | **D** | `… --case F5a,F5b,F5c,F5e`（含 F5a↔F5b 互斥自检 `inhibit_rule=PASS`） | `phosh/reports/artifacts/phosh-2018-fixture-<UTC>/{f5a-inhibit.log,f5b-maximized.log,f5c-overview.log,f5e-sensor-mode.log}` |
| P1-2 | A7 按钮断言定路（跑一次 `atspi-probe.sh --app phosh --actions-only`，确定走 AT-SPI 还是回落几何）+ `button-anchor` 三方向截图判 | **D** | `… --case F4` 后查 `summary.txt` 的 `button_locator=atspi|geometry`；三方向 `button_in_screenshot=PASS` | `…/{f4-button-probe.log,f4-screenshots/}` |
| P1-3 | `uinput-touch` 多点扩展 + `--host` 自检（服务批次 2，本批仅回归单指不减功能） | **H**+**D** | `sh phosh/scripts/tools/uinput-touch-build.sh`（交叉编）+ `sh phosh/scripts/tools/uinput-touch-build.sh --host`；设备上 `device-ctl --install-uinput` 后回归一次 `multitouch` 脚本 | `p1-3-*.log` |
| P1-4 | 方案 B：`libssc` measurement 边界 `LD_PRELOAD` 假源（交叉验证 daemon 语义） | **D**（高风险，需回滚预案） | 需先有 libssc 符号表与 drop-in 撤法；跑 F2/F3 子集与 P0-6 读数一致，另加 `ClaimAccelerometer` 首读数延迟与单播行为读数 | `…/p1-4-daemon-semantics.log` |
| P1-5 | F6 抖动：50 ms 轮询 + 前后 3 帧 diff（P0 级判据） | **D** | `… --case F6`（`inhibit_flaps<=1` 且 `neg_control_flaps=0`） | `…/{f6-jitter.json,f6-frames/}` |
| P1-6 | `device-ctl` a11y 默认路径修复（`phosh/scripts/…` → `phosh/ux/scripts/…`） | **H** | `bash device/scripts/device-ctl --selftest`（rc=0）+ grep 默认值指向新路径 | `phosh/reports/artifacts/phosh-2018-fixture-host-<UTC>/p1-6.log` |
| P1-7 | 真单帧采集器（复用批次 3 的 `ext-image-copy-capture` 类件）接入 F6 | **D** | 逐帧时间戳 + `max_frame_gap`，判「无单帧闪现」 | `…/f6-hires/` |

### P2（HIL / 残余人工，不进机判门）

| # | 任务 | 窗口 | 验收/留证 | 证据路径 |
|---|---|---|---|---|
| P2-1 | 真加速度计通路 HIL（手转机身或机械旋屏台）四方向 ≥2 次，读同一套 O1/O2 断言 | **D + 人/HIL** | 人工操作 + 夹具自动采 journal/state；与 P0-6 读数对照 | `…/p2-1-real-accel.log` + 人读 `summary.txt` |
| P2-2 | 保留人工抽检 L4：按钮视觉位置/是否被遮挡、点按手感、观感 | **D + 人** | 人工结论写入同目录 `summary.txt`，仅作抽检不作唯一门 | `…/p2-2-human.md` |
| P2-3 | 真电源键硬件按下对照（若 P0-3 的 `uinput` 路径不触发） | **D + 人** | 按键前后 journal/state 对照 | `…/p2-3-key.log` |
| P2-4 | 内核 IIO dummy 方案调研（**不做实现**，除非产品要求）：确认 `CONFIG_IIO_SIMPLE_DUMMY` 与 udev 冲突面 | **D（只读）** | 只读记录进本主题 `pitfalls/` 或 `reports/` | `…/p2-4-iio-dummy-survey.txt` |
| P2-5 | 上游化：把「建议按钮无 accessible name」「按钮几何 scale 疑点」等能力缺口按仓规登记（先查上游是否已有 MR） | **H** | 上游查重记录 + 缺口登记 | `phosh/shell/phosh-2018/reports/` |

## 9. 关联件

- 人工批次与命令基线：`device/reports/human-device-batches-20261226.md`（批次 1）
- 平台方案（分层/等效输入判据/runner）：`device/reports/fixture-test-platform-plan-20261226.md`
- 被测件设备证据：`phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md`（自动 7/7）、`phosh-2018-physical-rotate-20261226.md`（根因）、`phosh-2018-rework-20261226.md`（4 commits/未解）
- 补丁真源：`phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/patches/000{1..4}-*.patch`
- 现有脚本：`phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh`、`phosh-2018-physical-test.sh`、`phosh-2018-p1-device-test.sh`
- 输入/观察件：`phosh/scripts/tools/uinput-touch.c`、`uinput-back.c`、`uhid-kbd.c`、`phosh/ux/scripts/atspi-probe.sh`、`phosh/ux/scripts/ux-capture.sh`、`device/scripts/device-ctl`、`device/scripts/device-lock.sh`
- 传感器契约：`sensors-userspace/README.md`、`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`（Claim/Release 语义、无采样率 API、#437/#441/#378、3.9-1 自旋风险）

---

## 附：收尾屏态终态口径（2026-12-27 增补；device/fixtures 统一入口）

- 根因：2026-12-26 夜夹具收尾后显示器留在亮屏（`idle-delay=0` 永不自动熄屏）⇒ 整夜 −0.75A、37 次低电 boot-loop。
- 统一口径（L1/L2 设备侧夹具）：`restore` 之后必须执行 `device/scripts/fixture-screen-teardown.sh --out <证据目录>`
  （内部走 `device/fixtures/adapters/screen.sh` → 会话总线 `org.gnome.ScreenSaver.SetActive(true)` →
  `readback-restore.sh` 读回 → `assert_lib.py display_off`），要求读回 `drm_dpms=Off` 或 `bl_power=4`；
  失败/阻塞不得写 PASS。挂起分支（`--mode suspend`）要求 `suspend_ok_after > suspend_ok_before`（未上机）。
- 无 Linux 面板的场景（host-only / QEMU / nested-headless / 只读探针）显式打印
  `screen_teardown=N/A (<原因>)`；`screen-teardown` DSL 场景必须在 restore 之后写 `screen-teardown blank|suspend|na <原因>`。
- 状态：**host 侧 selftest/validate-only 全绿；设备侧仅单点可逆验证（ScreenSaver.SetActive true → dpms=Off）**；
  本草案涉及的各夹具完整上机重跑：**未上机**。
