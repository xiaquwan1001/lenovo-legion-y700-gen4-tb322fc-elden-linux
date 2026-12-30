#!/bin/bash
# serial-tap-keep.sh — 宿主侧 ttyGS0 串口采集（自动重开）
# 为什么需要：/dev/ttyACM0 是设备 ttyGS0 gadget 串口，换线/重启/fastboot 期间会挂断，
# 单条 `timeout N cat` 会提前退出并留下空窗；本脚本在 deadline 前不断重开并 append 到同一文件。
# usage: setsid nohup bash serial-tap-keep.sh <out-log> <deadline-epoch>
OUT=${1:?out log}
DEADLINE=${2:?deadline epoch}
while [ "$(date +%s)" -lt "$DEADLINE" ]; do
	timeout 60 cat /dev/ttyACM0 >> "$OUT" 2>/dev/null
	sleep 1
done
