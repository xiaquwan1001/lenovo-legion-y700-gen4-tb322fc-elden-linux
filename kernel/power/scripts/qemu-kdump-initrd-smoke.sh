#!/bin/bash
# qemu-kdump-initrd-smoke.sh — 崩溃内核 capture initrd 的 QEMU 预检（T134 ② kdump）
#
# 只验「initrd 自己靠得住」这一半（另一半 = 真机 panic 才有 /proc/vmcore）：
#   正例（本脚本唯一一轮）：无 /proc/vmcore 的普通引导 ⇒ 必须
#     ① 打出 `KDUMP-CAPTURE: start` 与 `KDUMP-CAPTURE: NO-VMCORE`；
#     ② **自己重启**（`KDUMP-CAPTURE: rebooting` + `reboot: Restarting system`）——
#        停在这里就是真机上的死锁（崩溃内核里没有 ssh，只能用户长按）；
#     ③ 全轮不长于 TIMEOUT（不许卡在等根设备上）。
#   阴性对照 = vk209 那次真机 panic 的读数（`device/reports/pstore-blk-partition-20261214.md` §S6：
#     无任何 dump 件）—— 本 initrd 在「无 vmcore」时**不落任何件**，与该读数同向。
#
# 用法：bash kernel/power/scripts/qemu-kdump-initrd-smoke.sh
#   IMAGE   默认 device/out/kernel-r99/obj/arch/arm64/boot/Image
#   INITRD  默认 device/out/kdump-20261214/initrd-kdump.cpio.gz（kernel/power/scripts/make-kdump-initrd.sh 产物）
#   OUT     默认 device/out/kdump-20261214/qemu
# 退出码：0 = PASS；1 = 判据不符；2 = 缺前置。
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
IMAGE=${IMAGE:-$ROOT/device/out/kernel-r99/obj/arch/arm64/boot/Image}
INITRD=${INITRD:-$ROOT/device/out/kdump-20261214/initrd-kdump.cpio.gz}
OUT=${OUT:-$ROOT/device/out/kdump-20261214/qemu}
QEMU=${QEMU:-qemu-system-aarch64}
MEM_MB=${MEM_MB:-2048}
TIMEOUT=${TIMEOUT:-180}
LOG=$OUT/serial-kdump-initrd.log
CMDLINE=${CMDLINE:-acpi=off console=ttyAMA0,115200 earlycon=pl011,0x09000000 panic=-1 crashkernel=256M}

for f in "$IMAGE" "$INITRD"; do [ -f "$f" ] || { echo "缺 $f" >&2; exit 2; }; done
command -v "$QEMU" >/dev/null || { echo "缺 $QEMU" >&2; exit 2; }
mkdir -p "$OUT"

T0=$(date +%s)
set +e
# -no-reboot：initrd 里的 reboot -f 让 QEMU 直接退出（退出码 0 即「它自己重启了」）
timeout -k 30 "$TIMEOUT" "$QEMU" -M virt -cpu max -smp 2 -m "$MEM_MB" -nographic -no-reboot \
	-kernel "$IMAGE" -initrd "$INITRD" -append "$CMDLINE" >"$LOG" 2>&1
RC=$?
set -e
DT=$(( $(date +%s) - T0 ))

# 串口把 \n 写成 \r\n ⇒ 取数先 tr -d '\r'（QEMU 预检里踩过：CR 会让相等判据假红）
CLEAN=$(tr -d '\r' <"$LOG")
has() { printf '%s' "$CLEAN" | grep -q -- "$1"; }
PASS=0; FAIL=0
ok(){ echo "  [PASS] $*"; PASS=$((PASS+1)); }
bad(){ echo "  [FAIL] $*"; FAIL=$((FAIL+1)); }

echo "== qemu kdump initrd smoke (${DT}s, qemu rc=$RC) =="
has 'KDUMP-CAPTURE: start'    && ok "J1 initrd 的 /init 跑起来了" || bad "J1 没看到 KDUMP-CAPTURE: start"
has 'KDUMP-CAPTURE: NO-VMCORE' && ok "J2 无 vmcore 路径走对（不落件）" || bad "J2 没走 NO-VMCORE 路径"
has 'KDUMP-CAPTURE: rebooting' && ok "J3 主动重启（不停在 dump 环境）" || bad "J3 没有主动重启 ⇒ 真机上会死锁"
has 'reboot: Restarting system' && ok "J4 内核真的执行了重启" || bad "J4 内核侧没有重启记录"
[ "$DT" -le "$TIMEOUT" ] && ok "J5 全轮 ${DT}s ≤ ${TIMEOUT}s（没卡在等根设备）" || bad "J5 超时 ${DT}s"
[ "$RC" -eq 0 ] && ok "J6 QEMU 以 -no-reboot 正常退出（rc=0）" || bad "J6 QEMU rc=$RC（124=超时/卡住）"
# 反向判据：没有 vmcore 就不许写盘（本环境无磁盘，任何 mount 尝试都该被跳过而不是报错刷屏）
printf '%s' "$CLEAN" | grep -q 'KDUMP-CAPTURE: ERROR: mount' && bad "J7 无 vmcore 却尝试挂根失败 ⇒ 顺序不对" || ok "J7 无 vmcore 时不碰磁盘"

echo "== PASS=$PASS FAIL=$FAIL =="
{
	echo "# QEMU capture-initrd smoke（$(date -u +%FT%TZ)）"
	echo "- image: $IMAGE"
	echo "- initrd: $INITRD ($(sha256sum "$INITRD" | cut -d' ' -f1))"
	echo "- cmdline: $CMDLINE"
	echo "- wall: ${DT}s；qemu rc=$RC"
	echo "- PASS=$PASS FAIL=$FAIL"
} >"$OUT/initrd-smoke.summary"
[ "$FAIL" -eq 0 ]
