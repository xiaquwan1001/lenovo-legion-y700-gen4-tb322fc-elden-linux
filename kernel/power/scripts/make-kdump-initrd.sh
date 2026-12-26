#!/bin/bash
# make-kdump-initrd.sh — 生成「崩溃内核」用的最小 capture initrd（T134 ②，kdump）
#
# 为什么不用 kdump-tools 自带的 initrd：本站的崩溃内核要走 **我们自己的落盘逻辑**
# （不依赖 systemd / kdump-tools-dump.service，且**无论成功失败都必须重启**——否则
# 机器停在「只有 dump 环境、没有 ssh」的状态就只剩用户长按电源键一条路）。
#
# 判据（跑完自己打印，供 gate 抓）：
#   * initrd 里只有 busybox（静态 aarch64）+ /init 一份脚本，无内核模块依赖
#   * QEMU 里以「无 vmcore」路径启动时必须打印 `KDUMP-CAPTURE: NO-VMCORE` 并自己重启
#     （= 阴性对照：没有 vmcore 时不产出任何落盘件）
#
# 用法：bash kernel/power/scripts/make-kdump-initrd.sh [--out DIR]
#   产物：<out>/initrd-kdump.cpio.gz + .manifest（sha256/大小/来源）
#   env：BBSRC = 取静态 busybox 的来源 cpio.gz（默认 device/out/initramfs-slim.cpio.gz）
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
OUT=${OUT:-$ROOT/device/out/kdump-20261214}
BBSRC=${BBSRC:-$ROOT/device/out/initramfs-slim.cpio.gz}
while [ $# -gt 0 ]; do
	case "$1" in
		--out) OUT=$2; shift 2 ;;
		-h|--help) sed -n '2,16p' "$0"; exit 0 ;;
		*) echo "unknown arg: $1" >&2; exit 2 ;;
	esac
done
mkdir -p "$OUT"
W=$(mktemp -d /tmp/kdump-initrd.XXXXXX)
trap 'rm -rf "$W"' EXIT

# --- 1) 取静态 aarch64 busybox（不交叉编译：直接复用项目里已验证的静态件） ---
[ -f "$BBSRC" ] || { echo "缺 busybox 来源：$BBSRC" >&2; exit 2; }
mkdir -p "$W/src"
( cd "$W/src" && zcat "$BBSRC" | cpio -idm --quiet bin/busybox )
BB="$W/src/bin/busybox"
file "$BB" | grep -q 'aarch64.*statically linked' || {
	echo "busybox 不是静态 aarch64：$(file "$BB")" >&2; exit 2
}

# --- 2) 装 initramfs 骨架 ---
R="$W/root"
mkdir -p "$R"/{bin,proc,sys,dev,mnt,tmp,run}
install -m 0755 "$BB" "$R/bin/busybox"

cat > "$R/init" <<'INIT'
#!/bin/busybox sh
# elden kdump capture init（由 kernel/power/scripts/make-kdump-initrd.sh 生成；真源就是那个脚本）
#
# 这个 init 只在**崩溃内核**里跑：目标是把 /proc/vmcore 里的 panic 现场落到 UFS，然后**无条件重启**。
# 四条纪律：
#   1) 任何失败都不许停在这里（机器此时没有 ssh，停住 = 用户长按电源键）；
#   2) 不要在 printk/pstore 路径里打印（PITFALLS #928），所有诊断走 kmsg + 落盘文件；
#   3) 判据要能从串口/kmsg 读出来（`KDUMP-CAPTURE:` 前缀）；
#   4) 所有外部命令一律 `$BB <applet>`：initramfs 里**不建 applet 软链**（实测
#      `busybox --install -s /bin` 在最小 rootfs 里不生效 ⇒ mount/sync/sleep 全 "not found"，
#      表现为「打印对了但重启不了、卡在循环里」，QEMU 里抓到过）。
BB=/bin/busybox
KMSG=/dev/kmsg

say() {
	printf 'KDUMP-CAPTURE: %s\n' "$*"
	[ -w "$KMSG" ] && printf 'KDUMP-CAPTURE: %s\n' "$*" >"$KMSG"
	return 0
}

$BB mount -t proc proc /proc 2>/dev/null
$BB mount -t sysfs sysfs /sys 2>/dev/null
$BB mount -t devtmpfs devtmpfs /dev 2>/dev/null
say "start (cmdline: $($BB tr '\n' ' ' </proc/cmdline 2>/dev/null))"

# 目标根：优先按 LABEL 认（与 /init 的 elden_root 同口径），取不到才退回 /dev/sda17
# 注意：set 到 **全局变量 RDEV**，不要 echo 返回 —— say() 也往 stdout 打，
# 用 `RDEV=$(findroot)` 会把那行日志一起吞进设备名（QEMU 里实测：mount 报
# "KDUMP-CAPTURE: rootdev=/dev/vda ... failed: No such file or directory"）。
findroot() {
	RDEV=$($BB findfs LABEL=linux 2>/dev/null || true)
	[ -n "$RDEV" ] || RDEV=/dev/sda17
	i=0
	while [ ! -b "$RDEV" ] && [ "$i" -lt 120 ]; do $BB sleep 0.5; i=$((i + 1)); done
	say "rootdev=$RDEV (waited $i x 0.5s)"
}

mountroot() {
	findroot
	$BB mkdir -p /mnt
	if ! MOUNT_ERR=$($BB mount -t ext4 -o rw,noatime "$RDEV" /mnt 2>&1); then
		# 挂不上时把 busybox 的原话写进 kmsg：真机上这条链失败时没有其它可视通道
		say "ERROR: mount $RDEV failed: ${MOUNT_ERR:-<no message>}"
		return 1
	fi
	$BB mkdir -p /mnt/var/crash
	for d in proc sys dev; do $BB mount --bind "/$d" "/mnt/$d" 2>/dev/null || true; done
	return 0
}

TS=$($BB date -u +%Y%m%dT%H%M%SZ)

if [ ! -e /proc/vmcore ]; then
	# 阴性对照路径（普通非 panic 的 kexec 进来）：**默认不落任何件**，直接重启。
	# 只有 cmdline 显式带 `elden_kdump_rehearse=1` 时才写一个 marker（装机验收用）。
	say "NO-VMCORE (no crash dump in this boot; nothing written)"
	REH=$($BB tr ' ' '\n' </proc/cmdline 2>/dev/null | $BB sed -n 's/^elden_kdump_rehearse=//p')
	if [ -n "$REH" ]; then
		if mountroot; then
			printf 'rehearse=1\nts=%s\nkernel=%s\nboot_id=%s\n' "$TS" "$($BB uname -r)" \
				"$($BB cat /proc/sys/kernel/random/boot_id 2>/dev/null)" \
				>/mnt/var/crash/.kdump-rehearse-"$TS"
			$BB sync
			say "REHEARSE marker -> /var/crash/.kdump-rehearse-$TS"
		else
			say "REHEARSE: mount root failed"
		fi
	fi
	RC=0
else
	RC=1
	if mountroot; then
		# dump 环境没有别的可视通道：本 init 的输出整份留盘（含 makedumpfile 的报错）
		exec >>/mnt/var/crash/.init-$TS.log 2>&1
		RCD=skip; RCV=skip; RCS=skip; RCV_F=skip
		if [ -x /mnt/usr/bin/makedumpfile ]; then
			CAPLOG=/mnt/var/crash/.dmesg-$TS.log
			# 1) 只要 dmesg（小、快，panic 正文够判「是内核 panic」）
			$BB timeout 600 $BB chroot /mnt /usr/bin/makedumpfile --dump-dmesg /proc/vmcore \
				"/var/crash/dmesg-kdump-$TS.txt" >"$CAPLOG" 2>&1
			RCD=$?
			say "dmesg rc=$RCD -> /var/crash/dmesg-kdump-$TS.txt"
			# 2) 完整 vmcore（压缩 + 只留内核页；失败不影响 1）——rc 与尾部输出要留证，
			#    否则「为什么没有 vmcore」只能靠猜（第一轮就踩了这个：日志只有第一条命令的）
			# 两种命令行都试（第一轮实测 `-F -c -d 31` 在这套 makedumpfile 1.8.0 +
			# 7.4.0-rc6 上 rc=1 且**一字输出都没有**；把两种的 rc 都记下来才有判别力）
			$BB timeout 1800 $BB chroot /mnt /usr/bin/makedumpfile -c -d 31 --message-level 0 \
				/proc/vmcore "/var/crash/vmcore-kdump-$TS" >>"$CAPLOG" 2>&1
			RCV=$?
			RCV_F=skip
			if [ "$RCV" -ne 0 ]; then
				printf '\n=== retry: -F -c -d 31 ===\n' >>"$CAPLOG"
				$BB timeout 1800 $BB chroot /mnt /usr/bin/makedumpfile -F -c -d 31 --message-level 0 \
					/proc/vmcore "/var/crash/vmcore-kdump-$TS" >>"$CAPLOG" 2>&1
				RCV_F=$?
			fi
			say "vmcore rc=$RCV -> /var/crash/vmcore-kdump-$TS"
			[ -x /mnt/usr/bin/makedumpfile ] && RCS=$($BB df -m /mnt 2>/dev/null | $BB awk 'NR==2{print $4}')
			RC=0
		else
			say "ERROR: /usr/bin/makedumpfile 不在根上"
		fi
		printf 'ts=%s\nrootdev=%s\nkernel=%s\nmakedumpfile=%s\ndmesg_rc=%s\nvmcore_rc=%s\nfree_mb_at_capture=%s\nlog_tail=%s\n' \
			"$TS" "$RDEV" "$($BB uname -r)" "$($BB ls -l /mnt/usr/bin/makedumpfile 2>/dev/null | $BB awk '{print $5}')" \
			"$RCD" "$RCV" "$RCS" \
			"$($BB tail -4 /mnt/var/crash/.dmesg-$TS.log 2>/dev/null | $BB tr '\n' '|')" \
			>/mnt/var/crash/kdump-$TS.meta
		$BB dmesg >/mnt/var/crash/.dumpkernel-dmesg-$TS.txt 2>/dev/null
		$BB sync
		say "capture done"
	else
		say "ERROR: mount root failed; dmesg stays in vmcore only"
	fi
fi

$BB sync
say "rebooting (rc=$RC)"
$BB timeout 10 $BB reboot -f 2>/dev/null
echo b >/proc/sysrq-trigger 2>/dev/null
# 到这儿说明 reboot 也失败了：先留 60 s 让串口把上面几行带出去，然后无限重试
$BB sleep 60
while :; do $BB timeout 10 $BB reboot -f 2>/dev/null; echo b >/proc/sysrq-trigger 2>/dev/null; $BB sleep 30; done
INIT
chmod 0755 "$R/init"

# --- 3) 打包（可复现：固定时间戳/属主） ---
IMG="$OUT/initrd-kdump.cpio.gz"
( cd "$R" && find . -print0 | LC_ALL=C sort -z | \
	cpio --null -o -H newc --owner=0:0 --reproducible --quiet ) | gzip -9n >"$IMG"
SHA=$(sha256sum "$IMG" | cut -d' ' -f1)
SIZE=$(stat -c %s "$IMG")
{
	echo "# kdump capture initrd（脚本真源 kernel/power/scripts/make-kdump-initrd.sh，勿手改产物）"
	echo "generated=$(date -u +%FT%TZ)"
	echo "initrd=$IMG"
	echo "initrd_size=$SIZE"
	echo "initrd_sha256=$SHA"
	echo "busybox_source=$BBSRC"
	echo "busybox_sha256=$(sha256sum "$BB" | cut -d' ' -f1)"
	echo "contents=$(cd "$R" && find . -type f -o -type l | LC_ALL=C sort | tr '\n' ' ')"
} >"$IMG.manifest"
cat "$IMG.manifest"
echo "OK initrd-kdump $SIZE B sha $SHA"
