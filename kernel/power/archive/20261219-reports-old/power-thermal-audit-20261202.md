# 电源管理 / SoC 功耗 / 温控 体检（2026-12-02，只读）

> 设备 U1（TB322FC / elden）· 在机内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f` · Debian trixie · phosh/phoc
> 采样窗口 2026-12-02 11:11:43–11:14:38 CST（epoch 1796181103–1796181278）· 报告生成 11:22 CST
> 纪律：**全程只读**，不写任何 sysfs、不停服务、不 dpms、不重启、不 commit。所有命令经 `scripts/device-ctl ssh`（device-lock 串行）+ `timeout -k`。
> 原始数据：`out/power-audit-20261202/window-screen-on-3x60s.csv`、`out/power-audit-20261202/time_in_state-60s.csv`

## 0. 一句话结论

空载（背光最大、插着 USB、无 GUI 交互）**cpuss-0-0 = 42.8–44.8 °C**、6 核性能簇（policy0）93 % 时间停 556.8 MHz、CPU0 95.5 % 时间进 `cpu-sleep-0`、簇级 CL5 在 prime 簇 86.6 % 时间生效、**0 次 trip/限频**；
热链结构完整但有两处「该绑没绑」的观察项（PMIC 7 个 zone 的 95 °C passive trip 无任何 cooling-device、DDR zone 无降频手段），
**EAS 实际未生效**（`cpu_capacity` 全 1024 ⇒ 无不对称算力，`sched_energy_aware` 读出为空正是内核 `*lenp=0` 的「不可用」分支）。
最大单一功耗项是**背光**（实测亮/灭差 **3.76 W**，且当前亮度被拉到 **4095 = 最大**）；最大不确定项是**插着充电线时无法测绝对功耗**（电池侧电流是净充电电流，方向=进电池）。

## 1. 方法与采样上下文（含污染判定）

| 项 | 值 |
|---|---|
| 通道 | `scripts/device-ctl ssh`（每次取 device-lock；未见锁忙，全部一次取到） |
| 内核 | `uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（采样前 PRE、采样后 POST、收尾 END 三次一致） |
| 触屏 lane 污染判定 | 驱动 `novatek-nvt36xxx-spi` 是**内建**（`/lib/modules/<UTS>/modules.builtin` 有条目 ⇒ `lsmod` 永远为空，不能拿 lsmod 判状态）。改用三个判据：① `readlink /sys/bus/spi/devices/spi0.0/driver`（全程 bound，未出现 unbind 空档）；② `dmesg` 里最近一次 novatek 探测 = `[92773.1] firmware version 1a.01`（≈ 11:07:53，**早于采样窗口 4 分钟**）；③ `ps -eo comm \| grep -cx evtest` = **0**。⇒ **本次采样窗口内无触屏热插拔活动，判定未被污染**（窗口之前的 11:06–11:08 有 rebind + 固件下载，不在窗口内）。 |
| 负载 | `loadavg` 0.12 → 0.02（窗口内单调下降） |
| 显示 | `card0-DSI-1` 1904×3040；背光 `aw99706-backlight` = **4095/4095（最大）**，`dpms` 在 11:12:38 由 On → **Off**（**空闲自动熄屏，非我改状态**；我全程没有 `dpms`/`key`/`tap`/`wlr-randr` 任何注入） |
| 充电 | `qcom-battmgr-bat`: `status=Full`、`capacity=100`、`charge_control_end_threshold=80`、`current_now` 0.16–1.07 A、`voltage_now` 4.409–4.438 V（窗口内**单调上升** ⇒ 电流方向 = 进电池，见 §3 口径） |
| 收尾态 | 11:22:36 `dpms=Off`、`bl=4095`、`load=0.00`、`nvt` 仍 bound、`evtest=0`、电池 `928000 µA / 100 % / Full`（屏灭是空闲熄屏的自然态，触摸即恢复，我未唤醒它） |

**结论：屏幕「亮」「灭」两组数据是自然得到的**（不需要 `dpms` 改状态），因此 §3 的灭屏组不欠批准。

## 2. 现状表

### 2.1 CPU 电源管理

| 项 | policy0（cpu0-5，6 核性能簇） | policy6（cpu6-7，prime） |
|---|---|---|
| `scaling_driver` | `scmi` | `scmi` |
| `scaling_governor` | `schedutil` | `schedutil` |
| `scaling_available_governors` | `ondemand userspace performance schedutil` | 同左 |
| `scaling_available_frequencies` | 384000 556800 748800 960000 1152000 1363200 1555200 1785600 1996800 2227200 2400000 2745600 2918400 3072000 3321600 3532800（16 档） | 1017600 1209600 1401600 1689600 1958400 2246400 2438400 2649600 2841600 3072000 3283200 3513600 3801600 4089600（14 档） |
| `cpuinfo_min/max_freq` | 384000 / 3532800 | 1017600 / 4089600 |
| `scaling_min/max_freq` | 384000 / 3532800（未限频） | 1017600 / 4089600（未限频） |
| `energy_performance_preference` | **不存在**（SCMI cpufreq 无 EPP 接口；`ls policy0 \| grep -c energy_performance` = 0） | **不存在** |
| `boost` | 0（有 `scaling_boost_frequencies`，未启用） | 0 |
| `cpuinfo_transition_latency` | 30000 ns | 30000 ns |
| `schedutil/rate_limit_us` | **45**（`schedutil/` 目录里只有这一个 tunable；无 up/down_rate_limit、无 iowait_boost） | **45** |

**空闲频率分布（60 s 差分，`stats/time_in_state`；delta 合计正好 6000 jiffies = 60 s × 100 Hz）**

| policy0 频点 | delta jiffies | 占比 | | policy6 频点 | delta | 占比 |
|---|---|---|---|---|---|---|
| 556800 | 5581 | **93.0 %** | | 1017600 | 5972 | **99.5 %** |
| 748800 | 73 | 1.2 % | | 4089600 | 9 | 0.2 % |
| 3532800 | 100 | 1.7 % | | 其余 12 档 | 0–7 | ~0.3 % |
| 2227200 | 31 | 0.5 % | | | | |
| 其余 11 档 | 215 | 3.6 % | | | | |

> ⚠ 采样方法学提醒：**每 5 s 一次的 `scaling_cur_freq` 采样值几乎恒定显示 2227200**（因为读 sysfs 的这几百微秒本身就把 cpu0 顶上去了），而 `time_in_state` 差分说 93 % 时间在 556.8 MHz。**判「有没有异常高频」只用 `time_in_state` 差分，不要用瞬时 `scaling_cur_freq`。**

**cpuidle（每 CPU 两态，`psci_idle` + `menu`；`available_governors` = `menu` 单选项）**

| CPU | state0 | state1 | CPU0 实测 60 s 占比 |
|---|---|---|---|
| cpu0–5 | `WFI` lat=1 res=1 | `cpu-sleep-0` lat=222 res=560 | cpu-sleep-0 **95.5 %**（57.28 s）、WFI 2.5 % |
| cpu6–7 | `WFI` lat=1 res=1 | `cpu-sleep-1` lat=302 res=686 | （未单测，同源） |

`disable=0`（两态都可用）、`usage` 量级正常（cpu0 cpu-sleep 25.58 M 次/25.9 h）。

**簇 / 系统级 idle 不在 `/sys` cpuidle 里——在 genpd，且实测在用**

| 域 | 当前态 | active | idle（占 uptime 25.9 h） | 状态表 |
|---|---|---|---|---|
| `power-domain-cluster0` | `on` | 83.34e6 ms | 10.06e6 ms（**10.8 %**） | S0 lat 4133 µs / res 9144 µs（= DT `cluster-sleep-0`, psci param 0x01000054） |
| `power-domain-cluster1` | **`off-0`** | 12.54e6 ms | 80.85e6 ms（**86.6 %**） | 同上 |
| `power-domain-system` | `on` | 89.16e6 ms | 4.23e6 ms（4.5 %） | S0 lat 7200 µs / res 10150 µs（DT `domain-sleep-0`） |

**EAS**

| 判据 | 读数 | 结论 |
|---|---|---|
| `/proc/sys/kernel/sched_energy_aware` | 存在但**读出 0 字节**（`od -c` 无输出） | 内核 `kernel/sched/topology.c:283-290`：`sched_is_eas_possible()` 为假时读路径 `*lenp = 0` ⇒ **这份"空"就是"EAS 不可用"，不是 my bug** |
| `/sys/devices/system/cpu/cpu*/cpufreq/energy_model` | **不存在** | 仅是 cpufreq sysfs 侧的 EM 链接（EM 本体在 debugfs） |
| `/sys/kernel/debug/energy_model/` | 存在：`cpu0`、`cpu6` 两个 perf domain，各含 `ps:<freq>` 全套 OPP | **EM 已注册**（不是瓶颈） |
| `cpu_capacity` | cpu0 = **1024**、cpu6 = **1024** | **无不对称算力** ⇒ `sched_is_eas_possible()` 第一关即失败（`any_asym_capacity`） |
| DTS | `sm8750.dtsi` 的 cpu0–cpu7 节点**没有 `capacity-dmips-mhz`** | 与上一行互为因果 |

⇒ **EAS 未生效，根因 = DT 缺 `capacity-dmips-mhz`**（EM/CPUIDLE/拓扑其余部分都正常）。另外三关（SMT、freq-invariance、`cpufreq_ready_for_eas`）已 moot，未单独验；`sugov_is_governor(policy)` 一门是满足的（两 policy 都是 schedutil）。

### 2.2 温控链（55 个 zone、4 个 cooling-device、策略 `step_wise` 全场统一）

| 组 | zone 号 | trips | cooling-device 绑定 | 采样本时温度 |
|---|---|---|---|---|
| 每核 `cpu-0-0-0 … cpu-0-5-1` **12 个** | 1–12 | 6：hot 120 / critical 125 + **passive 70 / 82 / 90 / 105**（hyst 3000/3000/3000/5000，`polling-delay-passive=100`） | 绑 **4 个冷却实例**，按 trip 顺序 2/3/4/5 = 70/82/90/105 °C；四个实例同一冷却设备 **`cpufreq-cpu0`**，状态 5/8/10/15（DT `sm8750-lenovo-elden.dts`）；`cdev*_weight=0` | 45.1–52.6 °C |
| 每核 `cpu-1-0-0 … cpu-1-1-1` **4 个** | 16–19 | 同上 6 trips | 同上结构，冷却设备 = **`cpufreq-cpu6`**，状态 **7/11/13/15**（→ 2842/1958/1402/1018 MHz） | 45.1 °C |
| GPU `gpuss0 … gpuss7` **8 个** | 23–30 | 同上 6 trips | 同上结构，冷却设备 = **`devfreq-3d00000.gpu`**，状态 5/8/10/13（→ 734/525/389/160 MHz） | 43.6–45.1 °C |
| 簇聚合 `cpuss-0-0/-0-1/-1-0/-1-1` **4 个** | 13, 14, 20, 21 | 2：hot 120 / critical 125 | **不绑任何 cdev** | cpuss-0-0 **48.8**、cpuss-0-1 48.0、cpuss-1-* 45.9 |
| `aoss0-3` **4** | 0, 15, 22, 38 | hot 120 / critical 125 | 不绑 | 44.4–45.1 |
| `modem0-3` **4** | 31–34 | hot 120 / critical 125 | 不绑 | 43.6–44.4 |
| `camera0-1` **2** | 35, 36 | hot 120 / critical 125 | 不绑 | 44.0–44.8 |
| `video` **1** | 37 | hot 120 / critical 125 | 不绑 | 45.1 |
| `ddr` **1** | 46 | hot 120（hyst 2000）/ critical 125 | 不绑（mainline 无 DDR devfreq） | 45.1 |
| `nsphvx0-2`、`nsphmx0-3` **7** | 39–45 | hot 120 / critical 125 | 不绑 | 43.2–45.1 |
| PMIC `pm8550 / pm8550ve / pm8550ve-d/-f/-g / pm8550vs-j / pmih0108` **7** | 47–53 | passive 95 / hot 115（pmih0108 多一档 critical 145） | **不绑任何 cdev** | 37.0（全 7 个） |
| `qcom-battmgr-bat` **1** | 54 | **0 个 trip** | 不绑 | 40.5 |

`policy`：**全部 55 个 zone = `step_wise`**；`available_policies` = `power_allocator step_wise`（**power_allocator 可用但未用**）。`mode` 全 `enabled`。

**cooling_device**

| dev | type | max_state | cur_state |
|---|---|---|---|
| cooling_device0 | `cpufreq-cpu0` | 15 | 0 |
| cooling_device1 | `cpufreq-cpu6` | 15 | 0 |
| cooling_device2 | `devfreq-3d00000.gpu` | 13 | 0 |
| cooling_device3 | `ath12k_thermal`（WCN7861） | 100 | 0 |

- **`cur_state` 全 0 ⇒ 一个冷却档都没上过**（此刻）。
- 状态→频率映射核验：`cpufreq-cpu0` `max_state=15`（16 个 OPP，与 `scaling_available_frequencies` 的 16 档一致）⇒ state 5 = 索引 15−5 = 10 = **2400 MHz**；`cpufreq-cpu6` `max_state=15` 但 policy6 的 `scaling_available_frequencies` 只有 **14 档**——差的 2 档正是 `time_in_state` 里计 0 的 4204800/4320000（OPP 表 16 项、policy 顶格被裁到 4089600，见 §4.3-G9）。state 7 ⇒ 索引 15−7 = 8 = **2841.6 MHz**，与 DTS 注释自洽。
- `/sys/class/thermal/cooling_device*/stats/*time` **不可用**：本机 `grep CONFIG_THERMAL_STATISTICS /proc/config.gz` = `# CONFIG_THERMAL_STATISTICS is not set` ⇒ 内核没编计时统计。替代判据 = `cur_state` + `dmesg`（见 §4）。
- 限频梯度来源（不是内核默认，是本地 DT）：`build/nvt7-20261202/.../sm8750-lenovo-elden.dts:28-` 「Graded passive cooling (recalibrated 2026-10-02)」，注释写明 70 °C→2400 MHz / 82→1786 / 90→1363 / 105→min，prime 70→2842 … 105→1018，GPU 70→734 / 82→525 / 90→389 / 105→160。
- `sm8750.dtsi` 本身无 passive trip、无 cooling-map；本板 DTS 加了 24 段 `cooling-maps`。

### 2.3 devfreq / 其它域

| 设备 | governor | cur_freq | min_freq | max_freq | available | 备注 |
|---|---|---|---|---|---|---|
| `3d00000.gpu` | `simple_ondemand`（polling_interval **10 ms**） | 525000000 | **525000000** | 1100000000 | 160M 222M 342M 389M 443M 525M 607M 660M 734M 832M 900M 967M 1050M 1100M | **min_freq 被 `gpu-devfreq-tune.service` 钉在 525 MHz**（T19 首绘卡顿修；脚本注释自认「代价 = 空闲略耗电」）。GPU 平台设备 `runtime_status=suspended` |
| `1d84000.ufs` | `simple_ondemand` | 403000000 | 100000000 | 403000000 | 100M / 403M | `runtime_status=active`，两档跳变正常（`trans_stat` 403M↔100M 有计数） |

- **interconnect 无 sysfs 入口**（`/sys/class/devfreq` 只有上面 2 个）：`CONFIG_INTERCONNECT_QCOM_SM8750=y` 的 icc provider 只被消费者用带宽投票，内核不导出 devfreq/状态——**属正常形态，不是缺口**（但也因此无法从 sysfs 观察 DDR/NoC 带宽档位）。
- 背光：`/sys/class/backlight/aw99706-backlight` `brightness=4095 max=4095 actual=4095 bl_power=0 scale=linear`（**最大亮度**；11:08 首探时是 1024，中间被改到最大——不是本报告所为）。
- 无线：`iw dev wlan0 get power_save` = **on**（已省电），连 5.805 GHz / ustcnet，RX 160 MB。
- 常驻服务面：`power-profiles-daemon.service` **running**、`upower.service` running、`charge-watch.service` running（1 天 1 h）、`elden-resource-sample.service` dead。
- 空闲进程面：`top -bn2`（第二段）= `%Cpu(s) 99.6 id`；`ps` 前几名都是 0.3–0.7 %（`systemd+`、`pipewire`、`charge-+`、`as-clie+`）。无失控热源。

### 2.4 挂起面

| 项 | 读数 |
|---|---|
| `/sys/power/state` | `freeze mem` |
| `/sys/power/mem_sleep` | `[s2idle] deep`（**两种都支持，默认 s2idle**；`mem_sleep_default` 文件不存在） |
| `/sys/power/suspend_stats/` | `success=0`、所有 `failed_*=0`、`last_failed_*=空` ⇒ **整机从未 suspend 过一次**（uptime 25.9 h） |
| `autosleep` / `wakeup_count` | 存在 / 59899（未启用 autosleep） |
| `/sys/kernel/debug/wakeup_sources` | 可用（root）。文件分两段表头，共 **11 条**（7 条有计数的 wakeup source + 4 条未启用的 0 计数项，含一个历史残留 `deleted`）。按 `total_time` 看：`deleted` 20226 ms、`qcom-battmgr-bat` **5384 ms / 1775 events**、`qcom-battmgr-usb` 117 ms、`rtc@6100` 62 ms、`ucsi…ucsi.01` 3 ms；`mmc0`/`mhi0`/`gpio-keys`/`pwrkey` 全 0。**前 10 名实际就是全部条目**，没有高频滥唤醒源。 |

## 3. 功耗窗口测量（原始数据 + 均值/标准差）

### 3.1 口径（先说清楚，避免被误读）

`qcom-battmgr-bat/current_now` 是**电池侧净电流**，本机实测正号 = **流入电池（充电方向）**（依据：窗口内 `voltage_now` 4.4096 → 4.4380 V 单调上升，同时 `status=Full`）。

- 插着 USB 时：**不能**把它当成「SoC 功耗」。它等于「充电器输出 − 系统消耗」，充电器一直挂在恒流/涓流段，所以**屏灭时读数反而从 0.20 A 涨到 1.05 A**（系统少用了，多出来的都进了电池）。
- 于是本报告只交付**差分功率** Δ（可信）与**电池净功率**（只是净额，不是 SoC 单独功耗）。**绝对功耗必须拔掉充电线才能测**（见 §6-P2，需用户物理动作）。

### 3.2 采样协议

```sh
# 36 次 × 5 s = 180 s；单次 ssh 持锁，S_TIMEOUT=260 绕过 device-ctl 默认 10 s 超时
S_TIMEOUT=260 scripts/device-ctl ssh '<loop: date +%s, current_now, voltage_now, policy0/6 cur_freq,
  thermal_zone{13,14,30,46,54}/temp, loadavg, backlight brightness, card0-DSI-1/dpms, batt status>'
# 原始 CSV: out/power-audit-20261202/window-screen-on-3x60s.csv（39 行，含 PRE/POST 标记）
```

### 3.3 两组统计（窗口按 `dpms` 切分，转换段单列）

| 组 | 样本 | 时间 | `current_now` 均值 ± sd | `voltage_now` 均值 | 电池净功率 | cpuss-0-0 | cpuss-0-1 | gpuss7 | ddr | 电池温 | load |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **屏亮**（bl=4095 max） | 11 | 11:11:43–11:12:33 | **199.5 ± 24.7 mA** | 4.4096 V | **880 mW** | **44.8 ± 0.9 °C** | 44.0 ± 0.7 | 42.9 ± 0.2 | 43.4 ± 0.2 | 40.2 | 0.05–0.12 |
| 屏灭（转换段） | 5 | 11:12:38–11:12:58 | 998.2 ± 115.1 mA | 4.4286 V | 4421 mW | 43.7 | 43.0 | 42.2 | 42.4 | 40.3 | 0.05–0.12 |
| **屏灭**（稳态） | 20 | 11:12:43–11:14:38 | **1050.5 ± 19.1 mA** | 4.4351 V | **4659 mW** | **42.8 ± 0.4 °C** | 42.1 ± 0.3 | 41.3 ± 0.3 | 41.5 ± 0.4 | 39.8 | 0.02–0.09 |

**差分（可信量）**

| 量 | 值 |
|---|---|
| Δ电流(亮−灭) | 1050.5 − 199.5 = **851 mA** |
| Δ功率 @4.42 V | **≈ 3.76 W** |
| Δcpuss-0-0 | **2.0 °C**（44.8 vs 42.8） |
| Δgpuss7 / ddr | 1.6 °C / 1.9 °C |

**这 3.76 W 的构成（诚实归因）**：背光 LED（4095/4095 最大）+ DPU 扫描输出 + phoc/GL 合成（`load≈0.05`，无应用活动）+ 面板自身。**无法在本轮把背光项单独剥出来**——需要「熄屏 + 背光分档」矩阵（§6-P1/P3）。

**波动**：屏亮组 sd 24.7 mA（±12 %），主要来自 5 s 采样与充电器涓流段的抖动；屏灭组 sd 19.1 mA（±1.8 %），稳定。电压两端各漂 ~30 mV，与充电阶段推进一致。

## 4. 判据核对

### 4.1 空载温度/电流是否落在历史基线内（`archive/20261219-reports-old/thermal-baseline-20261125.md`：空载 cpuss 39.9–40.3 °C）

**答：略高 2.5–4.5 °C，但不是可比条件下的回归；不足以判「回到基线内」，也不足以判「异常」。**

- 现在：屏灭 **42.8 °C**、屏亮（最大背光）**44.8 °C**；基线 39.9–40.3 °C。
- 不可比的可控变量（都朝「更高」方向）：① 背光 **4095（最大）** vs 基线当时 1024；② 充电电流 0.20–1.05 A vs 基线 0.58 A；③ uptime 25.9 h（基线是刚启动）；④ 内核 7.3.6 vs 7.3.1。
- 判据：**离 70 °C 首个 passive trip 还有 25 °C 余量，离 hot 120 °C 有 75 °C**，属健康。要基线可比必须做 §6-P1（背光分档 + 拔线）复测。

### 4.2 是否有限频 / trip 触发（dmesg 与 cooling stats 双向核）

**答：没有，0 次。**

- `dmesg | grep -icE 'throttl|thermal.*trip|cooling'` = **0**（内核侧无任何限频/trip 记录；dmesg 里唯一含 "thermal" 的行全是 droidloom 容器里 `android.hardware.thermal` 的 VINTF 报错，与内核热链无关）。
- 全部 4 个 `cooling_device*/cur_state` = **0**（无冷却档被限）。
- `scaling_max_freq` 仍等于 `cpuinfo_max_freq`（3532800 / 4089600）⇒ **cpufreq cooling 没有下发过任何上限**（thermal core 限频走 `max_freq` 限制，会同时压低 `scaling_max_freq`）。
- `cooling_device*/stats/*time` **不可用**（`CONFIG_THERMAL_STATISTICS` 未编），该项无法交叉核对——已在 §4.3-G6 记为观察项。
- 旁证：`dmesg` 环形缓冲已被 android 噪声刷掉早期启动段（1 天 25.9 h 里 ~92 k 行），**启动期的 thermal/cpufreq 初始化日志已不可回收**，这也是一个证据局限。

### 4.3 有没有「该绑没绑」的缺口

| # | 缺口 | 严重度 | 说明（实测/源码依据） |
|---|---|---|---|
| G1 | **EAS 未生效** | 中 | `cpu_capacity` 全 1024（`sm8750.dtsi` 无 `capacity-dmips-mhz`）⇒ `sched_is_eas_possible()` 第一关失败 ⇒ `/proc/sys/kernel/sched_energy_aware` 读空。后果 = 调度器按「算力相同」做选核与升频（`schedutil` 仍用 util 信号但无 EM 代价模型），6 核性能簇 93 % @556.8 MHz 说明即便无 EAS 也还行；真正收益在「同等性能下少上大核」。 |
| G2 | **PMIC 7 个 zone 的 95 °C passive trip 无任何 cooling-device** | 低 | zone47–53 有 `passive 95000` 但 DT 里没有 cooling-map ⇒ **该 trip 永不产生动作**（只 `hot 115` 发通知、`critical 145` 关机）。属「看着有保护、实际不动作」。 |
| G3 | **`ddr` zone 无降频/调压手段** | 低 | 「无 DDR devfreq」是 mainline 现状（`/sys/class/devfreq` 只有 GPU/UFS），DDR 只能被 cpufreq cooling 间接压。stock 有 DDR 频率投票，mainline 缺失 ⇒ 高温时少一层保护。 |
| G4 | **`qcom-battmgr-bat` zone 0 trip** | 低 | 电池温度不进热框架，充电限流全靠 battmgr/`charge-watch`；40 °C 属正常。 |
| G5 | **GPU devfreq `min_freq` 钉 525 MHz**（`gpu-devfreq-tune.service`，T19 首绘修） | 低-中 | 空闲时 GPU 平台设备 `runtime_status=suspended`，所以「待机漏电」不成立；但**只要合成器用一次 GPU，地板就是 525 MHz**（而不是 160/222）。是唯一一个「明知耗电、为 UX 换来的」设置。 |
| G6 | **`cooling_device` 计时统计不可用**（`CONFIG_THERMAL_STATISTICS=n`） | 低 | 无法事后核「历史上限过多少次频」，只能靠 `cur_state` + dmesg 现看。 |
| G7 | **`charge_control_end_threshold=80` 与实际不符**：`capacity=100` 且仍在 1.05 A 充电 | 中 | `charge-watch.service`（`/usr/local/sbin/charge-watch.sh`）把阈值写成 80，但电池满到 100 % 还在进 1 A ⇒ 阈值语义未生效（可能是「仅对下一次充电生效」，也可能 battmgr 未实现）。**代价 = 长期满电 + 1 A 涓流 = 电池 40 °C 且全天发热**，与用户「设备发热」的主诉方向一致。 |
| G8 | **`power-profiles-daemon` 在 `power-saver` 但系统无 `platform_profile`** | 低（噪声项） | `powerprofilesctl get` = `power-saver`；`/sys/firmware/acpi/platform_profile` 不存在，`policy*/` 无 EPP ⇒ 该守护进程**实际不控制任何东西**，只制造「已经省电了」的错觉。 |
| G9 | **`policy6` 上限 4089600 < DT 相邻 OPP 4204800/4320000** | 记录项 | `stats/time_in_state` 里存在 4204800/4320000 两行（计数 0），但 `cpuinfo_max_freq=4089600` ⇒ prime 簇顶格被裁。方向上是「更省电」，不是缺口，登记以免以后误判「频率掉了」。 |
| G10 | cpuidle 只有 2 态（WFI + C4） | **非缺口** | 簇/系统级 idle 在 genpd 里注册且**实测在用**（cluster1 86.6 % 时间 `off-0`、system 4.5 % 时间域级 sleep）。不要按「只有 2 态 = 缺 C5」去改 DT。 |

## 5. 零风险动作表（纯 sysfs / 配置 / 停服务；每条带命令、收益、回退、验收）

> **本节全部为提案，本轮一条都没有执行**（写 sysfs / 停服务 / 改脚本都超出本轮只读授权）。
>
> 说明：本机真正「零风险且零可见副作用」的项很少——因为**唯一的大头（背光 3.76 W）是 UX 决策**，而 `cur_state`/trip 都还没触发。下表按「收益/风险比」排序，**风险栏我按真实情况标，不粉饰**；标「需批准」的进 §7。

| # | 动作 | 命令 | 期望收益 | 回退 | 验收判据 |
|---|---|---|---|---|---|
| Z1 | GPU devfreq 地板 525 → **222 MHz**（保留 polling 10 ms） | `echo 222000000 > /sys/class/devfreq/3d00000.gpu/min_freq` | 合成/滚动时 GPU 可落 222/342 档；待机无收益（GPU 已 runtime-suspended）。**估数十 mW 级，未测** | `echo 525000000 > /sys/class/devfreq/3d00000.gpu/min_freq` | ① 同一「首绘/滚动」主观+客观对照不出现 T19 卡顿回归；② 屏亮窗口 `current_now` 均值低于 199.5 mA 才算有收益；③ cpuss-0-0 不升 |
| Z2 | `charge_control_end_threshold` 语义核实（**只读核实**，写入不算零风险） | `cat .../charge_control_end_threshold`；观察一次从 79→80 % 的充电行为 | 若确认生效 ⇒ 以后可停在 80 %，省掉「满电仍在进电池的 1.05 A × 4.43 V ≈ 4.6 W」这部分长期热源（G7） | —（读操作） | 下次充电到 80 % 时 `current_now` 落到 ~0 且 `capacity` 停在 80 ⇒ 语义 OK；否则按 G7 记录 |
| Z3 | 停 `power-profiles-daemon`（**G8 的噪声源**） | `systemctl disable --now power-profiles-daemon.service` | 0 W（它本来不控制任何东西），只去掉误导 | `systemctl enable --now power-profiles-daemon.service` | `powerprofilesctl get` 报服务不可用；其余无变化 |
| Z4 | 把 `gpu-devfreq-tune.service` 的 525 地板改成 222（**持久化**版 Z1） | 改 `/usr/local/sbin/gpu-devfreq-tune.sh` 里的 `525000000`→`222000000` | 同 Z1，且重启后保持 | 改回 525 + `systemctl restart gpu-devfreq-tune` | 同 Z1；另验 `systemctl is-active` = active |
| Z5 | `schedutil.rate_limit_us` 45 → 2000（**低风险实验，非零风险**） | `for p in /sys/devices/system/cpu/cpufreq/policy*/schedutil/rate_limit_us; do echo 2000 > $p; done` | 减少调频决策频率（45 µs 来自 transition-latency/2，是上游默认）；收益量级小、未量化 | `echo 45 > …`（每 policy） | ① `time_in_state` 差分里 3532800 占比不升；② 交互无明显掉帧；③ 空载 `current_now` 上升（省电）才留 |

**不建议做（含理由）**

| 项 | 理由 |
|---|---|
| 把 thermal `policy` 换成 `power_allocator` | `available_policies` 里有，但 IPA 需要每 zone 的 `sustainable-power` + 每 cdev `contribution`（本 DT 未配）⇒ 换过去等于退化成不可用/自身报错，白折腾。 |
| 下调 passive trip（70 °C → 60 °C 之类） | 当前 42.8–44.8 °C，离 70 有 25 °C；下调只会提前损性能，没有任何热收益证据。 |
| 上 `echo mem > /sys/power/state`（deep/s2idle 测试） | 会切断 SSH（等于一次「失联」），且 `suspend_stats success=0` 说明从未验证过；要用必须专门排窗口 + 本地有恢复手段（`device-ctl` 之外）。属 §7 批准项。 |
| 开 `autosleep` | 会随机挂起，直接打断触屏 lane/长跑实验；收益不明。 |
| 给 GPU 用 `userspace` governor 固定频率 | 损性能且无收益证据；`simple_ondemand` 已在跑。 |
| 关 `ath12k_thermal` cdev | `cur_state=0`，未触发；关掉只是少一层保护。 |
| 把 `cpuidle` 从 `menu` 换 `teo` | `CONFIG_CPU_IDLE_GOV_TEO` 未编（`available_governors` 只有 `menu`）⇒ 需要重编内核，不是 sysfs 动作。 |
| 用 `scaling_max_freq` 手工限频「降温」 | 空载 93 % 时间已在 556 MHz，手工限频只会伤突发性能，对稳态温度无影响。 |

## 6. 需父代理 / 需用户批准的动作（我**没有**执行）

| # | 动作 | 为什么需要批准 | 将执行的两条命令 | 期望结论 |
|---|---|---|---|---|
| P1 | **干净灭屏对照**（本轮已自然拿到一组，若要可重复的复测） | 改变显示状态 | `timeout -k 5 10 ssh root@192.168.7.1 'wlr-randr --output DSI-1 --off'`（灭）<br>`timeout -k 5 10 ssh root@192.168.7.1 'wlr-randr --output DSI-1 --on'`（亮） | 可精确切窗口，去掉「等空闲熄屏」的不确定性（`wlr-randr` 已在机 `/usr/bin/wlr-randr`） |
| P2 | **拔掉充电线做绝对功耗测量**（**最值得做的一步**） | 物理动作，且会使设备失去外部供电（电池 100 %，安全） | ① 用户拔线；② `timeout -k 5 10 ssh root@192.168.7.1 'cat /sys/class/power_supply/qcom-battmgr-bat/{current_now,voltage_now}'` ×36/180 s | 拔线后 `current_now` 为负 ⇒ 直接得到「SoC+显示+WiFi」总功耗（mW），才能回答「本机空载到底多少 W」 |
| P3 | **背光分档矩阵**（4095 / 2048 / 1024 / 0） | 用户可见变化 | `brightnessctl set 50%` / `brightnessctl set 4095` 等价于 `echo N > /sys/class/backlight/aw99706-backlight/brightness` | 把 §3 的 3.76 W 拆成「背光 vs 扫描/合成」，给出「亮度每档 ≈ 多少 W」的曲线 |
| P4 | **修 `charge_control_end_threshold` 不生效**（G7） | 写入 chargers 策略 | 我先做只读核实（观察一次 79→80 % 的充电），确认后再提「写阈值 / 改 `charge-watch.sh`」 | 让 100 % 满电涓流 1 A（电池 40 °C）停下来 |
| P5 | **EAS 修复（DT 加 `capacity-dmips-mhz`）** | 改 DT + 重编内核 | 非 sysfs，需在 `sm8750.dtsi` 各 cpu 节点加 `capacity-dmips-mhz`（两簇各设一个相对算力值，口径参照同 SoC 上游若有的取值），然后 `dtbs_check` + QEMU 冒烟 + 上机 | 才有可能把 `sched_energy_aware` 从「不可用」变可读；收益需 A/B 量化后再定 |
| P6 | **deep suspend 摸底**（`mem_sleep` 里的 `deep` 从未用过） | 会断 SSH / 可能唤不醒 | `echo deep > /sys/power/mem_sleep; echo mem > /sys/power/state`，唤醒靠音量键或 RTC alarm | 决定「合盖/长待机」路线是否成立（对 G1 的电源完整性有意义） |

## 7. 附录

### 7.1 本轮全部只读命令（可复现）

```sh
cd /home/xuqianhui/y700-elden
scripts/device-ctl who
scripts/device-ctl ssh 'uname -r; cat /proc/loadavg; ps -eo comm | grep -ci nvt'          # 采样前
for p in /sys/devices/system/cpu/cpufreq/policy*; do ...; done                            # §2.1
cat /sys/devices/system/cpu/cpuidle/current_driver /sys/devices/system/cpu/cpuidle/current_governor* \
    /sys/devices/system/cpu/cpuidle/available_governors
for d in /sys/devices/system/cpu/cpu*/cpuidle; do for s in $d/state*; do ...; done; done
cat /proc/sys/kernel/sched_energy_aware; od -c /proc/sys/kernel/sched_energy_aware
ls /sys/kernel/debug/energy_model; cat /sys/devices/system/cpu/cpu{0,6}/cpu_capacity
for z in /sys/class/thermal/thermal_zone*; do ... type/temp/policy/trip_point_*/cdev* ...; done
for c in /sys/class/thermal/cooling_device*; do ... type/max_state/cur_state/stats ...; done
for d in /sys/class/devfreq/*; do ... governor/cur_freq/min_freq/max_freq/trans_stat ...; done
cat /sys/power/{state,mem_sleep}; for f in /sys/power/suspend_stats/*; do ...; done
head -12 /sys/kernel/debug/wakeup_sources
S_TIMEOUT=260 scripts/device-ctl ssh '<180 s × 5 s 采样循环>'                              # §3
S_TIMEOUT=140 scripts/device-ctl ssh '<time_in_state + cpu0 cpuidle 60 s 差分>'            # §2.1
for d in /sys/kernel/debug/pm_genpd/*cluster*; do ... idle_states/current_state ...; done  # §2.1
dmesg | grep -icE 'throttl|thermal.*trip|cooling'                                          # §4.2 = 0
top -bn2 -d 3; ps -eo comm,pcpu --sort=-pcpu | head -6                                     # 空闲面
systemctl list-units --type=service | grep -iE 'power|thermal|charge|batt'
powerprofilesctl get                                                                        # = power-saver
iw dev wlan0 get power_save                                                                 # = on
```

### 7.2 关键源码/DT 依据（本地树，非设备）

| 事实 | 出处 |
|---|---|
| `sched_energy_aware` 读空 = EAS 不可用 | `build/nvt7-20261202/kernel/sched/topology.c:275-299`（`*lenp = 0` 分支） |
| 四个 EAS 前提 | 同文件 `:217-263`（asym capacity / 非 SMT / freq-invariant / cpufreq-ready） |
| `cpufreq_ready_for_eas` 只查 schedutil | `build/nvt7-20261202/drivers/cpufreq/cpufreq.c:3061-3085` |
| freq-invariance 由「非 setpolicy 驱动」自动开 | 同文件 `:2955-2966`（SCMI 有 `target_index`/`fast_switch` ⇒ 开） |
| 每核/GPU zone 的 70/82/90/105 passive 与 24 段 cooling-maps | `build/nvt7-20261202/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:28-` |
| SM8750 上游 zone 只有 hot 120 / critical 125 | `build/nvt7-20261202/arch/arm64/boot/dts/qcom/sm8750.dtsi:6457-` |
| cpu 节点无 `capacity-dmips-mhz` | 同 dtsi `:37-140` |
| 簇/系统 idle-state（CL5 / SS3） | 同 dtsi `:179-215`、`cluster0_pd` `:318-322` |
| GPU 地板 525 MHz 来历 | `scripts/deploy-desktop-shell.sh:294-320`（T19）+ 机上 `/usr/local/sbin/gpu-devfreq-tune.sh` |
| 充电策略来历 | 机上 `/usr/local/sbin/charge-watch.sh`（口径见 `archive/20261219-reports-old/usb-charging-dualport-20261126.md`、PITFALLS #734） |

### 7.3 证据局限（写清楚，便于下一轮补）

1. **dmesg 早期段已滚掉**：25.9 h uptime 里 ~92 k 行 android 日志，启动期的 thermal/cpufreq 初始化记录不可回收（`dmesg` 里 `cpufreq|scmi|energy` 全空是**丢失**而非**没有**）。要重启后的干净 dmesg 必须重开机（不在本轮授权内）。
2. **`cooling_device` 计时统计未编**（`CONFIG_THERMAL_STATISTICS=n`）⇒ 「历史上是否限过频」只能靠 dmesg；dmesg 又已滚掉 ⇒ 本轮只能断言「当前 `cur_state=0` 且 `scaling_max_freq` 未降」。
3. **无绝对功耗**：插着 USB 时电池侧电流是净额（§3.1）。要 W 级结论必须 P2。
4. **背光是混淆变量**：采样全程 `bl=4095`（11:08 时还是 1024），与 2026-11-25 基线不可直接比。
