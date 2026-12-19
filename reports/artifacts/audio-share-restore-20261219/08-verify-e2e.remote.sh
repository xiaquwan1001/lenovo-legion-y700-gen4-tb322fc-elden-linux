#!/bin/bash
# 08-verify-e2e.remote.sh — audio-share 客户端端到端验收（设备侧，root 跑；只读为主）
set -u
U="runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001"
echo "== A4.1 pw-cat 流计数 =="
$U wpctl status 2>/dev/null | grep -c 'pw-cat'
echo "== wpctl 里 pw-cat 挂在哪（streams 段） =="
$U wpctl status 2>/dev/null | sed -n '/Streams:/,$p' | head -20
echo "== A4.2 日志命中 TCP connected|play session =="
$U journalctl --user-unit audio-share-client -n 40 --no-pager -q 2>/dev/null | grep -cE 'TCP connected|play session'
$U journalctl --user-unit audio-share-client -n 12 --no-pager -q 2>/dev/null
echo "== systemd 单元属性 =="
$U systemctl --user is-enabled audio-share-client.service 2>&1
$U systemctl --user is-active audio-share-client.service 2>&1
$U systemctl --user show audio-share-client.service -p Restart -p RestartUSec -p ExecStart -p ExecStartPre -p TimeoutStartUSec -p NRestarts -p ActiveState -p SubState -p After -p Wants 2>&1
echo "== Linger =="
loginctl show-user xuqianhui1001 -p Linger -p State 2>&1
echo "== 进程（as-client 在跑） =="
ps -eo pid,etimes,comm,args | grep -E '[a]s-client' | head -5
echo "== A4.3 吞吐（UDP InOctets 5 s 差值 / 5） =="
r1=$(awk '/^Udp:/{getline; print $2, $1}' /proc/net/snmp; awk '/^Udp:/{getline; print $2, $1}' /proc/net/snmp | tail -1)
# 直接读 Udp InOctets 字段（第 2 列）
f1=$(awk '/^Udp: /{n++; if(n==2) print $2}' /proc/net/snmp)
d1=$(awk '/^Udp: /{n++; if(n==2) print $1}' /proc/net/snmp)
sleep 5
f2=$(awk '/^Udp: /{n++; if(n==2) print $2}' /proc/net/snmp)
d2=$(awk '/^Udp: /{n++; if(n==2) print $1}' /proc/net/snmp)
echo "Udp InOctets delta5s=$((f2-f1)) => $(( (f2-f1)/5 )) B/s ; InDatagrams delta5s=$((d2-d1))"
echo "== usb0 计数（/proc/net/dev，5 s 差值） =="
g1=$(awk -F'[: ]+' '/usb0/{print $3}' /proc/net/dev)
sleep 3
g2=$(awk -F'[: ]+' '/usb0/{print $3}' /proc/net/dev)
echo "usb0 rx_bytes delta3s=$((g2-g1)) => $(( (g2-g1)/3 )) B/s"
