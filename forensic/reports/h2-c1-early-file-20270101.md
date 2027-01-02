# H2-C1 B7：udevd 激活记录能否跨客体按名读回（2027-01-01）

**2/2 普通轮读回完整的同调用前后样；1/1 迟到轮只读到认领，没有事件；3/3 第二次启动拒绝续写。** 首批共 17 次 QEMU 启动，另两批各 12 次复跑结果相同。证明的是写者正常卸载后，另一个客体能从独立 ext4 文件读回同一轮的记录。**不是**突断留存、真机 UFS 或 vk189 读回。[C1 回退](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-boot-evidence-20270101.md)是否越过 8.628183 s、何时和为何复位仍未解。未上机、未部署，不计入 [A4.C/F](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核)。

## 首批 3 份独立文件

时间为写者客体的单调 µs。事件取 PID 1 的 `ActiveEnterTimestampMonotonic`，不取采样、写入或串口时刻。两次只读启动之间插入一次同 initrd 的复用尝试。表中摘要只用于定位，判据用完整 768 B。

| 选行与 hvc0 原文 | 写者 boot ID 前缀 | 前样结束 | 事件 | 两笔后样开始 | 末槽写入 / fdatasync 耗时 | 两次文件 SHA-256 前缀 |
|---|---|---:|---:|---:|---:|---|
| [普通 1，7 次启动](artifacts/h2-c1-early-file-20270101/run1.txt) | `1fb6e3d2` | 10,761,892 | 11,021,792 | 11,287,082 / 11,547,766 | 489 / 22,623 | `cfb11fa518b5` |
| [普通 2，5 次启动](artifacts/h2-c1-early-file-20270101/run2.txt) | `09a1cb2e` | 12,091,503 | 12,153,702 | 12,342,873 / 12,611,122 | 384 / 13,109 | `8ebdc1803791` |
| [迟到，5 次启动](artifacts/h2-c1-early-file-20270101/late.txt) | `ac4f67f2` | 无 | 12,815,478 | 14,328,574 / 14,595,108 | 不写事件、不调用 | `98081b3d51ec` |

- [普通 1 第 48–53 行](artifacts/h2-c1-early-file-20270101/run1.txt#L48)出现 `activating/running`，一组属性 Get 跨过事件，`11,012,559 ≤ 11,021,792 ≤ 11,035,718`。客体丢弃这笔；宿主只在紧随 `discard event-in-sample`、两端同调用、时间包围同一事件、位于有效前后样之间时跳过一次。不能把最后三条样本机械地当作前样和两个后样。
- 6/6 次正常只读均按名读到预期字节，且整盘摘要各自前后相同。**复用是读写挂载**：3/3 次因非空拒绝再认领，随后文件不变，但整盘摘要均改变，不能称零盘写。迟到对照仅在查询前睡 7 s，事件时间只来自串口，末槽全零。它也能拒绝复用，说明无需依赖末槽判断认领。
- [普通 1 末两次](artifacts/h2-c1-early-file-20270101/run1.txt#L120)分别让读者期待另一 FS UUID、在独立副本把 inode 长度改成 767 B。均有对应拒收原文，无槽输出，块只读，前后整盘摘要一致；不是模拟真实短写或断电。只看 `qemu_rc=0` 会误收。

## 记录与验收

[宿主](../scripts/h2_early_file.py)沿用 [B6 同一组输入](artifacts/h2-c1-early-udevd-20270101/inputs.txt)（三份原文均省略相同的前 32 行）、[UFS2 Image、systemd/udev 263-1 和私有接口](h2-c1-early-udevd-20270101.md)。无网络、共享目录、宿主挂载或设备透传。每轮新建临时 32 MiB 普通文件，4 KiB 块 ext4，作为唯一 virtio-blk 盘。客体系统根仍是内存，见证文件在独立挂载的 `vda` 上，不是 `/run` 的 tmpfs 内容。每次启动是独立 QEMU 进程，PL011 选行和 hvc0 分段打印，不按行间位置对齐时钟。

1. 宿主在第一启动前生成独立 challenge 和 FS UUID，锁定 Image 摘要与命令行。每次客体均核 `linux,dummy-virt`、UTS、`/proc/cmdline`（含 LF）摘要、实际挂载类型/只读位、`FS_IOC_GETFSUUID` 和设备号。Image 由宿主校验，不声称客体自检了运行中的 Image。[准备端](../scripts/h2_early_file.sh)在独立目录独占创建 `b7/round`，预分配，写准备启动 ID，分别 `fsync` 文件、父目录、文件系统根，卸载。宿主保留准备 ID；不用读回的槽自证归属。
2. [写者](../scripts/h2_early_file.h)核目录和单链接普通文件的属主、权限、长度、分配及非阻塞排他锁，核首槽与两个零槽。一次 `pwrite` 认领写者 boot ID；[观察器](../scripts/h2_early_unit_udevd.h)核同一次调用、未重启、实进程、两 socket 和两笔后样。只有有效前样才写最后一槽并 `fdatasync` 一次，记录返回时间，再关闭、卸载。写入耗时包含计算 CRC；同步回执在 hvc0，不在末槽中。迟到只卸载，不把卸载后的可见性当认领独立同步成功。
3. [读者](../scripts/h2_early_file.sh)用 QEMU `readonly=on` 加 `ro,noload`，不启动 systemd、不回放 ext4 日志。宿主依据预期、准备及写者控制台原文独立生成三个槽，核不同启动 ID、顺序、读回长度和全部字节。只核用于落盘的前后样和可选的跨事件样；全流另见 [B8](h2-c1-early-samples-20270101.md)。不接受孤立末槽、不从别轮补齐。迟到模式只接收末槽全零，不计激活正证。

**B7v1 仅限夹具。** 每槽 256 B，小端，序号 0/1/2 分别为准备、认领、激活。`<4sHH16s16s32s32s16s32s16s8QI16sI` 依次为 magic、长度、序号、challenge、FS UUID、Image/实参 SHA-256、该槽 boot ID、前一整槽 SHA-256、调用 ID、8 个时间（进程启动、前样始末、事件、两后样开始、两后样结束）、MainPID、16 B 保留、前 252 B 的 CRC32。无关字段清零。校验只防错归和损坏，不防伪造或整套宿主预期与记录同时被替换。三槽共块，认领和事件共用一次同步，正常卸载还会回写；不能从读回推出卸载前的持久化时刻，详见 [B9 共块和重开视图](h2-c1-early-ext4-20270101.md)。

## B7.HW 后续上机

**停止 B17 路线。** [B18 生产只读实测](h2-c1-early-cache-device-20270102.md)一窗两笔均只有 LU EUI，合格 NAA 为 0。不可据离线结果排 RAM、重扫或改用其他字段；只有另案核实独立预期和目标机可满足的判据后才重审（[踩坑 #980](../pitfalls/sessions/980-b17-device-first.md)）。

**P1 草稿 `t-20270101-906553`，RAM 诊断 0 次，未上机、未部署。** 只立项，不自动派发。目标是单口 `_b` 的 UFS2 临时 RAM 健康诊断正常返回生产后，在同机同一根 ext4 上按名读回该轮 udevd 激活记录。与 [A4.C 健康配对及 A4.F 故障轮](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核)分开，不重开 STOP，不改生产或写裸分区。

- **入场前**：按[最小实验](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口)另审真机专用临时观察器、单次消费账和扰动预算。无观察器、只采、采写分轮核准，不批跑。QEMU 的 `/dev/vda`、制盘、改 inode 和强制关机入口绝不上机。[中止对照](h2-c1-early-cut-20270101.md)中跳过同步的 2/2 轮恢复后只剩准备槽；宿主须在发出启动前持久记账，空槽、失联或缺回执均不得重发同轮计划。
- **每轮**：先核[上机边界](../../device/reports/unattended-device-decision-20261231.md)、同包全链 4/4、完整模块、现场长按或已演练独立复位窗口。取得 critical 租约及桥锁后核 `device-ctl who`、同机 GPT 双表与覆盖对象备份、回滚读回、NCM/WLAN 双链路和槽闸。仅一次 WLAN 普通重启，190 s 内新生产 UUID 自动返回；任一异常即停、保全，不以人工恢复计通过。
- **验收**：绑定前生产、RAM、新生产三个完整 UUID、同机同根、challenge、UTS、镜像及实参摘要；采写轮核同调用前后样、同步回执、生产端只读封存的完整记录链和独立复算，再核恢复、清场及释放。迟到、错轮、截断、重放或超预算不计通过。只在同轮同一时基且留足分辨率余量时比较 journal 尾，不据此断言复位原因或突断留存。

**2027-01-02 离线复核：普通和优化模式各 53/53，能归属到同一实际根的三阶段真机记录仍为 0 组。** 分别用 `python3 -B` 和 `python3 -OB` 运行 [B11 时基](../scripts/test-h2-early-clock.py) 7 项、[B12 单次消费](../scripts/test-h2-early-ledger.py) 11 项、[B13 切根交接](../scripts/test-h2-early-handoff.py) 6 项、[B14 实际根](../scripts/test-h2-early-root.py) 11 项、[B15 挂载连续性](../scripts/test-h2-early-mount.py) 5 项、[B16 父 LUN](../scripts/test-h2-early-lun.py) 6 项、[B17 缓存标识](../scripts/test-h2-early-vpd.py) 7 项。单次账丢失或回滚即停；三次启动逐轮核挂载树、根与文件 fd、分区及父 LUN。[只读客体 2/2 卸载再挂仍见原编号](h2-c1-early-root-20270101.md#b15-只读-ext4-切根对照)，切根前后还要核同启动内的唯一挂载 ID 和 PID 1 挂载命名空间，不从旧快照反推。仅同名、同 UUID 或三份内部自洽的回执[不能代替独立外部预期](h2-c1-early-root-20270101.md#仅作文本核对)。[双 LUN 对照](h2-c1-early-root-20270101.md#b16-双-lun-只读对照)中，换 LUN 或存储标识 4/4 拒收，同位同标识的副本 2/2 不可辨。设备号和 diskseq 只在同次核对；[14 个只读客体](h2-c1-early-root-20270101.md#b17-缓存-vpd-与主动查询)的 28 个缓存检查区间未新增控制器命令，但 6 次主动读 UFS 序列显示串各多 2 条查询。只考虑有独立预期的 LU 缓存标识；本批生产根不满足 B17，另缺扰动预算、专用观察器、现场救援条件及分轮核准。

## 复核与复跑

- [复跑选行](artifacts/h2-c1-early-file-20270101/review.txt)：收紧宿主迟到、槽顺序后重跑普通带负例及迟到各一组；[最后两组](artifacts/h2-c1-early-file-20270101/review.txt#L65)再加盘面检查。仅这两组在各读写客体退出后实查主超级块 6/6：UUID、4 KiB、有日志、`state=1`、无恢复位、无 orphan-present、`last_orphan=0`、`error_count=0`。这不是 fsck，不补作首批盘面证据。所有组均无突断，不排除宿主缓存。
- [无盘回归 3/3](artifacts/h2-c1-early-file-20270101/controls.txt)：B5 缺包、B6 普通和迟到各自 initrd SHA-256 与原测相同。与上述 41 次 B7 启动合计 44 个不同 boot ID；不含先导。交叉链接初次只给 libcrypto 和 zlib 时缺 ZSTD 符号，改为 `-rpath-link` 指向已核的 B6 库目录，未更换运行库。
- [离线回放 9/9](../scripts/test-h2-early-file.py)：重放首批 17 次启动，另测全部 768 种短前缀、768 个单字节翻位、改字段后重算 CRC、只有首槽、孤立末槽、乱序/重复、旧 challenge、错根、跨轮拼接、调用/时序冲突、迟到冒充、跨事件丢弃及超级块异常。只需仓内材料。

仓根运行。客体测试另需 B6 的本地输入、QEMU 10.2.1、aarch64-linux-gnu-gcc 15.2.0、e2fsprogs 1.47.2、GNU cpio 2.15（本次 Python 3.14.4）；仅调用宿主 Python，勿在宿主执行客体脚本。

```bash
set -euo pipefail
s=forensic/scripts
python3 -B "$s/test-h2-early-file.py" -v
shellcheck -s sh "$s/h2_early_unit.sh" "$s/h2_early_file.sh"
python3 -B "$s/h2_early_file.py" --negatives  # 7：含错 FS 与截断
python3 -B "$s/h2_early_file.py"              # 5：两次 same-invocation-bracket 读回
python3 -B "$s/h2_early_file.py" --late       # 5：两次 claim-only 读回
python3 -B "$s/h2_early_unit.py"
python3 -B "$s/h2_early_unit_udevd.py"
python3 -B "$s/h2_early_unit_udevd.py" --late
```
