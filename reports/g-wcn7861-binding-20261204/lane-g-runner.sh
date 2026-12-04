#!/bin/bash
# lane g device window: zero-write boot + BT evidence + return to production
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
SER=HA2EXB0E
IMG=out/boot-elden-vk200.img
OUT=reports/g-wcn7861-binding-20261204
mkdir -p "$OUT"
log() { echo "[$(date -u +%H:%M:%SZ)] $*" | tee -a "$OUT/lane-g-runner.log"; }

log "== 0. 前置：设备现态 =="
timeout -k 5 40 ssh -o ConnectTimeout=8 root@192.168.7.1 'uname -r; cat /proc/cmdline' 2>&1 | tee "$OUT/pre-state.txt"
log "img=$(sha256sum "$IMG" | cut -c1-16) size=$(stat -c%s "$IMG")"

log "== 1. Linux → bootloader =="
SER=$SER timeout -k 10 180 scripts/to-bootloader.sh 2>&1 | tail -8 | tee "$OUT/to-bl.txt"
log "rc=$?"

log "== 2. fastboot 现态 =="
timeout -k 5 30 fastboot -s "$SER" devices 2>&1 | tee "$OUT/fb-devices.txt"

log "== 3. 零写盘 fastboot boot =="
timeout -k 10 300 fastboot -s "$SER" boot "$IMG" 2>&1 | tail -5 | tee "$OUT/fb-boot.txt"
log "rc=$?"

log "== 4. 等 SSH 回来（≤150 s） =="
ok=0
for i in $(seq 1 30); do
  if timeout -k 5 15 ssh -o ConnectTimeout=5 -o BatchMode=yes root@192.168.7.1 'true' >/dev/null 2>&1; then ok=1; break; fi
  sleep 5
done
log "ssh_ok=$ok after $((5*i))s"
[ "$ok" = 1 ] || { log "FATAL: SSH 没回来，设备应已由 panic=15/硬件回落 boot_b"; exit 11; }

log "== 5. 采集（系统面 + 蓝牙面） =="
timeout -k 5 90 ssh -o ConnectTimeout=8 root@192.168.7.1 '
  echo "uname: $(uname -r)"
  echo "uptime: $(uptime -p)"
  echo "cmdline: $(cat /proc/cmdline)"
  echo "--- failed units ---"; systemctl --failed --no-legend | head -5
  echo "phoc=$(ps -eo comm | grep -cx phoc)"
  echo "drm=$(cat /sys/class/drm/card0-DSI-1/status 2>/dev/null)"
  echo "--- hciconfig ---"; hciconfig -a 2>/dev/null | head -10
  echo "--- dmesg bt ---"; dmesg | grep -iE "brhbtnv20|brhbtfw20|hci_qca|Bluetooth: hci0" | tail -20
  echo "--- dt node ---"; for f in /sys/firmware/devicetree/base/soc*/geniqup*/uart*/bluetooth; do [ -d "$f" ] && echo "$f exists"; done 2>/dev/null | head -3
' 2>&1 | tee "$OUT/boot-hci.log"

log "== 6. device-regression --quick =="
timeout -k 10 600 scripts/device-regression.sh --quick 2>&1 | tail -25 | tee "$OUT/regression.txt"
log "reg_rc=$?"

log "== 7. 回生产 =="
timeout -k 5 40 ssh -o ConnectTimeout=8 root@192.168.7.1 'sync; echo b > /proc/sysrq-trigger' 2>&1 | tail -2
ok=0
for i in $(seq 1 30); do
  if timeout -k 5 15 ssh -o ConnectTimeout=5 -o BatchMode=yes root@192.168.7.1 'true' >/dev/null 2>&1; then ok=1; break; fi
  sleep 5
done
log "back_ssh_ok=$ok after $((5*i))s"
[ "$ok" = 1 ] || { log "FATAL: 回程后 SSH 未回"; exit 12; }
timeout -k 5 60 ssh -o ConnectTimeout=8 root@192.168.7.1 'uname -r; cat /proc/cmdline; echo "phoc=$(ps -eo comm | grep -cx phoc)"; systemctl --failed --no-legend | wc -l' 2>&1 | tee "$OUT/post-state.txt"
log "== done =="
