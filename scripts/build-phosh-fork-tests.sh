#!/bin/bash
# build-phosh-fork-tests.sh — 在 arm64-sid chroot 里真构建 phosh fork 树并跑单元测试
#
# 为什么需要它：scripts/build-phosh-upstream-fix.sh 硬编码 -Dtests=false，
# 而上游 MR（phosh#1165 旋转建议按钮）要求 `meson test` 通过。
# 本脚本只做「-Dtests=true 变体」，不改原 wrapper。
#
# 用法：
#   sudo bash scripts/build-phosh-fork-tests.sh [源树目录]
#   sudo bash scripts/build-phosh-fork-tests.sh --detach [源树目录]   # 后台跑，立即打印日志路径
#   默认源树 = build/phosh-fork-1156439
#
# 产物：out/phosh-fork-tests-<时间戳>.log（--detach 时由调用方打印路径）
# 判据：日志末行 `RESULT: PASS`（= ninja 全绿 + 两个单元测试全过）
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
CHROOT_DIR=${CHROOT_DIR:-/opt/elden/arm64-sid}
HD=${HD:-$CHROOT_DIR/build-phosh-fork-tests}   # 宿主视角
CD=${CD:-/build-phosh-fork-tests}              # chroot 内视角（两者同物，勿混用）

DETACH=0
if [ "${1:-}" = "--detach" ]; then
  DETACH=1
  shift
fi
SRC=${1:-$REPO/build/phosh-fork-1156439}

if [ "$DETACH" = 1 ]; then
  LOG=$REPO/out/phosh-fork-tests-$(date +%Y%m%d-%H%M%S).log
  mkdir -p "$REPO/out"
  setsid nohup bash "$0" "$SRC" >"$LOG" 2>&1 </dev/null &
  echo "$LOG"
  exit 0
fi

say() { printf '\n=== %s\n' "$*"; }

[ "$(id -u)" = 0 ] || { echo "需要 root（chroot 构建）：sudo bash $0 $*" >&2; exit 1; }
[ -f "$SRC/meson.build" ] || { echo "$SRC 不像 phosh 源树" >&2; exit 1; }
[ -x "$CHROOT_DIR/bin/sh" ] || { echo "缺 chroot: $CHROOT_DIR" >&2; exit 1; }

say "1/4 同步源树（$SRC → chroot:$CD/phosh，排除 .git 与构建目录）"
mkdir -p "$HD"
rsync -a --delete --exclude .git --exclude _build "$SRC/" "$HD/phosh/"
# chroot 无网：缺的 subprojects 从已解包的 Debian 源树补
SUBSRC=$(ls -d "$CHROOT_DIR"/build-phosh-src*/phosh 2>/dev/null | head -1)
if [ -n "$SUBSRC" ]; then
  for d in "$SUBSRC"/subprojects/*/; do
    b=$(basename "$d")
    [ -e "$HD/phosh/subprojects/$b" ] || { echo "    补 subproject: $b"; cp -a "$d" "$HD/phosh/subprojects/"; }
  done
fi

say "2/4 meson setup（-Dtests=true）"
set +e
chroot "$CHROOT_DIR" /bin/sh -c "
  rm -rf $CD/build
  cd $CD/phosh
  meson setup $CD/build --prefix=/usr --buildtype=debugoptimized \
    -Dman=false -Dtests=true -Dgtk_doc=false -Dintrospection=false \
    -Dvapi=false -Dbindings-lib=false -Dphoc_tests=disabled
" > /tmp/meson-fork.log 2>&1
RC=$?
tail -10 /tmp/meson-fork.log

if [ "$RC" -eq 0 ]; then
  say "3/4 ninja"
  chroot "$CHROOT_DIR" /bin/sh -c "ninja -C $CD/build" > /tmp/ninja-fork.log 2>&1
  RC=$?
  tail -20 /tmp/ninja-fork.log
fi

if [ "$RC" -eq 0 ]; then
  say "4/4 meson test（rotation-suggestion + rotate-button-geometry）"
  chroot "$CHROOT_DIR" /bin/sh -c "cd $CD/build && meson test --print-errorlogs rotation-suggestion rotate-button-geometry" \
    > /tmp/meson-test-fork.log 2>&1
  RC=$?
  tail -30 /tmp/meson-test-fork.log
fi
set -e

if [ "$RC" -eq 0 ]; then
  echo "RESULT: PASS"
else
  echo "RESULT: FAIL (rc=$RC)"
fi
exit "$RC"
