# elden SSC 固件是否接受更低 sample_rate / accel 强制 on-change（续查，只读）

- 日期：2026-12-24（CST）
- 边界：只读。设备侧仅 `device/scripts/device-ctl ssh` + `timeout` 执行 `ls/cat/grep/journalctl/systemctl is-active|show`（未写设备、未运行 `ssccli`、未 Claim/Enable/Disable、未改配置/服务）；未向外网发送任何内容（issue #140 等引自上一轮落盘 `/tmp/libssc-issues.json`）；未 commit/push。
- 上一轮：`sensors-userspace/reports/libssc-sample-rate-research-20261224.md`、`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`。
- 设备现态（本轮只读）：`iio-sensor-proxy` active，`hexagonrpcd-patched` inactive（`is-active`）；当前 boot 无 `Enabling sensor`/`sample-rate:` 日志，也无 debug drop-in（`/etc/systemd/system/iio-sensor-proxy.service.d/` 为空）。
- 本机源码：libssc `/tmp/b34-fix/libssc044`（v0.4.4+本地同步补丁）；iio `/tmp/iio-fdo` @ 3.9；逆向笔记 `/tmp/b34-fix/libssc044/docs/Qualcomm-Sensorcore-Docs.md`。

---

## 结论摘要

1. **已证实（本机 SDM/SSC registry）**：设备 `/var/lib/hrpcd-root/sensors/registry/` 的默认传感器属性里，**ALS/proximity 显式设 `stream-type(id=16)=1`（on-change）**，而 **accelerometer 只设 `id=19`（RIGID_BODY）=0，没有任何 `id=16` 覆盖** ⇒ 在 registry 层 accel 是流的默认值（continuous 0），不是 on-change。
2. **已证实（本机 registry/config 文件）**：`icm4x6xa` accel 的 config JSON 与 registry 扁平文件**只含 `is_dri/hw_id/res_idx/sync_stream`、总线/朝向/标定/scale，没有 `sample_rate` / `stream_type` / `odr` 字段**。本机 registry 中显式 `sample_rate` 只出现在 QTI 算法传感器（如 `sns_rotv_platform.config sample_rate=5`，与历史日志 `rotv sample-rate: 5 Hz` 吻合；`sns_tilt=10`、`sns_amd=10`、`sns_rmd=30`）。
3. **未证实（本机固件属性）**：**没有拿到 elden accel 固件 attributes 里的 `sample-rate` 原始值/列表**（所有 boot journal 均无 `sample-rate:`/`stream-type:` 行；探测需 debug 重启或 libssc discovery）。因此“accel 只有单一 rate 还是多值”“具体几 Hz”在本机**未证实**。
4. **协议层（已证实，源码）**：`SscEnableConfigRequest.sample_rate` 是 `required float`（proto:151-154），libssc 从 attributes 只取**第一个正值**（sensor.c:392-400，注释 “Only a single sample rate is supported for now.”），enable 时仅检查 `>0` 后原样发送（sensor.c:214-230），向 msg 513（continuous）；on-change 由 attributes 的 `stream-type` 决定，发 msg 514 无 payload（sensor.c:235-236）。
5. **“协议允许传” ≠ “固件接受”**：libssc 无任何 rate/stream-type setter（只读 GObject 属性，`G_PARAM_READABLE`；sensor.c:866-882），固件是否接受更低 float rate 或 accel 的 msg 514，在本机**未证实**；`SscConfigResponse` 回传实际 `sample_rate`/`mode`（proto:158-164），libssc 仅 `g_debug` 打印（sensor.c:471-473）而不校验/不回写 ⇒ 即使固件降级/拒绝也不会被上层感知。
6. **旁证（非本机，中置信度）**：libssc issue #140（Pixel 3a/sdm670）固件属性显示 `Rates : 10.0, 20.0, 50.0, 100.0 Hz`、`Stream Type : 0`；`Qualcomm-Sensorcore-Docs.md`（SDM845 逆向）属性 6 给出多档 2/5/10/15/20/50/100 Hz、属性 12 有 LPM/NORMAL/HIGH_PERF。说明协议/固件“可列多 rate、可有 operating mode”，**但都不能证明 elden accel 的行为**。
7. **Android 原厂基线（同板，非 Linux SSC，旁证）**：`device/backup/HA2EXB0E-16+512/c0-baseline/dumpsys-sensorservice.txt` 显示 `icm4x6xa Accelerometer` 仅 `continuous | minRate=1.00Hz | maxRate=400.00Hz`；ALS/proximity 为 `on-change`——与 registry 层结论一致（accel 无 on-change）。
8. **最小验证方案（本轮未执行）**：A（不 enable）用 libssc 的 `ssc_sensor_accelerometer_new_sync` 仅做 SUID+GET_ATTRIBUTES（libssc-sensor.c:521-616 不发 enable），读 `sample-rate`/`stream-type` 属性或 `G_MESSAGES_DEBUG=all` 打印；B（改状态，须另行批准）临时改/复制 libssc 传目标 rate 或把 stream_type 改为 1，观察 `Configuration updated` 的 `mode/sample-rate` 与测量间隔。

---

## 1. 本机 SSC registry / vendor config 原始字段（只读证据）

### 1.1 真源路径（设备 `/var/lib/hrpcd-root`，hexagonrpcd 以 `-R` 供给）

- `sns_reg.conf`（271 B，sha 见 `kernel/sensors/reports/sensorspd-safety-state-recheck-20261219.md:15`）：`file=output=/mnt/vendor/persist/sensors/registry/registry`，并声明 2 个 `persist.vendor.sensors.enable.property*` 文件。
- `sensors/config/json.lst`：列出 139 个 JSON；含 `pakala_default_sensors.json`、`pakala_qrd_default_sensors.json`、`bonito_qrd_default_sensors.json`、`eliza_qrd_default_sensors.json`、`pakala_icm4x6xa_0.json` 等。
- `sensors/registry/`：**345** 个扁平 JSON 文件（`DIR`、`sns_reg_version`、`parsed_file_list.csv` 也在其中）；`parsed_file_list.csv` 341 行。
- 本机（device `ls`）实际存在的 default_sensors registry 只有 `pakala_qrd_default_sensors.json.default_sensors.*` 一组（`grep -E '^pakala_default_sensors'` 无命中）。

### 1.2 accel 原始 registry 文件内容（device `cat`，逐字节）

| 文件（`/var/lib/hrpcd-root/sensors/registry/`） | 内容（原文） |
|---|---|
| `pakala_icm4x6xa_0.json.icm4x6xa_0.accel` | `{"icm4x6xa_0.accel":{"owner":"icm4x6xa","config":{"type":"grp","ver":"0","data":""}}}` |
| `pakala_icm4x6xa_0.json.icm4x6xa_0.accel.config` | `{"icm4x6xa_0.accel.config":{"owner":"icm4x6xa","is_dri":{"type":"int","ver":"0","data":"1"},"hw_id":{"type":"int","ver":"0","data":"0"},"res_idx":{"type":"int","ver":"0","data":"4"},"sync_stream":{"type":"int","ver":"0","data":"0"}}}` |
| `pakala_icm4x6xa_0.json.icm4x6xa_0_platform.accel` | `{"icm4x6xa_0_platform.accel":{"owner":"icm4x6xa","fac_cal":{"type":"grp","ver":"0","data":""}}}` |

⇒ **accel 硬件配置里没有 rate / odr / stream 字段**（`sync_stream` 只是同步流开关，非 stream-type/采样率）。

### 1.3 默认传感器属性（stream-type 的 registry 真源）

`/var/lib/hrpcd-root/sensors/registry/pakala_qrd_default_sensors.json.default_sensors.<sensor>.attr_N`（`owner:"suid"`，字段为 `id`/`val`）：

| 传感器 | 原始字段 | 解释（对照 libssc 常量） |
|---|---|---|
| accel | `attr_0`: `id=19, val=0` | `SSC_ATTRIBUTE_RIGID_BODY=19`（libssc-common-private.h:63）；**无 id=16** |
| gravity | `attr_0`: `id=19, val=0` | 同上 |
| gyro | `attr_0`: `id=19, val=0` | 同上 |
| ambient_light | `attr_0`: `id=16, val=1` | `SSC_ATTRIBUTE_STREAM_TYPE=16`（:60）⇒ **on-change**（:73 `ON_CHANGE=1`） |
| proximity | `attr_0`: `id=16, val=1` | ⇒ **on-change** |

- 本地 `device/backup/stock-elden/vendor-etc-sensors/sensors/config/pakala_default_sensors.json`（及设备 config 目录的 `pakala_qrd_default_sensors.json`）中同构：`.accel/.gyro/.mag/.motion_detect/.accel_cal...` 的 `attr_0` 为 `id=19 val=0`；`.proximity/.ambient_light/.sar` 为 `id=16 val=1`。
- **交叉印证**：libssc 历史日志 `Enabling sensor (5230…) in 'on-change' mode`（ALS）与 `Enabling sensor (7037…) in 'continuous' mode`（accel）见 `kernel/sensors/archive/20261219-reports-old/sensors-t52-deploy-20261128.md:122-124`。⇒ registry 的 attr id=16 与运行期 libssc 选到的 stream-type 一致；**accel 未被 registry 配成 on-change，已证实**。
- 注意（推断）：accel 未显式写 id=16，firmware 运行期 attribute 是否一定返回 0（continuous），由固件默认值决定；历史连续模式日志（11-28）与该推断一致，但“固件不可被 override”仍需 §3 实验。

### 1.4 显式 `sample_rate` 在 registry 中的出现位置（均非 accel）

device `grep -rliE "sample_rate|..." /var/lib/hrpcd-root/sensors/registry/` 命中项里，与 rate 相关的原始字段：
- `sns_rotv.json.sns_rotv_platform.config`：`{"sns_rotv_platform.config":{"owner":"sns_rotv","min_report_rate":{"type":"flt","ver":"0","data":"1"},"debug_mode":{"type":"int","ver":"0","data":"0"},"sample_rate":{"type":"flt","ver":"0","data":"5"}}}` → 与 pitfall `kernel/sensors/pitfalls/sessions/107-G1-34-SSC已注册但accel发现不到-缺qrtr-tools.md:44` 的 `rotv ... sample-rate: 5 Hz` 精确吻合。
- `sns_tilt.json.sns_tilt`：`sample_rate=10`；`sns_amd.json.sns_amd`：`sample_rate=10`；`sns_rmd.json.sns_rmd`：`sample_rate=30`。
- 其它命中（`pakala_lsm6dso_0...ois_accel.odr_val`、`sns_ccd*`、`sns_mag_cal`、`parsed_file_list.csv` 等）是平台/算法配置或文件名索引，**不是 icm4x6xa accel 的 rate**。

### 1.5 设备 config JSON（`sensors/config/pakala_icm4x6xa_0.json`，293 行；与 stock 备份 sha 相同）

只含：`is_dri/hw_id/res_idx/sync_stream`、`bus_type/bus_instance/slave_config/min|max_bus_speed_khz/reg_addr_type/dri_irq_num/irq_*/rail_*/vddio_rail/rigid_body_type`、`.orient (x/y/z)`、`.gyro|.accel|.temp` 的 `fac_cal`（`corr_mat`/`bias`/`scale`）。**无 sample rate、无 stream type、无 ODR**（`grep -niE 'rate|odr|freq|stream|sample'` 仅命中 `sync_stream` 5 处）。

### 1.6 运行期 attributes 未取得（已证实“未取得”）

- 设备全量 journal（`journalctl --list-boots` 共 11 个 boot）`grep -iE "sample-rate:|stream-type:|Attributes populated for .accel|Enabling sensor"` = **0 行**（当前 boot `iio-sensor-proxy` 无 debug 环境，且无 claim 触发）。
- 仓内仅存一条 accel attribute 截取：`device/out/sensor-r71/ro.log.probe2:7-12`（`Attributes populated for 'accel' sensor` / `data-type: accel`，**未保留 stream-type/sample-rate 行**）。
- 仓内唯一 `sample-rate` 设备日志是 rotv 的 5 Hz（pitfall #107:44）。

---

## 2. 协议层与上游证据（区分“能传”与“被接受”）

1. **能传（直接证据）**：`SscEnableConfigRequest { required float sample_rate = 1; }`（`data/ssc-common.proto:150-155`）；libssc 只取 attrs 的首个正值（`src/libssc-sensor.c:392-400`）并在 `open` 时 `if (sample_rate <= 0) error; else msg.sample_rate = priv->sample_rate`（`:214-230`），无范围/枚举/null 校验；continuous 用 msg 513，on-change 用 msg 514 且无 payload（`:235-236`；常量 `libssc-common-private.h:30-31`）。
2. **回执存在但不暴露（直接证据）**：`SscConfigResponse { optional float sample_rate = 1; optional string mode = 5; }`（proto:158-165）；libssc 收到 msg 768 只 `g_debug("mode...")`/`g_debug("sample-rate...")`，然后完成任务（`:466-476`），**不把实际 rate 回写 `priv->sample_rate`、不检查是否等于请求值**。⇒ 固件若拒绝/钳制/忽略请求，用户态 API 看不到。
3. **无法从上层改（直接证据）**：`sample-rate`/`stream-type` 属性声明为 `G_PARAM_READABLE`（`libssc-sensor.c:847,866-882`），无 setter；ssccli 仅 `--sensor/--timeout/--debug`（`libssc-cli.c:160-170`），`--sensor` 路径会 `*_open_sync` 启用传感器；iio 3.9 SSC 驱动只读 `SSC_SENSOR_NAME`（`/tmp/iio-fdo/src/drv-ssc-accel.c:88-100`）。
4. **Qualcomm 文档/本地逆向（非本机，低-中置信度）**：`/tmp/b34-fix/libssc044/docs/Qualcomm-Sensorcore-Docs.md`（SDM845 逆向）：
   - 属性 6 = available ranges，示例列 `2,5,10,15,20,50,100 Hz`（:996-1020 附近；同节枚举 `SENSOR_AVAILABLE_RANGES=6`、`SENSOR_OPERATING_MODE=12`、`SENSOR_STREAM_TYPE=16`，stream type 0=continuous/1=on change，:957-979）；
   - config 消息 768 含 `10.0000`、`0.100000`、`NORMAL`（:660-700 附近）。
   - 这是**其他机型、逆向推断**，且上一轮报告已指出其属性编号与 libssc 常量有出入，不能作为 elden 证据。
5. **libssc issue #140（非本机，中置信度）**：`/tmp/libssc-issues.json`（issue 140，open 2026-12-15）正文含 `Stream Type : 0 (Streaming - continuous at fixed Hz)`、`Rates : 10.000000, 20.000000, 50.000000, 100.000000 Hz`（Pixel 3a 磁力计）；证明 firmware attributes **架构上可列多 rate**，但不证明 elden accel 列表。
6. **同板原厂 Android 基线（旁证，非 Linux SSC）**：`device/backup/HA2EXB0E-16+512/c0-baseline/dumpsys-sensorservice.txt:11-16`：`icm4x6xa Accelerometer (Non-wakeup/Wakeup) | continuous | minRate=1.00Hz | maxRate=400.00Hz`；`:44-49` ALS/proximity 为 `on-change | maxDelay=0us`；`:75-80` QTI gravity/linear_acceleration/rotv `continuous | minRate=5.00Hz | maxRate=200.00Hz`。说明原厂 HAL 层 accel 是 continuous-only、驱动支持宽范围多档，但运行时 SSC 固件的具体可用 rate 列表与“是否接受客户端任意 float”仍未证实。
7. **无官方 QMI SSC 规范/固件源码在本机**：未找到 Qualcomm 官方 Sensor Core 文档、也未找到 ADSP `icm4x6xa` sensor driver 的源码/二进制配置表；因此**固件是否校验/接受更低 rate、是否允许 accel 走 msg 514，不能下结论**。

---

## 3. 只读验证现状与最小实验方案（本轮未执行）

### 3.1 纯只读已能确定的

- registry：accel 无 `id=16`（默认 continuous），无 `sample_rate` 字段；ALS/prox 明确 id=16 val=1。✔
- 历史运行期日志：accel 以 continuous 启用（11-28/12-09）；ALS on-change。✔
- 现有 journal 无 attributes 明细（无 debug），无法不重启/不 enable 拿到 accel `sample-rate`。✔（已证实缺失）

### 3.2 方案 A（不 enable 传感器，仅 SSC attribute 查询；需批准后执行）

- 原理：libssc 的 `ssc_sensor_*_new_sync` 只发 `SUID`（默认值）与 `SSC_MSG_REQUEST_GET_ATTRIBUTES`（`enable_updates=false`），**不发 513/514**（`libssc-sensor.c:521-616`）。
- 做法：临时编译/放一个最小 libssc 程序（或复用现有 libssc 测试工具）调用 `ssc_sensor_accelerometer_new_sync`，随后 `g_object_get(SSC_SENSOR_SAMPLE_RATE / SSC_SENSOR_STREAM_TYPE)`；设 `G_MESSAGES_DEBUG=all` 还可直接捕获 libssc 的 `sample-rate: X Hz` / `stream-type: ...` 行（`:436-437`）。**不要**用 `ssccli --sensor accelerometer`（那会 `open_sync`=enable）。
- 判据：若只出 attributes 日志且无 `Enabling sensor`、无 1025 measurement，即未启用；得到 `stream-type`(continuous/on-change) 与 attributes 返回的 rate 值/列表（注意 libssc 只打印首个正值；若要看全部值需临时打印 `attr[i]->value_array`，属改代码，另立）。
- 风险：新建 QMI client 连接/握手；理论上不启动数据流，但仍是设备侧运行新进程，须你确认。

### 3.3 方案 B（会改变设备状态：enable 传感器；仅在明确批准后做，且须能回滚）

- 目标：验证固件是否接受更低 `sample_rate` 与 accel 是否接受 on-change。
- 做法（隔离，不重启 iio-sensor-proxy）：
  1. 复制 libssc 源码到临时树，改 `sensor_open()`：对 continuous 强制传目标 rate（例如 attributes 默认值的一半/1 Hz）；或把 `priv->stream_type` 临时设 1 走 msg 514；同时打印 `SscConfigResponse` 的 `mode`/`sample_rate`（已有 g_debug）。
  2. 用临时 `LD_PRELOAD`/独立测试二进制（或临时替换 `ssccli` 的库搜索路径）运行 10–20 s，**不重启 iio-sensor-proxy、不写入 `/usr/lib`**（或仅在单独 `LD_LIBRARY_PATH` 目录放置改过的 `libssc.so.2`）。
  3. 记录：`Configuration updated` 行的 `mode`/`sample-rate`；msg 1025 实际到达间隔（Hz）；QMI/SSC 是否返回错误/超时。
- 判据：①若回执 `sample-rate` 等于请求值且 1025 间隔≈目标 → 接受该 rate；若回执为其它值或仍是默认 → 固件钳制/忽略/拒绝（需区分“无回执但首包到达”路径，libssc 把首包也当启用成功，见 `:477-500` 注释）；②on-change：msg 514 后若仅姿态变化才出 1025、静止时无流 → 固件接受 accel on-change；若立即 10Hz/固定流或报错 → 不接受。
- 风险：3.9-1 + libssc 0.4.4 未修同步等待自旋/挂起（`ssc_common_wait_sync_context` `FALSE`）与 #437/#441 竞态；实验必须用单进程、带超时、可杀、不加到系统服务、结束确认无残留客户端（或重启传感器服务由你决定）。**本轮禁止执行。**

---

## 4. 已证实 vs 未证实

**已证实**
- elden registry/config 里 accel 无 `sample_rate`/`stream_type` 字段；ALS/prox 有 `stream-type(id16)=1`。路径见 §1。
- 本机 registry 里显式 `sample_rate` 仅见于算法传感器（rotv=5、tilt=10、amd=10、rmd=30），rotv=5 与历史 libssc 日志吻合。
- libssc 协议字段/发送逻辑/回执仅日志/无 setter；iio SSC 驱动不读 rate/stream-type 属性。
- 本机无任何已保存的 accel `sample-rate` 属性日志。
- 历史运行期 accel 为 continuous（11-28、12-09）；ALS on-change。

**未证实 / 缺失证据**
- elden accel 固件 attributes 实际返回的 `sample-rate`（单值/多值、数值）与 `stream-type` 的运行时值。
- 固件是否校验/接受客户端 `SscEnableConfigRequest.sample_rate`（更低 float 能否生效、是否钳制/忽略/报错）。
- accel 是否支持/接受 msg 514（on-change）。
- 固件是否接受 operating mode 切换（attr 12 / 配置消息）或提供 LPM 更省电；本轮未触及。
- 官方 Qualcomm Sensor Core 规范文本在本机不存在；本地逆向笔记是 SDM845/其他机型且编号有出入。

---

## 5. Sources

- Kept（本机设备只读，经 `device/scripts/device-ctl ssh` + `timeout`）：
  - `/var/lib/hrpcd-root/sensors/sns_reg.conf`、`sensors/config/json.lst`、`sensors/registry/`（345 文件）、`sensors/config/pakala_icm4x6xa_0.json`
  - registry：`pakala_icm4x6xa_0.json.icm4x6xa_0.accel{,.config}`、`pakala_qrd_default_sensors.json.default_sensors.{accel,gyro,gravity,ambient_light,proximity,rotv}.attr_0`、`sns_rotv.json.sns_rotv_platform.config`、`sns_tilt.json.sns_tilt`、`sns_amd.json.sns_amd`、`sns_rmd.json.sns_rmd`、`parsed_file_list.csv`
  - journal（11 boots 全量）无 sample-rate/stream-type/Enabling 行
- Kept（本地文件）：
  - `device/backup/stock-elden/vendor-etc-sensors/sensors/config/{pakala_icm4x6xa_0,pakala_default_sensors,pakala_qrd_default_sensors}.json`
  - `device/backup/HA2EXB0E-16+512/c0-baseline/dumpsys-sensorservice.txt:11-16,44-49,75-80`
  - `sensors-userspace/reports/libssc-sample-rate-research-20261224.md`、`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`
  - `kernel/sensors/archive/20261219-reports-old/sensors-t52-deploy-20261128.md:122-124`；`kernel/sensors/pitfalls/sessions/107-...md:44`；`device/out/sensor-r71/ro.log.probe2:7-12`
  - `/tmp/b34-fix/libssc044/src/{libssc-common-private.h,libssc-sensor.c,libssc-sensor.h,libssc-cli.c}`、`data/ssc-common.proto`、`mocking/ssc_server/data/sensor-accelerometer.json`
  - `/tmp/b34-fix/libssc044/docs/Qualcomm-Sensorcore-Docs.md`（逆向笔记，非权威）；`/tmp/libssc-issues.json`（issue #140 存档）
  - `/tmp/iio-fdo/src/drv-ssc-accel.c`
- Rejected/deprioritized：`Qualcomm-Sensorcore-Docs.md` 作为背景而非 elden 证据；未查外网（本轮禁外网发送）。
