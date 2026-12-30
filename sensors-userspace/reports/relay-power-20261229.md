# 主线 4：五路常驻 ssc-udp-relay 功耗归因（只读采集 + 离线 ABBA 工具，2026-12-29）

**自测 30/30 通过；本轮未上机、未停服务、未部署，全部对比数字来自合成 fixture（A−B 电流 −15 µA、功率 −60 µW 仅为工具校验值），不能作为节电结论。** 已确认代码现状：relay 常驻即启动 5 个 `ssccli` 进程/5 路 SSC 订阅，即使 UDP 52012 无消费者也不停止或退避；工具默认不改变任何服务或设备状态。

## 1. 现状与归因口径（源码/打包证据）

- 打包源：`distro/packaging/elden-userland/files/usr/local/bin/ssc-udp-relay.py`；systemd unit `out/units/systemd/ssc-udp-relay.service`（`Type=simple`，`ExecStart=/usr/bin/python3 /usr/local/bin/ssc-udp-relay.py`，无 `--sensors`/`--timeout`，`Restart=always`、`RestartSec=5`，`Requires=dbus.service`，`WantedBy=multi-user.target`）；OpenRC 渲染件同参数（`supervise-daemon`、5 s 重启、`respawn_max=10`）。源真值见 `services.tsv` 第 40 行与 `deps.tsv` `sensor-source`。
- 默认参数：`DEFAULT_SENSORS = accelerometer,gyroscope,magnetometer,light,proximity`，`--timeout 3600`，目标 `udp://127.0.0.1:52012`。5 个线程各自 `subprocess.Popen(["ssccli --sensor <s> --timeout 3600"])`，流结束/超时 1 s 后重启。**代码不检测 UDP 52012 是否有监听者，也没有空闲退避或按需打开逻辑**；UDP 发送失败只记日志继续。
- 端口注记：`deps.tsv` 文字写 `UDP:4446`，脚本与 `waydroid/patches/waydroid-sensord-udp` 默认 `52012`；实际以 `/etc/conf.d/ssc-udp-relay`（若存在）为准，本轮未上机核对 → **未证实**。
- 五个概念必须分开：
  - **进程**：1 个 relay python + 5 个 ssccli 子进程（`--sensor` 各一）。
  - **订阅**：每个 ssccli 通过 libssc 建独立客户端并 enable/订阅该传感器；进程数近似订阅数，但超时重启会造成短暂重订阅，采集器检测 `ssccli_pid_churn`。
  - **样本**：是否出样本取决于固件 stream-type/rate。既有报告：`icm4x6xa` accel 为 continuous、最低 25 Hz，ALS/proximity 为 on-change（`libssc-attr-rate-list-20261227.md`、`libssc-firmware-sample-rate-research-20261224.md`）⇒ 订阅在跑不等于样本恒速；on-change 传感器可能长时零样本。
  - **功耗**：受屏态、充放电、温度、其他传感器客户端（`iio-sensor-proxy` 经 dbus 使用 libssc、`waydroid-sensord` UDP HAL、hexagonrpcd）共同影响，单看 relay 进程无法归因。
  - **唤醒**：CPU 时间、voluntary context switches、UDP 报文计数与 `/sys/power/wakeup_count`、`wakeup_sources` 是不同证据层；不等于瓦特，不把 CPU 占比写成节电。
- 既有相关取证：`libssc2-ppoll-ab-20261228.md`（等待方式降低 ppoll 次数，强调非在役服务功耗）、`libssc-sync-wait-single-variable-20261228.md`（单变量忙等对比）、`libssc-close-retry-device-20261229.md` / `libssc-disable-device-20261228.md`（未重启服务、5 个常驻 ssccli、屏态读回口径）。本报告沿用其“只读/独占窗口后置/不声称固件物理停采”的边界。

## 2. 可复用工具（`sensors-userspace/scripts/relay-power-20261229/`）

| 文件 | 作用 | 默认安全属性 |
|---|---|---|
| `collect-readonly.py` | 只读快照采集，输出 JSONL（meta/tick/end） | 只读 `/proc`、`/sys` 与自身输出；`--arm`/`--block` 仅为标签；无 device-ctl、无锁、无网络、无 sudo、不写 sysfs/不改服务 |
| `analyze-abba.py` | 离线 A-B-B-A 校验与对比 | 只读输入 JSONL，输出 JSON/文本；不接触设备；输出 `saving_claim_allowed: false` |
| `selftest.py` | fixture 自测（合成根 + 合成 ABBA 会话） | 仅临时目录；无设备/服务动作 |

采集字段：`screen`（DRM DSI `dpms`、backlight `bl_power`、`fb0/blank`）、`power_supply/*` 全量原始字段（`type/status/online/current_now/voltage_now/capacity/charge_counter/input_current_limit/current_max`）、`thermal_zone*/temp`、进程表（relay、每个 ssccli 的 pid/ppid/sensor/timeout/utime/stime/voluntary_ctxt_switches，以及 iio-sensor-proxy / waydroid-sensord / hexagonrpcd 计数）、`/proc/net/udp` 中 52012 的 inode 与 `/proc/*/fd` 反查绑定 PID、`/proc/net/snmp` UDP In/OutDatagrams、`/sys/power/wakeup_count`、wakeup_sources（活跃项）。缺失文件写入 tick `errors`，不插补。

离线分析校验项（失败码）：`sequence`、`block_too_short`、`tick_gap`、`battery_supply_missing`、`usb_state_missing`、`charge_counter_missing`、`current_missing_high`、`charging_state_changed`、`charging_detected`、`usb_online`、`screen_missing`、`screen_state`、`thermal_missing`、`thermal_delta`、`arm_process_mismatch`、`ssccli_pid_churn`、`sampling_invalid`、`consumer_changed`、`other_client_changed`；警告 `consumers_absent`。退出码：0=valid，2=reject，3=输入错误。

单位与缺样：
- `charge_derived_current_uA = Δ(charge_counter) × scale × 3600 / Δt`（`--charge-unit uAh|mAh|uC`，默认按 qcom `charge_counter` µAh 解释，**待首轮真机只读快照核验**）。
- `charge_derived_power_uW = mean(voltage_now µV) × charge_derived_current_uA / 1e6`。
- `sample_current_uA = mean(current_now 有效样本)`；`sample_power_uW = mean(voltage_now × current_now / 1e6)`；保留原始符号，首轮快照确认放/充电符号后再解释对比方向。
- 缺样显式计数：`current_missing/current_valid`、`voltage_valid`、`power_sample_count`、`charge_span_s`；`current_now` 缺失比例 >0.5 或 `charge_counter` 端点缺失即拒绝对比。
- 对比：`contrast = mean(A) − mean(B)`，并给 `pairwise_differences = [A1−B1, A2−B2]`、`drift_indicator = (A2−A1)−(B2−B1)` 与符号一致性；另列 ssccli/relay CPU ms/s、ctx/s、UDP out/in、wakeup 增量（与功耗分开呈现）。

自测结果（`selftest.py --emit-fixtures reports/artifacts/relay-power-20261229`）：**30/30 PASS，0 failure**。
- collector：fixture root 57 个文件采集前后哈希一致（只读），字段/进程/UDP inode→PID/wakeup 解析正确，无 errors。
- fixture 块时长 3600 s、10 tick（tick 间隔 400 s），离线复跑需 `--max-gap-s 500`；真机默认 `--max-gap-s 10`（interval 1 s）。
- 正向 ABBA：`verdict=valid`，charge 推导电流 A 块 −170/−160 µA、B 块 −150/−150 µA → A−B = **−15 µA**（drift +10 µA，pairwise −20/−10 同号）；功率 A−B = **−60 µW**；A 块 ssccli CPU 4.375 ms/s、ctx 2.5 /s、消费者 `waydroid-sensord`。
- 负向 10 类 + 坏输入：缺 current（`current_missing_high`）、缺 charge（`charge_counter_missing`）、亮屏（`screen_state`）、充放电变化（`charging_state_changed`/`charging_detected`/`usb_online`）、其他客户端变化（`other_client_changed`）、温差（`thermal_delta`）、臂进程不符（`arm_process_mismatch`/`ssccli_pid_churn`）、顺序错（`sequence`）、采样无效（`sampling_invalid`）、消费者变化（`consumer_changed`）均 rc=2；坏 JSON rc=3。

## 3. 配对 ABBA 对照设计（供后续设备窗口，本轮未执行）

1. **前置只读确认（同窗口）**：`device-ctl who` 现态可用；采集一次确认屏态路径、电池/USB 节点、current_now 符号、UDP 52012 实际绑定者（`ss -lunp` 或采集器 `/proc` 反查）、`wakeup_sources` 可读性；确认 `ssc-udp-relay` active 且 5 个 `ssccli`。写清楚当前是否有消费者（UDP 52012 绑定进程 / waydroid 容器内 sensord）。
2. **臂定义**：
   - A = 常驻：relay active，期望 `relay=1, ssccli=5`。
   - B = 无消费者时停止：只有在只读确认 UDP 52012 无绑定消费者且无其他客户端时才停止 relay（期望 `relay=0, ssccli=0`）。
   - 顺序 A1 → B1 → B2 → A2；块间 settle（建议 ≥60 s，且不跨 3600 s 超时边界，建议每块 300–600 s、可多轮 ABBA）；`collect-readonly.py --interval 1 --duration <块时长> --arm A --block A1` 每块独立输出，再拼接为一个 JSONL session（块标签区分连续同臂 B1/B2）。
3. **同态条件（analyze 会拒绝违反项）**：
   - 屏态：`dpms=Off`、`bl_power=4`、`fb_blank=4` 全块一致。
   - 充放电：电池 `status` 恒定且非 Charging/Full；USB `online=0` 且 `input_current_limit` 恒定（若不得不断开检查条件，显式 `--allow-charging` 并标注降级）。
   - 热状态：每块各 thermal zone 均值极差 ≤3 °C（`--max-thermal-delta-millic 3000`）。
   - 其他客户端：`iio-sensor-proxy`、`waydroid-sensord`、其他 sensor_clients 多重集全块恒定；无临时 ssccli/探针。
   - 消费者：UDP 52012 绑定 comm 集合全块恒定；若全为 0 → `consumers_absent` 警告，此时 A 只是“无人消费的常驻开销”。
   - 系统：`boot_id` 不变；session 记录实际服务变更仅由外部操作者执行，工具自身不改状态。
4. **采样有效性**：A 块 ssccli PID 集合恒定=5、CPU ticks 增量 ≥1、voluntary_ctxt_switches 增量 ≥1、UDP OutDatagrams 增量 ≥1；B 块 relay/ssccli=0；`charge_counter` 端点有效、`current_now` 缺失 ≤50%。
5. **判读**：以 `charge_derived_current_uA` / `charge_derived_power_uW` 为主对比，`sample_*` 为交叉核对；pairwise 同号 + drift 小才算一致；同时报告 ssccli CPU/ctx、UDP 速率与 wakeup 增量（证据分层，不把 CPU 当功耗）。无论结果如何，本工具只给“对比值”，不写“节电成功”。
6. **回滚**：工具本身无状态可回滚；后续窗口若人工停过 relay，回滚为恢复 `ssc-udp-relay` 服务并读回 active、relay PID、5 个 ssccli、日志、屏态 Off、boot_id 未变；本轮未执行，不提供自动停/启命令。

## 4. 按需化可行入口（不声称节电，均未实施）

- **消费者感知退避**：relay 以只读方式检查 UDP 52012 是否有监听者/近 N 秒是否有流量（`/proc/net/udp` inode 或 `SO_REUSEADDR` 冲突检查），无消费者时暂停 ssccli 流；注意多实例 `SO_REUSEADDR` 分流坑（`waydroid/reports/c4-route-c-20261011.md`）。
- **按需打开单个传感器**：由消费者（`waydroid-sensord`/HAL 请求）触发只打开被请求的传感器，而不是启动即 5 路全开；可复用 relay 现有线程监督/重启结构，但需处理 libssc close/重开语义（见 `libssc-close-retry-device-20261229.md`：重复 close 清 report_id 未部署，真实固件 disable 全 0；失败后不能假定停流）。
- **配置化**：把 `--sensors`、`--timeout`、目标端口放进 `/etc/conf.d/ssc-udp-relay`（unit 已读该文件），并解决 `4446`/`52012` 文档差异。
- **消费者去重**：确认 `iio-sensor-proxy` 与 `waydroid-sensord-udp` 是否同时各自打开 SSC 订阅；避免两套消费者重复采样。
- **systemd socket/激活**：由消费方激活 relay（需评估首次样本延迟和 HAL 时序），或与 waydroid 容器状态绑定。
- 以上仅列入口与约束；是否节电须按 §3 ABBA 在设备窗口实测，本轮**未上机、未部署、未证实**。

## 5. 未解 / 未证实 / 未上机 / 未部署

- **未上机**：未连接设备、未使用 device-ctl/设备锁、无真机快照；所有数字为合成 fixture。
- **未证实**：真机 `current_now`/`voltage_now`/`charge_counter` 单位与符号、屏态 sysfs 实际路径、UDP 52012 监听者是否在容器 netns 导致 `/proc` 反查看不到、`wakeup_sources`（debugfs）读取权限、实际设备当前是否存在消费者。
- **未部署**：未改 relay 脚本/unit/conf.d，未停或重启任何服务，未安装包。
- **未解**：`deps.tsv` 端口 4446 与脚本 52012 的差异；wakeup 源与 relay 的因果归因；ABBA 实测的漂移/最小可分辨差异。

## 6. 复跑与本轮验证

```bash
# 本机 host-only 自测（临时目录，不接触设备/服务）；--emit-fixtures 可重写本目录 artifacts
python3 sensors-userspace/scripts/relay-power-20261229/selftest.py \
  --emit-fixtures reports/artifacts/relay-power-20261229

# 单独离线分析合成 ABBA fixture（rc=0 valid）
python3 sensors-userspace/scripts/relay-power-20261229/analyze-abba.py \
  reports/artifacts/relay-power-20261229/fixture-abba-good.jsonl \
  --max-gap-s 500 --out /tmp/relay-abba-report.json
```

本轮实际命令与结果：`python3 sensors-userspace/scripts/relay-power-20261229/selftest.py --emit-fixtures reports/artifacts/relay-power-20261229` → **PASS 30，SUMMARY: 0 failure(s)**；`sha256sum` 与目录清单见 `reports/artifacts/relay-power-20261229/selftest-output.txt` 及本报告落盘记录。产物：
- 工具：`sensors-userspace/scripts/relay-power-20261229/{collect-readonly.py,analyze-abba.py,selftest.py}`
- 报告：`sensors-userspace/reports/relay-power-20261229.md`
- 证据：`reports/artifacts/relay-power-20261229/`（`selftest-output.txt`、`fixture-collector-snapshot.jsonl`、`fixture-abba-good.jsonl`、`fixture-abba-good-report.json`、3 个负向 fixture）
