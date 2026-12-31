# H2-C1 A3.4：systemd/Plymouth 与晚期块见证配对（2026-12-31）

**QEMU 3/3 符合预期，3/3 独立 ARM，2/2 重启的 52 B LINE 与 PL011 原行一致且 QMP 报 `guest-reset`。** 断串口基线 1/1 在连续 45 个快照中同时看到两类写等待，截止时扇区仍逐字节等于该轮 ARM，PL011 无重启原行。**未上机、未部署；真机 H2-C1 根因未证实。**

## 同核、同 guest，顺序执行

| 轮次与见证 | ARM end；boot / challenge 前 8 位 | systemd 与独立 PL011 | 首扇区读回；QMP |
|---|---|---|---|
| 1 [ignore-serial](artifacts/h2-c1-a3-ufs-pair/ignore-serial.json) | 318；`0f4353b0` / `fbc82d4a` | `plymouth-reboot.service` Starting → Started；`systemd-reboot.service` Finished，`reboot.target` reached，`systemd-shutdown[1]: Rebooting.`；原行时间 6.982192 s | LINE `[351,352)`，seq 351，253712 ns，CRC `02701938`；`guest-reset`，rc 0 |
| 2 [disconnected](artifacts/h2-c1-a3-ufs-pair/disconnected.json) | 318；`373e23de` / `93efaf0e` | Plymouth Starting，6.616649 s 到 `final.target`，94.628720 s 报 `start-post operation timed out`，无 Started、无 reboot service Finished、无 `Restarting system` | 512 B ARM 不变，无 LINE；无 SHUTDOWN/RESET，宿主 144 s 截止，rc −9 |
| 3 [nosplash](artifacts/h2-c1-a3-ufs-pair/nosplash.json) | 319；`5f43ca3e` / `8377ed1c` | `ConditionKernelCommandLine=!nosplash` 不满足，明确跳过 Plymouth；reboot service Finished → reboot.target → Rebooting；原行时间 6.778761 s | LINE `[347,348)`，seq 347，264032 ns，CRC `39f3863f`；`guest-reset`，rc 0 |

两个正向读数按轮次 1、3 排列（各含末尾 LF；只对 PL011 做 CRLF → LF，串口由 `console_msg_format=syslog` 自带 `<0>`，没有人工补前缀）：

```text
<0>[    6.982192][    T1] reboot: Restarting system
<0>[    6.778761][    T1] reboot: Restarting system
```

**断串口不是仅凭超时判定。** 三轮 hvc0 都报 `A1 consoles=ttyAMA0 ttyGS0 tty0`、`udc_count=0` 和匹配的 sampler boot ID。第 2 轮 `plymouthd`（PID 123）在 5.517684–142.124703 s 有 181 个不同起始时间的 `S wait_woken write ttyGS0 blocking` 样本，栈含 `n_tty_write` / `__arm64_sys_write`；PID 1 在 96.793514–142.122104 s 有 89 个 `systemd S wait_woken writev console` 样本，栈含 `n_tty_write` / `redirected_tty_write` / `__arm64_sys_writev`。按 `A1 snapshot` 分组，#91–135 每组均有二者，各取组内最后一次，PID 1 相邻组最大间隔 1.039358 s。[快照时间与对照栈](artifacts/h2-c1-a3-ufs-pair/snapshots.txt)另列第 1 轮 `plymouthd` 实测 `epoll_pwait`（ttyGS0 absent）、第 3 轮无 `plymouthd` 样本；两轮均未采到上述写等待。样本是离散观测，`console` 是 syscall fd 标签，不能据此认定实际最终输出端或推断无限等待。

## 见证与输入

- [runner](../scripts/h2-ufs-pair-qemu.py) 复用 [A1 builder](../../kernel/usb/scripts/hs-mux-h2-qemu.py) 的真实 arm64 systemd 263-1、Plymouth 26.134.222-3、[sampler](../scripts/shutdown-sample.c)、ACM 无 UDC、2 s 并行服务及 `systemctl ... start reboot.target`，不是最小 PID 1。只追加 fixture 和观察模块的 cpio；三个 guest 共用同一份追加后的 initramfs。命令行除独立 challenge 外，仅第 1 轮多 `plymouth.ignore-serial-consoles`，第 3 轮多 `nosplash`。
- [A2 报告](../../kernel/usb/reports/dwc3-v19-h2-c1-a2-routes-20261231.md)的只读 Image SHA-256 `2bfa6a63203cbcef6270100ea48c2d80b3c03185cdb57a4bbe5989a62d433525`、[模块](../../kernel/general/drafts/h2-ufs-late/h2_blk_late.c) `.ko` `8d2414bd668efc8a2fd462b9bbd2e2cffc3dfad413f0cc49205b30c4f207a563` 均核对一致。新建 A1 cpio `095cb8ace694b101749e6053c9785811028ca43318b5fe699b42561684b21d98`，实际共用 guest `0e38cae29644ce383c92199edcc11385736fb5a65391079f9f16add0bc7ebb92`；[输入清单](artifacts/h2-c1-a3-ufs-pair/inputs.json)含脚本、包、关键 ELF、unit 与 QEMU 版本。重建时 cpio 元数据可变，不把本次 guest 哈希当跨构建常数。
- 每轮新建 1 MiB raw 普通文件，virtio-blk 独占，初始首扇区含哨兵。guest 读取 RAM boot UUID，加载模块写 ARM，PL011 发 UUID、模块哈希、FDT 哈希和命令行。宿主核对身份、命令行及独立磁盘 ARM 后才发 `ok`；guest 必须读到 ACK 才能发同 UUID 的 `H2-GO` 并启动采样及重启。宿主单调时间 `start_ns < arm_ns < ack_ns < stop_ns`，与 guest 的采样时钟分开。每轮 JSON 含完整虚拟 UUID/challenge、前后 512 B 十六进制扇区、原始流及 raw 哈希、PL011 摘录与栈；无宿主标识或真实设备数据。
- v1 帧校验类型、身份、CRC32、长度和补零。LINE 要求 `floor ≥ ARM.end`、`1 ≤ end−floor ≤ 16`、`seq=end−1`、`scan_ns < 5000000`，且精确匹配唯一 PL011 T1 末行；不放宽到生产者上限。最后核对其余磁盘全零。断串口还要求每类等待的 PID 各自不变、每类至少 15 个不同时间点、GS 先出现且首末跨度 >90 s、两者时间范围重叠 ≥20 s，且无复位。**宿主截止、ARM 不变或串口静默中任何一项单独都不算通过。**
- 附加离线核验：本次临时原始流与扇区重放 `check()` 3/3 和导出的 JSON 一致；内存变异 9/9 被拒（损坏 CRC、他轮 ARM、他轮 LINE、改 PL011 时间、缺 GO、缺 QMP reset、分别去掉两类等待、断串口终扇区被替换）。只保留小型文本见证，不归档完整原始流、cpio、软件包或 raw。

## 复跑

从仓根进入任务目录。沿用 A1 的 arm64 sysroot、musl 交叉编译器、BusyBox 来源与固定哈希官方包，另需 `qemu-system-aarch64`、`cpio`、`dpkg-deb`、`readelf`、`curl` 和 Python 3.11+。只在宿主构建时由 A1 获取校验包；VM `-nic none`，不接宿主块设备。下面会在独立临时目录留存完整运行材料，先检查 `matrix/evidence/`，不覆盖本报告证据。

```sh
set -eu
cd kernel/usb
w=$(mktemp -d)
export TMPDIR="$w"
image=../../device/out/h2-ufs-late/k/arch/arm64/boot/Image
python3 -B scripts/hs-mux-h2-qemu.py "$image" "$w/guest" build
python3 -B ../../forensic/scripts/h2-ufs-pair-qemu.py "$w/guest" "$w/matrix"
```

预期依次 `PASS ignore-serial`、`PASS disconnected`、`PASS nosplash`；`snapshots.txt` 是本轮对 hvc0 另作的分组摘录。每臂仅 1 次。virtio-blk 是存储替身，不验证物理 UFS 关机或跨硬复位持久性；无 UDC 不模拟真实 DWC3、NCM 或 fenced 触发。结果只表明该 guest 中能把两类等待与未见晚期原行配对，并用另两臂验证通路，不能倒填为真机故障原行或改判父项。
