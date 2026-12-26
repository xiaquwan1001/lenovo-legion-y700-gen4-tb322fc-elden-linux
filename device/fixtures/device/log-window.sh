#!/bin/sh
# log-window.sh — 设备侧只读脚本：抓取最近 SECS 秒的 journal/dmesg 时间窗（POSIX sh）
#
# 用法：sh /tmp/fixture-log-window.sh [SECS=30]
# 只读；源缺失时打印 SOURCE_ABSENT <source>（assert no_log 见标记只能记 SKIP）。
# 不扫历史全量、不 grep 太久远日志；不写设备文件。
set -u

SECS=${1:-30}
case "$SECS" in
	''|*[!0-9]*) echo "usage: log-window.sh SECS" >&2; exit 2 ;;
esac

echo "== source=journal =="
if command -v journalctl >/dev/null 2>&1; then
	if J=$(journalctl --no-pager -o short-iso --since "-${SECS} sec" 2>&1); then
		printf '%s\n' "$J"
	else
		echo "SOURCE_ABSENT journal"
	fi
else
	echo "SOURCE_ABSENT journal"
fi

echo "== source=dmesg =="
if command -v dmesg >/dev/null 2>&1; then
	if D=$(dmesg 2>&1); then
		printf '%s\n' "$D" | tail -n 200
	else
		echo "SOURCE_ABSENT dmesg"
	fi
else
	echo "SOURCE_ABSENT dmesg"
fi
exit 0
