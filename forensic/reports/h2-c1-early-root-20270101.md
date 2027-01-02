# H2-C1 B14：三次启动能否归到同一实际根（2027-01-01）

**三阶段真机证据可归属 0 组。** Git 中能对上 7 轮启动选行，另有 3 份不同实验的完整挂根片段。首版离线测试普通和 `-O` 各 **9/9**，每次合成对照 2 组同根一致、203 处错误拒收；另 6 组连外部依据一起换掉仍自洽。

**2027-01-02**，在 [B15 的 8 个客体](#b15-只读-ext4-切根对照)中复现了普通挂载编号复用。[B16 的 12 个客体](#b16-双-lun-只读对照)中，换 LUN 或存储标识 4/4 拒收，同位同标识的完整副本 2/2 不可区分。[B17 缓存标识对照](#b17-缓存-vpd-与主动查询)里，6/6 个虚拟 UFS 客体有页 0x83，却没有能用的逻辑单元标识。B14–17 普通和优化模式各 **29/29**。未上机、未部署，不满足 [B7.HW](h2-c1-early-file-20270101.md#b7hw-后续上机) 资格，不改变 [A4.C/F](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核) 或 STOP。

## Git 里有什么

仅核仓内文本（基线 `e78c394ad2`），不读原始私有导出，不用短 ID 代替完整 UUID。

- [包内预期](../../kernel/usb/scripts/h2_ufs_bundle.py#L18) 是 `elden_root=LABEL=linux`、槽 `_b`。[第一段 init](../../distro/initramfs/init#L306) 还接受 `ubuntu_root`，逐项赋值；[解析及挂载](../../distro/initramfs/init#L425) 用 findfs 或 blkid，找不到可留在 RAM，类型可探测或默认 ext4，目标是 `/newroot`。[切根](../../distro/initramfs/init#L485) 又是另一步。选择器、实际解析出的节点、挂载成功和最后访问的 `/` 不是同一项证据。
- [B1 覆盖表](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/coverage.tsv) 中列表索引 `−10/−9/−8` 与 `−4/−3/−2` 各呈生产、C1、生产；只作两个候选窗口，不以列表相邻证明无漏启动。[167 条事件选行](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/events.tsv) 中 7/7 有 `_b` 摘要，含 C0 在内 3 次 UFS2 有 `switch root sda17` 和 `re-mounted`，4 次生产有 `sda17 mounted rw`，其中 1 次另有 recovery。[B13 选行](artifacts/h2-c1-early-handoff-20270101/disk.txt) 两个 JSONL 摘要和切根行号 1514、1516 对上，有 `/init` 及交给 systemd 的消息。`ext2/ext3` 为脚本输出，不能替代挂载类型。[B13 覆盖反例](h2-c1-early-handoff-20270101.md) 测的是无盘 `/run`，不是这个根。
- [A4 历史复核结果](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-early-20270101/observations.txt#L13) 记 7 份完整 ID 各自唯一且共享 1 个 FS UUID；[提取逻辑](../../kernel/usb/scripts/h2_ufs_early_check.py#L90) 取 `EXT4-fs (sda17): mounted filesystem`。这是既有结论，本次不从短表反推 UUID，也不把 [诊断轮实参匹配](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101/observations.txt#L6) 外推给其他轮。
- 对照另外三份启动原文 [07](artifacts/pstore-mu-uefi-repro-20261231/07-dmesg-full.txt#L799)、[16](artifacts/pstore-mu-uefi-repro-20261231/16-dmesg-bootonly.txt#L814)、[27](artifacts/pstore-mu-uefi-repro-20261231/27-dmesg-guard-full.txt#L825)：3/3 独立实参含该 LABEL，依次见解析为 `sda17`、目标 `/newroot`、EXT4 挂载、切根和同 UUID 重挂；三份共 1 个 FS UUID、0 份含根 mountinfo 原行。三份原文直接当三段输入也拒收。它们不属于上述窗口，不能拼接或借 UUID。

**缺口**：以上材料未同时给出每一阶段绑定本轮的完整挂载树、挂载来源及切根前后 ID、根与目标文件的 fd 视图、块节点设备号和对应的分区/父 LUN 身份。也没有这项实验独立冻结的挑战、同机绑定和三份完整回执。仅有同名、同 LABEL、同 FS UUID，甚至相同设备号，都不足以排除遮盖、克隆或换盘。

## 仅作文本核对

[模块](../scripts/h2_early_root.py) 只接收字符串；[夹具](../scripts/test-h2-early-root.py#L78) 给出全部格式。`check(expected, samples)` 一致时无返回值，任何异常均不得归属。没有采集、消费或启动入口。

1. 外部首行为 `B14 challenge board_sha256 lun_sha256 partno start512 size512 PARTUUID FS_UUID`。设备绑定与物理存储单元绑定来自独立可信依据，不能由文件系统或盘符推算。另三行依次为 `pre/ram/post boot_UUID UTS Image_SHA256 cmdline_SHA256`：前生产及计划先冻结，实际 RAM、新生产完整 ID 由独立有序回执补齐，不从待验文件自填。三启动 ID 必须不同，前后生产同 UTS 和镜像，RAM 不同。每一源行都带阶段、challenge、完整 boot ID；`host` 核设备、UTS 和镜像，`cmd` 按单空格、末 LF 复算，只接受唯一上述请求及槽，不猜引号、别名或多请求。不是 [B12](h2-c1-early-ledger-20270101.md) 的账，不验证期限、臂、授权或防止重放。
2. `mi` 为同轮 PID 1 视图的 mountinfo 行，`view` 给行数及可见根挂载 ID。检查分隔符、ID、父链、唯一 `/`、文件系统根字段 `/`、ext4、挂载及超级块均 rw；拒绝同源别挂及见证路径任一祖先或文件本身被覆盖。`origin` 需要独立直接挂载到 `/newroot` 的记录，移动前后 ID、设备号和源相同。**整根 bind 未必在 mountinfo 标 bind**，不能从 root 字段 `/` 推出直接挂载。`root/file` 分别是根和例示文件 fd 的挂载 ID、`st_dev` 及 FS UUID，均须相符。B15 后 `origin/root/file` 行末还须依次给出唯一挂载 ID 和 PID 1 挂载命名空间 inode，`view` 末尾追加同一命名空间 inode，缺项不兼容。例示路径不是部署约定，假定无符号链接且每次取样期间对象和挂载未变；仅有路径文本不能保证这些条件。
3. 按**同轮** `major:minor` 核 `node` 块节点 `st_rdev`、`sys` 的 DEVNAME、主次号、分区属性、编号、起点、长度、PARTUUID 和[父 LUN 绑定](#b16-双-lun-只读对照)；`probe` 是对应块设备独立探测的类型、标签、FS UUID、PARTUUID。跨轮只比稳定绑定，不固定盘符、设备号、挂载 ID。只模拟直接 `sd…` 分区、无转义路径及有限可选字段，不支持映射设备、节点别名、复杂转义、只读根或缺来源的快照。关键信息缺失不降级为按名匹配。

## B15 只读 ext4 切根对照

**卸载再挂同一盘后 2/2 仍得到相同的普通 ID，2/2 唯一 ID 都改变。** [第一组](artifacts/h2-c1-early-mount-20270102/set1.txt)和[第二组](artifacts/h2-c1-early-mount-20270102/set2.txt)各用一张新临时盘和一个随机 16 B 文件，组内只换 `b15=` 参数。8 个不同 boot ID，8/8 关机后整盘摘要不变。下表是每一组各 1 次的结果，`A` = `31 / 2147483680`（普通 / 唯一），`B` = `32 / 2147483681`，`C` = `31 / 2147483681`。这些值在不同启动间重复，不能跨启动认盘。

| 动作 | 切根前 `/newroot` → 切根后 `/` | 切根后的文件挂载 | 从新根加 `RESOLVE_NO_XDEV` 与不加相比 |
|---|---|---|---|
| [直接移动](artifacts/h2-c1-early-mount-20270102/set1.txt#L11) | A → A | A | 同一对象 |
| [切根前把整个 `/newroot` bind 到自身](artifacts/h2-c1-early-mount-20270102/set1.txt#L35) | A → B | B | 同一对象 |
| [切根后把文件 bind 到自身](artifacts/h2-c1-early-mount-20270102/set1.txt#L59) | A → A | B | `EXDEV` |
| [切根前卸载再挂同一盘](artifacts/h2-c1-early-mount-20270102/set1.txt#L84) | A → C | C | 同一对象 |

- [客体](../scripts/h2_early_mount.sh)在第一段挂载后、BusyBox `switch_root` 进入第二个 `/init` 后分别导出 `/proc/1/mountinfo`。[探针](../scripts/h2_early_mount.c)核与 PID 1 同一挂载命名空间，自根 fd 以 `openat2` 限制在下级且不走符号链接。先允许跨挂载以取得反例实物，再单独禁止跨挂载。16 次取样均读到本组文件，设备号 `254:0`、根 inode 2、文件 inode 24、FS UUID 在组内一致。整根 bind 后表中只有一行 `/`，没有 `bind` 标记。`NO_XDEV` 只管相对起点之后的路径，不能核实起点本身的来历。
- **两种 ID 要在同一个 fd 分两次请求**，各核 `stx_mask`。本地 UFS2 构建树 `fs/stat.c:307–313` 两个分支共用 `stx_mnt_id`；`fs/namespace.c:77–78,227–243` 普通编号从 31 位范围分配，卸载后可再分配；唯一编号从 `2^31` 起递增。源码摘要依次为 `3c1ac47a0d67…`、`b5ed99a9643a…`，仅作实现对照，客体行为以实读为准。不能保证每次卸载都会复用原编号；不能用唯一 ID 证明两次采样间从未短暂遮盖。
- [旧判据的漏项](../pitfalls/sessions/975-mount-id-reuse.md)：取 `f8d9f53392` 的 B14 合成夹具，只把 RAM 段的普通挂载编号换成两组 `replace` 的实读值，旧 `check` 两次均返回 `None`。新[回放](../scripts/test-h2-early-mount.py)把实读两种编号及命名空间代入合成 RAM 段，直接移动 2/2 一致，另 6/6 拒收；没有把只读 `/dev/vda` 当可写 `sd…` 分区。另有首组 93 行逐行删除和重复、各行字段及错组错臂对照。B14 原测试外增加 58 个拒收对照（逐行缺项或漂移 42、非法唯一编号 15、旧格式 1），仍不能认证输入来源。
- [宿主入口](../scripts/h2_early_mount.py)锁定 UFS2 Image、A1 cpio（只提取静态 BusyBox），`mkfs.ext4 -d` 只用于私有临时目录中新建的 32 MiB 普通文件；QEMU 块设备只读，客体 `ro,noload`，无共享目录、网络、设备透传或宿主挂载。超时 60 秒，2 vCPU。两组各 4 次均带运行时检查；此前 3 次探路及 4 次先导不计。辅助内联复算两次转义错误报 `SyntaxError`、一次正则漏匹配报 `ValueError`，改用带引号的 here-doc 重核两组；不影响客体原文。只测挂载和同一启动内的文件，不含 systemd、写入、实际 UFS 和生产恢复，不能把该脚本移植到设备。

## B16 双 LUN 只读对照

**两组各 6 次独立启动，12/12 切根前后相符，24/24 份关机后整盘摘要与启动前一致。** [第一组](artifacts/h2-c1-early-lun-20270102/set1.txt)、[第二组](artifacts/h2-c1-early-lun-20270102/set2.txt)各从零制备一张 36 MiB 临时盘和一份逐字节副本，接到同一虚拟 USB 存储的两个 SCSI LUN。两盘的 GPT、分区 17、ext4、LABEL、文件和标记全部相同。实际按指定 LUN 挂载，不按 LABEL 猜选。下表是**与本组 pre 的存储归属比较**；不同启动的挂载 ID、boot ID 不参与认盘。

| 对照 | 与 pre 相比改变什么 | 两组实读 | 以 pre 为外部预期 |
|---|---|---|---|
| [same](artifacts/h2-c1-early-lun-20270102/set1.txt#L58) / [post](artifacts/h2-c1-early-lun-20270102/set1.txt#L242) | 仍用 A、LUN 0、原标识 | sda17、259:0、diskseq 10 | 各 2/2 一致 |
| [sibling](artifacts/h2-c1-early-lun-20270102/set1.txt#L104) | 同一设备选 LUN 1 的 B | sdb17、**仍为 259:0**、diskseq 11 | 2/2 拒收 |
| [unit](artifacts/h2-c1-early-lun-20270102/set2.txt#L150) | LUN 0 仍用 A，只换虚拟设备的序列值 | sda17、259:0、diskseq 10 | 2/2 拒收 |
| [twin](artifacts/h2-c1-early-lun-20270102/set2.txt#L196) | 把 B 接到原 LUN 0，A 接到 1，沿用原标识 | sda17、259:0、diskseq 10 | **2/2 不可区分** |

- **启动内**：[客体](../scripts/h2_early_lun.sh)从 PID 1 的挂载行按设备号解析 `/sys/dev/block`，核对 class 路径、父盘的 device 链和分区 uevent。[只读节点探针](../scripts/h2_early_lun.c)核块设备类型、`st_rdev == 根 st_dev`、只读位、块长、分区字节数，前后两次 `BLKGETDISKSEQ` 一致才报首块中的卷标和 UUID。再核父盘 diskseq、分区 DISKSEQ、挂载源及 [B15 根与文件 fd](../scripts/h2_early_mount.c)。宿主 GPT 的 256 / 8192 是 **4096 B** 的起点 / 长度，sysfs 实读 2048 / 65536 是 **512 B** 单位，不能直接比较。探路时 sda17 与 sdb17 同次是 259:0 和 259:1，不同次测到的 259:0 并不表示同时重号。
- **跨启动**：[B14](../scripts/h2_early_root.py#L55) 保留外部 `lun_sha256`，改由每段的实读字段重算。消息为 ASCII `B16 <控制器路径> <存储标识摘要> <LUN> <父盘扇区数512> 4096` 加 LF。路径截到 `/hostN` 之前；仅模拟 `hostN/targetN:0:0/N:0:0:L/block/sdX/sdX17` 这类直连分区，L 限 0–7，N 仅用于同次核对。B16 的存储标识摘要是虚拟序列的 32 个小写十六进制 ASCII 字符（不含 LF）的 SHA-256；**不是设备取值约定**。新格式 `node` 追加 fd 的 diskseq，`sys` 末尾改为 uevent 的 DISKSEQ，新增 `parent <分区规范路径> <SCSI 规范路径> <父盘 diskseq> <父盘扇区数512> <逻辑块字节数> <存储标识摘要>`。缺证据或沿用旧格式均不归属；同一启动内仍以取样期间无换盘为前提。
- **反例边界**：在 `2e6151b6d3` 上把 [B16 分区证据投到合成三阶段](../scripts/test-h2-early-lun.py) 并改回旧格式，若三段 `sys` 都照抄 pre 摘要，sibling、unit 共 4/4 返回一致；若正确填入各段摘要，旧版也能拒收 4/4。新版要求父链并复算，4/4 均报 `external LUN binding`。不可把序列值当设备真实性证明，亦不可把复制的整套证据当独立读回，见[陷阱 #976](../pitfalls/sessions/976-lun-parent.md)。投影只替换分区与父盘相关字段，不把只读系统当可写根；共享 pre/post 的对照不是连续三启动，也不是消费真机计划。
- **与设备的差别**：[07](artifacts/pstore-mu-uefi-repro-20261231/07-dmesg-full.txt#L636)、[16](artifacts/pstore-mu-uefi-repro-20261231/16-dmesg-bootonly.txt#L655)、[27](artifacts/pstore-mu-uefi-repro-20261231/27-dmesg-guard-full.txt#L660) 三份其他实验均见 ufshcd、6 个逻辑块长为 4 KiB 的 LUN 和 sda17 解析，未见 DISKSEQ。UFS2 构建树 `drivers/ufs/core/ufs-sysfs.c:1480–1549`（SHA-256 前缀 `450668f36e90`）显示读 `string_descriptors/serial_number` 会请求运行时电源并查询设备描述符；`ufshcd.c:3928–4005`（`b127069fb886`）还会把非可打印或非 ASCII 字节替换为空格。这个显示值既不是原始字节也不区分 LUN，**不能在早期采样路径顺手读取**。真实稳定绑定来源、可用性和观察扰动仍须另审；不能拿旧日志、QEMU 的 USB 序列或容量顶替。
- **范围与首错**：[宿主入口](../scripts/h2_early_lun.py)复用 B15 冻结输入和超时，只对私有临时目录的新普通文件制盘，QEMU 两盘均只读，无透传、网络或宿主挂载。探路时虚拟 SCSI 的 wwid 读取报 `No such device or address`、静态 BusyBox 无 blkid；因此只对照虚拟 USB 序列、节点实读、内核 uevent 和宿主表，不声称客体独立解析 GPT。一次先导内联命令换行转义错误，未起客体；修正后单次 pre 先导不计。ShellCheck 对 awk 字段报 SC2016，明确为 awk 变量后复核。正式两组的 12 个 boot ID 均不同；第一组 270 行记录逐行删除、重复共 540 例均拒收，另核错组、错臂和字段漂移。共享代码拆分后 B15 另复跑 4/4；锁定 B5 命令摘要后 B16 另复跑 6/6，结论相同，均不计入上述两组。未测写入、udevd、断电、UFS 或生产回程。

## B17 缓存 VPD 与主动查询

**14 个只读客体，检查缓存属性的 28 个区间内新增控制器命令 0 条；6 次读 UFS 序列显示串，每次都有 2 条 READ DESCRIPTOR。** 在早期路径只考虑**已有**的 SCSI 页 0x83 和同一个逻辑单元的 `wwid`，不主动查 UFS 字符串。两者都读同一份内核缓存，不是两份独立证据。平板上有无可用标识、是否跨生产和 RAM 稳定、是否符合扰动预算均未证实。

[第一组](artifacts/h2-c1-early-vpd-20270102/set1.jsonl)、[第二组](artifacts/h2-c1-early-vpd-20270102/set2.jsonl)各 7 次 fresh boot，同一组内每种总线复用各自的一份 initrd。以下分母只计两组，不含先导及另跑。每行一个客体；磁盘均为各自新建的 1 MiB 零文件，客体实读只读位和 4096 B 逻辑块，前后整盘摘要 14/14 相等。

| 对照 | 缓存及主动读取实物 | 能区分什么 |
|---|---|---|
| [UFS-PCI 三臂](artifacts/h2-c1-early-vpd-20270102/set1.jsonl#L1-L3)：基准、只改 UFS serial 参数、只改 drive ID | 6/6 有页 0x83，只有厂商自定义描述符，内容为虚拟盘 ID；无页 0x80。wwid 报 EINVAL，SCSI serial 报 ENXIO。UFS 显示串 6/6 为字面量 `(null)\n` | 改 serial 参数 2/2 页不变，不证明虚拟硬件成功提供序列；改 drive ID 2/2 页跟着变。页存在、读取命令退出码为 0 都不是标识有效的证据 |
| [USB 存储默认与仅本虚拟型号允许 VPD 的对照](artifacts/h2-c1-early-vpd-20270102/set2.jsonl#L4-L5) | 缺页时 wwid、serial 节点仍在，2/2 都报 ENXIO；同样的虚拟盘允许 VPD 探测后 2/2 有页 0x80、0x83 和 wwid | 探测期 SCSI INQUIRY 从每次 1 条增至 22 条。**缓存缺失不能解释为盘不支持，更不能为补证在真机改内核参数或重扫** |
| [USB 的三组 NAA 对照](artifacts/h2-c1-early-vpd-20270102/set1.jsonl#L5-L7)：基准、只换目标端口、只换 LU 标识 | 6/6 页 0x80 序列相同。只换端口，2/2 页 0x83 整页不同、LU NAA 和 wwid 相同；只换 LU，2/2 LU NAA 与 wwid 都变 | 整页摘要会把换端口误判为换盘，页 0x80 又可能漏掉换 LU。[陷阱 #977](../pitfalls/sessions/977-vpd-lu.md) |

[宿主和临时 PID 1](../scripts/h2_early_vpd.py)在 PL011 上分四次确认：开始、两次缓存采样各结束、主动对照结束。宿主每次**先**取 QEMU stderr 前缀再应答，客体收到正确应答才继续。归档的 `discovery` 是第一道边界前的全部轨迹，`intervals` 依次是两次缓存读取、仅 UFS 有一次主动读取（USB 空对照）、最后一次应答到退出。合并后核整份摘要；另核每段命令、串口从 boot 标记到 Power down、QMP guest-shutdown 和退出码。只统计启用的 QEMU SCSI / UFS QUERY 轨迹，不等同于零唤醒、零 CPU、实际链路状态或真机延迟。沿用 [A4.5 的 PCI 驱动及已知探测诊断](../../kernel/reliability-next/usb-recovery/reports/h2-c1-ufs-pci-20270101.md#限制与下一步)，完整探测期串口只在执行时检查。无网络、透传、见证模块、挂根或 systemd；控制器 READ DESC 的 opcode 不能单独说明请求哪个描述符。

**源码核对**（UFS2 树 `device/out/h2-ufs-late-v2-k`，基线 `d369dafbe5e4`；括号为文件 SHA-256 前缀，不把它当生产树）：

- `drivers/scsi/scsi_scan.c:1071–1125`（ef11b440eac4）和 `scsi.c:299–330,479–549`（2387501b1930）：发现设备时按支持项发 INQUIRY 并缓存；重扫可更新。`drivers/usb/storage/scsiglue.c:193–198`（a78fe385a234）默认跳过。这解释的是 B16 的虚拟 USB 对照为何不能代测 UFS，不推断平板实际返回哪些页。
- `drivers/scsi/scsi_sysfs.c:879–911,1040–1069,1279–1287`（b25037b8fa1e）按页缓存可见性给出二进制属性，声明长度为 0，实际读时从 RCU 指针复制，不能按 stat 长度判空。`scsi_lib.c:3301–3546`（aa13aad7ff6e）从同一缓存选择关联到 LU 的描述符输出 wwid，serial 取页 0x80 去首尾空白。不是两次独立查询。
- B16 已指出 UFS 显示串有额外开销。`drivers/ufs/core/ufshcd-priv.h:391–404`（2bce9ca5f9ea）对设备 WLUN 取放 runtime PM 引用；`ufs-sysfs.c:1481–1533` 先读设备描述符，再读字符串。`ufshcd.c:8888–8946,9010–9011` 另用原始串生成内部 device_id，不是这个 sysfs 文件，也不等于每个 LU 的标识。

**归属规则**：[受限核对](../scripts/h2_early_root.py#L124)须显式传 `profile='B17'`，外部首字段也为 B17；原 B14/B16 模型不自动升级。每段 `parent` 去掉末尾的自报摘要，新增同阶段、challenge、boot ID 的 `vpd <SCSI 规范路径> <前 diskseq> <页0x83> <wwid> <页0x83> <wwid> <后 diskseq>`。两笔原始字节编码为小写 hex（含 wwid 的 LF），要求一致、前后代次与父盘一致。只接受唯一一个关联到 LU 的二进制 NAA 5/6（8/16 B）；识别但不用厂商自定义和样本中的 SAS 目标端口，其余类型不猜。以 ASCII `B17 LU NAA`、单字节 0、原始 NAA 拼接取 SHA-256，再按 B16 编入外部 LUN 绑定。缺页、无可用描述符、重复、错路径、错盘代次、两笔冲突或外部预期不符都拒收。不能防全套替换、证明 NAA 真实唯一或排除缓存陈旧。即使未来能取，也只在私有证据中核原值。

[回放](../scripts/test-h2-early-vpd.py)仅把两笔缓存内容代入合成三阶段，路径、代次、根和挂载等仍为模拟。两组各 7 例，基准和换端口共 4 例相符，换 LU、USB 缺页及 3 种 UFS 无有效 NAA 共 10 例拒收。另核首组串口 159 行逐行删除及重复、改动控制器窗口后重算摘要、错误关联与全部 39 个短前缀。B17 普通和优化各 7/7。`check` 的一致结论不是运行许可。

**历史与下一步**：[B1 的 7 份本地导出](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/coverage.tsv)按摘要和行数核 35,358 行，7/7 有 ufshcd、相同 LUN 0 型号及 6 行 4 KiB 逻辑块；未检出 `vpd_pg80`、`vpd_pg83`、`/wwid`、`ID_WWN=` 或 `/dev/disk/by-id/scsi-` 等字样。这不是读了缓存。可归属仍为 **0 组**。[B18 同机只读](h2-c1-early-cache-device-20270102.md)已否决当前前提：仅 EUI，无合格 NAA。停止按 B17 扩测或排 B7.HW；不改用同名、容量、主动查询或控制器序列。[#980](../pitfalls/sessions/980-b17-device-first.md)记录重新评审条件。

**首错**：先导替换虚拟盘 ID 时误改了文件名，QEMU 打不开文件，改为固定 `blk.raw`。先导矩阵前三臂后误将 USB 正常 `<0> reboot: Power down` 当探测异常，改为在首个标记前查探测错误、最后独立核关机；先导均不计。限制探测命令计数后另用优化模式复跑 7/7，不计入两组；[共用运行器](../scripts/h2-ufs-late-qemu.py#L169)默认参数的原 UFS2 restart、poweroff 各另跑 1 次，分别见 guest-reset 和 guest-shutdown。PCI、恢复、ACM 配对、PTY、晚期见证共 36 项普通和优化各 36/36。

## 复跑和首错

仓根，循环仅用 Python 标准库回放，不启动客体。最后三条可选，需本机冻结输入、GNU cpio 2.15 及 QEMU 10.2.1。B15/B16 每次 4/6 个客体，需静态 arm64 交叉 libc、GCC 15.2.0、e2fsprogs 1.47.2，B16 另需 sfdisk 2.41.3。B17 每次 7 个客体，需 UFS2 Image、同树 PCI 模块、slim cpio 和 ShellCheck 0.11.0。不要直接运行客体脚本。

```bash
set -eu
for mode in -B -OB; do
    for part in root mount lun vpd; do
        python3 "$mode" "forensic/scripts/test-h2-early-$part.py" -v
    done
done
python3 -B forensic/scripts/h2_early_mount.py
python3 -B forensic/scripts/h2_early_lun.py
python3 -B forensic/scripts/h2_early_vpd.py
```

- 首版合成固定编号及 RAM 改名、改设备号和挂载 ID 各 1 组。拒收数：3 段 × 11 行 × 删除、重复、错挑战、错启动 = 132；阶段及身份 13、独立锚错配 6、实参歧义 5、设备/挂载等错配 37、5 个覆盖点双行序 10，共 203。覆盖及同盘子目录都不靠行序挑选。
- 辅助自查的内联脚本初次因换行转义报 `SyntaxError`，随后链接正则误得元组报 `AttributeError`。改为保留转义和单捕获组，复核 21 个本地链接、行号范围和小节标题。仅检查文档，不参与归属判定。
- 首轮 **7/8**，`test_stage_and_external_binding: Refused not raised`：误把外部 FS 预期和所有观测一起换成另一合法 UUID。拆成固定外部值与整套同改两种对照，后者 6/6 无法识别。不能认证输入来源、发现全套伪造/漏报、证明镜像执行或排除同一物理位置原样回灌。没有把合成回执当真机读回；[早期见证](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口) 的实际写入、断电留存、事件与复位原因均未证实。
