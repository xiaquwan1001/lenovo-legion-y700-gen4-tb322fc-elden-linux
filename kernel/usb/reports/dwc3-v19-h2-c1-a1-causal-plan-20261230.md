# H2-C1 A1：fenced 重启四轮配对结果与证据边界（2026-12-30）

## 结论先行

**4/4 轮进入同一 fenced 状态；190 s 内自动回生产：原始 F0 0/2，追加 `plymouth.ignore-serial-consoles` 的 F1 2/2（均 37 s）。** 两轮 F0 均在 `final.target` 后采到 Plymouth 写 ttyGS0 和 PID 1 写 console 的重叠等待，两轮 F1 均未采到。结果支持串口反压经 Plymouth 拖住 PID 1 是本配置的主要阻塞路径；真机缺独立的晚期内核重启打印，按预设判据**根因未证实，未部署**。 [晚期原行取证设计](../../../forensic/reports/h2-c1-late-restart-20261230.md)列出候选出口和停线条件。

| 轮 | RAM UUID 前缀 | 两类等待重叠 | 旧 boot 关机历史 | 回生产（UUID 前缀） |
|---|---|---:|---|---|
| [F1-1](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/window.txt) | 65dc59b5 | 未见 | reboot.target、Journal stopped | 自动 37 s → 828a3867 |
| [F0-1](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/window.txt) | 1fce81f3 | [72.407676 s](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/samples.txt#L7351) | final 后仅内核日志 545.577982 s | 长按直回 → ac4675fa |
| [F1-2](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/window.txt) | f9d8b18d | 未见 | reboot.target、Journal stopped | 自动 37 s → 5c8ba5cf |
| [F0-2](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/window.txt) | 6e4f0080 | [72.581443 s](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/samples.txt#L5988) | final 后仅内核日志 395.830052 s | 长按进 BL，再正常重启 → cf3d63cd |

[四轮回放](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/four-round-replay.txt)：4 个独立 RAM UUID，前后生产 UUID 连续，4 份旧 boot 历史均无中间已列出的启动。每轮一次 WLAN 重启请求、SSH rc=0，均无在线快照；**请求回执和 WLAN 失联不能区分两组**。独立采样与跟踪共 8 份文件按 UUID、长度、SHA-256 和清理回执复核。四轮均过探针回放，自动恢复检查只用于两轮 F1。F0 两次人工恢复均另存于各自的 `manual/`，均未计入自动恢复。最后 [生产验收](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/restored.txt) vk189、_b、configured/high-speed、pstore 0，[屏 Off/4](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/restore/screen-teardown-h2.txt)，设备锁 free。

[离线回归](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/host.txt) 10/10，另过快照模拟、历史 12 轮 guest 回放、两种正常 WLAN 对照、42/42 归档比对、镜像与两份实测 cmdline 交叉检查。[生产预检](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/f1-preflight.txt) boot 36c70c37…、vk189、_b、configured/high-speed、pstore 0，屏由 On/0 收到 Off/4。F0/F1 各两轮 pulse 已获授权，用户确认失联通知后可现场长按电源。每轮单独放行；190 s 无新生产启动时停线通知，不重发。历史 pulse 不计入配对，timeout 未上机。

### 第一对：同机、单口、不同 RAM UUID

生产 36c70c37 → F1-1（owner 7275）→ 生产 828a3867 → F0-1（owner 6759）。两轮均 gen 3、release -116；F0-1 在 12:13:40 +08:00 请求重启，190 s 无新 NCM，未重发。

两轮都过 observe/normal1/high1、`debug_locks=1`、WLAN held 见证和 `--trace-only`。两个 owner 是各自进程 PID，分别与同轮 token 一致。两轮最后快照均 `role_lost=0`、`DCTL=00f00000`、HLT=1，DEVTEN、DALEPENA、COUNT 为零，UDC not attached。实测 cmdline 按空白切词去掉 F1 唯一新增项后完全相同。两轮 WLAN 都在 T+0 读到原 RAM UUID，T+6/12/18 连接失败，**没有在线快照**；不能据此区分关机成功和阻塞。按 boot UUID、单调时钟和宿主耗时分析，不用设备 RTC 跨轮排序。归档窗口略去含宿主绝对路径的行，原件与实测 cmdline 哈希在各轮 `raw.sha256`。

- F1 [关机历史](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/sample-history.txt)：Plymouth Started 114.209789 s，final 114.545733 s，reboot.service Finished 114.547509 s，reboot.target 114.550167 s，Journal stopped 114.659319 s。无内核重启原行。[采样](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/samples.txt) 共 3454 条，PID 1 为 2674 条，未见 `plymouthd` 写 ttyGS0；PID 1 有一次 `writev console` 为 111.014948 s 的 `D console_lock`，早于 Plymouth Starting，不是 `S wait_woken` 双层等待。[独立跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/trace.txt) 实机与 probe 共存，仅一次 DCTL 写 RS=0；114.658220 s SIGTERM，未覆盖之后的内核关机。
- F0 [重启请求](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/reboot-request.txt)和 [WLAN 窗口](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/sample-live-window.txt)只能证明请求及失联。用户长按后已用[独立读回脚本](../scripts/hs-mux-h2-manual-readback.sh)核对[新生产 UUID](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/manual.txt)。[关机历史](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/sample-history.txt)到 final 105.125614 s，此后 545.577982 s 仍有 18612 条内核日志，无 Plymouth Started、reboot.service Finished、reboot.target 或 Journal stopped。[8189 条样本](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/samples.txt)中，100.550501 s 首见 `plymouthd S wait_woken write ttyGS0 blocking`，165.425545 s 首见 PID 1 `S wait_woken writev console` 和 `redirected_tty_write`。到 237.833221 s 的 72.407676 s 重叠区间，PID 1 280/280、daemon 279/279 条样本均符合相应特征，双层写等待有直接证据，不外推到后续未采样区间。[跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/trace.txt)仅一次 DCTL 写 RS=0，252.448119 s 采集器按时限退出，非 H2 timeout 故障。首次人工读回[漏传 gate 第四参数 c1](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/first-attempt/restored.txt)，保留源文件与隔离锁，补参后同生产 UUID 复核，两份文件与[第一次 SHA](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/first-attempt/hashes.txt)一致才清理，屏 Off/4，锁 free。

### 第二对

[F1-2 窗口](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/window.txt)：生产 ac4675fa → RAM f9d8b18d → 生产 5c8ba5cf。与 F1-1 实测 cmdline 逐字节一致；owner 6549，gen 3，fenced -116，role_lost=0，单次 DCTL 写 RS=0。WLAN T+0 同 UUID，T+2/8/14 不通（归档隐藏 WLAN 地址），无在线快照。37 s 自动回生产，Off/4、pstore 0、锁 free。[采样](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/samples.txt) 3913 条，PID 1 为 2909 条；目标双层等待两类各 0 条。[历史](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/sample-history.txt) Plymouth Started 94.207382 s，final 95.827636 s，reboot.service Finished 95.829653 s，reboot.target 95.831655 s，Journal stopped 95.935602 s；[独立跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/trace.txt) SIGTERM 95.934599 s。无晚期内核重启原行。

[F0-2 窗口](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/window.txt)：生产 5c8ba5cf → RAM 6e4f0080。原始 C1 镜像，实测 cmdline 与 F0-1 逐字节一致；两组仅差 `plymouth.ignore-serial-consoles` 一个词。单口 1-7、port0 device/sink、port1 无伙伴、GPIO29 low，1516/1516 模块文件核验，observe/normal1/high1 均过，后两轮均解除回滚，NCM 同 boot 返回；各阶段 `debug_locks=1`。[WLAN 见证](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/pulse1/wifi.txt) held 与 [fenced](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/pulse1/device/run.txt) 为同一 owner 6682、gen 3；release -116，role_lost=0，DCTL=00f00000，RS=0、HLT=1，DEVTEN、DALEPENA、COUNT 为零，UDC not attached。12:32:56 +08:00 经 wlan0 [仅请求一次重启](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/reboot-request.txt)；[T+0 同 UUID，T+2/8/14 不通](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/sample-live-window.txt)，无在线快照。SSH 返回 0，190 s 内无新 NCM UUID；未重发。

用户长按后落在 BL。第一次恢复检查在 [device-ctl who](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/first-attempt/who.txt) 后退出：BL 中 SSH 不通时该命令即使识别到 fastboot 也返回 1，`set -e` 在发送命令前中止，保留隔离锁。复核[返回码逻辑](../../../device/scripts/device-ctl#L938)后，在 recover 桥锁内同时要求该返回码、fastboot 枚举与序列号、端口 1-7、命令通道和 active=b 一致，才[从 BL 发一次 fbx reboot](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/bootloader.txt)。27 s 是从 BL 命令到新生产 NCM 的时间，不是原 RAM 自动重启耗时。[生产读回](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/manual.txt)核对新 UUID cf3d63cd 后，按旧 RAM UUID 读取[采样](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/sample-readback.txt)与[跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/trace-readback.txt)，核验后清理设备侧源文件。

- [关机历史](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/sample-history.txt)：98.162803 s Plymouth Starting，100.759312 s final，之后至 496.589364 s 只有 13500 条内核日志；没有 Plymouth Started、reboot.service Finished、reboot.target 或 Journal stopped。四轮均有 CLEAN-STOP 标记，不能当作完成重启。
- [6814 条样本](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/samples.txt#L3481)中 PID 1 为 4579 条。98.233878 s 首见 `plymouthd S wait_woken write ttyGS0 blocking`，159.930727 s 首见 PID 1 `S wait_woken writev console` 并有 `redirected_tty_write`。到 232.512170 s 的重叠区间，daemon 275/275、PID 1 276/276 条均符合相应特征，两者均有 `n_tty_write`。这是离散采样的交集，不代表两进程一直阻塞到长按时。
- [独立跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/trace.txt)：87.169661 s 唯一 DCTL 写 RS=0，94.687438 s H2-reboot，之后见 ksys_sync；247.223704 s 按采集时限退出，invalid=partial=0。这不是注入 H2 timeout。

### 四轮证据的边界

两轮 F0 的 PID 1 首次命中分别晚于 final 60.299931 s 和 59.171415 s。两轮 F1 从 final 到 Journal stopped 仅 0.113586 s 和 0.107966 s，均有 final 后的 PID 1 和 daemon 符号栈；没有把 F1 当成等长的 72 s 负对照。四轮在采集覆盖内都仅见一次 DCTL 写 RS=0，未见 F0 独有的 DWC3/PM 关机等待。两轮 F1 的观察器均在 Journal stopped 前收到 SIGTERM，不能据此排除后期内核路径，也不能用新生产 UUID 或 QEMU 串口代替真机 `Restarting system` 原行。

### 实验设计与预设判据

不能把“pulse 后 reboot 未回生产”单独当作 DWC3 根因。本实验固定专用核、单口接线和 fenced 状态，只改变 RAM boot cmdline 是否带 `plymouth.ignore-serial-consoles`。优先尝试 WLAN 在线取证；双链路均断时停止自动操作，人工救援后从生产侧按旧 UUID 读回持久化日志。

最小可证组合是：

| 组 | DWC3 状态 | cmdline | 目的 |
|---|---|---|---|
| C0 | healthy held，正常 release | 原始 C1 | 正常关机基线 |
| C1 | healthy held，正常 release | `+plymouth.ignore-serial-consoles` | 证明 cmdline 变体本身不破坏正常路径（已完成） |
| F0 | `fenced error=-116` | 原始 C1 | 故障反复基线 |
| F1 | `fenced error=-116` | `+plymouth.ignore-serial-consoles` | 关键反事实 |

F0/F1 各至少 **2 次独立 fresh RAM boot**，每次都从生产核重新 RAM boot；不是同一 boot 的重复 reboot。F0 若卡住，禁止再次发送 reboot；先保存证据，再走人工长按/独立复位。若 F0 稳定卡在 `plymouthd → ttyGS0`、随后 PID 1 `writev(/dev/console)`，而 F1 在相同 fenced 状态下均正常进入 `kernel: Restarting system` 并回生产，则可把“断开的串口控制台反压经 Plymouth 重定向拖住 PID 1”提升为**已证实的主要根因**。若 F1 也卡住，或两组栈不同，则该假设被排除或仅是伴因。

### 新增同核 QEMU 跟踪对照：能看到哪一步

[同一 Image 和 initramfs 的 2 轮结果](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/guest.txt) · [guest 文件清单](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/guest-root.sha256.txt)。用 [QEMU 夹具](../scripts/hs-mux-h2-qemu.py) 在独立的临时 ext4 上验证跟踪服务，UDC 数为 0。串口取选行，hvc0 输出为每秒抽取 4 条的离散样本。它们不计入真机 F0/F1。

- **断串口**：[串口](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/disconnected.serial.txt) 9.286728 s 到 final.target，97.350000 s 见 start-post 超时；[进程栈](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/disconnected.samples.txt) 首见 daemon 写 ttyGS0 为 8.194840 s，PID 1 写 console 为 101.499023 s，双层等待重叠约 40.18 s。[跟踪心跳](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/disconnected.trace.txt) 至 142.161447 s，宿主 144 s 截断，无终止行；不能当作进程自行退出。
- **ignore-serial**：[Plymouth Started、reboot.target 和独立串口重启行](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/ignore-serial.serial.txt) 均出现。[服务属性与采样](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/ignore-serial.samples.txt) 中首个 Before 属于 Plymouth，采集器自己的 Before/Conflicts 为空。[采集器](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/ignore-serial.trace.txt) 于 9.914594 s 收到 SIGTERM，10.291687 s 才打印 Restarting system，**相差 377.093 ms**。所以即使部署了所有过滤器，普通用户态观察器也不能覆盖之后的内核关机；trace 没有 device_shutdown 不等于内核未执行它。两份真机正常对照的 journal 也均止于 Journal stopped。严格判据需要额外独立的晚期内核见证；没有就保留“未证实”，不能用 NCM 新 boot 代替那行打印。
- [先导失败](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/pilot.txt)：强停后直接用 debugfs 读到 102.257233 s，回放 ext4 journal 后才到 141.500701 s。新夹具只对临时副本执行 journal_only，保留原盘和[回放前读数](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/disconnected.before-replay.txt)；正式对照回放前末条为 129.785523 s。这个差值是文件系统可见性差异，不是采集器停止的证据。

### 追加 QEMU 探针共存对照

[2/2 同核 guest](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/trace-overlap/result.txt) 从 [probe 脚本](../scripts/hs-mux-h2-lab-device.sh) 抽取事件注册段，先启动原 function tracer，再在另一实例启用全部 34 个 C1 探针。对同一 `ksys_sync` 加入口、返回探针，实调 `sync` 两者均命中；撤掉探针后实例仅剩 `h2_shutdown`，`debug_locks=1`，复位标记前后 function 记录均在。[ignore-serial 事件](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/trace-overlap/ignore-serial.events.txt)和[跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/trace-overlap/ignore-serial.trace.txt)显示 SIGTERM 11.284658 s，重启行 11.677024 s；[断串口事件](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/trace-overlap/disconnected.events.txt)和[跟踪](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/trace-overlap/disconnected.trace.txt)显示心跳至 141.582426 s。两者 UDC 皆 0，未执行 H2 命令，DWC3 实际命中需上机。

## 1. 必须固定的变量

每轮记录并逐项相同：

- 同一 `7.4.0-rc7-h2-c1-1229+` Image、DTB、ramdisk、1516/1516 模块；只改 boot header cmdline。
- 同一 `_b` 槽、同一设备 serial、同一单口 port0 device/sink、port1 无伙伴、同一 GPIO29 状态。
- 同一 `systemd.mask=gpu-devfreq-tune.service` 和 C1 的 QRTR 前置隔离；`debug_locks=1` 才计入样本。
- 同一 WLAN 独立见证链路；进入 fenced 前必须看到 WLAN route= wlan0、NCM 仍 configured，且两个 SSH 会话的 boot ID 与预期相同。
- 每轮从生产核 fresh boot，不能沿用上一轮 RAM boot 的 owner/generation；记录 `boot_id`、generation、镜像 SHA-256、cmdline SHA/全文。
- F0/F1 的故障注入只用既有 `pulse`（`release=-116`）；`timeout1` 暂不混入这个因果配对。

两枚 boot 镜像的 kernel、ramdisk、DTB 必须逐字节相同。当前已生成并验过：

```text
原始 C1 boot-h2.img:
23cbf666b2bf4b63ee2ffe36ccb9c7f1e323d5639de70ec3bc40f7bc07346506

仅追加 plymouth.ignore-serial-consoles:
adb16780b52c1491bc520c2a865aa7d94ff5948acbf79d027182a7b11df031fa
```

## 2. 故障轮的安全编排

### 2.1 进入故障前

1. `dev-lease --mode critical` + 仓库设备桥锁；QEMU/离线 checker 先通过。
2. 生产预检：`device-ctl who`、`_b`、pstore 0、屏态、USB/NCM/WLAN 双链路、无遗留 timer/probe。
3. 仅 RAM boot F0 或 F1；过 `ram` gate、C1 lockdep gate 和 observe/normal1/high1。正常轮成功不是故障轮的替代证据，只是确保本轮状态机基线一致。
4. 在 `pulse` 注入前，通过 WLAN 启动**独立一次性观察器**。观察器不能是 `Before=systemd-reboot.service`、不能有 `Conflicts=`、不能依赖 D-Bus 存活，也不能往 console 写。[编排器](../scripts/hs-mux-h2-lab.sh) 的 C1 故障轮要求 critical 桥锁、`H2_REUSE_VERIFIED=1 H2_SHUTDOWN_SAMPLE=1`。先过 150 s 人工检查点并复核双链路和实测 cmdline，再启动跟踪器和 150 s 采样器，避免在等批准时耗尽采样时长。两对已上机，结果见上。
5. 观察器启动后先记录 `PID 1`、`plymouthd`、`plymouth` 的初始栈，并把日志放根 ext4 `/var/tmp`，每次写入/周期 `fdatasync`。
6. 通过 WLAN 见证 `state=held`，再发 `test-pulse`；只接受 `state=fenced owner=... gen=... error=-116 role_lost=0`、UDC `not attached`、DCTL `RS=0/HLT=1`、`DEVTEN=DALEPENA=COUNT=0`。

### 2.2 触发重启后

1. 用独立 WLAN 执行一次 `sync; systemctl reboot`，保存 SSH 返回值；返回 0 不算重启完成。
2. 由请求开始计 190 s。WLAN、90 s rollback 与 22 min outer 共用按 UUID 创建的 `/run` 原子目录，只有首个占用者可请求 reboot；它们都依赖旧系统，**不是独立救援**。[并行观察](../scripts/hs-mux-h2-live.sh) 每 2 s 轮询 WLAN，变更 UUID 或连续 3 次连接失败即停止这条观察；新 NCM 判定独立运行。
3. 若旧 RAM 仍在线，T+12、T+155 s 分别尝试复制采样和 trace 到 `/run`，同 SSH 命令核对旧 UUID；依次读回、校验头和 SHA-256 后才发布本地回执，另按 UUID 读历史及 dmesg。第二份不是保证完整的尾部。旧版 `read_sample_live || …` 会让 Bash 忽略函数内 `set -e`，模拟 UUID/SHA 不符均曾误写回执；现在逐项显式短路，[夹具](../scripts/hs-mux-h2-live-test.sh) 覆盖 5 个拒收分支。
4. 若出现新 boot：先验证是新生产 boot，随后从生产侧读回旧 RAM 的 `/var/tmp` 日志并按旧 UUID 查询 journal；不能只读当前 boot。
5. 若 WLAN、USB 均消失：停止自动化，保持 `critical` recovery 状态，执行已批准的人工长按/独立复位。人工恢复只用于救援，不能把该轮补记成自动恢复。

## 3. 需要采集的证据

### 用户态采样

现有 `shutdown-sample` 可以保留，但故障轮不能只在正常 restore 后读回。故障轮须在发 reboot 后、仍在旧 RAM 时读回或复制 `/var/tmp/elden-shutdown-<ram>/samples`。至少保留：

- PID 1 从 `systemd` 到 `systemd-shutdow` 的 syscall、wchan、符号栈；
- `plymouthd`/`plymouth` 的 syscall、目标 fd 类别、`ttyGS0` 是否 blocking；
- `final.target` 前后样本，尤其 `writev`/`n_tty_write`/`wait_woken`/`redirected_tty_write`；
- 观察器 unit 的完整 `DefaultDependencies/Before/After/Conflicts`，证明它没有加入关机事务。

### 关机里程碑

按 boot UUID 分开读，不用 `-b -1`、RTC 或“最后看到的宿主 USB 事件”替代：

- `Starting/Started/Failed plymouth-reboot.service`；
- `shutdown.target`、`final.target`；
- `systemd-reboot.service` Finished、`reboot.target`；
- `systemd-shutdown`、`Journal stopped`；
- `kernel: Restarting system`；
- `journal=insufficient`、尾截断和缺失项必须标为证据不足，不能当作挂死。

### 内核路径 trace

原 fault shell 退出时清理自己的 kprobe。[独立 transient 服务](../scripts/hs-mux-h2-shutdown-trace.sh) 在故障前先装 function 过滤器（16 个名字、17 个匹配，含两个同名 qcom_remove）和 DCTL 写事件；[drain](../scripts/hs-mux-h2-shutdown-trace.c) 只记录符号、时间、DCTL/RS、心跳、终止与损失标志，不记录原始地址。与实机 probe 并用在 F1-1 已观测，跨 WLAN 在线快照未证实。以下是所需观测面，不是已取得的证据：

- 独立于 `probe.sh`，在发 `systemctl reboot` 前已启动；
- 追踪 `dwc3_qcom_remove`/`dwc3_core_remove`、`dwc3_h2_debug_exit`、`dwc3_gadget_exit`、`usb_del_gadget`、`gadget_unbind_driver`、`dwc3_gadget_stop`、`pm_runtime_barrier` 及 reboot 关键点；
- 追踪数据持续落盘到 `/var/tmp`，不把 tracefs 最终清理与否当作唯一证据；
- 至少记录是否出现 `device_shutdown`、`kernel_restart_prepare`、`syscore_shutdown`、`machine_restart`/`Restarting system` 的前后边界；
- 如果 trace collector 被终止，必须保存“终止前最后时间戳”和终止原因，不能伪称没有事件。

## 4. 判据

### 支持控制台反压为主要根因

需同时满足：

1. F0 至少 2/2：同样到达 fenced，WLAN 仍能见证；关机到 `final.target` 后长期没有 `systemd-reboot.service Finished`/`Restarting system`，且采样出现稳定的 `plymouthd` 写 `ttyGS0` 阻塞，随后 PID 1 写 `/dev/console`/redirected PTY 的 `n_tty_write → wait_woken`。
2. F1 至少 2/2：同样到达 fenced、同样硬件/模块/独立 WLAN，且不再出现上述写等待；`systemd-reboot.service`、`reboot.target`、`Journal stopped`、`Restarting system` 均出现，自动回生产在既定窗口内完成。
3. F0/F1 的内核 trace 都显示同一 fenced 状态没有越权 `RS=1`，且没有只在 F0 出现的独立 DWC3/PM 锁死证据。
4. C0/C1 均正常，说明 ignore-serial 不是一般性启动/关机破坏因素。

本批第 2 条缺少真机 `Restarting system`，第 3 条仅能判到采集器退出；第 4 条由既有正常对照支持。保留上述严格判据，不外推到双伙伴、物理换路或生产默认配置。

### 反例与证据不足

以下任一项均不能写根因已证实。只有可比较且覆盖充分的反例能用于排除；变量失配、缺栈、日志截断只能判证据不足：

- F1 也稳定卡住，且栈不是 ttyGS0/console write；
- F0/F1 都能回生产，F0 只是偶发一次；
- F0/F1 的 fenced owner/generation、USB 断开时序或 WLAN 见证不一致；
- trace 显示只有 F0 进入了 DWC3/PM shutdown 等待；
- 日志在 `final.target` 前已经不足，无法证明实际阻塞位置。

## 5. 停线条件

- F0 任何一次失去 WLAN 后，不重发 reboot、不自动 `fastboot boot`，等待人工救援；
- 没有经过一次独立复位/人工长按演练，不开放 F0/F1 第二对；
- 不修改生产 cmdline、不刷写 boot/GPT/固件、不开放双伙伴和物理换路；
- 只有 F0/F1 配对判据完成后，才讨论是否把 `plymouth.ignore-serial-consoles` 作为实验默认或修复候选；在此之前只保留 RAM boot 变体。

## 验收命令

```sh
bash -n kernel/usb/scripts/hs-mux-h2-lab.sh
bash kernel/usb/scripts/hs-mux-h2-live-test.sh
python3 kernel/usb/scripts/hs-mux-h2-c1-test.py
(cd kernel/usb/scripts && shellcheck -x hs-mux-h2-{lab,manual-readback}.sh)
a=kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a1-causal-20261230
c=kernel/usb/scripts/hs-mux-h2-c1-check.py
python3 "$c" --trace-only "$a"/a1-f?-pulse?/pulse1
python3 "$c" "$a"/a1-f1-pulse?/pulse1
# 两轮 F0 只验证独立读回及栈，绝不按自动恢复回放
python3 - "$a" <<'PY'
from pathlib import Path
import re, runpy, sys
check = runpy.run_path('kernel/usb/scripts/hs-mux-h2-a1-check.py')
for run in sorted(Path(sys.argv[1]).glob('a1-f?-pulse?')):
    d = run / 'manual' if (run / 'manual').is_dir() else run
    ram, prod = [re.search(r'^boot_id=(.+)$', p.read_text(), re.M)[1]
                 for p in (run / 'ram.txt', d / 'restored.txt')]
    check['fault_files'](d, ram, prod)
    history = (d / 'sample-history.txt').read_text().split('\nboot=')
    assert [h.splitlines()[0] for h in history[1:]] == [ram, prod]
    final = int(re.search(r'^(\d+\.\d{6}) final-target$', history[1], re.M)[1].replace('.', ''))
    data = check['rows'](d / 'samples.txt')
    gs = [int(x[0]) for x in data if x[4:10] == ['plymouthd','S','wait_woken','write','ttyGS0','blocking']
          and 'n_tty_write,' in x[10]]
    pid = [int(x[0]) for x in data if x[2] == '1' and x[5:9] == ['S','wait_woken','writev','console']
           and 'n_tty_write,' in x[10] and 'redirected_tty_write,' in x[10]]
    overlap = max(0, min(gs[-1], pid[-1]) - max(final, gs[0], pid[0])) if gs and pid else 0
    print(run.name, 'GS', len(gs), 'PID1', len(pid), 'overlap_us', overlap)
PY
# 新跑 QEMU：IMAGE 指向已核对的 C1 解压 Image，使用新目录
w=$(mktemp -d device/out/dwc3-h2-c1/trace-pair.XXXXXXXX)
python3 kernel/usb/scripts/hs-mux-h2-qemu.py "$IMAGE" "$w" trace-pair --timeout 144
python3 kernel/usb/scripts/hs-mux-h2-c1-check.py --wlan-control \
  device/out/dwc3-h2-c1/{a1-stack1,a1-ignore-serial-control1}
python3 device/scripts/boot-img-cmdline.py \
  device/out/dwc3-h2-c1/boot-h2-ignore-serial.img --verify
```
