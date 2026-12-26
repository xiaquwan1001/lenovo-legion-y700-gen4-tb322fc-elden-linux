#!/bin/bash
# D2 device orchestration: phoc !838 3s-OSK-ack attribution (read-mostly, stock phoc untouched).
# Self-locks via lib-device-lock.sh; every remote call goes through device-ctl (timeout -k inside).
# Usage: run.sh <upload|snap TAG|foot|seq TAG GAP TR...|probe-on|probe-off|fetch TAG|journal-boot>
set -u
ROOT=/home/xuqianhui/y700-elden
O=$ROOT/device/out/t136-phoc-3s-osk-ack-20261226
L=/tmp/d2logs
D=$O/device-scripts
mkdir -p "$L" "$O/data"
export S_TIMEOUT=${S_TIMEOUT:-180}
. "$ROOT/device/scripts/lib-device-lock.sh"
device_lock_acquire
DC=$ROOT/device/scripts/device-ctl

say() { printf '%s\n' "$*" | tee -a "$L/run.log"; }
dssh() { local t=${TMO:-120}; S_TIMEOUT=$t timeout -k 5 $((t+20)) "$DC" ssh "$@"; }

case "${1:-}" in
upload)
    for f in d2-probe.sh d2-probe2.sh d2-state.sh d2-seq.sh d2-foot-open.sh d2-stevia-probe-on.sh d2-stevia-probe-off.sh; do
        timeout -k 5 90 "$DC" put "$D/$f" "/tmp/$f" --mode 755 || { say "!! put $f failed"; exit 1; }
    done
    say "uploaded d2-*.sh -> /tmp/"
    ;;
snap)
    TMO=120 dssh "sh /tmp/d2-state.sh ${2:-snap}" 2>&1 | tee -a "$L/run.log"
    ;;
foot)
    TMO=90 dssh "sh /tmp/d2-foot-open.sh" 2>&1 | tee -a "$L/run.log"
    ;;
seq)
    tag=$2; gap=$3; shift 3
    TMO=240 dssh "sh /tmp/d2-seq.sh $tag $gap $*" 2>&1 | tee -a "$L/run.log"
    ;;
probe-on)
    TMO=90 dssh "sh /tmp/d2-stevia-probe-on.sh" 2>&1 | tee -a "$L/run.log"
    ;;
probe-off)
    TMO=90 dssh "sh /tmp/d2-stevia-probe-off.sh" 2>&1 | tee -a "$L/run.log"
    ;;
fetch)
    tag=$2
    mkdir -p "$O/data/$tag"
    for f in seq.log journal.txt; do
        timeout -k 5 120 "$DC" get "/tmp/d2-data/$tag/$f" "$O/data/$tag/$f" 2>&1 | tee -a "$L/run.log"
    done
    ;;
fetch-stevia-log)
    tag=$2
    mkdir -p "$O/data/$tag"
    timeout -k 5 240 "$DC" get /tmp/d2-stevia.log "$O/data/$tag/stevia-wayland-debug.log" 2>&1 | tee -a "$L/run.log"
    ;;
journal-boot)
    TMO=120 dssh "journalctl -b --no-pager -o short-precise _COMM=phoc | grep -E 'Timeout \(3000ms\)|assertion|Layersurface|layout transaction' " > "$L/journal-boot-phoc.txt" 2>&1
    wc -l "$L/journal-boot-phoc.txt"
    ;;
*) echo "usage: $0 <upload|snap TAG|foot|seq TAG GAP TR...|probe-on|probe-off|fetch TAG|fetch-stevia-log TAG|journal-boot>"; exit 2 ;;
esac
