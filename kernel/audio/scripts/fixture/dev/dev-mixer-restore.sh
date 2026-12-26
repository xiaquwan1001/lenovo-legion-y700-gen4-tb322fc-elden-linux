#!/bin/sh
# dev-mixer-restore.sh — 按快照把 mixer 控件写回测前值并读回校验（POSIX sh）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-mixer-restore.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-mixer-restore.sh /tmp/eld-fx/mixer-before.tsv'
#
# 输入格式 = dev-mixer-snapshot.sh 的输出：`<name>\t<numid|->\t<values|ABSENT>`（忽略非制表符行）。
# 行为：只对「快照值 ≠ 当前值」的控件 cset；写不进去的（只读控件/枚举非法）不静默吞掉——
#       逐条记为 `MISMATCH=<name>` 并让 RESTORE_OK=0（宿主侧据此判红）。
# 只写 mixer 控件；不碰 tplg、不 reload 服务。
set -u

CARD=${FX_CARD:-0}
SNAP=${1:-}
[ -r "$SNAP" ] || {
	echo "RESTORE_OK=0"
	echo "RESTORE_ERR=snapshot-unreadable:${SNAP:-<empty>}"
	exit 2
}

changed=0
mismatch=0
while IFS='	' read -r name numid want; do
	case "$numid" in '' | '-' | *[!0-9]*) continue ;; esac
	[ "$want" = "ABSENT" ] && continue
	[ "$want" = "UNREADABLE" ] && continue
	now=$(amixer -c "$CARD" cget numid="$numid" 2>/dev/null | sed -n 's/^  : values=//p' | tr '\n' ',' | sed 's/,$//')
	if [ "$now" = "$want" ]; then
		continue
	fi
	if amixer -c "$CARD" -q cset numid="$numid" "$want" >/dev/null 2>&1; then
		changed=$((changed + 1))
	else
		mismatch=$((mismatch + 1))
		echo "MISMATCH=$name numid=$numid want=$want now=$now"
		continue
	fi
	after=$(amixer -c "$CARD" cget numid="$numid" 2>/dev/null | sed -n 's/^  : values=//p' | tr '\n' ',' | sed 's/,$//')
	if [ "$after" != "$want" ]; then
		mismatch=$((mismatch + 1))
		echo "MISMATCH=$name numid=$numid want=$want after=$after"
	fi
done < "$SNAP"

echo "mixer_changed=$changed"
echo "mixer_mismatch=$mismatch"
if [ "$mismatch" -eq 0 ]; then
	echo "RESTORE_OK=1"
	exit 0
fi
echo "RESTORE_OK=0"
exit 1
