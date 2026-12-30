#!/bin/bash
# qemu-ab.sh — QEMU arm64 对照：ramoops 与物理 initrd 重叠 / 不重叠。
#
# 用法：
#   qemu-ab.sh <expect> <IMAGE> <INITRD> <OUT_DIR> [ramoops_addr] [layout]
#   expect: guard | expect-fail | nonoverlap
#   layout: root（缺省，节点挂 /）或 reserved（挂 /reserved-memory，并带 no-map）
#
# 判据：
#   guard       候选内核拒绝整块 ramoops，initrd 正常解包并到 Run /init
#   expect-fail 基线内核被 ramoops console 写坏 initrd（unpack failed 或 panic/oops）
#   nonoverlap  候选内核正常注册 ramoops，initrd 正常解包并到 Run /init
#
# 配方：-M virt 必须 acpi=off（本 .config 无 CONFIG_ACPI）；QEMU -m 2048 下
# -dtb 位于 RAM 尾部，因此 initrd/ramoops 一律固定在 0x50000000/0x4ff00000 一带。
# initrd 必须用 initrd=<phys>,<size> + -device loader（走 phys_initrd_start），
# 否则内核物理位置不受控，ramoops 无法精确与 initrd 重叠。
set -uo pipefail

usage() { sed -n '2,18p' "$0"; exit 2; }
[ $# -ge 4 ] || usage
EXPECT=$1 IMAGE=$2 INITRD=$3 W=$4
RAMOOPS=${5:-0x4ff00000}
LAYOUT=${6:-root}
INITRD_ADDR=0x50000000
RAMOOPS_SIZE=0x200000
QEMU=${QEMU:-qemu-system-aarch64}
QEMU_WAIT=${QEMU_WAIT:-20}
EXTRA_CMDLINE=${EXTRA_CMDLINE:-}

case "$EXPECT" in guard|expect-fail|nonoverlap) ;; *) usage ;; esac
case "$LAYOUT" in root|reserved) ;; *) usage ;; esac
for f in "$IMAGE" "$INITRD"; do [ -f "$f" ] || { echo "缺 $f" >&2; exit 2; }; done
command -v dtc >/dev/null || { echo "缺 dtc" >&2; exit 2; }
command -v "$QEMU" >/dev/null || { echo "缺 $QEMU" >&2; exit 2; }

ISIZE=$(stat -c %s "$INITRD")
mkdir -p "$W"
DTB="$W/virt-m2048.dtb"
DTS="$W/virt.dts"
RAM_DTS="$W/virt-ramoops-${LAYOUT}-${RAMOOPS}.dts"
RAM_DTB="$RAM_DTS.dtb"
LOG="$W/$(basename "$IMAGE").$EXPECT.$LAYOUT.${RAMOOPS}.log"

# 1) QEMU virt 的 dtb（-m 必须与实跑一致）
if [ ! -s "$DTB" ]; then
	timeout 60 "$QEMU" -M virt,acpi=off,dumpdtb="$DTB" -m 2048 -smp 4 \
		-nographic -serial none >/dev/null 2>&1 || true
	[ -s "$DTB" ] || { echo "dumpdtb 失败" >&2; exit 3; }
	dtc -I dtb -O dts "$DTB" -o "$DTS" 2>/dev/null || exit 3
fi

# 2) 插入 ramoops 节点；reserved 布局走真实 /reserved-memory + no-map 路径
python3 - "$DTS" "$RAM_DTS" "$RAMOOPS" "$RAMOOPS_SIZE" "$LAYOUT" <<'PY'
import sys
src, dst, base, size, layout = sys.argv[1:]
node_name = f"ramoops@{int(base, 16):x}"
props = f'''\t\t\tcompatible = "ramoops";
\t\t\treg = <0x00 {base} 0x00 {size}>;
\t\t\trecord-size = <0x20000>;
\t\t\tconsole-size = <0x100000>;
'''
if layout == 'reserved':
    props += '\t\t\tno-map;\n'
    node = f'''
\treserved-memory {{
\t\t#address-cells = <2>;
\t\t#size-cells = <2>;
\t\tranges;

\t\t{node_name} {{
{props}\t\t}};
\t}};
'''
else:
    node = f'''
\t{node_name} {{
{props}\t}};
'''
s = open(src).read()
i = s.index('\tchosen {')
open(dst, 'w').write(s[:i] + node + s[i:])
PY
dtc -I dts -O dtb "$RAM_DTS" -o "$RAM_DTB" 2>/dev/null || {
	echo "dtc 合成失败（看 $RAM_DTS）" >&2; exit 3; }

# 3) 单发启动（到 /init 后 rootfs init 常驻，所以只等到判据出现或超时即停）
timeout -k 3 "$QEMU_WAIT" "$QEMU" -M virt,acpi=off -cpu cortex-a72 -m 2048 -smp 4 -nographic \
	-kernel "$IMAGE" -dtb "$RAM_DTB" \
	-device loader,file="$INITRD",addr=$INITRD_ADDR,force-raw=on \
	-append "console=ttyAMA0,115200 earlycon=pl011,0x09000000 keep_bootcon loglevel=8 ignore_loglevel panic=-1 initrd=$INITRD_ADDR,$ISIZE $EXTRA_CMDLINE" \
	> "$LOG" 2>&1

# 4) 判据
refuse=$(grep -c "refusing ramoops .*overlaps initrd pages" "$LOG")
using=$(grep -cE "ramoops.*:? using 0x[0-9a-f]+@0x" "$LOG")
run_init=$(grep -c "Run /init as init process" "$LOG")
bad_magic=$(grep -c "Initramfs unpacking failed" "$LOG")
oops=$(grep -c "Kernel panic\|Oops\|Unable to handle" "$LOG")
echo "log: $LOG"
echo "  refusal=$refuse registered=$using Run/init=$run_init unpack-failed=$bad_magic panic/oops=$oops"
if [ "$EXPECT" = guard ]; then
	if [ "$refuse" -ge 1 ] && [ "$using" -eq 0 ] &&
	   [ "$run_init" -ge 1 ] && [ "$bad_magic" -eq 0 ] && [ "$oops" -eq 0 ]; then
		echo "PASS(guard): 整块 ramoops 被拒，initrd 完整解包并起进 /init"
		exit 0
	fi
	echo "FAIL(guard): 期望整块拒绝 + initrd 无损" >&2
	exit 1
elif [ "$EXPECT" = nonoverlap ]; then
	if [ "$refuse" -eq 0 ] && [ "$using" -ge 1 ] &&
	   [ "$run_init" -ge 1 ] && [ "$bad_magic" -eq 0 ]; then
		echo "PASS(nonoverlap): 未重叠区正常注册 ramoops 且 initrd 完整解包"
		exit 0
	fi
	echo "FAIL(nonoverlap): 期望 ramoops 正常注册且 initrd 无损" >&2
	exit 1
else
	if [ "$bad_magic" -ge 1 ] || [ "$oops" -ge 1 ]; then
		echo "PASS(expect-fail): 基线内核被 ramoops 写坏 initrd/崩溃"
		exit 0
	fi
	echo "FAIL(expect-fail): 没复现出破坏" >&2
	exit 1
fi
