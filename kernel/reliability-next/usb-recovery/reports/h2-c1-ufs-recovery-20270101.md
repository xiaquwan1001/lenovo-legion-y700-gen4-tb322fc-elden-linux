# H2-C1 A4.6：QEMU UFS-PCI 跨启动恢复与拒写（2027-01-01）

**4/4 场景符合预期，独立复跑 4/4。** 两组合计：正常重启后恢复 2/2、ARM 后中断再恢复 2/2；相邻字节或分区末字节变化共 4/4 拒写，恢复客体共发出 0 条 WRITE。新增真机 0 次，未部署。**能恢复原块不等于自动重启成功**，也不能据此认定真机掉电安全或 H2-C1 根因。

## 两个启动之间检查什么

[A4.0](../../../usb/reports/dwc3-v19-h2-c1-a4-recovery-20261231.md) 用普通文件替身检查恢复分支；[A4.5](h2-c1-ufs-pci-20270101.md) 在无分区的 1 MiB LU 上检查 WLUN 关机。[本次运行器](../../../../forensic/scripts/h2_ufs_recovery.py) 只接收冻结的 ufs2 Image、见证和 PCI 模块、新目录及场景名，没有传入现有盘的选项。[输入摘要](artifacts/h2-c1-a46-ufs-recovery-20270101/inputs.sha256)含见证、PCI 前端、控制脚本和 BusyBox。QEMU 10.2.1、单 LU、无网络；每轮两个进程、两个独立 boot UUID，共用该轮 challenge 和新建的 `blk.raw`。

1. **写前**：由 challenge 合成 128 MiB LU，4 KiB 逻辑块，保护 MBR、GPT 双表、`sda15`（LBA 256 起、`pstoredump` 125829120 B）。每个数据块带位置标记。宿主另存头 6 / 尾 5 LBA 和全分区，执行[冻结控制脚本](../../../usb/scripts/hs-mux-h2-ufs-late.sh)中的 `verify_gpt` 检查体。客体各自识别 PCI `1b36:0013`、`sda`、WLUN、分区几何与标签，核对两表和全分区哈希。
2. **写入客体**：执行该脚本 `guard` 的 `arm` 段，沿用 `debug=1`。从宿主读盘联验 ARM、身份、控制器写和同步；检查除 512 B 见证外整盘无变化。`restart` 才发 `ok`，核对 GO、唯一 PL011 `<0>` 原行、严格 LINE、WLUN 返回值、控制器轨迹和 QMP `guest-reset`。其余三臂在已验 ARM、发 `ok` 前由宿主结束该 QEMU，要求 rc=-9、无 GO/重启行/复位事件、最终帧与 ARM 全等。两类都等进程退出并重新核盘。
3. **恢复客体**：同 Image 另做 initrd，不含见证模块、写入端 PID 1 或整分区备份，只带原首块 4096 B 及预期摘要。新进程启动前，宿主先锁定 `SHA256(最终帧 || 原备份[512:])`。负例在此后只翻转指定字节的最低位，不改变预期值。客体执行 `guard` 的 `restore` 段；`H2-RECOVER` 末列是预期值，`H2-HASH` 来自守卫实际比较或读回时的 `hash "$p"`。不是任意非零退出都能计为拒写。
4. **独立判据**：恢复要求一次 `WRITE(10)` → `SYNCHRONIZE CACHE(10)` → 再读、全分区 SHA 回原值；拒写要求实读恰为该处单字节变更后的全分区 SHA、`H2-STOP 1`、无写。两者都须有独立的关机同步、WLUN STOP、QMP `guest-shutdown`。宿主再核整盘 SHA，分别须等于初始盘或保留变化的盘。控制器只报告 opcode，不报告本次写入的长度和位置；4096 B 范围来自守卫 `dd` 参数和整盘核对，不从 opcode 推断。

## 主矩阵与回放

表中为整盘 SHA-256 前 12 位。每个目录含两个 PL011 片段（从 PCI 模块加载起，CRLF 转 LF）、两份完整控制器轨迹和 `run.json`（含原始扇区十六进制、QMP、时间边界、输入与读回摘要）。

| 场景 | 初始 → 恢复启动前 → 恢复退出后 | 第二个客体 WRITE(10) | 证据 |
|---|---|---:|---|
| 正常重启 | `e100d7e398ba` → `3a72a5969ddb` → `e100d7e398ba` | 1 | [LINE 与关机](artifacts/h2-c1-a46-ufs-recovery-20270101/restart/writer.txt)、[读回](artifacts/h2-c1-a46-ufs-recovery-20270101/restart/rescue.txt) |
| ARM 后中断 | `63d39c7f70b2` → `9753ab714d31` → `63d39c7f70b2` | 1 | [无 GO、无复位](artifacts/h2-c1-a46-ufs-recovery-20270101/cut/run.json)、[写后再读](artifacts/h2-c1-a46-ufs-recovery-20270101/cut/rescue-scsi.txt) |
| 中断后改变分区偏移 512（同一 4 KiB 块） | `26aa634ea2fe` → `f930abb7c215` → `f930abb7c215` | 0 | [实读与 STOP](artifacts/h2-c1-a46-ufs-recovery-20270101/adjacent/rescue.txt)、[控制器](artifacts/h2-c1-a46-ufs-recovery-20270101/adjacent/rescue-scsi.txt) |
| 中断后改变分区偏移 125829119 | `0e48b1787a61` → `b344d1b85618` → `b344d1b85618` | 0 | [实读与 STOP](artifacts/h2-c1-a46-ufs-recovery-20270101/drift/rescue.txt)、[控制器](artifacts/h2-c1-a46-ufs-recovery-20270101/drift/rescue-scsi.txt) |

[第二组摘要](artifacts/h2-c1-a46-ufs-recovery-20270101/repeat.tsv)另计。两组共 16 个 boot 和 8 个 challenge 不重复；正常轮严格窗口均为 `328/328/329`，扫描分别为 259040、332016 ns。两组本地均复核完整串口、备份及最终盘。干净检出只回放主矩阵的文本和由 challenge、帧重建的盘摘要，不声称复算未入库的完整开机串口。共用运行器的[原有三组 QEMU 对照](artifacts/h2-c1-a46-ufs-recovery-20270101/regression.tsv)各 5/5：ufs1 PCI、ufs2 PCI、ufs2 virtio。

仓根运行：[新回归](../../../../forensic/scripts/test-h2-ufs-recovery.py) 7 组（含错盘、错位置、跨轮、伪中断、缺同步或读回、拒写却发写命令）；原 PCI 8、帧 8、包 10、预检 8、文件隔离 40。初次提取轨迹解析器遗留旧变量名，原 PCI 回放报 `NameError`；改用传入的 `trace` 后重跑。生成的 8 个 initrd 中 `init`、`guard` 共 16 份经 `shellcheck -s sh` 检查；BusyBox `read -t`、kprobe 字面 `$retval` 和逐条打开 tracefs 的重定向在模板处单独标注。

```sh
set -eu
python3 -B forensic/scripts/test-h2-ufs-recovery.py
python3 -B forensic/scripts/test-h2-ufs-pci.py
s=kernel/usb/scripts
for f in h2-ufs-late-verify-test h2_ufs_bundle_test hs-mux-h2-a4-preflight-test hs-mux-h2-ufs-late-test; do
    python3 -B "$s/$f.py"
done
```

另起 QEMU 需本地冻结构建、`device/out/initramfs-slim.cpio.gz`、cpio 和 musl 交叉工具链；每组 4 轮约 1 GiB。仅合成盘，不接设备：

```sh
set -eu
h=device/out/h2-ufs-late-v2
k=$h-k
t=$(mktemp -d "$h/recovery.XXXXXX")
cp "$k/drivers/ufs/host/ufshcd-pci.c" "$t/"
printf 'obj-m := ufshcd-pci.o\n' > "$t/Kbuild"
KDIR="$k" JOBS=1 bash kernel/build/scripts/build-kernel.sh M="$PWD/$t" modules
for c in restart cut adjacent drift; do
    python3 -B forensic/scripts/h2_ufs_recovery.py "$k/arch/arm64/boot/Image" \
        "$h/bundle/h2_blk_late.ko" "$t/ufshcd-pci.ko" "$t/$c" "$c"
done
```

## 边界

只提取摘要固定的存储检查体。以 `linux,dummy-virt`、devtmpfs 固定分区代替生产机型/槽/身份与 udev 链接，BusyBox 用 `readlink -f`，未执行真实传输、部署、桥锁或救援。保留 A4.5 的七条探测期诊断和两条寄存器限制。结束 QEMU 不等于切断真实 UFS 电源，宿主缓存仍在；本次也没有模拟写到一半、并发写者、SM8750 PM、systemd/Plymouth 或 fenced。**[A4.1](../../../usb/reports/dwc3-v19-h2-c1-a4-preflight-20261231.md) 默认仍 `VETO`（rc=1）。** 仍缺 UFS 健康对照编排、同机保存与恢复演练、独立现场救援及逐轮授权。本轮不能计入 A4.C、A4.F 或 `timeout1`，未改真机入口。
