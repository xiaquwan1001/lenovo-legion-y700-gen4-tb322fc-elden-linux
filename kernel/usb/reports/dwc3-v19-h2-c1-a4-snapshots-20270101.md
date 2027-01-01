# H2-C1 A4.B4：两次 RAM 启动自己的快照（2027-01-01）

**1 次只读，2 轮中仅 1 轮留有快照，3/3 个文件两端大小及 SHA-256 一致。回退轮 `df67ec67` 在指定目录未见 dmesg 快照、ABL 镜像或侧车；没有同轮越过 8.628183 J 的新正证。** 诊断轮 `bcf466a1` 三件齐全，dmesg 有 412 行可唯一对到它**自己**首次 flush 统计之后的 journal。这些行不属于回退轮。缺档不能证明服务未运行或设备停在 flush。复位时刻、触发者和机制未证实。

## 留存范围与归属

从 [B1](dwc3-v19-h2-c1-a4-boot-evidence-20270101.md#两条启动链) 两份 JSONL 各取全体记录中唯一的 `_BOOT_ID`，与两次启动列表对照，转为标准带连字符 UUID 查 dmesg 文件名。表内只显示前 8 位。序位按 B1 的 96 项列表从 1 起，不用墙钟排序。

| RAM 轮 | B1 序位 / 条数 | `/var/log/dmesg-<uuid>.txt` | `/var/log/elden-abl/` |
|---|---:|---:|---|
| 回退 `df67ec67` | 87 / 1,702 | 无该完整 UUID | 无任何数字前缀的同 ID8 `.img` 或 `.meta` |
| 诊断 `bcf466a1` | 93 / 4,153 | 178,411 B，2,117 行 | `1798792829-bcf466a1`，`.meta` 760 B、`.img` 8,388,608 B |

- 在 329 个符合命名的 dmesg 目录项中，B1 命中 **95/96**，只缺第 87 项。ABL 为 **20 对**，名称与 [B2](dwc3-v19-h2-c1-a4-abl-20270101.md#窗口与复核) 清单完全相同，btime 1798722218–1798793579；按名称升序，ID8 依次对应 B1 第 76–96 项去掉第 87 项。诊断排第 17 对。两类都保留了前后邻项的名字，不能简单说回退轮早于整个留存窗口。**其他轮只比名字**；ID8 在 B1 列表内唯一，不代表全局唯一，不能代替侧车。未查其他目录、非标准名或 `.part`。
- 诊断 dmesg 第 2 行、侧车 `boot_id`、文件名 UUID 与 4,153 条 journal 完整 ID 相同；第 16 行 `Linux version`、侧车 `uname`、journal 第 2 行均指向 `7.4.0-rc7-h2-c1-ufs2+`。第 3 行 `cmdline`、第 130 行内核实参、侧车与 journal 第 116 行去各自前缀后 **637 B 逐字相同**，含一个独立 `plymouth.ignore-serial-consoles`，序列号匹配租约、槽 `_b`。两次 C1 的版本和实参本就相同，**不能据此单独分轮**。
- 侧车 `btime`、文件名前段、唯一 `wrote` 行两条路径及字节数相符；该行实时减 J 取整也为 1798792829，仅作同一行校验。用 `mdir` / `mtype` 只读有效 FAT 文件 `UefiLog1.txt`，65,536 B 中 23,746 B 为连续非零文本，591 行，余下为 NUL。第 506–508 行依次为 `download:05368000`、`Download Finished` 和 `boot`，长度 87,457,792 B 与 C1 候选一致；第 512 行 `_b`，第 591 行 `Start EBS`。第 566 行仅对上实参前 246 B，到 `plymouth` 即接 `Final RAM Partitions`；既不证明完整参数，也不能反算下载内容摘要。第 102–103 行 `PSHOLD / Hard Reset` 属于**进入本次 RAM 的引导**，不是退出它的原因；后者见 [B2 的后继生产启动](dwc3-v19-h2-c1-a4-abl-20270101.md#有效-fat-文件与复位路径)。

## 哪些事件能跨过留存边界

[逐行定位与序号](artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101/observations.txt)。J 是该轮 `__MONOTONIC_TIMESTAMP`，S 是 `_SOURCE_MONOTONIC_TIMESTAMP`。下列各行只在本轮内读顺序；**不是**按两个启动的时间差推算复位。

| 事件 | 回退 J（秒） | 诊断 J（秒） |
|---|---:|---:|
| 首次 flush 统计 | 8.628183，行 1702 / seq 4633712，末条 | 8.518821，行 1704 |
| flush Finished / udevd Started / sysinit.target | 未见 | 8.647795 / 8.673176 / 10.715889 |
| abl-dump Starting / `wrote` | 未见 | 10.771549 / 10.869567 |
| bootlog Starting / abl-dump Finished / bootlog Finished | 未见 | 18.864624 / 18.949597 / 18.961336 |
| SSH Started / 首次公钥认证 | 未见 | 19.945587 / 20.656979 |

**诊断快照能独立读回，但不是另一份连续 journal。** 去掉 14 行头，用每行 dmesg 显示的微秒和去时间、调用者前缀后的完整正文，与本轮 `_TRANSPORT=kernel` 的 S 和 `MESSAGE` 精确匹配；2,103 行中 2,029 行唯一，72 行无精确匹配、2 行多义，后两类不计。再看匹配到的 journal 行号和 **J**，412 行同时晚于本轮第 1704 行及其 J，从 dmesg 1705 → journal 1750（8.856869 J），到 2117 → 2225（18.712478 J）。末行同样正文出现 15 次，不能单凭文本定位；其 S 是 18.713155，文件头 uptime 是 18.90。**不将 S、uptime、mtime 与 J 硬减**。SSH 的正证来自其后的 journal，不是这份快照。按 [B3](dwc3-v19-h2-c1-a4-early-20270101.md#离线反例两种看不到) 判据，回退轮没有能作相同比对的文件，8.628183 J 仍只是 journal 留存边界。

### 写出顺序为什么重要

以下据仓内采集器解释，与本批文件和服务记录相符；未另读设备上的程序或配置，不能保证当时部署字节和默认值。

1. [ABL 服务](../../../distro/packaging/elden-userland/out/units/systemd/abl-dump.service)的[归档器](../../../distro/packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh#L61)取 `/proc/stat` 的 btime 和 ID8，目标非空即跳过。否则先写 `.img.part`（最多 8 MiB、`conv=fsync`，小于 1 MiB 拒收），再改名、直接写侧车，裁剪后才打印 `wrote`。脚本忽略侧车写入错误，镜像和侧车并非原子写入；默认按文件名开头数字倒序保留 20 份，并非按 journal 序号。`wrote` 与服务 `Finished` 在本轮相隔多个事件，不能把后者当落盘时间或追认文件一定保留。
2. [bootlog 服务](../../../distro/packaging/elden-userland/out/units/systemd/elden-bootlog.service)与 ABL 都是要求 `local-fs.target` 的 oneshot，未相互规定先后。[脚本](../../../distro/packaging/elden-userland/files/usr/local/sbin/elden-bootlog.sh#L7)直接截断对应 UUID 文件，依次写日期、ID、实参、uptime、DRM 信息，最后单次 `dmesg`，之后 `sync`、`exit 0`。无独立完成标记、无内置按份数裁剪；启动中断、命令失败、半写、同轮再执行覆盖或后续清理不能仅靠 `Finished` 或缺档排除。两者都没有单次 challenge，且共享存储故障域。本次摘要证实复制一致，不追认写出以来从未变化。

## 采集和复核

- [离线盘点](artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101/offline.txt)：旧 A4.C、B1、B2 五个窗口共 621 个普通文件，无目标文件名；排除 `.img`、`.bin`、超过 30 MiB 或前 4 KiB 含 NUL 的文件，570 个文本候选无 bootlog 分隔行及完整目标 dmesg 文件名。B2 只列到诊断这对名字，取回的是另两次**生产**归档。
- 从 `kernel/usb` 用 [--prepare C1](../scripts/hs-mux-h2-ufs-healthy.sh#L31-L51) 和新建 0700 私有父目录绝对路径重跑，[QEMU 全链](../../../device/scripts/qemu-full-chain-smoke.sh) 15 s **4/4**；Image、ramdisk、候选摘要与 B1/B2 一致，临时候选校验后删除。仅覆盖 Linux、EFI、`/init`、ramfb；设备留存需上机。
- [时间线、原件 SHA-256 与释放记录](artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101/window.txt)：18:01:27–30（UTC+8），`devices` / `status` 核空闲后，仅一次 `dev-lease run elden:B4-891d3d -s elden --mode read -- bash -c …`。前后同一前台租约、[桥锁](../../../device/scripts/lib-device-lock.sh) fd 9 路径及 inode 相同、`FLOCK ADVISORY READ`；[device-ctl who](../../../device/scripts/device-ctl#L920) 均为生产 vk189、active `_b`，机型、序列、生产 UUID `298bffb2…`、NCM 接口和端口与 B1 一致。固定单一 SSH 主机密钥，禁用 fastboot 回退。逐层目录 fd、`O_NOFOLLOW|O_NOATIME`、仅打开两轮范围内的单链接普通文件，先核侧车完整 ID 再读配套镜像。设备缓冲与宿主重读核大小和 SHA-256。退出 rc=0，`free=1 leased=0 queue=0`，独占探测即释放。未下发文件，未碰屏幕、串口、裸盘、寄存器或 pstore，未重启、部署、注入或恢复旧轮。
- 私有原件与命令记录仅在 `device/logs/h2-a4-b4-20270101-891d3d/`（0700，Git 忽略）。从 `kernel/usb` 执行[离线复核命令](artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101/verify.md)，应核过 B1 **70/70**、B2 **47/47**、B4 **52/52**，输出逐字匹配上表所链 `observations.txt`。本项不新增健康对照，不改变 [B1 对非正常收尾的判断](dwc3-v19-h2-c1-a4-boot-evidence-20270101.md#断尾轮转与复位线索)。
