#!/bin/sh
# dev-loopback.sh — userspace null-sink 环回（L0 先验）的起/停（POSIX sh）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-loopback.sh --mode 755
# 执行：
#   S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-loopback.sh up'          # 起 null-sink，打印数字 id
#   S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-loopback.sh down <modid>' # 卸载（必做，恢复读回要求残留 0）
#
# 为什么用 `module-null-sink` 而不是直接录默认 source：L0 只想验证「注入→采集→指标→门」这条管线本身，
# 不碰 codec/HPH；同时把 PipeWire 的数字 source id 现取出来（`--target <名字>` 本机不认）。
set -u

ACTION=${1:-}
DEV_UID=${FX_DEV_UID:-1001}
RUN_DIR=/run/user/$DEV_UID
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus"
SINK_NAME=elden_fixture_sink

case "$ACTION" in
up)
	out=$($AS_USER pactl load-module module-null-sink sink_name=$SINK_NAME sink_properties=device.description=$SINK_NAME 2>&1)
	rc=$?
	echo "load_rc=$rc"
	echo "module_id=$out"
	[ "$rc" -eq 0 ] || exit 1
	sleep 0.5
	sink_id=$($AS_USER pactl list short sinks 2>/dev/null | awk -v n="$SINK_NAME" '$2 == n { print $1; exit }')
	mon_id=$($AS_USER pactl list short sources 2>/dev/null | awk -v n="$SINK_NAME.monitor" '$2 == n { print $1; exit }')
	echo "sink_id=${sink_id:--}"
	echo "mon_id=${mon_id:--}"
	[ -n "$sink_id" ] && [ -n "$mon_id" ] || exit 1
	;;
down)
	mod=${2:-}
	if [ -z "$mod" ]; then
		echo "down 需要 module_id（up 的输出）" >&2
		exit 2
	fi
	$AS_USER pactl unload-module "$mod" 2>&1
	echo "unload_rc=$?"
	echo "sinks_after=$($AS_USER pactl list short sinks 2>/dev/null | grep -c . || true)"
	echo "sources_after=$($AS_USER pactl list short sources 2>/dev/null | grep -c . || true)"
	;;
*)
	echo "usage: dev-loopback.sh up | down <module_id>" >&2
	exit 2
	;;
esac
echo "LOOPBACK_END"
