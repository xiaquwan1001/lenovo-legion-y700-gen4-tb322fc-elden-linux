#!/bin/sh
# elden-kdump-load.sh — 每次启动把「崩溃内核」装进 crashkernel 预留区（T134 ②，kdump 路线）
#
# 真源 = 本仓 packaging/elden-userland/files/usr/local/sbin/elden-kdump-load.sh（设备上勿手改）。
# 为什么每次开机都要装：`kexec -p` 的镜像只活在**当前 boot** 的预留区里，重启即失效。
# 为什么用 kexec_file_load：本内核只有 CONFIG_KEXEC_FILE=y（没有老的 kexec_load）⇒ 必须
#   `--kexec-file-syscall`，而且只吃**未压缩 Image**（kexec 不接受 Image.gz）。
# 判据：/sys/kernel/kexec_crash_loaded = 1，且 /sys/kernel/kexec_crash_size > 0。
# 预留为 0（boot.img cmdline 里没有 crashkernel=，即 vk210 之前的老镜像）时**跳过而不是报错**，
#   以免把一次正常启动拖成 failed unit。
set -eu
KDUMP_DIR=/var/lib/kdump
log() {
	printf '[elden-kdump-load] %s\n' "$*"
	command -v logger >/dev/null 2>&1 && logger -t elden-kdump-load "$*"
	return 0
}

CS=$(cat /sys/kernel/kexec_crash_size 2>/dev/null || echo 0)
[ "${CS:-0}" -gt 0 ] || {
	log "skip: kexec_crash_size=0（当前 boot.img cmdline 没有 crashkernel=）"
	exit 0
}

K=$(cat "$KDUMP_DIR/elden-kdump.kernel" 2>/dev/null || true)
I=$(cat "$KDUMP_DIR/elden-kdump.initrd" 2>/dev/null || true)
CL=$(cat "$KDUMP_DIR/elden-kdump.cmdline" 2>/dev/null || true)
[ -n "$K" ] && [ -f "$K" ] || { log "FAIL: 崩溃内核不在（宿主跑 scripts/kdump-load.sh --deploy 部署）"; exit 1; }
[ -n "$I" ] && [ -f "$I" ] || { log "FAIL: capture initrd 不在（同上）"; exit 1; }
[ -n "$CL" ] || CL="console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel nr_cpus=1 irqpoll reset_devices panic=5"

kexec -p --kexec-file-syscall --initrd="$I" --command-line="$CL" "$K"
LOADED=$(cat /sys/kernel/kexec_crash_loaded)
[ "$LOADED" = 1 ] || { log "FAIL: kexec_crash_loaded=$LOADED"; exit 1; }
log "loaded: $(basename "$K") + $(basename "$I")（预留 $CS B）"
