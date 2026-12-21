# 设备发热排查（2026-12-02 11:0x CST，只读 + 清理一个残留）

设备 = U1（TB322FC/elden），在机内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，控制通道 `device-ctl ssh`。

## 0. 一句话结论

**没有失控进程，也没有触发任何温控限频**；当前是「**充电 + droidloom/Android 容器在跑 + 屏亮**」三者叠加的正常发热
（SoC 最高 65.7 °C、电池 41.7 °C、96% 电量、充电 0.58 A）。只发现**一个自动化残留**（孤儿 `python3 -m http.server :8000`，已杀），
另发现一个**结构性缺口**：Android 侧**没有 thermal HAL**（见 §4）。

## 1. thermal zone 读数（`/sys/class/thermal/thermal_zone*/`）

| 时刻 | SoC 最高 | 代表 zone | 电池 | trip0 |
|---|---|---|---|---|
| 11:0x 首次 | **63.8 °C** | `cpu-0-3-1-thermal` 63.8 °C / `cpu-0-5-1` 63.0 / `cpuss-0-0` 62.6 | 41.7 °C | 全部 **120 °C** |
| 11:1x 复查 | **65.7 °C** | `cpu-0-2-0` 65.7 / `cpu-0-2-1` 63.8 / `cpu-0-4-1` 63.4 | 41.7 °C | 同上 |
| 杀残留后复查 | **51.5 °C** | （同组 zone 整体回落） | — | 同上 |

`dmesg | grep -icE 'throttl|thermal.*critical'` = **0**；`/proc/thermal_throttle/*` 无计数；governor = `schedutil`，
`policy0` 采样 `2745600 / 2227200 / 2227200`（不是钉在 max）。⇒ **内核侧没有限频/降频在跑**。

## 2. 负载侧（两次采样，均 ~0%）

- `loadavg`：`0.35 / 0.55 / 0.99`（2 进程可运行 / 1646 线程）。
- `top -b -n 2 -d 5`：所有进程 0.0%，除 `systemd --user` 偶发 7.5–8.1%。
- 逐 CPU `total` 增量 ≈ 296100–300100（jiffies）= 采样窗内基本全 idle。
- CPU 频率：`policy0` 在 2.2–2.7 GHz 波动（非钉 max），`policy6` 1.0 GHz。

## 3. 残留进程核查（用户问「有没有任务留在平板上」）

| PID | 进程 | 存在时长 | 判定 |
|---|---|---|---|
| 282626 | `python3 -m http.server 8000 --bind 0.0.0.0` | 20 h（ppid=1，孤儿） | **自动化残留（早前验证轮起的静态服务器）⇒ 已 `kill`，复查无残留** |
| 1227 / 505985 | `lisgd-edge-swipe` 包装 + 其 `lisgd` 子进程 | 25.5 h / 16 h | **正常**（部署中的手势服务，ppid 链正确） |
| 922742 | `/bin/sh`（ppid=453） | 20 h | 正常（会话/服务壳，CPU 0） |
| 1148584 / 1152421 | `foot --server` / `foot` + bash | 分钟级 | **用户自己的终端窗口**，未动 |
| 1148505 等 | `system_server` / `surfaceflinger` / `android.hardware` | 6 min | droidloom/Android 容器在跑（见 §4） |

我们的 hotplug / 手势测试进程（`evtest`、`uinput-touch`、测试 lisgd、`v3-hotplug.sh`）**全部无残留**。

## 4. 结构性发现：Android 侧没有 thermal HAL

```
servicemanager: Caller(pid=414,uid=1000,sid=u:r:droidloom_unconfined:s0)
Could not find android.hardware.thermal.IThermal/default in the VINTF manifest.
```
⇒ 容器里的 Android **不知道板子温度**，不会自我降载。宿主侧温控（`thermal_sys` + `step_wise`/`power_allocator`）照常工作，
但「Android 侧热管理」是缺口，应记进 `TASKS/dim/D11.md`（设备发热/功耗）作为候选立项。

## 5. 给用户的直接动作（按收益排序）

1. **拔掉充电**（0.58 A 进电池 + 41.7 °C 电池温度是当前最大热源）；充满 96% 后继续充收益低。
2. 不用安卓应用时停容器：`systemctl stop waydroid-container droidloomd`（省 1–2% CPU，但更关键是 Android 侧没有热管理）。
3. 降亮度 / 灭屏（`dpms off`）观察 10 min，看 SoC 是否回落到 50 °C 以下——若回落即证明是充电 + 显示的组合，不是异常。
4. 若「很热」指的是**外壳/背板**而不是 SoC：需要用户体感描述，内核只有 zone 读数（无 skin 温度传感器）。

## 6. 复现命令

```sh
scripts/device-ctl ssh 'for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/temp) $(cat $z/type)"; done | sort -nr | head -8'
scripts/device-ctl ssh 'cat /proc/loadavg; top -b -n 2 -d 5 | tail -12'
scripts/device-ctl ssh 'for p in /sys/devices/system/cpu/cpufreq/policy*; do echo "$(basename $p) $(cat $p/scaling_governor) $(cat $p/scaling_cur_freq)/$(cat $p/scaling_max_freq)"; done'
scripts/device-ctl ssh 'dmesg | grep -icE "throttl|thermal.*critical"; systemctl is-active waydroid-container droidloomd'
```

---

## 7. 2026-12-02 11:2x 处置：droidloom 自启动已关（用户指令）

**为什么它「始终自启动」**：`droidloomd.service` 本身是 `disabled`、`WantedBy=` 为空，
真正的触发器是 **XDG 自启动** `/etc/xdg/autostart/droidloom-cell.desktop`：

```
Exec=/usr/bin/systemctl --user start droidloom.service
Comment=Start the droidloom Android cell with the graphical session (works around T46: …)
```

⇒ 每个图形会话登录都会 `systemctl --user start droidloom.service`（然后拉起 user 单元链 + `droidloomd.service`）。

**处置（可逆，未改 `/etc`）**

| 动作 | 命令/位置 |
|---|---|
| 压住自启动 | `device-ctl put` 写入 `~xuqianhui1001/.config/autostart/droidloom-cell.desktop`，内容 `Hidden=true` + `X-GNOME-Autostart-enabled=false`（sha `a8041db2…`，267 B，owner 1001:1001） |
| 停 user 单元链 | `runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user stop droidloom{,-recovery,-audio,-devices,-gpu}.service` ⇒ 5 个全 `inactive` |
| 停系统单元 | `systemctl stop droidloomd.service` ⇒ `inactive`（等 45 s 复查仍 `inactive`） |
| 效果 | `ps` 里 `system_server/surfaceflinger/android.hardware*` 计数 **0** |

**温度/负载对照**

| 时刻 | SoC 最高 | loadavg | 电池 | 备注 |
|---|---|---|---|---|
| droidloom 在跑 | 65.7 °C | 0.35 | 41.7 °C / 充电 0.58 A | 用户报「很热」时 |
| 停掉后 45 s | **49.6 °C** | **0.21** | 40.5 °C / **Full** | 已停止充电（满） |

**回滚**：删掉 `~xuqianhui1001/.config/autostart/droidloom-cell.desktop` 或改成 `Hidden=false`，下次登录即恢复自启动；
要立刻用安卓就 `runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user start droidloom.service`。
