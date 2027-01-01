#!/bin/bash
# D02 variant of D01's hooks.sh. Only the H09 bwrap fixture supplies these inputs.
set -euo pipefail
umask 077
[[ $RUN == offline-fixture && $PWD == /work/* && -f /in/suite && ! -e /dev/bus && ! -e /run ]]
[[ $DEVICE_LOCK_HELD == 1 && $DEV_LEASE_SERIAL == "$SER" && $TASK == D02 && $ROUND == 1 ]]
[[ $DEV_LEASE_MODE == critical || ( $DEV_LEASE_MODE == recover && $1 == unstage ) ]]
case $PHASE:$1 in baseline:stage|baseline:unstage|candidate:health) ;; *) exit 64;; esac
D=$O/D02
R=$D/round-1
[[ $W == "$R/$PHASE" && $E == "$A/D02/round-1/$PHASE" && $UTS =~ ^[0-9][a-zA-Z0-9._+-]+$ && $BOOT_ID =~ ^[a-f0-9-]{36}$ ]] || exit 65
ctl=device/scripts/device-ctl
seal=$R/seal
key=$W/private-addr
pack=$W/$1.pack
pending=$R/hook.pending
[[ ! -e $pending && ! -e $pack && ! -e $key ]] || exit 65
check_inputs() {
    [[ $(sha256sum "$D/inputs.sha256") == "$D02_INPUTS_SHA256  $D/inputs.sha256" ]] &&
        sha256sum -c "$D/inputs.sha256" >/dev/null
}
check_inputs || exit 65
if [[ $1 == stage ]]; then
    [[ ! -e $seal && ! -e $seal.sha256 ]] || exit 65
    python3 -IB -c 'import secrets;print(secrets.token_hex(32))' > "$seal"
    sha256sum "$seal" > "$seal.sha256"
fi
[[ -s $seal && ! -L $seal && $(sha256sum "$seal") == "$(<"$seal.sha256")" ]] || exit 65
# Never interpolate identity or seal data in argv, the remote command or E.
# One file per hook; fixed names only, no archive extraction or eval.
member() {
    local sum
    sum=$(sha256sum "$1")
    printf "base64 -d >%s <<'END_'\n" "$2"
    base64 "$1"
    printf "END_\ntest \"\$(sha256sum %s)\" = '%s  %s' || exit 74\n" "$2" "${sum%% *}" "$2"
}
tmp=
cleanup() {
    local primary=$? post=0
    trap - EXIT
    rm -f -- "$key" "$pack" || post=74
    if [[ -n $tmp && ! -e $pending ]]; then
        S_TIMEOUT=5 "$ctl" ssh "cd $tmp && flock -n . sh -c 'rm -f -- pack pack.dctl-new apply runtime seal service hapticd provision ready condition identity boot-stage.sh elden-dpu-trace.service trace.sh && rmdir $tmp && test ! -e $tmp'" || post=$?
    fi
    printf '%s\t%s\n' "$primary" "$post" > "$W/$action.status" || post=74
    exit "$((primary ? primary : post))"
}
action=$1
trap cleanup EXIT
python3 -IB "$D/identity.py" "$key"
{
    printf '%s\n' '#!/bin/sh' 'set -eu' 'umask 077' 'exec 8<.' 'flock -n 8 || exit 75'
    member "$D/on-device.sh" apply
    member "$D/runtime" runtime
    member "$seal" seal
    if [[ $1 != health ]]; then
        for f in service provision ready condition boot-stage.sh elden-dpu-trace.service trace.sh; do member "$D/$f" "$f"; done
        if [[ $1 == stage ]]; then member "$D/hapticd" hapticd; fi
    fi
    member "$key" identity
    cat "$D/d02-aux.sh"
} > "$pack"
rm -- "$key"
check_inputs || exit 65
sum=$(sha256sum "$pack")
remote=$(S_TIMEOUT=5 "$ctl" ssh "test \"\$(uname -r)\" = $UTS && test \"\$(cat /proc/sys/kernel/random/boot_id)\" = $BOOT_ID && mktemp -d /tmp/daily-aux.XXXXXXXXXX")
[[ $remote =~ ^/tmp/daily-aux\.[a-zA-Z0-9]{10}$ ]] || exit 65
tmp=$remote
printf '%s\n' "$tmp" > "$W/$1.remote"
timeout -k 2 25 "$ctl" put "$pack" "$tmp/pack" --mode 600 >/dev/null
# No further boot or compensating unstage after an ambiguous execution.
printf '%s\n' "$action" > "$pending"
rc=0
S_TIMEOUT=45 "$ctl" ssh "cd $tmp && test \"\$(sha256sum pack)\" = '${sum%% *}  pack' && sh ./pack $1 $BOOT_ID $UTS $ROUND" > "$W/$1.out" || rc=$?
last=$(tail -1 "$W/$1.out")
[[ $last == "D02A1 $tmp $1 $BOOT_ID $UTS $rc" && $rc -lt 124 ]] || exit "$((rc ? rc : 74))"
rm -- "$pending"
# Store only reviewed summary fields in E, never arbitrary remote stdout.
grep -E '^(staged|removed|stage: private input and sensor/BT units verified|unstage: absent; original unit, listener and production runtime read back|runtime_rc[[:space:]][0-9]+|address_match=[01]|configuration_missing=none|hapticd_active=1 hapticd_exe=match restarts=[0-9]+|listener_count[[:space:]][0-9]+|denied[[:space:]][0-9]+)$' "$W/$1.out" > "$E/$1.txt" || exit "$((rc ? rc : 74))"
(( ! rc )) || exit "$rc"
need() { [[ $(grep -Fxc "$1" "$E/$action.txt") == 1 ]] || exit 74; }
case $1 in
    stage) need 'stage: private input and sensor/BT units verified'; need staged ;;
    unstage) need removed; need 'unstage: absent; original unit, listener and production runtime read back' ;;
    health)
        need $'runtime_rc\t0'; need address_match=1; need configuration_missing=none
        need $'listener_count\t1'; need $'denied\t0'
        S_TIMEOUT=8 "$ctl" ssh "cd $tmp && cmp -s seal /run/elden-dpu-trace/seal && cat /run/elden-dpu-trace/trace" | gzip -1 > "$W/trace.gz"
        gzip -t "$W/trace.gz"
        gzip -dc "$W/trace.gz" | awk -v arm="# arm=boot boot=$BOOT_ID uts=$UTS" '
            /^# arm=/ {arms++; if ($0==arm) ok++}
            /^# lost=/ {loss++; if ($0=="# lost=0") clean++}
            /^# cleanup=/ {ends++; if (/^# cleanup=0 final=/) done++}
            /dpu_enc_trigger_flush:/ {n++}
            END {if (arms!=1 || ok!=1 || loss!=1 || clean!=1 || ends!=1 || done!=1 || !n) exit 76; print "flush="n}
        ' > "$E/trace-read.txt" ;;
esac
