#!/bin/sh
# sid-arm64-tool.sh — 在 Debian sid arm64 sysroot（/opt/elden/arm64-sid）里跑**构建期工具**
#
# 为什么需要（2026-11-29，phosh main 交叉编）：宿主的 pkg-config 把 `gio-2.0.pc` 里的
#   `glib_compile_schemas` 解析成 `/usr/lib/x86_64-linux-gnu/glib-2.0/glib-compile-schemas`
#   （该 chroot 是混装的「distributor issue」），meson 直接拒绝；正确做法是把这些 **build tool**
#   指回 sysroot 里的 aarch64 版本，并用 qemu binfmt 执行（本机 binfmt 有 qemu-aarch64）。
#
# 用法（由 meson native file 调用，见 rootfs/native-phosh-main-sid.ini）：
#   sid-arm64-tool.sh glib-compile-schemas --version
# 环境：ELDEN_SID_SYSROOT 覆盖 sysroot 根（默认 /opt/elden/arm64-sid）
set -eu
: "${ELDEN_SID_SYSROOT:=/opt/elden/arm64-sid}"
tool=${1:?用法: $0 <tool-name> [args...]}
shift
[ -x "$ELDEN_SID_SYSROOT/usr/bin/$tool" ] || {
	echo "sid-arm64-tool: $ELDEN_SID_SYSROOT/usr/bin/$tool 不存在或不可执行" >&2
	exit 2
}
QEMU_LD_PREFIX=$ELDEN_SID_SYSROOT exec qemu-aarch64 "$ELDEN_SID_SYSROOT/usr/bin/$tool" "$@"
