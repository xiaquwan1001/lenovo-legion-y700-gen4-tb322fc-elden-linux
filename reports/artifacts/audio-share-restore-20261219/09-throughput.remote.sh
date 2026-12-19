#!/bin/bash
# 09-throughput.remote.sh — 端到端 PCM 吞吐实测（设备侧，root 跑；只读 /proc 计数）
set -u
echo "== usb0 rx_bytes（5 s 差值；PCM 走 TCP 控制 + UDP 数据） =="
a=$(grep -E 'usb0:' /proc/net/dev | sed 's/^[^:]*://' | awk '{print $1}')
b=$(grep -E 'usb0:' /proc/net/dev | sed 's/^[^:]*://' | awk '{print $2}')
sleep 5
a2=$(grep -E 'usb0:' /proc/net/dev | sed 's/^[^:]*://' | awk '{print $1}')
b2=$(grep -E 'usb0:' /proc/net/dev | sed 's/^[^:]*://' | awk '{print $2}')
echo "usb0 rx_bytes delta = $((a2-a)) => $(( (a2-a)/5 )) B/s ; rx_packets delta = $((b2-b)) => $(( (b2-b)/5 )) pkt/s"
echo "== /proc/net/snmp Udp InDatagrams（5 s 差值） =="
u1=$(grep '^Udp:' /proc/net/snmp | tail -1 | awk '{print $2}')
sleep 5
u2=$(grep '^Udp:' /proc/net/snmp | tail -1 | awk '{print $2}')
echo "Udp InDatagrams delta = $((u2-u1)) => $(( (u2-u1)/5 )) dgram/s（f32/2ch/48k 每 10 ms 一包 → 期望 ~100/s，字节 ~384 KB/s）"
echo "== as-client 进程详情 =="
ps -eo pid,etimes,rss,comm | grep -E '[a]s-client'
echo "== pw-cat 进程 =="
ps -eo pid,etimes,rss,args | grep -E '[p]w-cat' | head -3
