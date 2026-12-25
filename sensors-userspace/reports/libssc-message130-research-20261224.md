# libssc SSC Message 130（0803/0802）语义与固件 rate/stream-type 能力调研（只读）

- 日期：2026-12-24（CST）· taskboard `t-20261224-5b1709`
- 边界：只读。未改代码、未碰设备、未发上游；本地 libssc 树 `/tmp/b34-fix/libssc044`（v0.4.4）、
  上游 `codeberg.org/DylanVanAssche/libssc` 只读 API/raw 查询、Qualcomm 官方文档与开源 mirror 的 proto 文件只读引用。
- 引用前序设备实证：`sensors-userspace/reports/libssc-firmware-rate-device-test-20261224.md`（读数全部照抄）；证据日志在
  `phosh/reports/artifacts/libssc-firmware-rate-20261224/`。

## 结论摘要

1. **Message 130 = 框架级错误事件 `SNS_STD_MSGID_SNS_STD_ERROR_EVENT`**，payload `0803` = 字段 1 varint 3 =
   `SNS_STD_ERROR_INVALID_TYPE`（"消息含无效数据类型：未知 message ID …"）；`0802` = `SNS_STD_ERROR_NOT_SUPPORTED`。
   即：固件**拒绝**了加速度计的 `ENABLE_REPORT_ON_CHANGE`（msg 514）请求。这与 Qualcomm 文档「514 只用于 on-change
   传感器（proximity/ALS 等）」一致 —— accel 是 streaming 类型传感器，发 514 属未支持/未知 message ID。
2. **固件能力（只按本机实证）**：`icm4x6xa` accel attributes 只读到一个正值 `25 Hz` + `continuous`；连续请求 5/1 Hz
   被忽略（无第二次 config event、实测仍 ≈25 Hz）；请求 100 Hz 被接受（+2 ms 出现第二次 768、实测 99.68 Hz）；
   on-change 被错误事件拒绝、0 测量。**"更低 continuous rate" 在本机未证实可用**；**accel on-change 已证实不可用**。
3. **上游化评估**：无上游重复（libssc 8 个 open issue / 50 条 PR 无「可配 rate/stream-type」主题；iio-sensor-proxy
   dedup 29 hits 只有 #378/#351/!383 相邻）。建议拆两件：**(a) libssc bug：不处理 130 错误事件 → `open_sync` 挂死到超时**
   （证据直接、争议小）；**(b) 能力缺口（暴露可用 rate 列表 / 可选 rate 请求）落 libssc**，iio-sensor-proxy 只是消费端。
   本轮不动手（需裁定，见 §4）。

## 1. Message 130 / payload 0803·0802 解码

**直接证据（协议文档 + libssc 日志）**

| 项 | 值 | 证据锚点 |
|---|---|---|
| message ID 分区 | 0–127 请求；**128–255 非周期性事件（框架保留）**；256–511 周期事件；512–767 请求；768–1023 非周期事件；1024–1536 周期事件 | Qualcomm《Client》API guide（80-P9361-100）"Client Proto → Message IDs"：https://docs.qualcomm.com/doc/80-P9361-100/topic/client.html |
| 130 | `SNS_STD_MSGID_SNS_STD_ERROR_EVENT = 130`（框架级错误事件） | `sns_std.proto`（Qualcomm proto，开源 mirror：https://raw.githubusercontent.com/rtx4d/android_vendor_meizu_m1872/master/proprietary/etc/sensors/proto/sns_std.proto） |
| 128 / 129 / 130 | 128=`SNS_STD_ATTR_EVENT`、129=`SNS_STD_FLUSH_EVENT`、130=`SNS_STD_ERROR_EVENT` | 同上（同一枚举） |
| payload `08 03` | protobuf 字段 1、wire type 0（varint）、值 3 → `sns_std_error_event.error = 3` | `message sns_std_error_event { required sns_std_error error = 1; }`（sns_std.proto）；日志 `onchange-payload.log:64`（2 字节 `0803`） |
| `sns_std_error` 枚举 | 0 NO_ERROR、1 FAILED、2 NOT_SUPPORTED、3 **INVALID_TYPE**、4 INVALID_STATE、5 INVALID_VALUE、6 NOT_AVAILABLE、7 POLICY | `sns_std_type.proto`（同 mirror）：https://raw.githubusercontent.com/rtx4d/android_vendor_meizu_m1872/master/proprietary/etc/sensors/proto/sns_std_type.proto |
| INVALID_TYPE 定义 | "Message contains invalid data type, e.g., unknown message ID, unknown registry group, or unexpected Sensor UID." | 同上（注释原文） |
| 514 定义 | `SNS_STD_SENSOR_MSGID_SNS_STD_ON_CHANGE_CONFIG = 514`，无消息体；"An enable request from a client to an on-change sensor"；官方文档："Enables streaming for on-change sensors such as proximity, ambient light, and step detect" | sns_std_sensor.proto（同 mirror）；Qualcomm《Messages》(80-80022-7) https://docs.qualcomm.com/doc/80-80022-7/topic/data_model.html |
| 513 定义 | `SNS_STD_SENSOR_CONFIG = 513`（payload `sns_std_sensor_config{sample_rate}`），= 流式请求 + 配置 ack | 同上 |

**日志时序（直接证据）**：`onchange-payload.log:60-64` —— 10:54:50.774 `Enabling sensor (7037… ) in 'on-change' mode`
→ .775 `Sensor enable request sent successfully` → 同 1 ms 内 `Message 130 … payload (2 bytes): 0803`；无 768、无 1025。
`onchange.log:60-63` 仅无 payload 调试版，同现象。

**来源分层说明**
- `0803 → INVALID_TYPE`：**direct evidence**（ID 枚举 + 枚举值 + proto 字段号三者独立吻合）。
- 语义推断（**researcher inference，中-高置信**）：accel 是 `stream-type=continuous` 传感器，Qualcomm 的 on-change
  enable（514）只对 on-change 传感器定义；框架/实例收到 514 视为未知/不适用 message ID → 返回 INVALID_TYPE 错误事件。
- `0802 → NOT_SUPPORTED`：**该码只在前序报告正文中被提及**（`libssc-firmware-rate-device-test-20261224.md:38`
  「另一次运行还出现 0802」），在本轮 grep 整个 `artifacts/libssc-firmware-rate-20261224/` 仅找到 `0803`
  （`onchange-payload.log:64`），**找不到 0802 的原始日志** ⇒ 编码值语义（2=NOT_SUPPORTED）可确认，但「固件确实回过
  0802」标**未证实**（可能是第二次运行未落盘或报告笔误）。

## 2. 固件是否支持更低 sample-rate / on-change（只读文献 + 既有实证）

| 命题 | 结论 | 证据 | 类型 |
|---|---|---|---|
| accel attributes 值 | 只读到 `sample-rate: 25.000000 Hz`、`stream-type: continuous` | `onchange.log:6-8`；`isolated-rate100.log:57` | direct |
| attributes 里是否列了多档 rate | **未证实**。libssc 只取并只打印第一个正值（`"Only a single sample rate is supported for now."`，`libssc-sensor.c:392-400`），日志看不到全数组 | libssc 源码 + 日志 | 未证实 |
| 协议层是否可传其它 rate | 可传（`SscEnableConfigRequest.sample_rate required float`，仅校验 >0 后原样发送 msg 513） | `data/ssc-common.proto:150-155`；`libssc-sensor.c:214-230` | direct |
| 5 Hz / 1 Hz continuous 请求 | 固件忽略：只有 enable 时的 1 次 768（`sample-rate: 25.000000 Hz`），**无第二次 768**，实测 ≈25 Hz（独占也一样） | `rate1-continuous.log:64-68`、`no-iio-rate1.log:64-68`；设备测试报告 §2 | direct（请求无效） |
| 100 Hz continuous 请求 | 被接受：enable 后 **+2 ms 出现第二次 768**（`isolated-rate100.log:69`），实测 99.68 Hz（10.03 ms） | 同上 | direct |
| 768 的 `sample_rate` 字段语义 | 官方：`SNS_STD_SENSOR_PHYSICAL_CONFIG_EVENT` 反映物理传感器当前配置；但首次 ack（25 Hz）先于第一次 1025 到达，且 100 Hz 实测证明实际率变了 ⇒ **首个 768 的 25 Hz 不可当作请求结果**（researcher inference：首个 768 为 ack/旧值，第二个才是切换后配置） | docs 80-80022-7；`isolated-rate100.log:64-69` | 推断 |
| accel 强制 on-change | 被固件拒绝（§1） | `onchange-payload.log:60-64` | direct |
| ALS 自然 on-change | 正常启用；无事件时 0 测量（不是错误） | `light-onchange-natural.log`；前序报告 §2 结论 4 | direct |
| registry（本机真源） | accel 无 `id=16`（继承默认 continuous）、无 `sample_rate`/`odr` 字段；ALS/prox 显式 `id=16 val=1` | `sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md:41-50` | direct |
| 同板原厂 Android 基线 | `icm4x6xa Accelerometer | continuous | minRate=1.00Hz | maxRate=400.00Hz` | `device/backup/HA2EXB0E-16+512/c0-baseline/dumpsys-sensorservice.txt:11-16` | direct（见矛盾） |

**可请求更低客户端 rate 的协议机制（新发现，未在 elden 验证）**：Qualcomm 官方 `sns_client_request_msg` 带可选
`resampler_config`（`SNS_RESAMPLER_RATE_FIXED`：按请求速率插值交付；`SNS_RESAMPLER_RATE_MINIMUM`：不低于请求速率）与
`threshold_config`（相对/绝对值阈值触发）；按请求速率交付，并不等于降低传感器 ODR。libssc 的
`SscClientRequest` 只定义了字段 1–4（uid/msg_id/config/request），**没有 resampler/threshold 字段**
⇒ 即使固件支持，libssc 当前也发不出去。来源：docs 80-80022-7（direct）；libssc proto（direct）；
"elden 固件是否实现 resampler" = **未证实**。

## 3. 上游化：落点评估与查重（只读，未发言）

**已证实的能力缺口（libssc，v0.4.4 与 main 现状一致）**
1. **不处理 130 错误事件**：`report_received` 只处理 128/768/1025/769 与 SUID 等，无 130 分支；`open_sync` 任务只能等
   768/1025 或超时 ⇒ 固件回 130 时挂到 `timeout`（本次 rc=124）。上游 `main` 的 `src/libssc-common-private.h`
   与 `src/libssc-sensor.c` 今日抓取仍无 `130`/`ERROR_EVENT` 常量或分支。
2. **rate/stream-type 只读**：两属性 `G_PARAM_READABLE`，无 setter、无环境变量、`ssccli` 无 rate 选项。
3. **attributes 只取首个正值**（issue #17 是为此而改），不暴露 `[rates]`（attr 6）全数组；attr 11/12/25
   （RANGES/OP_MODES/LOW_LATENCY_RATES）完全未解析。
4. proto 缺 resampler/threshold 字段（§2 末）。

**查重结果**
- libssc（Codeberg API，2026-12-24 只读）：open issues 8 条（140/139/135/125/120/98/71/19），**无**「可配
  sample-rate / stream-type / on-change / 低功耗模式」主题；关键词检索（sample rate / stream type / on-change /
  power / operating mode）仅命中 #140（引用固件列出多 rate）、#17（closed：取首个非零 rate）、#98（proximity 挂起）；
  PR 列表（50 条）无相关。
- iio-sensor-proxy：`/tmp/ug-iio-dedup.json`（29 hits）显示相邻线只有 **#378**（one-shot / sampling interval，
  我方评论 `3876319`、固件实测补充 `3876521` 已在 2026-12-24 发出，见 `sensors-userspace/drafts/iio-sensor-proxy-upstream-20261224/SENT.md`）、
  **#351**（Qualcomm SSC support）、**!383**（global rate limiting）、#357（closed，IIO buffer 采样率）。

**建议（researcher 推断，交 supervisor 裁定）**
- **(a) 值得上游，落 libssc，形态=bug/健壮性问题**：未处理 `SNS_STD_MSGID_SNS_STD_ERROR_EVENT`(130) 导致
  `open_sync` 挂死。证据链纯源码+日志，与固件能力无关，跨机型普遍（任何传感器拒绝请求都会触发）。
- **(b) 能力缺口主落点也是 libssc**（API 所有权在它）：① 暴露 attr 6 全数组/`stream-type` 支持列表；
  ② 可选、向后兼容的客户端侧 rate 请求（以及若固件支持，resampler 字段）。iio-sensor-proxy 侧只能做消费端
  （D-Bus 目前无 rate/one-shot 入口），已有 #378 承载需求，**不建议在 iio 另开事件**。
- **但先补证据再提 (b)**：本机 5/1 Hz 被忽略、accel on-change 被拒 —— 若固件本就不支持更低 ODR，(b) 对 elden
  无功耗收益；真正值得先证的是 attributes 里到底列了哪些 rate（见 §5 下一步）。

## 4. 未证实 / 缺失证据

1. **`0802` 的原始日志**：只在报告正文出现；artifacts 仅有 `0803`。
2. **accel attributes 的完整 rate 列表**：libssc 只打印首个正值；`isolated-rate100.log` 中 attributes 只有一行
   `sample-rate: 25.000000 Hz`。要拿到全数组需临时打印 `attr[i]->value_array`（改代码/另立任务）。
3. **"固件把低 rate 钳到 25 Hz" 的机制**：是 registry 最小 ODR、sensor 自身 ODR 表，还是框架层策略，**未知**。
4. **eden 固件是否有 resampler / threshold / operating-mode 能力**：未知（协议字段存在 ≠ 固件实现）。
5. **第二个 768 的内容**：`isolated-rate100.log:69` 只打印 ID，无字段（libssc 在首包完成任务后不再解包）→
   「第二个 768 = 100 Hz 配置」是推断。
6. **矛盾未解**（下节）：原厂 Android 声明 minRate=1 Hz，与 Linux 侧 1 Hz 请求被忽略不一致。

## 5. 矛盾与下一手

- **矛盾（recorded）**：同板 Android `dumpsys` 报 `icm4x6xa Accelerometer continuous minRate=1.00Hz maxRate=400.00Hz`
  vs Linux 侧请求 1 Hz 实测仍 ≈25 Hz。可能解释（均**未证实**）：Android HAL 走不同注册表/实例、用了 resampler/批处理
  路径、或 dumpsys 的 min/maxRate 只是 HAL 声明值而非实测生效值。**不静默消解。**
- **最小只读下一步（不 enable，不改状态）**：用 libssc `ssc_sensor_accelerometer_new_sync` 仅做 SUID+GET_ATTRIBUTES，
  配 `G_MESSAGES_DEBUG=all` 打印，并把 `attr[6]->value_array` 全量打印（需一次性本地编译，不改系统库）——
  即可判定「attributes 是否列了更低 rate」，为 (b) 是否立项定案。

## Sources

- Kept: Qualcomm《Client》API guide (https://docs.qualcomm.com/doc/80-P9361-100/topic/client.html) — message ID 分区与
  `sns_client_*` 结构（官方）。
- Kept: `sns_std.proto` / `sns_std_type.proto` / `sns_std_sensor.proto`（mizzu mirror raw，Qualcomm 开源 proto） —
  130 枚举、`sns_std_error`、513/514/768 定义。
- Kept: Qualcomm《Messages》(https://docs.qualcomm.com/doc/80-80022-7/topic/data_model.html) — 514 语义、768 语义、
  resampler/threshold、attribute 表。
- Kept: libssc 本地 v0.4.4 `/tmp/b34-fix/libssc044` + 上游 raw main（2026-12-24）— 常量、解析、无 130 分支。
- Kept: Codeberg API（libssc issues/pulls）、`/tmp/ug-iio-dedup.json` — 查重。
- Rejected/deprioritized: libssc issue #140 正文（Pixel 3a，非本机）；`Qualcomm-Sensorcore-Docs.md`（SDM845 逆向，
  属性编号与 libssc 有出入，低置信）；Blog/论坛搜索结果（无可引用协议证据）。
