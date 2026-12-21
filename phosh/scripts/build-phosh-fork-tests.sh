#!/bin/bash
# build-phosh-fork-tests.sh — 在 arm64-sid chroot 里真构建 phosh 树并跑单元测试
#
# 为什么需要它：phosh/scripts/build-phosh-upstream-fix.sh 硬编码 -Dtests=false，
# 而上游 MR（phosh#1165 旋转建议按钮）要求 `meson test` 通过；上游 CI 还开
# GIR/introspection，重复的 gtk-doc 注释在那里是**致命**警告，所以本脚本默认也开。
#
# 特权面（2026-12-07 用户授权改成免密）：
#   真正的 chroot 命令在 root 拥有的 dispatcher `/usr/local/sbin/elden-chroot-build`
#   里（sudoers 只放行这一条路径，`sudo -n` 免密）；本脚本不做任何需要密码的事。
#   dispatcher 把源树 chown 给 uid 1000，构建命令在 chroot 内以 **uid 1000** 运行。
#
# 用法：
#   bash phosh/scripts/build-phosh-fork-tests.sh [源树目录]
#   bash phosh/scripts/build-phosh-fork-tests.sh --detach [源树目录]   # 后台跑，立即打印日志路径
#   默认源树 = kernel/cache/build/phosh-fork-1156439
#
# 判据：日志末行 `RESULT: PASS`（= meson setup + ninja 全绿 + 两个单测全过）
set -euo pipefail

REPO=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
DISPATCHER=${DISPATCHER:-/usr/local/sbin/elden-chroot-build}
SUBPROJECTS_FROM=${SUBPROJECTS_FROM:-/opt/elden/arm64-sid/build-phosh-src0580/phosh}
NAME=${NAME:-phosh-fork}

DETACH=0
if [ "${1:-}" = "--detach" ]; then
  DETACH=1
  shift
fi
SRC=${1:-$REPO/kernel/cache/build/phosh-fork-1156439}

if [ "$DETACH" = 1 ]; then
  LOG=$REPO/device/out/phosh-fork-tests-$(date +%Y%m%d-%H%M%S).log
  mkdir -p "$REPO/device/out"
  setsid nohup bash "$0" "$SRC" >"$LOG" 2>&1 </dev/null &
  echo "$LOG"
  exit 0
fi

[ -x "$DISPATCHER" ] || {
  echo "缺 dispatcher: $DISPATCHER" >&2
  echo "（root 安装；安装命令与 sudoers 规则见 phosh/reports/t84-phosh-mr-2018-20261207.md §6）" >&2
  exit 2
}
[ -f "$SRC/meson.build" ] || { echo "$SRC 不像 phosh 源树" >&2; exit 2; }

# sudo -n：规则不在时立刻失败，不会卡在密码提示上
exec sudo -n "$DISPATCHER" "$SRC" \
  --name "$NAME" \
  --subprojects-from "$SUBPROJECTS_FROM" \
  --test rotation-suggestion \
  --test rotate-button-geometry \
  -- -Dtests=true -Dintrospection=true -Dman=false -Dgtk_doc=false \
     -Dvapi=false -Dbindings-lib=false -Dphoc_tests=disabled
