# v19 hwtest 换线窗口 — 前半（起机 + 布防）ready 记录（2026-12-29）

状态：**设备 READY**（测试内核在跑、watcher/kprobe/防挂起/串口采集全部在线；未做任何物理动作、未回生产槽、未刷写）。

## 1. 设备现态

| 项 | 值 |
|---|---|
| UTS（`uname -r`） | `7.4.0-rc7-dwc3v19-hwtest-20261229+` |
| `boot_id` | `f4166eca-fa37-4c85-bf93-d9ed3c600493`（生产槽 vk189 起机前为 `5d4469aa-fcd1-4b05-9e62-27fa5e35ca4a`） |
| 启动方式 | `to-fastboot.sh`（软路径）→ `SER=HA2EXB0E device/scripts/fb-boot.sh device/out/dwc3-v19-hwtest-20261229/boot-elden-v19-hwtest-20261229.img`（零写盘），全程 `device-lock.sh -w 900` 持锁 |
| 测试件 sha256 | `837aa1cc905d17e74a6f1f486e867ec23efbbb2ce6065d93cd7e56ed8ab6ab5d`（= 计划/结果报告口径） |
| 出带外通道 | usb0 ssh `root@192.168.7.1` **在**；串口 `/dev/ttyACM0` 在采 |
| 槽 | 起机前 `device-ctl who`：在线 Linux vk189、`active槽 : _b`、device-lock `free` |
| 起机时间 | fb-boot 10:23 前后；usb0 ssh 于 10:23:5x 看到 `dwc3v19` UTS；watcher 起始 **10:24:45** |

## 2. 设备侧布防（`/tmp/window-watch.sh`，源 = 本目录 `window-watch.sh`）

| 组件 | 状态 |
|---|---|
| watcher | `sh /tmp/window-watch.sh` pid **1628**（ppid=1，setsid/nohup 已脱离 ssh；`/tmp/v19watch.pid`=1628） |
| 日志目录 | `/var/tmp/v19-hwtest-window/`（disk，非 tmpfs）：`watch.tsv` `events.log` `kprobe.log` `dmesg-filter.log` `baseline.txt` |
| kprobe（13 个） | `/sys/kernel/debug/tracing/kprobe_events` 13 行全注册成功；`tracing_on=1`、`events/kprobes/enable=1`；`cat trace_pipe >> kprobe.log` pid **1758**（尚无命中，符合预期） |
| 防挂起 | `systemd-inhibit --what=handle-power-key:sleep:idle --mode=block --who=v19-hwtest --why=swap sleep 700` pid 1633（+ sleep 1639）；`systemctl mask --runtime suspend.target` → `masked-runtime`（`/run/systemd/system/suspend.target -> /dev/null`） |
| 采样口径 | 每 0.5 s 一行 tab 分隔：ts/iso、gpio29 `(out\|in) low\|high`、port0 data_role、port0 partner 在位、port1 data_role、port1 partner 在位、UDC state/function/current_speed、`/sys/bus/usb/devices` 列表、`/sys/class/usb_role/*` 各 `waiting_for_supplier/role`、boot_id；状态变化写 `events.log`；每 ~2 s 增量抓 dmesg 关键字到 `dmesg-filter.log` |
| 串口采集（宿主侧） | `serial-tap-keep.sh` pid 1081575 → `/dev/ttyACM0` append 到本目录 `serial.log`（已有 196 KB，含测试内核启动日志与 uptime 160 s+ 的 vblank WARN） |

## 3. 基线读数（10:24:45 ~ 10:25:40，`host/baseline.txt` + `host/watch-initial.tsv`）

- `gpio29 : out low  func0 2mA pull down`（= mux state 0 = 长边；`muxchip0` 在，`/sys/kernel/debug/mux` 无）
- `typec/port0 data_role=host [device]`，`port0-partner` **在位**；`port1 data_role=host [device]`，`port1-partner` 无
- `/sys/class/usb_role/` = `a600000.usb-role-switch`（`role=device`, wfs=0）、`usb-hs-mux-port0-role-switch`、`usb-hs-mux-port1-role-switch`（wfs=0；`role` 文件**不存在** = v19 未开 allow_userspace_control，预期）
- UDC `a600000.usb state=configured function=g1 current_speed=high-speed`；gadget `g1` functions `acm.GS0 acm.GS1 ncm.usb0`
- `usb0 192.168.7.1/24` 在；net = `lo tailscale0 usb0`（wlan 未起，同前轮）
- dmesg（uptime ~105 s）：`panic=0`、`BUG=0`、`devlink_fail=7`、`dep_cycle=143`、`WARNING=106`、`Call trace|Oops|Internal error` 合计 106 行（**全部是显示栈 `drm_crtc_wait_one_vblank` WARN 的回显**，同前轮 R2 预期，不是 panic；本轮 WARN 计数还在累计）
- `usb_hs_mux_lines=8`、`muxchip_lines=1`、`typec_lines=5`；kallsyms 命中 `usb_hs_mux_probe/usb_hs_mux_set_role/usb_role_switch_at_endpoint/mux_gpio_probe/fsa4480_probe`
- `watch-initial.tsv` 列 11 `usb_devices` 读作 `na`：device role 下 `/sys/bus/usb/devices` 为空目录（`ls -a` 只有 `. ..`），即**无 host 侧枚举**；OTG 外设插入后该列会出现 `usbN,N-1` 之类条目。
- `kprobe.log` 0 字节（无 role 事件前的正常状态）

## 4. 需用户动作清单（照上一轮 `kernel/usb/reports/dwc3-v19-hwtest-result-20261229.md` §6）

1. **（device role 短边 / C1+C3+C7）** USB-NCM 线从**长边**拔下 → 插到**短边**，保持 **≥15 s** → 拔下 → 插回**长边**。
2. **（host role 两口 / C2）** OTG 外设（U 盘/键盘）依次插入**长边**、**短边**（各停留 **10 s**，直到 `dmesg-filter.log`/`dmesg` 出现 `usb N-1: new … USB device`）→ 拔下 → 最后插回长边 NCM 线。
3. **（可选）** 两口同时接主机/外设，观察长边优先仲裁。
4. 全程**不要按电源键**（本件无显示栈，屏黑 + vblank WARN 是预期；短按电源键 = v18 incident 根因；已 runtime mask `suspend.target` + `systemd-inhibit` 兜底）。

## 5. 窗口时间线（重要）

- watcher / `systemd-inhibit sleep 700`：**10:24:45 起 → 约 10:36:25 自然结束**（`DUR=700`）；提前结束用 `touch /tmp/stop-v19watch`。
- 宿主侧串口采集（`serial-tap-keep.sh`）：deadline **10:38:42**（720 s，之后自动停；比 watcher 略长以覆盖收尾）。
- `suspend.target` runtime mask 直到下次重启才消失；回生产槽（`systemctl reboot`）后自动复原，无需手工 unmask（如需在测试内核内提前解除：`systemctl unmask --runtime suspend.target`）。

## 6. 接续（父会话/下一轮）

1. 用户动作前后各取一次证据：`scp root@192.168.7.1:/var/tmp/v19-hwtest-window/{watch.tsv,events.log,kprobe.log,dmesg-filter.log} .` + `serial.log`。
2. 判 C7：`kprobe.log` 里 `usb_hs_mux_set_role` / `mux_control_{deselect,select_delay}` / `usb_role_switch_set_role` 应有命中，而 `dwc3_gadget_{exit,init}` / `dwc3_host_{exit,init}` / `dwc3_set_prtcap` / `dwc3_core_soft_reset` 应 **0 命中**。
3. 收尾回生产槽：`ssh root@192.168.7.1 'sync; systemctl reboot'` → `device-ctl who` 复核 `vk189` + `active=_b` + 新 boot_id（`5d4469aa…` 之外）→ device-lock 复核 free。
4. 注意：本轮**未**做任何物理动作、**未**回生产槽、**未**刷写分区（仅 `fastboot boot` RAM 启动）。

## 6b. 交付时观测到的物理动作（只读观察，未干预）

- **10:27:18 起设备已进入物理交叉口动作**（父会话/用户侧）：`port1`/`port0` 出现 `[host] device`，
  `a600000.usb-role-switch role=host`，`usb=1-1 / 2-1` 出现（host 侧枚举）；dmesg 见
  `xhci-hcd.3.auto: xHCI Host Controller`、`new USB bus registered, assigned bus number 2`、
  `usb 1-1: new high-speed USB device number 2 using xhci-hcd`。
- `gpio29` 已随换口翻转（`out low` ↔ `out high`），`port1-partner` 出现过在位。
- kprobe 已命中：`mux_control_select_delay`、`usb_role_switch_set_role`、`dwc3_set_role`、
  `__dwc3_set_mode`、`dwc3_qcom_set_role_notifier`（`kprobe.log` 13 KB，`host/kprobe-10h28.log`）。
  交付时未见 `dwc3_gadget_exit/init`、`dwc3_host_exit/init`、`dwc3_set_prtcap`、`dwc3_core_soft_reset` 命中
  （C7 初步正向，最终判据由父会话按全量 `kprobe.log` 计）。
- 交付时 `boot_id` 仍为 `f4166eca-fa37-4c85-bf93-d9ed3c600493`（未重启）。
- 10:28 一度出现一次 usb0 ssh 连接超时（与换线时刻重合），10 s 内自愈。

## 7. 本轮已知偏差/风险

- **串口单条 `timeout 700 cat /dev/ttyACM0` 会早退**：`/dev/ttyACM0` 是设备 ttyGS0 gadget 串口，重启/fastboot/换线期间挂断会让 `cat` 提前退出（本轮首条采集 pid 1069471 在 ~10:25:5x 退出，留 ~25 s 小空窗）⇒ 已改用 `serial-tap-keep.sh` 循环重开（覆盖到 10:38:42）。下一轮建议直接用它。
- `kprobe.log` 若事件量过大，trace ring buffer（per-cpu）可能覆盖早期条目；本轮 13 探针里 `dwc3_*` 只在真正的 role 切换/reinit 才会触发，物理换线窗口量级很小。
- 显示栈 WARN 持续刷 dmesg（~1 条/s），`dmesg-filter.log` 只抓 `new .*USB device|xhci-hcd|usb-hs-mux|panic|Oops|BUG` 关键字，故未被 WARN 淹没（注意 `Oops` 关键字会命中 WARN 的 `CPU:`/`Call trace` 行——分类时按前轮口径区分显示栈 vs 其它）。
- 本件无显示栈（屏黑）、wlan0 未起（带外只有 usb0 + 串口）；usb0 断期间只能靠串口 + 设备侧盘上日志。
