#!/bin/bash
# run.sh — host orchestration for t-20261226-e5bb4c (stevia state-only-commit OSK device test).
# Self-locks via lib-device-lock.sh; every remote call goes through device-ctl.
# Usage: run.sh <upload|snap TAG|foot|seq TAG GAP TR...|probe-on|probe-off|fetch TAG|
#               fetch-stevia-log TAG|deploy <local_bin> <expected_sha>|rollback <bak_path> <expected_sha>|
#               put <local> <remote> | ssh <cmd...>>
set -u
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
O=$ROOT/device/out/t-20261226-e5bb4c
D=$O/scripts
L=$O/logs
mkdir -p "$L" "$O/data" "$O/screens" "$O/backup"
export S_TIMEOUT=${S_TIMEOUT:-240}
. "$ROOT/device/scripts/lib-device-lock.sh"
device_lock_acquire >/dev/null 2>&1 || { echo "lock failed" >&2; exit 1; }
DC=$ROOT/device/scripts/device-ctl

say() { printf '%s\n' "$*" | tee -a "$L/run.log"; }
dssh() { local t=${TMO:-180}; S_TIMEOUT=$t timeout -k 5 $((t+20)) "$DC" ssh "$@"; }

case "${1:-}" in
upload)
    for f in ack-state.sh ack-seq.sh ack-foot-open.sh ack-probe-on.sh ack-probe-off.sh ack-deploy.sh ack-rollback.sh ack-restore.sh; do
        timeout -k 5 90 "$DC" put "$D/$f" "/tmp/$f" --mode 755 2>&1 | tee -a "$L/run.log" || { say "!! put $f failed"; exit 1; }
    done
    say "uploaded ack-*.sh -> /tmp/"
    ;;
snap)
    TMO=150 dssh "sh /tmp/ack-state.sh ${2:-snap}" 2>&1 | tee -a "$L/run.log"
    ;;
foot)
    TMO=90 dssh "KEEP_FOOT_PID=${2:-0} sh /tmp/ack-foot-open.sh" 2>&1 | tee -a "$L/run.log"
    ;;
seq)
    tag=$2; gap=$3; shift 3
    TMO=300 dssh "sh /tmp/ack-seq.sh $tag $gap $*" 2>&1 | tee -a "$L/run.log"
    ;;
probe-on)
    TMO=120 dssh "sh /tmp/ack-probe-on.sh" 2>&1 | tee -a "$L/run.log"
    ;;
probe-off)
    TMO=120 dssh "sh /tmp/ack-probe-off.sh" 2>&1 | tee -a "$L/run.log"
    ;;
fetch)
    tag=$2
    mkdir -p "$O/data/$tag"
    for f in seq.log journal.txt; do
        timeout -k 5 120 "$DC" get "/tmp/ack-data/$tag/$f" "$O/data/$tag/$f" 2>&1 | tee -a "$L/run.log"
    done
    ;;
fetch-stevia-log)
    tag=$2
    mkdir -p "$O/data/$tag"
    timeout -k 5 300 "$DC" get /tmp/ack-stevia.log "$O/data/$tag/stevia-wayland-debug.log" 2>&1 | tee -a "$L/run.log"
    ;;
deploy)
    bin=$2; exp=$3
    local_name=$(basename "$bin")
    timeout -k 5 120 "$DC" put "$bin" "/tmp/$local_name" --mode 755 2>&1 | tee -a "$L/run.log" || exit 1
    TMO=150 dssh "sh /tmp/ack-deploy.sh /tmp/$local_name $exp /root/bak-stevia-pre-osk-ack-20261228" 2>&1 | tee -a "$L/run.log"
    ;;
rollback)
    TMO=150 dssh "sh /tmp/ack-rollback.sh $2 $3" 2>&1 | tee -a "$L/run.log"
    ;;
put)
    timeout -k 5 120 "$DC" put "$2" "$3" --mode 755 2>&1 | tee -a "$L/run.log"
    ;;
get)
    timeout -k 5 120 "$DC" get "$2" "$3" 2>&1 | tee -a "$L/run.log"
    ;;
ssh)
    shift
    dssh "$@" 2>&1 | tee -a "$L/run.log"
    ;;
*) echo "usage: $0 <upload|snap TAG|foot [keep_pid]|seq TAG GAP TR...|probe-on|probe-off|fetch TAG|fetch-stevia-log TAG|deploy BIN SHA|rollback BAK SHA|put L R|get R L|ssh CMD>"; exit 2 ;;
esac
