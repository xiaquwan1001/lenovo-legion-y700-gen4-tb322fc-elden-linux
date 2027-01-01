# H2-C1 B6：无公共总线，真实 udevd 的激活时刻能否读到？（2027-01-01）

**3/3 个独立 QEMU 客体取得同一调用内的激活前、后样；2/2 个迟到客体只能回读；1/1 个 B5 缺包对照仍报 `NoSuchUnit`。** UFS2 Image、systemd/udev 263-1 arm64；目标是原包 `systemd-udevd.service`，不是同名替身。只验证了[早期见证设计](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口)中的**客体只读采样**。未上机、未部署；真机回退轮是否越过 journal 尾部、复位原因和跨启动留存均未证实。

## 读到的是什么

下表单位均为客体单调 µs。事件是 PID 1 的 `ActiveEnterTimestampMonotonic`，不是 `ExecMainStartTimestampMonotonic`、串口的 Started 行或观察器醒来时刻。每次属性读取用 `CLOCK_MONOTONIC` 包围。前样取同一非零调用 ID 下最后一笔 `activating/start`（事件值 0），后样取两笔 `active/running`。时间只在同一行内比较。

| 证据 / MainPID | ExecMainStart | 前样结束 | 事件 | 首个后样开始 | 复读开始 | 首后样晚于事件 |
|---|---:|---:|---:|---:|---:|---:|
| [普通 1](artifacts/h2-c1-early-udevd-20270101/run1.txt) / 123 | 10,528,947 | 11,649,058 | 11,662,702 | 11,900,301 | 12,168,528 | 237,599 |
| [普通 2](artifacts/h2-c1-early-udevd-20270101/run2.txt) / 124 | 10,459,150 | 11,539,894 | 11,625,171 | 11,791,083 | 12,053,055 | 165,912 |
| [普通 3](artifacts/h2-c1-early-udevd-20270101/run3.txt) / 124 | 10,025,597 | 11,103,388 | 11,201,557 | 11,354,322 | 11,619,641 | 152,765 |
| [迟到 1](artifacts/h2-c1-early-udevd-20270101/late.txt) / 123 | 10,391,497 | 无 | 11,565,107 | 13,509,776 | 13,770,997 | 1,944,669 |
| [迟到 2](artifacts/h2-c1-early-udevd-20270101/late2.txt) / 123 | 10,060,661 | 无 | 11,285,842 | 13,144,844 | 13,405,250 | 1,859,002 |

- 5 个客体的 boot ID、目标 `InvocationID` 各不相同。普通轮先有 16/15/16 个 `inactive/dead` 样本（无调用，不作前样），随后各有 5 个前样和 2 个后样。每轮有效样本首尾 ID 同值，`NRestarts=0`，两后样事件、PID、启动时刻相同。普通轮严格满足 `前样结束 < 事件 < 首后样开始`。迟到轮只让查询器在查目标前睡 7 s，首样已 active，不能补作前沿。间隔包含主动等待，不是接口延迟。
- 5/5 次 `GetUnit` 的 `FragmentPath` 均在 `/usr/lib/systemd/system/`，`Type=notify-reload`，`DropInPaths` 只有原包 `systemd-udevd.service.d/syscall-architecture.conf`。每次后样均核 `/proc/<MainPID>/exe` 指向 `/usr/bin/udevadm`，且与原包入口 `/usr/lib/systemd/systemd-udevd` 所指文件的设备号和 inode 相同。两 socket 的原单元均 `active/running`，`/run/udev/io.systemd.Udev` 是 socket。客体采样后复核 12/12 文件 SHA-256，含可执行文件及链接所指内容、单元、drop-in、两 socket 和库；这不证明每个可选库均实际载入或冷插拔已完成。
- [B5 默认复跑](artifacts/h2-c1-early-udevd-20270101/control.txt)的目标 `GetUnit` 报 `org.freedesktop.systemd1.NoSuchUnit`，`b5-control.service` 正常；反过来，5 个 B6 客体均对该对照服务报 `NoSuchUnit`。此错误只说明查询时未加载。没有改写 [B5 初版证据](h2-c1-early-unit-20270101.md)。

## 输入、启动和边界

[离线组装](../scripts/h2_early_unit_udevd.py)复用 [B5 构建与 QEMU 参数](../scripts/h2_early_unit.py)。[共用输入及完整摘要](artifacts/h2-c1-early-udevd-20270101/inputs.txt)是各次 B6 输出相同的前 32 行。Image `0d62a2a8…`、A1 cpio `03e8173c…`，PID 1、executor、core、shared、libsystemd、libudev 六个 ELF 与固定 deb 逐字节一致。新增本地 [udev 263-1](https://deb.debian.org/debian/pool/main/s/systemd/udev_263-1_arm64.deb) 和 [libkmod2 34.4-1](https://deb.debian.org/debian/pool/main/k/kmod/libkmod2_34.4-1_arm64.deb)，核摘要后只在临时目录 `dpkg-deb -x`。派发方提供的签名核验链为 [sid InRelease](https://snapshot.debian.org/archive/debian/20261230T000000Z/dists/sid/InRelease) `fe7cabb3f1fc60b6880e020e2c6277b5a68f7c0ed40cae12058d7726dfb736a2` → [arm64 Packages.xz](https://snapshot.debian.org/archive/debian/20261230T000000Z/dists/sid/main/binary-arm64/Packages.xz) `4779ee787f2fc8e3e75939bcda4372d9810d5a5afbfb24ec90548f5a4437db17`；本次不联网重取。`libkmod.so.2` 的 `libcrypto.so.3` 及后者的 `libz.so.1`、`libzstd.so.1` 来自 A1 同一 arm64-sid sysroot，另固定三份 SHA，不称整根同一快照。开发头同 B5，链接运行均为核过的 263-1。

[客体切根](../scripts/h2_early_unit.sh)沿用 B5 的 tmpfs 和 `mount --move`，5/5 轮 `/run` 前后均 `30:1`。B6 的临时 `b5.target` 只 Wants `sysinit.target sockets.target b5-observe.service`。前两者取自原 systemd 包，服务与 socket 由 udev 包原有 `.wants` 链接引入，保留原触发、凭据、规则和 drop-in。观察单元无目标依赖、顺序边或钩子。不等同于完整 Debian 开机图，不测用户态全量依赖、真机 `/run` 移交或真实 UFS。

[共用查询器](../scripts/h2_early_unit.c)用客体 root 直连 `/run/systemd/private`，`SO_PEERCRED` 为 PID 1、UID 0，前后无 `/run/dbus/system_bus_socket`。共用行仍标 `B5`；[目标分支](../scripts/h2_early_unit_udevd.h)只做 `GetUnit` 和属性 Get，不调用 Load/Start/Subscribe，不连公共总线。方法限 1 s，查询器总限 10 s，最多 32 样、样间睡 250 ms，观察单元限 12 s，宿主限 60 s。多次 Get 并非原子快照，`NRestarts` 也不能单独排除人工重启。只认采样所见的同调用区间，不声称捕获了通知瞬间或排除之前/之后所有事件。

`-nodefaults -nic none`，无盘、无共享目录或透传。各证据先列 PL011 选行，再列 hvc0，不合并通道推断时序。采样结束后夹具强制关机，无跨复位写入。不把本轮时间与真机的 8.628183 s 相减，不覆盖 journal flush、SSH、panic 或独立复位见证，不改变 A4.C/F 判据。

## 独立复核

父会话按下方步骤另跑 6 个客体，不并入上表。普通 3/3、迟到仅回读 2/2、B5 缺包对照 1/1；三种 initrd 各与原测同摘要，两组共 12 个 boot ID、12 个有效调用 ID 各不重复。复核 Debian `InRelease` 两份签名及 arm64 索引，systemd、libsystemd-shared、libsystemd0、libudev1、udev、libkmod2 六包大小与 SHA-256 均匹配。另将上表 5 份记录和 3 份先导分别交给宿主普通、迟到两种判据，5 份只通过各自模式，3 份先导均拒收。

[复跑普通第 3 轮](artifacts/h2-c1-early-udevd-20270101/review-first-id.txt)重现了先导 3 的首次 ID 分配：`[9,684,002, 9,772,821]` µs 这笔虽已读到 `activating/start`，首尾 ID 不同，查询器将它丢弃。其后同一非零 ID 下另有 4 笔前样、2 笔后样，最后前样结束、激活事件和首个后样开始依次为 `10,816,777 < 10,898,754 < 11,067,696` µs。

## 三次先导拒收与复跑

三次先导均非正式样本，保留失败选行；`qemu_rc=0` 只表示客体关机，不能替代观察门。

1. [先导 1](artifacts/h2-c1-early-udevd-20270101/pilot.txt)：首个 `InvocationID` 未过 B5 固定 16 B 门。后续将空 `ay` 映为全零占位，不作为有效调用；异常非零长度仍拒收。
2. [先导 2](artifacts/h2-c1-early-udevd-20270101/pilot2.txt)：事件 10,484,757 落在 `[10,484,553, 10,503,493]` 内，不能作后样。现在丢弃跨事件样本，后续两笔必须都在该事件之后且事件同值。
3. [先导 3](artifacts/h2-c1-early-udevd-20270101/pilot3.txt)：一笔读数首 ID 为空、尾 ID 已非零。现在只允许在首个非零 ID 分配时丢弃这一笔并锁定尾 ID，不当作前样；已绑定后再变更、重启计数非零、超时或证据不齐均拒收。

从 `kernel/usb` 执行。需 B5 的本地输入和 `device/out/h2-b6-inputs/` 两包；缺失即停。只在宿主调用 Python，不直接执行客体脚本。环境：QEMU 10.2.1、aarch64-linux-gnu-gcc 15.2.0、GNU cpio 2.15、Python 3.14.4。

```bash
set -euo pipefail
s=../../forensic/scripts
shellcheck -s sh "$s/h2_early_unit.sh"
python3 -B "$s/h2_early_unit.py"
for n in 1 2 3; do python3 -B "$s/h2_early_unit_udevd.py"; done
for n in 1 2; do python3 -B "$s/h2_early_unit_udevd.py" --late; done
```

B5 应报缺失并以 `API-only complete` 结束；普通轮（本次 initrd `125da45a…`）须 `same-invocation-bracket`；迟到轮（`32da2e98…`）须恰有两个 active 样本且 `readback-only`。B6 还须 `B6 complete public=absent`、Python 退出 0。宿主收紧普通/迟到分流后，以相同摘要各复跑一轮（普通 3、迟到 2，已计入表内）；对 8 份 B6 记录按两种模式分别复核，5 份只过对应模式，3 份先导两种均拒收。
