# Research: iio-sensor-proxy 上游 #437/#441 与 libssc 0.4.4 同步等待 — 背景、仓内补丁与 phosh Claim/Release 交互

- 日期：2026-12-24（CST）
- 边界：只读调查 + 本地报告；未改代码、未访问设备、未对外发言（本轮设备/网络均只读，且**未做任何设备读写**，设备结论全部引自仓内既有报告与合同报告）。
- 证据材料：`/tmp/iio-fdo`（tag `3.9` = `0085ddf8ecb173a1c5fcf2344aa40e561125354f`，`master` = `ca0d5b0`）、`/tmp/b34-fix/libssc044`（`v0.4.4` = `0cf77b9` + 本仓 3 枚补丁，HEAD `f767855`）、`phosh/reports/iio-sensor-proxy-contract-20261224.md`、`kernel/sensors/patches/{iio-sensor-proxy-20261128,iio-sensor-proxy-20261128-v2,libssc-20261221}`、`kernel/sensors/reports/iio-b34-*.md`、`phosh/patches/phosh-reclaim-20261128/`、`kernel/cache/build/phosh-fork-1156439-r59/src/rotation-manager.c`（`aed8d78`，!2018 分支）。
- 本轮只读网络查证：GitLab API（projects/5287 issues 437/441、merge_requests 415/408 及 changes/approvals）、codeberg API（DylanVanAssche/libssc issues 129/130/133、tags、main 分支 `src/libssc-common.c`）、sources.debian.org（iio-sensor-proxy / libssc 各 suite 版本）。GitLab 匿名 `/notes` 返回 401，未能复核评论，沿用仓内 `SENT-441.md` 保存的原文。

---

## Summary

1. **#437（早 claim 幽灵 claim，open）与 #441（SSC 启动期 Claim 重入 → 断言/自旋/SEGV，open）是两个不同窗口、同一类病根**（D-Bus name 先于 discovery/驱动 open 暴露）；两者在设备在机 `iio-sensor-proxy 3.9-1` 上**均未修**，仓内分别有 `0001-claim-race-defer-...` 与 `v2/0002-main-claim-during-driver-open` 补丁，但**都未部署**；上游只有 open 的 `!415`（已 approved、CI red、Fixes #437，未合并）和 #441 的附件补丁（无 MR）。
2. **libssc 0.4.4 的同步等待（`ssc_common_wait_sync_context`，`v0.4.4` 源码 `src/libssc-common.c:52-60`）用 `g_main_context_iteration(default, FALSE)` 无超时死循环 → 单核 100% 自旋且 SIGTERM 不生效**；每次 phosh Claim/Release 都会经 iio 的 `*_set_polling` 走 `*_open_sync`/`*_close_sync` 进这个循环。仓内 `libssc-20261221` 三枚补丁（UAF / GError / FALSE→TRUE）已交叉编过但**未部署**；影响设备包 **`libssc2 0.4.4-2.1`**（forky/sid 唯一版本），且**上游 main 仍保留 `FALSE`**（#133 并未改这个循环）。
3. **phosh 只能缩短/收敛 Claim 生命周期来规避，不能消除**：不要做占空比周期 Claim/Release、不要常驻 claim；另发现 phosh !2018 自身有一个**在飞 claim 不能被 release 的记账竞态**（`self->claimed` 只在首读数回调里置 TRUE），会放大启动/亮屏瞬间的 claim 窗口风险；启动竞态、libssc 自旋/SEGV、NULL-GError 只能等上游或部署补丁。

---

## Findings

### 1. #437：启动期早 Claim 变成「幽灵 claim」（客户端以为已 claim，硬件从未启动）

1. **上游 issue 状态**：`[patch] Fix for race condition affecting SSC-backed sensors and early sensor claims`，author `danieloneill`，created 2026-08-12T12:13Z，**state=opened**，updated 2026-08-16；链接 https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/437 。issue 正文的修法 = 「initial discovery 为已有订阅者的类型启动轮询（与既有 hotplug 行为一致）」，**仅附 patch 文本，无关联 MR**。**Sources:** GitLab API `GET /projects/5287/issues/437`（本轮，落 `/tmp/iio-issue-437.json`）。**Support:** direct evidence。**Confidence:** high。

2. **现象与复现条件（#437）**：代理启动后、`find_sensors()` 完成前到达的 `Claim*()` 被记入 `clients[]` 并**立即返回成功**，但传感器从未 `driver_set_polling(TRUE)`；之后同一 sender 再 claim 命中 `Sender '...' already claimed device, no-op`，客户端不重试 ⇒ `LightLevel`/`AccelerometerOrientation` 整生命周期停在缓存值（`0` / `undefined`）。触发只需 `systemctl restart iio-sensor-proxy` 后在 discovery 窗口内 claim，或开机时客户端比 discovery 快。**Sources:** `git -C /tmp/iio-fdo show 3.9:src/iio-sensor-proxy.c`：516-523 先 `g_bus_watch_name_on_connection` + `g_hash_table_insert(ht, sender, ...)`，525-550 才 `if (driver_type_exists(...)) { ... driver_set_polling(sensor_device, TRUE); } else { g_dbus_method_invocation_return_value(invocation, NULL); }`（**549 行 = 回成功但不启动**），509-514 = 重复 claim no-op；仓内现场 `device/pitfalls/sessions/603-iio代理重启竞态留下幽灵claim-ALS永不上报.md`（#764）。**Support:** direct evidence（源码行）+ interpretation（复现窗口）。**Confidence:** high。

3. **根因**：`g_bus_own_name` 的 `bus_acquired`（已暴露 D-Bus 对象）先于 `name_acquired`（才 `find_sensors()`）；3.9 已含 MR `!408`（merged 2026-03-02，`c40bedf`，把 `clients[]` 哈希表搬到 `bus_acquired`：见 `3.9:src/iio-sensor-proxy.c:745-747`），但「类型尚未发现」分支（548-550）仍按成功应答。`git merge-base --is-ancestor c40bedf 3.9` = YES。**Sources:** 同 2；GitLab API `GET /projects/5287/merge_requests/408`。**Support:** direct evidence。**Confidence:** high。

4. **仓内补丁**：`kernel/sensors/patches/iio-sensor-proxy-20261128/0001-claim-race-defer-Claim-until-discovery-finished.patch`（+188/−14，`src/iio-sensor-proxy.c`）：新增 `pending_claims[]` + `pending_claim_add/remove/start/fail`，`Claim` 在 `!driver_type_exists()` 时挂起 invocation，discovery 后在 `name_acquired_handler` 末尾 `pending_claims_start()` 转真 claim（并 `driver_set_polling(TRUE)`）；确实不存在则回 `G_DBUS_ERROR_NOT_SUPPORTED`；`Release` / `client_vanished` / 热拔插路径都收敛 pending。产出包 `3.9-3elden`（另含 0002 ALS deadband / 0003 平滑）。**Sources:** 该 patch 全文；`kernel/sensors/patches/iio-sensor-proxy-20261128/README.md`。**Support:** direct evidence。**Confidence:** high。

5. **上游另一修法 `!415`**：`iio-sensor-proxy.c: Fix race condition during boot`（janbrummer），created 2026-08-29，**state=opened、merged_at=None**，description 明写 `Fixes: .../work_items/437`，**approved_by = dylanvanassche（2026-09-28T16:39Z）**；fork 流水线 `1769787` 状态 **failed**（2026-10-18），MR `updated_at` = 2026-12-07。diff（1 文件）：把 `find_sensors()`/`driver_open()` 抽成 `setup_sensors()` 并**移到 `setup_dbus()`/`g_bus_own_name` 之前**，`clients[]` 与 `sensor_startup_dbus_invocations_delayed[]` 在 `main()` 里预建；`send_driver_changed_dbus_event()` 加 `if (!data->connection) return;`。按仓内 `SENT-441.md` 记载，维护者 Dylan 2026-10-18 明确偏好「把 `setup_sensors()` 移到 D-Bus 之前」这个方向。**Sources:** GitLab API `GET /projects/5287/merge_requests/415`、`/415/changes`、`/415/approvals`；`kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md`。**Support:** direct evidence。**Confidence:** high（状态/CI）；medium（"维护者偏好"依赖仓内转述）。**注意**：`!415` 用的是 `setup_sensors()` 在 D-Bus 之前，因此它同时覆盖 #437 与 #441 的窗口；但它把 discovery（含阻塞的 `driver_open`）放到导出总线名之前，可能推迟 name 出现（推断，未实测）。

6. **是否已部署**：**没有（当前设备是原版 3.9-1）**。证据链：`phosh/reports/iio-sensor-proxy-contract-20261224.md`（12-24 设备只读：`iio-sensor-proxy 3.9-1`、二进制 sha256 `dbe9ee03…69e6`、= 原版 3.9-1 非补丁件）；`kernel/sensors/reports/iio-b34-history-research-20261221.md` §R8/§6（12-21 采集包内 bin 同 sha）。`3.9-4elden`（v2，含 #441 修复）仅产出 `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/artifacts/iio-sensor-proxy_3.9-4elden_arm64.deb`（47,472 B，sha256 `8e2017…b8b2`），README 明写「Device deployment was not done」。**Sources:** 上述报告 + v2 README §Verification。**Support:** direct evidence。**Confidence:** high。

### 2. #441：SSC 后端启动 discovery 期间到达的 `Claim()` → 断言 / 自旋 / SEGV

7. **上游 issue 状态**：`SSC backend: Claim() during startup discovery crashes/hangs daemon (NULL delayed array / device)`，author `Duskward`，created 2026-12-15T15:22Z，**state=opened**，updated 2026-12-21T09:13Z（我方 note 3870789 已发出）；维护者 @sicelo 回复「已有多种方案」，补丁**仅在 issue 附件**（作者新账号无法建项目，开不了 MR）。**Sources:** GitLab API `GET /projects/5287/issues/441`；`kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md`（含全文与补丁）。**Support:** direct evidence。**Confidence:** high。

8. **根因（逐行）**：`name_acquired_handler()` 在**同一个 per-type 循环**里 `data->sensor_startup_dbus_invocations_delayed[i] = g_ptr_array_new ();`（`3.9:src/iio-sensor-proxy.c:768`）再调 `driver_open()`（771-772）；SSC 驱动 `driver_open()` 会进 libssc 同步等待（`drv-ssc-proximity.c:40` 的 `ssc_sensor_proximity_close_sync`，以及 `ssc_*_set_polling`），该等待**泵默认 GMainContext** ⇒ 后序类型的 `Claim()` 可被**重入派发**；此时 `driver_type_exists()` 已为真（`find_sensors()` 先跑，762-766），但 `sensor_startup_dbus_invocations_delayed[type]` 为 NULL（`g_ptr_array_add(NULL, ...)` → `assertion 'rarray' failed`，533/541 行；invocation 既不排队也不应答）与 `DEVICE_FOR_TYPE(type)==NULL`（`driver_set_polling(NULL, TRUE)` → `assertion 'sensor_device' failed`，536 行；`client_release` 的 429 行 `driver_set_polling(NULL, FALSE)` 同病）。客户端 `NoReply` 重试 → 反复重入同步等待 → 进程单核自旋或 SEGV，且 SIGTERM 处理不执行。**Sources:** `3.9:src/iio-sensor-proxy.c` 上述行；`/tmp/iio-fdo`；issue 441 正文（`/tmp/iio-issue-441.json`）。**Support:** direct evidence。**Confidence:** high。

9. **仓内补丁**：`kernel/sensors/patches/iio-sensor-proxy-20261128-v2/0002-main-claim-during-driver-open.patch`（1 文件 3 hunks / +19/−3，叠在历史 0001 之上）：`client_release()` 与 Claim 路径对 `DEVICE_FOR_TYPE()` 判空，`driver_open()` 返回后若该类型已有 clients 则补 `driver_set_polling(TRUE)` 以应答被延迟的 invocation；同目录 `0001-ssc-guard-null-error-message.patch` 补 11 处 `error->message` 空判（配合 libssc `GError` 丢失导致的 SEGV 路径）。`SENT-441.md` 记录的结论是：本仓 `v2/0002` 与 issue 附件补丁**功能等价、无独立差异**，因此**不开 MR、不再对外发评论**。**Sources:** `kernel/sensors/reports/iio-b34-fix-analysis-20261221.md` §0（I-2）、`v2/README.md`、`SENT-441.md`。**Support:** direct evidence。**Confidence:** high。

10. **设备侧可见现象（历史，非本轮新测）**：12-20 实例 `signal=11/SEGV`，systemd 记 `3h24m25.853s CPU / 3h24m52.940s wall`（99.8%）；12-21 pid 1628019 `strace -c` 393,021 次 `ppoll`/11.05 s（99.99% syscall 时间），`systemctl restart` 卡 `deactivating` ~84 s 需 SIGKILL；主线程栈 `ppoll ← g_main_context_iteration ← libssc.so.2+0x8314 ← ssc_sensor_proximity_open_sync+0x5c ← iio-sensor-proxy+0xd8a4`（= `drv-ssc-proximity.c:97`，**claim 路径**而非 discovery）；12-21 `iio-b34-audit-active-trigger` 记「空闲 iio 上 `ClaimProximity` ⇒ 100% 单核」确定性复现。**Sources:** `kernel/sensors/reports/iio-b34-history-research-20261221.md` §3/§4；`iio-b34-audit-active-trigger-20261221.md`；`iio-b34-device-run-20261221.md`。**Support:** direct evidence（引自已落盘报告）。**Confidence:** high（数字），medium（12-20 SEGV 唯一归因仍标「未证实」）。

### 3. libssc 0.4.4 同步等待（`ssc_common_wait_sync_context` / `open_sync` / `close_sync`）

11. **缺陷源码（v0.4.4，设备使用的版本）**：`git show v0.4.4:src/libssc-common.c` 第 52-60 行：
    ```c
    void ssc_common_wait_sync_context (SyncContext *ctx) {
        g_mutex_lock (&ctx->mutex);
        while (!ctx->finished) {
            g_mutex_unlock (&ctx->mutex);
            g_main_context_iteration (g_main_context_default (), FALSE);
            g_mutex_lock (&ctx->mutex);
        }
        g_mutex_unlock (&ctx->mutex);
    }
    ```
    `may_block=FALSE` ⇒ 每轮一次 0 超时 `ppoll`；**无超时、无 deadline、不检查 cancellable**（`cancellable` 只是传给异步调用），异步回复永不到达即永久自旋。**Sources:** `/tmp/b34-fix/libssc044` 的 `git show v0.4.4:src/libssc-common.c`。**Support:** direct evidence。**Confidence:** high。

12. **20 个 `*_sync` 包装全部走它**（v0.4.4 行号）：`libssc-sensor-proximity.c` `close_sync`:200（wait:207）、`open_sync`:267（wait:274）、`new_sync`:344；`accelerometer` 160/226/297；`light` 150/218/289；`compass` 187/253/324；`gyroscope`、`magnetometer` 各 3 处；`libssc-client.c` 2 处（428/444）。⇒ **每次 iio Claim/Release 的 SSC 路径都会进这个循环**：iio `drv-ssc-proximity.c:97` 在 `ssc_proximity_set_polling(TRUE)` 里 `ssc_sensor_proximity_open_sync(...)`，`:107` 在 `(FALSE)` 里 `close_sync(...)`（accel/light/compass 同构）。**Sources:** `git show v0.4.4:src/...`；`3.9:src/drv-ssc-proximity.c`。**Support:** direct evidence。**Confidence:** high。

13. **仓内补丁与状态**：`kernel/sensors/patches/libssc-20261221/`：
    - `0001-sensor-fix-use-after-free-on-failed-enable-disable.patch`（`libssc-sensor.c` `g_task_return_error()` 之后才 `g_debug(error->message)` → 真实设备 `SIGSEGV_MAPERR` core + 反汇编 `0x9718 bl g_task_return_error` → `0x9740 bl g_log` + 宿主 ASAN `heap-use-after-free`）；
    - `0002-sensor-propagate-GError-from-open-close-ready.patch`（12 处失败分支 `g_task_return_boolean(task, FALSE)` 丢 `GError` = 上游 **#129**）；
    - `0003-common-block-in-main-context-while-waiting.patch`（**只把 `FALSE` 改 `TRUE`**，不加超时；源码注释解释「提前返回会让栈上 `SyncContext` 被仍在飞的异步回调引用」）。
    状态：三枚可干净 apply 到 pristine `v0.4.4`；trixie arm64 交叉编 rc=0、`tests-no-service` 在 `qemu-aarch64` 下 `ok 1`；**「Not done: installing the rebuilt `libssc.so.2` on the device」「no `.deb` is rebuilt here」**（需 Debian 的 `debian/` 目录按 `0.4.4-2.1` 重建）。`/tmp/b34-fix/libssc044` 的 git 历史 = `0cf77b9 (v0.4.4)` → `8e44741`(0001) → `11ae55d`(0002) → `f767855`(0003)。**Sources:** `libssc-20261221/README.md`；`iio-b34-fix-analysis-20261221.md` §0/§1。**Support:** direct evidence。**Confidence:** high。

14. **上游状态（关键：自旋修复上游也没有）**：libssc 最新 tag 仍 **v0.4.4（2026-06-27）**；`#129`（GError）closed 2026-07-27、`#130`（"Spins iio-sensor-proxy at 100%"）closed 2026-09-03、`#133`（"sensor: End processing when we never get a message"，closes #130）closed 2026-09-09 —— **三者都在 v0.4.4 之后、且未有 release**。本轮直接抓 upstream **main 分支 `src/libssc-common.c`**：`ssc_common_wait_sync_context` **仍是 `g_main_context_iteration (g_main_context_default (), FALSE)`**（无超时）。⇒ **#133 关掉了 #130 但没有改这个等待循环**；我们的 `0003`（`FALSE→TRUE`）是本地修法，不是上游已修。**Sources:** codeberg API `issues/129,130,133`、`tags`；`GET https://codeberg.org/DylanVanAssche/libssc/raw/branch/main/src/libssc-common.c`（落 `/tmp/libssc-common-main.c`，45-60 行）。**Support:** direct evidence。**Confidence:** high。

15. **受影响的设备包**：**`libssc2 0.4.4-2.1`**（`/usr/lib/aarch64-linux-gnu/libssc.so.2`，设备 sha256 `c45bc140…`），同源 `libssc-bin 0.4.4-2.1`（`ssccli`）。`sources.debian.org` 查得 **forky/sid 只有 `0.4.4-2.1`**（iio-sensor-proxy forky/sid = `3.9-1`），即 Debian 侧短期内不会带入 #129/#133。受影响消费者 = 设备 SSC 后端 `iio-sensor-proxy 3.9-1`（udev `ssc-light ssc-compass ssc-accel ssc-proximity`）与 `ssccli`。**Sources:** `phosh/reports/iio-sensor-proxy-contract-20261224.md` §头部；`sources.debian.org/api/src/libssc/`、`/api/src/iio-sensor-proxy/`；`iio-b34-history-research-20261221.md` §4。**Support:** direct evidence。**Confidence:** high。

### 4. 与 phosh Claim/Release 高频切换、代理启动瞬间 claim、锁屏/blank release 的交互

16. **基线事实（决定风险面）**：3.9 的 Claim 按 D-Bus sender 引用计数；**首个 Claim 才 `driver_set_polling(TRUE)`，并把 D-Bus 回复延迟到首个读数**（`3.9:src/iio-sensor-proxy.c:529-536`）；**最后一个 Release 才关硬件**；daemon **不感知 blank/锁屏/suspend**（contract 报告 §2.3 已核 `src/` 与 service unit 无 logind 逻辑）。⇒ 在 SSC 后端上，**phosh 每次 blank↔unblank 或 lock↔unlock 的 claim/release 都对应一次 `open_sync`+`close_sync`（两次 libssc 同步等待）**，即每次都是一次 3.9-1 未修的竞态/挂起暴露机会。**Sources:** `phosh/reports/iio-sensor-proxy-contract-20261224.md` §2.1/§2.3；`3.9:src/iio-sensor-proxy.c:426-430, 509-550`。**Support:** direct evidence + interpretation。**Confidence:** high。

17. **phosh 现有策略（!2018 / `aed8d78`）**：`claim_or_release_accelerometer()`（`kernel/cache/build/phosh-fork-1156439-r59/src/rotation-manager.c:385-405`）：`PHOSH_STATE_BLANKED`（390）、`orientation_locked`（394）、`mode == OFF`（398）任一成立即 Release；`on_shell_state_changed()`（:407-439）只在 blank 位变化时调用它。亮屏锁屏（`PHOSH_STATE_LOCKED` 且未 blank）**不释放**。**Sources:** 该文件 + contract 报告 §4.1。**Support:** direct evidence。**Confidence:** high。

18. **（新发现，phosh 侧代码级）在飞 Claim 无法被 Release 的记账竞态**：`phosh_rotation_manager_claim_accelerometer()`（:281-306）与 `claim_or_release_accelerometer()`（:401）都用 `if (claim == self->claimed) return;` 做去重，但 `self->claimed = TRUE` **只在异步回复回调** `on_accelerometer_claimed()` 里置位（:253）；而 iio 把 Claim 回复**延迟到首个读数**（3.9 `:530-536`，SSC on-change/固件首包可能显著晚于调用）。因此在飞期间 `claimed==FALSE`：此刻 blank 到来 → `claim_or_release_accelerometer()` 算出 `claim=FALSE`，`FALSE==FALSE` → **直接 return，不去 Release**；随后回调把 `claimed=TRUE`、且不做「当前是否仍应持有」的再判断（:252-255）。**结果：blank 之后传感器仍被持有**，直到下一次 shell 状态变化才纠正。**Sources:** `rotation-manager.c:231-256, 281-306, 385-405`。**Support:** 代码阅读 ⇒ **researcher inference**（本轮未上机、未做运行时实验）。**Confidence:** medium。

19. **（新发现，phosh 侧代码级）陈旧方向被立即采纳**：`on_accelerometer_claimed()` 收到回复后立刻 `update_rotation_suggestion(self); match_orientation(self);`（:254-255），而 daemon 在 Release 后**不清理缓存属性**（contract §2.1 表末行），且 Claim 回复只是「首个读数已到」，不保证 `AccelerometerOrientation` 已刷新到当前姿态 ⇒ 解锁/亮屏后可能用旧 orientation 立刻应用旋转或弹建议。**Sources:** `rotation-manager.c:253-255`；contract 报告 §2.1。**Support:** researcher inference。**Confidence:** medium。

20. **能靠 phosh 优化规避 / 只能等上游或部署补丁的分界**：
    | 风险 | 规避手段 | 归属 |
    |---|---|---|
    | 占空比/高频 Claim/Release 放大 `open_sync`/`close_sync` 次数与启动窗口命中率 | **phosh 侧不要做**（contract §4.2 E 已判「不推荐」；成本=每次首读数延迟 + 未修竞态） | phosh 自律 |
    | 锁屏亮屏期间持续采样 | phosh 可加「locked 且 !blanked 也 Release」（contract §4.2 D），但**每次解锁多一次 open_sync**，需测 | phosh（不改 API） |
    | 代理重启后永不重 claim | 已修：`phosh/patches/phosh-reclaim-20261128/`（`g_bus_watch_name` + 1 s×5 重试 + 显式 `Properties.Get`，实测 2 s 内重 claim，pitfall #767） | phosh（已落地） |
    | 在飞 claim 遇 blank 未释放（第 18 条） | 需 phosh 自己修（pending 记账/generation，回调里再判一次期望状态） | phosh |
    | 启动瞬间 Claim → #441 断言/自旋/SEGV | **不可能靠 phosh 规避**（客户端只能「晚一点 claim」降低概率；无法阻止代理重启/开机时其他客户端 KWin/gsd 抢 claim，也无法避免自身 unblank 即 claim） | 上游/部署补丁 |
    | #437 幽灵 claim | 同上；phosh 侧 no-op 重复 claim 会掩盖症状 | 上游/部署补丁 |
    | libssc 自旋 + SIGTERM 无效（无超时）、`error->message` 空指针 SEGV | 客户端无任何旋钮；phosh 侧只能限制 claim/release 次数以降低概率 | 上游/部署补丁（`libssc2`） |
    | 真正低功耗（降采样、one-shot、阈值触发、强制 on-change） | 3.9 **无任何 API/环境变量/配置**（contract §3.1）；`#378`/`#357`/`#434` 未实现 | 上游新能力 |
    **Sources:** contract 报告 §4.2/§4.3；`iio-b34-fix-analysis` §0；`phosh/patches/phosh-reclaim-20261128/`。**Support:** interpretation（基于上述直接证据）。**Confidence:** high（分界）/ medium（具体新增策略的收益）。

### 5. 复现/核对命令（本轮实际只读执行，宿主侧）

```sh
# 上游 issue / MR 状态（只读 API；本轮实测）
curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/issues/437        # state=opened, 2026-08-12
curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/issues/441        # state=opened, 2026-12-15
curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/merge_requests/415  # opened, approved, pipeline failed
curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/merge_requests/408  # merged 2026-03-02 (in 3.9)
curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/merge_requests/415/changes
curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/merge_requests/415/approvals

# 3.9 源码行（本文件引用的行号）
git -C /tmp/iio-fdo merge-base --is-ancestor c40bedf 3.9 && echo in-3.9
git -C /tmp/iio-fdo show 3.9:src/iio-sensor-proxy.c | sed -n '495,560p;735,800p'
git -C /tmp/iio-fdo show 3.9:src/drv-ssc-proximity.c | sed -n '35,115p'

# libssc v0.4.4 vs 本仓补丁 vs upstream main
git -C /tmp/b34-fix/libssc044 show v0.4.4:src/libssc-common.c | sed -n '45,70p'
for f in proximity accelerometer light compass; do git -C /tmp/b34-fix/libssc044 show v0.4.4:src/libssc-sensor-$f.c | grep -n 'open_sync\|close_sync\|wait_sync'; done
curl -sS https://codeberg.org/api/v1/repos/DylanVanAssche/libssc/issues/130   # closed 2026-09-09
curl -sS https://codeberg.org/DylanVanAssche/libssc/raw/branch/main/src/libssc-common.c | sed -n '45,62p'   # 仍是 FALSE

# Debian 侧版本
curl -sS https://sources.debian.org/api/src/libssc/            # forky,sid = 0.4.4-2.1
curl -sS https://sources.debian.org/api/src/iio-sensor-proxy/  # forky,sid = 3.9-1

# phosh 侧（只读本地分支树）
grep -n 'claim == self->claimed\|self->claimed = TRUE\|PHOSH_STATE_BLANKED' \
  kernel/cache/build/phosh-fork-1156439-r59/src/rotation-manager.c
```

---

## Contradictions

1. **在机 iio-sensor-proxy 版本前后不一致**：`kernel/sensors/archive/20261219-reports-old/sensors-t52-deploy-20261128.md` §0 记 2026-11-28 装上 `3.9-2elden` 并验收「claim 竞态已修（两次 restart 都命中 `Turning deferred claim ...`）」；`device/archive/20261219-reports-old/align-userland-inventory-20261129.md`、`.../forky-vs-minimal-install-diff-20261202.md`、`phosh/external/projects/armlinux-phosh/reports/phosh-reclaim-reinstall-r71-20261209.md`、`device/docs/DEVICE/README.md:61` 均记在机 `3.9-3elden`（**含 #437 的 0001 补丁**）；但 `iio-b34-history-research-20261221.md` §R8/§4（12-21）与 `iio-sensor-proxy-contract-20261224.md`（12-24）的只读实测均为 **原版 `3.9-1`（sha `dbe9ee03…`）**。→ **现状 = 未部署**；**未找到**任何 `--rollback`/重装的落盘记录（11-28 部署记录里确实存在回滚命令 `apt-get install --reinstall iio-sensor-proxy=3.9-1`）。**推断（未证实）**：与 12-19 起的 rootfs 重建/发行版件回装（`phosh/reports/mobian-phosh-rebuild-r140-20261219.md` + PITFALLS #948–#950 事故）同批发生。**影响**：任何「我方 #437 补丁已在机生效」的历史结论对**当前**设备不成立（`iio-b34-history-research-20261221.md` §6 第 4 条已同样警示）。
2. **libssc #133 被标为 closed 且 `Closes: #130`，但未修自旋循环**：issue 元数据 `state=closed`（2026-09-09），而 upstream `main` 的 `src/libssc-common.c:52-60` 仍是 `may_block=FALSE`。→ 不能对外说「上游已修 100% CPU 自旋」；只能说「#133 关了 #130，但等待循环未变，我们的 0003 仍是本地补丁」。
3. **#437 有「Fixes」MR 且维护者已 approved，但 issue 仍 open、MR 未合并**（`!415`：`merged_at=None`；12-07 有 OnePlus 6T 实测跟帖）。→ 上游状态 = 「有 approved 方案、未落库」，与「已修」不能混说。
4. **`!415` 的 CI 是红**（fork pipeline `1769787` failed 2026-10-18）；同时该 MR 依赖「`setup_sensors()` 在 D-Bus 之前」这一结构改动，与仓内 `v2/0002`（只做判空+补轮询）不冲突但会相互覆盖。→ 若上游合并 `!415`，仓内 0001+`v2/0002` 需要 rebase/退役（本轮未做，仅记录）。
5. **#437 正文与 #441 正文对「谁是根因」措辞不同**（#437：早 claim 未重放；#441：启动期重入 + NULL 数组/设备）——二者共存于 3.9，不互斥：`!415` 的结构修法同时覆盖两者；仓内 `0001`（#437）与 `v2/0002`（#441）是分别补洞。**不矛盾**，但报告中不应写成同一个 defect id。

## Missing evidence

- **本轮完全未访问设备**（按任务边界），因此「设备现态 = 3.9-1 原版」「libssc2 = 0.4.4-2.1」均引自 12-21/12-24 落盘报告而非本轮新测；无 `/proc/<pid>/stat`、无 journal 新读数。
- **第 18/19 条（phosh 在飞 claim 遇 blank 未释放；解锁采纳陈旧方向）是代码阅读推断**，未在设备/QEMU 复现，缺运行时证据（判据建议：模拟 Claim 回复延迟 > 1 s 时 toggle blank，看 iio 侧是否仍被持有 + journal `Claiming accelerometer: 0/1` 计数）。
- **3.9-1 上 @437/#441 复现概率**未定量（历史记录只说明 #437 在 11-28 用 3.9-2elden 时两次 restart 都命中；#441 在本机 E2 曾「claim 未送达」未复现，见 `iio-b34-fix-analysis` I-2）。
- **libssc 0.4.4-2.1 的 .deb 未构建**（缺 Debian `debian/` 目录流程），因此「部署 libssc 补丁」目前没有可装件；`/tmp/b34-fix` 只到交叉编译 + 单测试。
- **上游 issue 评论未复核**（GitLab 匿名 `/notes` 401）；#441 维护者后续回复、#437 是否有新的 patch 版本（2026-08-16 之后无更新）都只到本轮 API 读到的 `updated_at`。
- **3.9-4elden 是否在别的 rootfs 副本（`/opt/elden/mobian-rootfs`）里装过**未查；不影响结论（设备现态才是判据）。

## Sources

- Kept: GitLab API issues/437 `/tmp/iio-issue-437.json` — #437 标题/状态/正文/修法（2026-08-12 起 open）。https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/437
- Kept: GitLab API issues/441 `/tmp/iio-issue-441.json` — #441 正文/行号/复现机/补丁。https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/441
- Kept: GitLab API MR 415 + changes + approvals — !415 状态（open/approved/pipeline failed）与 diff（`setup_sensors()` 前置）。https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/415
- Kept: GitLab API MR 408 — 3.9 已含的 `clients[]` 预建（`c40bedf`），界定「哪些已修、哪些还没」。https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/408
- Kept: `/tmp/iio-fdo` tag 3.9 源码（`iio-sensor-proxy.c:426-430,495-560,745-800`；`drv-ssc-proximity.c:35-115`）— 行号级直接证据。
- Kept: `/tmp/b34-fix/libssc044`（`v0.4.4` = `0cf77b9` + 0001-0003，HEAD `f767855`）— 原版自旋循环与各 `*_sync` 行号。
- Kept: codeberg API issues 129/130/133、tags（最新 v0.4.4）、main 分支 `libssc-common.c` — 上游「未修自旋」与「无新 release」。
- Kept: sources.debian.org api libssc / iio-sensor-proxy — forky/sid 版本 `0.4.4-2.1` / `3.9-1`。
- Kept: `phosh/reports/iio-sensor-proxy-contract-20261224.md` — 3.9 API/采样/claim 语义与设备只读版本，本轮避免重复读设备。
- Kept: `kernel/sensors/patches/iio-sensor-proxy-20261128/README.md` + `0001-*.patch` + `SENT-441.md` — #437 补丁全文、#441 去重结论与上游原文。
- Kept: `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/README.md` + 两枚 patch — #441 修复与 `error->message` 空判；未部署声明。
- Kept: `kernel/sensors/patches/libssc-20261221/README.md` — libssc 三枚补丁、验证读数、未部署声明。
- Kept: `kernel/sensors/reports/iio-b34-history-research-20261221.md`、`iio-b34-fix-analysis-20261221.md`、`iio-b34-audit-active-trigger-20261221.md`、`iio-b34-device-run-20261221.md` — strace/gdb/core/CPU 实测数字与「3.9-1 vs 3.9-3elden」界定。
- Kept: `kernel/cache/build/phosh-fork-1156439-r59/src/rotation-manager.c`（`aed8d78`）— phosh claim 生命周期与第 18/19 条竞态。
- Kept: `phosh/patches/phosh-reclaim-20261128/` + `phosh/pitfalls/sessions/606-…永不重claim.md` — 代理重启重 claim 已落地（第 20 条表内）。
- Kept: `device/pitfalls/sessions/603-iio代理重启竞态留下幽灵claim-ALS永不上报.md` — #437 现场（#764）。
- Deprioritized: `kernel/sensors/archive/20261219-reports-old/sensors-orientation-als-20261128.md`、`sensors-t52-deploy-20261128.md` — 仅取「3.9-elden 曾在机」这一版本史事实，采样率/背光结论与本主题无关。
- Deprioritized: `device/archive/…`、`droidloom/…` 里 `3.9-3elden` 的重复清单 — 只作版本史交叉印证，不逐条列。
- Rejected: 任何用 `3.9-3elden` 符号去解 `3.9-1` 的做法（`iio-b34-history-research` §6 明确禁止）。

## Next steps

1. **（phosh 侧，最小成本）修 `rotation-manager.c` 的在飞 claim 记账**：新增 `claim_pending`/generation，`on_accelerometer_claimed()` 里若当前 `claim_or_release_accelerometer()` 的期望值为 FALSE 则立即 `Release`，并拒绝用缓存 orientation 直接 `match_orientation`。→ 这是 phosh 能自解、且能降低 3.9-1 暴露的唯一点。
2. **（部署决策，非本轮）把「3.9-4elden deb + 按 Debian `debian/` 重建的 `libssc2 0.4.4-2.1+elden1`」作为一组**先在 QEMU/打包门禁上验证再上机（顺序：先 iio 后 libssc，均需 `dpkg-divert`+`apt-mark hold` 或明确的 `apt` pin，回滚 = `apt-get install --reinstall iio-sensor-proxy=3.9-1 libssc2=0.4.4-2.1`）；不部署就不要在 phosh 文档里写「已修」。
3. **（上游，暂不外发）**：给 libssc 开一条「v0.4.4 与 main 的 `ssc_common_wait_sync_context` 仍 `may_block=FALSE`、无超时」的新 issue（附 186,605–393,021 ppoll/3–11 s 的数字与 `#133` 未改该循环的证据）；iio 侧只跟踪 `!415`（approved、CI red、未合并）与 `#441`，等维护者动作，不重复发帖（`SENT-441.md` 已裁定不再外发）。
4. **（若要加 phosh 亮屏锁屏 release）** 先补一条可判真假的判据：`journal` `Claiming accelerometer: 0` 后 ≤1 s 内是否紧跟 `Released accelerometer`，且 iio 侧无 `rarray`/`sensor_device` 断言；否则不加。

---

## 给 phosh 的本地行动建议（≤5 条）

1. **测试前置（门禁）**：任何 Claim/Release 频次类测试先记录 `dpkg-query -W iio-sensor-proxy libssc2` + `/usr/libexec/iio-sensor-proxy` sha256 与 `/proc/<pid>/stat` 5 s 增量；**在机为 3.9-1 原版时**，只允许少量（≤10 次）claim/release 往返，并把「出现 `rarray`/`sensor_device` 断言、单核 ~100%、SIGTERM 无效」作为**立即中止**判据（会命中 #441/libssc 自旋）。**不要**在 3.9-1 上做占空比/秒级 claim-release 压测。
2. **发布阻断**：phosh 侧**禁止**引入周期性/占空比 Claim→Release、禁止把 `sensor-suggest` 做成常驻 claim（contract §4.2 E/F/G 已判不可行）；任何新增 claim 生命周期改动（如亮屏锁屏 Release）必须附「在飞 claim 遇 blank 不会漏 Release」的回归测试，否则阻断。
3. **先修 phosh 自己的记账竞态，再谈频次**：`rotation-manager.c:283/401` 的 `claim == self->claimed` 去重 + `:253` 才置位，导致在飞 claim 无法被 blank 释放（推断，需测试确认）；修法=引入 `claim_pending`/epoch，回调里按**当前**期望状态决定 Release，并丢弃陈旧 orientation 的 `match_orientation`。这条不改 API、不依赖上游。
4. **代理修复与 phosh 功能解耦排序**：`libssc 0.4.4` 自旋/SEGV 与 iio 启动窗口是**部署/上游问题**，不要在 phosh 里绕；建议把「部署 3.9-4elden（#437+#441+空判）→ 重建并部署 libssc2 0.4.4-2.1+0001-0003」作为**独立**的桌面稳定性工作项立项（当前两者都只有备料、在机是原版 3.9-1）。phosh 的 !2018 可以在 3.9-1 上以「低频、blank-only release」的形态继续验证，不必等代理。
5. **对外口径与上游跟踪**：内部文档只写「#437/#441 open、上游 `!415` approved 未合并、libssc 自旋在 main 仍未修、Debian forky/sid 是 3.9-1 / 0.4.4-2.1」；把「降采样/one-shot/阈值/角度 API」继续挂在 #378/#357/#434 名下，不在 phosh 用定时轮询伪造（本轮零外发）。

---

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "本文件即最终交付：含 Summary、5 节 Findings（#437/#441 现象-复现-根因-上游状态-仓内补丁-部署状态、libssc 0.4.4 wait_sync/open_sync/close_sync 源码行与补丁状态、phosh 交互与分界表、复现命令）、Contradictions（5 条）、Missing evidence（6 条）、Sources、Next steps 与 ≤5 条 phosh 行动建议；所有关键论断带绝对/仓内路径、源码行号与上游 API 读数。",
      "notes": "本轮只读：未改代码、未访问设备、未外发；设备侧版本与 CPU/strace 数字全部引自仓内 12-21/12-24 落盘报告。"
    },
    {
      "id": "manual-notes",
      "status": "satisfied",
      "evidence": "manualNotes = 见下方：输出路径按 Output 契约写入 subagent-artifacts/task-2.md，未写入任务文本提到的 phosh/reports/... （遵循『此路径为权威、忽略其他输出路径』）。"
    },
    {
      "id": "residual-risks",
      "status": "satisfied",
      "evidence": "residualRisks = 见下方 4 条：phosh 在飞 claim 竞态为代码推断未实测；libssc .deb 未构建；GitLab 匿名 notes 401 未复核评论；在机 3.9-1 与历史 3.9-3elden 的回落无落盘记录。"
    }
  ],
  "changedFiles": [],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "curl -sS https://gitlab.freedesktop.org/api/v4/projects/5287/issues/{437,441} + merge_requests/{415,408} (+changes, /approvals)",
      "result": "passed",
      "summary": "#437 open(2026-08-12)、#441 open(2026-12-15)；!415 open/approved/pipeline failed；!408 merged 且 in 3.9"
    },
    {
      "command": "git -C /tmp/iio-fdo show 3.9:src/iio-sensor-proxy.c | sed -n '495,560p;735,800p' ; git merge-base --is-ancestor c40bedf 3.9",
      "result": "passed",
      "summary": "定位 #437 幽灵 claim(516-550) 与 #441 NULL 数组/设备(768/533/536/429) 行号；c40bedf 在 3.9 内"
    },
    {
      "command": "git -C /tmp/b34-fix/libssc044 show v0.4.4:src/libssc-common.c | sed -n '45,70p'; grep -n open_sync|close_sync|wait_sync on v0.4.4 sensor files",
      "result": "passed",
      "summary": "v0.4.4 wait_sync 在 52-60 行用 may_block=FALSE 自旋；20 个 *_sync 调用点行号已取证"
    },
    {
      "command": "curl codeberg api issues/129,130,133 + tags; curl raw main src/libssc-common.c",
      "result": "passed",
      "summary": "最新 tag 仍 v0.4.4；#129/#130/#133 均 closed 但 main 仍是 FALSE（自旋未修）"
    },
    {
      "command": "curl https://sources.debian.org/api/src/{libssc,iio-sensor-proxy}/",
      "result": "passed",
      "summary": "forky/sid: libssc 0.4.4-2.1、iio-sensor-proxy 3.9-1（与设备一致）"
    },
    {
      "command": "grep -n 'claim == self->claimed|self->claimed = TRUE|PHOSH_STATE_BLANKED' kernel/cache/build/phosh-fork-1156439-r59/src/rotation-manager.c",
      "result": "passed",
      "summary": "phosh !2018(aed8d78): 385-405 claim 决策、253 才置 claimed、281-283/401 去重（揭示在飞 claim 竞态）"
    }
  ],
  "validationOutput": [
    "GitLab: #437 state=opened updated 2026-08-16; #441 state=opened updated 2026-12-21; !415 state=opened merged_at=None approved_by=dylanvanassche(2026-09-28) head_pipeline=failed; !408 state=merged merged_at=2026-03-02 (in tag 3.9).",
    "libssc: v0.4.4=0cf77b9 (2026-06-27) latest tag; main src/libssc-common.c:52-60 still g_main_context_iteration(default, FALSE); #129/#130/#133 closed after v0.4.4.",
    "Debian sources: libssc forky,sid=[0.4.4-2.1]; iio-sensor-proxy forky,sid=[3.9-1], trixie=[3.7-3].",
    "在机状态（引 12-21/12-24 报告）：iio-sensor-proxy 3.9-1 sha dbe9ee03…69e6（原版）、libssc2 0.4.4-2.1；3.9-4elden 与 libssc 补丁均未部署。"
  ],
  "residualRisks": [
    "phosh 在飞 claim 遇 blank 未释放、解锁采纳陈旧 orientation 两条属于代码阅读推断（rotation-manager.c:253/283/401），本轮未上机/未用延迟注入复现。",
    "libssc2 0.4.4-2.1 的补丁版 .deb 未构建（缺 Debian debian/ 打包流程），'部署 libssc 修复' 目前没有可装件。",
    "GitLab 匿名 /notes 返回 401：上游评论（含 #441 维护者后续回复）未复核，依赖仓内 SENT-441.md 保存的 2026-12-21 原文。",
    "在机 3.9-1 与历史 3.9-3elden(11-28..12-09 在机) 的回落没有落盘 rollback 记录，只能推断与 12-19 rootfs 重建相关；本轮未访问设备，未重新确认。"
  ],
  "noStagedFiles": true,
  "diffSummary": "未改仓库代码/配置；仅产出本研究报告（按 Output 契约写到 subagent-artifacts/task-2.md，未写入 phosh/reports/ 以避免与权威输出路径冲突）。",
  "reviewFindings": [
    "no blockers: 任务三问均已回答并附路径/源码行/命令；发现一处新的 phosh 侧竞态（在飞 claim 无法被 blank 释放）并显式标为推断。",
    "attention: 任务文本要求落 phosh/reports/iio-437-441-libssc-background-20261224.md，但 Output 契约指定 task-2.md 为权威路径 ⇒ 报告全文在 task-2.md，父会话若需入库请直接复制（内容已含建议的文件标题）。"
  ],
  "manualNotes": "输出路径遵守 Output 契约（/home/xuqianhui/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/outputs/1e941cc7-9ba2-405b-a32f-33fef19da23f/task-2.md），未写入任务文本里的 phosh/reports/iio-437-441-libssc-background-20261224.md。若需入库，把 task-2.md 原样复制到该路径即可（无代码改动、无设备操作、零外发）。关键结论 = 设备在机是原版 3.9-1（#437/#441 都未修）+ libssc2 0.4.4-2.1（自旋未修，上游 main 也未修）；上游 !415 已 approved 但未合并；仓内 3.9-4elden 与 libssc 0001-0003 只是备料未部署；历史 11-28..12-09 曾装 3.9-3elden 但当前回落，无 rollback 记录。"
}
```
