# phosh !2018 sensor-suggest claim/permission 真机测试方案

- 日期：2026-12-24（CST）；状态：**计划（未上机、未改代码、未对外发言）**
- 依据：`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`（iio 3.9 contract）、
  `sensors-userspace/reports/iio-437-441-libssc-background-20261224.md`（#437/#441/libssc 风险）、
  `phosh/shell/phosh-2018/reports/phosh-1165-local-discussion-20261223.md`（#1165 本地讨论）、
  `/tmp/phosh-2018-20261224/src/{rotation-manager.c,rotate-button.c,rotation-suggestion.c}`（`aed8d78`）、
  `device/scripts/device-ctl`（用法/入口，仅只读 ssh/ps/unlock/lock-state/grab）。
- 设备现态（引自上述报告，**本计划不重新取证**）：`iio-sensor-proxy 3.9-1` 原版（#437/#441 未修）、
  `libssc2 0.4.4-2.1`（`ssc_common_wait_sync_context` 仍 `may_block=FALSE` 自旋）。
- 本方案所有「期望值」都是**源码推导**，不是已证实结论；无具体数字处一律写「未定」。

## 0. 判据基元（源码推导）

- `claim_accelerometer_needed()`（rotation-manager.c:206-220）：
  `blanked || orientation_locked` ⇒ **不 claim**；否则 `mode==SENSOR` ⇒ claim；
  `mode==SENSOR_SUGGEST` ⇒ claim 当且仅当 `suggestion_enabled()`（= `should_hint()`：`suggestion_mode && !locked && !blanked && !inhibited`）；
  `mode==OFF` ⇒ 不 claim。
- 注意不对称：**`mode==sensor` 下 `suggestion-inhibited` 不影响 claim**（`claim_accelerometer_needed` 对 SENSOR 直接返回 TRUE），
  且 `should_hint()` 的 `suggestion_mode=FALSE` ⇒ 该模式下按钮永不显示。
- `suggested-transform` 由 `PhoshRotationSuggestion:orientation` 映射，恒默认 `NORMAL`(=0, 隐藏)；
  hold 300 ms / expire 5000 ms（rotation-suggestion.c:40-41）。
- 按钮可见性 ⇔ `suggested_transform != NORMAL`（rotate-button.c:59-62）；最后一次点击后本地置 `NORMAL` 隐藏（:172）。
- `self->claimed` 只在 `on_accelerometer_claimed()` 置 TRUE（:253）；释放请求发 `claim_serial++` 且**立即** `claimed=FALSE`（:281-306）；
  去重用 `desired_claim`（:401-404），过期回复按 serial 丢弃（"Ignoring stale claim result"）。
- `on_accelerometer_claimed()` 成功后直接 `update_rotation_suggestion()` + `match_orientation()`（:254-255）；
  iio Release 后不清缓存属性 ⇒ 首读前可能读到旧 orientation（#441 背景报告第 19 条，推断）。

## 1. 场景矩阵（24 组合，压缩为 4 组；每组 3 档 mode ×2 lock ×2 inhibit 全展开，结论相同）

| 组 | blanked | orientation-lock | 期望 claim（由源码推导） | 期望按钮/`suggested-transform` | 备注 |
|---|---|---|---|---|---|
| A（12 组合） | TRUE | 任意 | 全部**不 claim**（若此前已 claim ⇒ 走 Release） | 隐藏 / `NORMAL` | off/sensor/sensor-suggest 一致 |
| B（12 组合） | FALSE | TRUE | 全部**不 claim** | 隐藏 / `NORMAL` | guidog 2959706「lock=never rotate」 |
| C1 | FALSE | FALSE | inhibited=TRUE：`off` 不 claim；**`sensor` 仍 claim**；`sensor-suggest` **不 claim** | `off`/`sensor-suggest` 隐藏；`sensor` 也隐藏（非 suggestion 模式） | 唯一按 mode 分叉的 inhibit 组 |
| C2 | FALSE | FALSE | inhibited=FALSE：`off` 不 claim；`sensor`/`sensor-suggest` **claim** | `off`/`sensor` 隐藏；`sensor-suggest` 在 hold 300 ms 后显示（expire 5 s） | 正向主场景 |
| D（锁屏） | FALSE | FALSE | **当前未接线**：`PHOSH_STATE_LOCKED` 不触发 claim/release（本文件内只有 `match_orientation()` 对 phone 锁屏拒绝应用 + `fixup_lockscreen_orientation()`） | 不因锁屏而变 | 见下 |
| E（独占横屏全屏 app/游戏） | 任意 | 任意 | **当前未接线**：`set_suggestion_inhibited()`（:886）在 rotation-manager.c 内无任何调用者；`suggestion-inhibited` 是 GObject 属性，**未见 D-Bus 导出** | 由注入值决定 | 未来策略边界 |

- **锁屏/独占横屏 app 的注入测试边界**：`set_suggestion_inhibited()` 是唯一现有入口，只能由 phosh 进程内调用或测试 harness 调用；
  当前没有 caller（锁屏不写它、没有 app/toplevel 检测写它），也没有外壳"permission"接口。
  因此 D/E 只能作为**注入 intent 的策略场景**：①用测试 harness/临时构造对象注入 `suggestion-inhibited=TRUE`（需后续接线或测试桩）；
  ②或在 QEMU/合成器层模拟一个独占全屏 toplevel 并接线（**后续工作，不在本方案**）。
  现有三种可人工触发的"策略输入"只有 blank（关屏/超时）、orientation-lock（gsettings）、mode（快捷设置）。
- 未定：GObject 属性是否通过 phosh 的 session D-Bus 服务对外可读（本允许文件集内无 D-Bus 导出代码）⇒ 观测前需 `busctl --user tree` 核实（只读）。

## 2. 观测指标与只读命令

指标（全部走 `device/scripts/device-ctl ssh` 只读，经 device-lock）：

1. **claim/release 日志**（G_LOG_DOMAIN=phosh-rotation-manager/suggestion/rotate-button）：
   `Claiming accelerometer: %d`、`Claimed accelerometer`、`Released accelerometer`、`Ignoring stale claim result`、
   `Rotation suggestion: %s`、`Orientation changed: %s`、`Shell state changed: %d`、`Setting mode: %d`、
   `Rotation-manager transform %d`、`Rotation suggestion %d accepted`、`Failed to claim accelerometer`。
   命令（只读）：`device/scripts/device-ctl ssh 'journalctl --user -b -o short-precise | grep -E "phosh-rotation-manager|phosh-rotation-suggestion|phosh-rotate-button"'`
   （是否用 `--user`/`-u phosh` 未定，先 `journalctl -b | grep -c phosh-rotation` 试；需 phosh 以 debug 级运行，未定）。
2. **D-Bus 属性**：`suggested-transform`、`suggestion-inhibited` ⇒ 先确认是否存在对外接口（未定）；
   iio 侧只读：`busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy AccelerometerOrientation`
   （另 `HasAccelerometer`、`ClaimAccelerometer` 是否被持有只能靠 iio 日志/`-v`，未定）。
3. **按钮出现/消失延迟**：以日志时间戳差值量（`Shell state changed`→`Claimed accelerometer`；`Orientation changed`→`Rotation suggestion: %s`⇒期望 ≈300 ms hold、过期 ≈5000 ms）；
   视觉确认用 `device/scripts/device-ctl grab`（只读截屏）或 `windows`（layer surface 是否入列，未定）。
4. **旧缓存/竞态复现（在飞 Claim 遇 blank/抑制）**：Claim 回复被 iio 延迟到首读数（合同 §2.1）；
   在 `Claiming accelerometer: 1` 后、`Claimed accelerometer` 前触发 blank/锁/inhibit，检查是否出现 `Ignoring stale claim result`
   且**无**迟到的 `Claimed accelerometer` 之后未再 Release 的悬空持有；悬空判据 = 无后续 `Claiming accelerometer: 0` 且 `AccelerometerOrientation` 仍持续变化。
5. **iio/libssc 风险中止判据**（任一出现 ⇒ 立即停手、落盘、上报）：
   - 日志出现 `assertion 'rarray' failed` / `assertion 'sensor_device' failed`（#441）；
   - `iio-sensor-proxy` 单核 ~100%（`/proc/<pid>/stat` 5 s 增量 / `top -b -n1`）且 `SIGTERM` 无效（libssc 自旋）；
   - `systemctl restart iio-sensor-proxy` 卡 `deactivating` > 60 s（历史 84 s 需 SIGKILL）；
   - 代理 core/SEGV（`coredumpctl`，只读查询）。
   进程名匹配统一 `ps -eo comm | grep -cx iio-sensor-proxy`（AGENTS 硬断言，禁 `pgrep -x`）。

## 3. 阴性/阳性对照（可判真假）

| 对照 | 注入方式 | 阳性（期望） | 阴性（反向） | 判据 |
|---|---|---|---|---|
| P1 旧缓存 | 在 blank 前把机身转到非 normal（如 left-up），待 `AccelerometerOrientation` 记录；blank → unblank，**不移动机身** | unblank 后 claim 首读前 `suggested-transform` 不应出现旧值立即变非 0（若出现 ⇒ 陈旧采纳） | 同操作前手动改机位到 normal 再 unblank | 通过：unblank 后首次 `Rotation suggestion` 只按新方向出现；失败：旧方向在首读前即出按钮。**数字未定**（记录首读到事件的时间差，仅记录不设阈值） |
| P2 在飞 Claim 遇 blank | `Claiming accelerometer: 1` 后立即关屏（< 500 ms，人工或 `device-ctl key`） | 出现 `Ignoring stale claim result` 或随后 `Claiming accelerometer: 0` + `Released accelerometer`；`claimed` 不悬空 | 先等 `Claimed accelerometer` 再关屏（正常路径） | 通过：最终有 release 记录且 iio 属性停止变化；失败：`Claimed accelerometer` 后无 release 且属性继续变（在飞悬空，对应 #441 报告第 18 条推断） |
| P3 inhibit 切换 | 注入 `suggestion-inhibited=TRUE/FALSE`（当前无 caller，需测试桩；若无法注入则本对照**跳过并标未做**） | TRUE：`sensor-suggest` 下 `Claiming accelerometer: 0` + `Rotation suggestion: none`；FALSE：重新 claim，hold 300 ms 后出按钮 | 仅在 `sensor` 模式注入 TRUE | 通过：模式不变但 claim/按钮随 inhibit 翻转；失败：任何模式误 release 或 `sensor` 模式也 release（与源码不符） |
| P4 unblank 首读数延迟 | blank ≥ 5 s 后 unblank，测 `Claiming accelerometer: 1`→`Claimed accelerometer` | 记录延迟分布（对比 blank < 1 s 时） | 连续两次 unblank/blank 间隔 < 1 s | 只记录数值，**阈值未定**；通过 = 不出现 > 10 s 无回复或断言/自旋；失败 = 命中 §2.5 中止判据 |

- 所有对照**单次样本无效**（AGENTS：间歇性故障单次样本无效）⇒ 每项至少 2 次一致才算"未解/通过"，否则标"未证实"。
- 旧缓存/在飞 claim 两条目前在报告中为**代码推断**（#441 报告第 18/19 条），本测试的目标就是把它们从"推断"变"可复现/否定"。

## 4. 执行顺序、耗时、人工门与安全边界

| 步 | 内容 | 预计耗时 | 门/边界 |
|---|---|---|---|
| 0 | 读态（只读）：`device-ctl who`、`device-ctl ssh 'dpkg-query -W -f="${Package} ${Version}\n" iio-sensor-proxy libssc2; ps -eo comm | grep -cx iio-sensor-proxy'`、两个 D-Bus 是否可读 | 5 min | 无写操作；记录基线版本与 sha256（只在需要时 `sha256sum`，只读） |
| 1 | 安装/确认 phosh 分支在机为 `aed8d78`（`!-- 未定：本轮未确认在机 phosh 版本`） | 5 min | 需人工确认（**人工门 #1**：在机 phosh 是否含 `suggestion-inhibited`）；不含则矩阵只能测 mode/blank/lock 三输入 |
| 2 | 正向基线 A/B/C2：mode 轮转 × blank × orientation-lock（约 6 组，每组 2 次） | 15 min | 每组间 ≥5 s 静置；**每次 Claim/Release 计一次，整轮 ≤10 次往返上限**（#437 报告门禁） |
| 3 | 对照 P1（旧缓存）、P4（unblank 延迟） | 10 min | 只读观测；命中中止判据即停 |
| 4 | 对照 P2（在飞 claim 遇 blank）2 次 | 8 min | 需人工快速关屏（**人工门 #2**：人手操作时序不可精确控，若两次无法落在飞行窗口则记"未证实"） |
| 5 | 对照 P3（inject intent）—— 仅当有测试桩/接线 | 10 min | **人工门 #3**：注入 `suggestion-inhibited` 目前无 caller，需先有后续接线或 harness；无则跳过并明确写"未做" |
| 6 | 收尾：按 §2.5 复查 CPU/断言，落盘证据（日志片段进 `phosh/reports/`） | 5 min | 不重启代理、不改分区/GPT/boot、不 `apt` 变更 |

- 总时长 ≈ 45–60 min；**总 Claim/Release 往返硬上限 ≤10**（含 arti 起来的一次），超限则中止。
- 安全边界（来自 #437/#441/libssc 报告与 AGENTS）：
  1. 不在 3.9-1 上做占空比/秒级 claim-release 压测，不在代理启动瞬间 claim；
  2. 不重启 `iio-sensor-proxy` 做压测（`systemctl restart` 本身可命中 #437/#441，且 libssc 可能 SIGTERM 无效）；
  3. 不改分区/GPT/boot 槽，不装/降级包（本方案纯只读 + 界面操作）；
  4. 若命中 §2.5 任一判据：停止，**不**反复重试，记录现场（`/proc/<pid>/stat`、`ps`、journal 尾部）后上报，处置交部署/上游条目；
  5. **回滚**：本方案不写配置/不装包 ⇒ 无回滚动作；若 gsettings orientation-lock 被测试改动，恢复原值；
     mode 被误改 ⇒ 快捷设置轮转到原档或重启 phosh（**不**重启 iio）；若代理卡死需重启属事故处置，不在常规步骤内。
- 人工门汇总：①在机 phosh 是否含 `suggestion-inhibited`（决定矩阵可测范围）；②在飞 claim 时序靠人手关屏；
  ③intent 注入（锁屏策略/独占横屏 app）目前**尚未接线**，无 harness 时跳过（标"未做/未接线"）。

## 5. 已知缺口（未定/未证实）

- 在机 phosh 版本与 `suggestion-inhibited` 是否已编译在机：未定。
- `suggested-transform`/`suggestion-inhibited` 有无对外 D-Bus 接口：本文件集内无导出代码，未证实。
- phosh debug 日志在设备上的开启方式与日志 unit（`--user`/`-u phosh`）：未定。
- 首读数延迟、按钮出现延迟的具体阈值：未定，本轮只记录不设门槛。
- 锁屏/独占横屏 app 走 `suggestion-inhibited` 属**后续接线**，本方案只给出同一注入测试位。
