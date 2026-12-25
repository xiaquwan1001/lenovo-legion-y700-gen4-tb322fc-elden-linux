# elden SSC 固件 sample_rate / on-change 上机实验（2026-12-24）

- 前置调查：`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`、`sensors-userspace/reports/libssc-sample-rate-research-20261224.md`、`sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md`。
- 授权：用户 2026-12-24 明确允许一次会改变设备状态的传感器 enable 实验；全程只读/设备锁，未安装任何系统包、未改 `/usr`、未改配置。
- 设备：TB322FC/elden，Debian `forky/sid` arm64；`iio-sensor-proxy 3.9-1`、`libssc2 0.4.4-2.1`。
- 方法：在宿主交叉编译 libssc `v0.4.4`（含仓内 3 个同步/UAF 补丁）+ 仅测试用的环境变量覆盖，
  生成临时 `/tmp/ssc-rate-exp/{libssc.so.2,ssccli}`（未安装到系统；`device-ctl put` 上传、实验后从 tmpfs 清除/待重启清空）。
  - 覆盖点：`libssc-sensor.c` 在 attributes 解析日志之后、enable 之前，按 `SSC_TEST_SAMPLE_RATE` 改 `priv->sample_rate`，按
    `SSC_TEST_STREAM_TYPE=continuous|on-change` 改 `priv->stream_type`；原始 attributes 日志保留。
  - `ssccli` 加速度输出加 `t_ms=<g_get_monotonic_time()/1000>` 便于统计实际报告频率。
  - 构建产物 sha256：`libssc.so.2 bd127c3c…`（含 payload 调试版）、`ssccli abd81df5…`；测试后临时目录已移除（见 §4）。
- 证据日志：`phosh/reports/artifacts/libssc-firmware-rate-20261224/`。

## 1. 设备基线与并发客户端

- 加速度传感器属性（`baseline.log`）：
  - `name: icm4x6xa`，`vendor: TDK-Invensense`，`data-type: accel`
  - `stream-type: continuous`
  - `sample-rate: 25.000000 Hz`
  - `available: yes`，`mount-matrix: undefined`
- 实验前设备并非独占：`ssc-udp-relay.service` 持续拉起 5 个 `ssccli --sensor … --timeout 3600`
  （accelerometer/gyroscope/magnetometer/light/proximity，启动于 10:25），另有 `iio-sensor-proxy` active。
  为隔离：
  1. 先 `systemctl stop ssc-udp-relay.service`，确认 device 侧 `ps` 无 `ssccli`；
  2. 随后为“无其他客户端”测试临时 `systemctl stop iio-sensor-proxy`（iio 已确认 inactive、无客户端）；
     实验后已重新 `systemctl start iio-sensor-proxy` 和 `ssc-udp-relay.service`（均 active，relay 5 个子进程恢复）。

## 2. 实验结果

| 实验 | 请求 | 固件配置响应（`Configuration updated`） | 实际报告 | 日志 |
|---|---|---|---|---|
| 基线（relay 停/iio 停对照见下行） | 默认 attributes | `mode: NORMAL`, `sample-rate: 25.000000 Hz` | n=117, span=4655 ms, avg Δ=40.13 ms ⇒ **24.92 Hz** | `isolated-baseline.log` |
| 低 rate（有 relay/iio） | `SSC_TEST_SAMPLE_RATE=5` continuous | `25.000000 Hz` | n=142, span=5649 ms, avg Δ=40.06 ms ⇒ **24.96 Hz** | `rate5-continuous.log` |
| 低 rate（有 relay/iio） | `SSC_TEST_SAMPLE_RATE=1` continuous | `25.000000 Hz` | n=130, span=5168 ms, avg Δ=40.06 ms ⇒ **24.96 Hz** | `rate1-continuous.log` |
| 低 rate（**仅本客户端**：relay/iio 均停） | `SSC_TEST_SAMPLE_RATE=5` continuous | `25.000000 Hz` | n=115, span=4414 ms ⇒ **≈25 Hz**（avg 38.72 ms） | `no-iio-rate5.log` |
| 低 rate（**仅本客户端**：relay/iio 均停） | `SSC_TEST_SAMPLE_RATE=1` continuous | `25.000000 Hz` | n=100, 开→关 4.50 s（≈**22 Hz** 平均；时间戳成簇，不按 Δ 计） | `no-iio-rate1.log` |
| 高 rate（relay 停；iio active 未确认 claim） | `SSC_TEST_SAMPLE_RATE=100` continuous | 响应仍打印 `25.000000 Hz` | n=404, span=4043 ms, avg Δ=10.03 ms ⇒ **99.68 Hz** | `isolated-rate100.log` |
| on-change（有/无 iio 均相同） | `SSC_TEST_STREAM_TYPE=on-change` | **无 `Configuration updated`**；收到未处理 `Message 130`，payload `0803`（另一次运行还出现 `0802`） | 0 条测量；`ssccli` `open_sync` 挂起直到 `timeout` 杀死（rc=124） | `onchange.log`、`onchange-payload.log`；无 iio 运行见 §3 输出 |

**结论（只按实证口径）**：

1. **低 sample_rate 未被固件接受/生效**：本机 `icm4x6xa` 加速度计 attributes 只有 `25 Hz / continuous`；
   请求 `5 Hz` 与 `1 Hz` 时，即使把 `iio-sensor-proxy` 和 `ssc-udp-relay` 全部停掉（无其他客户端），
   配置响应仍是 `sample-rate: 25.000000 Hz`，实际输出仍 ≈25 Hz（不是 5/1 Hz）。⇒ 对这块固件，**低于 25 Hz 的 continuous 请求无效/被钳到 25 Hz**；
   因此“iio-sensor-proxy 暴露更低采样率请求”在本机至少需要 SSC 固件/registry 支持更低 rate，单改 libssc/iiO 不足以降 DSP 输出率。
2. **高 sample_rate 请求有实际效果但响应字段不可靠**：请求 `100 Hz` 时实际报告约 `99.68 Hz`（10 ms 间隔），
   而 `Configuration updated` 仍打印 `25.000000 Hz`（说明该字段在本固件/协议下不能当作实际生效频率；本次高 rate 测试时 iio 仍在运行，
   未做“完全无其他客户端”的 100 Hz 复测）。
3. **on-change 对 accel 不可用**：把 enable 请求从 `continuous`(513) 改为 `on-change`(514) 后，请求发送成功，
   固件回 `Message 130`（payload protobuf 字节 `08 03`，一次 `08 02`；libssc 没有对应处理分支），
   不返回 `Configuration updated`，也不产生任何 measurement；`ssc_cli`/libssc `open_sync` 一直等到超时（rc=124）。
   `08 03` 的确切错误语义未解码（未证实是“unsupported”还是其它错误码），但**可证实当前固件+libssc 下 accel on-change 无法建立可用流**。
4. 对照：自然属性为 `on-change` 的 ALS（light）在无事件时 `ssccli` 同样等到超时（`light-onchange-natural.log` 0 测量），
   说明 on-change 本身在别处可用；accel 的失败不是 libssc 对所有 on-change 的通用路径问题。

## 3. 与上游评论草稿的一致性

已发 issue #378 评论只说「iio 3.9 客户端无法请求更低 rate 或 on-change」，未断言固件行为；本轮设备证据进一步表明：
- 本机 accel 固件 attributes 固定 25 Hz continuous；
- 低 rate 请求（5/1 Hz）即使客户端独占仍输出 25 Hz；
- on-change 请求不产生可用流（Message 130 / 0 测量 / open_sync 挂起）。
若需追加到 #378，可单独再走 `upstream-gate`（本轮未追加、未外发）。**后续（2026-12-24 08:10Z）已按用户批准追加 #378 固件实测补充 note `3876521`，见 `sensors-userspace/drafts/iio-sensor-proxy-upstream-20261224/SENT.md`。**

## 4. 设备清理与残余状态（如实记）

- 实验结束前已恢复：`ssc-udp-relay.service` active（5 个 `ssccli --timeout 3600` 子进程恢复）、
  `iio-sensor-proxy.service` active；`/tmp/ssc-rate-exp` 曾清理后又为隔离复测重新上传，当前位于设备 tmpfs `/tmp`。
- **未恢复完成项**：为隔离实验临时 stop/start `iio-sensor-proxy` 后，phosh 0.59.0 没有重新 `ClaimAccelerometer`
  （`AccelerometerTilt` 保持 `undefined`；root 手动 `busctl ClaimAccelerometer` 后立刻变为 `face-up`，证明传感器与 iio 正常，
  是 phosh 侧 proxy/claim 缓存问题，已知同 #437/上游代理重启 reclaim 问题）。正在尝试触发 phosh reclaim 时，
  另一 lane（`hexagonrpc-pr31-refactor-20261224/device-test.sh --apply env-enter`）取得 device-lock 并执行重启；
  按 device 锁纪律未抢占。该 lane 的重启会清空 `/tmp`（tmpfs）并使 phosh 全新启动；其 `env-enter` 阶段会按该 lane 设计
  临时禁用 sensorspd，后续由该 lane 恢复生产基线。本报告的实验结论来自重启前采集的日志。
- 未写设备持久文件、未安装包、未改 `/usr`/配置/服务 unit；只做了临时 `/tmp` 文件与 `systemctl stop/start`、传感器 enable/disable 实验。

## 5. 重启后收尾核验（2026-12-24 11:18–11:19 CST，只读）

- 设备已由另一 lane 重启（`uptime` up 3 min，kernel 不变 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`），device-lock 检查时 free，未持锁写入。
- 本线临时件已清空：`/tmp/ssc-rate-exp` 不存在；设备 `/tmp` 无 `ssc-rate`/`hrpcd`/`fw-exp` 残留（tmpfs 重启清空）。
- 基础设施：`ssc-udp-relay.service` active，5 个 `ssccli --sensor ... --timeout 3600` 子进程在位；`phoc`/`phosh` 会话进程正常。
- 现态属另一 lane 的测试基线，非本线残留：`elden-sensorspd.service` disabled/inactive、`hexagonrpcd.service` 与 `hexagonrpcd-adsp-sensorspd.service` masked，故 `iio-sensor-proxy.service` inactive（journal 显示 11:17:53 随该 lane `restore` 阶段停止，`restore_target=test-baseline`，`RESTORE_OK`）。按锁纪律未改回，待该 lane 执行 `env-restore` 恢复生产基线。
- 宿主 `/home/xuqianhui/elden-cache -> /home/xuqianhui/y700-elden/kernel/cache` 软链保留；`/tmp/fw-exp` 宿主构建目录保留（均在 `kernel/cache`/tmp，不纳管）。
- 本地报告/草稿均保持未提交（`git status` 未变），未新增任何上游评论。
