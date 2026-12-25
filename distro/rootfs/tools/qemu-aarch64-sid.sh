#!/bin/sh
# qemu-aarch64-sid.sh — 用 qemu-user 执行 sid arm64 sysroot 里编译出来的目标二进制
#
# 为什么需要（2026-11-29，phosh main 交叉编跑测试）：cross file 里 needs_exe_wrapper=true
#   但没定义 exe_wrapper 时，meson 会把所有「目标机」测试判成 SKIP（exit status 77），
#   看起来像「测试全过/全跳」而其实一条都没跑。补上本 wrapper 后 meson 才真跑测试。
#
# 本机 /proc/sys/fs/binfmt_misc 已有 qemu-aarch64 注册，直接执行 aarch64 二进制也能跑；
#   但显式走 qemu + QEMU_LD_PREFIX 可保证动态链接器与库都取自 sysroot（不依赖 binfmt 拦截）。
# 环境：ELDEN_SID_SYSROOT 覆盖 sysroot 根（默认 /opt/elden/arm64-sid）
set -eu
: "${ELDEN_SID_SYSROOT:=/opt/elden/arm64-sid}"
QEMU_LD_PREFIX=$ELDEN_SID_SYSROOT exec qemu-aarch64 "$@"
