#!/bin/bash
# 13-restart-test.remote.sh — Restart=always 判据（设备侧，root 跑）
set -u
U="runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001"
echo "== 杀前 =="
$U systemctl --user show audio-share-client.service -p NRestarts -p ActiveState -p MainPID
echo "== 精确名杀 as-client（comm=as-client，非 -f 匹配） =="
pkill -x as-client && echo "pkill -x as-client rc=0" || echo "pkill rc=$?"
for i in 1 2 3 4 5 6 7 8 9 10; do
	sleep 1
	st=$($U systemctl --user is-active audio-share-client.service 2>&1)
	nr=$($U systemctl --user show audio-share-client.service -p NRestarts | cut -d= -f2)
	mp=$($U systemctl --user show audio-share-client.service -p MainPID | cut -d= -f2)
	echo "t+${i}s state=$st NRestarts=$nr MainPID=$mp"
	[ "$st" = active ] && [ "$nr" -ge 1 ] && break
done
echo "== 重启后日志（末 10 行） =="
$U journalctl --user-unit audio-share-client -n 10 --no-pager -q
echo "== 重启后 pw-cat 流 =="
$U wpctl status 2>/dev/null | grep -c 'pw-cat'
ps -eo pid,etimes,comm | grep -E '[a]s-client'
