# B34 iio-sensor-proxy 忙等 / SEGV：现有数据分析 + 可验证补丁（2026-12-21）

> 边界：**未上设备部署**（未装包、未重启服务）、**未 commit/push**、**未改内核**；改动只在
> `kernel/sensors/patches/` 与 `kernel/sensors/reports/`。
> 输入：`kernel/daily-next/platform/reports/iio-b34-*.md`（6 份）、`device/out/iio-b34/` 采集包、
> 现有 `iio-sensor-proxy-20261128/`（0001–0003 + `SENT-441.md`）、`/tmp/iio39src`、上游源码
> `iio-sensor-proxy` tag 3.9（`0085ddf`）与 `libssc` tag v0.4.4（`0cf77b9`，设备 `libssc2 0.4.4-2.1` 的来源）。

## 0. 数字结论

| # | 缺陷 | 归属 | 证据等级 | 补丁 | 验证读数 |
|---|---|---|---|---|---|
| L-1 | `sensor_open_ready()` / `sensor_close_ready()` 在 `g_task_return_error()` 之后读 `error->message`（use-after-free） | **libssc** | **已证实**：本机故障注入产出真实 `SIGSEGV_MAPERR` core + 设备反汇编 + 宿主 ASAN 复现 | `libssc-20261221/0001` | 源码/反汇编顺序吻合；ASAN probe 报 heap-use-after-free |
| L-2 | `ssc_common_wait_sync_context()` 用 `may_block=FALSE` 紧循环（无超时自旋，单核 100%） | **libssc** | **已证实**：strace 186,605–393,021 次 ppoll、gdb 主线程栈、反汇编 `w1=#0`、12-20 实例 99.8% CPU | `libssc-20261221/0003`（`FALSE→TRUE`；**不加超时**，见 §4） | 交叉编过 + 语义审查；**CPU 降幅需上机验证** |
| L-3 | 6 个传感器 `*_open_ready`/`*_close_ready` 失败时丢 `GError`（`g_task_return_boolean(task, FALSE)`） | **libssc** | **已证实（源码）**：12 处；与上游 #129 同族（#129 晚于 v0.4.4） | `libssc-20261221/0002` | 交叉编过；补 0002 后 `error` 不再为 NULL |
| I-1 | iio 3.9 的 `drv-ssc-{accel,light,compass,proximity}.c` 在失败分支直接解引用 `error->message`（11 处无空判） | **iio** | **源码级已证实**（L-3 + 3.9 源码）；**本机未观测到该栈**（14:45 core 落在 libssc 的 `g_log`，不是 iio） | `iio-sensor-proxy-20261128-v2/0001` | 静态门禁：未判空 `", error->message);` 在 3.9-3elden 源 **11** → 3.9-4elden 源 **0** |
| I-2 | 已发现但 `driver_open()` 尚未返回的类型收到 `Claim()`：`DEVICE_FOR_TYPE==NULL` → `driver_set_polling(NULL)` 断言、invocation 永不应答 | **iio** | **源码级已证实** + 上游 **#441**（sheng 机复现）；本机 E2 未复现（claim 未送达） | `iio-sensor-proxy-20261128-v2/0002` | 交叉编过（`-Werror` 通过）；代码路径审查 |
| S-2 | 同一持留 sender `Claim/Release/Claim` 导致嵌套 `open_sync` 栈增长（`[stack]` 135,168→380,928 B） | iio+libssc 交互 | **已证实存在，但非现实崩因**：`LimitSTACK=infinity` + 栈下 ~4.2 GB 空洞；自然自旋 `[stack]` 恒 132 KiB | **不修**（结构性；L-2 只降 CPU，不切断重入） | — |
| — | **12-20 18:56:34 自然 SEGV 根因** | — | **未证实 / 无法唯一归因**（无 core：当时 `core_pattern=core`、`LimitCORE=0`） | — | 见 §5 |

**一句话**：现有数据能钉死的是 **libssc 侧两个可修缺陷**（L-1 UAF 有真实 core、L-2 无超时自旋有 strace/gdb/反汇编）
和 **iio 侧两个源码级缺陷**（I-1 NULL 解引用、I-2 启动期 claim 窗口）；12-20 自然崩落在这些候选里但**没有当时 core，不能唯一归因**。
本轮产出 5 枚补丁（iio 2 枚叠在历史 0001–0003 上、libssc 3 枚），重建了 iio arm64 deb（47,472 B / sha256 `8e2017…`），
libssc 交叉编译通过并跑了 `tests-no-service`。

## 1. 逐项『已证实 / 未证实』

### L-1（libssc）错误日志 UAF — **已证实（本机真 core）**

- 源码 `libssc-sensor.c:108-112`（disable）/`:170-174`（enable），v0.4.4 原文：
  ```c
  if (!ssc_client_send_finish (self, result, &error)) {
      g_task_return_error (task, error);      /* error 所有权交给 task */
      g_clear_object (&task);
      g_debug ("Sensor enable request failed: %s", error->message);  /* 已失效 */
      return;
  }
  ```
- 设备 `libssc.so.2`（sha `c45bc140…`）反汇编 `device/out/denial-sensors-20261218/libssc.dis.txt:4617-4635`：
  `0x9718 bl g_task_return_error` → `0x9728 ldr x0,[sp]` → `0x9738 ldr x3,[x0,#8]` → `0x9740 bl g_log`
  （格式串 rodata `0xfe40` = `"Sensor enable request failed: %s"`）——与 14:45 core 栈
  `__vasprintf_chk ← g_log ← libssc+0x9744` 逐条对上（`audit-active-trigger` §4）。
- 为什么 `error` 会失效：`g_task_return_error()` 把 error 交给 task；若此时在同一 context 内**同步完成**
  （`g_task_return()` 的 `g_task_return_now()` 分支，`glib/gio/gtask.c:1416-1437`），task 的 callback
  （iio 场景里是 `light_open_ready` 一类）会立即 `g_task_propagate_boolean()` 拿走并释放 error，
  回到 `sensor_open_ready` 时 `error->message` 就是已释放内存（core 里 fault addr `0xda55caea32d5b480` 是垃圾值）。
- 宿主 ASAN 复现：`patches/libssc-20261221/artifacts/probe-uaf-sync.c`
  （GTask 同步完成链 + 回调释放 error + 读 `error->message`）⇒ `AddressSanitizer: heap-use-after-free`
  （输出 `probe-uaf-sync-output.txt`）。
- 修法：`g_debug` 移到 `g_task_return_error()` 之前（`libssc-20261221/0001`）。

### L-2（libssc）无超时自旋 — **已证实**

- `libssc-common.c:52-60`（v0.4.4）：`while (!ctx->finished) { unlock; g_main_context_iteration(default, FALSE); lock; }`。
- 设备反汇编：`+0x830c` 载入 `w1=#0`（may_block=FALSE）；全 `.so` 唯一 `g_main_context_iteration` 调用点
  `+0x8310`，被 20 个 `*_sync` 包装复用（历史调研 §4）。
- 现场读数：`strace -c -p` 186,605 次 ppoll / 3.082 s（另一快照 393,021 / 11.046 s），ppoll 占 99.99% syscall 时间；
  主线程栈 `ppoll ← g_main_context_iteration ← libssc+0x8314 ← ssc_sensor_proximity_open_sync+0x5c ← iio+0xd8a4`；
  12-20 实例 `3h24m25.853s CPU / 3h24m52.940s wall = 99.8%`；`systemctl restart` 卡 `deactivating` ~84 s 靠 SIGKILL。
- 触发已可确定性复现：空闲 iio 上 `ClaimProximity` ⇒ 100% 单核（`audit-active-trigger` §2）；独立 `ssccli --sensor proximity` rc=124。
- 修法（`0003`）：`may_block=FALSE → TRUE`，把零超时自旋变为在 context 里阻塞等待（有事件就醒来再查 `finished`），
  语义（未完成不返回）不变。**明确不加超时**：提前返回会让仍挂起的 async 回调持有已销毁的栈上 `SyncContext`
  （22 个调用点全传 `&ctx`，且 iio 传 `cancellable=NULL`，无法可靠取消）→ 属于上游 API 改造，本轮不落未验证改动。

### L-3（libssc）丢 GError — **已证实（源码）**

- 6 个 `libssc-sensor-*.c` 的 `*_open_ready` / `*_close_ready` 共 12 处：
  `g_autoptr (GError) error = NULL; if (!parent_finish(..., &error)) { g_task_return_boolean (task, FALSE); ... }`
  ——error 被局部 autoptr 释放、task 只带 FALSE；`g_task_propagate_boolean()` 对“非 error 的 FALSE”不动 `*error`。
- 上游 #129 标题即 “iio-sensor-proxy crashes (`SIGSEGV` on `error->message`) … when the SLPI briefly does not answer”，
  但 merge 于 2026-07-27，晚于 v0.4.4（2026-06-27）⇒ 在机 `0.4.4-2.1` 无此修复。
- 修法（`0002`）：有 error 时 `g_task_return_error (task, g_steal_pointer (&error))`，否则保留 FALSE 回退。

### I-1（iio）`error->message` 无空判 — **源码级已证实，本机未观测到该栈**

- 3.9 源码：`drv-ssc-accel.c`（87/117/129）、`drv-ssc-light.c`（71/95/105）、`drv-ssc-compass.c`（71/98/108）、
  `drv-ssc-proximity.c`（73、108；只有 98 已有 `error ? error->message : "UNKNOWN"`）。共 **11** 处无判空。
- 触发条件：某次 `*_sync()` 返回 FALSE/NULL 且 `error == NULL`（L-3 情况下必然；或上游 #129 描述场景）。
- 诚实分层：本机 14:45 的 SEGV core 栈顶在 **libssc** 的 `g_log`（L-1），不是 iio 的 `g_warning`；
  因此 I-1 是“源码可证、未在本机 core 中出现”的缺陷。修它成本低、行为只是把 NULL 解引用换成 `"UNKNOWN"` 日志，
  且与 3.9 自己在 proximity:98 的写法一致（`v2/0001`）。
- 包内验证：静态检查 11→0；`-Werror` 编译通过。

### I-2（iio）已发现/正在 open 期间的 Claim 窗口 — **源码级已证实 + 上游他机复现，本机未复现**

- 3.9 原码：`name_acquired_handler()` 在**同一个 for 循环**里 `g_ptr_array_new()` + `driver_open()`（SSC 的
  `ssc_*_new_sync()` 会泵 GMainContext）；而 `handle_generic_method_call()` 只判 `driver_type_exists()`（`find_sensors()`
  已置位），于是对“已发现、尚未 open 完”的类型：`DEVICE_FOR_TYPE()==NULL` → `driver_set_polling(NULL, TRUE)`
  命中 `drivers.h:131 g_return_if_fail (sensor_device)` 断言并返回；invocation 留在 delayed 数组里但轮询从未启动 →
  永不应答。`client_release()` 同理会 `driver_set_polling(NULL, FALSE)`。
- 上游 #441（open，2026-12-15）在 Xiaomi Pad 6S Pro 复现同一断言（`rarray` / `sensor_device`），并给了 4 处修法。
- 本机证据状态：E2（重启后早期 `ClaimProximity`）因总线名尚未注册而未送达（`name … was not provided by any .service files`），
  本机没有直接复现该断言；但 12-21 两次自然自旋的栈与 #441 的机制同源（同一条 `g_main_context_iteration` 泵）。
- 修法（`v2/0002`）：两处 `driver_set_polling` 判空 + `name_acquired_handler()` 在 `driver_open()` 返回后若该类型
  已有 clients 则 `driver_set_polling(TRUE)`（各驱动 `set_polling(TRUE)` 都自带幂等 guard：`measurement_id`/`timeout_id`/
  `watcher_id` 已在则直接返回，重复调用安全）。

### S-2 嵌套栈增长 — **已证实存在，但不是现实崩因，不修**

`audit-active-trigger` §3：同一 sender `Claim→Release→Claim` 310 次/110 s，`[stack]` 135,168 → 249,856 → 380,928 B；
`LimitSTACK=infinity` 且栈下方 ~4.2 GB 空洞 ⇒ 合理时间内不可能栈溢出；自然自旋实例 `[stack]` 恒 132 KiB（两次快照）。
根因是 libssc 同步等待泵 main context 导致 D-Bus 重入（与 #441 同族）；`0003` 只消除 CPU 空转，不改变重入。
本轮不引入 iio 侧“禁止重入”改造（无证据表明需要、风险大）。

### 未证实 / 不修清单

- **12-20 自然 SEGV 的精确根因**（§5）。
- **S-3 陈旧指针 UAF**（libssc proximity 重复 `g_signal_connect`、`g_idle_add` 的 `ctx->sensor` 未 ref）：
  只有源码推断，无本机 core/日志命中 ⇒ 未修。
- **libssc 超时**（`ssc_common_wait_sync_context` 加 deadline）：需改 22 个调用点的取消/生命周期语义，未做；
  可作为上游建议（配合 #130/#133）。
- `iio` 侧 `sensor_open_ready` 成功路径 task 归属等其它可疑点：未证实，未动。

## 2. 现有 0001 与上游 #441：关系与差异

| 项 | 历史 0001（`claim-race-defer…`） | 上游 #441 提案 | 本轮 `v2/0002` |
|---|---|---|---|
| `delayed[]` 数组创建 | 移到 `bus_acquired_handler()`（早于总线名可见） | 在 `name_acquired_handler()` 循环前一次性建好 | 沿用 0001（不动） |
| Claim 落在 `find_sensors()` 完成前（类型未发现） | 挂进 `pending_claims[]`，发现完成后转真 claim；确实不存在则回 `NOT_SUPPORTED`（修 #437/#764 幽灵 claim） | 不处理（仍会记录 client 并回成功） | 沿用 0001 |
| Claim 落在“已发现、`driver_open()` 未返回”（`DEVICE_FOR_TYPE==NULL`） | **未覆盖**：仍进迟到分支→`driver_set_polling(NULL)` 断言 + invocation 无人应答 | 两处判空 + open 后按 `clients[]` 启动轮询 | **新增这两类守卫**（= #441 剩余部分） |
| `client_release()` 设备为 NULL | 未覆盖 | 判空 | 判空 |
| 重复 Claim / Release / vanished 语义 | 未改真 claim 路径 | 未改 | 未改 |

⇒ 0001 与 #441 **互补而非冲突**：0001 修“发现前”并修正语义（NOT_SUPPORTED），#441 修“已发现未 open”；
v2 = 历史 0001–0003 原样 + `v2/0002`（#441 剩余 hunk）。

## 3. 补丁清单

### 3.1 iio-sensor-proxy（目录 `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/`，版本 `3.9-4elden`）

| 文件 | 内容 | diffstat |
|---|---|---|
| `0001-ssc-guard-null-error-message.patch` | 4 个 `drv-ssc-*.c` 共 11 处 `error ? error->message : "UNKNOWN"` | 4 files, 11 insertions(+)/11 deletions(-) |
| `0002-main-claim-during-driver-open.patch` | `client_release` / Claim 路径判空 + `name_acquired_handler` open 后启轮询 | 1 file, 19 insertions(+)/2 deletions(-) |
| `build-arm64-deb.sh` | 交叉构建脚本：3.9 tag → 历史 0001–0003 + 本目录 2 枚 → 合并 sysroot → meson → deb | 可重跑（本轮实跑通过） |
| `artifacts/iio-sensor-proxy_3.9-4elden_arm64.deb` | 重建包 | **47,472 B**，sha256 `8e201755de38299b2c4d78057192f9b948f3aa268fcf80c8ee1e844852dbb8b2` |
| `artifacts/iio-sensor-proxy-3.9-4elden-arm64.bin` | 包内二进制 | **156,664 B**，sha256 `45d42e5c275bfe2b0cdcec7daf1705536b03daef965c71d8fde3f553bd813ffc` |
| `artifacts/verify-20261221.txt` | 验证读数（hash/NEEDED/GLIBC/静态门禁/werror） | — |

历史 3 枚（`../iio-sensor-proxy-20261128/000{1,2,3}`）**原样保留、未改动**；`SENT-441.md` 保持工作区既有状态未动。

### 3.2 libssc（目录 `kernel/sensors/patches/libssc-20261221/`，基线 tag `v0.4.4`）

| 文件 | 内容 | diffstat |
|---|---|---|
| `0001-sensor-fix-use-after-free-on-failed-enable-disable.patch` | 2 处日志移到 `g_task_return_error()` 之前 | 1 file, 6+/2- |
| `0002-sensor-propagate-GError-from-open-close-ready.patch` | 12 处失败分支传播 `GError`（保留 FALSE 回退） | 6 files, 48+/12- |
| `0003-common-block-in-main-context-while-waiting.patch` | `may_block` FALSE→TRUE + 注释 | 1 file, 5+/1- |
| `artifacts/probe-uaf-sync.c` / `probe-uaf-sync-output.txt` | L-1 的宿主 ASAN 复现（阴性/阳性对照） | — |
| `README.md` | 证据、apply 顺序、验证、未做项 | — |

**libssc 未重建 deb**：Debian 包需要 `debian/` 目录（`apt-get source libssc` 的 `0.4.4-2.1` 源包），本轮只做了
tag v0.4.4 源码交叉编译 + 测试，不冒充可装包。

## 4. 验证读数（阳性 / 阴性对照）

| 对照 | 命令/方式 | 读数 | 结果 |
|---|---|---|---|
| **正**：iio 交叉编译 | `build-arm64-deb.sh /tmp/b34-fix/v2build`（5 枚补丁全部 `patch -p1`） | 编译 rc=0；产出 deb + bin；NEEDED 9/9 与在机 3.9-1 一致；最高 GLIBC 2.38（机 2.41） | 通过 |
| **正**：`-Werror` | 同源 `meson setup -Dwerror=true` + compile | rc=0（无 warning） | 通过 |
| **负/正**：I-1 静态门禁 | grep `", error->message);` on `src/drv-ssc-*.c` | 3.9-3elden 源 = **11**；3.9-4elden 源 = **0** | 通过 |
| **正**：libssc 交叉编译 | `meson` with `protoc-gen-c 1.5.1` + trixie arm64 依赖（qmi-glib 1.36.0 等，下载到 `/tmp/b34-fix/debs`） | rc=0，含 tests 与 mocking | 通过 |
| **正**：libssc 单测（可跑的） | `qemu-aarch64 -L <sysroot> build/tests/tests-no-service` | `ok 1 /libssc/sensor/no-service`（走 `ssc_sensor_proximity_new_sync` 失败路径，断言 `error != NULL`） | 通过 |
| **正**：L-1 复现 | 宿主 `gcc -fsanitize=address probe-uaf-sync.c` → 运行 | `heap-use-after-free`（`trigger` 第 27 行读 `error->message`，释放点在 `child_cb` 的 `g_error_free`） | 通过 |
| **负**：无补丁 libssc 的 UAF | probe 的 `child_cb` 只传播+释放 error（模拟 0.4.4 的 `light_open_ready`） | 同上即复现；0001 改顺序后该读不再发生 | 通过 |
| 未跑 | libssc 的 `tests-light/accelerometer/...`（mock QRTR server） | 宿主内核无 `AF_QIPCRTR`，需上机/带 qrtr 环境 | 未跑 |
| 未做 | 设备部署 / 重启 / A/B CPU 读数 | 按边界未上机；`0003` 的 `ppoll` 是否归零需上机观测 | 待上机 |

（构建走宿主交叉工具链，非设备；`build-w` 与 `v2build` 的 `/tmp` 目录为一次性工作目录。）

## 5. 12-20 自然 SEGV 为什么不能唯一归因（诚实记录）

- 事实：12-20 18:56:34 `signal=11/SEGV`、`Result: signal`、CPU 3h24m25.853s / wall 3h24m52.940s；
  当时 `core_pattern=core`、`systemd-coredump` 未装、忙等实例 `Max core file size 0`（`audit-active-trigger` §0）
  ⇒ **结构上不可能留下 core**；事后 `LimitCORE=infinity` + systemd-coredump 布设到 12-21 才生效。
- 无 core 下能说的：
  1. 该实例从启动到崩几乎一直在自旋（总空闲 ≤27.09 s）⇒ 崩前它处于 L-2 自旋态（已证实机制）。
  2. 在自旋态下崩溃路径候选：
     - **L-1**（libssc `sensor_open_ready` UAF）：需要一次**失败**的 enable/disable；本机故障注入证明同一路径产出
       真实 `SIGSEGV_MAPERR` core（`audit-active-trigger` §4），且栈顶就是 `g_log` 格式化 `error->message`。
       这是唯一在本机**实测复现到真实 SIGSEGV core** 的同族路径 — 但自然崩当时是否发生了 enable/disable 失败，**无日志可证**（该 boot 该 unit 全 boot 仅 5 行 systemd 事件，无应用日志）。
     - **I-1**（iio `error->message` NULL 解引用）：需要一次返回 FALSE 且 `error==NULL` 的 sync 调用（L-3 情况下必然）。
       本机未观测到该栈；与 L-1 的区别是崩点应在 iio 的 `g_warning` 而非 libssc 的 `g_debug`。
     - **S-3** 陈旧指针 / 堆破坏：源码可疑但无任何现场证据；S-2 栈溢出已排除（LimitSTACK=infinity、4.2 GB 空洞、自然实例栈恒 132 KiB）。
  3. 因此：**12-20 自然 SEGV 无法在候选间唯一归因**。可确定的是它发生在 L-2 自旋的运行态里；L-1 与 I-1
     都是真实代码缺陷、本轮均已修，但**不能宣称“已修复 12-20 崩因”**（只能写“已修两条可证的崩溃/自旋路径”）。

## 6. 未做 / 需上机 / 建议

- **上机（需设备窗 + 用户放行 + 备份/回滚）**：
  1. 装 `iio-sensor-proxy_3.9-4elden_arm64.deb`（`dpkg -i`；回滚 `apt-get install --reinstall iio-sensor-proxy=3.9-1`；
     注意 `deploy-iio-sensor-proxy-patches.sh --check` 可复用）。
  2. libssc 需先从 Debian 源码包 `0.4.4-2.1` 打 3 枚补丁重建 `libssc2` deb 再装（本轮未产包；回滚同法）。
  3. 上机判据（单变量）：空闲 iio 上 `ClaimProximity` 后 5 s `utime+stime` 增量，补丁前 **~500 ticks（100%）**，
     补丁后应 ≈0（`may_block=TRUE` 阻塞）；以及故障注入（关 QRTR fd 后 `ClaimLight`）应只告警不再出 SEGV core。
- **上游**：`SENT-441.md` 回帖草稿可补一句“v0.4.4 的 `sensor_open_ready` 有 UAF、wait_sync 无超时（仅改 may_block 未加超时）”，
  另建议在 libssc 开 issue 记录 L-1/L-2/L-3（#129/#133 之后的 release 仍未含）；外发仍走 `send-approval.sh --request`。
- 若后续拿到带 `-g` 的 `libssc`/`iio` 符号与自然 core，可按 §5 判据直接落到 L-1/I-1/S-3 之一。

## 7. 文件指针

- 报告：`kernel/daily-next/platform/reports/iio-b34-fix-analysis-20261221.md`（本文件）
- iio v2 补丁集：`kernel/sensors/patches/iio-sensor-proxy-20261128-v2/{README.md,build-arm64-deb.sh,0001-ssc-guard-null-error-message.patch,0002-main-claim-during-driver-open.patch,artifacts/}`
- libssc 补丁集：`kernel/sensors/patches/libssc-20261221/{README.md,0001-…,0002-…,0003-…,artifacts/probe-uaf-sync.c,artifacts/probe-uaf-sync-output.txt}`
- 历史补丁（未改）：`kernel/sensors/patches/iio-sensor-proxy-20261128/`
- 一手证据：`device/out/iio-b34/`（collect-20261221-*）、`device/out/denial-sensors-20261218/libssc.dis.txt`
