#!/bin/bash
# kdump-load.sh — 把「panic 时跳进崩溃内核」的镜像装到设备上并登记（T134 ②，kdump 路线）
#
# 为什么不用系统自带的 kdump-tools：本机只需要两件事（装载 + 落盘），而 kdump-tools 会
#   ① 用自己的 initrd（要 mkinitramfs、认 systemd unit），② 在 dump 环境里跑 systemd
#   —— 一旦 dump 环境起不来就停在「没有 ssh 的机器」上，只能用户长按电源键。
# 我们用 kernel/power/scripts/make-kdump-initrd.sh 生成的独立 initrd：**无论成败都自己重启**。
#
# 关键实测点：
#   * 本内核只有 CONFIG_KEXEC_FILE=y（无老 kexec_load）⇒ 必须 `--kexec-file-syscall`，
#     且只吃**未压缩 Image**（kexec 不接受 Image.gz，见 kernel/power/scripts/kexec-boot.sh 头注）。
#   * 崩溃内核的 cmdline 由 `--command-line` **整体替换**（不继承 /proc/cmdline）⇒ 要带齐
#     console / nr_cpus=1 / irqpoll / reset_devices / panic=5；不需要 root=（initrd 自己找根）。
#   * crashkernel 预留来自 boot.img 的 cmdline（vk210 起 `crashkernel=1024M`）⇒ 预留为 0 时
#     这里必须显式报错，不要「load 成功但其实没预留」糊过去。
#
# usage:
#   forensic/scripts/kdump-load.sh --deploy     # 把 Image + initrd 拷到设备 /var/lib/kdump/（按 sha 判重）
#   forensic/scripts/kdump-load.sh --load       # 装载崩溃内核（kexec -p）并校验 kexec_crash_loaded=1
#   forensic/scripts/kdump-load.sh --status     # 只读：预留/装载/件/落盘目录
#   forensic/scripts/kdump-load.sh --rehearse   # 空跑：普通 kexec 跳进同一 initrd，验「它自己重启回来」
#                                      #   （不注入 panic；对照 = 本次不产出任何 dump 件）
#   forensic/scripts/kdump-load.sh              # = --status
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TAB=${TAB:-root@192.168.7.1}
IMAGE=${IMAGE:-$ROOT/device/out/kernel-r99/obj/arch/arm64/boot/Image}
INITRD=${INITRD:-$ROOT/device/out/kdump-20261214/initrd-kdump.cpio.gz}
KDUMP_CMDLINE=${KDUMP_CMDLINE:-console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel nr_cpus=1 irqpoll reset_devices panic=5}
SSH="timeout -k 2 120 ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=8 \
-o ServerAliveInterval=5 -o ServerAliveCountMax=2 -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR $TAB"

. "$ROOT/device/scripts/lib-device-lock.sh"

deploy() {
	for f in "$IMAGE" "$INITRD"; do [ -f "$f" ] || { echo "缺 $f" >&2; exit 2; }; done
	# UTS 直接从 Image 里取（`strings|grep -m1` 会被 SIGPIPE + pipefail 弄成静默退出，PITFALLS 里有同类）
	UTS=$(python3 - "$IMAGE" <<'PY'
import re, sys
d = open(sys.argv[1], "rb").read()
m = re.search(rb"Linux version (\S+)", d)
print(m.group(1).decode() if m else "")
PY
)
	[ -n "$UTS" ] || { echo "认不出 Image 的 UTS（strings 没找到 Linux version）" >&2; exit 2; }
	KDEV=/var/lib/kdump/Image-$UTS
	IDEV=/var/lib/kdump/initrd-kdump.cpio.gz
	LX=$(sha256sum "$IMAGE" | cut -d' ' -f1)
	LI=$(sha256sum "$INITRD" | cut -d' ' -f1)
	echo "[kdump] UTS=$UTS  image=$LX initrd=$LI"
	$SSH "mkdir -p /var/lib/kdump"
	RX=$($SSH "sha256sum $KDEV 2>/dev/null | cut -d' ' -f1" || true)
	RI=$($SSH "sha256sum $IDEV 2>/dev/null | cut -d' ' -f1" || true)
	if [ "$RX" = "$LX" ]; then echo "[kdump] Image 已是最新（sha 相同），跳过拷贝"; else
		echo "[kdump] 部署 Image（$(stat -c %s "$IMAGE") B）…"
		timeout -k 30 600 scp -q -o BatchMode=yes -o StrictHostKeyChecking=no "$IMAGE" "$TAB:$KDEV"
	fi
	if [ "$RI" = "$LI" ]; then echo "[kdump] initrd 已是最新（sha 相同），跳过拷贝"; else
		echo "[kdump] 部署 initrd（$(stat -c %s "$INITRD") B）…"
		timeout -k 30 300 scp -q -o BatchMode=yes -o StrictHostKeyChecking=no "$INITRD" "$TAB:$IDEV"
	fi
	# 校验落盘 sha（scp 之后立刻读回，PITFALLS #513 同口径：判据不吃「拷完了」这种说法）
	RX=$($SSH "sha256sum $KDEV | cut -d' ' -f1")
	RI=$($SSH "sha256sum $IDEV | cut -d' ' -f1")
	[ "$RX" = "$LX" ] || { echo "Image 落盘 sha 不符：$RX != $LX" >&2; exit 1; }
	[ "$RI" = "$LI" ] || { echo "initrd 落盘 sha 不符：$RI != $LI" >&2; exit 1; }
	$SSH "printf '%s\n' '$KDEV' > /var/lib/kdump/elden-kdump.kernel; printf '%s\n' '$IDEV' > /var/lib/kdump/elden-kdump.initrd; printf '%s\n' '$KDUMP_CMDLINE' > /var/lib/kdump/elden-kdump.cmdline"
	echo "[kdump] deployed: $KDEV / $IDEV"
}

status() {
	$SSH '
	UTS=$(uname -r)
	printf "内核           : %s\n" "$UTS"
	printf "crashkernel 预留: %s B  (cmdline: %s)\n" "$(cat /sys/kernel/kexec_crash_size)" \
		"$(tr " " "\n" </proc/cmdline | grep -c "^crashkernel=") 项"
	printf "崩溃内核已装载  : %s\n" "$(cat /sys/kernel/kexec_crash_loaded 2>/dev/null || echo "?")"
	ls -l /var/lib/kdump/Image-* /var/lib/kdump/initrd-kdump.cpio.gz 2>/dev/null | sed "s/^/  /"
	printf "makedumpfile   : %s\n" "$(command -v makedumpfile || echo 缺)"
	printf "落盘目录       : "; ls -d /var/crash 2>/dev/null || echo 缺
	printf "已有 dump 件   : %s 个\n" "$(ls /var/crash/dmesg-kdump-* /var/crash/vmcore-kdump-* 2>/dev/null | wc -l)"
	'
}

do_load() {
	$SSH '
	set -e
	CS=$(cat /sys/kernel/kexec_crash_size)
	[ "$CS" -gt 0 ] || { echo "REFUSE: kexec_crash_size=0（boot.img cmdline 里没有 crashkernel=）" >&2; exit 3; }
	K=$(cat /var/lib/kdump/elden-kdump.kernel 2>/dev/null || echo /var/lib/kdump/Image-$(uname -r))
	I=$(cat /var/lib/kdump/elden-kdump.initrd 2>/dev/null || echo /var/lib/kdump/initrd-kdump.cpio.gz)
	CL=$(cat /var/lib/kdump/elden-kdump.cmdline 2>/dev/null || echo "console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel nr_cpus=1 irqpoll reset_devices panic=5")
	[ -f "$K" ] || { echo "缺崩溃内核 $K" >&2; exit 2; }
	[ -f "$I" ] || { echo "缺 initrd $I" >&2; exit 2; }
	kexec -p --kexec-file-syscall --initrd="$I" --command-line="$CL" "$K"
	echo "kexec_crash_loaded=$(cat /sys/kernel/kexec_crash_loaded)"
	'
}

rehearse() {
	echo "[kdump] 空跑：普通 kexec 跳进同一个 initrd（不注入 panic；它会自己重启回正常启动）"
	KDUMP_CMDLINE="$KDUMP_CMDLINE" bash "$ROOT/kernel/power/scripts/kexec-boot.sh" --image "$IMAGE" --initrd "$INITRD" \
		--command-line "$KDUMP_CMDLINE"
}

case "${1:---status}" in
	--deploy) device_lock_acquire; deploy ;;
	--load) device_lock_acquire; do_load ;;
	--status) device_lock_acquire; status ;;
	--rehearse) device_lock_acquire; deploy >/dev/null; rehearse ;;
	-h|--help) sed -n '2,32p' "$0" ;;
	*) echo "unknown arg: $1" >&2; exit 2 ;;
esac
