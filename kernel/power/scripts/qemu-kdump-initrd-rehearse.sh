#!/bin/bash
# qemu-kdump-initrd-rehearse.sh — 崩溃内核 initrd 的「挂根 + 写 marker」空跑（QEMU + 真 ext4 盘）
#
# 为什么单独一条：真机上第一次跑这个 initrd 时，如果 `findfs LABEL=linux` / `mount ext4`
# 有问题，机器**看不到任何输出**（dump 环境没有 gadget ⇒ ttyGS0 不可见，没挂上根也写不了盘），
# 只能等用户长按。所以在 QEMU 里给一块 **label=linux 的 ext4 virtio 盘**，把这条链走通再上机。
#
# 判据（两组，缺一不可）：
#   正例：cmdline 带 `elden_kdump_rehearse=1` ⇒ 盘里出现 /var/crash/.kdump-rehearse-<ts>，
#         且内容是本次 dump 内核的 UTS（证明「findfs LABEL → mount rw → 写盘 → 自己重启」全链通）。
#   阴性：同一 initrd、不带该 flag ⇒ 盘里**没有** marker（默认路径不落任何件 = 与 vk209
#         真机 panic 时的读数同向：没有 vmcore 就不产出垃圾件）。
#
# 用法：bash kernel/power/scripts/qemu-kdump-initrd-rehearse.sh
#   IMAGE / INITRD / OUT / QEMU / MEM_MB / TIMEOUT 可覆盖
# 退出码：0 = PASS；1 = 判据不符；2 = 缺前置。
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
IMAGE=${IMAGE:-$ROOT/device/out/kernel-r99/obj/arch/arm64/boot/Image}
INITRD=${INITRD:-$ROOT/device/out/kdump-20261214/initrd-kdump.cpio.gz}
OUT=${OUT:-$ROOT/device/out/kdump-20261214/qemu}
QEMU=${QEMU:-qemu-system-aarch64}
MEM_MB=${MEM_MB:-2048}
TIMEOUT=${TIMEOUT:-180}
W=${W:-/tmp/kdump-rehearse}
BASE=${BASE:-acpi=off console=ttyAMA0,115200 earlycon=pl011,0x09000000 panic=-1 crashkernel=256M}

for f in "$IMAGE" "$INITRD"; do [ -f "$f" ] || { echo "缺 $f" >&2; exit 2; }; done
for c in "$QEMU" mkfs.ext4 debugfs timeout; do
	command -v "$c" >/dev/null || { echo "缺 $c" >&2; exit 2; }
done
mkdir -p "$OUT"
PASS=0; FAIL=0
ok(){ echo "  [PASS] $*"; PASS=$((PASS+1)); }
bad(){ echo "  [FAIL] $*"; FAIL=$((FAIL+1)); }

run_case() { # $1=name $2=extra cmdline ; 盘每次重建，返回日志路径
	local name=$1 extra=$2
	# 每个 case 一个独立目录：共用 $W/disk.img 会让第二个 case 把第一个的盘清掉
	# （实测踩过：正例其实写成功了，但检查时那块盘已经被阴性对照重建，J1 假红）
	mkdir -p "$W"
	rm -rf "$W/$name"; mkdir -p "$W/$name"
	local img=$W/$name/disk.img
	truncate -s 96M "$img"
	mkfs.ext4 -q -F -L linux -E root_owner=0:0 "$img"
	debugfs -w -R "mkdir /var" "$img" >/dev/null 2>&1 || true
	debugfs -w -R "mkdir /var/crash" "$img" >/dev/null 2>&1 || true
	local log=$OUT/serial-rehearse-$name.log
	set +e
	timeout -k 30 "$TIMEOUT" "$QEMU" -M virt -cpu max -smp 2 -m "$MEM_MB" -nographic -no-reboot \
		-kernel "$IMAGE" -initrd "$INITRD" \
		-drive file="$img",format=raw,if=none,id=d0 -device virtio-blk-pci,drive=d0 \
		-append "$BASE $extra" >"$log" 2>&1
	local rc=$?
	set -e
	# 诊断行一律走 stderr：本函数的 stdout 只留「盘路径」给调用方捕获
	{ echo "---- $name (qemu rc=$rc)"; tr -d '\r' <"$log" | grep -E 'KDUMP-CAPTURE' || true; } \
		2>&1 | tee -a "$OUT/rehearse.log" >&2
	echo "$img"
}

echo "== qemu kdump initrd rehearse =="
IMG1=$(run_case with-flag "elden_kdump_rehearse=1")
LS1=$(debugfs -R "ls -l /var/crash" "$IMG1" 2>/dev/null || true)
if printf '%s' "$LS1" | grep -q 'kdump-rehearse-'; then
	ok "J1 正例：盘里出现 /var/crash/.kdump-rehearse-*"
	NAME=$(printf '%s' "$LS1" | grep -o '\.kdump-rehearse-[0-9TZ]*' | head -1)
	CONTENT=$(debugfs -R "cat /var/crash/$NAME" "$IMG1" 2>/dev/null || true)
	if printf '%s' "$CONTENT" | grep -q 'rehearse=1'; then ok "J2 marker 内容可读（rehearse=1 + UTS）"; else
		bad "J2 marker 内容不对：$(printf '%s' "$CONTENT" | tr '\n' ' ')"; fi
	# 内核串口日志里也要有对应的一行（判据不许只看盘，也不许只看串口）
	tr -d '\r' <"$OUT/serial-rehearse-with-flag.log" | grep -q 'KDUMP-CAPTURE: REHEARSE marker' \
		&& ok "J3 串口/kmsg 有 REHEARSE marker 行" || bad "J3 串口没有 REHEARSE marker 行"
else
	bad "J1 正例没写出 marker ⇒ findfs/mount/写盘 链有问题（清单：$(printf '%s' "$LS1" | tr '\n' ' ')）"
fi

IMG2=$(run_case no-flag "")
LS2=$(debugfs -R "ls -l /var/crash" "$IMG2" 2>/dev/null || true)
if printf '%s' "$LS2" | grep -q 'kdump-rehearse-'; then
	bad "J4 阴性对照：不带 flag 却写了 marker ⇒ 「不落件」判据无判别力"
else
	ok "J4 阴性对照：不带 flag 时盘里没有任何件"
fi
tr -d '\r' <"$OUT/serial-rehearse-no-flag.log" | grep -q 'KDUMP-CAPTURE: NO-VMCORE' \
	&& ok "J5 阴性对照走了 NO-VMCORE 路径" || bad "J5 阴性对照没走 NO-VMCORE 路径"

echo "== PASS=$PASS FAIL=$FAIL =="
{
	echo "# QEMU capture-initrd rehearse（$(date -u +%FT%TZ)）"
	echo "- image: $IMAGE"
	echo "- initrd: $INITRD ($(sha256sum "$INITRD" | cut -d' ' -f1))"
	echo "- PASS=$PASS FAIL=$FAIL"
} >"$OUT/rehearse.summary"
[ "$FAIL" -eq 0 ]
