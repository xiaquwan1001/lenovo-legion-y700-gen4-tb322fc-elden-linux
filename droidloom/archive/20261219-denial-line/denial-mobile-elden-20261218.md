# Denial Mobile on elden：vk212 + Debian trixie 根会话/硬件验收与收尾（2026-12-18）

> 设备：TB322FC / elden（SN `HA2EXB0E`），Linux 槽 `_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），
> 根 = LUN0 `denial` 分区（380 GiB ext4，LABEL=linux）+ Debian 13 trixie + Denial Mobile（`DENIAL_NO_VULKAN=1` GLES 路径）。
> 前序：`archive/20261219-denial-line/denial-layout-20261218.md`（GPT/分区）、`archive/20261219-denial-line/denial-line-elden-plan-20261218.md`（路线）、
> `archive/20261219-denial-line/denial-ecosystem-findings-20261218.md`（生态调研）。

## 0. 结论（数字）

- **Denial 会话在跑**：`greetd=active`（NRestarts=0）、`deniald`/`denial-settings` 在线；`denialctl status` = `Outputs 1/1 active`；
  输出 `1904×3040 @ 165.000 Hz`，scale 1.75；首屏中文欢迎向导截图 = `out/denial-rootfs/denial-mobile-first.png`（810 KiB）。
- **硬件面**：触控驱动 NT36536 注册（`NVTCapacitiveTouchScreen` event4）；音频 Speaker playback + Internal analog microphone 均在
  （`speaker-test -D pipewire` 正常打开，rc=0）；双马达 `aw86927` FF 事件可注入（`vibrate 100 1` 两个 event 均 rumble ON）；
  WiFi `wlp1s0` 可扫描（`nmcli dev wifi list` 见 9+ AP，凭据属人项）；kdump 崩溃内核已装载（`kexec_crash_loaded=1`，预留 805 306 368 B）。
- **`systemctl --failed` = 0**（本轮修掉 4 个 failed：`kdump-load` 缺 `/var/lib/kdump/*`、`net-up` 无 WiFi 凭据白等 200 s、
  `elden-time-baseline` 离线 180 s 后 exit 1 / 与 `time-sync.sh` 抢 chronyd pid、`elden-resource-sample` 缺采样脚本）。
- **用户复验通过**：手指触控 / Denial OSK / 锁屏验收通过；WiFi 已连 `ustcnet`（`wlp1s0` 114.214.180.79/20），
  设备经 WiFi `curl deb.debian.org` = 200 / `mirrors.ustc.edu.cn` = 200。
- **网络**：USB-NCM 默认路由脚本改动态发现宿主租约地址，并降为 metric 700 兜底（WiFi DHCP metric 600 优先）；
  宿主 NAT 缺 sudo 动作已给出脚本 `scripts/host-nat-up.sh`（`sudo scripts/host-nat-up.sh` / `--check` / `--down`）。
- **休眠**：用户电源键短按日志 = `systemd-logind: Power key pressed short` + `deniald` DPMS 唤醒，**未进入 suspend**
  （Denial 默认 `powerButtonAction=dpms`、`idleSuspendEnabled=false`）。受控实测 `systemctl suspend`：
  21:35:22 `PM: suspend entry (deep)` → 21:35:26 `PM: suspend exit`，`suspend_stats success=1 fail=0`，boot_id 不变，
  resume 后面板时序/固件重下+WiFi 重关联（dmesg 有据）。
- **Denial Vulkan 段错误**：已按去重结论跟帖到已有 issue #392（Adreno 830 + Mesa 26.1.6 + 0.7.4 复现 2/2，纯 SIGSEGV、
  dmesg 无 GPU fault、`vkcube` rc=0、`DENIAL_NO_VULKAN=1` 稳定）；评论 URL
  https://github.com/denialwm/denial/issues/392#issuecomment-7842806070 ，证据
  `out/denial-rootfs/denial-vulkan-crash.log`、receipt `out/denial-rootfs/upstream-gate-receipt-392.json`。

## 1. 本轮修复（已落盘 + 上机生效）

| 项 | 根因 | 修法/落点 |
|---|---|---|
| 音频只有 Dummy Output | 重建根缺 UCM2 两文件 + WirePlumber 等 ALSA 就绪/自愈 drop-in | 部署 `scripts/audio-ucm/{HiFi.conf,Lenovo-Y700-Gen4.conf}`、`scripts/wait-alsa-card-ready.sh`、`scripts/wireplumber-alsa-selfheal.sh` + `scripts/systemd/*`；重启 WirePlumber 后 Sink = `内置音频 Speaker playback`、Source = `Internal analog microphone (WCD939x AMIC1)`；已补进 `scripts/denial-rootfs-build.sh` |
| `elden-hapticd.service` masked/failed（缺二进制） | 新根没装 `elden-hapticd`，unit 被 stage mask | 部署 `out/hapticd/elden-hapticd`（sha `aca55cb1…`）+ `out/ffrumble/ffrumble`；`unmask + enable --now`；`/var/log/elden-hapticd.log` 见两马达（event2/event3，6-005a/6-005b）；已补进构建脚本 |
| `kdump-load.service` failed | 缺 `/var/lib/kdump/` 部署件（Image/initrd/指针） | `IMAGE=out/kernel-r102/Image out/kdump-20261214/initrd-kdump.cpio.gz scripts/kdump-load.sh --deploy`；`systemctl start kdump-load` → `loaded: Image-…g0c176e8fd5eb + initrd-kdump.cpio.gz（预留 805306368 B）`、`kexec_crash_loaded=1` |
| 设备无默认路由 | `usb0-host-route.sh` 写死宿主 `.3`，实际 udhcpd 租给宿主 `.9` | 脚本改动态发现（neigh → `/run/udhcpd.leases` → 探 `.2–.20`）；设备/构建脚本同步（`out/denial-rootfs/device/usb0-host-route.*` + `scripts/denial-rootfs-build.sh`） |
| `net-up.service` failed | 无已保存 WiFi 凭据（人项）时仍等 200 s 后 exit 1 | `scripts/net-up.sh`：无 `802-11-wireless` profile 时记日志 exit 0（凭据配好后 NM 自连）；`packaging/elden-userland/files/` 同步 |
| `elden-resource-sample.service` failed（定时器触发后发现） | 新根缺 `/usr/local/sbin/suspend-resource-sample.sh`（unit 在、脚本未装） | 部署 `scripts/suspend-resource-sample.sh`；补齐后 `systemctl start` rc=0（采样写 `/var/lib/elden/suspend-resource.tsv`）；已补进构建脚本 |
| `elden-time-baseline.service` failed | 离线 180 s 后 exit 1；且与 `time-sync.sh` 并发抢 chronyd（`Another chronyd may already be running`） | 与 `time-sync.sh` 共用 `/run/time-sync.lock` 互斥；离线（DNS 不通）则 exit 0 并保留 chrony 启用；`time-sync.sh` 离线时提前停止 12×重试（两处副本同步） |

## 2. 验收读数（2026-12-18 21:1x–21:2x CST，实机）

| 面 | 命令/判据 | 读数 | 结论 |
|---|---|---|---|
| 会话 | `ps -eo comm`；`denialctl status` | `greetd`/`deniald`/`denial-settings` 在线；`Outputs 1/1 active`；`1904×3040 @ 165.000 Hz scale 1.750` | PASS |
| 首屏 | `grim` 整帧（`WAYLAND_DISPLAY=wayland-1`） | 810 554 B，中文「欢迎使用 Denial」5 步向导 + WiFi/68% 电量 | PASS |
| 触控/OSK/锁屏 | 用户手指实机验收 | 手指触控、Denial OSK、锁屏均通过 | PASS（用户复验） |
| 音频 | `wpctl status`；`speaker-test -D pipewire` | Speaker playback + Internal analog microphone 均在；sine 播放无报错 | PASS（听感属人项） |
| 触觉 | `vibrate 100 1`；`systemctl is-active elden-hapticd` | active；event2/event3 各 `rumble ON mag=0xffff 100ms` | PASS（手感属人项） |
| WiFi | `nmcli -t -f ACTIVE,NAME,DEVICE connection show --active` | `yes:ustcnet:wlp1s0`（114.214.180.79/20）；扫描 9+ AP | PASS（用户已配凭据） |
| 传感器/旋转 | `/sys/bus/iio/devices`；unit 状态 | 仅 `spmi-adc5-gen3`；`hexagonrpcd` 按策略 mask（PITFALLS #692/#694 attach ADSP 硬崩）；`iio-sensor-proxy` inactive | 已知不支持（本根策略排除；旋转用 `/etc/denial/outputs.conf` 静态 transform） |
| kdump | `cat /sys/kernel/kexec_crash_size` / `kexec_crash_loaded` | `805306368` / `1`；`kdump-load.service` success | PASS |
| 网络 | `ip route`；`curl -w %{http_code}` | 默认路由 `wlan0 metric 600` 优先、`usb0 metric 700` 兜底；WiFi 下 deb/ustc 均 200；宿主 NAT 用 `scripts/host-nat-up.sh`（需 sudo） | PASS |
| 休眠/唤醒 | `systemctl suspend`/Denial idle + journal/`suspend_stats` | s2idle 3/3、deep 3/3（RTC 定时唤醒，deep ~6–7 s / s2idle ~15–20 s）、Denial idle-suspend 端到端 1/1（22:14:43 `requested system sleep after inactivity` → 22:14:44 entry → 22:15:44 exit）；累计 success=7 fail=0，boot_id 不变，resume 后面板重下+WiFi 重关联 | PASS |
| 睡眠能力配置 | Denial `settings.json` power + 生效日志 | `idleSuspendEnabled=true, idleSuspendTimeoutSeconds=600, suspendMode=s2idle, idleSleep=suspend`；生效策略 `suspend_timeout_seconds=600 suspend_mode="s2idle" idle_sleep=Suspend`；移动壳把短按电源键硬编码为 `power_button_action=Dpms`（dpms.rs），长按 = 电源菜单；`mem_sleep` 现 `[s2idle] deep` | 已开启 |
| 失败单元 | `systemctl --failed --no-legend` | 空（0） | PASS |
| 根容量 | `df -h /` | 380 GiB（101217275×4k blocks） | PASS |

辅助自检判读（脚本仍按旧 Phosh 基线写，结论按路线解读）：

- `scripts/zero-to-desktop-check.sh`：S5 systemd ok、S6 显示 ok、S9 根 380 GiB ok；S7 默认路由已 ok 但 HTTP `000`（宿主 NAT 未开）；
  S10（Phosh 49 包基线）/S11（phoc+phosh+stevia 三进程）/S12（phoc 打开 renderD128）**不适用于 Denial 路线**（非故障）。
- `scripts/device-regression.sh --quick`：3 PASS（ssh、audio、lock-state）/ 6 FAIL / 1 SKIP；6 个 FAIL 全是 phoc/phosh/wlrctl/grid/a11y
  判据（Denial 无这些进程/协议）⇒ 字段不适用，非桌面故障。
- `scripts/check-doctor.sh`：收口复跑 **FAIL=0 WARN=8**（门 43 已加 Denial 路线诚实 SKIP 并登记；文档/台账/索引同步）。

## 3. 收尾改动（仓内）

- 报告指针：`TASKS/README.md`、`INDEX.md` §0 登记本报告 + `denial-layout-20261218.md` + `denial-line-elden-plan-20261218.md`。
- 台账：`versions/out-artifacts.tsv` 增 `out/denial-rootfs`；`versions/doctor-warn-register.tsv` 登记门 43 Denial-route SKIP。
- 网络脚本：`scripts/host-nat-up.sh`（宿主 NAT 需 sudo：ip_forward + MASQUERADE + FORWARD，幂等/`--check`/`--down`）；
  `usb0-host-route.sh` 改 metric 700 兜底（WiFi metric 600 优先）。
- 门：`scripts/doctor/43-desktop-baseline.py` 加 `@@ROUTE` 探测（`/etc/denial/session.conf` 在 ⇒ `[warn] SKIP`，静态判据仍跑，selftest 18/18）。
- 生成物：重跑 `scripts/gen-scripts-index.py`、`scripts/reports-index.py`。
- 脚本改动：`scripts/denial-rootfs-build.sh`、`scripts/net-up.sh`、`scripts/time-sync.sh`、`scripts/elden-time-baseline.sh`、
  `packaging/elden-userland/files/usr/local/sbin/{net-up.sh,time-sync.sh}`、`scripts/doctor/43-desktop-baseline.py`。

## 4. 未做 / 人项

1. **宿主 NAT**（可选，WiFi 已通）：跑 `sudo scripts/host-nat-up.sh`（`--check` 复验）；设备 USB 兜底路由已是 metric 700。
2. **休眠**：已开启 idle suspend（10 min）+ `suspendMode=s2idle`（Denial settings.json）；短按电源键仍是 DPMS
   （移动壳在 `dpms.rs` 硬编码 `power_button_action=Dpms`，设置里的 suspend 不生效于 phone profile），
   长按电源键开电源菜单可手选挂起。deep 在本机 vk212 3/3、s2idle 3/3 均恢复成功且 `fail=0`；
   保守默认取 s2idle（上游 #424 记录过别家 deep 重启）。唤醒源：RTC `wakealarm` / 电源键。
3. **Denial Vulkan 段错误**：证据已跟帖到上游 #392（comment 7842806070），待维护者反馈；当前用 `DENIAL_NO_VULKAN=1` 规避。
   上游若要 backtrace，本机需装 `systemd-coredump` 或 gdb 再复现取 core。
4. 屏空闲后 DPMS 自动 Off（≈1 min 无输入）；唤醒需真实输入/重启 greetd；不影响系统，记录备查。
