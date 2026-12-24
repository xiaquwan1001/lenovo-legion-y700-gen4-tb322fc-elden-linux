# Research: iio-sensor-proxy 3.9-1 同 tick Claim+Release 的 25 s Claim 回复超时归因

- 日期：2026-12-24（CST）｜任务：taskboard `t-20261224-b570a3`
- 边界：本轮**只读设备 D-Bus 与服务状态**（经 `device/scripts/device-ctl`，内部 flock 串行；**未改包、未改配置、未改代码、未发上游**）。设备侧仅在 /tmp 放过 3 个实验脚本 `/tmp/iio-claim-race-exp{,2,3}.py`，**实验后已删除**；未装包/未改任何系统文件/未改 gsettings。
- 输入：`phosh/reports/phosh-2018-intent-device-test-20261224.md` §2 #9/§4、`phosh/reports/iio-437-441-libssc-background-20261224.md`、`phosh/reports/iio-sensor-proxy-contract-20261224.md`、日志原件 `phosh/reports/artifacts/phosh-2018-device-test-20261224/rotation-journal.txt`（172 行）。
- 源码：`/tmp/iio-fdo` tag `3.9` = `0085ddf8ecb173a1c5fcf2344aa40e561125354f`（`master` = `ca0d5b0`，仅 CI 改动）；phosh 端 `/opt/elden/arm64-sid/build-phosh-fork/src/src/rotation-manager.c`（`563876e6`）与 `build/src/dbus/iio-sensor-proxy-dbus.c`；设备 GLib 翻译 `/opt/elden/mobian-rootfs/usr/share/locale/zh_CN/LC_MESSAGES/glib20.mo`。

---

## Summary

**25 s 超时不是 libssc 自旋、不是固件挂起，而是 iio-sensor-proxy 3.9 自身的「Claim 回复延迟到首个测量」设计在 Release 抢跑时的漏洞**：首个客户端的 Claim 把 `GDBusMethodInvocation` 挂进 `sensor_startup_dbus_invocations_delayed[type]`（`src/iio-sensor-proxy.c:529-536`），如果你在首个测量到达前 Release（同 tick），`client_release()` 只调 `driver_set_polling(FALSE)`（`:426-431`）**不排空该数组**，而 SSC 驱动在 close 前已 `g_clear_signal_handler` 断开 `measurement`（`src/drv-ssc-accel.c:120-129`）⇒ 该 invocation 再无任何路径被应答，调用方只能在 GLib 默认 **25 000 ms** 客户端超时后收到 `G_IO_ERROR_TIMED_OUT`（`已到超时限制`）；滞留项会在**下一次**首测量到达时被 `maybe_notify_sensor_startup_finished()`（`:828-846`）一次性抢答——这就是「迟到成功回调」。

**已在设备上正向复现（独立于 phosh）**：当 accelerometer 无其他客户端时，同 tick `Claim`+`Release` 后 Claim 在 600 ms 观测窗内**无任何回复**，而 2.4 s 后一次干净 Claim 在同一毫秒把堆积的 3 条 Claim invocation **一起回成功**——与 phosh 日志里「3 次 +25 s 超时 + 4 次迟到 stale」的计数完全同构。

**不属于 #437/#441**：那两条都发生在**发现/启动窗口**（`driver_type_exists()==FALSE` 幽灵 claim；或启动 discovery 重入时 delayed 数组/device 为 NULL → 断言/自旋/SEGV）。本次是**稳态**、`driver_type_exists()==TRUE`、`DEVICE_FOR_TYPE()` 非空、无断言、无自旋、CPU 正常，纯「一帧应答丢失」。两者**同源机制**（同一 `sensor_startup_dbus_invocations_delayed` 数组，来自 commit `da8bee3`「Delay DBus notifying and method returning until first measurement」，3.6 起引入）。**上游 issue 库中未检索到对应条目**；仓内 3.9-3elden/3.9-4elden 补丁与上游 `!415` **都不修这条路径**（源码阅读结论，未实测）。

---

## Findings

1. **Claim 回复被延迟到首个测量（根因前半）** — `3.9:src/iio-sensor-proxy.c:529-536`：
   `if (g_hash_table_size (ht) == 1) { /* Return the dbus invocation only after we receive the first reading ... */ g_ptr_array_add (data->sensor_startup_dbus_invocations_delayed[driver_type], invocation); driver_set_polling (sensor_device, TRUE); }`
   引入提交 `da8bee3e9e98eb3590a28f005522cab7f6e53cd9`（Jonas Dreßler，2024-07-04）「drivers: Delay DBus notifying and method returning until first measurement」，`git tag --contains da8bee3` = `3.6…3.9`（含 `master`）。
   **Sources:** `/tmp/iio-fdo` `git show 3.9:src/iio-sensor-proxy.c`、`git log -1 da8bee3`。**Support:** direct evidence。**Confidence:** high。

2. **Release 路径不排空延迟数组（根因后半，缺失清理）** — `client_release()` `:418-431` 只做 `g_hash_table_remove(ht, sender)` + `if (driver_type_exists(...) && g_hash_table_size(ht)==0) driver_set_polling(sensor_device, FALSE);`，**没有任何对 `sensor_startup_dbus_invocations_delayed[driver_type]` 的排空/报错**。该数组在全文件只有两处被排空：`maybe_notify_sensor_startup_finished()`（`:828-846`，由 `accel/light/compass/proximity_changed_func` 在 `:892/:921/:947/:975` 调用）与 udev remove 路径（`:1060-1076`，回 `G_DBUS_ERROR_FAILED "Sensor removed while waiting for it to start up"`）。
   **Sources:** 同上。**Support:** direct evidence。**Confidence:** high。

3. **SSC 驱动「Release 后不再有测量」使滞留成为永久** — `3.9:src/drv-ssc-accel.c:120-129`（其它 SSC 传感器同构）：`set_polling(FALSE)` 先 `g_clear_signal_handler (&drv_data->measurement_id, ...)` 再 `ssc_sensor_accelerometer_close_sync(...)` ⇒ Release 一旦被处理，本次启动**不可能**再送 `measurement` 回调 ⇒ `maybe_notify_sensor_startup_finished()` 不会被触发。`set_polling(TRUE)` 的 `ssc_sensor_accelerometer_open_sync()`（`:116`）会阻塞并泵默认 GMainContext（libssc `ssc_common_wait_sync_context`，v0.4.4 `src/libssc-common.c:52-60`），因此「同 tick 的 Release 会在 open_sync 泵 context 期间被派发」正是这个竞态的入口：谁（首个测量 vs Release）先被派发决定成败。
   **Sources:** `/tmp/iio-fdo` `3.9:src/drv-ssc-accel.c`；`/tmp/b34-fix/libssc044` `v0.4.4:src/libssc-common.c`。**Support:** direct evidence（源码）+ researcher inference（精度：同 tick 的先后由派发顺序决定，本轮未在设备上直接观测派发序）。**Confidence:** high（源码）/ medium（派发序解释）。

4. **25 s 与错误文本都是 GLib 客户端侧** — phosh 的调用无超时参数：`build/src/dbus/iio-sensor-proxy-dbus.c:1103-1118` `g_dbus_proxy_call(..., G_DBUS_CALL_FLAGS_NONE, -1, cancellable, ...)`（`-1` = GLib 默认 25 000 ms）。日志中的 `已到超时限制` 即 GLib `"Timeout was reached"`（`G_IO_ERROR_TIMED_OUT`）的 zh_CN 译文（`/opt/elden/mobian-rootfs/usr/share/locale/zh_CN/LC_MESSAGES/glib20.mo` 实测）。
   **Sources:** 该 dbus 生成文件；glib20.mo；日志时间戳（见 5）。**Support:** direct evidence。**Confidence:** high。

5. **journal 时间戳逐条闭合（7 次非正常 claim = 3 Failed + 4 stale）** — 日志 `phosh/reports/artifacts/phosh-2018-device-test-20261224/rotation-journal.txt`：

   | claim 发送 | 结果 | 差值 |
   |---|---|---|
   | 10:47:57.011189 | `Failed to claim accelerometer: 已到超时限制` @ 10:48:22.013474 | **+25.002 s** |
   | 10:48:01.089772 | `Failed ...` @ 10:48:26.090825 | **+25.001 s** |
   | 10:51:06.315571 | `Failed ...` @ 10:51:31.759207 | **+25.444 s** |
   | 10:50:15.295179 | `Ignoring stale claim result` @ 10:50:15.328070 | +33 ms（迟到成功） |
   | 10:51:10.084380 | `Ignoring stale claim result` @ 10:51:31.769924 | +21.69 s（迟到成功） |
   | 10:51:27.758928 | `Ignoring stale claim result` @ 10:51:31.769954 | +4.01 s（迟到成功） |
   | 10:51:31.746898 | `Ignoring stale claim result` @ 10:51:31.769972 | +23 ms（迟到成功） |

   计数：`Claiming accelerometer: 1` 共 20 次（报告 §2 已记），其中正常 `Claimed accelerometer` 13 次 + 3 Failed + 4 stale = 20 ✓；`failed_claim=3` 与报告 §3 一致 ✓。
   **10:51:31.769 三条 stale 同时到达** 正是第 2 条描述的「一次性抢答」：`10:51:31.746` 的重新 claim 触发 `driver_set_polling(TRUE)` → 首个测量到达 → `maybe_notify_sensor_startup_finished()` 用 `g_ptr_array_steal` 取走数组里**堆积的 3 条**（来自 10:51:10 / 10:51:27 / 10:51:31）逐一 `return_value`（第 4 条 10:51:06 的已在 31.759 超时完成，GDBus 侧丢弃）。
   `10:51:31.759` 比「+25 s」晚 0.44 s 的解释（**researcher inference**）：该轮注入用 `gdb attach` 冻结 phosh 主循环，每次 attach→调用→detach ≈ 0.55 s（T7d sample2 标记 10:51:31.190 → 首条 phosh 日志 10:51:31.746）；到期定时器在恢复后才触发，故与同一冻结窗口内新发的 claim（31.746）几乎同时出现。
   **Sources:** `rotation-journal.txt` 第 96/97/122/143-147 行 + 上下文；`phosh-2018-intent-device-test-20261224.md` §2 #9。**Support:** direct evidence（时间戳/计数）+ inference（0.44 s 偏移的成因）。**Confidence:** high（机制闭合）/ medium（偏移成因）。

6. **对照：`10:50:30.174` 那次 claim 正常（+10 ms `Claimed`）** — 证明这是**竞态胜负**而非确定性失败：首个测量先被派发就回成功，Release 先被派发就滞留。**Sources:** 同 5（日志第 130-135 行）。**Support:** direct evidence。**Confidence:** high。

7. **与上游 #437/#441 的关系：不同缺陷、同源机制；且非 libssc/固件** —

   | 维度 | #437 | #441 | 本次（25 s） |
   |---|---|---|---|
   | 时机 | 代理启动 discovery 前（`driver_type_exists()==FALSE`） | 启动 discovery 期间（`driver_type_exists()` 已 TRUE、`sensor_startup_dbus_invocations_delayed[type]` / `DEVICE_FOR_TYPE()` 为 NULL） | **稳态**（驱动/设备均在位，仅 `clients` 1→0） |
   | 症状 | Claim 回成功但永不启动轮询（幽灵 claim） | `assertion 'rarray' failed` / `assertion 'sensor_device' failed` / 单核 100% 自旋 / SEGV | **Claim 无应答**，客户端 25 s 超时；下次首测量时迟到成功 |
   | 上游 | open（2026-08-12，仅附 patch 无 MR） | open（2026-12-15，仅 issue 附件） | **无对应 issue**（本轮检索 `claim/timeout/hang/delayed/first reading/25` 等关键词，issues 与 MR 均无匹配） |
   | 共同点 | 都落在 `sensor_startup_dbus_invocations_delayed[]` 这条「延迟应答」机制上（`da8bee3`，3.6 起） | 同 | 同 |

   旁证（排除 libssc 自旋/固件挂起）：同一轮测试结束时 iio `user+sys 2 ticks / 5 s = 0.4% 单核`、无自旋、`assertion rarray/sensor_device` 命中 0、无 coredump、PID 存活（报告 §3）；libssc 自旋/挂起的签名是 100% 单核 + SIGTERM 无效 + 握手无回复（历史 `iio-b34-*` 报告），与「只有 Claim 这一帧没回、进程照常处理后续请求」完全不同。
   **Sources:** `phosh/reports/iio-437-441-libssc-background-20261224.md` §1/§2；GitLab API issues 437/441（本轮复核仍 open）、search 结果；`iio-b34-history-research-20261221.md`；测试报告 §3。**Support:** direct evidence（状态/源码/指标）+ interpretation（分类）。**Confidence:** high。

8. **仓内补丁与上游 `!415` 都不修这条路径**（源码阅读）—
   - `kernel/sensors/patches/iio-sensor-proxy-20261128/0001-claim-race-defer-Claim-until-discovery-finished.patch`：只在 `!driver_type_exists()` 分支引入 `pending_claims[]`；稳态仍走原 `sensor_startup_dbus_invocations_delayed[]` 加 `driver_set_polling(TRUE)`（patch 第 213 行附近），其 Release 分支只多 `pending_claim_remove(...)`（只清 pending 队列），**`client_release()` 的稳态排空仍然缺失**。
   - `...-v2/0002-main-claim-during-driver-open.patch`：只加 NULL 判空 + 补轮询，同样不排空。
   - 上游 `!415`（open、approved、pipeline failed，未合并）：`setup_sensors()` 移到 `setup_dbus()` 之前，不动 release 路径。
   ⇒ **即使部署 3.9-3elden/3.9-4elden 或上游合并 !415，这个 25 s 迟到仍会发生**（推断，未实测）。
   **Sources:** 两份 patch 全文；`iio-437-441-libssc-background-20261224.md` §1.5/§1.9。**Support:** direct evidence（patch 内容）+ researcher inference（结论）。**Confidence:** high / medium。

9. **设备侧负结果（phosh 持 claim 时）— 说明前置条件** — 设备在机基线核对：`iio-sensor-proxy 3.9-1`、`libssc2 0.4.4-2.1`、`/usr/libexec/iio-sensor-proxy` sha256 `dbe9ee03…69e6`（= 原版 3.9-1，与合同报告一致）。
   用 Python(Gio) 客户端在 **accelerometer** 上做了 3 轮（脚本 `/tmp/iio-claim-race-exp{,2,3}.py`，经 `device/scripts/device-ctl put` + `ssh`，均 `timeout` 包裹）：
   - exp1/exp3：control Claim 1.8–3.0 ms、同 tick Claim+Release 后 Claim 回复 2.3–8.2 ms **都收到了**；
   - exp2（gap 0/0/0.2/0.5/1/2 ms 共 6 样本）：全部 `claim ok`，无一滞留；
   - 结果 = **在该状态下未复现**。
   解释（**researcher inference**）：stock phosh 常态**自己持有** accelerometer claim（`build-phosh-upstream/phosh/src/rotation-manager.c:294-311` `claim_or_release_accelerometer()`：未 blank、未 orientation-lock、mode=SENSOR ⇒ claim；`:228-238` `on_has_accelerometer_changed()` 默认置 SENSOR）。此时外部客户端的 Claim 命中 `handle_generic_method_call` 的「size != 1」分支（`3.9:src/iio-sensor-proxy.c:537-546`，**立即回成功、不进 delayed 数组**），不可能出现延迟/滞留。这也解释了为何 phosh P0 测试能命中：那一轮 phosh 自己在 suggest/blank/lock 间切换，是**唯一**客户端。
   **Sources:** 本轮设备命令输出；`build-phosh-upstream/phosh/src/rotation-manager.c`。**Support:** direct evidence（读数）/ inference（为何负）。**Confidence:** high（推断已被第 10 条正向实验证实）。

10. **设备侧正向复现（确定性，独立于 phosh）** — 16:42 起设备锁一度被 `hexagonrpc-pr31` 会话占用（`device-lock.sh --status` BUSY，等锁 rc=124，按纪律不抢锁）；16:55 锁释放后设备**刚重启 3 min、phosh 不在运行**（`ps -eo comm | grep -x phosh` 无输出，iio-sensor-prox pid 925 存活）⇒ accelerometer **无任何客户端**，我们的 Claim 是首个客户端。同一脚本 `iio-claim-race-exp3.py Accelerometer` 的实测（`device-lock.sh -w 60 bash -c 'device-ctl put … && device-ctl ssh …'`，日志 `/tmp/run4.out`）：

    | 步骤 | 读数 |
    |---|---|
    | warmup Claim（单独） | reply OK，**+3.0 ms**（延迟应答路径，首测量到达） |
    | sample 1/2/3：同 tick `Claim` 后 0.1–0.2 ms 发 `Release` | 只有 `sN-release reply OK`（+14.5/+14.3/+14.4 ms）；**`sN-claim` 在 600 ms 观测窗内一直没有回复** |
    | drain：2.4 s 后一次干净 `Claim` | **`s1/s2/s3-claim reply OK` 三条同一毫秒（2451.7/2451.8/2451.8 ms）一起到达**，与 `drain-claim reply OK`（2451.9）同批 |

   ⇒ 完全复现 Finding 1–3 的模型：① 首客户端 Claim 进 delayed 数组；② 同 tick Release 关掉 driver（且已断 `measurement`）→ 该 invocation 无人应答；③ **下一次首测量到达时 `maybe_notify_sensor_startup_finished()` 把堆积的 3 条 invocation 一次性 `g_ptr_array_steal` 抢答**（= 日志里的 4 次 `Ignoring stale claim result`）；④ 若期间没有新 claim（phosh 那 3 次），客户端就只能在 GLib 默认 25 s 后超时。实验后 iio 仍为同一 pid（925，未重启/无断言/无 core）、传感器已 `drain-release` 归还；设备 /tmp 临时脚本已删。

   ```text
   [    2.6] warmup control claim
   [    3.1] warm-claim sent
   [    6.1] warm-claim reply OK          # 首客户端：延迟到首个测量，+3.0 ms
   [  303.7] warm-release sent
   [  311.6] warm-release reply OK
   [  605.0] --- sample 1
   [  605.1] s1-claim sent
   [  605.2] s1-release sent             # 同 tick
   [  605.2] both sent
   [  619.8] s1-release reply OK         # +14.6 ms；s1-claim 600 ms 内无回复
   [ 1206.4] --- sample 2
   [ 1206.7] s2-claim sent
   [ 1206.8] s2-release sent
   [ 1221.1] s2-release reply OK
   [ 1807.6] --- sample 3
   [ 1807.8] s3-claim sent
   [ 1807.9] s3-release sent
   [ 1822.3] s3-release reply OK
   [ 2408.9] --- drain: clean claim
   [ 2409.2] drain-claim sent
   [ 2451.7] s1-claim reply OK          # 堆积的 3 条被 maybe_notify 同毫秒抢答
   [ 2451.8] s2-claim reply OK
   [ 2451.8] s3-claim reply OK
   [ 2451.9] drain-claim reply OK
   [ 3010.6] drain-release sent
   [ 3019.8] drain-release reply OK
   [ 3311.6] done
   ```
   **Sources:** 本轮设备输出 `/tmp/run4.out`；`rotation-journal.txt`；`3.9:src/iio-sensor-proxy.c:828-846`。**Support:** direct evidence。**Confidence:** high。

---

## Contradictions

1. **「回复挂到 25 s 超时」与「迟到成功回调」看似矛盾 → 实为不同 claim 调用（已被设备正向实验证实：超时那次与迟到那次是不同调用）**：超时的 3 次（57.011 / 01.089 / 06.315）与迟到成功的 4 次（15.295 / 10.084 / 27.758 / 31.746）是**不同**调用，计数闭合（20 = 13 Claimed + 3 Failed + 4 stale，见 Finding 5）。报告 §2 #9 把这句写成「迟到成功回调共 4 次」，若读成「超时那次又成功了」会误解；记录为**表述歧义，非数据矛盾**。
2. **报告 §2 #9 写「另 4 次极速 queue（gdb 同 tick 调 Claim+Release）出现 iio Claim 回复挂起至 25 s 超时」**，而实际全轮 `failed_claim=3`（日志只有 3 条 Failed，§3 也写 3）—— 数量应为 3。**以日志为准**。
3. **「#437/#441 家族」这个提法容易混**：背景报告自己已说明两者是「两个不同窗口、同一类病根」；本次是**第三个**窗口（稳态首个客户端 claim+release 竞态），不应写成同一个 defect id。
4. 背景报告 §1.6 提到「在机 3.9-1 而非 3.9-3elden」的版本史矛盾——本轮只读核对确认**当前在机 = 原版 3.9-1（sha `dbe9ee03…69e6`）**，与合同报告/历史报告一致，无新增矛盾。

---

## Missing evidence

- **没有等到 25 s 整段超时**：正向复现（Finding 10）里我们在滞留 1.8 s 后就发了 drain claim 把数组抢答排空；「若无人再 claim 则 25 s 超时」由 phosh 日志的两次 +25.002/+25.001 s 佐证，未在独立客户端上原样等 25 s。
- 正向复现只做了 accelerometer 与 1 个客户端形态（Gio python，同一连接、同 tick 两帧）；其它传感器（light/proximity/compass）与「不同 sender」组合未测。
- **3.9-4elden / 3.9-3elden 是否仍有该缺陷**：结论来自 patch 文本阅读（Finding 8），未部署、未跑。
- **0.44 s 偏移的成因**（gdb 冻结）为推断，未采集 phosh 主循环停顿的直接证据。
- **退出原因未取证**：无法读设备 journal（`device-ctl ssh journalctl` 本轮返回空），故只有 phosh 端 172 行日志、无 iio 端 debug。
- 未做 QEMU/umockdev 级离线复现（需要装 umockdev 等宿主包 = 需权限，未申请）。
- 未核对 phosh 之外是否还有别的工具（gsd 等）也在 claim 传感器。

---

## Sources

- Kept: `/tmp/iio-fdo` tag `3.9` `src/iio-sensor-proxy.c`（`:418-431` client_release、`:529-546` Claim 延迟应答、`:828-846` maybe_notify、`:892/921/947/975` 调用点、`:1060-1076` remove 报错）— 根因逐行证据。https://gitlab.freedesktop.org/hadess/iio-sensor-proxy
- Kept: `/tmp/iio-fdo` commit `da8bee3`（3.6 引入延迟应答）— 引入点与版本范围。`git tag --contains da8bee3` = 3.6…3.9。
- Kept: `/tmp/iio-fdo` `3.9:src/drv-ssc-accel.c:102-131` — close 前断开 measurement（滞留永久化）。
- Kept: `phosh/reports/artifacts/phosh-2018-device-test-20261224/rotation-journal.txt` — 时间戳闭合（20/13/3/4）。
- Kept: `/opt/elden/arm64-sid/build-phosh-fork/build/src/dbus/iio-sensor-proxy-dbus.c:1103-1118`（timeout −1）；`src/rotation-manager.c:253-306/362-386`（serial/stale 逻辑）。
- Kept: `/opt/elden/mobian-rootfs/usr/share/locale/zh_CN/LC_MESSAGES/glib20.mo` — `Timeout was reached`→`已到超时限制`。
- Kept: `/opt/elden/arm64-sid/build-phosh-upstream/phosh/src/rotation-manager.c:294-311` — stock phosh 常态持 accel claim（解释负结果）。
- Kept: GitLab API `projects/5287/issues?search=…`（claim/timeout/hang/first reading/25 等）— 无对应上游 issue；`issues/437`、`issues/441` 仍 open。
- Kept: `kernel/sensors/patches/iio-sensor-proxy-20261128/{0001-*.patch, SENT-441.md}`、`...-v2/0002-*.patch` — 现有补丁不覆盖该路径。
- Kept: `phosh/reports/iio-437-441-libssc-background-20261224.md`、`phosh/reports/iio-sensor-proxy-contract-20261224.md`、`phosh/reports/phosh-2018-intent-device-test-20261224.md`。
- Kept: 本轮设备读数：`dpkg-query -W iio-sensor-proxy libssc2`（3.9-1 / 0.4.4-2.1）、`sha256sum /usr/libexec/iio-sensor-proxy`（`dbe9ee03…69e6`）、`device-lock.sh --status`（BUSY，holder=hexagonrpc-pr31）。
- Rejected/deprioritized: `device/archive/*` 的旧版本清单（与本题无关，版本以本轮实测为准）；`kernel/sensors/reports/iio-b34-*` 只作 libssc 自旋签名对照。

---

## Next steps

1. **（复现已完成，见 Finding 10；以下脚本/判据留作回归）** 若要在 phosh 运行中复现，须先让 accel 变成无主（无 phosh 或 `gsettings` orientation-lock=true），否则会命中 size!=1 的立即回复分支：
   ```sh
   # 设备空闲后（device-ctl 内部 flock，勿裸 ssh）
   device/scripts/device-ctl put /tmp/iio-claim-race-exp3.py /tmp/iio-claim-race-exp3.py --mode 644
   # A) 先临时释放 phosh 的 accel claim（user 级 gsettings，测后恢复）
   device/scripts/device-ctl ssh 'gsettings get org.gnome.desktop.interface orientation-lock'   # 记基线
   # 需要时再切：gsettings set … orientation-lock true  →  phosh 会 Release accelerometer
   # B) 跑同 tick 竞态（Claim 应在无回复状态下停住；随后一次干净 Claim 让 stale 回复几 ms 内回来）
   device/scripts/device-ctl ssh 'python3 /tmp/iio-claim-race-exp3.py Accelerometer'
   # C) 恢复：gsettings set … orientation-lock <基线>；并核对 AccelerometerOrientation 可读
   ```
   判据：**出现 `claim reply ERR(Timeout was reached)` 或 >1 s 无回复，且下一次 claim 触发 2–3 条迟到 ok** ⇒ 机制确认；若全部 <20 ms 回落，则应改用 Compass（object `/net/hadess/SensorProxy/Compass`，iface `net.hadess.SensorProxy.Compass`，`ClaimCompass/ReleaseCompass`，需给脚本加第 3 参数支持）再试。
2. **（若上游化，另立 upstream-gate）** 可提一条 iio-sensor-proxy issue：*"Claim() reply is never sent when the last client releases before the first measurement"*。证据：`3.9:src/iio-sensor-proxy.c:418-431/529-546/828-846`、`drv-ssc-accel.c:120-129`、引入点 `da8bee3`、本次日志计数闭合。修法方向极简：`client_release()` 在 `g_hash_table_size(ht)==0` 时 `g_ptr_array_steal` 该类型 delayed 数组并对每个 invocation `return_error(G_DBUS_ERROR_FAILED, …)`（与 udev remove 路径 `:1060-1076` 同构），或回成功（语义需上游裁）。**本轮不发言**（SENT-441.md 已裁定；且按 AGENTS 须先 users 复核）。
3. **phosh 侧**：无需改动——`serial` + `desired_claim` + `weakref` 已正确把超时与迟到结果都处理掉、且 `failed_claim` 时把 `desired_claim` 复位（`rotation-manager.c:277-282`），本轮日志证实状态无泄漏（`claimed=0 desired=0`）。仅需记录：这是 iio 侧隐藏缺陷，极端竞态下 Claim 要白等 25 s；若后续 phosh 引入更高频的 claim/release（如亮屏锁屏 release），命中概率会上升（未定量）。
4. **不要**把此条并进 #437/#441 的叙述里；内部文档口径：「3.9-1 稳态下首个客户端的 Claim+Release 同 tick 竞态会丢失 Claim 应答（GLib 25 s 超时 + 下次首测量抢答），与 #437/#441 同源（`sensor_startup_dbus_invocations_delayed`，`da8bee3`）但为独立缺陷，上游无对应 issue，仓内 0001/v2-0002 与 !415 均不修」。

---

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "本文件即交付：给出 25 s 超时的源码级定位（3.9:src/iio-sensor-proxy.c:418-431/529-546/828-846、drv-ssc-accel.c:120-129、da8bee3 引入点）、journal 时间戳闭合（20 claim = 13 Claimed + 3 Failed + 4 stale，两次 +25.002/+25.001 s）、**以及独立于 phosh 的设备正向复现（无主 accel 上同 tick Claim+Release → Claim 无回复 600 ms；后续干净 Claim 同一毫秒抢答 3 条 pending invocation）**；并给出归类结论（非 #437/#441，无上游 issue）。",
      "notes": "只读调查：未改代码/包/配置，未发上游；设备访问全部经 device/scripts/device-ctl（内部 flock）。"
    },
    {
      "id": "manual-notes",
      "status": "satisfied",
      "evidence": "manualNotes 见下（输出路径按 Output 契约写入 task-3.md，未写入任务文本里的 phosh/reports/ 路径）。"
    },
    {
      "id": "residual-risks",
      "status": "satisfied",
      "evidence": "residualRisks 见下。"
    }
  ],
  "changedFiles": [],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "git -C /tmp/iio-fdo show 3.9:src/iio-sensor-proxy.c | grep -n 'sensor_startup_dbus_invocations_delayed|driver_set_polling'",
      "result": "passed",
      "summary": "定位 529-546 延迟应答、418-431 client_release 不排空、828-846 maybe_notify（仅 4 个 *_changed_func 与 udev remove 1060-1076 排空）"
    },
    {
      "command": "git -C /tmp/iio-fdo log -1 da8bee3; git tag --contains da8bee3",
      "result": "passed",
      "summary": "延迟应答由 da8bee3（Jonas Dreßler 2024-07-04）引入，3.6…3.9 及 master 均含"
    },
    {
      "command": "git -C /tmp/iio-fdo show 3.9:src/drv-ssc-accel.c | grep -n ssc_accelerometer_set_polling -A 40",
      "result": "passed",
      "summary": "set_polling(FALSE) 在 close_sync 之前 g_clear_signal_handler（125 行）⇒ Release 后不会有 measurement"
    },
    {
      "command": "grep -n 'g_dbus_proxy_call' /opt/elden/arm64-sid/build-phosh-fork/build/src/dbus/iio-sensor-proxy-dbus.c + rotation-manager.c 253-386",
      "result": "passed",
      "summary": "timeout=-1（GLib 默认 25 s）；serial 比较与 failed 时 desired_claim 复位"
    },
    {
      "command": "msgunfmt /opt/elden/mobian-rootfs/usr/share/locale/zh_CN/LC_MESSAGES/glib20.mo | grep -n 已到超时限制",
      "result": "passed",
      "summary": "「已到超时限制」= GLib 'Timeout was reached'（G_IO_ERROR_TIMED_OUT，客户端侧）"
    },
    {
      "command": "curl 'https://gitlab.freedesktop.org/api/v4/projects/5287/issues?search=<claim|timeout|hang|delayed|first reading|25>&state=all'",
      "result": "passed",
      "summary": "无对应上游 issue；437/441 仍 open；!415 未合并（沿用前轮读数）"
    },
    {
      "command": "device/scripts/device-ctl ssh 'dpkg-query -W iio-sensor-proxy libssc2; sha256sum /usr/libexec/iio-sensor-proxy'",
      "result": "passed",
      "summary": "设备 = iio-sensor-proxy 3.9-1 / libssc2 0.4.4-2.1，bin sha256 dbe9ee03…69e6（原版）"
    },
    {
      "command": "device/scripts/device-ctl put + ssh 'python3 /tmp/iio-claim-race-exp{,2,3}.py Accelerometer'（phosh 在运行）",
      "result": "not-run",
      "summary": "3 轮外部客户端同 tick Claim+Release 均未复现 25 s（claim 回复 1.8–10.5 ms）；归因=stock phosh 已持 accel claim ⇒ 命中 size!=1 立即回复分支（推断，已被下一项证实）"
    },
    {
      "command": "device/scripts/device-lock.sh -w 60 bash -c 'device/scripts/device-ctl put /tmp/iio-claim-race-exp3.py /tmp/iio-claim-race-exp3.py --mode 644 && device/scripts/device-ctl ssh \"cd /tmp && timeout 60 python3 /tmp/iio-claim-race-exp3.py Accelerometer\"'（设备重启后 phosh 未运行、accel 无客户端）",
      "result": "passed",
      "summary": "正向复现：s1/s2/s3 同 tick Claim+Release 后 Claim 600 ms 无回复（只有 release reply +14.5 ms）；2.4 s 后 drain Claim 在 2451.7/2451.8/2451.8 ms 同时抢答 3 条 sN-claim"
    },
    {
      "command": "device/scripts/device-ctl ssh 'ps -eo pid,comm,etime | grep iio-sensor-prox; rm -f /tmp/iio-claim-race-exp*.py …'",
      "result": "passed",
      "summary": "实验后 iio 仍为 pid 925（未重启/无断言）、设备临时脚本已删、传感器已 release 归还"
    },
    {
      "command": "device/scripts/device-lock.sh --status",
      "result": "passed",
      "summary": "BUSY，holder pid=939956 run-device-session.sh（hexagonrpc-pr31-malformed-rpc-20261224）"
    }
  ],
  "validationOutput": [
    "journal 计数闭合：Claiming accelerometer:1 = 20 = 13 Claimed + 3 Failed + 4 Ignoring stale claim result（报告 §3 failed_claim=3 一致）。",
    "超时差值：10:47:57.011→10:48:22.013 = +25.002 s；10:48:01.090→10:48:26.091 = +25.001 s；10:51:06.315→10:51:31.759 = +25.444 s（+0.44 s 推断为 gdb attach 冻结 0.55 s 后定时器补发）。",
    "10:51:31.769 三条 stale 同时到达 = 10:51:31.746 的重新 claim 触发首测量，maybe_notify_sensor_startup_finished 用 g_ptr_array_steal 一次性抢答堆积的 3 条 invocation。",
    "设备基线复核：iio-sensor-proxy 3.9-1 sha dbe9ee03…69e6（原版）、libssc2 0.4.4-2.1；测量期间 iio 存活、无断言（前轮报告 CPU 0.4% 单核）。",
    "设备正向复现（/tmp/run4.out，设备重启后 phosh 未运行、accel 无客户端）：warmup claim reply OK +3.0 ms；s1/s2/s3 同 tick Claim+Release → 只有 release reply OK（+14.5/+14.3/+14.4 ms），sN-claim 600 ms 内无回复；drain claim 后 42.5 ms，s1/s2/s3-claim reply OK 同毫秒 2451.7/2451.8/2451.8 ms 一起到达 + drain-claim OK 2451.9。",
    "实验后 iio 同 pid 925 存活（未重启），设备 /tmp 临时件已删，传感器由 drain-release 归还。"
  ],
  "residualRisks": [
    "正向复现里我们在滞留 1.8 s 后就发 drain claim 把数组排空，没有在独立客户端上原样等满 25 s；『无人再 claim 则 25 s 超时』由 phosh 日志的 +25.002/+25.001 s 佐证。",
    "正向复现只覆盖 accelerometer 与单一客户端形态（Gio python 同连接同 tick 两帧）；其它传感器（light/proximity/compass）与多 sender 组合未测。",
    "『0.44 s 偏移 = gdb 冻结导致定时器延迟触发』是 timestamp 推断，未采集 iio 端 debug 直接印证。",
    "『3.9-3elden/3.9-4elden 与上游 !415 仍会命中此缺陷』为 patch 文本阅读推断，未部署/未实测。",
    "正向复现时设备处于另一会话（hexagonrpc-pr31）刚重启后的状态（phosh 未运行、可能 sensorspd 被 disabled）；该状态下的 accel/SSC 行为可能与常态不同（但 Claim/Release 路径与 phosh 在机时一致，不影响机制结论）。"
  ],
  "noStagedFiles": true,
  "diffSummary": "未改仓库代码/配置/包；仅产出本报告（按 Output 契约写到 subagent-artifacts/outputs/433f8a43-.../task-3.md，未写入 phosh/reports/iio-claim-release-25s-20261224.md）。",
  "reviewFindings": [
    "no blockers: 25 s 成因已定位到源码行并给出网络/日志双证据；#437/#441 家族判定给出明确结论（不同缺陷、同源机制）；未证实部分已逐条标注。",
    "attention: 任务文本要求的落盘路径 phosh/reports/iio-claim-release-25s-20261224.md 与 Output 契约（task-3.md 为权威）冲突 ⇒ 只写了 task-3.md；父会话如需入库，原样复制到 phosh/reports/iio-claim-release-25s-20261224.md 即可。",
    "discrepancy: 输入报告 §2 #9 写『另 4 次极速 queue 出现 … 25 s 超时』，实际日志/§3 只有 3 次 Failed（+4 次 stale），已在报告 Contradictions 记录。"
  ],
  "manualNotes": "输出路径遵守 Output 契约（/home/xuqianhui/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/outputs/433f8a43-9d38-45c4-8350-23944b83c25e/task-3.md），未写 phosh/reports/iio-claim-release-25s-20261224.md。核心结论：25 s 是 GLib 客户端默认超时，因 iio 3.9 首个客户端的 Claim invocation 被挂进 sensor_startup_dbus_invocations_delayed[] 而 client_release() 不排空 + SSC close 前断 measurement ⇒ 永不应答；滞留项在下次首测量被 maybe_notify 抢答（=迟到成功）。不属 #437/#441（同源机制 da8bee3=3.6 引入，但为稳态第三路径），上游无对应 issue，仓内 0001 / v2 0002 与上游 !415 均不修。设备正向复现已完成（无主 accel + 同 tick Claim/Release ⇒ Claim 无回复、后续 claim 同毫秒抢答 3 条）；设备 /tmp 临时件已删、包/配置/代码零改动；taskboard t-20261224-b570a3 已 claim→done（attempt=1）。"
}
```
