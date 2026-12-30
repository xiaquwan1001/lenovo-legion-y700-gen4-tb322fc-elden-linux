#!/bin/bash
# window-boot-and-arm.sh — v19 hwtest 窗口前半（宿主侧驱动）：
#   槽复核 -> 软路径进 fastboot -> 零写盘 fastboot boot -> 等 usb0 ssh 回来
#   -> 部署 window-watch.sh 并在设备侧后台常驻 -> 基线采样 -> 回传证据。
# 只在 device-lock.sh 持锁内运行；不刷写任何分区；不改 v19 补丁；不写 typec data_role。
# usage: bash device/scripts/device-lock.sh -w 900 bash <this> <boot.img>
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../../../.." && pwd)
cd "$ROOT" || exit 1
IMG=${1:?boot.img}
SER=${SER:-HA2EXB0E}
ART="$ROOT/kernel/usb/reports/artifacts/dwc3-v19-hwtest-window-20261229"
H=$ART/host
mkdir -p "$H"
SSH="ssh -n -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 -o BatchMode=yes"
TAB=root@192.168.7.1
log() { echo "[$(date +%H:%M:%S)] $*"; }

log "== sha256 =="; sha256sum "$IMG" | tee "$H/sha256.txt"

log "== device-ctl who (pre-boot) =="
bash device/scripts/device-ctl who > "$H/who-pre.txt" 2>&1
sed -n '1,5p' "$H/who-pre.txt"
if ! grep -q "active槽 : _b" "$H/who-pre.txt"; then log "STOP: active slot != _b"; exit 9; fi

log "== to-fastboot (soft path) =="
bash device/scripts/to-fastboot.sh > "$H/to-fastboot.log" 2>&1; rc=$?
echo "to-fastboot rc=$rc"; tail -8 "$H/to-fastboot.log"
[ "$rc" = 0 ] || { log "STOP: to-fastboot rc=$rc"; exit 1; }

timeout 10 fastboot devices > "$H/fastboot-devices.txt" 2>&1
cat "$H/fastboot-devices.txt"

log "== fb-boot (zero-write) =="
SER=$SER bash device/scripts/fb-boot.sh "$IMG" > "$H/fb-boot.log" 2>&1; rc=$?
echo "fb-boot rc=$rc"; tail -8 "$H/fb-boot.log"
[ "$rc" = 0 ] || { log "STOP: fb-boot rc=$rc"; exit 1; }

log "== wait usb0 ssh for dwc3v19 kernel =="
r=""
for i in $(seq 1 60); do
	r=$(timeout 6 $SSH $TAB 'uname -r' 2>/dev/null | tr -d '\r')
	case "$r" in *dwc3v19*) log "booted after $((i * 3))s: uname -r = $r"; break;; esac
	sleep 3
done
printf '%s\n' "$r" > "$H/uname-r.txt"
case "$r" in *dwc3v19*) : ;; *) log "STOP: usb0 ssh 未见到 dwc3v19 内核（uname_r='$r'）"; exit 1;; esac

timeout 10 $SSH $TAB 'cat /proc/sys/kernel/random/boot_id; uname -r; cat /proc/cmdline; cat /proc/uptime' \
	> "$H/test-boot-id.txt" 2>&1
cat "$H/test-boot-id.txt"

log "== deploy window-watch.sh + v19-baseline-dev.sh =="
timeout 20 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
	"$ART/window-watch.sh" "$TAB:/tmp/window-watch.sh"
timeout 20 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
	kernel/usb/reports/artifacts/dwc3-v19-hwtest-20261229/v19-baseline-dev.sh "$TAB:/tmp/v19-baseline-dev.sh"
timeout 20 $SSH $TAB 'chmod +x /tmp/window-watch.sh /tmp/v19-baseline-dev.sh; mkdir -p /var/tmp/v19-hwtest-window; rm -f /tmp/stop-v19watch; ls -l /tmp/window-watch.sh'

log "== start watcher (nohup setsid, detached) =="
timeout 20 $SSH $TAB 'nohup setsid sh /tmp/window-watch.sh >/dev/null 2>&1 </dev/null & echo started'
sleep 4

log "== verify watcher armed =="
timeout 20 $SSH $TAB 'echo "pidfile=$(cat /tmp/v19watch.pid 2>&1)"; echo "-- ps --"; ps -eo pid,ppid,comm,args 2>/dev/null | grep -E "[w]indow-watch|[t]race_pipe|[s]ystemd-inhibit" ; echo "-- kprobe_events --"; cat /sys/kernel/debug/tracing/kprobe_events 2>&1; echo "-- kprobes enable=$(cat /sys/kernel/debug/tracing/events/kprobes/enable 2>&1) tracing_on=$(cat /sys/kernel/debug/tracing/tracing_on 2>&1) --"; echo "-- suspend.target: $(systemctl is-enabled suspend.target 2>&1) --"; echo "-- watch.tsv wc=$(wc -l < /var/tmp/v19-hwtest-window/watch.tsv 2>&1) --"; tail -3 /var/tmp/v19-hwtest-window/watch.tsv 2>&1; echo "-- events.log --"; cat /var/tmp/v19-hwtest-window/events.log 2>&1' \
	> "$H/arm-verify.txt" 2>&1
cat "$H/arm-verify.txt"

log "== baseline snapshot (v19-baseline-dev.sh, device /var/tmp/v19-hwtest-window/baseline.txt) =="
timeout 60 $SSH $TAB 'sh /tmp/v19-baseline-dev.sh baseline > /var/tmp/v19-hwtest-window/baseline.txt 2>&1; wc -l /var/tmp/v19-hwtest-window/baseline.txt'
timeout 30 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
	"$TAB:/var/tmp/v19-hwtest-window/baseline.txt" "$H/baseline.txt"; echo "scp rc=$?"
sed -n '1,90p' "$H/baseline.txt"

log "== copy watch.tsv head / events / kprobe_events back =="
timeout 30 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
	"$TAB:/var/tmp/v19-hwtest-window/watch.tsv" "$H/watch-initial.tsv"; echo "scp watch rc=$?"
timeout 30 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
	"$TAB:/var/tmp/v19-hwtest-window/events.log" "$H/events.log"; echo "scp events rc=$?"
timeout 30 scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
	"$TAB:/var/tmp/v19-hwtest-window/dmesg-filter.log" "$H/dmesg-filter-initial.log"; echo "scp dmesg rc=$?"
log "DONE boot+arm (设备保持在测试内核，watcher 在跑)"
