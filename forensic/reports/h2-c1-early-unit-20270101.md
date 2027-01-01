# H2-C1 B5：没有公共总线时，PID 1 能否给出服务激活时刻？

**2/2 个独立 QEMU 客体读到临时单元的激活时刻；0/2 读到真实 `systemd-udevd.service`。** 同一 UFS2 Image、同一临时 initrd、systemd 263-1。客体 root 经 `/run/systemd/private` 直连 PID 1，第一次读到 active 时已比事件晚 1.19 s、1.17 s。**这是 API 对照，不是 udevd 里程碑。** [早期见证设计](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口)的目标服务、真机移交与跨启动留存均未证实。未上机、未部署。

## 原始否决与对照

[A1 六包及客体清单](artifacts/h2-c1-early-unit-20270101/inputs.txt)均不含 `udevadm`、`systemd-udevd`、`systemd-udevd.service` 或两种常用公共总线守护进程；`libudev1` 不是守护进程。不补下载、不混入其他根的旧版 udev、不创建同名单元。两次 `Manager.GetUnit` 原文相同：

```text
B5 GetUnit systemd-udevd.service rc=-2 org.freedesktop.systemd1.NoSuchUnit: Unit systemd-udevd.service not loaded.
```

该错误只说明查询时未加载，不单凭它推断包缺失或真机没启动。正例另用 `b5-control.service`（oneshot，睡 2 s，`RemainAfterExit=yes`）。前样是 `activating/start`，已有非零 `InvocationID`，但 `ActiveEnterTimestampMonotonic=0`，不能记作 active。两次后样均为 `active/exited`，读到同一非零事件值。

| 证据（单位 µs） | 前样结束 | PID 1 属性值 | 首个后样开始 | 后样开始 − 事件 | 复读开始 |
|---|---:|---:|---:|---:|---:|
| [客体 1](artifacts/h2-c1-early-unit-20270101/run1.txt) | 5,779,920 | 7,592,975 | 8,781,490 | 1,188,515 | 9,045,116 |
| [客体 2](artifacts/h2-c1-early-unit-20270101/run2.txt) | 6,250,614 | 8,080,786 | 9,251,863 | 1,171,077 | 9,517,816 |

两轮 guest boot ID、调用 ID 各不相同。每轮 3 个采样区间由客体 `CLOCK_MONOTONIC` 包围属性读取；每次前后各取一次调用 ID，本轮 6 读同值，`NRestarts=0`。只取 `前样结束 < 事件 < 首个后样开始` 且后样两读相等；不是把采样、PID 1 的 Finished 打印或宿主收包时刻当事件。间隔由夹具主动睡眠造成，不是接口延迟。多次 Get 不是原子快照，`NRestarts` 也不涵盖所有人工重启；首样已 active、读跨调用或超时都不能据此证明首次前沿。

## 隔离和复跑

- [构建与运行](../scripts/h2_early_unit.py)复用 [A1 包摘要和辅助函数](../../kernel/usb/scripts/hs-mux-h2-qemu.py)及 [UFS2 摘要校验](../../kernel/usb/scripts/h2_ufs_bundle.py)。只读 `device/out/h2-ufs-late-v2/acm-check-keep-ignore/base/` 和 UFS2 构建树，不调用可能下载的 A1 `build()`。Image `0d62a2a8…` 与封包内核解压一致；A1 cpio `03e8173c…` 中 PID 1、core、shared、libsystemd 四个 ELF 与 263-1 deb 逐字节一致。交叉编译只取 arm64-sid 的 262.2-1 开发头，链接及运行均用核过的 263-1 `libsystemd.so.0`。两轮临时 initrd `91d098f0…`。完整 SHA-256 和 QEMU argv 见各轮开头。
- [客体 /init](../scripts/h2_early_unit.sh)先在 tmpfs `/run` 放入查询器、脚本和单元，`mount --move` 后实际执行 BusyBox `switch_root` 到另一 tmpfs。两轮 `/run` 切根前后 `dev:inode=30:1`，PID 1 返回两个服务的 `FragmentPath=/run/systemd/system/…`。临时 `b5.target` 同时 Wants 两者，均 `DefaultDependencies=no`，相互不加 Before/After 或钩子。此处显式选测试 target，不是发行版正常启动图，未执行真实盘根 `/init`。
- [查询器](../scripts/h2_early_unit.c)只对固定名称做 `GetUnit` 和属性 Get，无 LoadUnit、启动、订阅或公共总线回退；`SO_PEERCRED` 为 PID 1、UID 0。前后均无 `/run/dbus/system_bus_socket`。单次方法限 1 s，查询器总限 10 s，观察单元限 12 s，宿主 QEMU 限 60 s。root 权限下的只读调用不等于接口本身只读，也不证明非 root 可读。
- `-nodefaults -nic none`，无盘、无目录共享或外设透传。镜像副本、叠加 initrd 和串口文件仅在临时目录内；证据先列 PL011 选行，再列 hvc0 输出，不按跨通道顺序推断时序。查询退出后由客体夹具强制关机，不测关机路径。没有 ext4 写入、pstore、跨复位读回或真机时基对齐，不改变 A4.C/F 和既有判据。

从 `kernel/usb` 执行；本次 QEMU 10.2.1、aarch64-linux-gnu-gcc 15.2.0、GNU cpio 2.15、Python 3.14.4。缺本地输入即停止；只在宿主运行 Python 入口，不单独执行客体脚本。

```bash
set -euo pipefail
shellcheck -s sh ../../forensic/scripts/h2_early_unit.sh
for round in 1 2; do python3 -B ../../forensic/scripts/h2_early_unit.py; done
```

每轮须出现目标 `NoSuchUnit`、三行对照采样、`B5 API-only complete public=absent` 且脚本退出 0。时间和 ID 不固定。[先导选行](artifacts/h2-c1-early-unit-20270101/pilot.txt)另存原始否决；当时命令中 Image 路径按仓根显示，尚未固定开发头目录、记录客体 UUID 和增加四 ELF 对照，叠加层不同，不计入 2/2。下一步若继续，先取得同版 udev 包和相应 socket 单元，在隔离客体单独验证真实服务；本项不足以选择 ext4 落盘方案。
