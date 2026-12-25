#!/bin/bash
# build-initramfs.sh — 可复现地构建 initramfs 资产（唯一真源 = distro/initramfs/init）
#
# 用法：
#   distro/scripts/build-initramfs.sh slim
#       → device/out/initramfs-slim.cpio.gz
#         最小 busybox root，只够 switch_root；**无 /lib/firmware**，
#         仅用于纯 RAM 研究。切勿用它做驱动/DTS 验证（vk60 的教训：内置探针
#         在 RAM 阶段 -ENOENT 且不重试 ⇒ 外设全废，属 C 层干扰）。
#
#   distro/scripts/build-initramfs.sh full [BASE]
#       → device/out/initramfs-full-elden.cpio.gz
#         含 /lib/firmware 的完整 ramdisk，**只把 /init 换成唯一真源**。
#         这是驱动/DTS 版本验证的标准载具：内核与 DTB 之外无 C 层变量。
#         BASE 可为 boot.img（自动解包取 ramdisk）或 .cpio.gz；缺省
#         device/out/boot-elden-vk61.img（已验证可启动）。
#
#   distro/scripts/build-initramfs.sh verify
#       重建并与现有资产比 sha（可复现性门），并校验内嵌 /init == 真源。
#
# 可复现三要素（缺一不可，2026-10-06 实测）：mtime 钉到 SOURCE_DATE_EPOCH +
# cpio --reproducible（inode/设备号归零）+ gzip -n（不写时间戳/名字）+ 固定顺序。
set -eu

ROOT=${ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}
OUT=$ROOT/device/out
INIT=$ROOT/distro/initramfs/init
BB=$ROOT/distro/initramfs/busybox
APPLETS=$ROOT/distro/initramfs/busybox-applets.txt
UNPACK=${UNPACK:-$ROOT/device/scripts/mkbootimg.py}   # 2026-10-17: 由重写的 mkbootimg --unpack 取代丢失的 tools/mkbootimg/unpack_bootimg.py
mkdir -p "$OUT"

die() { echo "[initramfs] FATAL: $*" >&2; exit 1; }
# sha_direct <文件>：**O_DIRECT 直读**算 sha256（绕过页缓存），工具回退 buffered 时 shell 侧
# 兜底并打 WARN。为什么必须 O_DIRECT（2026-11-20 实测）：页缓存被污染时 buffered 连读多次
# 「稳定但错」（v1 件 637a9965… vs 真值 e3d0d26f…），旧「双 sha256 硬门」抓不到。
# 工具：device/scripts/odirect-sha.py（--tsv 第 3 列 = sha）；取证：device/archive/20261219-reports-old/odirect-sha-gate-20261120.md。
ODIRECT_SHA=${ODIRECT_SHA:-$(cd "$(dirname "$0")/../.." && pwd)/device/scripts/odirect-sha.py}
sha_direct() {
	local f=$1 out v
	[ -n "$f" ] && [ -e "$f" ] || { printf '%s\n' ""; return 0; }
	out=$(timeout -k 10 1800 python3 "$ODIRECT_SHA" --tsv "$f" 2>&1)
	v=$(printf '%s\n' "$out" | awk -F'\t' 'NR==1{print $3}')
	if [ -z "$v" ] || [ "${#v}" != 64 ]; then
		v=$(sha256sum "$f" | cut -d' ' -f1)
		echo "WARN sha_direct: $f 未走 O_DIRECT（$out），退回 buffered（结果可能被页缓存污染）" >&2
	fi
	printf '%s\n' "$v"
}

[ -f "$INIT" ] || die "唯一真源缺失: $INIT"

# 固定时间戳：默认取真源 init 的 mtime（env 可覆盖）。
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(stat -c %Y "$INIT")}

# 可复现打包：参数 <源目录> <输出 .cpio.gz>
pack() {
	_src=$1; _out=$2
	find "$_src" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} + 2>/dev/null || true
	( cd "$_src" && find . -print0 | LC_ALL=C sort -z \
		| cpio --null --reproducible -o -H newc --owner=0:0 2>/dev/null | gzip -n -9 ) > "$_out"
}

# 校验 <载具 .cpio.gz|ramdisk> 内嵌 /init == 唯一真源
check_init() {
	_f=$1
	rm -rf /tmp/bi-check.$$; mkdir -p /tmp/bi-check.$$
	( cd /tmp/bi-check.$$ && gzip -dc "$_f" | cpio -idm --quiet 2>/dev/null )
	if [ ! -f /tmp/bi-check.$$/init ]; then
		rm -rf /tmp/bi-check.$$; return 1
	fi
	diff <(sed 's/\r$//' "$INIT") <(sed 's/\r$//' /tmp/bi-check.$$/init) >/dev/null 2>&1
	_r=$?
	rm -rf /tmp/bi-check.$$
	return $_r
}

build_slim() {
	[ -x "$BB" ] || die "缺 busybox: $BB"
	[ -f "$APPLETS" ] || die "缺 applet 名单: $APPLETS"
	R=/tmp/bi-slim.$$
	rm -rf "$R"; mkdir -p "$R"/{bin,dev,proc,sys,tmp,mnt,etc}
	cp "$BB" "$R/bin/busybox"; chmod 755 "$R/bin/busybox"
	while read -r _a; do
		[ -n "$_a" ] && [ "$_a" != busybox ] && ln -sf busybox "$R/bin/$_a"
	done < "$APPLETS"
	[ -f "$R/bin/busybox" ] && [ ! -L "$R/bin/busybox" ] || die "applet 链接近乎替换了真二进制"
	sed 's/\r$//' "$INIT" > "$R/init"; chmod 755 "$R/init"
	[ -f "$ROOT/distro/initramfs/usb-gadget" ] && { sed 's/\r$//' "$ROOT/distro/initramfs/usb-gadget" > "$R/bin/usb-gadget"; chmod 755 "$R/bin/usb-gadget"; }
	# MARKER=1 bakes the kexec-marker sentinel (see distro/initramfs/init); used by the
	# kexec survival test so the run does not rely on a custom cmdline.
	[ "${MARKER:-0}" = 1 ] && : > "$R/etc/kexec-marker-on"
	mknod -m 600 "$R/dev/console" c 5 1 2>/dev/null || true
	pack "$R" "$OUT/initramfs-slim.cpio.gz"
	rm -rf "$R"
	check_init "$OUT/initramfs-slim.cpio.gz" || die "slim 内嵌 /init != 真源"
	echo "[initramfs] slim → $OUT/initramfs-slim.cpio.gz  $(stat -c%s "$OUT/initramfs-slim.cpio.gz") B  sha=$(sha_direct "$OUT/initramfs-slim.cpio.gz" | cut -c1-16)"
}

build_full() {
	# BASE 缺省：vk61 早已归档 ⇒ 取 device/out/ 里最新的 vk*.img；可用 BASE_FULL= 显式固定
	# （verify 的可复现性只对「同一个 BASE」成立，换 BASE 必然换 sha）。
	if [ -n "${1:-}" ]; then base=$1
	elif [ -n "${BASE_FULL:-}" ]; then base=$BASE_FULL
	else base=$(ls -1t "$OUT"/boot-elden-vk*.img 2>/dev/null | head -1); base=${base:-$OUT/boot-elden-vk61.img}; fi
	[ -f "$base" ] || die "BASE 不存在: $base"
	# 2026-11-13 修：BASE 若是相对路径，下面的 `cd "$R/root"` 之后会解析失败（实测报
	# `gzip: device/out/xxx.cpio.gz: No such file or directory` ⇒ "解开 ramdisk 失败"）。
	base=$(realpath "$base")
	R=/tmp/bi-full.$$; mkdir -p "$R"
	case "$base" in
		*.img)  python3 "$UNPACK" --unpack "$base" --unpack-dir "$R/unpack" >/dev/null 2>&1 || die "解包 $base 失败"
			rd="$R/unpack/ramdisk" ;;
		*.cpio.gz|*.cpio) rd="$base" ;;
		*) die "无法识别的 BASE 类型: $base" ;;
	esac
	[ -f "$rd" ] || die "取不到 ramdisk"
	mkdir -p "$R/root"
	( cd "$R/root" && gzip -dc "$rd" | cpio -idm --quiet 2>/dev/null ) || die "解开 ramdisk 失败"
	[ -f "$R/root/init" ] || die "基底 ramdisk 没有 /init"
	sed 's/\r$//' "$INIT" > "$R/root/init"; chmod 755 "$R/root/init"
	# --- 同步 ramdisk 内的 usb-gadget（2026-11-13 修 B12③）------------------------
	# 基底 ramdisk 里的 usr/local/sbin/usb-gadget 是 2026-10-26 的旧件（写死 `HA2CB1KY`），
	# 而 init 在 switch_root 前调的就是它 ⇒ 只换 /init 不会让 SN 锚定生效。
	# 真源 = distro/initramfs/usb-gadget（运行时取 DT → cmdline androidboot.serialno → /etc/elden-serial）。
	# 装到基底里**已存在**的那个路径（历史件在 usr/local/sbin/，新版 slim 在 bin/）。
	GD="$ROOT/distro/initramfs/usb-gadget"
	if [ -f "$GD" ]; then
		for gp in usr/local/sbin/usb-gadget bin/usb-gadget; do
			if [ -f "$R/root/$gp" ]; then
				sed 's/\r$//' "$GD" > "$R/root/$gp"; chmod 755 "$R/root/$gp"
				echo "[initramfs] 刷新 $gp（SN 动态取值）"
			fi
		done
	fi
	# --- 注入 stock split CDSP 固件（2026-10-07 G1-11）---------------------------
	# mainline q6v5_pas 在 switch_root 之前从 initramfs 加载固件；磁盘 rootfs 副本
	# 不生效。CDSP 必须用 stock split 镜像（cdsp.mdt + cdsp.bNN + cdsp_dtb.mdt +
	# cdsp_dtb.bNN）；单文件 cdsp_dtb.mbn 被 TZ PAS init 拒（-22）。见
	# device/archive/topics/CDSP-FIX-2026-10-07.md、PITFALLS #127。
	FWDIR="$R/root/lib/firmware/qcom/sm8750"
	FWBAK="$ROOT/device/backup/fw/modem/image"
	if [ -d "$FWDIR" ] && [ -f "$FWBAK/cdsp.mdt" ]; then
		cp -f "$FWBAK/cdsp.mdt" "$FWDIR"/
		cp -f "$FWBAK"/cdsp.b[0-9][0-9] "$FWDIR"/ 2>/dev/null || true
		cp -f "$FWBAK/cdsp_dtb.mdt" "$FWDIR"/
		cp -f "$FWBAK"/cdsp_dtb.b[0-9][0-9] "$FWDIR"/ 2>/dev/null || true
		echo "[initramfs] + stock split CDSP firmware (cdsp.mdt / cdsp_dtb.mdt)"
	else
		echo "[initramfs] WARN: 未注入 split CDSP 固件（缺 $FWBAK/cdsp.mdt 或无 $FWDIR）" >&2
	fi
	pack "$R/root" "$OUT/initramfs-full-elden.cpio.gz.new"
	mv "$OUT/initramfs-full-elden.cpio.gz.new" "$OUT/initramfs-full-elden.cpio.gz"
	rm -rf "$R"
	check_init "$OUT/initramfs-full-elden.cpio.gz" || die "full 内嵌 /init != 真源"
	echo "[initramfs] full → $OUT/initramfs-full-elden.cpio.gz  $(stat -c%s "$OUT/initramfs-full-elden.cpio.gz") B  sha=$(sha_direct "$OUT/initramfs-full-elden.cpio.gz" | cut -c1-16)"
	echo "[initramfs] 基底: $base"
}

case "${1:-}" in
	slim)   build_slim ;;
	full)   shift; build_full "$@" ;;
	verify)
		for spec in "slim:initramfs-slim.cpio.gz" "full:initramfs-full-elden.cpio.gz"; do
			k=${spec%%:*}; f=${spec#*:}
			[ -f "$OUT/$f" ] || continue
			before=$(sha_direct "$OUT/$f")
			case $k in slim) build_slim >/dev/null;; full) build_full >/dev/null;; esac
			after=$(sha_direct "$OUT/$f")
			[ "$before" = "$after" ] && echo "[initramfs] $k 可复现 OK ($before)" || die "$k 不可复现: $before != $after"
		done ;;
	*) die "用法: $0 <slim|full [BASE]|verify>" ;;
esac
