#!/bin/bash
# qemu-kdump-crashkernel.sh — T134 ② kdump 路线的 QEMU 预检（真机上机前的闸）
#
# 证明两件事，且两件事必须**同时**成立才算 PASS：
#   1) boot cmdline 里加 `crashkernel=<size>` 不会让现役内核起不来；
#   2) 预留确实生效（/sys/kernel/kexec_crash_size 等于预留值、/proc/iomem 出现
#      `Crash kernel` 资源行）。
# 同时跑一条**阴性对照**（同一 initrd、去掉 crashkernel=）：kexec_crash_size 必须为 0
# 且没有 iomem 行 —— 否则判据没有判别力（恒绿），正例读数再多也不能用。
#
# 用法：bash kernel/power/scripts/qemu-kdump-crashkernel.sh
#   IMAGE       默认 device/out/kernel-r99/obj/arch/arm64/boot/Image（现役/待发 vk189 核）
#   SRC_INITRD  默认 device/out/initramfs-slim.cpio.gz（解包后只换 /init，用自带静态 busybox）
#   OUT         默认 device/out/kdump-20261214/qemu（串口日志 + REPORT.md 落点）
#   W           默认 /tmp/kdumpq（临时工作区）
#   MEM_MB / TIMEOUT / QEMU 可覆盖（默认 4096 / 300 / qemu-system-aarch64）
#
# 退出码：0 = 两组判据全绿；1 = 判据不符（含负例不符 / 正例不符）；2 = 缺前置。
#
# 实测要点（来自 device/scripts/qemu-full-chain-smoke.sh 与 device/archive/20261219-reports-old/qemu-usage-survey-20261112.md）：
#   - `-M virt` 必须 cmdline 带 `acpi=off`（本内核无 CONFIG_ACPI ⇒ build_all_zonelists 空指针 panic）。
#   - 串口判据只能走 `console=ttyAMA0,115200 earlycon=pl011,0x09000000`（设备的 ttyGS0/efifb 在 virt 上不存在）。
#   - TCG 无 KVM，单轮 ≈ 35 s；`panic=-1` 让 panic 不自动重启，日志留在原地。
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
IMAGE=${IMAGE:-$ROOT/device/out/kernel-r99/obj/arch/arm64/boot/Image}
SRC_INITRD=${SRC_INITRD:-$ROOT/device/out/initramfs-slim.cpio.gz}
OUT=${OUT:-$ROOT/device/out/kdump-20261214/qemu}
W=${W:-/tmp/kdumpq}
QEMU=${QEMU:-qemu-system-aarch64}
MEM_MB=${MEM_MB:-4096}
TIMEOUT=${TIMEOUT:-300}
BASE_CMDLINE=${BASE_CMDLINE:-acpi=off console=ttyAMA0,115200 earlycon=pl011,0x09000000 panic=-1}
# 可覆盖：CRASH_SIZE_BYTES / CRASH_ARG（默认 1024M；2026-12-14 起用于 T134 欠账②「降 640M」的预检）
CRASH_SIZE_BYTES=${CRASH_SIZE_BYTES:-1073741824} # 1024M
CRASH_ARG=${CRASH_ARG:-crashkernel=1024M}

for f in "$IMAGE" "$SRC_INITRD"; do
	[ -f "$f" ] || { echo "缺 $f" >&2; exit 2; }
done
for c in "$QEMU" cpio gzip timeout; do
	command -v "$c" >/dev/null 2>&1 || { echo "缺 $c" >&2; exit 2; }
done
mkdir -p "$OUT" "$W"

# --- 最小测试 initrd：解包精简 initramfs，只换 /init --------------------------------
# /init 的判定输入 = cmdline 里的 `qemu_expect_crash=<bytes>`（脚本注入），
# 因此同一份 initrd 同时服务正例和阴性对照，读数的比较口径只有一处。
build_initrd() {
	rm -rf "$W/root"
	mkdir -p "$W/root"
	zcat "$SRC_INITRD" | (cd "$W/root" && cpio -idm --quiet)
	mkdir -p "$W/root/proc" "$W/root/sys" "$W/root/dev"
	cat > "$W/root/init" <<'EOS'
#!/bin/sh
# QEMU kdump 预检 init（T134 ②）。只读内核侧读数，打印到串口后 poweroff。
PATH=/sbin:/bin:/usr/sbin:/usr/bin
export PATH
mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sysfs /sys 2>/dev/null || true
mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
exec >/dev/console 2>&1
echo "QEMU-INIT=alive kernel=$(uname -r)"
CS=$(cat /sys/kernel/kexec_crash_size 2>/dev/null) || CS=
[ -n "$CS" ] || CS=missing
MEM=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
IOM=$(grep -i 'Crash kernel' /proc/iomem 2>/dev/null) || IOM=
echo "QEMU-CRASHKERNEL=$CS"
echo "QEMU-MEMTOTAL=$MEM kB"
if [ -n "$IOM" ]; then
	echo "$IOM" | while read -r _l; do echo "QEMU-IOMEM-CRASH=$_l"; done
	echo "QEMU-IOMEM-CRASH-LINES=$(echo "$IOM" | wc -l)"
else
	echo "QEMU-IOMEM-CRASH-LINES=0"
fi
echo "QEMU-CMDLINE=$(cat /proc/cmdline)"
EXP=$(for _a in $(cat /proc/cmdline); do case "$_a" in qemu_expect_crash=*) echo "${_a#*=}" ;; esac; done)
RES=OK
if [ "$CS" != "$EXP" ]; then
	RES="FAIL=crash_size($CS)!=expected($EXP)"
elif [ "$EXP" = 0 ] && [ -n "$IOM" ]; then
	RES="FAIL=crashkernel-reserved-without-request"
elif [ "$EXP" != 0 ] && [ -z "$IOM" ]; then
	RES="FAIL=iomem-crash-line-missing"
fi
echo "QEMU-RESULT=$RES"
sync
poweroff -f
EOS
	chmod 755 "$W/root/init"
	(cd "$W/root" && find . -print0 | cpio --null -o -H newc --quiet) | gzip -9 > "$W/test-initrd.cpio.gz"
}
build_initrd

# --- 跑一组 QEMU，日志落 $OUT/serial-<name>.log ------------------------------------
run_case() { # run_case <name> <extra-cmdline> <expect-bytes> <logfile>
	local name=$1 extra=$2 expect=$3 log=$4
	: > "$log"
	set +e
	# shellcheck disable=SC2086
	timeout -k 30 "$TIMEOUT" "$QEMU" \
		-M virt -cpu max -smp 4 -m "$MEM_MB" \
		-nographic -no-reboot \
		-kernel "$IMAGE" -initrd "$W/test-initrd.cpio.gz" \
		-append "$BASE_CMDLINE qemu_expect_crash=$expect $extra" \
		>"$log" 2>&1
	local rc=$?
	set -e
	echo "  [$name] qemu/timeout rc=$rc log=$log"
}

OUT_CRASH=$(printf '%s' "$CRASH_SIZE_BYTES")

EXPLICIT_CRASH=0
for a in $BASE_CMDLINE; do case "$a" in crashkernel=*) EXPLICIT_CRASH=1 ;; esac; done
[ "$EXPLICIT_CRASH" = 1 ] && { echo "BASE_CMDLINE 里已自带 crashkernel=，与 CRASH_ARG 会打架" >&2; exit 2; }
LOG_WITH="$OUT/serial-with-crashkernel.log"
LOG_WITHOUT="$OUT/serial-without-crashkernel.log"

echo "== 正例：$CRASH_ARG"
run_case with-crashkernel "$CRASH_ARG" "$OUT_CRASH" "$LOG_WITH"
echo "== 阴性对照：无 crashkernel="
run_case without-crashkernel "" 0 "$LOG_WITHOUT"

# --- 判据 --------------------------------------------------------------------------
check() { # check <name> <log> <expect-bytes> <want-iomem 0|1>
	local name=$1 log=$2 expect=$3 want_iomem=$4
	local cs rc cmdline iom_lines
	# 串口把 \n 写成 \r\n ⇒ 取值一律先 strip CR，否则等于比较永远不等。
	cs=$(sed -n 's/^QEMU-CRASHKERNEL=//p' "$log" | tail -n1 | tr -d '\r')
	rc=$(sed -n 's/^QEMU-RESULT=//p' "$log" | tail -n1 | tr -d '\r')
	iom_lines=$(sed -n 's/^QEMU-IOMEM-CRASH-LINES=//p' "$log" | tail -n1 | tr -d '\r')
	cmdline=$(sed -n 's/^QEMU-CMDLINE=//p' "$log" | tail -n1 | tr -d '\r')
	echo "  [$name] CRASHKERNEL=${cs:-<缺>} IOMEM-LINES=${iom_lines:-<缺>} RESULT=${rc:-<缺>}"
	echo "  [$name] CMDLINE=${cmdline:-<缺>}"
	local bad=""
	[ "${cs:-}" = "$expect" ] || bad="$bad crash_size"
	[ "${iom_lines:-0}" = "$want_iomem" ] || bad="$bad iomem-lines"
	if [ "$want_iomem" = 1 ] && ! grep -q '^QEMU-IOMEM-CRASH=' "$log"; then bad="$bad iomem-line"; fi
	[ "${rc:-}" = OK ] || bad="$bad result(${rc:-<缺>})"
	if [ -n "$bad" ]; then
		echo "  [$name] FAIL:$bad" >&2
		return 1
	fi
	return 0
}

fails=0
check with-crashkernel "$LOG_WITH" "$OUT_CRASH" 1 || fails=1
check without-crashkernel "$LOG_WITHOUT" 0 0 || fails=1
if [ "$fails" != 0 ]; then
	echo "RESULT=FAIL（判据不符，见 $OUT）" >&2
	exit 1
fi
echo "RESULT=PASS（两组判据全绿；日志在 $OUT）"
exit 0
