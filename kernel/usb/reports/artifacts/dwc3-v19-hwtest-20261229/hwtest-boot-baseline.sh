#!/bin/bash
# hwtest-boot-baseline.sh — phase 1: slot check -> to-fastboot -> zero-write fb-boot -> baseline capture.
# MUST be run under device-lock.sh (outer). Host side only; writes evidence to /tmp/v19hw and /var/tmp/v19-hwtest (device).
# usage: bash <this> <boot.img>
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../../../.." && pwd)
cd "$ROOT" || exit 1
IMG=${1:?boot.img}
SER=${SER:-HA2EXB0E}
W=/tmp/v19hw
mkdir -p "$W"
SSH="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 -o BatchMode=yes"
TAB=root@192.168.7.1
log() { echo "[$(date +%H:%M:%S)] $*"; }

log "sha256 $(sha256sum "$IMG")"
log "== device-ctl who =="
bash device/scripts/device-ctl who > "$W/who-pre.txt" 2>&1
sed -n '1,6p' "$W/who-pre.txt"
grep -q "active槽 : _b" "$W/who-pre.txt" || { log "STOP: active slot is not _b"; exit 9; }

# start serial capture (out-of-band console, host ttyACM0)
if [ -c /dev/ttyACM0 ]; then
  ( timeout 300 cat /dev/ttyACM0 > "$W/serial-boot.log" 2>/dev/null ) &
  SER_PID=$!
  log "serial capture pid=$SER_PID -> $W/serial-boot.log"
else
  log "WARN: no /dev/ttyACM0"
fi

log "== fb-boot --check (slot gate) =="
SER=$SER bash device/scripts/fb-boot.sh --check > "$W/fb-check.txt" 2>&1; echo "rc=$?"; cat "$W/fb-check.txt"

log "== enter fastboot (soft path) =="
bash device/scripts/to-fastboot.sh > "$W/to-fastboot.log" 2>&1; echo "to-fastboot rc=$?"; tail -6 "$W/to-fastboot.log"
timeout 10 fastboot devices > "$W/fastboot-devices.txt" 2>&1; cat "$W/fastboot-devices.txt"

log "== fb-boot (zero-write fastboot boot) =="
SER=$SER bash device/scripts/fb-boot.sh "$IMG" > "$W/fb-boot.log" 2>&1; echo "fb-boot rc=$?"; tail -6 "$W/fb-boot.log"

log "== wait for kernel boot (ssh usb0 uname -r contains dwc3v19) =="
r=""
for i in $(seq 1 60); do
  r=$(timeout 6 $SSH $TAB 'uname -r' 2>/dev/null | tr -d '\r')
  case "$r" in *dwc3v19*) log "booted: uname -r = $r after $((i*3))s"; break;; esac
  sleep 3
done
echo "$r" > "$W/uname-r.txt"
if [ -z "$r" ] || ! case "$r" in *dwc3v19*) true;; *) false;; esac; then
  log "WARN: did not see dwc3v19 UTS via usb0 ssh (uname_r='$r'); checking serial log"
  tr -d '\r' < "$W/serial-boot.log" 2>/dev/null | grep -a "Linux version" | tail -2
fi

log "== deploy device baseline script =="
timeout 20 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
  kernel/usb/reports/artifacts/dwc3-v19-hwtest-20261229/v19-baseline-dev.sh $TAB:/tmp/v19-baseline-dev.sh
timeout 20 $SSH $TAB 'mkdir -p /var/tmp/v19-hwtest; chmod +x /tmp/v19-baseline-dev.sh'

log "== baseline snapshot =="
timeout 60 $SSH $TAB 'sh /tmp/v19-baseline-dev.sh baseline > /var/tmp/v19-hwtest/baseline.txt 2>&1; wc -l /var/tmp/v19-hwtest/baseline.txt'
timeout 30 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  $TAB:/var/tmp/v19-hwtest/baseline.txt "$W/baseline.txt"; echo "scp rc=$?"
log "== baseline (first 120 lines) =="
sed -n '1,120p' "$W/baseline.txt" 2>/dev/null
log "DONE phase1"
