#!/bin/bash
set -euo pipefail
umask 077
[[ $DEVICE_LOCK_HELD == 1 && $DEV_LEASE_SERIAL == "$SER" && $TASK == D01 && $ROUND =~ ^[123]$ ]]
[[ $DEV_LEASE_MODE == critical || ( $DEV_LEASE_MODE == recover && $1 == unstage ) ]]
case $PHASE:$1 in baseline:stage|baseline:unstage|candidate:health) ;; *) exit 64;; esac
D=$O/D01
ctl=device/scripts/device-ctl
[[ $($ctl ssh 'uname -r; cat /proc/sys/kernel/random/boot_id') == "$UTS"$'\n'"$BOOT_ID" ]]
sha256sum -c "$D/inputs.sha256" >/dev/null
src=distro/packaging/elden-userland/extra
key=$W/private-addr
seal=$D/round-$ROUND/seal
if [[ $1 == stage ]]; then
    [[ ! -e $seal && ! -e $key ]]
    python3 -c 'import secrets;print(secrets.token_hex(32))' > "$seal"
fi
[[ -s $seal ]]
tmp=$($ctl ssh 'mktemp -d /tmp/daily-aux.XXXXXXXXXX')
[[ $tmp =~ ^/tmp/daily-aux\.[a-zA-Z0-9]{10}$ ]]
cleanup() {
    rm -f -- "$key"
    "$ctl" ssh "rm -rf -- $tmp && test ! -e $tmp"
}
trap cleanup EXIT
put(){ "$ctl" put "$1" "$tmp/$2" --mode 600 >/dev/null; }
put "$D/on-device.sh" apply
put kernel/build/scripts/check-elden-daily-runtime.sh runtime
put "$seal" seal
if [[ $1 != health ]]; then
    put "$D/service" service
    if [[ $1 == stage ]]; then put device/out/hapticd/elden-hapticd hapticd; fi
    put kernel/wifi-bt/scripts/elden-bt-provision.sh provision
    put "$src/usr/local/sbin/elden-sensorspd-ready" ready
    put "$src/etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf" condition
fi
python3 -B kernel/wifi-bt/scripts/elden-bt-identity.py "$key"
put "$key" identity
rm -f -- "$key"
# All phases share the same private seal; a failed run still unarms before returning.
trace_stage() {
    put "$D/boot-stage.sh" boot-stage.sh || return 1
    put "$D/elden-dpu-trace.service" elden-dpu-trace.service || return 1
    put kernel/display/scripts/dpu-flush-trace.sh trace.sh || return 1
    S_TIMEOUT=30 "$ctl" ssh "sh $tmp/boot-stage.sh $1" > "$E/trace-$1.txt" || return 1
}
trace_read() {
    . device/scripts/lib-ssh.sh
    local run=/run/elden-dpu-trace unit=elden-dpu-trace.service
    S "test ! -e /etc/elden-dpu-trace/armed && cmp -s $tmp/seal $run/seal && test -s $run/trace && cat $run/trace" 30 | gzip -1 > "$W/trace.gz" || return 1
    S "systemctl show -p ActiveState -p Result -p ExecMainStatus -p ExecMainStartTimestampMonotonic $unit; journalctl -b --no-pager -o short-monotonic _COMM=phoc -g 'DSI-1: Modesetting' | head -4" 15 > "$W/trace-unit" || return 1
    grep -Fxq 'Result=success' "$W/trace-unit" && grep -Fxq 'ActiveState=inactive' "$W/trace-unit" || return 1
    S 'cd /sys/kernel/tracing && test -z "$(ls -A instances)" && test "$(wc -l < kprobe_events)" = 0' 10 || return 1
    gzip -t "$W/trace.gz" || return 1
    zgrep -Fx "# arm=boot boot=$BOOT_ID uts=$UTS" "$W/trace.gz" || return 1
    zgrep -Fx '# lost=0' "$W/trace.gz" || return 1
    zgrep -E '^# cleanup=0 final=' "$W/trace.gz" || return 1
    zgrep -c 'dpu_enc_trigger_flush:' "$W/trace.gz" || return 1
}
rc=0
case $1 in
    health) trace_read > "$E/trace-read.txt" || rc=76 ;;
    unstage) trace_stage drop || rc=77 ;;
esac
S_TIMEOUT=90 "$ctl" ssh "sh $tmp/apply $1 $BOOT_ID $UTS $ROUND" > "$E/$1.txt"
if [[ $1 == stage ]]; then trace_stage stage; fi
exit "$rc"
