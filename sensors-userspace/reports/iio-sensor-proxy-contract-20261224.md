# iio-sensor-proxy 3.9 API / 采样与功耗行为调查（phosh rotation-suggest 本地技术协定）

- 日期：2026-12-24（CST）
- 边界：**只读调查 + 本地报告**；未发评论/邮件，未改 phosh 代码，未 commit/push，未改设备状态。
- 设备：TB322FC/elden，Debian `forky/sid` arm64（只读查询经 `device/scripts/device-ctl ssh`，持有 device-lock）；
  本轮设备只读输出：`iio-sensor-proxy 3.9-1`、`libssc2 0.4.4-2.1`、
  二进制 sha256 `dbe9ee038ce5811417fc4f5c1f302c4961c279da26cafb92fee607572ecc69e6`（= 原版 3.9-1，不是仓内 3.9-4elden 补丁件），
  udev `IIO_SENSOR_PROXY_TYPE=ssc-light ssc-compass ssc-accel ssc-proximity ssc-light ssc-compass`，
  `ACCEL_MOUNT_MATRIX=-1, 0, 0; 0, 1, 0; 0, 0, -1`。
- 本机环境：宿主 Ubuntu resolute amd64 装 `iio-sensor-proxy 3.8-1`（`apt-cache policy`）；
  `/opt/elden/mobian-rootfs` 为 Debian `forky/sid` arm64，装 `3.9-1`（`/var/lib/dpkg/status`；`changelog.Debian.gz` 首条为 3.9-1，2026-03-21）。
- 3.9 源码：`/tmp/iio-fdo`，`git rev-parse 3.9` = `0085ddf8ecb173a1c5fcf2344aa40e561125354f`（2026-03-02），
  `HEAD` = `ca0d5b0`（2026-10-18，仅 `.gitlab-ci.yml`）；GitLab API 查 tags 最新仍为 `3.9`。
- libssc 源码：`/tmp/b34-fix/libssc044`，`v0.4.4`（`git describe` = `v0.4.4-3-gf767855`，含本仓 0.4.4 同步等待补丁；
  采样/流类型逻辑与 `v0.4.4` 相同，关键处已用 `git show v0.4.4:...` 核对）。
- 仓内已有证据：`kernel/sensors/archive/20261219-reports-old/sensors-orientation-als-20261128.md`（设备实机 ALS≈5 Hz / 0–496 lux）、
  `sensors-t52-deploy-20261128.md`（accel `continuous`、ALS `on-change`）、
  `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md`（libssc 0.4.4 同步等待自旋/挂起、#441 背景）。
- **未证实项**：本轮未做功耗实测；未拿到设备 journal（`device-ctl ssh ... journalctl` 无返回行）故设备当前各传感器精确 Hz 未重新采样；
  下表源码行为均指 tag `3.9`，设备 3.9-1 二进制与其 API/行为一致（源码无 Debian 额外补丁证据，包 changelog 未列补丁）。

---

## 1. 版本与 D-Bus API 精确清单

### 1.1 接口（唯一真源：`/tmp/iio-fdo/src/net.hadess.SensorProxy.xml` @ 3.9）

主对象：`/net/hadess/SensorProxy`，接口 `net.hadess.SensorProxy`：

| 属性（全部只读） | 类型 | 语义 / 取值 |
|---|---|---|
| `HasAccelerometer` | `b` | 是否已发现加速度计驱动 |
| `AccelerometerOrientation` | `s` | 仅 5 个离散字符串：`undefined` / `normal` / `bottom-up` / `left-up` / `right-up` |
| `AccelerometerTilt` | `s` | 仅 6 个离散字符串：`undefined` / `vertical` / `tilted-up` / `tilted-down` / `face-up` / `face-down` |
| `HasAmbientLight` | `b` | 是否发现 ALS |
| `LightLevelUnit` | `s` | `lux` 或 `vendor`（百分比） |
| `LightLevel` | `d` | 光照读值 |
| `HasProximity` | `b` | 是否发现 proximity |
| `ProximityNear` | `b` | 是否靠近 |

方法（全部无参数、无返回值）：`ClaimAccelerometer()`、`ReleaseAccelerometer()`、
`ClaimLight()`、`ReleaseLight()`、`ClaimProximity()`、`ReleaseProximity()`。

副对象：`/net/hadess/SensorProxy/Compass`，接口 `net.hadess.SensorProxy.Compass`：
只读属性 `HasCompass`（`b`）、`CompassHeading`（`d`，未知 `-1.0`）；方法 `ClaimCompass()`、`ReleaseCompass()`。

**结论（逐项否定）**：
- 没有角度/倾角数值、原始 x/y/z、时间戳、停留时间/去抖/hysteresis 配置 API；
- 没有采样率、poll interval、trigger、buffer/one-shot、阻塞单次读取 API；
- 没有 D-Bus 属性或方法可让调用方选择 `continuous` 与 `on-change`；
- XML 未声明任何自定义 signal；变化通过标准
  `org.freedesktop.DBus.Properties.PropertiesChanged` 发出（`send_dbus_event()`，且**只单播给各传感器的 claim 客户端**；
  无 claim 不推送新值，Property `Get` 仍返回 daemon 缓存的上次值）。
- 会话校验：`handle_method_call()` 对 Claim/Release 都调用
  `check_claim_permission()` → polkit action `net.hadess.SensorProxy.claim-sensor`
  （`data/net.hadess.SensorProxy.policy`：`allow_any=no`, `allow_inactive=no`, `allow_active=yes`）。
  非 active 会话直接 `AccessDenied`；root 可通过（仓内 `sensors-orientation-als-20261128.md §1.2` 实测）。
- 核对命令：`sed -n '1,300p' /tmp/iio-fdo/src/net.hadess.SensorProxy.xml`；
  `strings /opt/elden/mobian-rootfs/usr/libexec/iio-sensor-proxy | grep -E 'Claim|Accelerometer'` 同样只有上述方法/字符串。

### 1.2 方向/阈值是软件离散判定，不可配

`src/orientation.c`：`THRESHOLD_LANDSCAPE=35`、`THRESHOLD_PORTRAIT=35`、`SAME_AXIS_LIMIT=5`、
`THRESHOLD_TILT=20`、`THRESHOLD_FACE_DOWN=70`；每次读数先做 `atan2` 再按阈值落到 5 个 orientation / 6 个 tilt。
外层只在**字符串值变化**时发 PropertiesChanged（`accel_changed_func()`），但传感器仍按驱动频率持续取样，
不会因为方向没变而停止硬件采样。

---

## 2. Claim / Release 语义与功耗实现

### 2.1 引用计数与生命周期（`src/iio-sensor-proxy.c`）

| 行为 | 源码实现 |
|---|---|
| 计数单位 | 每个传感器类型一张 `GHashTable *clients[type]`，key = D-Bus unique sender，value = name watch id |
| 首个 Claim | 插入 sender；若驱动存在且表大小变为 1：调用 `driver_set_polling(sensor_device, TRUE)`，并**延迟 D-Bus 回复到收到首个读数**（`sensor_startup_dbus_invocations_delayed`） |
| 同 sender 重复 Claim | `Sender '...' already claimed device, no-op`，直接回成功，不重复启动硬件 |
| 其他 sender Claim | 只插入表，立即回成功（若传感器已激活且不在启动等待窗口）；**不重复启用硬件**，同一个传感器数据广播给各 claim 者 |
| Release | 删除该 sender；仅当表大小为 0 时 `driver_set_polling(sensor_device, FALSE)`；未知 sender no-op |
| 客户端崩溃/退出 | `g_bus_watch_name_on_connection()` → `client_vanished_cb()` 自动按 Release 路径移除 |
| Release 后属性 | `previous_orientation`/`previous_tilt`/`previous_level` 等缓存**不清空**；下次 Claim 前读 Property 是旧值 |

**注意 3.9-1 真实存在的竞态**（设备未打仓内补丁）：`find_sensors()` 先置 `DRIVERS`，随后才在
`name_acquired_handler()` 里等 `driver_open()`；SSC 驱动的同步调用会泵主循环，期间到达的 Claim 可能看到
`driver_type_exists()==TRUE` 但 `DEVICE_FOR_TYPE()==NULL`/延迟数组未建 → 断言/挂起（上游 #441，仓内
`kernel/sensors/patches/iio-sensor-proxy-20261128-v2/README.md` 与 `reply-441-20261221.md`）。
另有早期 Claim 被记成 no-op 却未启动传感器的窗口（上游 #437，仓内 0001 补丁目标）。
⇒ **在 3.9-1 上高频 Claim/Release 或代理启动瞬间 Claim 都不是零风险操作。**

### 2.2 各驱动实际取数/轮询频率（`src/drv-*.c` @ 3.9）

| 驱动（udev 类型） | Claim(TRUE) 后行为 | 固定/实际频率 | Release(FALSE) 后行为 |
|---|---|---|---|
| SSC accel/light/compass/proximity（本机设备走这路） | `ssc_*_set_polling(TRUE)`：链接 `measurement` 信号 + `ssc_sensor_*_open_sync()`；libssc 发 `SSC_MSG_REQUEST_ENABLE_REPORT_CONTINUOUS` 或 `..._ON_CHANGE` | **无 GLib 定时器**；频率/流类型来自 SSC 固件传感器属性：libssc 从 attributes 读取**唯一** `sample-rate`（只读属性，`G_PARAM_READABLE`）并原样写入 enable config；`stream-type` 同为固件给定。设备历史日志：accel `continuous`、ALS `on-change`（但实机 ALS 仍 ≈5 Hz、16 lux 量化，`sensors-orientation-als` 报告 303 样本/60 s）；accel 精确 Hz 本轮未重测 | 断信号 + `ssc_sensor_*_close_sync()` → libssc 发 `SSC_MSG_REQUEST_DISABLE_REPORT`；即真正关闭 sensor report |
| iio-buffer-accel / iio-buffer-light / iio-buffer-compass | 选可选 trigger、写 `scan_elements/*_en=1`、`buffer/length=128`、`buffer/enable=1`；`g_timeout_add(700ms)` 读 `/dev/iio:device*` 最后一条 scan | **用户态每 700 ms 读一次**；但内核 ring buffer 按 `sampling_frequency` 填充，`iio_fixup_sampling_frequency()` 在 open 时把 `<10Hz` 提升到**不低于 10 Hz**（`IIO_MIN_SAMPLING_FREQUENCY=10`，`src/iio-buffer-utils.c`）⇒ 被 claim 时至少约 10 Hz 内核采样 | `g_source_remove` + `buffer/enable=0`（关闭 ring buffer）；trigger 断开/scan 清理在 close/discovery 路径 |
| iio-poll-accel / iio-poll-proximity | `g_timeout_add(700ms)` + 立即读一次 sysfs uncached | 每 700 ms（≈1.43 Hz） | 移除定时器 |
| iio-poll-light | 读 `*_integration_time` 秒值作为 interval，否则 `DEFAULT_POLL_TIME=0.8 s`；`g_timeout_add(interval*1000)` | 默认 800 ms；有 integration_time 时按其值 | 移除定时器 |
| input-accel | 先 700 ms 轮询；收到一次 uevent kevent 后停轮询，改为事件驱动读 ABS_X/Y/Z | 轮询 700 ms → 事件驱动 | 移除定时器；事件回调仍依赖设备；重新 Claim 时若 `sends_kevent` 已 TRUE 则不再轮询 |
| input-proximity | `g_io_add_watch` 等 `SW_FRONT_PROXIMITY` 输入事件 | 事件驱动 | 移除 watch |
| hwmon-light | `g_timeout_add(8000ms)` + 立即读一次 | 8 s | 移除定时器 |

**关键的功耗含义**：
1. Claim 后只要还有任一客户端持有，传感器持续采样/唤醒；Release 由最后一个客户端触发，硬件确实被停
   （SSC 发 DisableReport；IIO 关 buffer/timer）。
2. 多客户端**不会叠加**采样率；但同时 Release 要有序——`ClaimLight`/`ClaimAccelerometer` 各按 sender 计数。
3. 本机设备的功耗主要来自 **SSC accel `continuous` 流**（每次测量都经 QRTR/QMI 到 AP，唤醒主循环）；
   `sample-rate`/`continuous` 由固件 sensor registry 决定，**3.9 的 iio 侧没有任何旋钮能改**。
4. 3.9 另有 `libssc` 0.4.4 的同步等待问题：`ssc_common_wait_sync_context()` 在 v0.4.4 用
   `g_main_context_iteration(default, FALSE)` 死循环（设备日志/报告实测 100% 单核 ppoll，SIGTERM 不退出），
   本仓 `/tmp/b34-fix/libssc044` 的补丁只是把 `FALSE` 改 `TRUE`；Debian 的 `libssc2 0.4.4-2.1` 仍带旧实现。
   Claim/Release 会走 `open_sync`/`close_sync`，因此增加 claim 频次还会放大该风险。

### 2.3 锁屏 / 息屏 / 挂起对 daemon 的影响

- `iio-sensor-proxy` **没有任何 logind / ConsoleKit / 屏幕 blank / 锁屏 / suspend 集成**：
  `src/` 与 `data/iio-sensor-proxy.service.in` 中不存在 `PrepareForSleep`、logind、screen lock、blank 相关逻辑；
  daemon 只响应 D-Bus Claim/Release、udev 热插拔、D-Bus name watch 与进程信号。
- 因此：**屏幕关闭/锁屏/系统挂起不会让 daemon 自动 Release**；只要客户端没 Release，`clients[type]` 非空，
  timer/ring buffer/SSC report 保持开启（系统挂起期间由内核电源域决定是否冻结，但用户态状态不变；
  另见上游 #417/#235 的挂起/冻结旧问题）。只有传感器全部移除时 daemon 才退出。
- `Claim*`/`Release*` 都要过 polkit 的 active-session 检查；session 变 inactive 后调用会被拒（root 除外），
  这是客户端生命周期策略的边界条件。
- 设备 3.9-1 上还存在 `libssc` open/close 挂起/自旋风险（见 §2.2 第 4 点），Release 也可能卡在
  `close_sync`（历史 B34 报告中有 `deactivating` 80 s 才被 SIGKILL 的记录）。

---

## 3. 是否已有配置 / 环境变量 / 上游 issue/MR 可降低采样率、阈值、on-change 或进入低功耗

### 3.1 3.9 代码内可用的开关（全部检查）

- CLI：`iio-sensor-proxy` 只有 `-v/--verbose`（打开 `G_MESSAGES_DEBUG=all`）与 `-r/--replace`（`main()` 的 `GOptionEntry`）。
- 环境变量：只有 `G_MESSAGES_DEBUG`（调试）和测试用 `FAKE_COMPASS` / `FAKE_LIGHT_SENSOR`；**无采样率/功耗配置**。
- 配置文件：`data/` 只有 service unit、udev rules、D-Bus policy/conf；**无 `/etc/...` 采样配置**。
- udev 规则（`data/80-iio-sensor-proxy.rules`）只决定把哪个驱动标签打给设备（buffer vs poll vs SSC）；
  可删规则强制换驱动（如上游 #354 用删 `iio-poll-als` 解决 ISH 传感器问题），但**不提供频率/阈值参数**；
  且 Debian 3.9-1 官方规则只给 `ssc-light ssc-compass`，本机 `ssc-accel/ssc-proximity` 来自仓内
  `81-libssc-elden.rules`（`device/...` 现态 udev 属性已含四项）。
- `iio_fixup_sampling_frequency()` 只会把 `<10 Hz` **调高**到 ≥10 Hz；不能把 10 Hz 降到 0.2 Hz，
  也不能改 SSC 固件 sample-rate（无写入路径）。
- 没有 threshold / hysteresis / debounce / on-change 的配置入口；`THRESHOLD_*`、`SAME_AXIS_LIMIT` 为编译期常量。

### 3.2 上游 issue / MR（GitLab API 只读查询，2026-12-24）

| 编号 | 状态 | 与本主题关系 |
|---|---|---|
| [#357](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/357) | closed (2022-12-21) | 明确报告 buffered IIO 默认 10 Hz 使笔记本待机多耗 ~500 mW，0.2 Hz 可忽略；请求环境变量/CLI/D-Bus 属性可配采样率——**未实现即关闭**，现无对应配置 |
| [#378](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/378) | open (2023-09-21) | 「Support for one-shot measurements」：明确提 one-shot API、按需初始轮询、**暴露设置 polling frequency 的 API**（甚至 0 Hz 待机 + 亮屏升高）；**仍未实现** |
| [#434](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/434) | closed (2026-05-13) | 请求加速度计原始 `(x,y,z)` 以自算角度；**关闭，未提供数值 API** |
| [#410](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/410) / [!397](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/397) | open / Draft | `sampling_frequency` 写入策略问题（cros_ec 需强制写）；不是降低功耗的配置 API |
| [#354](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/354) | closed | ISH 虚拟传感器不应 poll；结论是改 udev 规则选驱动，非采样率接口 |
| [#437](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/437) | open | 早期 Claim 丢失/未启动传感器 patch（仓内 0001 同族） |
| [#441](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/441) | open (2026-12-15) | SSC 启动发现期间 Claim 崩溃/挂起（本机 3.9-1 未修） |
| [#418](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/418) | open MR | 向未 claim 客户端广播传感器可用性；不降采样率 |
| [#416](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/416) / [#318](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/318) | open | lid/hinge angle 传感器新驱动（另一类传感器），不是现有 accel 的角度 API |
| [!366](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/366) / [!355](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/355) / [!390](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/390) | merged | 已并入 3.6/3.7：修 sampling_frequency 取整、优先 buffer、poll 优先等；不是采样率旋钮 |
| [#196](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/196)、[#235](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/235)、[#404](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/404)、[#417](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/417) | closed/open | 省电提问/挂起/恢复旧问题；均未产出频率或低功耗配置 |

**结论**：截至 tag 3.9（2026-03-02）/ master `ca0d5b0`（2026-10-18），**没有**任何已合入的配置、环境变量或
上游 MR 能在客户端侧降低轮询率、设置阈值/停留时间、强制 on-change 或进入低功耗模式；#378 仍是 open 的需求单。

---

## 4. phosh 侧仅用现有 API 的策略与风险

### 4.1 当前 !2018 分支已有行为（只读核对：`kernel/cache/build/phosh-fork-1156439-r59/src/rotation-manager.c` @ `aed8d78`）

- `claim_or_release_accelerometer()`：以下任一条件成立即 Release：`PHOSH_STATE_BLANKED`、`orientation_locked`（g-s-d legacy）、
  `mode == OFF`；否则 Claim。`sensor-suggest` 与 `sensor` 都会 Claim。
- `PhoshRotationSuggestion`：hold 300 ms、expire 5000 ms（`src/rotation-suggestion.c:40-41`），只是**方向值变化后的状态机计时**，
  不控制传感器采样，也没有额外的 claim 定时器。
- `on_accelerometer_claimed()` 在 Claim 的 D-Bus 回复（代理等到首个读数后）才把 `self->claimed=TRUE` 并匹配方向；
  Release 则立即置 `claimed=FALSE`。没有按锁屏（lockscreen locked 但未 blank）释放的逻辑。

### 4.2 仅用现有 API 可做的策略

| 策略 | 是否已实现 | 省电/延迟 | 主要风险 / 备注 |
|---|---|---|---|
| A. blank 息屏即 Release，亮屏再 Claim | **是**（`PHOSH_STATE_BLANKED`） | 息屏期间 0 采样；亮屏后需等新 Claim 首读数，IIO poll/buffer 约即时首读+700 ms 周期；SSC 取决于固件首包（历史 ALS≈5 Hz；accel 精确延迟未测） | 亮屏瞬间 `AccelerometerOrientation` 可能是旧缓存/`undefined`，自动旋转/建议可能晚一拍；若 SSC open 慢或卡住，Claim 回复会挂起（3.9-1 风险） |
| B. `orientation_locked`（legacy 锁）即 Release | **是** | 锁定时 0 采样；解锁重新 Claim 有同 A 的延迟 | 语义要求「never rotate」，正确；但解锁首帧可能延迟匹配方向 |
| C. `mode == OFF` 即 Release | **是** | 手动/关闭模式 0 采样 | 无（用户明确不要 sensor） |
| D. 亮屏锁屏（lockscreen locked 且未 blank）也 Release，解锁再 Claim | 否，可加 | 锁屏亮屏期间省电；尤其手机锁屏常亮场景 | 解锁后需等首读数，且手机 `fixup_lockscreen_orientation()` 在锁屏/解锁时会强制竖屏，可能与 Claim 首读数时序竞争；需真机验证解锁旋转；属于 phosh 自身生命周期改动，不改 API |
| E. 占空比（如每 N 秒 Claim 2 秒读一次后 Release） | 否，不推荐在 3.9-1 做 | 理论可把采样占空比降到 2/N；但延迟上限 ≈ N + 首读数 | ①只有方向变化时才推送，窗口外姿态变化要等下一周期，建议按钮会迟到；②每次 open/close 都打 SSC QMI/libssc 同步等待，3.9-1 未修 #441/#437，且 `libssc 0.4.4` 有自旋/挂起风险；③Claim 回复等首读数，on-change 传感器可能等不到事件；④频繁 stop/start 还可能触发驱动热路径 bug。**上游未修前不建议** |
| F. 建议过期后 Release（而不是仅清 suggestion） | 否，不能 | 不能省电：Release 后就没有新读数，姿态改变无法再产生建议，除非再引入周期 Claim（退化为 E） | 语义上不可行 |
| G. 在 claim 期间降低采样率/等变化唤醒 | 不可能 | — | 现有 API 无采样率/trigger/one-shot；SSC 流类型与 rate 由固件定，IIO buffer 最低 10 Hz、poll 固定 700/800 ms |
| H. 多个 phosh 组件重复 Claim | 已有单 manager，无需 | 多客户端不会叠加采样，Release 才按最后一个客户端生效 | 注意 gsd-power 也会 ClaimLight/Proximity；phosh 只负责 accel 时两者互不影响；若同时有 gsd 等行业客户端持有，phosh 侧释放不会停硬件 |

### 4.3 必须由 iio-sensor-proxy（及 libssc/固件）上游新增能力解决的

1. **采样率/poll interval 控制**：D-Bus 方法或属性（按传感器/按 claim 设置 Hz 或 0 Hz 待机），对应 #378/#357；
   以及 SSC 路径把 firmware sample-rate 变成可选择/可请求的连续流或 on-change 流（libssc 目前只读 attributes、单一 rate）。
2. **单次读取 / 阈值触发 / 唤醒策略**：one-shot Claim/Read API、硬件 threshold/trigger 事件或 on-change 强制，
   让客户端无需持续 Claim；对应 #378，以及 IIO hardware trigger/event 驱动能力。
3. **角度/原始向量 API**（如果 phosh 或更细粒度建议需要角度、停留时间）：目前只有离散 orientation/tilt，#434 未提供。
4. **可靠的 Claim/Release 与启动竞态修复**：#437/#441（3.9-1 未合入；本机部署 3.9-4elden 也未上机）；
   以及 libssc 同步等待在等待期间不阻塞/不占满主循环、可取消/超时（否则任何频繁生命周期策略都高风险）。
5. **低功耗/系统状态集成**：若希望息屏/挂起自动停 sensor 而不依赖每个客户端正确 Release，需要 daemon 侧
   logind/blank/suspend 感知或显式低功耗模式；3.9 完全没有。
6. **可配置阈值/迟滞/去抖**（若需要减少方向抖动或 ALS 噪声触发）：当前 `orientation.c` 常量不可配；
   这是可选的 daemon 能力，不是 phosh 能用现有 API 解决的。

### 4.4 本地技术协定建议（供 phosh/#1165/!2018 讨论引用）

> 1. iio-sensor-proxy 3.9（Debian 3.9-1）只提供离散 `AccelerometerOrientation`/`AccelerometerTilt` 与 `Claim*/Release*`，没有角度、停留时间、采样率、阈值/trigger 或 one-shot API；phosh 不得假设这些接口存在。
> 2. Claim/Release 按 D-Bus sender 引用计数：首个 Claim 才启动硬件并延迟回复到首个读数，最后一个 Release 才停传感器；同 sender 重复 Claim 是 no-op，多客户端不叠加采样。
> 3. 采样行为由驱动层固定或固件决定：SSC 本机 accel 走固件 `continuous` 流（rate 不可改），IIO poll/buffer 用户态固定 700 ms（buffer 内核采样被抬到 ≥10 Hz），ALS poll 默认 800 ms，hwmon 8 s；客户端没有降频旋钮。
> 4. daemon 不感知锁屏、息屏或 suspend；客户端不 Release 就会持续采样。phosh 侧唯一可靠的省电手段是缩短 Claim 生命周期：仅在需要自动旋转/建议、屏幕未 blank、orientation-lock 关闭时 Claim，blank/off/orientation-lock 立即 Release（!2018 已实现，可另行评估亮屏锁屏也 Release）。
> 5. 在 3.9-1 上不要做短占空比周期 Claim/Release：每次 Claim 要等首读数，且会放大 SSC 启动竞态（#437/#441）与 libssc 0.4.4 同步等待挂起风险；延迟也超出可接受范围。
> 6. 降采样、阈值触发、强制 on-change、one-shot 读取与角度/原始向量 API 都必须由 iio-sensor-proxy（及 libssc/固件）上游新增；对应 #378/#357/#434 仍未实现，3.9 master 无配置或环境变量可替代。
> 7. 若坚持两档模式讨论，必须保留 `off`/`orientation-lock` 的「释放传感器」语义，不能把 `sensor-suggest` 做成常驻 Claim；任何常驻 Claim 都会按 §2.2 的固定频率持续唤醒。
> 8. phosh 侧新增策略应限制在 claim 触发条件与首读数延迟处理，不新增对不存在 API 的依赖；涉及降低采样率/one-shot 的需求先走上游 issue/MR，不在 phosh 里用定时轮询伪造。

---

## 5. 复现命令与限制

```sh
# 版本 / 包
apt-cache policy iio-sensor-proxy                 # 宿主 3.8-1
grep -A12 '^Package: iio-sensor-proxy$' /opt/elden/mobian-rootfs/var/lib/dpkg/status   # 3.9-1
zcat /opt/elden/mobian-rootfs/usr/share/doc/iio-sensor-proxy/changelog.Debian.gz | head -15

# 设备只读（本轮实际执行，经 device-lock；未写入）
device/scripts/device-ctl ssh 'dpkg-query -W -f="${Package} ${Version}\n" iio-sensor-proxy libssc2; \
  sha256sum /usr/libexec/iio-sensor-proxy; udevadm info -q property /dev/fastrpc-adsp | grep -E "^IIO_SENSOR_PROXY_TYPE=|^ACCEL_MOUNT_MATRIX="'

# 源码证据（3.9 tag）
git -C /tmp/iio-fdo rev-parse 3.9
sed -n '1,300p' /tmp/iio-fdo/src/net.hadess.SensorProxy.xml
sed -n '390,700p' /tmp/iio-fdo/src/iio-sensor-proxy.c       # Claim/Release/polkit
grep -n 'timeout_add\|DEFAULT_POLL_TIME' /tmp/iio-fdo/src/*.c
grep -n 'IIO_MIN_SAMPLING_FREQUENCY\|iio_fixup_sampling_frequency' /tmp/iio-fdo/src/iio-buffer-utils.c
sed -n '1,180p' /tmp/iio-fdo/src/drv-ssc-accel.c
sed -n '180,260p' /tmp/b34-fix/libssc044/src/libssc-sensor.c      # enable continuous/on-change + sample_rate
sed -n '30,75p' /tmp/b34-fix/libssc044/src/libssc-sensor.c         # stream_type/sample_rate 初始字段

# 上游 issue/MR 只读 API（2026-12-24 抓取，原创库存 /tmp/iio-issues*.json /tmp/iio-mrs.json）
curl -sS 'https://gitlab.freedesktop.org/api/v4/projects/hadess%2Fiio-sensor-proxy/issues?per_page=100&state=all&page=1..4'
curl -sS 'https://gitlab.freedesktop.org/api/v4/projects/hadess%2Fiio-sensor-proxy/merge_requests?per_page=100&state=all'
```

**限制 / 未做**：
- 未修改设备、未重启代理、未测功耗曲线；设备当前各传感器精确采样 Hz 未重新测量，依赖源码 + 2026-11/12 既有实机报告。
- 未对设备执行 `busctl introspect`（只读但会依赖运行中会话/工具）；接口真源取 3.9 tag XML 与设备二进制字符串一致。
- 上游 issue comments 因 GitLab API 匿名 `/notes` 返回 401 未逐条读取；已读 issues/MRs 的标题、状态、正文与描述，足以判「无已实现配置/API」。
