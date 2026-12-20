# #929 kdump/kexec-on-panic 在本机落地的四个硬约束（`kexec_file_load` only、未压缩 Image、`crashkernel=` 在 boot.img cmdline、崩溃内核别跑 systemd）

**背景（2026-12-14，T134 ② 收尾）**：`pstore/blk` 在 panic 上下文写不了 UFS（`#928`）⇒ 改走 kdump。
最终**实测绿**：注入 panic ⇒ 崩溃内核把 panic dmesg（227–229 KiB / ~2230 行）与完整 vmcore（189 661 128 B，
kdump-compressed 头 `KDUMP   `）落到 `/var/crash/` ⇒ 报告 `reports/kdump-panic-capture-20261214.md`。

**四条硬约束（每条都是踩出来的，不是读文档得出的）**

- **本内核只有 `CONFIG_KEXEC_FILE=y`，没有老的 `kexec_load`** ⇒ `kexec -p` 必须显式
   `--kexec-file-syscall`（否则 ENOSYS）。`kdump-config` 默认拼的是老 syscall，所以它的
   `KDUMP_KEXEC_ARGS` 必须补这一项，或者干脆不用 kdump-tools（本站的做法：见约束 4）。
- **`kexec_file_load` 只吃未压缩 `Image`**（`Image.gz` 直接被 `image_probe()` 判 `-ENOEXEC`）；
   同一原因见 `scripts/kexec-boot.sh` 头注。设备侧要放 `Image-<UTS>`（65 MB），不是 `/boot/vmlinuz-*`。
- **预留只来自 boot cmdline**：`arch_reserve_crashkernel()` → `parse_crashkernel(boot_command_line…)`
   （`arch/arm64/mm/init.c:100-117`），`/sys/kernel/kexec_crash_size` **只能缩不能长**
   ⇒ 必须在 **boot.img 的 cmdline** 里加 `crashkernel=1024M`（vk210，`out/kernel-r100/`，纯重打包、内核字节不变）。
   实测预留落点：`crashkernel reserved: 0xbbe000000-0xbfe00000 (1024 MB)` +
   `crashkernel low memory reserved: 0xe8c00000-0xf0c00000 (128 MB)`，`kexec_crash_size = 1 207 959 552`，
   `MemTotal` 14 870 → 14 048 MiB。**没有这一项时 `kdump-config show` 只会说 `no crashkernel= parameter ... failed!`**。
- **崩溃内核不要跑发行版那套 dump 流程**：kdump-tools 的 dump 侧要起 systemd（`systemd.unit=kdump-tools-dump.service`），
   一旦 dump 环境起不来，机器停在「没有 ssh 的崩溃内核」里 ⇒ **只能用户长按电源键**。
   本站改用自建最小 initrd（`scripts/make-kdump-initrd.sh`：静态 busybox + 一份 `/init`），
   **无论成败都自己 `reboot -f`**；装载由 `/usr/local/sbin/elden-kdump-load.sh` 每次开机做一次
   （`kexec -p` 只活在当前 boot）。

**另外一条 makedumpfile 的坑（同批实测）**：`makedumpfile 1.8.0` 对 `7.4.0-rc6` 会告警
`The kernel version is not supported`；`--dump-dmesg` 照常可用，但
**`-F -c -d 31` 会 `rc=1` 且一行输出都不打**（静默失败），去掉 `-F` 的 `-c -d 31` 正常产出 vmcore
（189 MB，判据 = 文件头 `KDUMP` + `vmcore_rc=0`）。⇒ 命令行的 rc 与「尾部输出」必须一起落盘，
否则「为什么没有 vmcore」只能靠猜。

**判据（机检，别只看"重启回来了"）**
- `cat /sys/kernel/kexec_crash_loaded` = `1`（装载成功），`kexec_crash_size > 0`（预留存在）。
- 空跑（`elden_kdump_rehearse=1`，QEMU `scripts/qemu-kdump-initrd-rehearse.sh` + 真机同一 initrd）：
  盘里出现 `/var/crash/.kdump-rehearse-<ts>` 且内容含本次崩溃内核 UTS ⇒「findfs LABEL → mount rw → 写盘 → 自己重启」全链通；
  **阴性对照** = 不带该 flag 时盘里没有任何件。
- 真 panic：`/var/crash/dmesg-kdump-*.txt` 里 `grep -c 'Kernel panic' = 1`；
  **阴性对照** = vk209（无 `crashkernel=`）同一注入方式下 `/var/crash` 无任何 dump 件。

**指针**：`reports/kdump-panic-capture-20261214.md` · `.pi/plans/2026-12-14-kdump-panic-capture.md` ·
`scripts/make-kdump-initrd.sh` / `scripts/kdump-load.sh` / `scripts/qemu-kdump-{crashkernel,initrd-smoke,initrd-rehearse}.sh` ·
`packaging/elden-userland/`（`services.tsv` 的 `kdump-load`、`files/usr/local/sbin/elden-kdump-load.sh`、`files/etc/default/kdump-tools`）· 上游 `#928`
