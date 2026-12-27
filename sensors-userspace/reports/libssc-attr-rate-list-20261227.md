# libssc 只读探测 elden accel 固件 attributes（不 enable）：rate 列表 + minRate=1Hz 矛盾解释（2026-12-27）

- 日期：2026-12-27（CST；本轮 UTC 10:26）
- 任务：taskboard `t-20261226-3b5354`；来源 `sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md` §3 方案 A
- 边界：**只读**。设备侧只做 SUID + `SSC_MSG_REQUEST_GET_ATTRIBUTES`（不发 513/514、不 enable、不改服务/配置/系统库/包）；
  文件只落设备 `/tmp/ssc-attr-probe-exp/`（已清理）；全程 `device/scripts/device-ctl`（内部 `lib-device-lock.sh` 持锁）；未在平板编译。
- 设备现态：`device-ctl who` → 在线（Linux）内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active槽 `_b`；
  运行前后 `iio-sensor-proxy.service` / `ssc-udp-relay.service` 均 `active`。
- 证据：`sensors-userspace/reports/artifacts/libssc-attr-probe-20261227/`
  （本轮日志 `device-attrprobe-run2-20261227T1026Z.log` sha256 `94f91d4e…96a5`；首轮 12:12 日志 `device-attrprobe.log` sha256 `68d7834f…fd22`；
  `device-run.sh`、`probe-attrs.c`、`libssc-sensor.c.attrprobe-patched`、`minRate-formula-aosp.txt`）

## 0. 结论（数字先行）

1. **已证实（真机，本轮独立复跑，两次一致）**：`icm4x6xa` accel 固件 attributes 的 rate 列表 = **5 档 `25 / 50 / 100 / 200 / 400 Hz`**
   （`attr id=6`，`SSC_ATTRIBUTE_SAMPLE_RATE`），**最低 25 Hz，列表内没有 1 Hz / 5 Hz**。
   同轮 `attr id=16`（`STREAM_TYPE`）= `0`（continuous，**非 on-change**）；`id=12`（`OPERATING_MODES`）= `LPM, NORMAL, HIGH_PERF`；
   `id=25` = `800`（`LOW_LATENCY_RATES`）。
2. **未启用已证实**：本轮日志 `grep -c "Enabling sensor" = 0`、无 513/514、`PROBE_RC=0`、`ATTRPROBE` 行 25 条（完整 25 个 attribute）；
   libssc 解析结果 `name: icm4x6xa` / `vendor: TDK-Invensense` / `data-type: accel` / `stream-type: continuous` / `sample-rate: 25.000000 Hz` / `available: yes`。
3. **minRate=1Hz 矛盾已解释（推导，含 AOSP 口径证据）**：同板原厂 Android `dumpsys` 的 `minRate=1.00Hz | maxRate=400.00Hz`
   **不是固件 rate 列表**，而是 `sensor_t.maxDelay/minDelay` 的换算：AOSP `SensorList.cpp:175-185` 打印
   `minRate = 1e6/maxDelay(us)`、`maxRate = 1e6/minDelay(us)`（片段见 `minRate-formula-aosp.txt`）。
   代入即 `maxDelay = 1,000,000 us = 1 s`（`minRate=1.00Hz`）、`minDelay = 2500 us`（`maxRate=400.00Hz`）。
   `400 Hz` **正好等于**固件 attrs 列表的最大档 ⇒ `minDelay` 侧与固件一致；`1 Hz` 侧只是 HAL 声明的最慢报告周期（1 s），
   固件 attrs 里没有这一档。**因此"minRate=1Hz"不能证明固件支持 1 Hz 采样**；12-24 实测「请求 1 Hz 仍 ≈25 Hz」与 attrs 列表一致
   （libssc 直连固件、无 resampler，请求不在列表 ⇒ 固件按默认 25 Hz 走）。
4. **仍未证实**：① Android HAL 在应用请求 1 Hz 时是"就近取 25 Hz 再降采样"还是"直接按 25 Hz 出流"（未测）；
   ② `id=11 AVAILABLE_RANGES`（n=5）与 `id=24 SELECTED_RANGE`（n=1）是嵌套数组，本轮 probe 未递归展开（见 §3 局限）。

## 1. 方法（只读，不 enable）

1. 源码树：`/tmp/libssc-message130`（upstream main `61d3f467` + 仓内 message130 补丁，与 `sensors-userspace/patches/libssc-message130-20261227/` 同源）；
   用已留档的 patched 源 `libssc-sensor.c.attrprobe-patched`（sha256 `2761e411…c831`，= 上述源 + 一段临时
   `g_debug("ATTRPROBE id=<id> n=<n> f:/i:/s:/b:<values>")` 全量 dump）替换 `src/libssc-sensor.c`。
2. 交叉编译（`aarch64-linux-gnu-gcc`，meson cross file `/tmp/b34-fix/sscbuild/cross.ini`，sysroot `/tmp/b34-fix/sysroot`，
   `PATH` 补 `/tmp/b34-fix/hostbin/usr/bin` 取 `protoc-gen-c`）→ `libssc.so.2`（sha256 `bcaf70be…9e`）。
3. 最小 probe `probe-attrs.c`：只调 `ssc_sensor_accelerometer_new_sync()`（= SUID + `GET_ATTRIBUTES`，**不发 513/514、不 open**），
   编译产物 `probe-attrs` sha256 `46916055…ef`；`G_MESSAGES_DEBUG=all LD_LIBRARY_PATH=… timeout -k 2 20 probe-attrs`。
4. `device-ctl ssh 'mkdir -p /tmp/ssc-attr-probe-exp'` → 3× `device-ctl put`（libssc.so.2 / probe-attrs / run.sh，--mode 755）
   → `device-ctl ssh 'sh /tmp/ssc-attr-probe-exp/run.sh'`（脚本前读 `date -Is`/`uname -r`/hostname/文件 sha256/服务状态，运行后读服务状态）。
5. 清理：`device-ctl ssh 'rm -rf /tmp/ssc-attr-probe-exp'` → 复查 `ls: 无法访问`、`ps -eo comm | grep -cx probe-attrs = 0`、两服务仍 `active`。

## 2. 原始 readings（`device-attrprobe-run2-20261227T1026Z.log`，2026-12-27T18:26:43+08:00）

设备：`elden` / `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；文件 sha 读回与上传一致
（`libssc.so.2` `bcaf70be…9e`、`probe-attrs` `46916055…ef`、`run.sh` `768999aa…62`）；`PROBE_RC=0`。

- 发现：`Discovered 'accel' sensor (7037810611998542250 6360260105974108950)`，`Message 128`（GET_ATTRIBUTES 响应）后无 `Enabling sensor`。
- libssc 解析后的属性（`g_debug`）：`name: icm4x6xa` / `vendor: TDK-Invensense` / `data-type: accel` /
  `stream-type: continuous` / `sample-rate: 25.000000 Hz` / `available: yes` / `mount-matrix: undefined`。
- 25 条 `ATTRPROBE` 全量（原样）：

| id | n | 值（原样） |
|---|---|---|
| 0 | 1 | `s:icm4x6xa` |
| 1 | 1 | `s:TDK-Invensense` |
| 2 | 1 | `s:accel` |
| 3 | 1 | `b:1` |
| 4 | 1 | `i:514` |
| 5 | 1 | `s:sns_accel.proto` |
| 6 | 5 | **`f:25 f:50 f:100 f:200 f:400`** |
| 7 | 5 | `f:0.000299275 f:0.00059855 f:0.0011971 f:0.0023942 f:0.0047884` |
| 8 | 1 | `i:100` |
| 9 | 3 | `i:50 i:240 i:240` |
| 10 | 1 | `i:6` |
| 11 | 5 | （嵌套数组，未展开） |
| 12 | 3 | `s:LPM s:NORMAL s:HIGH_PERF` |
| 13 | 1 | `b:1` |
| 14 | 1 | `b:0` |
| 15 | 1 | `i:16` |
| 16 | 1 | **`i:0`**（stream-type = continuous） |
| 17 | 1 | `b:0` |
| 18 | 1 | `i:0` |
| 19 | 1 | `i:0` |
| 21 | 1 | `b:1` |
| 22 | 3 | `i:3 i:2 i:1` |
| 23 | 1 | `f:0.0047884` |
| 24 | 1 | （嵌套数组，未展开） |
| 25 | 1 | `f:800` |

（id 常量对照 `libssc-common-private.h`：6=`SSC_ATTRIBUTE_SAMPLE_RATE`、16=`STREAM_TYPE`、12=`OPERATING_MODES`、
7=`SAMPLE_RESOLUTIONS`、23=`SELECTED_RESULTION`、4=`ON_CHANGE_MSG_ID`(=514)、25=`LOW_LATENCY_RATES`、11=`AVAILABLE_RANGES`、24=`SELECTED_RANGE`。）

## 3. minRate=1Hz 矛盾：解释与口径

**矛盾表述（12-24 记录）**：同板原厂 Android `dumpsys` 报 `icm4x6xa Accelerometer continuous | minRate=1.00Hz | maxRate=400.00Hz`
（`device/backup/HA2EXB0E-16+512/c0-baseline/dumpsys-sensorservice.txt:11-16`；`sensor-list.txt:1-4` 同值），
vs Linux 侧请求 1 Hz 实测仍 ≈25 Hz。

**解释（本轮）**：
1. `dumpsys` 的两列都是 HAL 声明值换算，不是固件 rate 枚举：`SensorList.cpp:175-185`（`minRate-formula-aosp.txt`）
   `minRate = 1e6 / maxDelay(us)`、`maxRate = 1e6 / minDelay(us)`。
2. 数值代入：`minRate=1.00Hz ⇒ maxDelay=1,000,000 us=1 s`；`maxRate=400.00Hz ⇒ minDelay=2500 us`。
3. `400 Hz` 与固件 attributes 列表最大档 `400` 精确吻合；`1 Hz` 不在 attrs 列表 `[25,50,100,200,400]` 内 ⇒
   `minRate=1Hz` 只是 HAL 给连续型硬件传感器声明的最大报告周期（1 s），**固件侧无 1 Hz 档**。
4. 旁证（同板 dumpsys）：ALS/proximity（on-change）显示 `maxDelay=0us | minDelay=0us`（走 else 分支打印原始 us）；
   QTI 合成传感器（gravity/linear_acc/rotv）显示 `minRate=5.00Hz | maxRate=200.00Hz` —— 与硬件传感器的统一 `1.00Hz` 不同，
   说明这两列随 HAL 的 sensor_t 声明变化，不是固件 attrs 的原样拷贝。
5. 与 12-24 实测自洽：libssc 直连 SSC 发 `SscEnableConfigRequest.sample_rate=1.0`，固件 attrs 列表无此档，实际仍默认 25 Hz。
6. **不静默消解**：Android HAL 在 1 Hz 请求时是否降采样（或仍 25 Hz 出流）**未证实**（本轮只读，未测 1025 到达间隔）。

## 4. 局限（如实记）

1. `id=11` / `id=24` 的值是嵌套数组（`SscAttrValue.a`），本轮 probe 未递归展开，只打印 `n` ⇒ 这两项仍未解码（不影响 rate 结论，`id=6` 为权威列表）。
2. probe 的 `g_print` 把 `stream-type/sample-rate/available` 打成 `(null)`，因用了 `gchar**` 取值（日志里 3 行 `G_VALUE_HOLDS_*` 警告）；
   **以 libssc 自身 `g_debug` 行（`stream-type: continuous` / `sample-rate: 25.000000 Hz`）为准**，数据解析本身正确。
3. 本轮只测 accel；ALS/proximity 的 rate 列表未取（不在本任务验收内）。
4. 本轮是对 12-27 12:12 首轮（`device-attrprobe.log`）的独立复跑（重建二进制与新日志），两次读数逐项一致（25 条 ATTRPROBE 全同）。

## 5. 设备访问与清理

- 设备侧写入：仅 `/tmp/ssc-attr-probe-exp/{libssc.so.2,probe-attrs,run.sh}`（tmpfs）；**已删并复查**（`ls: 无法访问`；`probe-attrs` 进程计数 0）。
- 状态读回：运行前后 `iio-sensor-proxy.service active`、`ssc-udp-relay.service active`；日志 `Enabling sensor` 计数 0；
  未装/删包、未改 `/usr`/服务/配置、未重启、未切槽、无 513/514 发包。
- 设备锁：每次 `device-ctl` 调用内部持锁（`[lock] acquired（1 pid=…）`），未长持、未抢锁。
- 未改既有报告/补丁/草稿：仅新增本报告与 artifacts 新文件。
