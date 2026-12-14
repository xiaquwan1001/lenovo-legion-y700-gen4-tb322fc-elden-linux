# PLAN — T134 ② 最后一公里：kdump / kexec-on-panic 把 panic 现场写盘

> 立项 2026-12-14（接 `out/kernel-r99` vk209）。前置结论（`reports/pstore-blk-partition-20261214.md` §S6、`PITFALLS #928`）：
> `pstore/blk` 在 panic 上下文（IRQs off）被 `psblk_generic_blk_write()` 拒写 ⇒ panic 现场留不住。
> 本计划走 **(A) kdump**：panic 时 kexec 进「崩溃内核」，由它在**正常中断环境**下把 `/proc/vmcore` 落到 UFS，
> 完全不依赖 panic 上下文写盘。**(B) 自研 UFS panic_write 本计划不做**（需先宿主/QEMU 验证提交路径，代价高、收益窄）。

## 0 现查事实（2026-12-14 15:1x，全部本轮实测）

| 事实 | 读数 / 来源 |
|---|---|
| 现役内核已具备 kdump 所需全部 config | `out/kernel-r99/obj/.config`：`CONFIG_KEXEC_FILE=y`、`CONFIG_CRASH_DUMP=y`、`CONFIG_PROC_VMCORE=y`、`CONFIG_CRASH_RESERVE=y`、`CONFIG_VMCORE_INFO=y`、`CONFIG_SCSI_UFSHCD=y`、`CONFIG_SCSI_UFS_QCOM=y`（UFS **内建**，崩溃内核不需要 rootfs 模块） |
| **没有 `crashkernel=`** ⇒ 预留区为 0 | 设备 `/sys/kernel/kexec_crash_size` = `0`；`/proc/cmdline` 无 `crashkernel=`（boot.img cmdline，`out/kernel-r99/boot-elden-pstoreblk.manifest`） |
| ⇒ **不需要重编内核**，只需重打 boot.img（改 cmdline） | arm64 预留走 `arch_reserve_crashkernel()` → `parse_crashkernel(boot_command_line…)`（`out/kernel-r99/wt/arch/arm64/mm/init.c:100-117`） |
| 设备侧软件已就位 | `kdump-tools 1:1.10.9`、`kexec-tools 1:2.0.32`、`makedumpfile 1:1.8.0`、`/lib/systemd/system/kdump-tools-dump.service`；`kdump-config show` = `no crashkernel= parameter in the kernel cmdline ... failed!`，`crashkernel suggested size: 569M` |
| 设备内存 | MemTotal 14 870 MiB、可用 10 740 MiB ⇒ 1 GiB 预留可接受（后续可收到 640M） |
| `/boot` 里的 kdump 目标**是老的 7.3.6** | `/var/lib/kdump/vmlinuz -> /boot/vmlinuz-7.3.6-…ga6726a2def8f`、`initrd.img-7.3.6…`（12-01）⇒ 必须改指当前核 |
| 正常启动用 boot.img 里的 ramdisk（`elden_root=LABEL=linux`） | `/proc/cmdline` 有 `elden_root=LABEL=linux`；`out/ramdisk-vk181-working.cpio.gz` |
| rootfs | `/dev/sda17` ext4 `rw,noatime`、`LABEL=linux`、190G/26G free |
| qemu 复刻件在 | `scripts/qemu-full-chain-smoke.sh`（AAVMF+GRUB 全链）、`out/initramfs-slim.cpio.gz`（静态 busybox 1.38 aarch64）；宿主 28 线程 |

## 1 判据（每条都要有判别力 + 阴性对照）

- **J1 预留生效**：`cat /sys/kernel/kexec_crash_size` = 预留字节数；`/proc/iomem` 里出现 `Crash kernel` 区间；MemTotal 相应下降。
- **J2 崩溃内核能启动**（不注入 panic 的对照）：`kexec -e` 直接跳进崩溃内核 → 能起 systemd、跑完 dump service、干净重启回主核（**不产出 vmcore**）。
- **J3 panic 现场落盘（主判据）**：`echo c > /proc/sysrq-trigger` → 重启后 `/var/crash/*/dmesg.*` 或 `vmcore` 存在，且 dmesg 里含 `Kernel panic` 与 panic 前最后几行（`uptime` 显著超过 vk209 那次的 73.5 s 起算点是错的——判据是**含 panic 消息本身**）。vk209 的阴性对照 = 同样注入 panic 时无任何 dump 件。
- **J4 不伤害正常启动**：正常 boot 时间与 `systemctl --failed` 不变（0 failed）；不多出垃圾件；`check-doctor FAIL=0`。
- **J5 回滚可执行**：`crashkernel=` 只是 cmdline 一项；回滚件 = `out/boot-elden-vk209.img`（boot_b 现役件）。

## 2 执行顺序（S 步，每步单独验收）

- **S0 QEMU 预检（宿主，先过 QEMU 再上机）**：`qemu-system-aarch64 -M virt -M acpi=off -kernel out/kernel-r99/obj/arch/arm64/boot/Image -initrd <test-initrd> -append "crashkernel=1024M …"`；
  判据 = 内核在这条 cmdline 下**能起来**（不因预留 panic）、`/sys/kernel/kexec_crash_size` = 1073741824、`/proc/iomem` 有 `Crash kernel`；阴性对照 = 去掉 `crashkernel=` ⇒ 该值 0。
  出件 `out/kdump-20261214/qemu/`（serial log + initrd 构造脚本 + 判据脚本）。
- **S1 重打镜像（vk210）**：不改内核，复制 `out/kernel-r99/make-boot-img.sh` 为 `out/kernel-r100/`（复用 r99 `obj/`），cmdline 追加 `crashkernel=1024M`；门 = `assert-kernel-sane.sh` + 打包后 lib 内 cmdline 回读。
- **S2 上机 + 预留读数**：`scripts/flash-b.sh out/kernel-r100/boot-elden-kdump.img --reboot`；读 J1；阴性对照（回 vk209 时不预留）已由现役件本身提供。
- **S3 崩溃内核就位（对照 J2）**：设备侧 `/etc/default/kdump-tools` 把 `KDUMP_KERNEL` 指到当前未压缩 `Image`（`kexec_file_load` 只吃 Image，见 `scripts/kexec-boot.sh` 头注）、`KDUMP_INITRD` 用 boot.img 的 ramdisk（或 `mkinitramfs -k <UTS>` 产物）、`KDUMP_CMDLINE` 补 `elden_root=LABEL=linux`；`kdump-config load` 后 `kdump-config show` 判 `ready to kdump`。
  对照 J2 = 用 `kexec -e`（非 `-p`）直接跳进该崩溃内核 + 同一 cmdline，验证它能起用户态并回到主核。
- **S4 注入 panic（J3）**：`kexec -p` 已装 → `echo c > /proc/sysrq-trigger` → 等重启 → 收 `/var/crash/`。
- **S5 固化**：设备侧真源进 `packaging/elden-userland/`（`options`/`services.tsv`/`extra/`），加 `scripts/kdump-load.sh` 与设备侧 gate；报告 `reports/kdump-panic-capture-20261214.md`；`PITFALLS` 新号；vk 账 vk210；`TASKS/next/T134.md` ② 改写。
- **S6 收尾**：`check-doctor` / `shipcheck` / 索引生成 / commit+push。

## 3 风险与边角

- **R1 崩溃内核起不来 ⇒ 只有重启自恢复**：`panic=15`（主核）/ kdump cmdline `panic=5`（崩溃内核）都在；ABL/PMIC 硬看门狗按 `T134` 禁区分不开，**最坏是 hang 需用户长按**（`TASKS/HUMAN.md` H55 已有口径）⇒ S3 先用**非 panic 的普通 kexec**验证同一条链路，把 hang 风险留在可观测阶段。
- **R2 预留吃掉 1 GiB**：`[MemTotal]` 会掉 ~1 GiB；先 1024M 保证 systemd 整套起得来，稳定后再试 640M（kdump-tools 建议 569M）。
- **R3 `crashkernel=` 位置**：arm64 自动摆放（`reserve_crashkernel_generic`），本机 DDR 由 ABL 训练但 `/proc/iomem` 已把大段列 System RAM（`0x8c0000000-0xbffffffff` 511 MiB×N）⇒ 只要 memblock 认作 System RAM 就能放；S0 QEMU + S2 真机读数双证。
- **R4 崩溃内核写 rootfs 的脏状态**：ext4 走 journal 恢复，kdump-tools 标准路径；若 mount `noload` 失败改只写 `dmesg`（`makedumpfile --dump-dmesg`）到已挂载分区。
- **R5 不要在 printk / pstore 前端加打印**（`PITFALLS #928`）；诊断一律「读分区/读 /var/crash」。
- **R6 与另一会话的文件域**：它只写 `reports/pstore-blk-console-storm-20261214.md`；本计划动 `out/kernel-r100/`、`out/kdump-20261214/`、`packaging/elden-userland/`、`scripts/kdump*`、`reports/kdump-panic-capture-20261214.md`。

## 4 执行结果（2026-12-14 收口，逐条对 §1/§2 验收）

| 步 | 结果 | 读数 |
|---|---|---|
| S0 QEMU 预检 | ✅ | `scripts/qemu-kdump-crashkernel.sh` rc=0；正例 `QEMU-CRASHKERNEL=1073741824` + `Crash kernel` iomem 行，负例 `0` + 无 iomem 行 |
| S1 重打镜像 | ✅ | `out/kernel-r100/boot-elden-kdump.img` 86 257 664 B sha `a2d12541…`（O_DIRECT）；门 PASS=7 FAIL=0（G1 内核 sha 与 r99 相同、G3 其余 cmdline 逐字不变、G5 阴性对照必红） |
| S2 上机 + 预留 | ✅ | `crash_size=1 207 959 552`；`crashkernel reserved: 0xbbe000000-0xbfe00000 (1024 MB)` + low `0xe8c00000-0xf0c00000 (128 MB)`；`MemTotal` 14 870→14 048 MiB |
| S3 崩溃内核就位 | ✅ | `kexec -p --kexec-file-syscall --initrd=initrd-kdump.cpio.gz Image-<UTS>`；`kexec_crash_loaded=1`；`kdump-config show` = ready（但**未采用** kdump-tools：`USE_KDUMP=0`） |
| J2 空跑 | ✅ | 真机 `/var/crash/.kdump-rehearse-19700128T155519Z`（138 B，含崩溃内核 UTS）；QEMU `rehearse` 5/5 |
| S4 注入 panic | ✅ | 4 次注入；`dmesg-kdump-*.txt` 227 877–228 862 B / 2 234–2 245 行，`Kernel panic - not syncing: sysrq triggered crash`；最后一轮 vmcore 189 661 128 B（`vmcore_rc=0`，`-F` 变体静默 rc=1 ⇒ 去掉 `-F`） |
| S5 固化 | ✅ | `packaging/elden-userland`：`kdump-load` 服务 + `files/usr/local/sbin/elden-kdump-load.sh` + `files/etc/default/kdump-tools`（`USE_KDUMP=0`）；设备 enable 后 `Result=success`；`verify.sh --offline` FAIL=0 WARN=0 |
| S6 收尾 | ✅ | `reports/kdump-panic-capture-20261214.md`、`PITFALLS #929/#930`、vk210、`TASKS/next/T134.md` ② 改写 |

**与 §3 风险的对照**：R1（崩溃内核起不来 ⇒ hang）→ 用「非 panic 的普通 kexec 空跑 + 无条件 `reboot -f` + reboot 失败无限重试」把风险前移到可观测阶段，实测真机一次通过；
R2（1 GiB 太贵）→ 保持 1024M，欠账记「可试 640M」；R3（预留位置）→ 自动摆放落在 System RAM 高位段 `0xbbe000000`，实测可用；R4（rootfs 脏状态）→ ext4 journal 正常恢复，4 次注入无异常；
R5（printk 路径打印）→ 本 lane 一行内核改动都没有，不触发 `#928`；R6（文件域）→ 与旁观会话无交集。
**新的坑（未预见）**：`makedumpfile -F` 静默 rc=1（`#929`）、取证脚本三类自伤（`#930`）。
