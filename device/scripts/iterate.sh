#!/bin/bash
# iterate.sh — 统一迭代入口（日常用它；已于 2026-11 取代并删除根目录 build.sh/pack.sh/cycle.sh）。
#
# 四档速度，从快到慢：
#   mod <dir>   模块快环：编该目录模块 → 推设备 → rmmod/modprobe。**不重启**（~30s）
#               前提：目标驱动是 =m。一次性配好 = 两层片段都应用
#               （FRAG="kernel/build/patches/fragment-modular.config kernel/build/patches/fragment-modular-v2.config"，
#               见 kernel/build/scripts/apply-kernel-fragment.sh 与 RUNBOOK-BRINGUP §8）。
#               内核树默认取 kernel/general/patches/current-tree（日常线），可用 KDIR= 覆盖。
#   dtb         只重编 DTB → 用 kexec 热加载（无 fastboot、无 ABL、无重启按钮）
#   kernel      重编 Image+DTB → 用 kexec 热加载
#   ram         重编并用 fastboot boot 起一个纯 RAM 变体（零写盘，兜底/取证用）
#
# 启动方式（kernel/dtb 用）：
#   --kexec   热重载（默认；无 fastboot）         → kernel/power/scripts/kexec-boot.sh
#   --boot    fastboot 零写盘启动                 → device/scripts/to-fastboot.sh --boot
#   --flash   在 Linux 内 dd 进 boot_b 再重启     → device/scripts/to-fastboot.sh --flash
#
# 用法：
#   device/scripts/iterate.sh mod sound/soc/codecs
#   device/scripts/iterate.sh dtb                        # 改 DTS 后的最快路径
#   device/scripts/iterate.sh kernel --boot VERSION=vk50 # 完整镜像，fastboot 零写盘验证
#   device/scripts/iterate.sh ram  VERSION=vk50-ram
set -euo pipefail
ROOT=${ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}
. "$ROOT/device/scripts/env-build.sh"
OUT=$ROOT/device/out

# 自动版本号：SSOT = kernel/build/versions/vk-registry.tsv（vk-alloc.sh alloc 原子分配，flock）。
# 绝不扫 device/out/ 猜号——并发两个构建必扫出同一个数（旧 bug）。
next_vk() {
	if [ -x "$ROOT/device/scripts/vk-alloc.sh" ]; then
		local v
		if v=$(bash "$ROOT/device/scripts/vk-alloc.sh" alloc "${VK_LANE:-adhoc}" "iterate.sh" 2>/dev/null); then
			echo "$v"; return
		fi
	fi
	# 兜底：registry 不可用时退回扫描（仅单进程安全）
	local n
	n=$(ls "$OUT"/boot-elden-vk*.img 2>/dev/null | sed -n 's/.*vk\([0-9]\+\)\.img$/\1/p' | sort -n | tail -1)
	echo "vk$(( ${n:-0} + 1 ))"
}

CMD=${1:-}; shift || true
METHOD=kexec
ARGS=()
while [ $# -gt 0 ]; do
	case "$1" in
		--kexec) METHOD=kexec ;;
		--boot)  METHOD=boot ;;
		--flash) METHOD=flash ;;
		*) ARGS+=("$1") ;;
	esac
	shift
done

# 与 build-boot.sh 相同的候选顺序（camera 覆盖层优先）。
pick_ramdisk() {
	for c in "$OUT/rootfs-overlaid-camera.cpio.gz" "$OUT/rootfs-overlaid.cpio.gz" "$OUT/rootfs.cpio.gz" "$OUT/rootfs-vk11.cpio.gz"; do
		[ -e "$c" ] && { echo "$c"; return; }
	done
	echo ""
}

boot_it() {
	local ver=$1 img=$2 rd=$3
	case "$METHOD" in
		kexec)
			echo "[iterate] kexec hot-reload (no fastboot)"
			[ -n "$rd" ] || { echo "no rootfs cpio for --initrd" >&2; exit 1; }
			bash "$ROOT/kernel/power/scripts/kexec-boot.sh" --initrd "$rd" ;;
		boot)
			echo "[iterate] fastboot zero-write boot"
			bash "$ROOT/device/scripts/to-fastboot.sh" --boot "$img" ;;
		flash)
			echo "[iterate] dd into boot_b then fastboot"
			bash "$ROOT/device/scripts/to-fastboot.sh" --flash "$img" ;;
	esac
}

case "$CMD" in
	mod)
		[ ${#ARGS[@]} -ge 1 ] || { echo "usage: iterate.sh mod <driver-dir>" >&2; exit 2; }
		exec bash "$ROOT/device/scripts/mod-loop.sh" "${ARGS[@]}" ;;

	dtb)
		echo "[iterate] dtb-only"
		kbuild dtbs
		;;

	kernel)
		echo "[iterate] kernel + dtb"
		kbuild Image.gz dtbs
		;;

	ram)
		VERSION=${VERSION:-$(next_vk)-ram}
		echo "[iterate] RAM-only variant"
		kbuild Image.gz dtbs
		ROOTARGS= VERSION="$VERSION" bash "$ROOT/device/scripts/build-boot.sh"
		bash "$ROOT/device/scripts/to-fastboot.sh" --boot "$OUT/boot-elden-$VERSION.img"
		exit 0 ;;

	*)
		sed -n '2,25p' "$0"; exit 2 ;;
esac

# kernel/dtb 共用：打包 boot.img + manifest（既是 kexec 的指纹来源，也是回退镜像）
VERSION=${VERSION:-$(next_vk)}
RAMDISK=$(pick_ramdisk)
[ -n "$RAMDISK" ] || { echo "找不到 rootfs cpio（kexec 需要 --initrd）" >&2; exit 1; }
VERSION="$VERSION" RAMDISK="$RAMDISK" bash "$ROOT/device/scripts/build-boot.sh"
boot_it "$VERSION" "$OUT/boot-elden-$VERSION.img" "$RAMDISK"
