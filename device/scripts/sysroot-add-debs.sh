#!/bin/bash
# sysroot-add-debs.sh — 通用：把 trixie arm64 的 deb 解进 sysroot（供交叉编）
#
# 用法（需 root）：sudo bash device/scripts/sysroot-add-debs.sh <pkg> [pkg...]
#   SYSROOT=（默认 device/out/sysroot-trixie-arm64） CH=（默认 /opt/elden/arm64-trixie）
# 幂等：dpkg -x 覆盖同名文件即可；不动 chroot 已安装状态（只 `apt-get download`）。
# 末尾自动补 /lib/aarch64-linux-gnu 的 libc/libm/libmvec/ld 链接（trixie 的 ld script 用绝对路径）。
#
# ⚠️ 2026-11-28（T47 第 2 步）起**首选** `device/scripts/sysroot-add.sh`：零 root、闭包自动解析、写 lock。
#    本脚本保留是因为它走 chroot 的 apt，**能看到 arm64 发行版的包状态**（少数排查场景有用）；
#    日常加依赖不要再用它（要 root ⇒ 子代理 lane 被堵），见 device/archive/20261219-reports-old/sysroot-t47-zeroroot-20261128.md。
set -euo pipefail

REPO=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
CH=${CH:-/opt/elden/arm64-trixie}
SYSROOT=${SYSROOT:-$REPO/device/out/sysroot-trixie-arm64}
WORK=/var/tmp/sysroot-debs
[ $# -ge 1 ] || { echo "用法: sudo bash $0 <deb 包名> [...]" >&2; exit 2; }
[ "$(id -u)" = 0 ] || { echo "需要 root" >&2; exit 1; }

echo "=== 下载 $* （trixie arm64）"
rm -rf "$WORK"
chroot "$CH" /bin/sh -c "mkdir -p $WORK && cd $WORK && apt-get download $*" 2>&1 | tail -5

echo "=== 解包到 $SYSROOT"
n=0
for d in "$CH$WORK"/*.deb; do dpkg -x "$d" "$SYSROOT"; n=$((n+1)); done
echo "  解入 $n 个包"

SYSLIB="$SYSROOT/lib/aarch64-linux-gnu"; USRLIB="$SYSROOT/usr/lib/aarch64-linux-gnu"
mkdir -p "$SYSLIB"
for f in libc.so.6 libm.so.6 libmvec.so.1 ld-linux-aarch64.so.1; do
  [ -e "$USRLIB/$f" ] || continue
  [ -e "$SYSLIB/$f" ] || ln -s ../../usr/lib/aarch64-linux-gnu/"$f" "$SYSLIB/$f"
done
echo "=== 完成（$n 包）"
