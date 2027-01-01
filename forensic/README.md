# forensic/ — 取证通道（串口 / pstore / kexec / kdump）

> **主题边界**：本目录收口「崩溃/复位前先起记录、事后切窗口取证」这条通道的入口脚本、判据口径与实证报告：
> 宿主串口 logger、UFS `pstore/blk`（含 `pstoreblk` 分区读写自检）、kdump（panic → 崩溃内核 → `/var/crash`）、
> kexec 暖启与 iris/PAS quiesce、ramoops 的按设计禁用结论。
> 2026-12-25 从 `device/reports/`、`device/scripts/` 迁入；**不写设备**（`forensic-channel.sh` 只读或仅写一行 `/dev/kmsg`；
> `d23-kdump-run.sh` 默认 `--dry-run`，碰设备必须显式 `--go`）。

## 目录索引

| 目录 | 放什么 |
|---|---|
| [报告](reports/) | [串口、ramoops 与 ADSP 事故](reports/forensic-channel-serial-ramoops-20261219.md) · [pstore 三态判据](reports/forensic-channel-pstore-fix-20261220.md) · kexec、UEFI 和 H2-C1 见下方问题索引 |
| `scripts/` | `forensic-channel.sh`（`--check` / `--selftest` / `--arm` / `--collect`）、`kdump-load.sh`（`--deploy` / `--load` / `--status` / `--rehearse`）、`d23-kdump-run.sh`（D23 六阶段链，默认 `--dry-run`） |
| `drafts/` | 预留（当前空；内核侧 pstore 补丁草稿见下方指针） |
| `patches/` | 预留（当前空） |
| `pitfalls/` | 预留（当前空；本主题相关坑条目仍在 `device/pitfalls/sessions/`，经 `device/scripts/pitfall query` 检索） |
| `archive/` | 归档位（`.ignore` 全忽略：默认检索跳过本目录全部内容；归档件按需落盘，不入库） |

## 按问题找入口

- **H2-C1 串口与重启** → [晚期重启原行和独立出口](reports/h2-c1-late-restart-20261230.md) · [A3.4：Plymouth 与 UFS 配对](reports/h2-c1-a3-ufs-pair.md) · [A4.8：模拟 ACM 断开与重绑](reports/h2-c1-ufs-acm-20270101.md)。先导 5 个客体中 4 个读到重启原行并复位，1 个截止时只有初始 ARM 帧；定时 sham/bind 配对延到 165 s 后 2 个 sham 仍为 ARM、2 个 bind 均复位但服务路径分 Started 与 timeout/SIGKILL。追加的 6 轮 PTY 探针中 4 轮默认配置见成功 TIOCCONS 与 PID1 写余量归零，2 轮 `plymouth.nolog` 无 TIOCCONS、串口写等待仍在但 PID1 经超时清理后复位；均为 QEMU，不证明真机根因。
- **H2-C1 启动与观察窗口** → [B5 临时服务对照](reports/h2-c1-early-unit-20270101.md) · [B6 真实 udevd 激活前后样与迟到回读](reports/h2-c1-early-udevd-20270101.md) · [B7 独立 ext4 文件跨启动读回与复用拒收](reports/h2-c1-early-file-20270101.md)（[B7.HW 同根真机诊断](reports/h2-c1-early-file-20270101.md#b7hw-后续上机)仅 P1 草稿，未上机、未部署） · [K3 同核改变写者注册次序](reports/h2-c1-tail-qemu-20270101.md)。另见 [B8 逐笔复算与错轮反例](reports/h2-c1-early-samples-20270101.md) · [B9 ext4 共块与只读恢复](reports/h2-c1-early-ext4-20270101.md) · [B10 未卸载时的原件与恢复副本](reports/h2-c1-early-cut-20270101.md)。隔离实验和离线回放都不是设备放行依据。
- **H2-C1 日志时间** → [B11 同启动两次读尾与 udevd 激活](reports/h2-c1-early-clock-20270101.md)。3/3 普通轮激活晚于早读尾、早于 Started 日志；用首次后样代替激活会判反。
- **H2-C1 防重发与切根** → [B12 宿主单次消费账](reports/h2-c1-early-ledger-20270101.md) · [B13 双阶段 `/init` 交接](reports/h2-c1-early-handoff-20270101.md)。空槽不是重发依据；无盘 QEMU 中移交 `/run` 后 2/2 有回执，额外挂载覆盖后 0/2。
- **H2-C1 实际根归属** → [B14 生产、RAM、回生产三阶段核对](reports/h2-c1-early-root-20270101.md) · [B15 只读 ext4 切根对照](reports/h2-c1-early-root-20270101.md#b15-只读-ext4-切根对照) · [B16 双 LUN 只读对照](reports/h2-c1-early-root-20270101.md#b16-双-lun-只读对照) · [B17 SCSI 缓存与 UFS 主动查询](reports/h2-c1-early-root-20270101.md#b17-缓存-vpd-与主动查询)。同次核唯一挂载 ID 和父盘代次，跨启动核独立存储标识和 LUN；同位同标识副本 2/2 不可辨，真机可归属 0 组。
- **做风险操作前起/切取证窗** → `scripts/forensic-channel.sh --arm <label>` → 做操作 → `--collect <label>`
  （落 `device/out/forensics/<label>/`；判据/纪律见脚本头注与 `reports/forensic-channel-serial-ramoops-20261219.md`）
- **当前通道是否就绪（只读门）** → `scripts/forensic-channel.sh --check`（全绿 rc=0；红 rc=1；证据不足 SKIP rc=3）
- **改 pstore 判据后离线自证（不碰设备）** → `scripts/forensic-channel.sh --selftest`
- **panic 落盘装/查/空跑** → `scripts/kdump-load.sh --status|--load|--deploy|--rehearse`
- **D23 kdump 可行性全链（先看命令序列）** → `scripts/d23-kdump-run.sh --dry-run`（`--go` 才会碰设备）
- **kexec 暖启 iris/PAS external abort 根因/方案** → [暖启对照](reports/kexec-warm-boot-panic-test-20261222.md)、[关机方案](reports/kexec-quiesce-plan-20261224.md)（修复前暖启须先 `rmmod qcom_iris` 或旧核启动 `blacklist qcom_iris`）
- **pstore 原 Mu UEFI/GRUB 路径为何未复现** → [原引导链调研](reports/pstore-uefi-grub-path-research-20261224.md)

## 路径锚点与纪律

- 2026-12-25 迁入的三枚脚本的 `ROOT` 均从 `$(dirname "$0")/../..` 派生 ⇒ `forensic/scripts/` 与迁出前 `device/scripts/` 同深度，
  仍指向仓根；对 `$ROOT/device/scripts/{device-lock.sh,lib-device-lock.sh,lib-fastboot.sh,device-ctl,…}` 的引用不变。
- 设备访问一律经 `device/scripts/device-lock.sh`（全局单资源）；**绝不开 `/dev/ttyACM0` 端口**（常驻 logger 独占）。
- 设备侧脚本/只读查询走 `TAB`（默认 `root@192.168.7.1`）；序列号用 `SER`/`ELDEN_SERIAL` 覆盖。
- H2-C1 取证材料在[本主题证据目录](reports/artifacts/)，[UFS-PCI 对照](../kernel/reliability-next/usb-recovery/reports/h2-c1-ufs-pci-20270101.md)、[跨启动恢复](../kernel/reliability-next/usb-recovery/reports/h2-c1-ufs-recovery-20270101.md)和[A4.C 真机健康对照与中断检查](../kernel/usb/reports/dwc3-v19-h2-c1-a4-c-device-20270101.md)归内核保护与恢复。
- 2026-12-25 迁入报告的证据仍在 `device/reports/artifacts/`（`forensic-channel-20261219/`、`forensic-pstore-20261220/`、
  `kexec-pstore-probe-20261024/`、`kexec-warm-test-20261222/`、`pstore-battmgr-rebase-20261224/`、`qemu-pstore-ab-20261224/`、`d23-kdump-20261201/`）；
  报告内 `artifacts/...` 路径保持指向原位。

## 边界（什么在别处）

- **内核 pstore 补丁草稿**：仍在 `kernel/general/drafts/pstore-ram-initrd-overlap-20261116/` 与
  `kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/`（W6 内核 drafts 与 upstream tsv 收口，本目录只记录位置指针）。
- **内核构建/启动脚本**：`kernel/power/scripts/make-kdump-initrd.sh`、`kernel/power/scripts/kexec-boot.sh` 仍在 `kernel/power/scripts/`。
- **设备控制/串口**：`device/scripts/serial-*.sh`、`device/scripts/device-ctl`、`device/scripts/device-lock.sh` 仍在 `device/scripts/`。
- **设备侧用户态件**：`distro/packaging/elden-userland/files/usr/local/sbin/{pstore-catch.sh,elden-kdump-load.sh}` 与
  `distro/packaging/elden-userland/services.tsv` 的 `kdump-load` 服务归 `distro/`。
- **踩坑条目**：`device/pitfalls/sessions/`（如 #665/#733/#927/#928/#929/#940/#952）留在 `device/pitfalls/`，索引 `device/pitfalls/PITFALLS-INDEX.md`。
- **pstore/battmgr rebase 的内核报告与证据**在 `kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/` 与 `device/reports/artifacts/pstore-battmgr-rebase-20261224/`，未迁入本目录。

## 旧路径等价（2026-12-25 迁移前写法）

- `device/reports/{forensic-channel-pstore-fix-20261220.md,forensic-channel-serial-ramoops-20261219.md,kexec-quiesce-plan-20261224.md,kexec-warm-boot-panic-test-20261222.md,pstore-uefi-grub-path-research-20261224.md}` → `forensic/reports/`
- `device/scripts/{forensic-channel.sh,kdump-load.sh,d23-kdump-run.sh}` → `forensic/scripts/`

被迁报告与脚本内的互指路径已同步改为 `forensic/...`；其它主题/文档里的旧路径引用保留原处（迁移时未改，见提交记录）。

## 红线

- 无设备证据不得写「已修复/已解决」；间歇性故障单次样本无效。
- kexec 暖启前旧核若加载过 `qcom_iris`，未 quiesce 直接暖启会在新核首次写 `video@9c300000` 时 external abort。
- kdump `--go --phase trigger` / `--load --rehearse` 属重启级动作，须经用户批准窗口；默认只跑 `--dry-run`/`--status`。
- `forensic-channel.sh --arm` 前确认 `--check` 为 PASS；`pstoreblk` 归档/reset 证据只读，不原地改写归档件。
