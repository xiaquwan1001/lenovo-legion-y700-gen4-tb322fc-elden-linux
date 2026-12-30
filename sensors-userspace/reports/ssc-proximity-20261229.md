# 距离传感器独立诊断：离线时间线判别器与隔离客户端硬超时取证方案（2026-12-29）

**9/9 个测试样本通过，0 次设备访问。** 本轮只做 host-only 离线工具与样本：新增可离线复测的 libssc 日志/协议时间线判别器、9 个样本（8 个合成 + 1 个原厂事件日志实证摘录），以及下一次隔离客户端取证脚本（已准备、**未执行**）。**未向生产代理发送 `ClaimProximity`，未调用 device-ctl、未用设备锁、未改 `/usr` 或服务、未外发、未部署。** proximity 的 enable 控制应答、130 错误与首样本仍**未上机**、**未证实**。

## 1. 产物

- 判别器：[`ssc-proximity-20261229/ssc_proximity_timeline.py`](../scripts/ssc-proximity-20261229/ssc_proximity_timeline.py)
- 回归测试：[`run_tests.py`](../scripts/ssc-proximity-20261229/run_tests.py)（9 fixtures + 2 CLI JSON smoke + guest 脚本静态检查）
- 测试样本：[`samples/`](../scripts/ssc-proximity-20261229/samples/)（`*.log` 与可选 `*.wire.jsonl`）
- 取证脚本（**准备，未运行**）：[`guest-hardtimeout-probe.sh`](../scripts/ssc-proximity-20261229/guest-hardtimeout-probe.sh)
- 证据归档：`reports/artifacts/ssc-proximity-20261229/{tests.txt,timeline-cli.txt,guest-plan-check.txt,provenance.sha256}`

## 2. 证据分级：模拟 vs 实证

| 类别 | 内容 | 性质 |
|---|---|---|
| 实证（既有，仅引用，本轮未重跑） | 12-21 B34：独占 `ssccli --sensor proximity --timeout 5` 外部 `timeout` 返回 **rc=124、无输出**；iio 上 `ClaimProximity` 触发 100% 单核自旋，栈 `ppoll ← g_main_context_iteration ← libssc ← ssc_sensor_proximity_open_sync` | 实证，但**无 wire/控制应答级日志**，不能区分 discovery 失败、enable 无应答、130 或 on-change 无变化 |
| 实证（既有，原厂事件日志，sensor=accel） | `phosh/reports/artifacts/libssc-firmware-rate-20261224/onchange-payload.log:60-64`：514 on-change 发送后 1 ms 内 `Message 130 payload (2 bytes): 0803`（`INVALID_TYPE`），无 768/1025 | 实证；**不是 proximity**，只证明该固件用 130 报告框架级错误，且 libssc 无 130 分支 |
| 实证（既有） | 12-28 disable 复测：21/21 次 QMI SUCCESS、0 次 130；额外发 514 后收到 130（0803/0802）但不在 disable 事务上 | 实证；说明 130 归因需看 UID/事务/时序 |
| 本地 libssc 源码（只读） | `libssc-client.c:70-97` 对所有 msg_id 发 report 信号（含 130，无专门分支）；`libssc-sensor.c:173-183` enable 发送成功只表示 QMI control `send_finish` 成功；`:208-236` continuous→513、on-change→514；`:459-500` open 由 768 **或** 769/1025 完成；`libssc-sensor-proximity.c:139-152` 仅在 near 变化或首次 `reported_once` 才发 measurement；`:273+` `open_sync` 阻塞；`libssc-cli.c:212-216` `--timeout` 定时器在 `open_sync` 返回后才开始 | 源码阅读；本地只读树为 `/tmp/b34-fix/libssc044` 工作副本（可能带 PATH B 注释，版本核实以 v0.4.4 tag 为准） |
| 本轮新增（模拟） | 8 个 proximity 合成样本（日志 + wire JSONL），逐条标注 `simulated=true`；1 个实证摘录标注 `simulated=false` | **模拟**，不是设备证据 |

## 3. 阶段划分与判据（判别器输出）

判别器按事件顺序识别以下阶段，并输出 `verdict / terminal_stage / evidence_class / rejected / accepted / explicit_rejection_evidence / positive_evidence / missing_evidence`：

| 阶段 | 日志/协议判据 | 缺失时的处理 |
|---|---|---|
| `session` | `libssc … starting`、QRTR node discovered、QMI device ready | 不推断 |
| `discovery` | service check / registry poll / `Message 768` for **registry** UID / `Discovering sensor UID for data type` / `Discovered '<type>' sensor (high low)` / attrs `Message 128` + `Attributes populated` | 未发现 UID 且 hard timeout → `discovery_incomplete_timeout`（不算拒绝） |
| `enable_control` | `Enabling sensor (uid) in '<mode>' mode` → `Sensor enable request sent successfully`（= QMI 控制应答成功，**不代表 SSC 接受**）；wire `control_output` 的 `qmi_result` 与可选 `ssc_response`(0x11) | 无 wire 0x11 时只给 `enable_send_finish_ok_log_only`，并列入 missing |
| `firmware_error_130` | 目标 UID、enable 之后的 `Message 130 for sensor <uid>`；payload 按 `sns_std_error_event.error` 解码（`0802`=NOT_SUPPORTED、`0803`=INVALID_TYPE 等） | **仅**目标 UID 且 enable 之后才计入拒绝；其它 UID 或缺失不计 |
| `config_ack` | 目标 UID 的 `Message 768`（on-change 传感器 open 可在 768 完成；**registry UID 的 768 不算**） | 缺失 → incomplete/missing，不拒绝 |
| `first_sample` | 目标 UID 的 `Message 769`（proximity 测量）或 `Message 1025`，以及 ssccli `Proximity sensor measurement: NEAR/FAR` | 缺失不等于拒绝（on-change 需物理近/远变化） |
| `no_change_or_timeout` | 已发 enable 但在窗口内无 768/130/样本，且日志带 `HARD_TIMEOUT rc=124` / `WINDOW_COMPLETE` 结束标记 | `evidence_class=observed_no_change_in_window`，`rejected=false` |
| `missing_evidence` | 日志在 `Enabling sensor` 处截断、无控制应答、无结束标记 | `inconclusive_missing_evidence`，**明确不判为拒绝** |

**显式拒绝只来自**：QMI `qmi_result != 0`、控制应答 `0x11 != 0`、匹配目标 UID 且 enable 之后的 130 错误事件。`rejected=true` 时必带 `explicit_rejection_evidence`。其余一律 `rejected=false` 并在 `missing_evidence` 列出缺什么；若显式负证据与 768/样本同时出现则标 `conflicting_130_and_positive`。

## 4. 样本矩阵（`run_tests.py` 实测 9/9 PASS）

| # | 样本 | 证据性质 | 判别结果 |
|---|---|---|---|
| 01 | `01_accel_onchange_130_empirical_excerpt.log`（原日志 42–64 行摘录，sensor=accel） | 实证摘录 | `firmware_rejected_130_invalid_type`，stage `firmware_error_130`，rejected=true，payload `0803`→code 3 |
| 02 | 控制应答成功(0x11=0) + `HARD_TIMEOUT rc=124`，无 768/样本/130 | 模拟 | `enable_control_ok_no_change_or_timeout`，rejected=false，`observed_no_change_in_window` |
| 03 | 控制应答成功 + 目标 768 配置确认，无样本，`WINDOW_COMPLETE rc=0` | 模拟 | `config_ack_768_no_sample`，accepted=true，rejected=false |
| 04 | 768 + 769 首样本 NEAR | 模拟 | `first_sample_observed`，stage `first_sample`，accepted=true |
| 05 | enable 后 130，payload `0802` | 模拟 | `firmware_rejected_130_not_supported`，rejected=true，code 2 |
| 06 | 日志在 `Enabling sensor` 后截断，无应答/结束标记 | 模拟 | `incomplete_log_after_enable`，rejected=**false**，missing 6 项 |
| 07 | QMI result 成功但 SSC Response `0x11=1` | 模拟 | `enable_ssc_status_nonzero`，rejected=true，stage `enable_control` |
| 08 | discovery 未返回 UID，仅 registry UID 的 768，`HARD_TIMEOUT rc=124` | 模拟 | `discovery_incomplete_timeout`，rejected=false，其它 UID 768 被忽略 |
| 09 | attrs `available: no`，`Cannot open sensor, unavailable` | 模拟 | `open_precheck_unavailable`，`observed_precondition_failure`，rejected=false |

另：对真实原厂日志 `onchange-payload.log` 直接运行判别器（`--sensor-type accel`）返回与样本 01 相同结论（`timeline-cli.txt`）。

## 5. 下一次隔离客户端带硬超时取证方法（不向生产代理发 ClaimProximity）

1. **主机模拟层（先跑，QEMU + QRTR mock，非真机）**：复用 `sensors-userspace/scripts/libssc-pr143-close/mock-close.py` 的 QRTR mock 模式，只让独立临时 `ssccli` 访问 mock，依次注入：① discovery 无 UID 后静默；② 514 控制应答 QMI 成功且 0x11 缺失/0/非零；③ enable 后 130（`0802`/`0803`）；④ 仅 768；⑤ 768+769/1025；⑥ 纯静默。每个场景外部 `timeout -k 2` 包裹，输出可直接被判别器解析；wire JSONL 与日志一并归档。**模拟不能替代真机。**
2. **设备隔离层（下一次独占设备窗口；本单未执行）**：上传临时 `libssc.so.2`+`ssccli` 到 tmpfs（先记 SHA-256 与 `ldd` 指认），运行已准备的 `guest-hardtimeout-probe.sh`：
   - 外部硬超时 `timeout -k 2 ${HARD_TIMEOUT:-10}`；**不依赖 `ssccli --timeout`**（该定时器在阻塞的 `open_sync` 返回后才启动）。
   - 记录外部 `rc` 与 `elapsed_ms`（rc=124 即硬超时），完整 `G_MESSAGES_DEBUG=all` 日志落盘。
   - 前后快照 `boot_id`、`iio-sensor-proxy` 进程计数（`ps -eo comm | grep -cx`），证明未触碰生产代理；脚本不执行任何 D-Bus 调用、不出现 `ClaimProximity`/`busctl`/`device-ctl`/`systemctl stop|restart`/`ssc-udp-relay`（静态检查 0 命中，见 `guest-plan-check.txt`）。
   - 事后清理 tmpfs 并读回；设备锁与 `device-ctl` 仅在后续持锁窗口使用（**本轮未用**）。
   - **结论口径**：只有日志/协议出现显式负证据才写“固件拒绝”；`rc=124` 无输出只能写“窗口内未观察到 enable 完成/首样本”，且无 wire 时无法区分 130、控制应答缺失或 on-change 无变化。

## 6. 未解 / 未证实 / 未上机 / 未部署

- **未上机**：本轮全部结果为宿主离线回放/合成样本，未连接 TB322FC，未验证 proximity 的 discovery、enable 控制应答或任何 130。
- **未证实**：proximity 的 attributes（stream-type/sample-rate/available）真机值；其 enable 是否返回 0x11 非零或 130（`0802` 仍无原始日志）；真机 768/769 首样本；12-21 的 proximity rc=124 自旋对应哪一阶段。
- **未证实/协议限制**：130 属于独立 Report，无请求标识，协议上不能唯一归因某次请求，只能按目标 UID + 时序标注；本轮判别器遵循此口径。
- **未部署/未外发**：未改 libssc/iio 代码、未装包、未改服务或 `/usr`、未发上游、未 `git add/commit`。
- 本地 libssc 源码核对基于 `/tmp/b34-fix/libssc044` 工作副本；若与 pristine v0.4.4 有差异，以上游 tag 为准。

## 7. 复跑（从仓根，host-only）

~~~bash
sc=sensors-userspace/scripts/ssc-proximity-20261229
python3 -B "$sc/run_tests.py"
python3 -B "$sc/ssc_proximity_timeline.py" --sensor-type accel \
  phosh/reports/artifacts/libssc-firmware-rate-20261224/onchange-payload.log
python3 -B "$sc/ssc_proximity_timeline.py" "$sc/samples/05_proximity_sim_130_not_supported.log" \
  --wire "$sc/samples/05_proximity_sim_130_not_supported.wire.jsonl" --json
~~~

实测：`run_tests.py` 输出 `SUMMARY: PASS 9 fixtures + CLI smoke + static checks`、`EXIT=0`；`guest-plan-check.txt` 显示 `sh -n: PASS`、禁用 token 命中 0；`provenance.sha256` 含原日志与全部样本/脚本哈希（原日志 `0c7b43a2…8179`）。
