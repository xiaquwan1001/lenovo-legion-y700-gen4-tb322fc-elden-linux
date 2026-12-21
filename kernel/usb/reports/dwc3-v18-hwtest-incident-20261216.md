# dwc3 v18 Tier-2 硬件测试现象记录（2026-12-16，给交接会话）

## 0. 一句话

在第二版测试内核（`7.4.0-rc7-g7a-dwc3v11-20261121-dwc3v18-20261216b`，`fsa4480=y`）
上做「拔长边→插短边」时，设备据用户报告**全黑、无背光**；用户强制重启后**设备现在在
bootloader/fastboot**（`fastboot devices` = `HA2EXB0E`）。本轮未拿到短边切换的设备侧读数；
生产槽未写（测试内核是 `fastboot boot` 零写盘 RAM 启动），需交接会话按下面状态继续。

## 1. 时间线与现象（均为实测/用户口述）

| 时间（CST, 2026-12-16） | 事件 |
|---|---|
| ~15:0x | 第一版测试内核 `...-20261216`（`fsa4480=m`、无模块树）boot 成功；长边 usb0 ssh 通；`muxchip0` 与 `usb-hs-mux-port0/port1-role-switch` 存在，但 UCSI `typec_register_port()` 返回 `-EPROBE_DEFER`（tracefs kretprobe 实测 `typec_register_port ret=0xfffffffffffffdfb` = -517），无 `/sys/class/typec/port0/1`；短边插拔无 role 请求 → mux 不切 → 短边 ssh 不通。 |
| ~15:17 | 根因定位为缺 `CONFIG_TYPEC_MUX_FSA4480`（模块未部署）；改 `fsa4480=y` 后重建 second image：`out/dwc3-v18-20261216/boot-elden-v18-wip-b.img`（sha256 `cb4dcaea…`），经 `fastboot boot` 启动成功，UTS `7.4.0-rc7-g7a-dwc3v11-20261121-dwc3v18-20261216b`。 |
| ~15:2x | 第二版内核长边基线正常：`/sys/class/mux/muxchip0`、`/sys/class/typec/port0`（partner=1）与 `port1`、`/sys/class/usb_role/{a600000.usb,usb-hs-mux-port0,usb-hs-mux-port1}-role-switch` 全在；`PPM init succeeded after 24 attempts`；`gpio29 out low`；UDC `configured`。 |
| 15:33:40 | 启动监控 `out/dwc3-v18-20261216/tier2-watch1.tsv`（300s，`TAB=192.168.7.1`，经 usb0）；首行即 `ERR`，之后 300s 一直是 `ERR`（脚本仅在状态变化时追加；无任何恢复样本）。 |
| 15:33–15:40 | 请用户执行「拔长边→插短边保持 15–20s→插回长边」；用户反馈：**设备全黑、无背光，已强制重启，现在在 BL（fastboot）**。期间监控 `192.168.7.1` 不可达；`device-ctl who` 报 SSH 不通；host 侧无 usb 接口；当时 `fastboot devices` 也空。 |
| 记录时刻 | `fastboot devices` → `HA2EXB0E\tfastboot`（设备在 BL）；`device-lock` 被另一会话持有：`holder pid=622113 cmd=bash out/dwc3-v18-20261216/tier2-watch4.sh out/dwc3-v18-20261216/tier2-watch4.tsv 600`（本记录未碰设备/未抢锁/未重启）。 |

## 2. 已排除/未排除

- **已排除（第一版内核）**：`usb-hs-mux` probe/注册本身失败不是主因；`muxchip0` 与三个 role switch 都在。第一版短边不通 = UCSI 因缺 `fsa4480` 拿不到 typec port，connector role request 永远不来。
- **第二版已解决**：`/sys/class/typec/port0/1` 已注册（PPM 成功）。
- **未定**：第二版在短边插拔时，设备侧到底发生什么（mux 是否切到 high、`port1-partner` 是否出现、UDC 是否 configured、有无 kernel panic/oops/watchdog）。**无设备日志**（usb0 断后无带外网络：该测试镜像启动到最小 Alpine rootfs，只有 usb0 192.168.7.1，无 wlan/tailscale；`114.214.190.74` connection refused、`100.82.153.49` timeout）。
- **注意**：该测试镜像本来就是「无显示/无背光」的最小 boot 版本（无显示栈），所以「全黑无背光」可能是预期现象而非新 WARN；但用户说「强制重启」说明没有可见反馈/可能无响应。**需结合 Trampoline/留证判断**：是否真的 kernel hang/panic/重启，还是只是 usb0 断后设备仍在跑但无网络。下一步优先保现场/查原因，不要直接重试短边。

## 3. 交接会话建议下一步

1. **先恢复设备**：设备当前在 BL（`fastboot devices` = `HA2EXB0E`）。从 BL 发 `fastboot reboot`（零写盘，回生产槽）；若不停在 BL 则用 `SER=HA2EXB0E` + `lib-fastboot.sh` 的 `fbx reboot`。回 Linux 后核实在机 UTS / slot：`bash scripts/device-ctl who`、`uname -r`、`scripts/slot-switch.sh status`；目标是回到生产内核（`7.4.0-rc6-debug-vk189-...`；测试内核是 RAM 启动，未写 boot 分区）。
2. **看是否有另一会话/锁**：`bash scripts/device-lock.sh --status`（记录时 holder = `tier2-watch4.sh`，pid 622113）。先确认/等它结束，避免抢设备；若它仍在跑 192.168.7.1 监控，设备在 BL 下它只会记 ERR。
3. **第二版测试内核的重试策略**（如要继续测）：
   - 先只做**长边基线 + 不拔线**的读数并存盘；
   - 下一次短边切换要在**有带外通道**的条件下做（测试镜像目前只有 usb0；可在下一次测试镜像中把 wlan/tailscale 所需驱动/模块带齐，或改用串口/另一台机器记录）；
   - 若要确认设备是否 hang，可打开内核 `ramoops`/`pstore` 或 watchdog/reset 日志（生产槽 pstore 是否记录 bootloader 前 panic；注意 `fastboot boot` 零写盘与生产模式差异）；
   - 重点观测：`usb_hs_mux_set_role()` 调用（tracefs kprobe 可用）、`gpio29`、`port1-partner`、UDC state、`dmesg` 有无 `dwc3`/`usb-hs-mux`/`ucsi` 错误或 `Call trace/oops/panic`。
4. **不要把这次现象当成 v18 代码结论**；在拿到第二版内核短边样本之前，`reports/dwc3-v18-rework-20261216.md` 里 Tier-2 仍是未完成。

## 4. 本轮未做

- 未改任何代码/补丁；未向 Thinh 发信；未对设备做写操作；未抢 device-lock；未强制重启（是用户物理操作的）。

## 5. 交接会话恢复记录（2026-12-16 15:47）

- 先终止 `tier2-watch4`（原持锁进程 622112/622113/622121），`device-lock --status` = free。
- `fastboot devices` = `HA2EXB0E fastboot` → `timeout -k 5 20 fastboot reboot` rc=0；~30 s 后 `enx021e5eede102` 出现，NM 自动 DHCP 得 `192.168.7.9/24`，`ping 192.168.7.1` 0% 丢包。
- 核实：`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`device-ctl who` = 在线（Linux）；`slot-switch.sh status` = `Active slot: _b`；`/sys/fs/pstore` 为空；dmesg 只有 `pstore_blk` 注册行，无 panic/oops 记录。
- 判定：已回到生产槽，未写盘；无内核 panic 证据。短边切换的设备侧行为仍未知（Tier-2 未完成），重试需带外通道 + 持久留证。

## 6. 第二次 Tier-2 尝试（2026-12-16 16:00–16:06）取证结论

- 16:00 重新 `fastboot boot` 第二版内核，长边基线正常（`muxchip0`、`usb-hs-mux-port0/port1-role-switch`、`port0-partner=1`、gpio29 low、UDC configured）。设备侧盘上 logger `/var/tmp/v18-watch/` 与三个 kprobe（`usb_hs_mux_set_role` / `usb_role_switch_set_role` / `dwc3_set_mode`）已挂上。
- **显示黑屏根因（测试内核本身，与 v18 无关）**：`dmesg` 显示 `dsi_link_clk_set_rate_6g: Failed to set rate pixel clk, -22` → `msm_dsi_host_power_on failed -22` → `mipi-dsi ... Failed to initialize panel: -22` → 之后每秒 `drm_crtc_wait_one_vblank` WARNING 风暴。`usb-testing` 基座树缺本机显示时钟/面板 bring-up 补丁，黑屏是预期，不是 panic。
- **logger/journal 同时停在 16:04:14 的原因**：测试启动的 Debian 日志 `journalctl --file=system@000662bba95be977-*.journal~` 末行明确是 `systemd-logind[979]: Power key pressed short.` → `Suspending...` → `systemd-suspend.service` → `PM: suspend entry (s2idle)`。即**短按电源键触发 suspend**，不是内核挂死；所以盘上 logger、kprobe trace 与 journal 一同停写，随后 ssh 超时（主机 watch 16:04:59 记 ERR、16:05:03 `not attached`）。
- 16:05:25 设备回到生产内核（`boot_id=c4221c40...`，`uname -r = 7.4.0-rc6-debug-vk189-...`，slot `_b`），`/sys/fs/pstore` 空、journal 无 panic/oops；主机 16:05:35 重新枚举为生产内核的两个 role switch。**本轮未得到短边样本**（suspend 发生在换线之前/期间）。
- 已取回盘上 logger 与 journal 证据到 `out/dwc3-v18-20261216/device-watch-run2/`、`device-logs-run2/`。
- 下一次测试前置：① `systemd-run` 托管 logger（v2 脚本 `out/dwc3-v18-20261216/v18-watch-dev2.sh`，过滤 vblank 噪声）；② 换线窗口内禁止 suspend（logind `HandlePowerKey=ignore` + mask `suspend.target` 或在 `systemd-inhibit --what=handle-power-key:sleep --mode=block` 下操作）；③ 提醒操作者：屏幕黑是 usb-testing 基座缺显示补丁，**不要按电源键**，只插拔线。
