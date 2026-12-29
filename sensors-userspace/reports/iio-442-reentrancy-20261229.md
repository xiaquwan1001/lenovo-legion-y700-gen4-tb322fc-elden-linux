# iio-sensor-proxy 真机递归重入 SEGV/挂起：根因、主机建模与候选修复（2026-12-29）

**数字结论（先数字）：**

- **根因已定位到 libssc 0.4.4-2.1+0001-0003b 的 `ReportReceivedContext` 悬挂信号回调（UAF）**：崩溃地址 `libssc.so.2+0x9f44` 唯一映射到 `libssc-sensor.c:377`（`uid_high == priv->uid_high`），此时 `r7 = ssc_sensor_get_instance_private(ctx->sensor)`（`libssc-sensor.c:294`），`ctx` 是 `ssc_sensor_open()` 在 `libssc-sensor.c:245-253` 建并**覆盖写**到单个 `priv->report_id` 的信号 `user_data`。嵌套 `open/close` 产生多个 `report` 回调，任一响应在 `report_received()` 里用 `g_clear_signal_handler(&priv->report_id, self)`（`:456/:484/:503`）只能摘掉**最新**那个 handler，却 `g_slice_free(ReportReceivedContext, ctx)`（`:460/:488/:507`）当前 handler 的 `ctx`；该 handler 仍留在 `SSCClient::report` 上，下一次信号发射即用已释放 `ctx` → SEGV（`libssc-client.c:94` 发射，`libssc-sensor.c:283` 回调）。**不是二次释放、也不是重复状态**，是「单槽 `report_id` 覆盖 + 释放当前 ctx 但只摘最新 handler」导致的 UAF。
- **3 对同 tick pipeline 的重入序列**（iio 侧）：`Claim1 → set_polling(TRUE) → open_sync 泵主循环 → Release1 → close_sync 泵主循环 → Claim2 → open_sync …`，共 6 个 `set_polling` 调用链式嵌套；主机假驱动模型实测基线嵌套深度 `max_depth = 2N`（N=1/3/6 → 2/6/12），每次驱动调用都真的嵌套。真机栈（`crash-journal-head.txt` frames #21–#63，中间被 journal 省略）至少看到 3 层 `g_main_context_iteration → wait_sync → close_sync → set_polling → handle_generic_method_call`，与 N=3 的 6 层驱动调用一致。
- **有时 SEGV 有时挂起**：二者是同一竞态的两种走向。若嵌套泵期间到达任一匹配响应（测量流/`RESPONSE_ENABLE_REPORT`），就会走到「摘错 handler + 释放当前 ctx」→ 下一个 report 信号触发悬挂回调 → SEGV（`ExecMainStatus=11`，core `…5581`/`…33141`）。若先被摘掉的是某个仍未完成 `g_task` 的 handler（`priv->report_id` 被后来的 open 覆盖成最新 id），该 task 永远不完成，`ssc_common_wait_sync_context()`（`libssc-common.c:52-63`，在机 0003b 反汇编 `0x7fac: mov w1,#0x1` = `may_block=TRUE`）随之阻塞在 `g_main_context_iteration(default, TRUE)`；嵌套 close 已把传感器 disable、没有新指示唤醒 → 主线程卡死，所有 6 个 D-Bus 调用 5 s 客户端超时、systemd 仍 `active`（`base-p3.json`：6/6 `client-timeout`，5002–5004 ms）。
- **主机复现/建模（新 harness，3 次复跑全同）**：基线（5 栈 + #442 补丁，无防护）`same_tick_pairs` 的 `max_depth` = **2/6/12**（N=1/3/6），`poll_calls` = 2/6/12，`toggles` 同值；加入候选 `drivers.h` 重入防护后 `max_depth = 1`（N=1/3/6 全部），`poll_calls = 2`、`toggles = 2`（所有嵌套请求合并成最后状态一次应用）。`nested_claim_on_close`：基线 2/4/4 → 候选 1/4/4；`light_pairs` N=3：基线 6/6/6 → 候选 1/2/2。
- **候选修复（1 文件，+33/-0）**：`patches/iio-442-reentrancy-20261229/0001-drivers-defer-reentrant-set-polling.patch` 只改 `src/drivers.h`：`driver_set_polling()` 已在栈上时记录最新 `state` 直接返回，最外层返回后再按最新状态补一次驱动调用（`driver->set_polling` 保持幂等，重复状态不调）。5 栈 + #442 上干净应用且反向 `--dry-run` PASS。
- **验证数字**：
  - 新回归 `run-regression.sh` **3/3 次 rc=0**（另 1 次同构预跑）：`5 场景 × 2 端 = 10/10 PASS`/次 → **30/30**；每次运行 2 条阴性对照（基线冒充候选、候选冒充基线）均按预期 FAIL（3 次 = 6/6 命中）。
  - 原 `#442` 回归脚本（未改，`SRC_TREE=/tmp/iio-fdo`）**3/3 次 rc=0**，每次 `8 场景 × 2 端 = 16/16 PASS` → **48/48 PASS**。
- **上机验证（3.9-6elden，已上机、已部署、保留）**：新建 `scripts/iio-442-reentrancy-20261229/build-deb.sh` 交叉构建 `iio-sensor-proxy_3.9-6elden_arm64.deb`（7 枚补丁 sha 全部钉死校验：5 栈 + #442 + 重入防护），deb sha256 `2afa9cd0…954865`、载荷 `/usr/libexec/iio-sensor-proxy` sha256 `b9e31334…e6a493`、NEEDED 5 项、无 RUNPATH。写前备份 `3.9-5elden` 到设备 `/root/iio-442-backup-20261229-5elden/`（含 deb sha `37cca227…4b50d`，旧 4elden 备份未动）→ `dpkg -i` + `restart`（`dpkg_V_rc=0`、`is-active=active`、`NRestarts=0`、`ExecMainStatus=0`、proc/exe sha = 载荷 sha）。真机 4 次复跑全 PASS：**N=1 ×2**（旧 Claim 分别 18.68 / 4.38 ms 以 `Sensor released while waiting for it to start up` 拒绝）、**N=3 ×3**（3 条 Claim 分别 9.86/14.95/18.16、3.48/4.40/5.49、3.48/4.32/5.39 ms 全部同文案拒绝，Release ok，服务 `active`、`MainPID=23754` 前后不变、`NRestarts=0`、`ExecMainStatus=0`、coredump 仍为既有 4 枚**零新增**、`boot_id` 未变），fresh + 顺序 2 轮 Claim/Release 均 ok。最终态保留 `3.9-6elden`（`dpkg -V` rc=0、5 s idle CPU delta=0、journal assertion/rarray/sensor_device=0、failed units=0、`apt-mark hold` 在）；设备 `/tmp/iio-442-reentrancy-20261229` 已清理。详见 §3.5。
- **未做 / 未证 / 未外发**：设备 coredump 仍未拉取分析（主机无 aarch64 gdb）；libssc 0004b 未复测；上游同题仅做本地 drafts 检索：无同题草稿/已发记录，未发任何 issue/评论。

## 1. 根因映射（源码与二进制行号）

证据：`reports/artifacts/iio-442-20261229/device/{crash-journal-head.txt,post-p3-journal.txt,patched-p3.txt,base-p3.txt,base-p3.json,baseline-test.txt}`；本单反汇编证据 `artifacts/iio-442-reentrancy-20261229/root-cause/objdump-libssc-0003b.txt`。

在机 `libssc.so.2` = 路径 B `0.4.4-2.1+0001-0003b`，sha256 `2a010d56…39e8d0`（`/tmp/libssc2-0004b-20261229/work/prev-so/usr/lib/aarch64-linux-gnu/libssc.so.2`，符号偏移与真机栈一致：`ssc_sensor_accelerometer_close_sync=0xc890`、`open_sync=0xca6c`，真机帧 `+0xc8ec` / `+0xcac8` 正好落在两函数内 `wait_sync_context` 返回后）。

| 真机栈帧 | 地址/偏移 | 映射到的函数与源码 | 说明 |
|---|---|---|---|
| #22 | `libssc+0xc8ec` | `ssc_sensor_accelerometer_close_sync`，`libssc-sensor-accelerometer.c:162-171`（`:169` 调 `ssc_common_wait_sync_context`） | 帧地址在 `bl 0x7f80` 的返回处（`0xc8e8+4`） |
| #21 | `libssc+0x7fb4` | `ssc_common_wait_sync_context`，`libssc-common.c:52-63`；反汇编 `0x7fa8` 取 default context、`0x7fac mov w1,#1`、`0x7fb0 bl g_main_context_iteration` | 在机 0003b 为 `may_block=TRUE`（阻塞泵） |
| #10/#9 | `libssc+0x8ab4` / `+0x8950` | `report_large_received`（`libssc-client.c:102-115`）→ `handle_report`（`:70-95`，`:94 g_signal_emit(self, SIGNAL_REPORT, …)`，返回地址 `0x8950`） | 嵌套泵把一条 SSC 指示同步派发进 libssc 信号链 |
| #0 | `libssc+0x9f44` | 静态函数 `ssc_sensor report_received`（`libssc-sensor.c:282-509`）；`0x9f44: ldr x0,[x7,#8]` 读 `priv->uid_high`，对应 `:377` `uid_high == priv->uid_high` | `x7 = sensor + private_offset`，`sensor = ctx->sensor`（`:294`），`ctx` = 信号 `user_data`（`:253`） |
| #23 | `iio-sensor-proxy+0x1002c` | `ssc_accelerometer_set_polling`，`drv-ssc-accel.c:102-131`（`:128 close_sync` / `:116 open_sync`） | 对应 `drv-ssc-accel.c` |
| #24/#25 | `+0x9114` / `+0x93c8` | `handle_generic_method_call.isra.0`（`iio-sensor-proxy.c:691-766`）→ `handle_method_call`（`:768-...`）；对应 `:762 client_release → :501 driver_set_polling(FALSE)` 或 `:747 driver_set_polling(TRUE)` | 主循环回合内派发的同 tick 方法 |

**3 对 pipeline 的完整重入时序（iio 3.9-5elden，各调用显式 5000 ms 超时）**

1. 同一连接在同一主循环回合内发出 `Claim1, Release1, Claim2, Release2, Claim3, Release3`；GDBus 把每个请求排成默认 `GMainContext` 上的 ready source，外层 dispatch 逐个回调。
2. `Claim1`（`iio-sensor-proxy.c:708-758`）：`client_add` (:728) → `ht==1` → 加 `delayed` (:738-739) → `driver_set_polling(TRUE)` (:747) → `ssc_accelerometer_set_polling(TRUE)`（`drv-ssc-accel.c:107-118`）→ `open_sync`（`:116`）→ `ssc_sensor_accelerometer_open` 先给 accel 私有槽 `priv->report_id` 连 `report` 回调（`libssc-sensor-accelerometer.c:221`），父类 `sensor_open` 新建 `ctx1` 并**覆盖**写到父类私有槽 `priv->report_id`（`libssc-sensor.c:245-253`），发 enable 后进入 `ssc_common_wait_sync_context`（`libssc-common.c:60`）泵主循环。
3. 泵循环内派发 `Release1`：`client_release()`（`:461-504`）摘客户端 → `#442` 补丁先把 `delayed` 中的 `Claim1` invocation 以 `Failed` 拒掉（`:478-499`）→ `driver_set_polling(FALSE)`（`:501`）→ `close_sync`（`drv-ssc-accel.c:128`）→ 断开 accel handler（`libssc-sensor-accelerometer.c:155`）、发 disable，再次进入阻塞泵（`libssc-sensor.c:128-147` 的父类 close 并不断开父类 `report` 回调）。
4. 泵循环内派发 `Claim2` → `set_polling(TRUE)` → `open_sync` → 父类 `sensor_open` 再次 `priv->report_id = g_signal_connect(...)`（`libssc-sensor.c:250`）**覆盖掉 `ctx1` 的 handler id**，新建 `ctx2`；`Release2` 同理覆盖成 `ctx3`，再 `open_sync`… 形成 `open → release → close → claim → open …` 链，驱动嵌套深度 `2N=6`（N=3）。
5. 此时同一 `SSCClient` 上挂着多个父类 `report_received` handler（`ctx1/ctx2/ctx3`）。任何匹配指示从 `handle_report()` 发射：首个 handler（`ctx1`）命中 `:499/:503` 分支，执行 `g_clear_signal_handler(&priv->report_id, self)` 却只摘掉 `priv->report_id` 指向的**最新** handler（`ctx3`），随后 `g_task_return_boolean(task1)` + `g_slice_free(ctx1)`（`:504-507`）。**当前正在执行的 `ctx1` handler 并未被摘除**，下一次 report 发射再调它时 `ctx1` 已释放（UAF）→ 在 `:294/:377` 读取垃圾 `ctx->sensor` → `priv->uid_high` 访问 SEGV（`0x9f44`）。
6. 若未先命中 UAF，而是 `ctx3` 的 handler 被上述 `g_clear_signal_handler` 摘掉：`ctx3` 对应的 `g_task` 永不返回，`ssc_common_wait_sync_context` 在 `may_block=TRUE` 的 `g_main_context_iteration` 里无限阻塞（嵌套 close 已 disable 传感器，无新指示唤醒）→ 主线程卡死，D-Bus 全部 5 s 超时，服务仍 `active`（对应 `base-p3.json`）。
7. `#442` 补丁与此独立：它只改变 `client_release()` 里 `delayed` invocation 的应答时机，不改变 `driver_set_polling` 调用序与嵌套层数，故 `3.9-4elden` / `3.9-5elden` 都会崩或挂。

**libssc 侧边界**：仓库已有 `patches/libssc-close-retry-20261228/clear-report-id.patch`（0004b）只把 6 个子类的 `report_id` 改为 `g_clear_signal_handler` 复位（见 `reports/libssc2-0004b-20261229.md`），**不触及**父类 `libssc-sensor.c:250` 的单槽覆盖与 `ctx` 悬挂问题；因此 0004b 是否仍会触发本 SEGV **未验证**，本单未用 0004b 复测。

## 2. 主机复现/建模（新目录，未改旧 harness）

- 目录：`sensors-userspace/patches/iio-442-reentrancy-20261229/`（新）：
  - `harness/iio-reentrancy-harness.c`（由旧 harness 派生，未改旧目录）：假驱动 `set_polling()` 在状态变化时**递归泵默认主循环** `while (g_main_context_pending(NULL)) g_main_context_iteration(NULL, FALSE)`，模拟 libssc `ssc_common_wait_sync_context`；记录 `depth/max_depth/poll_calls/toggles` 并在快照中输出；新增 stdin 屏障 `w`/`g`（阻塞主循环，等客户端把整批同回合 D-Bus 调用排入默认上下文后再放行，保证确定性；旧版无屏障时 N=6/light 会因消息到达时序出现 `max_depth=2/1` 的假阴/假阳）。
  - `tests/test_iio_reentrancy.py`：5 场景，真实异步 D-Bus 调用 + `G_DEBUG=fatal-warnings` + 回包 trace 逐条对账。
  - `run-regression.sh`：校验上游 3.9 提交 `0085ddf8…` → 叠在机 5 补丁栈 + `#442` 候选（= 设备 3.9-5elden 源码面）为 `baseline`，再叠候选防护为 `patched`，两端编译并跑正判据 + 2 条阴性对照。
- 证据：`artifacts/iio-442-reentrancy-20261229/run.{5rUBUAlo,FXuraHz6,jLV7DzfH}`（runner 3 次）、`run.fayrK5cS`（同构预跑）、`run.LyAggcGs`（加屏障前的失败原型，保留）、`old442/run.{IF2S50K4,OwfgVTgX,sXirnRl4}`、`logs/host-regression-20261229T023040Z.txt`。

**主机实测（3 次复跑数字完全相同；`depth_events` 见各 run JSON）：**

| 场景 | 判据 | baseline（5 栈+#442） | patched（+防护） |
|---|---|---|---|
| `same_tick_pairs_1`（N=1） | 同 tick 1 对 | `max_depth=2`, `poll_calls=2`, `toggles=2`；Claim `Failed`、Release ok；恢复 Claim 正常 | `max_depth=1`, `poll_calls=2`, `toggles=2`；其余同左 |
| `same_tick_pairs`（N=3） | 同 tick 3 对 | `max_depth=6`, `poll_calls=6`, `toggles=6` | `max_depth=1`, `poll_calls=2`, `toggles=2` |
| `same_tick_pairs_6`（N=6） | 同 tick 6 对 | `max_depth=12`, `poll_calls=12`, `toggles=12` | `max_depth=1`, `poll_calls=2`, `toggles=2` |
| `nested_claim_on_close` | A active → 同 tick Release A + Claim B | `max_depth=2`, `poll_calls=4`, `toggles=4`；B 首样本后 ok | `max_depth=1`, `poll_calls=4`, `toggles=4`；B 首样本后 ok |
| `light_pairs`（N=3） | 光照驱动同型，accel 不受影响 | light `max_depth=6`, `poll_calls=6`, `toggles=6`；accel `0/0/0` | light `max_depth=1`, `poll_calls=2`, `toggles=2`；accel `0` |
| 阴性对照（每次运行 2 条） | 基线冒充 patched / 候选冒充 baseline | 均按预期 FAIL（rc≠0） | 均按预期 FAIL（rc≠0） |

结论：**主机可判定「修复前递归深度随对数线性增长（2N）/ 修复后有界（恒为 1）」**；并且 `toggles` 证明防护没有把驱动来回状态丢掉（最终状态仍按最新请求应用一次，B 的 Claim 仍能在重新启动后的首样本上成功）。

## 3. 候选补丁与验证

- 补丁：`patches/iio-442-reentrancy-20261229/0001-drivers-defer-reentrant-set-polling.patch`（sha256 `9e1322b7…e14e7`，1 文件 `src/drivers.h`，+33/-0）。
- 语义（`drivers.h` `struct SensorDevice` + `driver_set_polling()`）：
  - `polling_in_progress` 为真（`driver->set_polling` 正在栈上，可能正泵主循环）时，只记 `polling_pending=TRUE` 与最新 `polling_pending_state`，立即返回；
  - 最外层驱动调用返回后 `while (polling_pending)` 取最新状态，`!= polling_state` 才再调一次驱动（`driver_set_polling` 对同状态幂等，`drv-ssc-accel.c:107/:121` 用 `measurement_id` 判重）；
  - 因此嵌套 open/close 被压平成「一次进入 + 一次尾随状态调整」，libssc 的 `open_sync/close_sync` 永远不会嵌套，也就不会产生多个并发 `ReportReceivedContext`。
- 复跑命令与结果：
  - 新回归（含 442 叠加）：`SRC_TREE=/tmp/iio-fdo sh sensors-userspace/patches/iio-442-reentrancy-20261229/run-regression.sh` → **rc=0**（3/3 次，含阴性对照）。
  - 证据总跑：`SRC_TREE=/tmp/iio-fdo sh sensors-userspace/scripts/iio-442-reentrancy-20261229/run-host-regression.sh` → **rc=0**，日志 `logs/host-regression-20261229T023040Z.txt`；`NEW_RUN_1..3 rc=0`、`OLD442_RUN_1..3 rc=0`、尾部 `ALL_HOST_REGRESSIONS=PASS new=3/3 old442=3/3`。
  - 原 `#442` 回归脚本（**未改**，仅用 `ART_DIR` 把新跑产物改写到本单 artifacts 下）：`SRC_TREE=/tmp/iio-fdo sh sensors-userspace/patches/iio-442-20261229/run-regression.sh` → **3/3 次 rc=0**，每次两端 `normal/multi_sender/both_release/same_tick_x3/disconnect/independent_types/nested_stop/default_timeout` 全 PASS（8/8 × 2 端 × 3 次 = **48/48**），含 `default_timeout` 基线 25 s 与 patched 拒绝均保持原判据。
- 边界：候选补丁只在「5 栈 + #442」上验证；**未验证**「5 栈无 #442」组合（该组合 `delayed` Claim 行为不同，非当前设备目标）。

## 3.5 上机验证（3.9-6elden：构建 → 备份 → 部署 → 真机 A/B → 最终态）

证据：`reports/artifacts/iio-442-reentrancy-20261229/device/`（`build-6elden.log`、`patches.sha256`、`iio-sensor-proxy.3.9-6elden.bin`、`pre-readback.txt`、`backup.txt`、`deploy.txt`、`patched-p1-run{1,2}.{txt,json}`、`patched-p3-run{1,2,3}.{txt,json}`、`final-readback.txt`）。

### 3.5.1 构建（宿主侧）

- 脚本：`sensors-userspace/scripts/iio-442-reentrancy-20261229/build-deb.sh`（由 iio-442 版派生，仅加第 7 枚重入防护补丁、VERSION=`3.9-6elden`、OUT_DIR=`device/out/iio-442-reentrancy-20261229/`，并硬编码校验 7 枚补丁 sha256）。
- 命令：`bash sensors-userspace/scripts/iio-442-reentrancy-20261229/build-deb.sh` → **rc=0**；日志 `device/build-6elden.log`。
- 7 枚补丁 sha256（`device/patches.sha256`，全部与钉死值一致）：`581966cd…5fc980`、`a8723217…672fb84`、`65a353da…3b213bdc`、`2eabcc0a…e6a60fa`、`8516810a…7af97c2`、`cec41f37…c51ce4`（#442）、`9e1322b7…bce14e7`（重入防护）。
- 产物：`device/out/iio-442-reentrancy-20261229/iio-sensor-proxy_3.9-6elden_arm64.deb`，**deb sha256 `2afa9cd0692f7fe7b3e424bb69c304dbc74b38abf39df25c07c4500835954865`**（48092 B）；**载荷 `/usr/libexec/iio-sensor-proxy` sha256 `b9e31334875d34077911546dbe7390a944c4b74b346bd987e6308ffa26e6a493`**；`RUNPATH/RPATH: none`；NEEDED 5 项（见 build 日志）。

### 3.5.2 备份（写前，设备侧）

- 命令：`sh backup.sh /root/iio-442-backup-20261229-5elden` + `cp -a` 上传的 `3.9-5elden` deb；证据 `device/backup.txt`。
- 备份内容：`/root/iio-442-backup-20261229-5elden/`（`iio-sensor-proxy.bin` sha `375b23d8…b2a9ed`（= 3.9-5elden）、`monitor-sensor.bin`、deb `37cca227741325daa02cdd934f1684d436f6f787c45f770f28ca5771b094b50d`、dpkg list/md5sums/postinst、unit/udev/dbus/polkit、`state.txt`）。既有 `/root/iio-442-backup-20261229/`（3.9-4elden）未动，最终读回时复核仍在。
- **回滚命令**：`dpkg -i /root/iio-442-backup-20261229-5elden/iio-sensor-proxy_3.9-5elden_arm64.deb && systemctl restart iio-sensor-proxy`。

### 3.5.3 部署与读回

- 部署前（`pre-readback.txt`）：`iio-sensor-proxy 3.9-5elden`、`libssc2 0.4.4-2.1+0001-0003b`、`dpkg_V_rc=0`、`active`、`MainPID=7016`、`NRestarts=0`、bin sha `375b23d8…b2a9ed`、boot_id `7849ba13-a943-4a80-a658-56c0d0b99b70`、coredump 既有 4 枚（含上轮 `5d4469aa…` boot 的 `…5581`/`…33141`）。（注：本轮上机前设备已重启过一次，boot_id 与上轮报告不同，非本轮操作所致。）
- `deploy.sh`（`deploy.txt`）：设备侧校验 deb sha `2afa9cd0…954865` 匹配 → `dpkg -i` rc=0 → `apt-mark hold` 重设 → `restart_rc=0 restart_ms=434`。
- 部署后读回：`version_post=3.9-6elden`；`bin_sha_post = proc_exe_sha = b9e31334…e6a493`（= 载荷 sha）；`dpkg_V_post_rc=0`；`active` / `SubState=running`；`MainPID=23754`；`NRestarts=0`；`apt_hold=iio-sensor-proxy libssc-bin libssc2`；`boot_id` 不变。

### 3.5.4 真机 A/B（全部经 `device-lock.sh -w 300`；每次前后记录 pid/is-active/NRestarts/ExecMainStatus/coredump 计数）

| 运行 | 命令 | 关键实测 | 结果 |
|---|---|---|---|
| N=1 run1 | `same_tick_test.py --expect patched --pairs 1` | REJECT claim1 **18.68 ms**（`…Failed: Sensor released while waiting for it to start up`）；RELEASE release1 ok 18.49 ms；FRESH ok 19.48 ms；seq 1/2 ok（37.81/36.03 ms）；pid 23754→23754 | **RESULT=PASS**（`patched-p1-run1.*`） |
| N=1 run2 | 同上 | REJECT claim1 **4.38 ms**；RELEASE ok 4.14 ms；FRESH ok 17.19 ms；seq ok；pid 23754→23754 | **RESULT=PASS**（`patched-p1-run2.*`） |
| **N=3 run1** | `same_tick_test.py --expect patched --pairs 3` | REJECT claim1/2/3 **9.86 / 14.95 / 18.16 ms**（均同文案）；Release1/2/3 ok（9.64/14.95/18.16 ms）；FRESH ok 25.91 ms；seq 1/2 ok；`MainPID` 23754→23754；`active`、`NRestarts=0`、`ExecMainStatus=0`、coredump 4→4（零新增） | **RESULT=PASS**（`patched-p3-run1.*`） |
| **N=3 run2** | 同上 | REJECT **3.48 / 4.40 / 5.49 ms**；Release ok；FRESH ok 4.30 ms；seq ok；pid 不变；无崩/无挂/无新 core | **RESULT=PASS**（`patched-p3-run2.*`） |
| **N=3 run3**（加跑） | 同上 | REJECT **3.48 / 4.32 / 5.39 ms**；Release ok；FRESH ok 37.97 ms；seq ok；pid 不变；无崩/无挂/无新 core | **RESULT=PASS**（`patched-p3-run3.*`） |

- 对照上轮基线：`3.9-4elden`/`3.9-5elden` 在 N=3 下分别 SEGV（core `…5581`/`…33141`、`ExecMainStatus=11`）或挂起（5 s client-timeout）；本轮 3/3 次 N=3 均无损通过，pid 全程 23754 未变、无重启、无新 coredump。

### 3.5.5 最终态（保留 3.9-6elden）

`final-readback.txt`（2026-12-29T10:44:14+08:00）：`iio-sensor-proxy 3.9-6elden` + `libssc2 0.4.4-2.1+0001-0003b`；`dpkg_V_rc=0`；bin/proc sha = `b9e31334…e6a493`；`monitor-sensor` sha `2f119602…fb71eaa`；`active`/`running`；`MainPID=23754`；`NRestarts=0`；`ExecMainStatus=0`；5 s idle CPU delta=0；journal `assertion|rarray|sensor_device` 计数 0；failed units 0；coredump 仍 4 枚（零新增）；`boot_id=7849ba13-a943-4a80-a658-56c0d0b99b70` 全程未变；`apt-mark showhold` 含 `iio-sensor-proxy libssc-bin libssc2`；`GetAll` 属性正常（`AccelerometerTilt=face-up`）。设备 `/tmp/iio-442-reentrancy-20261229` 已清理；备份目录两份均保留。

## 4. 未证 / 未上机 / 未解

1. **已上机 / 已部署 / 已保留（原「未上机」项更新）**：`3.9-6elden` 已构建、备份、部署并真机验证 N=1×2 + N=3×3 全 PASS（§3.5）；设备最终态 = `iio-sensor-proxy 3.9-6elden` + `libssc2 0.4.4-2.1+0001-0003b`、`active`、`MainPID=23754`、`NRestarts=0`、`ExecMainStatus=0`、coredump 零新增。回滚 `3.9-5elden` deb 在设备 `/root/iio-442-backup-20261229-5elden/`。
2. **已证（真机）**：候选补丁在真机把 N=3 同 tick 3 对 pipeline 从「SEGV/挂起」变为「3 条 Claim 均 <19 ms 明确拒绝、服务无重启无新 core、pid 不变」（3/3 次）。**仍属间接证明**：真机未注入 libssc 内部 UAF 探针，只以「不再崩溃/挂起 + 不再递归嵌套（主机实测 max_depth=1）」为判据；若未来在 SSC 同步等待中出现新的重入路径（其他 driver 或未来代码绕过 `driver_set_polling`），仍需 libssc 侧修复。
3. **未做 coredump 分析**：2 枚今日 core（`…5581`、`…33141`）仍在设备 `/var/lib/coredump/`，未拉取；主机无 `aarch64-linux-gnu-gdb`/`gdb-multiarch`。崩溃点定位依赖 journal 栈帧 + 在机 0003b `.so` 反汇编 + 源码行号三方对齐。
4. **libssc 0004b 未复测**：`clear-report-id.patch` 只清子类 `report_id`，未触及父类覆盖 UAF；预计不能消除本崩溃，但未验证。候选 iio 侧防护不修复 libssc 内部缺陷（若其他调用者/未来代码在 SSC 同步等待中重入 `open/close`，仍需 libssc 提供非泵循环或 ctx 队列化修复）。
5. **上游检索（仅本地 drafts，未外发、未联网查重）**：`sensors-userspace/drafts` 中未见 re-entrancy / same-tick 递归泵循环同题草稿；`drafts/libssc-close-retry-20261228.md` 仅记录重复 close 的 stale `report_id` GLib critical（不同症状）；`reports/outbound-20261227.md` 显示已发的 `iio-sensor-proxy #442` 只讲 Claim 延迟应答，未提本崩溃。**未发任何新 issue/评论**。
6. **风险/注意**：`driver_set_polling` 合并状态只保留「最新」请求；若某类驱动要求中间状态必须被观察到（现有真实驱动均以 `measurement_id`/启用状态幂等，且 open/close 是同步完成），此假设在 SSC/iio 驱动成立；其他驱动未上机回归。

## 5. 真机测试方法注意（供后续上机）

- **不要在未含重入防护的版本上跑同 tick 多对 `Claim*`+`Release*`（N≥3）**：会把 `iio-sensor-proxy` 打成 SEGV/卡死；服务 unit 无自动重启（上轮实测 `failed` 或 `active` 卡死），需人工拉起：
  ```sh
  systemctl restart iio-sensor-proxy
  systemctl is-active iio-sensor-proxy
  systemctl status --no-pager iio-sensor-proxy | head -n 12
  journalctl -b -u iio-sensor-proxy -n 50 --no-pager
  ```
- 真机操作必须走 `device/scripts/device-lock.sh -w 300 bash -c '...'`，脚本 POSIX sh 整文件 `put` 到 `/tmp` 再 `sh`；任何 SEGV/挂起后先 `systemctl restart iio-sensor-proxy` 恢复并保存 journal/core 证据，严禁让设备停在 `failed`。
- 候选上机已完成（§3.5）：`3.9-5elden` 备份在设备 `/root/iio-442-backup-20261229-5elden/`（既有 `/root/iio-442-backup-20261229/` 仍是 `3.9-4elden`，不要混用）；回滚命令：`dpkg -i /root/iio-442-backup-20261229-5elden/iio-sensor-proxy_3.9-5elden_arm64.deb && systemctl restart iio-sensor-proxy`。当前设备最终版本 = `3.9-6elden`。

## 6. 产物与命令清单

- 新补丁/测试：`sensors-userspace/patches/iio-442-reentrancy-20261229/{0001-drivers-defer-reentrant-set-polling.patch,run-regression.sh,harness/iio-reentrancy-harness.c,harness/polkit-stub.c,harness/include/polkit/polkit.h,tests/test_iio_reentrancy.py}`
- 新脚本：`sensors-userspace/scripts/iio-442-reentrancy-20261229/{run-host-regression.sh,build-deb.sh,deploy.sh,backup.sh,readback.sh,run_tick.sh,same_tick_test.py}`
- 新证据（上机）：`sensors-userspace/reports/artifacts/iio-442-reentrancy-20261229/device/`（build/patches/bin + pre-readback/backup/deploy/p1,p3/final-readback）
- 证据：`sensors-userspace/reports/artifacts/iio-442-reentrancy-20261229/`（`RUNS.txt`、`SHA256SUMS`、`candidate-patch-stats.txt`、`root-cause/objdump-libssc-0003b.txt`、`logs/host-regression-20261229T023040Z.txt`、`run.*`、`old442/run.*`）
- 临时目录：`/tmp/iio-reentrancy-work`（仅补丁草稿编辑用，可删）；旧 `/tmp/iio-fdo`、`/tmp/iio-442-deb-20261229`、`/tmp/libssc2-0004b-20261229` 只读复用未改。
- 未改 `sensors-userspace/patches/iio-442-20261229/`、未改既有报告/artifacts/设备备份、未 git add/commit/reset/clean、零外发。
