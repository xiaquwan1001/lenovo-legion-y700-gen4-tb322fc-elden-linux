# libssc sample-rate / stream-type 真源调查（只读）

- 日期：2026-12-24（CST）
- 边界：只读本地源码/本地报告 + Codeberg 只读查询；未改代码、未改设备、未向任何上游发送内容、未 commit/push。
- 本地 libssc：`/tmp/b34-fix/libssc044`（`v0.4.4` = `0cf77b9`；本地 HEAD `f767855` 仅同步等待/日志补丁；采样与流类型逻辑已用 `git show v0.4.4:...` 逐行核对，与 HEAD 一致）。
- iio-sensor-proxy：`/tmp/iio-fdo` @ tag `3.9` = `0085ddf`。
- 上游 Codeberg：仓库 `https://codeberg.org/DylanVanAssche/libssc`，API 查询到默认分支 `main` 最新提交 `61d3f467`（2026-11-30），最新 tag 仍为 `v0.4.4`（2026-06-27）。外网部分查询受 504/超时影响，已在文中注明“未证实”。

---

## 结论摘要

1. `sample-rate` 与 `stream-type` 来自 **SSC 固件传感器属性**（经 QMI SSC 服务、由 libssc 发 `SSC_MSG_REQUEST_GET_ATTRIBUTES` 读取），不是 libssc 本地默认，也不是 QMI SDK 硬编码。
2. libssc 把它们作为 **只读内部字段** 读入，enable 时原样使用：continuous 发 msg 513 + `SscEnableConfigRequest.sample_rate`；on-change 发 msg 514 无负载；close 发 msg 10 `DisableReport`。
3. libssc 公共 API **没有** 设置采样率/流类型/占空比的方法、属性或环境变量；v0.4.4 与上游 main 现状相同。
4. iio-sensor-proxy 单方面只能做“消费端节流/忽略上报”或“缩短 claim 生命周期（Release→DisableReport）”；不能降低 DSP/QMI 输出率或减少 claim 期间唤醒次数。
5. 协议上 `SscEnableConfigRequest.sample_rate` 是 float，libssc 不做校验，理论上可传其它正值；但本机 firmware 是否接受更低 rate/on-change drive 未证实，不能猜。

---

## 1. 真源、读取路径与 enable/close 行为

### 1.1 属性来源：固件 registry → SSC attributes

- **直接证据（libssc 代码）**：
  - 属性 ID：`SSC_ATTRIBUTE_SAMPLE_RATE = 6`、`SSC_ATTRIBUTE_STREAM_TYPE = 16`（`src/libssc-common-private.h:50,60`）。消息 ID：`SSC_MSG_REQUEST_ENABLE_REPORT_CONTINUOUS = 513`、`SSC_MSG_REQUEST_ENABLE_REPORT_ON_CHANGE = 514`、`SSC_MSG_REQUEST_DISABLE_REPORT = 10`、`SSC_MSG_REQUEST_GET_ATTRIBUTES = 1`、`SSC_MSG_RESPONSE_GET_ATTRIBUTES = 128`（同文件 `:30-35`）。
  - 发现流程：先经 SUID 发现 sensor UID，再发 attributes 请求（`src/libssc-sensor.c:520-560`；`SscAttrRequest.enable_updates = false`，即不是订阅更新，`src/libssc-sensor.c:531-532`）。
  - 收到 `SSC_MSG_RESPONSE_GET_ATTRIBUTES` 后解析属性（`src/libssc-sensor.c:370-461`）：
    - `sample-rate`：遍历 `value_array`，取**第一个** `has_f && f > 0` 的值，随即 `break`；代码注释明确写 “Only a single sample rate is supported for now.”（`src/libssc-sensor.c:392-401`；v0.4.4 行号为 `386-395`）。
    - `stream-type`：要求 `n_v == 1` 且 `has_i`，取值存入 `priv->stream_type`（`src/libssc-sensor.c:402-405`；v0.4.4 `396-399`）。取值定义：0=continuous，1=on-change（`src/libssc-common-private.h:72-73`）。
  - 数据通路：libssc 通过 QRTR 找到 QMI `QMI_SERVICE_SSC`，发送 QMI SSC control 消息并把 protobuf 放入 `data`（`src/libssc-client.c:213-238, 295-300, 364-383`）。因此真源链路是 **固件 sensor registry（DSP/SSC）→ QMI SSC 响应 → libssc attributes**，不是 libssc 或 QMI SDK 常量。
- **外部旁证（Codeberg issue，非本机验证）**：issue #140 中用户 `sensh` 输出显示 firmware sensor info 里 `Rates : 10.000000, 20.000000, 50.000000, 100.000000 Hz`、`Stream Type : 0 (Streaming - continuous at fixed Hz)`，另一个 sensor `Stream Type : 1 (On-Change ...)`。来源：https://codeberg.org/DylanVanAssche/libssc/issues/140 （2026-12-15，open）。这说明 **firmware 属性层可以列出多个候选 rate**；libssc 只取第一个正值。但这是 Pixel 3a/sdm670 的用户报告，**不是本机 elden 的证据**，置信度中等。

### 1.2 公共字段只读、单一值、无 setter

- 公共宏：`SSC_SENSOR_STREAM_TYPE "stream-type"`、`SSC_SENSOR_SAMPLE_RATE "sample-rate"`（`src/libssc-sensor.h:47,49`）。
- GObject 属性注册为 `G_PARAM_READABLE`（`src/libssc-sensor.c:866,882`；v0.4.4 `860-866,876-882`），没有 `G_PARAM_WRITABLE`，`sensor_set_property()` 也只接受 uid/data-type/client（`src/libssc-sensor.c:720-746`）。
- 因此调用方（如 iio-sensor-proxy）只能读，不能通过公共属性改 rate/stream-type。
- **源码阅读发现（researcher inference，置信度中）**：属性用 `g_param_spec_string()` 声明（`src/libssc-sensor.c:866,882`，main 分支 `895,911`），但 `sensor_get_property()` 分别用 `g_value_set_uint()`/`g_value_set_float()`（`:768-775`）。这是 libssc 的类型声明不一致（潜在 GObject 警告/误用），不属于本次功耗结论的主线；iio 3.9 的 SSC 驱动也未读取这两个属性（`/tmp/iio-fdo/src/drv-ssc-*.c` 的 `g_object_get` 只读 `SSC_SENSOR_NAME`）。

### 1.3 enable 请求如何发送（continuous vs on-change）

- 直接证据（`src/libssc-sensor.c:202-251`；v0.4.4 行号 `202-244`）：
  - 若 `stream_type == CONTINUOUS`：构造 `SscEnableConfigRequest`，若 `sample_rate <= 0` 直接报错 `SSC_SENSOR_ERROR_SAMPLE_RATE_UNAVAILABLE`；否则 `msg.sample_rate = priv->sample_rate`，序列化后以 `msg_id = 513` 发送。
  - 若 `stream_type == ON_CHANGE`：不构造 payload，以 `msg_id = 514` 发送。
  - protobuf 定义：`SscEnableConfigRequest { required float sample_rate = 1; }`（`data/ssc-common.proto:150-155`）；响应 `SscConfigResponse { optional float sample_rate = 1; optional string mode = 5; }`（`:158-165`）。libssc 收到配置响应只打 debug 日志（包括 `sample-rate`，`src/libssc-sensor.c:465-474`），**不会把实际 rate 回写 `priv->sample_rate`**，也不校验固件是否接受请求。
- **补充（唤醒相关）**：每个请求的 `SscClientConfig` 硬编码 `processor = APSS`、`suspend_mode = SSC_SUSPEND_MODE_WAKEUP`（`src/libssc-client.c:181-183`），即 libssc 没有使用 no-wakeup 等更省电的 client 配置。

### 1.4 close 是否真的 DisableReport

- **是**（直接证据）：`sensor_close()` 以 `msg_id = SSC_MSG_REQUEST_DISABLE_REPORT (10)`、payload `NULL` 发送（`src/libssc-sensor.c:120-139`；v0.4.4 同位置），并等待 QMI control 请求完成（`sensor_close_ready` → `ssc_client_send_finish`，`src/libssc-sensor.c:101-118`；QMI 发送/响应在 `src/libssc-client.c:131-156, 232-238`）。
- 限制：`close_finish` 完成只代表 QMI 请求/应答层成功，不额外等待/确认 DSP 停止采样；且 iio-sensor-proxy 的 SSC 驱动在 Release 时确实调用 `ssc_sensor_*_close_sync()`（如 `/tmp/iio-fdo/src/drv-ssc-accel.c:120-130`、`drv-ssc-light.c:96-106`）。设备历史行为与现有报告一致：Release 后 report 停止继续流入（`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md:95`）。

---

## 2. 公共 API 是否允许配置？v0.4.4 与 upstream 现状

### 2.1 libssc 公共 API / 环境变量

- 公共头只暴露：`ssc_sensor_new(_finish)`、`ssc_sensor_open(_finish)`、`ssc_sensor_close(_finish)`（`src/libssc-sensor.h:52-59`），以及只读 GObject 属性（name/vendor/data-type/stream-type/available/sample-rate/mount-matrix）。**没有** `set_sample_rate`、`set_stream_type`、占空比、operating mode、threshold 或低功耗方法。
- `src/` 内无 `getenv`/环境变量读取（除 CLI 设置 `G_MESSAGES_DEBUG` 外，`src/libssc-cli.c:190-205`）；`ssccli` 的 CLI 选项只有 `--version/--debug/--sensor/--timeout`（`src/libssc-cli.c:150-160`），不能传 rate/stream-type。
- 常量中仅有属性 ID `SSC_ATTRIBUTE_OPERATING_MODES(12)`、`SSC_ATTRIBUTE_LOW_LATENCY_RATES(25)`，但 `report_received()` 的 switch **未解析**它们（`src/libssc-sensor.c:379-412` 只处理 0/1/3/6/16/20）。
- 子类（accel/light/compass/proximity 等）仅连接 measurement 信号并调用父类 open/close，没有额外 rate 配置（例如 `src/libssc-sensor-light.c:60-98,127-140`）。
- 结论：**调用方无法通过当前 libssc 公共 API 设置采样率/流类型/占空比**。

### 2.2 v0.4.4 与 upstream main 对比

- v0.4.4（2026-06-27）与上游 `main` 最新（`61d3f467`，2026-11-30）在 `src/libssc-sensor.c` 的 sample-rate/stream-type 读取与 enable 分支上相同：均为 `SSC_ATTRIBUTE_SAMPLE_RATE` 只取首个正值、`SSC_ATTRIBUTE_STREAM_TYPE` 单值，enable 走 513/514，无 setter（本地 `git show v0.4.4` 与 `https://codeberg.org/DylanVanAssche/libssc/raw/branch/main/src/libssc-sensor.c` 对照，224/393-405/895-917 行）。
- 上游 tags 最新仍为 `v0.4.4`；仓库 API 显示 `open_pr_counter: 0`（查询日 2026-12-24）。v0.4.4 之后 main 的提交集中在 GError 传播、日志/空指针/测试、CLI 单位、discover 超时等，未出现采样率配置功能（`https://codeberg.org/DylanVanAssche/libssc/commits` 列表可见）。

### 2.3 上游 issue/PR 是否有 configurable sample-rate / on-change / low-power

- **已查范围**：Codeberg issues API 按关键词 `sample rate` / `sample-rate` / `rate` / `power` / `low power` / `on-change` / `stream type` / `configure` / `polling` 检索标题+正文（issue 1–140，含 open/closed）。**未发现**明确请求“可配置 sample-rate / 强制 on-change / 低功耗模式”的 libssc issue 或 PR。
- 相邻但不等于该需求：issue #140（open，2026-12-15，磁力计校准）正文只是**引用**了 firmware 的 `Rates: 10,20,50,100 Hz` 与 `Stream Type: 0/1`；issue #98（open，2025-10-22，proximity hang）与 #125（open，2026-06-20，config update 崩溃）提及 stream/config，但主题是挂起/崩溃，不是采样率配置。
- **未证实/限制**：Codeberg API 多次出现 504/读超时，上述检索主要覆盖可返回的 issue 列表（1–140 页）与关键词结果；无法证明历史上没有任何已删除/合并的 PR 讨论。结论应表述为“本轮可查范围内未发现专门讨论”，而不是绝对不存在。上游 PR 列表（open=0，closed 查询超时）未完整遍历。

---

## 3. iio-sensor-proxy 想省电：能做什么、不能做什么

### 3.1 仅改 iio-sensor-proxy 能做的（用户态）

| 手段 | 能降低什么 | 不能降低什么 / 风险 | 证据 |
|---|---|---|---|
| 消费端节流/去抖/限频（例如对 D-Bus 上报加 deadband、限次） | 减少 D-Bus 属性变更、背光写入等 AP 侧唤醒/功耗 | **不改变** SSC 采样率与 QMI 上报流；每次 measurement 仍从 DSP 唤醒 AP/libssc 主循环 | 本地补丁记录：`kernel/sensors/archive/20261219-reports-old/iio-proxy-patches-20261128.md:25-41`（1507 样本/301 s，代理逐样本直通 1410/301 s）；SSC 驱动无 GLib timer，见 contract §2.2 |
| 在 daemon 内忽略/丢弃上报 | 减少后续业务处理/事件 | 同上，丢弃发生在收到 QMI report 之后，**不减少唤醒次数与 DSP 输出率** | `drv-ssc-*.c` 直接连接 `measurement` 信号，libssc 无过滤层；源码事实 |
| 缩短 claim 生命周期：息屏/锁屏/关闭时 Release | 释放后发 `DisableReport`，真正停 SSC report（以及停 IIO buffer/timer） | 仍有 Release→再 Claim 的首读数延迟；3.9-1 有 claim 竞态与 libssc 0.4.4 同步等待自旋/挂起风险，频繁 Claim/Release 高风险 | `drv-ssc-accel.c:102-130`、`libssc-sensor.c:120-139`；风险见 `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md:10,66-68` 与 contract §2.2/§4.2 |
| 多客户端合并 claim | 避免重复启用/叠加采样 | 多客户端本来就不叠加采样；仍有任一客户端持有就继续采样 | contract §2.1/§2.2 |

### 3.2 仅改 iio-sensor-proxy **不能**做的

- 不能修改 DSP/SSC 的 QMI 输出率、不能把 continuous 改 on-change、不能在 claim 期间降低固件采样率/唤醒率：libssc 公共 API 无入口（见 §2），iio 的 D-Bus API 也没有采样率/trigger/one-shot 配置（`/tmp/iio-fdo/src/net.hadess.SensorProxy.xml`；contract §1.1/§3.1）。
- 不能通过 `iio_fixup_sampling_frequency()` 降频（只对 IIO buffer 生效且只把 <10 Hz 抬到 ≥10 Hz，且不适用于 SSC 驱动）。
- 不能控制 SSC client 的 `suspend_mode`（libssc 硬编码 WAKEUP，`libssc-client.c:181-183`）。

### 3.3 协议层是否存在可请求的更低 rate / on-change 字段

- **存在字段**：`SscEnableConfigRequest.sample_rate` 是 `required float`（`data/ssc-common.proto:150-155`），libssc 仅做 `>0` 检查后原样发送（`libssc-sensor.c:217-225`），没有范围/枚举/固件支持列表校验。消息 ID 513（continuous）与 514（on-change）都已定义（`libssc-common-private.h:30-31`）。
- **但没有本机证据证明 firmware 接受更低 rate 或 accel 可用 on-change**：
  - 本机日志/报告只证明 accel 以 `continuous` 模式启用、ALS 以 `on-change` 模式启用（见 §4），以及固件属性给出的 rate 被原样使用；本轮未读取本机 firmware registry 中的可用 rate 列表，未做“传较低 rate 请求并观察实际输出”的实验。
  - 外部旁证（issue #140，非本机）说明某个 firmware registry 会列出多个离散 rate（10/20/50/100 Hz），并存在 Stream Type=0/1；这只能证明“协议/固件存在多 rate 概念”，**不能证明 elden 的 accel 支持哪些 rate、是否接受 enable 请求里的任意 float、或 on-change 是否可用**。
  - `SscConfigResponse` 的 `sample_rate`/`mode` 回应在 libssc 里只记日志、不反馈给调用方（`libssc-sensor.c:465-474`），所以即使 firmware 降级/拒绝，libssc 公共 API 也不暴露结果。
- **结论**：协议消息本身留了 `sample_rate` 字段，但要成为可用能力，至少需要 libssc/固件层支持并在目标设备上验证；现阶段不能对 elden 断言“可请求更低 rate”。

---

## 4. 设备侧可引用的本地证据

1. **accel continuous / ALS on-change 启用日志**：
   - `kernel/sensors/archive/20261219-reports-old/sensors-t52-deploy-20261128.md:122-124`
     （`Enabling sensor (7037…) in 'continuous' mode`、`Enabling sensor (5230…) in 'on-change' mode`）。
   - 同文件 `:12`（ALS `on-change` → `Emitted light changed`）。
2. **ALS on-change 实测≈5 Hz / 16 lux 量化**：
   - `kernel/sensors/archive/20261219-reports-old/iio-proxy-patches-20261128.md:28-41`
     （`Enabling sensor (…165) in 'on-change' mode`；`Light level sent by driver` 1507 条/301 s ≈ 5 Hz；代理 `Emitted light changed` 1410/301 s）。
   - `kernel/sensors/archive/20261219-reports-old/sensors-orientation-als-20261128.md:184-193`
     （`ssccli --sensor light --timeout 60`：303 样本/60 s≈5 Hz，0–496 lux，286 次跳变/60 s，量化 16 lux）。
   - `device/pitfalls/sessions/605-非root-dbus-monitor看不到单播-传感器频次口径作废.md:12`（传感器层≈5 Hz，0–496 lux）。
3. **libssc 属性日志**：
   - `kernel/sensors/pitfalls/sessions/107-G1-34-SSC已注册但accel发现不到-缺qrtr-tools.md:44`
     （`Discovered 'rotv' sensor (…)` / `name: Rotation Vector / vendor: QTI / sample-rate: 5 Hz`，说明 libssc 日志直接打印固件属性）。
   - `device/out/sensor-r71/ro.log.probe2:7-12`
     （`Attributes populated for 'accel' sensor` / `data-type: accel`，为设备侧 libssc attribute 日志样本；该截取未保留 stream-type/sample-rate 行）。
4. **既有综合报告**：
   - `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md:95,107-108`
     （SSC 驱动 behavior；accel continuous 为主功耗来源；`sample-rate`/`stream-type` 固件决定、3.9 无旋钮）。
5. **libssc 0.4.4 同步等待风险（主张缩短 claim 生命周期时必读）**：
   - `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md:10,66-68`
     （`g_main_context_iteration(default, FALSE)` 无超时自旋，全部 `*_sync` 包装走它）。

---

## 5. 未证实 / 缺失证据

- 未在 elden 上实测“通过 enable 请求传更低 rate/on-change 是否被固件接受”，也未读取本机 firmware registry 的完整 rate 列表；因此不能宣称本机可降频。
- 未做功耗实测；accel 在 elden 上的精确输出 Hz 本轮未重新采样（历史记录只证明 `continuous` 模式；ALS 历史≈5 Hz）。
- 上游 Codeberg 查询受 API 504/超时影响，无法完整遍历全部 closed PR/issue；未证实是否存在更早的已关闭 PR 讨论过 rate 配置。
- Codeberg issue #140 的 `Rates: 10,20,50,100 Hz` 属于其他设备/用户报告，不是本机证据。

## 6. Sources

- Kept:
  - `/tmp/b34-fix/libssc044`（v0.4.4 + 本地同步补丁）— 主证据：属性读取、enable/close、公共 API。
  - `https://codeberg.org/DylanVanAssche/libssc`（main 源码、tags、commits、issues）— 上游现状；最新 main `61d3f467`，最新 tag `v0.4.4`。
  - `https://codeberg.org/DylanVanAssche/libssc/issues/140` — 外部 firmware 多 rate/stream type 旁证（非本机）。
  - `/tmp/iio-fdo` @ 3.9 — iio-sensor-proxy SSC 驱动调用路径与 D-Bus API 边界。
  - 仓内报告见 §4。
- Rejected/deprioritized:
  - `docs/Qualcomm-Sensorcore-Docs.md` — 逆向笔记，部分枚举编号与 libssc 常量不一致（例如 sample rate/available ranges 编号），不作为权威证据，仅在需要背景时参考。
  - 设备 `/sys` 与当前 journal 未在本轮重新采集；设备现态沿用 `iio-sensor-proxy-contract-20261224.md` 已有只读记录。
