#!/bin/bash
# device-ctl-selftest.sh — device-ctl 的离线自检入口（不碰设备；check-doctor / 提交前跑）
#
# 内容 = device/scripts/device-ctl --selftest（单实现，本文件只做入口与退出码转述）：
#   * help / 无参数 / 未知子命令 的 rc 与 usage
#   * --dry-run 对 tap / grab / boot-bootloader / windows / assert-window / unlock / assert-color 各打印命令
#   * boot-bootloader 无 --yes ⇒ rc=3
#   * --dry-run 不创建日志目录（不碰设备）
#   * 断言类（window/color/lock）的命中、未命中、用法错、容差边界（离线：ssh 换成本地桩）
#   * a11y 三子命令（dump/act/assert）的 rc 与 argv 透传：无 --yes 退 3、--yes 才传 --apply、
#     probe 的 3/4/5/6 原样透传、--dry-run 不调用 probe（离线：atspi-probe.sh 换成 $tmproot/bin 的桩）
#   * put/get（PITFALLS #800 的工具级防呆）：0 字节源 rc=2 且不调 scp、sha 不等 rc=1 并清理 .dctl-new、
#     happy path 的命令序列 scp→sha→mv→sha、--mode/--owner 非法值 rc=2、get 自动建父目录
#     （离线：scp/ssh 换成 $tmproot/bin 的桩，桩把调用序列记进同一份日志）
#
# 用法：bash device/scripts/device-ctl-selftest.sh [-v]
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
VERBOSE=0
case "${1:-}" in
'') : ;;
-v|--verbose) VERBOSE=1 ;;
-h|--help) sed -n '2,16p' "$0"; exit 0 ;;
*) echo "device-ctl-selftest.sh: 未知参数 $1" >&2; exit 2 ;;
esac

if [ "$VERBOSE" = 1 ]; then
	bash "$ROOT/device/scripts/device-ctl" --selftest
	exit $?
fi
out=$(bash "$ROOT/device/scripts/device-ctl" --selftest 2>&1)
rc=$?
if [ "$rc" = 0 ]; then
	printf '%s\n' "$out" | tail -1
else
	printf '%s\n' "$out"
fi
exit "$rc"
