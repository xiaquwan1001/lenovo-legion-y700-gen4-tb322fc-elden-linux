#!/bin/sh
# cc-aarch64-sid.sh — 带 --sysroot 的交叉编译器（sid arm64 sysroot）
# 必要性：meson 的 cc.find_library()/链接期搜索都走编译器 sysroot；不传 --sysroot 时
#   phosh 会报 "C shared or static library 'pam' not found"（libpam 只在 sysroot 里）。
set -eu
: "${ELDEN_SID_SYSROOT:=/opt/elden/arm64-sid}"
exec aarch64-linux-gnu-gcc --sysroot="$ELDEN_SID_SYSROOT" "$@"
