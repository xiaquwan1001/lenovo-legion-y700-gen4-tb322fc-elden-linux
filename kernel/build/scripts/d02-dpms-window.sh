#!/bin/bash
# D02 probe.sh prototype, only for launch-daily-d02.py's private rehearsal.
# run and restore are different processes. Never rely on a client EXIT trap.
set -euo pipefail
umask 077
[[ $RUN == offline-fixture && $PWD == /work/* && -f /in/suite && ! -e /dev/bus && ! -e /run ]]
[[ $TASK == D02 && $ROUND == 1 && $DEVICE_LOCK_HELD == 1 && $DEV_LEASE_MODE == critical ]]
[[ $DEV_LEASE_SERIAL == "$SER" && $W == "$O/D02/round-1/$PHASE" && $E == "$A/D02/round-1/$PHASE" ]]
[[ $UTS =~ ^[0-9][a-zA-Z0-9._+-]+$ && $BOOT_ID =~ ^[0-9a-f-]{36}$ ]]
case "$PHASE:${1-}" in
    baseline:run|baseline:restore) exit 0 ;; # no production display operations
    candidate:run|candidate:restore) ;;
    *) exit 64 ;;
esac
ctl=device/scripts/device-ctl
D=$O/D02
guard=d02-dpms-guard.sh
bundle=$W/dpms
short() { S_TIMEOUT=20 "$ctl" ssh "$1"; }
read_panel() {
    local -a lines
    mapfile -t lines < "$W/inventory"
    [[ ${#lines[@]} == 1 && ${lines[0]} =~ ^(card[0-9]+-DSI-[0-9]+)\ ([[:alnum:]_][[:alnum:]_.:-]*)\ On\ 0\ (renderD[0-9]+)$ ]] || return 65
    dsi=${BASH_REMATCH[1]} bl=${BASH_REMATCH[2]} gpu=${BASH_REMATCH[3]}
    [[ $bl != na ]] || return 65
}

if [[ $1 == restore ]]; then
    [[ -f $W/remote ]] || exit 0 # quick or manifest failure before staging
    read -r boot tmp < "$W/remote"
    [[ $boot == "$BOOT_ID" && $tmp =~ ^/tmp/d02-dpms\.[a-zA-Z0-9]{10}$ ]] || exit 65
    if [[ ! -e $W/guard-ready ]]; then
        # Only the first put was possible. No probe or directory lock yet.
        short "rm -f -- $tmp/$guard.dctl-new $tmp/$guard && rmdir $tmp && test ! -e $tmp"
        exit 0
    fi
    args=''
    expected=removed
    if [[ -e $W/started ]]; then
        read_panel
        args=" $dsi $bl $gpu" power='On 0'
        if [[ -e $W/dpms-started ]]; then args+=' dpms'; power='Off 4'; fi
        expected="restore=$dsi $bl $power $gpu"$'\nremoved'
    fi
    short "cd $tmp && sh ./$guard restore $UTS $BOOT_ID$args" > "$W/restore.log"
    [[ $(<"$W/restore.log") == "$expected" ]] || exit 74
    exit 0
fi

# All paths were reviewed before the lease. Catch payload drift during boot/quick.
check_inputs() {
    [[ $(sha256sum "$D/inputs.sha256") == "$D02_INPUTS_SHA256  $D/inputs.sha256" ]] &&
        sha256sum -c "$D/inputs.sha256" >> "$W/input-check"
}
check_inputs || exit 65
mkdir "$bundle" "$W/render" || exit 65
tmp=$(short 'mktemp -d /tmp/d02-dpms.XXXXXXXXXX')
[[ $tmp =~ ^/tmp/d02-dpms\.[a-zA-Z0-9]{10}$ ]] || exit 65
printf '%s %s\n' "$BOOT_ID" "$tmp" > "$W/remote"
put() { "$ctl" put "$D/$1" "$tmp/$1" --mode 600; }
put "$guard"
: > "$W/guard-ready"
short "cd $tmp && sh ./$guard inventory $UTS $BOOT_ID" > "$W/inventory"
read_panel
put g1-22-dpms-test.sh
put d02-dpms-capture.sh
put d02-render-capture.sh
remaining() {
    python3 -IB -c 'import os,time,sys; sys.exit(0 if float(os.environ["D02_RUN_END"]) - time.monotonic() > int(sys.argv[1]) else 124)' "$1"
}
# One bounded render SSH + one get + local work, then the full DPMS budget.
remaining 1300
: > "$W/started"
rc=0
S_TIMEOUT=360 "$ctl" ssh "cd $tmp && sh ./$guard render $UTS $BOOT_ID $dsi $bl $gpu" > "$W/render.receipt" || rc=$?
printf '%s\n' "$rc" > "$W/render/capture.rc"
fetch_render() {
    local -a lines
    local prefix="D02R1 $tmp $UTS $BOOT_ID $dsi $bl $gpu $rc "
    mapfile -t lines < "$W/render.receipt" || return 74
    [[ ${#lines[@]} == 1 && ${lines[0]} == "$prefix"* &&
       ${lines[0]#"$prefix"} =~ ^([1-9][0-9]{0,7})\ [a-f0-9]{64}$ ]] || return 74
    (( BASH_REMATCH[1] <= 33558528 )) || return 74
    (ulimit -f 32772 && "$ctl" get "$tmp/render.pack" "$W/render.pack.download") || return "$?"
    check_inputs || return 65
    python3 -IB "$D/d02-render.py" "$W/render" --packet-from "$tmp" --uts "$UTS" --boot-id "$BOOT_ID" \
        --connector "$dsi" --backlight "$bl" --render "$gpu" --out "$E/renderer.txt" > "$W/render.verdict" 2>&1
}
post=0
fetch_render || post=$?
printf '%s\n' "$post" > "$W/render.consume.rc"
if (( rc || post )); then exit "$((rc ? rc : post))"; fi

# 360+5 for ssh, 4*(60+5+15+5) for the normal gets, 95 for local
# verification and overhead. H09 separately caps the group and recovery.
remaining 800
: > "$W/dpms-started"
rc=0
S_TIMEOUT=360 "$ctl" ssh "cd $tmp && sh ./$guard capture $UTS $BOOT_ID $dsi $bl $gpu" > "$W/receipt" || rc=$?
printf '%s\n' "$rc" > "$W/capture.rc"

# No receipt means no safe fetch (including timeout/disconnect). Never retry.
fetch() {
    local header line file hash
    local -A seen=()
    read -r header && [[ $header == "capture=$rc" ]] || return 74
    while IFS= read -r line; do
        [[ $line =~ ^([a-f0-9]{64})\ \ dpms/(probe\.(log|rc)|(before|after)\.(log|raw|part))$ ]] || return 74
        hash=${BASH_REMATCH[1]} file=${BASH_REMATCH[2]}
        [[ ! ${seen[$file]+present} ]] || return 74
        seen[$file]=1
        "$ctl" get "$tmp/dpms/$file" "$bundle/$file.download" </dev/null || return "$?"
        [[ $(sha256sum "$bundle/$file.download") == "$hash  $bundle/$file.download" ]] || return 74
        mv "$bundle/$file.download" "$bundle/$file" || return 74
    done
    [[ ${#seen[@]} == 4 || $rc != 0 ]] || return 74
    check_inputs || return 65
    python3 -IB "$D/d02-dpms.py" "$bundle" --uts "$UTS" --boot-id "$BOOT_ID" \
        --connector "$dsi" --backlight "$bl" --render-after "$W/render/after.log" --out "$E/dpms.tsv" > "$W/verdict" 2>&1
}
post=0
fetch < "$W/receipt" || post=$?
printf '%s\n' "$post" > "$W/consume.rc"
exit "$((rc ? rc : post))"
