#!/bin/bash
# window-extend.sh — 主机侧守护：物理换线窗口期间，一旦设备 usb0 ssh 回来且
#   device watcher 已结束/临近到期，就把 watcher 以 DUR=1800 续起来（保留 /var/tmp/v19-hwtest-window 已采日志）。
# 只读设备状态 + 续 watcher；不写分区、不碰电源键、不写 typec data_role。
# usage: setsid nohup bash window-extend.sh >/dev/null 2>&1 &
ROOT=/home/xuqianhui/y700-elden
ART="$ROOT/kernel/usb/reports/artifacts/dwc3-v19-hwtest-window-20261229"
LOG="$ART/host/auto-extend.log"
SSH="ssh -n -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=6 -o BatchMode=yes"
TAB=root@192.168.7.1
DEADLINE=$(( $(date +%s) + 1800 ))
log() { printf '[%s] %s\n' "$(date -Is)" "$*" >> "$LOG"; }
log "auto-extend start deadline=$DEADLINE"

restarted=0
while :; do
	now=$(date +%s)
	[ "$now" -ge "$DEADLINE" ] && { log "deadline reached, exit (restarted=$restarted)"; exit 0; }
	out=$(timeout 12 $SSH $TAB '
		pid=$(cat /tmp/v19watch.pid 2>/dev/null)
		if [ -n "$pid" ] && [ -r "/proc/$pid/cmdline" ] && tr "\0" " " < "/proc/$pid/cmdline" | grep -q "window-watch.sh"; then
			st=$(grep "watcher start" /var/tmp/v19-hwtest-window/events.log 2>/dev/null | tail -1)
			echo "ALIVE pid=$pid $st"
		else
			echo "DEAD pid=${pid:-none}"
		fi' 2>/dev/null | tr -d '\r')
	case "$out" in
	ALIVE*)
		# 解析最近一次 watcher start 的时间与 DUR，剩余 < 120s 则续期
		start=$(printf '%s' "$out" | grep -oE '\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:+]+' | tr -d '[' )
		dur=$(printf '%s' "$out" | grep -oE 'DUR=[0-9]+' | tail -1 | cut -d= -f2)
		if [ -n "$start" ] && [ -n "$dur" ]; then
			ss=$(date -d "$start" +%s 2>/dev/null)
			if [ -n "$ss" ]; then
				left=$(( ss + dur - $(date +%s) ))
				if [ "$left" -gt 120 ]; then
					last_key="ALIVE-$left"
					if [ "${last_key:-}" != "${seen_key:-}" ]; then log "alive left=$left s ($out)"; seen_key=$last_key; fi
					sleep 3; continue
				fi
				log "watcher near expiry (left=$left s) -> re-arm DUR=1800"
			fi
		else
			sleep 3; continue
		fi
		;;
	DEAD*) log "watcher not alive ($out) -> re-arm DUR=1800" ;;
	*) sleep 3; continue ;;
	esac

	# 续期：先清掉旧 watcher 及其 trace_pipe/inhibit 子进程（避免 kprobe.log 双写）
	timeout 20 $SSH $TAB '
		pid=$(cat /tmp/v19watch.pid 2>/dev/null)
		[ -n "$pid" ] && kill "$pid" 2>/dev/null
		for p in $(ps -eo pid,args 2>/dev/null | grep "[t]race_pipe" | awk "{print \$1}"); do kill "$p" 2>/dev/null; done
		for p in $(ps -eo pid,args 2>/dev/null | grep "[s]ystemd-inhibit" | awk "{print \$1}"); do kill "$p" 2>/dev/null; done
		rm -f /tmp/stop-v19watch
		sleep 1
		DUR=1800 nohup setsid sh /tmp/window-watch.sh >/dev/null 2>&1 </dev/null &
		sleep 4
		echo "newpid=$(cat /tmp/v19watch.pid 2>&1)"
		ps -eo pid,ppid,comm,args 2>/dev/null | grep -E "[w]indow-watch|[t]race_pipe|[s]ystemd-inhibit"
		tail -4 /var/tmp/v19-hwtest-window/events.log
	' >> "$LOG" 2>&1
	restarted=$((restarted + 1))
	log "re-arm done count=$restarted"
	sleep 10
done
