# H2-C1 B13：切到第二个 `/init` 后，PID 1 还看得到 `/run` 里的见证吗？（2027-01-01）

**4/4 次执行第二段 `mnt` 后仍见原挂载。直接交接的 2/2 次，PID 1 从 `/run` 加载临时服务，脚本读到本轮标记并留下回执；额外挂一层 tmpfs 的 2/2 次，原路径和回执均不可见，PID 1 报 `NoSuchUnit`。** 两臂 4/4 都读到原包 `systemd-udevd.service` 的 `FragmentPath` 和 `LoadState=loaded`，不等于 active。结果只针对无盘 QEMU。真机是否保留 `/run` 未证实，未上机、未部署；不改变 [C1 早期见证设计](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口)或准入。

## 两句注释，哪句符合当前代码？

- [第 69 行](../../distro/initramfs/init#L69)说两个阶段都能看见，前提是 [两次 `/init` 之间的移动](../../distro/initramfs/init#L466)成功，之后也没有覆盖。实际第 488 行 `mount --move /run /newroot/run` 失败只 `warn`，不是保证；第 467 行也要先找到可执行的 `/newroot/init`。测试只模拟选择 `/init` 且移动成功的分支，任何移动失败都拒收。
- [第 212–227 行](../../distro/initramfs/init#L212)的 `mnt` 先执行 `grep -qs " $_m_tgt " /proc/mounts && return 0`。在 `/proc` 已移交、`grep` 可用且表中有 ` /run ` 时，[第 235 行](../../distro/initramfs/init#L235)虽再调用 `mnt tmpfs tmpfs /run`，却不会再调 `mount`。这段检查不核源、类型、层数或内容；即使已被覆盖也能命中。若读表失败或不命中，才会尝试挂载。没有把那个失败分支当作本次反例实测。
- [第 355–356 行](../../distro/initramfs/init#L355)称盘根 `/init` 会盖上新 tmpfs，这不是上述成功路径的行为。反例在相同 `mnt` **之后**额外执行一次 `mount -t tmpfs tmpfs /run`，演示那句话描述的后果；不是 `remount`，也不是证明真机有这条命令。覆盖不等于旧数据被删。

## 盘根与 RAM 包不是同一份 `/init`

[输入原文](artifacts/h2-c1-early-handoff-20270101/inputs.txt)前五行：按冻结 UFS2 清单核 `readback/ramdisk`，只取 `init` 到内存，34,584 B、SHA-256 `47af5f7d5400…`。仓内 [initramfs 源](../../distro/initramfs/init)和 [用户态打包源](../../distro/packaging/elden-userland/files/init)逐字相同，35,482 B、`09357417fbd3…`。全文对比只有第 137 行注释路径和第 644 行起的 ttyGS0 分支两处差异（包内无条件 respawn）。[构建门](../scripts/h2_early_handoff.py#L40)锁两份全文摘要，并核 69–70、212–227、230–235、355–356、466–474、483–500 以及 681–686（包内 670–675）逐段相同；只把 212–227 和 230–235 原行放入客体函数。整份板级脚本不入客体、不执行。

[B1 两次 C1 选行](artifacts/h2-c1-early-handoff-20270101/disk.txt)取自既有离线 JSONL，对照[覆盖表](../../kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/coverage.tsv)两份 SHA-256。行号从 1 起，核 `_BOOT_ID` 前缀、`_TRANSPORT=kernel`，只摘解码后的 `MESSAGE`，版本行截在编译选项前。第 1515 / 1517 行在切根前均报 `/init size=35482 sha=09357417fbd3 shebang=#!/bin/sh`，**长度已与 RAM 包不同**，长度和 12 位 SHA 前缀都与仓内相符。随后均有 `on_initramfs=0`、交给 `/sbin/init` 和 systemd 263-1。日志只给短摘要和版本字符串，不证明盘根脚本或 ELF 与仓内全文相同，更未记录 `/run` 层数、inode 或临时单元。`ext2/ext3` 保留日志原词，不据此改判文件系统。

## 如何分开看挂载、文件和 PID 1

[客体脚本](../scripts/h2_early_handoff.sh)用 BusyBox 真正 `switch_root /newroot /init`，第二个 `/init` 再 `exec /sbin/init`。`ram` 为移动前，`switched` 为第二段入口，`checked` 为复跑伪文件系统段后，`handoff` 为交给 systemd 前，`audit` 为 systemd 启动的独立服务。两次根都是内存，根 `dev:ino` 从 `3:1` 变为 `31:1`；用不复制到新根的 `/b13-ram` 分段，**没有**靠 [root_phase_disk](../../distro/initramfs/init#L101) 把 tmpfs 当磁盘。预挂 proc/sys/dev，不跑板级 preflight、模块、USB、SSH、恢复或 trace 路径。

| 原文（各自独立启动） | `ram → switched → checked` | `handoff → audit` 的 `/run` | PID 1 / 执行回执 |
|---|---|---|---|
| [正 1](artifacts/h2-c1-early-handoff-20270101/pair1.txt#L5) `40502670`、[正 2](artifacts/h2-c1-early-handoff-20270101/pair2.txt#L5) `ea9f14e9` | 均单层 `30:1` | 均单层 `30:1` | `/run/systemd/system/b13-observe.service`，`seen=` 本轮 UUID |
| [反 1](artifacts/h2-c1-early-handoff-20270101/pair1.txt#L68) `202513b8`、[反 2](artifacts/h2-c1-early-handoff-20270101/pair2.txt#L68) `b9669b24` | 均单层 `30:1` | 均两层、顶层 `32:1` | `rc=-2 org.freedesktop.systemd1.NoSuchUnit`，无回执 |

1. 每点保留 `/proc/mounts` 的 ` /run ` 原行和 `stat %d:%i`。反例中两行都是 `tmpfs /run tmpfs rw,relatime 0 0`，看一次 grep 成功或只看 inode `1` 都分不出覆盖。只在同一启动内比较对象。
2. 第一段放入含 boot ID 的标记、服务、脚本和 `.wants` 链接。前三项原 `dev:ino` 为 `30:5/6/7`，核内容或摘要、模式及链接目标。正例保留到审计，脚本核本轮标记后才写 `seen`；反例在交接前已四项全不可见。不是把看到标记当作单元可用。
3. 不让被覆盖的东西自己报告失败。`b13.target`、`b13-audit.service` 和[查询器](../scripts/h2_early_handoff.c)都在 `/usr`，目标通过 `/run/systemd/system/b13.target.wants/` 引入临时服务；仅让它排在夹具审计前，不给 udevd 加顺序边或钩子。审计以 root 直连 `/run/systemd/private`，核 `SO_PEERCRED` PID 1、UID 0，前后无公共总线 socket；只调用 `GetUnit` 和属性 Get，不主动加载。两个控制单元和 udevd 的路径均须在 `/usr/lib/systemd/system/`。单独的 `NoSuchUnit` 只表示查询时没加载，不是挂载证据。

## 复跑与拒收

仓根执行。前两条无需本机缓存；最后一条只调用宿主 Python，一次顺序起正反两个客体，重跑一次可取第二对。勿在宿主执行客体脚本。

```bash
set -euo pipefail
s=forensic/scripts
python3 -B "$s/test-h2-early-handoff.py" -v
shellcheck -s sh "$s/h2_early_handoff.sh"
python3 -B "$s/h2_early_handoff.py"
```

- [离线测试](../scripts/test-h2-early-handoff.py) 6/6，四个不同 boot ID，276 个拒收断言：首对两臂正文 119 行逐行删除或重复 238 个，错臂及改臂名 8 个，挂载、标记、内容、错轮、路径、权限、对端、查询结果互换等 22 个，源码漂移或错包 8 个。测试对 `disk.txt` 仅核选行所列摘要和身份，不用选行反证完整原件。
- [运行时判据](../scripts/h2_early_handoff.py#L131)与离线回放共用，成功末行 `B13 pair keep=visible cover=hidden`。首对先采后回放；第二对带完整判据复跑，输入 42 行相同，均为 `dcbc8874…` initrd。每臂先列 argv 和 PL011 两段匹配文本，再列 hvc0 全文和返回码，不按跨通道行序计时。只看 `rc=0` 会把反例也算作可见。
- 复用 [B5](h2-c1-early-unit-20270101.md)、[B6](h2-c1-early-udevd-20270101.md) 固定本地输入，另需 `device/out/h2-ufs-late-v2/bundle/{SHA256SUMS,readback/ramdisk}`。Image `0d62a2a8…`，A1 cpio `03e8173c…`，arm64 systemd/udev 263-1。Python 3.14.4、GNU cpio 2.15、交叉 GCC 15.2.0、QEMU 10.2.1、ShellCheck 0.11.0。只读缓存，临时目录组装，缺件即停。两臂只换 `b13=keep/cover`，2 vCPU、宿主亲和力至多 2 CPU，单次 60 s，审计 20 s，查询器 10 s，单方法 1 s。无盘、无网络、无共享目录、无透传或宿主挂载。
- 辅助检查：首次临时链接检查命令转义有误，报 `AttributeError: 'tuple' object has no attribute 'partition'`。改用单捕获组后复核 25 个本地链接的目标文件和行号范围，另对照小节标题；不涉及客体或采样。

这是 [B5 直接交给 systemd](../scripts/h2_early_unit.sh) 未覆盖的中间一步，不是完整 Debian 启动图。只问单元能否加载和执行，不测 udevd 激活前沿、[跨启动文件](h2-c1-early-file-20270101.md)、突然复位或真实 UFS。客体采完强制关机，不能回答回退轮是否越过 8.628183 s、为何复位。
