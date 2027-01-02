#!/bin/bash
# D02 probe.sh prototype, only for launch-daily-d02.py's private rehearsal.
# run and restore are different processes. Never rely on a client EXIT trap.
set -euo pipefail
umask 077
[[ $RUN == offline-fixture && $PWD == /work/* && -f /in/suite && ! -e /dev/bus && ! -e /run ]]
[[ $TASK == D02 && $ROUND == 1 && $DEVICE_LOCK_HELD == 1 ]]
[[ $DEV_LEASE_MODE == critical || ( $DEV_LEASE_MODE == recover && $PHASE == candidate && $1 == restore ) ]]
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
    local pattern='^(card[0-9]+-DSI-[0-9]+) (aw99706-backlight) On 0 (renderD[0-9]+) ([1-9][0-9]{0,3}) ([0-9]+:[0-9]+)$'
    [[ ${#lines[@]} == 1 && ${lines[0]} =~ $pattern ]] || return 65
    dsi=${BASH_REMATCH[1]} bl=${BASH_REMATCH[2]} gpu=${BASH_REMATCH[3]}
    original=${BASH_REMATCH[4]} cookie=${BASH_REMATCH[5]}
    (( original <= 4095 )) || return 65
}

# Sandbox handoffs only: no simulated observation can sign a physical result.
operator() {
    local reply="$W/operator.$1.reply" expected="$W/operator.$1.expected" pin=-
    if [[ $1 == keyboard ]]; then
        pin=$(<"$W/touch.sha256")
        [[ $pin =~ ^[0-9a-f]{64}$ && $(sha256sum "$W/touch.log") == "$pin  $W/touch.log" ]] || return 65
    fi
    # Never carry a reply through a shell variable: $() discards a trailing LF
    # and cannot retain NUL. Preserve raw bytes and require an exact match.
    rm -f -- "$reply" "$expected"
    timeout -k 1 "$2" python3 -IB /in/mock.py operator "$1" "$tmp" "$BOOT_ID" "$pin" > "$reply" || return "$?"
    printf 'OFFLINE_ONLY %s %s %s %s\n' "$tmp" "$BOOT_ID" "$pin" "$3" > "$expected" || return 65
    cmp -s -- "$reply" "$expected" || return 65
    cat -- "$reply" >> "$W/operator.log"
}

if [[ $1 == restore ]]; then
    # Only a normal pre-upload failure can have no remote. On handoff,
    # never turn a missing path or guard into an empty successful restore.
    if [[ $DEV_LEASE_MODE == recover ]]; then
        [[ -f $W/remote && -f $W/guard-ready && -f $W/started ]] || exit 65
        if [[ -f $W/touch-started && ! -f $W/dpms-started ]]; then
            [[ -f $W/surface.pending ]] || exit 65
        fi
    fi
    [[ -f $W/remote ]] || exit 0 # quick or manifest failure before staging
    read -r boot tmp < "$W/remote"
    [[ $boot == "$BOOT_ID" && $tmp =~ ^/tmp/d02-dpms\.[a-zA-Z0-9]{10}$ ]] || exit 65
    if [[ -e $W/surface.pending ]]; then
        operator close 5 'surface-closed idle-restored' || exit "$?"
        rm -- "$W/surface.pending"
    fi
    if [[ ! -e $W/guard-ready ]]; then
        # Only the first put was possible. No probe or directory lock yet.
        short "rm -f -- $tmp/$guard.dctl-new $tmp/$guard && rmdir $tmp && test ! -e $tmp"
        exit 0
    fi
    args=''
    expected=removed
    if [[ -e $W/started ]]; then
        read_panel
        stage=render power='On 0'
        if [[ -e $W/brightness-started ]]; then stage=brightness; fi
        if [[ -e $W/touch-started ]]; then stage='touch'; fi
        if [[ -e $W/dpms-started ]]; then stage=dpms; power='Off 4'; fi
        args=" $dsi $bl $gpu $original $cookie $stage"
        expected="restore=$dsi $bl $power $gpu $original $original"$'\nremoved'
    fi
    short "cd $tmp && sh ./$guard restore $UTS $BOOT_ID$args" > "$W/restore.log" 2> "$W/restore.err"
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
put() { timeout -k 1 24 "$ctl" put "$D/$1" "$tmp/$1" --mode 600; }
put "$guard"
: > "$W/guard-ready"
short "cd $tmp && sh ./$guard inventory $UTS $BOOT_ID" > "$W/inventory"
read_panel
put g1-22-dpms-test.sh
put d02-dpms-capture.sh
put d02-render-capture.sh
put d02-touch-capture.sh
remaining() {
    python3 -IB -c 'import os,time,sys; sys.exit(0 if float(os.environ["D02_RUN_END"]) - time.monotonic() > int(sys.argv[1]) else 124)' "$1"
}
# 250 s preparation, 450 render, 50 brightness, 200 touch, 180 operator, 700 DPMS.
remaining 1580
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
    (ulimit -f 32772 && timeout -k 1 40 "$ctl" get "$tmp/render.pack" "$W/render.pack.download") || return "$?"
    check_inputs || return 65
    python3 -IB "$D/d02-render.py" "$W/render" --packet-from "$tmp" --uts "$UTS" --boot-id "$BOOT_ID" \
        --connector "$dsi" --backlight "$bl" --render "$gpu" --out "$E/renderer.txt" > "$W/render.verdict" 2>&1
}
post=0
fetch_render || post=$?
printf '%s\n' "$post" > "$W/render.consume.rc"
if (( rc || post )); then exit "$((rc ? rc : post))"; fi

remaining 1130
: > "$W/brightness-started"
rc=0
nodes="$UTS $BOOT_ID $dsi $bl $gpu $original $cookie"
short "cd $tmp && sh ./$guard brightness $nodes" > "$W/brightness.log" || rc=$?
printf '%s\n' "$rc" > "$W/brightness.rc" || exit "$((rc ? rc : 74))"
(( ! rc )) || exit "$rc"
check_inputs || exit 65
verify=(python3 -IB "$D/d02-dpms.py" "$bundle" --uts "$UTS" --boot-id "$BOOT_ID"
        --connector "$dsi" --backlight "$bl" --render-after "$W/render/after.log"
        --brightness "$tmp" "$gpu" "$original" "$cookie")
"${verify[@]}" --brightness-only --out "$E/brightness.tsv" > "$W/brightness.verdict" 2>&1

remaining 1080
: > "$W/surface.pending"
operator surface 9 'blank-unlocked portrait idle-inhibited'
remaining 1070
: > "$W/touch-started"
rc=0
(ulimit -f 8193 && S_TIMEOUT=160 "$ctl" ssh "cd $tmp && sh ./$guard touch $nodes") > "$W/touch.log" || rc=$?
printf '%s\n' "$rc" > "$W/touch.rc" || exit "$((rc ? rc : 74))"
(( ! rc )) || exit "$rc"
check_inputs || exit 65
verify+=(--touch)
"${verify[@]}" --touch-only --out "$E/touch.tsv" > "$W/touch.verdict" 2>&1

remaining 870
operator keyboard 150 'gestures-ended osk-shown echo cleared hidden surface-closed idle-restored'
rm -- "$W/surface.pending"
# No DPMS with the input surface open. A timeout cannot be a cleanup receipt.
remaining 700
: > "$W/dpms-started"
rc=0
S_TIMEOUT=360 "$ctl" ssh "cd $tmp && sh ./$guard capture $nodes" > "$W/receipt" || rc=$?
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
        timeout -k 1 40 "$ctl" get "$tmp/dpms/$file" "$bundle/$file.download" </dev/null || return "$?"
        [[ $(sha256sum "$bundle/$file.download") == "$hash  $bundle/$file.download" ]] || return 74
        mv "$bundle/$file.download" "$bundle/$file" || return 74
    done
    [[ ${#seen[@]} == 4 || $rc != 0 ]] || return 74
    check_inputs || return 65
    "${verify[@]}" --out "$E/dpms.tsv" > "$W/verdict" 2>&1
}
post=0
fetch < "$W/receipt" || post=$?
printf '%s\n' "$post" > "$W/consume.rc"
exit "$((rc ? rc : post))"
