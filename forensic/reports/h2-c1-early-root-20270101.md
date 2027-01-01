# H2-C1 B14：三次启动能否归到同一实际根（2027-01-01）

**三阶段真机证据可归属 0 组。** Git 中能对上 7 轮启动选行，另有 3 份不同实验的完整挂根片段。首版离线测试普通和 `-O` 各 **9/9**，每次合成对照 2 组同根一致、203 处错误拒收；另 6 组连外部依据一起换掉仍自洽。

**2027-01-02**，在 [B15 的 8 个客体](#b15-只读-ext4-切根对照)中复现了普通挂载编号复用。收紧 B14 后，两套测试各模式合计 **15/15**。未上机、未部署，不满足 [B7.HW](h2-c1-early-file-20270101.md#b7hw-后续上机) 资格，不改变 [A4.C/F](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核) 或 STOP。

## Git 里有什么

仅核仓内文本（基线 `e78c394ad2`），不读原始私有导出，不用短 ID 代替完整 UUID。

- [包内预期](../../kernel/usb/scripts/h2_ufs_bundle.py#L18) 是 `elden_root=LABEL=linux`、槽 `_b`。[第一段 init](../../distro/initramfs/init#L306) 还接受 `ubuntu_root`，逐项赋值；[解析及挂载](../../distro/initramfs/init#L425) 用 findfs 或 blkid，找不到可留在 RAM，类型可探测或默认 ext4，目标是 `/newroot`。[切根](../../distro/initramfs/init#L485) 又是另一步。选择器、实际解析出的节点、挂载成功和最后访问的 `/` 不是同一项证据。
- [B1 覆盖表](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/coverage.tsv) 中列表索引 `−10/−9/−8` 与 `−4/−3/−2` 各呈生产、C1、生产；只作两个候选窗口，不以列表相邻证明无漏启动。[167 条事件选行](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/events.tsv) 中 7/7 有 `_b` 摘要，含 C0 在内 3 次 UFS2 有 `switch root sda17` 和 `re-mounted`，4 次生产有 `sda17 mounted rw`，其中 1 次另有 recovery。[B13 选行](artifacts/h2-c1-early-handoff-20270101/disk.txt) 两个 JSONL 摘要和切根行号 1514、1516 对上，有 `/init` 及交给 systemd 的消息。`ext2/ext3` 为脚本输出，不能替代挂载类型。[B13 覆盖反例](h2-c1-early-handoff-20270101.md) 测的是无盘 `/run`，不是这个根。
- [A4 历史复核结果](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-early-20270101/observations.txt#L13) 记 7 份完整 ID 各自唯一且共享 1 个 FS UUID；[提取逻辑](../../kernel/usb/scripts/h2_ufs_early_check.py#L90) 取 `EXT4-fs (sda17): mounted filesystem`。这是既有结论，本次不从短表反推 UUID，也不把 [诊断轮实参匹配](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101/observations.txt#L6) 外推给其他轮。
- 对照另外三份启动原文 [07](artifacts/pstore-mu-uefi-repro-20261231/07-dmesg-full.txt#L799)、[16](artifacts/pstore-mu-uefi-repro-20261231/16-dmesg-bootonly.txt#L814)、[27](artifacts/pstore-mu-uefi-repro-20261231/27-dmesg-guard-full.txt#L825)：3/3 独立实参含该 LABEL，依次见解析为 `sda17`、目标 `/newroot`、EXT4 挂载、切根和同 UUID 重挂；三份共 1 个 FS UUID、0 份含根 mountinfo 原行。三份原文直接当三段输入也拒收。它们不属于上述窗口，不能拼接或借 UUID。

**缺口**：以上材料未同时给出每一阶段绑定本轮的完整挂载树、挂载来源及切根前后 ID、根与目标文件的 fd 视图、块节点设备号和对应的分区/父 LUN 身份。也没有这项实验独立冻结的挑战、同机绑定和三份完整回执。仅有同名、同 LABEL、同 FS UUID，甚至相同设备号，都不足以排除遮盖、克隆或换盘。

## 仅作文本核对

[模块](../scripts/h2_early_root.py) 只接收字符串；[夹具](../scripts/test-h2-early-root.py#L76) 给出全部格式。`check(expected, samples)` 一致时无返回值，任何异常均不得归属。没有采集、消费或启动入口。

1. 外部首行为 `B14 challenge board_sha256 lun_sha256 partno start512 size512 PARTUUID FS_UUID`。设备绑定与物理存储单元绑定来自独立可信依据，不能由文件系统或盘符推算。另三行依次为 `pre/ram/post boot_UUID UTS Image_SHA256 cmdline_SHA256`：前生产及计划先冻结，实际 RAM、新生产完整 ID 由独立有序回执补齐，不从待验文件自填。三启动 ID 必须不同，前后生产同 UTS 和镜像，RAM 不同。每一源行都带阶段、challenge、完整 boot ID；`host` 核设备、UTS 和镜像，`cmd` 按单空格、末 LF 复算，只接受唯一上述请求及槽，不猜引号、别名或多请求。不是 [B12](h2-c1-early-ledger-20270101.md) 的账，不验证期限、臂、授权或防止重放。
2. `mi` 为同轮 PID 1 视图的 mountinfo 行，`view` 给行数及可见根挂载 ID。检查分隔符、ID、父链、唯一 `/`、文件系统根字段 `/`、ext4、挂载及超级块均 rw；拒绝同源别挂及见证路径任一祖先或文件本身被覆盖。`origin` 需要独立直接挂载到 `/newroot` 的记录，移动前后 ID、设备号和源相同。**整根 bind 未必在 mountinfo 标 bind**，不能从 root 字段 `/` 推出直接挂载。`root/file` 分别是根和例示文件 fd 的挂载 ID、`st_dev` 及 FS UUID，均须相符。B15 后 `origin/root/file` 行末还须依次给出唯一挂载 ID 和 PID 1 挂载命名空间 inode，`view` 末尾追加同一命名空间 inode，缺项不兼容。例示路径不是部署约定，假定无符号链接且每次取样期间对象和挂载未变；仅有路径文本不能保证这些条件。
3. 按**同轮** `major:minor` 核 `node` 块节点 `st_rdev`、`sys` 的 DEVNAME、主次号、分区属性、编号、起点、长度、PARTUUID 和父 LUN 绑定；`probe` 是对应块设备独立探测的类型、标签、FS UUID、PARTUUID。跨轮只比稳定绑定，不固定盘符、设备号、挂载 ID。只模拟直接 `sd…` 分区、无转义路径及有限可选字段，不支持映射设备、节点别名、复杂转义、只读根或缺来源的快照。关键信息缺失不降级为按名匹配。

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

## 复跑和首错

仓根，前四条仅用 Python 标准库回放，不启动客体。最后一条可选，需本机冻结输入、静态 arm64 交叉 libc、GCC 15.2.0、GNU cpio 2.15、e2fsprogs 1.47.2 及 QEMU 10.2.1；每次四个客体，不直接运行客体脚本。

```bash
set -eu
python3 -B forensic/scripts/test-h2-early-root.py -v
python3 -OB forensic/scripts/test-h2-early-root.py -v
python3 -B forensic/scripts/test-h2-early-mount.py -v
python3 -OB forensic/scripts/test-h2-early-mount.py -v
python3 -B forensic/scripts/h2_early_mount.py
```

- 首版合成固定编号及 RAM 改名、改设备号和挂载 ID 各 1 组。拒收数：3 段 × 11 行 × 删除、重复、错挑战、错启动 = 132；阶段及身份 13、独立锚错配 6、实参歧义 5、设备/挂载等错配 37、5 个覆盖点双行序 10，共 203。覆盖及同盘子目录都不靠行序挑选。
- 辅助自查的内联脚本初次因换行转义报 `SyntaxError`，随后链接正则误得元组报 `AttributeError`。改为保留转义和单捕获组，复核 21 个本地链接、行号范围和小节标题。仅检查文档，不参与归属判定。
- 首轮 **7/8**，`test_stage_and_external_binding: Refused not raised`：误把外部 FS 预期和所有观测一起换成另一合法 UUID。拆成固定外部值与整套同改两种对照，后者 6/6 无法识别。不能认证输入来源、发现全套伪造/漏报、证明镜像执行或排除同一物理位置原样回灌。没有把合成回执当真机读回；[早期见证](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口) 的实际写入、断电留存、事件与复位原因均未证实。
