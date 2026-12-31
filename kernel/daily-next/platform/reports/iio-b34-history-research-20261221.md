# Research: iio-sensor-proxy / libssc 忙等 + SEGV —— 历史取证、源码根因与上游落点（2026-12-21）

> 只读研究；未改设备、未改仓库、未 commit、未外发。
> 唯一设备访问 = 一次只读探测（`device/scripts/device-ctl ssh`，经 device-lock，13:17 CST 前后），其余全部读宿主文件 + 只读网络。
> 本报告**未写入** `kernel/sensors/reports/`（按运行方「输出路径唯一」约定，只落到本文件；父会话可自行拷贝到仓库路径）。

## Summary

1. **P0（真实 SEGV coredump / 崩溃栈）= 仍然没有**：全历史检索（仓库全部 topic + `~/backup/y700-meta-20261221` + `device/out/iio-b34` 三批采集包）**没有任何 iio-sensor-proxy 的 core / 可靠 SEGV 栈**；唯一活进程 core 是做现场时抓的 47 MB `live.core`（忙等态），`/var/lib/systemd/coredump` 里只有 B34 正/负对照用 `/usr/bin/dash` 的 5–6 份假 core。12-20 18:56:34 那次 `signal=11/SEGV` 当时 `core_pattern=core` + `LimitCORE` 默认（实测 0）⇒ 结构上不可能留下 core。
2. **忙等根因已在源码+反汇编双证据上钉死**：libssc 0.4.4 的 `ssc_common_wait_sync_context()` = `while(!finished){ unlock; g_main_context_iteration(g_main_context_default(), FALSE); lock; }` —— 无超时、`may_block=FALSE` ⇒ 每次迭代一次 0 超时 `ppoll`，异步回复不到就永久 100% 单核。20 个 `*_sync` 包装全部走它。现场的 `libssc.so.2+0x8314` 正是它的唯一 `g_main_context_iteration` 调用点，`+0xbc6c` 是 `ssc_sensor_proximity_open_sync+0x5c`。
3. **上游已有精确对口的 issue（不是 hexagonrpc PR #31）**：iio-sensor-proxy **#441**（open，2026-12-15，h4rm00n）「Claim() 落在启动 discovery 期间 → SSC 同步等待里重入 → **spins (high CPU) or segfaults, ignores SIGTERM**」= 我们的现象全集；libssc **#130**（已关）/ **#133**（2026-09-09 合入）与 **#129**（2026-07-27 合入）是两条已修但**都不在 v0.4.4（2026-06-27，Debian 0.4.4-2.1 就是它）里**的缺陷。

## Findings

### 1 历史记录检索（共定位 **15 份**相关记录；**0 条 P0**）

| # | 路径 | 与本任务相关的事实 | 类型 |
|---|---|---|---|
| R1 | `kernel/daily-next/platform/reports/iio-b34-evidence-plan-20261221.md` | 12-20 18:56:34 `signal=11/SEGV`；`3h24m25.853s CPU / 3h24m52.940s wall`（99.8%）；`Duration=3h24m52.9s`；unit `Type=dbus`/`static`/**无 Restart=**；当时 `core_pattern=core`、无 core；同秒旁证（18:56:33 `ydotoold` 建 `input39` + novatek 面板固件，因果未证实） | 报告 |
| R2 | `kernel/daily-next/platform/reports/iio-b34-device-run-20261221.md` | 12-21 pid 1628019：5 s +500 ticks=100%；strace 100% ppoll（186,605/3.08 s、393,021/11.05 s）；bt 主线程 `g_main_context_iteration→libssc→ssc_sensor_proximity_open_sync`；重启卡 deactivating ~80 s；新 pid 0% CPU | 报告 |
| R3 | `kernel/sensors/reports/hw-route3-exec-20261220.md` §4 | **12-20 15:31:41 同一秒** `Started elden-sensorspd.service`（PID 878）与 `iio-sensor-proxy`（pid 888）——崩的那枚实例是 **boot 首秒起**；boot_id `72adb789-f9a9-4f97-8bfa-12b0451916f0` | 报告 |
| R4 | `kernel/sensors/reports/sensorproxy-sync-boot-policy-20261219.md` | `elden-sensorproxy-sync` 曾 240 s 超时；`iio` 是 `static`/常 active；三属性 true 的基线 | 报告 |
| R5 | `kernel/sensors/reports/hexagonrpc-pr31-device-run-20261221.md` §1 | 首跑 `HasProximity=b false`（iio 早于 attach 自起、discovery 未就绪）⇒ claim/attach 时序问题在本机**可复现** | 报告 |
| R6 | `.../hexagonrpc-pr31-hardware-verify-20261220.md`、R7 `.../hexagonrpc-pr31-device-prep-20261221.md` | 设备基线与 overlay/attach 的每次变更；12-20 15:31 boot 的对照读数 | 报告 |
| R8 | `kernel/sensors/patches/iio-sensor-proxy-20261128/README.md` | 3.9-1（Debian，在机）/3.9-2elden/3.9-3elden 谱系与 0001 claim-defer / 0002 / 0003 补丁 —— **在机跑的是原版 3.9-1（sha `dbe9ee03…69e6`），补丁未部署** | 备料 |
| R9 | `device/pitfalls/sessions/603-…幽灵claim…md`（#764） | iio 重启竞态：claim 早于 `find_sensors()` ⇒ 静默成功但不采样；客户端不再重试 | pitfall |
| R10 | `phosh/pitfalls/sessions/606-…永不重claim.md`（#767） | phosh 只监听两个属性 ⇒ 代理重启后不重 claim | pitfall |
| R11 | `kernel/sensors/pitfalls/sessions/16-…iio-sensor-proxy启动时序.md` | 启动时序类老账 | pitfall |
| R12 | `~/backup/y700-meta-20261221/TASKS/dim/D22.md` | **遗留 = `iio-sensor-proxy` 18:56:34 SEGV（signal 11；崩前 CPU≈wall 3h24m ⇒ 疑似忙等）⇒ ledger B34** | 元数据 |
| R13 | `~/backup/y700-meta-20261221/HISTORY/days/2026-12-20.md`、`TASKS/sessions/2026-12-20-第144轮-…md` | B34 立项当天（12-20 15:25–15:34 阶段二 PASS → 18:56 崩） | 元数据 |
| R14 | `kernel/sensors/archive/20261219-reports-old/sensors-ssc-restored-20261127.md` | **同栈内存破坏前例**：`hexagonrpcd-patched` attach 末尾 `free(): invalid next size (fast)`（`SIGABRT`）⇒ 同信号链上早有过堆破坏，但**不是 iio**、且已由 `Restart=on-failure` 掩住 | 归档报告 |
| R15 | `device/out/iio-b34/{check,arm,status}-*.log` + `10-b34-core.conf` + `ARMED-20261221-125452.txt` | 12:51 check：`core_pattern=core`、`LimitCORE` 空、`systemd-coredump absent`；12:52 arm：装工具 + 置 `core_pattern=systemd-coredump` + drop-in `LimitCORE=infinity`（正/负对照过）；采集包三批 | 现场日志 |

结论：**历史记录里没有 P0**（无 coredump、无 SEGV 栈、无崩溃点定位、无 3.9-3elden 崩溃记录）。全部结论停在 P1/P2。

### 2 P0 证据状态（直接证据）

- 宿主三批采集包里**除 `live.core` 外没有 iio 的 core**：`find device/out/iio-b34 -iname '*core*'` 仅命中 2 份 `live.core`（47,036,984 B，pid 1628019 忙等态）。`coredump-list.txt` 里 6 条全是 `/usr/bin/dash`（B34 自身正/负对照，`b34-segv.sh`）。
- 设备现查（只读）：`/var/lib/systemd/coredump` 只有 `core.sh.*`×3 + `core.b34-segv\x2esh.*` 等对照件；`n` 无 iio。
- 12-20 那枚崩的进程**不可能有 core**：抓到的同一批 `proc-limits` 显示 `Max core file size 0`（drop-in 是 12:52 才写的），且 `check` 当时 `core_pattern=core`。
- **现在 armed 的只有 pid 1110**（`LimitCORE=infinity` + `core_pattern=systemd-coredump`；`ARMED.txt` 已落）⇒ 下一次它崩才会落 P0。

### 3 时间线（可复核的重复形态）

| 事件 | 证据 | 读数 |
|---|---|---|
| 12-20 15:31:41 boot：`elden-sensorspd` 与 `iio` 同秒起 | R3 + R1 `journal-unit.txt` | iio 实例 1，从 t=0 就满载 |
| 12-20 18:56:34 `signal=11/SEGV`，unit `failed`（无 Restart 不自起） | R1 | 3h24m25.853s CPU / 3h24m52.940s wall = **99.8%**；内存峰 18.6 M；journal 该 unit 全 boot 仅 5 行 |
| 12-21 10:43:05 人工起 → pid 1628019 | R2 `meta.txt` + `check-125021.log` | 2h08m 内累计 `utime+stime = 396168+96119 = 492287 ticks = 4923 s` ⇒ **均值 64.2%**（≠ 100%，说明是**中途被触发**或间断，不是启动即死循环）；三属性已 true |
| 12-21 12:50:54 gdb/strace/gcore | `collect-…-125133` | 主线程 `ppoll ← g_main_context_iteration ← libssc+0x8314 ← ssc_sensor_proximity_open_sync+0x5c ← iio+0xd8a4`；`[stack]` VMA = `0x21000`（132 KiB，上限 8 MiB） |
| 12-21 12:55:29 spin 快照 | `…-125529-spin-1628019` | 275 s 内 +26846 ticks = **97.5% 单核**；`[stack]` VMA **未变**（132 KiB） |
| 12-21 12:55:55 restart | `monitor.log` | `active→deactivating` 12:56:03 起，12:57:19 才换 pid ⇒ ~84 s 靠 SIGKILL（SIGTERM 被忽略） |
| 12-21 13:10:44 现态 pid 1110 | 本轮只读探测 | active/running NRestarts=0；`utime+stime=724 ticks`（~0.5% 当前 boot）⇒ **现不忙等**；`[stack]` 132 KiB；`sensorspd` enabled/active；timer active；`core_pattern=systemd-coredump`、`LimitCORE=infinity` |

重复性：**两次运行都出现「单核 ~100% + 只回 ppoll + SIGTERM 无效」**；一次 3h24m 后 SEGV、一次至少 2h 未崩（被人工重启）。「启动即 99.8%」（12-20）与「启动后 64% 均值、栈在 claim 路径」（12-21）**形态不同**，很可能对应两条不同入口（见 §4）。

### 4 源码 + 反汇编：为什么 100% 自旋，SEGV 可能在哪

设备侧二进制已按 sha 对上（`device/out/iio-b34/collect-…/bundle/`）：
- `bin/iio-sensor-proxy` `dbe9ee038ce5811417fc4f5c1f302c4961c279da26cafb92fee607572ecc69e6`（68704 B，= Debian `3.9-1`，无 debug）
- `usr/lib/aarch64-linux-gnu/libssc.so.2` `c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9`（= `libssc2 0.4.4-2.1`）

**(a) 自旋机理（直接证据：反汇编 + 上游源码逐行对齐）**

- libssc `+0x82e0`（`ssc_common_wait_sync_context`，v0.4.4 源码 `src/libssc-common.c:52-60`）：
  `g_mutex_lock; while(!finished){ g_mutex_unlock; g_main_context_iteration(g_main_context_default(), FALSE); g_mutex_lock; }` —— **`w1=#0`（may_block=FALSE）在 `0x830c` 直接可见**；**无超时、无 `g_cond_wait`**（`g_cond_signal` 在回调 `+0x8340` 里发了但没人等）。
- 它是 libssc 里**唯一**的 `g_main_context_iteration` 调用点（全 .so 1 处），被 **20 个调用点**复用（六个传感器的 `*_open_sync` / `*_new_sync` 等）。
- `GLib`：`g_main_context_iteration(ctx, FALSE)` ⇒ `timeout=0` ⇒ 每轮一次 0 超时 `poll`（= `ppoll`）。实测 `11.046 s / 393021 = 28.1 µs/轮`、`3.082 s / 186605 = 16.5 µs/轮`，与「每轮一次 `ppoll(0)` + glib prepare/check」完全吻合。
- `+0x82a0`=init（`g_mutex/g_cond` + `result=NULL(+24)`、`finished(+32)`）、`+0x8340`=回调（`g_object_ref(result)`、`finished=1`、`g_cond_signal`）、`+0x8390`=clear，与 v0.4.4 源码一一对应。
- iio 侧 `+0xd8a4` 是 `bl ssc_sensor_proximity_open_sync@plt` 的下一条指令，紧邻 `'Opening SSC proximity sensor failed: %s'` / `'UNKNOWN'` 字串（`0x10aa0/0x10a88`）⇒ 对应 `drv-ssc-proximity.c` 的 `ssc_proximity_set_polling(TRUE)`（上游 3.9 第 91 行 `g_signal_connect("measurement")`、第 97 行 `open_sync`）⇒ **这枚实例的忙等是被 `Claim*` 路径拉进去的**（不是 discovery）。
- 触发条件因此是：**`*_open_sync` 的异步回复永不到达** ⇒ 若 SSC/DSP 不应答（或该 QMI 事务丢了），`finished` 永不置 1，线程永远自旋。同时 SIGTERM 处理也跑不动（主线程回不到外层 `g_main_loop_run`）⇒ 与「deactivating 卡 ~84 s 靠 SIGKILL」一致。

**(b) SEGV 候选（分层，未证实）**

| 候选 | 依据 | 与现象的贴合度 |
|---|---|---|
| **S1 `error->message` 空指针**（libssc #129 + iio 3.9 未加空判） | 3.9 的 `drv-ssc-{accel,light,compass}.c` 在 open/close 失败分支直接 `g_warning("… failed: %s", error->message)`（:87/:117/:129、:71/:95/:105、:71/:98/:108）；libssc 0.4.4 的 `*_ready` 走 `g_task_return_boolean(task, FALSE)` ⇒ `error` 留 NULL（#129 才改）。**proximity 例外**：3.9 已有 `error ? error->message : "UNKNOWN"`（二进制里 `0x10a88` 有该串）⇒ **proximity 失败不会走 S1** | 高（但需一次**别的传感器**的 open/close 失败；正好可在「一个传感已在 spin、另一路 claim 失败」时发生） |
| **S2 嵌套 dispatch 无界递归 → 栈溢出** | `g_main_context_iteration(default, FALSE)` 在自旋期间**会派发所有默认上下文源**（包括同一进程的 D-Bus method handler）。每个新 `Claim*` 在自旋栈顶再进一层 `open_sync`，外层永不返回 ⇒ 栈只增不减。判据：`[stack]` VMA 增大；**当前未观察到增长**（12:50→12:55 恒 132 KiB），所以「事后才崩」只在有成串 claim 时成立 | 中（可主动验证：claim 压测 + 看 `[stack]` VMA） |
| **S3 陈旧指针 UAF（libssc 侧）** | ① `ssc_sensor_proximity_open()` 每次 open 都 `g_signal_connect(client,"report",…,self)` 且**只在 close 断开最后一个 `report_id`**，`report_id` 被覆盖 ⇒ 多次 claim/release 后 client 上残留指向已释放 `self` 的 handler；② `report_received` 里 `g_idle_add_full(emit_signal, ctx)` 的 `ctx->sensor = sensor` **未 ref**，若 idle 执行前 sensor 被 `ssc_proximity_close()` 释放 ⇒ `g_signal_emit` 打空。而 v0.4.4 = 无 #133 的 `g_clear_signal_handler` 清理 | 中（需 proximity 上报 + close 与 idle 交错；3h24m 后崩符合稀有竞态） |
| S4 其他（GLib 迭代重入下的对象竞态） | 只有推测，没有代码级落点 | 低 |

**P0 真正需要的那一条**（照 B34 方案的口径，不降格）：**`/var/lib/systemd/coredump/core.iio-sensor-prox.*.zst` 落盘（`signal 11`）+ `thread apply all bt full` 里能指到 PC 的模块与偏移（可映射到符号）**。有了它，S1/S2/S3 立刻二选一：栈顶在 `g_warning`/`strlen` ⇒ S1；栈深异常、重复 `g_main_context_iteration … open_sync` 帧 ⇒ S2；栈顶在 `g_signal_emit`/`g_type_check_instance_is_a`/`report_received` ⇒ S3。**次优**：在设备上用 device gdb（18.1）attach 到正在 spin 的进程并对 claim 压测取一次 `bt full`（仍不算 P0，但能把竞态钉住）。

### 5 源码/符号就绪度（绝对路径）

| 项 | 状态 | 路径 |
|---|---|---|
| 设备二进制（sha 对齐） | **齐** | `/home/xuqianhui/y700-elden/device/out/iio-b34/collect-20261221-131525/bundle/{bin/iio-sensor-proxy, usr/lib/aarch64-linux-gnu/*.so*}`（含 libglib/gio/libc/libqmi/libqrtr 等 23 个库） |
| 采集包（3 批，355 文件） | **齐** | `device/out/iio-b34/collect-{20261221-125133,125857,131525}/`（含 `export.tar.zst` + `SHA256SUMS`） |
| 活进程 core（忙等态） | **齐**（2 份同 sha） | `…/events/20261221-125054-manual-1628019/live.core`、`…-125529-spin-1628019/live.core`（各 47,036,984 B） |
| libssc 反汇编（全） | **齐** | `device/out/denial-sensors-20261218/libssc.dis.txt`（+ `libssc.so.2.device`，sha 同设备件）+ `ssccli.device` |
| 源码（上游 tag，只读网络已取到） | **部分**（只取了关键文件，未落全树） | `iio-sensor-proxy` 3.9：`/tmp/drv-ssc-prox.c`、`/tmp/drv-ssc-{accel,light,compass}.c`；libssc v0.4.4：`/tmp/ssc044/{libssc-common.c,libssc-sensor-proximity.c,libssc-sensor.c}`；main：`/tmp/libssc-{common,sensor,sensor-proximity}.c`。**全树需现拉**：`git clone --depth 1 -b 3.9 https://gitlab.freedesktop.org/hadess/iio-sensor-proxy` + `git clone --depth 1 -b v0.4.4 https://codeberg.org/DylanVanAssche/libssc` |
| `-g` 符号（3.9-1 / 0.4.4-2.1） | **无**（本地无 dbgsym、无 `-g` 构建；`/tmp/iio-patch-*`、`/tmp/ssc-prep` 已不在；`device/backup/tmp-archive-20261208/libssc-src-k` 只剩 MANIFEST，源码 2026-12-08 已删） | 需 `apt-get source`/`ddebs` 或本地 `-g` 重编（**不保证**与你机 build-id/指令偏移一致，别硬套） |
| 宿主 aarch64 调试器 | **不可用** | 宿主 `gdb` = Ubuntu 17.1，`set architecture aarch64` 返回 `Undefined item`，对本目录 `live.core` 直接**内部崩**（fatal signal，无法继续）；`gdb-multiarch` **未装**。⇒ 要么宿主 `apt-get install gdb-multiarch`，要么用设备自带 gdb 18.1 出 `bt full` |
| 无符号替换方案（可行，已用） | **够用** | 用 `aarch64-linux-gnu-objdump -T/-d` 的 dynsym + 反汇编比对：本轮已把 `libssc+0x8314`→`ssc_common_wait_sync_context`、`libssc+0xbc6c`→`ssc_sensor_proximity_open_sync+0x5c`、`iio+0xd8a4`→`ssc_proximity_set_polling` 解出 |

### 6 主动构造复现：可行性与单变量方案

判据口径：忙等 = `/proc/<MainPID>/stat` 5 s 内 `utime+stime` 增量 ≥ 450 ticks（HZ=100；500=100%）；SEGV = `/var/lib/systemd/coredump` 新增 iio 的 core（或 `coredumpctl info` 见 `signal 11`）。
**基线（本轮现查）**：pid 1110，`sensorspd` enabled/active，timer active，`[stack]`=132 KiB，core 链路 armed。

**可主动触发的难度分级**
- **忙等：容易（高）** —— 机制在源码上确定、且本机已自然发生两次；只要制造「claim 落在 discovery/其他 open 期间」或将某 sensor 的 `open_sync` 卡住即可。
- **SEGV：难（低-中）** —— 三条候选路径都需要运气或不可控变量：S1 要一次**失败**的 open/close（需要 SSC 不应答，不能靠重启服务制造 —— 同 boot 内 attach 只能一次，重启 `elden-sensorspd` 会 `Could not register ADSP default listener`，必须 reboot）；S2 可用 claim 压测逼栈（可测，见 E3）；S3 需要 proposal 上报 + close 交错。**最干净的路仍是等 pid 1110 自然崩（已 armed）**。

| 实验 | 变量 | 命令（宿主侧，全部套 `timeout -k`；写类需用户放行） | 预期读数/成功判据 | 风险与回滚 |
|---|---|---|---|---|
| **E0 基线（只读，现在可做）** | 无 | `timeout -k 5 90 device/scripts/device-ctl ssh 'P=$(systemctl show -p MainPID --value iio-sensor-proxy); a=$(awk "{print \$14+\$15}" /proc/$P/stat); sleep 5; b=$(awk "{print \$14+\$15}" /proc/$P/stat); echo pid=$P d=$((b-a)); grep "\[stack\]" /proc/$P/maps'` | `d ≤ 30`（现 0.5%）；`[stack]` = `0x21000` | 无 |
| **E1 自然等（只读，正在跑）** | 无 | timer 每 10 s；`device/out/iio-b34` 侧 `status` | 出现 `events/*-spin-*` / `*-crash-*` + 新 core | 若 spin 超 60 min 未崩，按既有电量规则经设备锁 `kill -9` 止损 |
| **E2 Claim-during-discovery（忙等主路径，复现 #441）** | 重启 iio 后 0–3 s 内 `ClaimProximity` | `device/scripts/device-ctl ssh 'systemctl restart iio-sensor-proxy; for i in 1 2 3 4 5; do busctl call --system net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy ClaimProximity >/dev/null 2>&1; sleep 0.2; done'` 然后跑 E0 + `journalctl -u iio-sensor-proxy -b --no-pager \| tail -20` | 成功：E0 `d≥450`；journal 见 `'rarray' failed` / `'sensor_device' failed`（#441 断言）或栈落 libssc；自动落 `events/*-spin-*` | 只重启 iio（不碰 sensorspd，无需 reboot）；回滚 = `systemctl restart iio-sensor-proxy`（卡则 `systemctl kill -s SIGKILL iio-sensor-proxy` 后 `start`），核三属性 true |
| **E3 压测嵌套（S2/P0 路径，**唯一可能主动逼出 SEGV 的低风险尝试**）** | 对已在 spin 的 pid 连续 claim/release | `while` 循环 60 s：`busctl call … ClaimAccelerometer` / `ReleaseAccelerometer` / `ClaimProximity` 各 ~5 Hz；每 10 s 取 `grep "\[stack\]" /proc/$P/maps` 与 `ls /var/lib/systemd/coredump \| grep iio` | 判据：`[stack]` VMA **>0x21000** ⇒ S2 成立；出现 `core.iio-sensor-prox.*.zst` ⇒ **P0 到手**（此时必须立刻 `coredumpctl info`+拷包） | 写类 + 可能把 iio 打崩（正是目的）；回滚：停压测 → `systemctl restart`（或 SIGKILL）→ 核三属性；core 只增不删；**注意别在未 armed 的实例（1110 之外）上做** |
| **E4 强制 open 失败（S1 路径）** | 让某传感器 open 拿不到回复 | 需 SSC 不应答（停/重启 `elden-sensorspd` 或占住 QMI 通道）⇒ **必须 reboot 窗口**（同 boot 二次 attach 必失败） | 判据：journal `Opening SSC … failed` 且伴随 `error==NULL` ⇒ SEGV 在 `drv-ssc-{accel,light,compass}.c` 的 `g_warning` 行 | 高危（DSP attach 面 + 已知 #692 硬崩面）；**本轮不做**，仅作后备 |
| **E5 会话/面板旁证（12-20 同秒）** | phosh 旋转/会话、`ydotoold`、面板重载 | 只记录不定变量：`journalctl -k -b` 里 `ydotoold virtual device`/novatek 行与 iio 事件对齐 | 仅作 P2 时间线，不作因果 | 无 |

**当前设备可知与未知**：E0/E1 现在就能做（只读）；E2/E3 只需「允许写 iio unit/发 D-Bus claim」（不必 reboot）；E4 需要 reboot + 用户在场。**不要**在 sensorspd 上做任何启停/重启（一次 attach/同 boot 的硬约束 + #692 面）。

### 7 上游落点与草稿

**应挂哪里（都要先查重与披露，本轮不发）**
- **首选：iio-sensor-proxy issue #441**（open，2026-12-15，作者 h4rm00n，1 note）「SSC backend: Claim() during startup discovery crashes/hangs daemon (NULL delayed array / device)」—— 该 issue 描述的正是「SSC 同步等待里重入 → spins (high CPU) or segfaults, ignores SIGTERM」，与我们的 3h24m SEGV + 100% ppoll + SIGTERM 无效 + deactivating 84 s 完全同形。**只把它当统一症状写，别把根因说成已证实**。
- **次选：libssc** —— #130（已关，被 #133 修）与 #129（已关，修 GError 传播）**都晚于 v0.4.4（2026-06-27）**；Debian trixie 发的就是 `0.4.4-2.1` ⇒ 两个修复都不在发行版里。可考虑给 libssc 开一条新 issue（或回 #130 线程）：「v0.4.4 的 `ssc_common_wait_sync_context` 无超时、may_block=FALSE、只 busy-poll；#133/#129 不在 release」，附 strace/gdb 数字与我方偏移。
- **hexagonrpc PR #31（github linux-msm/hexagonrpc）**：**不适合**挂崩溃证据（PR #31 = overlay 可写 + `..` 拒绝；审稿人关心 attach/overlay 语义）。若确要交叉引用，**只放 1 句**：「sensor stack on TB322FC verified with 4-file overlay; unrelated iio busy-spin/SEGV is tracked upstream in iio-sensor-proxy #441」——不加更好，避免污染 PR 议题。
- 关联阅读（供参考，已 open）：iio-sensor-proxy **#437**（早 claim 不重放，2026-08-12，danieloneill）—— 我们仓内 0001 `claim-race-defer-Claim-until-discovery-finished` 是第三条同类修法，**本轮不对它表态**（在机未部署该补丁）。

**草稿（拟回 iio-sensor-proxy #441，9 行，未发；已含可复现命令与实测数字）**

```text
Data point from a different device (TB322FC/SM8750, Debian trixie, iio-sensor-proxy 3.9-1, libssc2 0.4.4-2.1, SSC backend): same "spins or SEGV, ignores SIGTERM" cluster, with numbers.

2026-12-20: instance started at boot 15:31:41; `signal=11/SEGV` at 18:56:34; systemd: "Consumed 3h24m25.853s CPU time over 3h24m52.940s wall clock" (99.8%). No core (LimitCORE was 0 then).
2026-12-21, daemon still spinning (pid 1628019): `strace -f -c -p 1628019` -> 393,021 ppoll in 11.05 s (28 us/call, 99.99% of syscall time); `systemctl restart` stayed in `deactivating` ~84 s and needed SIGKILL.
`gdb -p 1628019 -ex 'thread apply all bt'` main thread: ppoll <- g_main_context_iteration <- libssc.so.2+0x8314 <- ssc_sensor_proximity_open_sync+0x5c <- iio-sensor-proxy+0xd8a4.
+0xd8a4 is the return of ssc_sensor_proximity_open_sync() in ssc_proximity_set_polling() (drv-ssc-proximity.c:97), i.e. entered from a Claim path, not from discovery.
+0x8314 is ssc_common_wait_sync_context() (libssc v0.4.4): `while (!finished) { g_mutex_unlock(); g_main_context_iteration(g_main_context_default(), FALSE); g_mutex_lock(); }` - no timeout, may_block=FALSE, so one zero-timeout ppoll per iteration, forever, if the async reply never arrives; all 20 *_sync wrappers use it.
Debian trixie ships libssc 0.4.4-2.1 = tag v0.4.4 (2026-06-27), i.e. before #129 (2026-07-27) and #133 (2026-09-09): both fixes are missing from the release.
Also still in 3.9: drv-ssc-{accel,light,compass}.c dereference `error->message` on FALSE (lines 87/117/129, 71/95/105, 71/98/108), which with 0.4.4's non-propagated GError is a NULL-deref SEGV path independent of the spin (proximity alone has the `error ? ... : "UNKNOWN"` guard).
Question: does your queued-claim change also cover a Claim dispatched while another type's open is already inside the libssc sync wait? We can send a g_cond_wait-with-timeout patch for ssc_common_wait_sync_context() if you want the spin fixed at the source.
```

（AI 辅助披露行按上游惯例在真正发送时补；外发前须走 `kernel/upstream/scripts/send-approval.sh --request`。）

## Contradictions / Missing evidence

1. **「启动即满载」vs「启动后 64% 均值」**：R1 的 12-20 实例 = 99.8%（t=0 即满载）；12-21 pid 1628019 = 64.2% 均值且栈在 claim 路径。两者不是同一触发入口，**没有 12-20 的栈，无法裁决它当时在 `*_new_sync`（discovery）还是 `*_open_sync`（claim）**——这是当前最大的证据缺口（本轮把它标为「推断」，不是事实）。
2. **`HasProximity=true` 与「proximity open_sync 永不返回」并存**：bin 是 3.9-1，proximity 报表 `HasProximity=true` 只说明 discovery 成功；pid 1628019 的 spin 是后来某次 claim 触发的（与 R5 首跑 `HasProximity=b false` 是不同形态）。二者不冲突，但**「谁的 claim」未知**（缺 D-Bus 侧 that-moment 的监控）。
3. **仓库正式报告写的是「~80 s」，monitor.log 逐条算得 ~84 s**（12:55:55 restart → 12:57:19 pid-change）。以 84 s 为准，报告中「~80 s」是约数。
4. **`iio-sensor-proxy 3.9-1` 与仓内「3.9-1elden/3.9-2elden/3.9-3elden」不是同一个件**：在机的是 Debian 原版（`dbe9ee03…`），**没有** 0001 claim-defer 补丁。任何「我方补丁已修」的说法在未部署前不成立。
5. **`ydotoold` 同秒（18:56:33）与 novatek 面板固件**仍是未证实旁证（且 12-21 的 `journal-kernel.txt` 显示 `ydotoold virtual device` 在 12:48:18/12:48:44/12:50:01/12:50:22/12:50:47 反复重建，约 20–25 s 一次 ⇒ 它与「同秒」可能只是高频噪声，不足以作因果）。
6. **没有 `gdb-multiarch`、没有 dbgsym**：即使现在拿到 core，也要先解决 aarch64 调试器（host apt 或设备 gdb）；**「按 3.9-3elden 的符号硬解 3.9-1」是明确禁止的**（方案已警告）。
7. libssc `main` 分支目前 `ssc_common_wait_sync_context` **仍然无超时、无 g_cond_wait**（我用 codeberg API 取的是当前 main）—— 即 #133 的修复只加了 discovery 超时与 `g_clear_signal_handler`，**没有**改自旋本身。这与「#130 已 closed」表面矛盾，值得写进上游（草稿第 8 行已点到）。

## Sources

**本地一手（直接证据）**
- `kernel/daily-next/platform/reports/iio-b34-device-run-20261221.md`、`iio-b34-evidence-plan-20261221.md` —— 已知读数与 P0/P1 口径。
- `device/out/iio-b34/collect-20261221-131525/`（`live.core`、`gdb-bt.txt`、`strace-summary.txt`、`proc-{stat,limits,maps}`、`monitor.log`、`coredump-list.txt`）—— 本轮所有数字的出处。
- 采集包 `bundle/{bin/iio-sensor-proxy, usr/lib/aarch64-linux-gnu/libssc.so.2}` + `device/out/denial-sensors-20261218/libssc.dis.txt` —— 反汇编与 sha 对齐。
- `kernel/sensors/reports/hw-route3-exec-20261220.md` §4 —— 15:31:41 同秒起 sensorspd/iio。
- `device/scripts/device-ctl` 只读探测（13:17 CST）—— 现态 pid 1110/armed/0.5% CPU。

**上游（只读网络）**
- 源码（精确 tag）：`https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/raw/3.9/src/drv-ssc-proximity.c`（:91 `g_signal_connect("measurement")`、:97 `open_sync`）、`drv-ssc-{accel,light,compass}.c`（`error->message` 无空判）；`https://codeberg.org/DylanVanAssche/libssc/raw/tag/v0.4.4/src/{libssc-common.c,libssc-sensor-proximity.c,libssc-sensor.c}`（`libssc-common.c:52-60` 自旋；`libssc-sensor-proximity.c:257` 重复 connect、:176-197 close 只断一个 id）。
- issue/PR：iio-sensor-proxy `#441`（open，症状全集）、`#437`（open，early claim）；libssc `#130`（closed，"Spins iio-sensor-proxy at 100%"，作者 agx，带 `g_main_context_iteration`+`ssc_sensor_light_new_sync` 栈）、`#133`（closed，End processing when we never get a message，diff 只加 discovery 超时/`g_clear_signal_handler`）、`#129`（closed，propagate GError → "iio-sensor-proxy crashes (`SIGSEGV` on `error->message`) … when the SLPI briefly does not answer"）、`#125`（open，Crashes iio-sensor-proxy on config update，systemd-coredump 栈无符号）、`#114`（closed，Rework synchronous API handling —— 2026-02 引入本自旋的改动）。
- 版本：libssc `v0.4.4` tag commit `0cf77b93b5` 日期 **2026-06-27**；#129 merge **2026-07-27**、#133 merge **2026-09-09**；iio-sensor-proxy 3.9 tag commit `0085ddf`。

**Rejected**：`kernel/sensors/reports/crash-rotation-20261214.md`（是 kdump/`/var/crash` 轮转，与 iio 无关）；`device/reports/review-r117-20261216.md` 的 `core.phoc.*`（v1 崩溃对，非传感器）；`device/out/denial-sensors-20261218/*` 的 Denial-root 记录（`iio-sensor-proxy inactive`，另一套根）；iio-sensor-proxy `#128`（用户把 iio 问题贴到 libssc，无技术信息）。

## Next steps

1. **保住 P0 捕获链**：pid 1110（唯一 `LimitCORE=infinity` 实例）继续跑；出现 `events/*-crash-*` 且 unit 转 failed 时，**先** `coredumpctl info` 与 `ls -la /var/lib/systemd/coredump \| grep iio`，再 `collect`；同时**预先**在宿主装 `gdb-multiarch`（现宿主 gdb 17.1 打不开 aarch64 core 且会自身 fatal）或直接用设备 gdb 18.1 出 `thread apply all bt full`。按 §4 的判据分 S1/S2/S3。
2. **主动复现忙等（单变量，无需 reboot）**：下次设备窗做 E2（`restart` 后 3 s 内 `ClaimProximity`）→ 抓 `d≥450`、journal 断言、`[stack]` VMA；若得到新 spin 立即做 E3（claim 压测 60 s + 每次读 `[stack]` VMA/新 core）——这是唯一有可能**主动换出 P0**的低风险路径，也能验证 S2。
3. **上游落账（先不投）**：把 §7 草稿与证据表入 `kernel/sensors/drafts/`（checkup：披露行、`msg-style-check`/`upstream-gate`）；**只挂 iio-sensor-proxy #441**（+ 视情给 libssc 开「v0.4.4 仍自旋、#133 未改 wait 循环」新 issue），**hexagonrpc PR #31 最多 1 句交叉引用**。另把「3.9-1 无 0001 补丁 → 早期 claim 竞态在本机仍开放」与 `#437`/`#441` 的同族关系记一笔，避免下轮重复调查。

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "本文件即交付件：历史检索（15 份记录/0 条 P0）、P0 现状、时间线、源码+反汇编根因、符号就绪度、可主动复现分级与方案、上游落点与 9 行草稿；数字均带出处路径或命令。"
    }
  ],
  "changedFiles": [],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "grep -rIl/-rIn 'iio-sensor-proxy|libssc|ssc_sensor_proximity|HasProximity|signal=11|3h24|ydotoold' 全仓 + ~/backup/y700-meta-20261221",
      "result": "passed",
      "summary": "定位 15 份相关记录；无 iio coredump/SEGV 栈/崩溃点"
    },
    {
      "command": "cat device/out/iio-b34/collect-*/bundle/.../{gdb-bt.txt,strace-summary.txt,proc-maps,proc-limits,coredump-list.txt,monitor.log}",
      "result": "passed",
      "summary": "确认主线程栈=libssc open_sync 自旋、393021 ppoll/11.05s、stack VMA 132KiB 未变、无 iio core"
    },
    {
      "command": "aarch64-linux-gnu-objdump -d/-T + readelf -r on bundle bin/iio-sensor-proxy 与 libssc.so.2（diff 选符号）+ 上游 tag 3.9/v0.4.4 只读 curl",
      "result": "passed",
      "summary": "libssc+0x8314=ssc_common_wait_sync_context(may_block=FALSE,无超时)；+0xbc6c=ssc_sensor_proximity_open_sync+0x5c；iio+0xd8a4=ssc_proximity_set_polling; 回调 GOT 0x2ffd8→0x8340"
    },
    {
      "command": "timeout -k 5 40 device/scripts/device-ctl ssh '...systemctl show /proc/$P/stat /proc/$P/maps core_pattern LimitCORE coredump dir...'",
      "result": "passed",
      "summary": "只读现态：pid 1110 active NRestarts=0 ~0.5% CPU、stack 132KiB、sensorspd enabled/active、timer active、core_pattern=systemd-coredump、LimitCORE=infinity，无 iio core"
    },
    {
      "command": "gdb -batch -ex 'set architecture aarch64' ... core-file live.core（宿主）",
      "result": "failed",
      "summary": "宿主 gdb 17.1 无 aarch64 支持并对 core fatal；证明需 gdb-multiarch 或设备 gdb"
    },
    {
      "command": "curl 只读：codeberg API issues/pulls/tags + gitlab API issues；gitlab/codeberg raw 源文件",
      "result": "passed",
      "summary": "确认 #441/#437/#130/#133/#129/#125/#114 与 v0.4.4 日期（2026-06-27 早于 #129/#133 merge）"
    }
  ],
  "validationOutput": [
    "P0 检索：device/out/iio-b34 全包 find '*core*' → 仅 2× live.core（47,036,984 B，忙等态）；coredump-list 6 条全为 /usr/bin/dash 对照件；设备 /var/lib/systemd/coredump 亦无 iio",
    "自旋：manual 186,605 ppoll/3.082 s（16.5 µs/轮）、spin 393,021 ppoll/11.046 s（28.1 µs/轮），ppoll 占 99.99–100% syscall 时间",
    "CPU：12-20 实例 3h24m25.853s/3h24m52.940s=99.8%；12-21 pid 1628019 492287 ticks/7669 s=64.2% 均值；12:50:54→12:55:29 +26846 ticks=97.5%；[stack] VMA 两快照均 0x21000",
    "反汇编：libssc 全 .so 仅 1 处 g_main_context_iteration 调用（+0x8310），所在 helper +0x82e0 被 20 处调用（含 6 个 *_open_sync）",
    "上游版本差：libssc v0.4.4=2026-06-27；#129 merge 2026-07-27；#133 merge 2026-09-09 → 在机 0.4.4-2.1 两个修复都缺"
  ],
  "residualRisks": [
    "无任何 iio 真实 coredump/SEGV 栈；SEGV 三个候选（S1 NULL error->message / S2 嵌套栈溢出 / S3 陈旧指针 UAF）均为未证实的推断，不能对上游写成结论",
    "12-20 崩的实例（99.8% 从 t=0）究竟是 *_new_sync(discovery) 还是 *_open_sync(claim) 无法裁决——缺当时栈",
    "宿主无 gdb-multiarch、本地无 3.9-1/0.4.4-2.1 的 -g 符号；拿到 core 后仍需先补工具，符号只能靠 dynsym+反汇编比对",
    "E3（claim 压测逼 S2）可能把 iio 打崩/落 core，必须用户放行且只在 armed 实例上做；E4 需 reboot（同 boot 一次 attach 约束）",
    "上游信息含作者/日期，均按 API 原样记录；草稿未发，需送审"
  ],
  "noStagedFiles": true,
  "diffSummary": "无仓库改动：仅在本 subagent-artifacts 输出路径新建 research.md（未写 kernel/sensors/reports/，按输出路径唯一约定）",
  "reviewFindings": [
    "no blockers"
  ],
  "manualNotes": "按运行方『输出路径唯一』指令，本报告未写入任务里提到的 /home/xuqianhui/y700-elden/kernel/sensors/reports/iio-b34-history-research-20261221.md；仓库/设备/git 均未动。父会话若需该文件请自行拷贝本内容（可直接 cp 本文件）。设备侧只做过一次 device-ctl 只读 ssh 探测，已释放 device-lock。最意外的发现：上游已有 iio-sensor-proxy #441（症状全集，含『spins… or segfaults, ignores SIGTERM』）与 libssc #130/#129（被 #133 修但都晚于 v0.4.4），因此证据应挂 #441 而非 hexagonrpc PR #31。"
}
```
