#!/usr/bin/env bash
# One locked, supervised TB322FC window. Invoke via device/scripts/device-lock.sh.
# Run with a dedicated terminal or a pipe held open for the whole session.
# 'prepare' stages a private bus; 'preview' stops the cell, then shows a GTK dialog.
# tap deny there. 'test X Y' requires a matching real broker request + UI before tap.
# 'cli-test' instead sets the same yes as the live user in an empty temporary
# store, without sending any clicks. No change to the user's desktop policy.
set -euo pipefail
cd "$(dirname "$0")/../../.."
: "${EV:?set EV to the evidence directory}" "${WORK:?set WORK to a private scratch directory}"
[[ ${DEVICE_LOCK_HELD:-0} == 1 && -f $EV/qemu-serial-assert.txt ]]
grep -qx 'j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1' "$EV/qemu-serial-assert.txt"
ctl=device/scripts/device-ctl
source_file=phosh/shell/scripts/portal-camera-device.sh
conf=phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf
mkdir -p "$WORK" "$EV"
umask 077
printf '%s\n' '{"webcams":true}' > "$WORK/camera-v1.json"
export S_TIMEOUT=240
who() { "$ctl" who | awk '/^adb / {hide=1} !hide'; }
who | tee "$EV/who-before.txt"
grep -q '在线（Linux）.*host=elden' "$EV/who-before.txt"
# The shared teardown adapter uses fixed paths: never replace pre-existing files.
# shellcheck disable=SC2016  # $f expands on the DUT.
"$ctl" ssh 'for f in /tmp/fixture-screen-teardown.sh /tmp/fixture-readback-restore.sh; do test ! -e "$f" && test ! -L "$f" || exit 1; done'
remote=$("$ctl" ssh 'mktemp -d /tmp/portal-camera.XXXXXXXX')
[[ $remote =~ ^/tmp/portal-camera\.[[:alnum:]]{8}$ ]]
echo "remote=$remote"
r() { "$ctl" ssh sh "$remote/fixture.sh" "$@"; }
changed=0; stopped=0; cycling=0; seq=0; preview_pid=; mon=
restore() {
    if (( changed )); then
        if (( cycling && ! stopped )); then r stop || return 1; stopped=1; fi
        r restore || return 1
        changed=0
    fi
    if (( stopped )); then r start || return 1; stopped=0; cycling=0; fi
    r read
}
finish() {
    local rc=$?
    trap - EXIT INT TERM HUP
    set +e
    if (( stopped || changed )); then restore > "$EV/emergency-restore.log" 2>&1 || rc=1; fi
    device/scripts/fixture-screen-teardown.sh --out "$EV" || rc=1
    if [[ -n $mon ]]; then wait "$mon" || rc=1; fi
    if (( stopped || changed )); then
        echo "RESTORE REQUIRED: retained $remote"; rc=1
    else
        "$ctl" ssh "rm -f /tmp/fixture-screen-teardown.sh /tmp/fixture-readback-restore.sh; rm -r -- '$remote'; test ! -e '$remote' && test ! -e /tmp/fixture-screen-teardown.sh && test ! -e /tmp/fixture-readback-restore.sh && echo remote_clean=yes" || rc=1
    fi
    who | tee "$EV/who-after.txt"
    echo "finish_rc=$rc"; exit "$rc"
}
trap finish EXIT
trap 'exit 1' INT TERM HUP
upload() { "$ctl" put "$source_file" "$remote/fixture.sh" --mode 600; }
upload
"$ctl" put "$conf" "$remote/phosh-portals.conf" --mode 600
"$ctl" put "$WORK/camera-v1.json" "$remote/camera-v1.json" --mode 600
if [[ -n ${BROKER:-} ]]; then
    "$ctl" put "$BROKER" "$remote/droidloom-devices" --mode 700
fi
frame() {
    r frame > "$WORK/frame.ppm" || return 1
    python3 - "$WORK/frame.ppm" "$WORK/$1.png" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]); im.save(sys.argv[2]); print('frame',sys.argv[2],im.size)
im.resize((im.width//2,im.height//2)).save(sys.argv[2]+'.small.png')
PY
}
start_test() {
    local x=$1 y=$2 traffic=$EV/$seq-traffic.log req begin now tapped=0
    (( changed && stopped )) || return 1
    [[ -n $preview_pid && -f $WORK/preview.png && $x =~ ^[0-9]+$ && $y =~ ^[0-9]+$ ]] || return 1
    if [[ -n $preview_pid ]]; then
        ! kill -0 "$preview_pid" 2>/dev/null || { echo 'Dismiss preview first'; return 1; }
        grep -q 'uint32 1' "$EV/$preview_log" || { echo 'Preview denial was not observed'; return 1; }
    fi
    r wake || return 1
    r enable || return 1
    r monitor 38 > "$traffic" 2>&1 & mon=$!
    sleep 0.6; kill -0 "$mon" || return 1
    grep -q 'NameAcquired' "$traffic" || return 1
    # A failed start may still have started the broker; always stop it before rollback.
    stopped=0
    r start > "$EV/$seq-start.log" 2>&1 & local starter=$!
    begin=$SECONDS
    while (( SECONDS-begin < 25 )); do
        if grep -q 'camera-web-symbolic' "$traffic"; then
            req=$(grep -oE '/org/freedesktop/portal/desktop/request/1_[0-9]+/droidloom[0-9]+' "$traffic" | tail -1) || break
            now=$(date +%s.%N); echo "request=$req at=$now"
            sleep 0.45
            frame live || break
            python3 - "$WORK" "$x" "$y" <<'PY' || break
from PIL import Image,ImageChops,ImageStat
import os,sys
p,q=[Image.open(os.path.join(sys.argv[1],name+'.png')).convert('RGB') for name in ['preview','live']]
x,y=2*int(sys.argv[2]),2*int(sys.argv[3]); w,h=p.size
if p.size!=q.size or not (60<=x<w-60 and 20<=y<h-20): sys.exit('geometry mismatch')
for box in [(x-60,y-20,x+60,y+20),(w//4,h//4,3*w//4,3*h//4)]:
 a,b=p.crop(box),q.crop(box); diff=max(ImageStat.Stat(ImageChops.difference(a,b)).mean); print('mean abs diff',box,diff)
 if diff>6 or max(ImageStat.Stat(a).stddev)<5: sys.exit('refusing unverified tap')
PY
            r verify-prompt "$req" || break
            echo "tap=$x,$y at=$(date +%s.%N)"; "$ctl" tap "$x" "$y" || break
            tapped=1; break
        fi
        sleep .05
    done
    wait "$starter" || return 1
    grep 'double_green' "$EV/$seq-start.log" || return 1
    sleep 6; r read || return 1
    (( tapped ))
}
while :; do
    echo "ready=$seq"
    if ! read -r -t 260 op a b; then exit 2; fi
    seq=$((seq+1)); echo "step=$seq op=$op utc=$(date -u +%FT%TZ)"
    case "$op" in
        inspect|wake|read|diagnostics) r "$op" || echo "rc=$?" ;;
        upload) upload ;;
        frame) frame "frame-$seq" ;;
        tap) [[ $a =~ ^[0-9]+$ && $b =~ ^[0-9]+$ ]]; "$ctl" tap "$a" "$b"; sleep 0.5; frame "frame-$seq" ;;
        prepare)
            r baseline; "$ctl" get "$remote/baseline" "$EV/baseline.txt"
            changed=1; r stage ;;
        preview)
            (( changed )); preview_log=$seq-preview.log
            if (( ! cycling )); then cycling=1; r stop; stopped=1; fi
            (( stopped )); r wake
            r preview > "$EV/$preview_log" 2>&1 & preview_pid=$!
            sleep 1; frame preview ;;
        cli-test)
            (( changed && ! cycling )); cycling=1; r stop; stopped=1
            r wake; r enable; r pregrant
            r monitor 32 > "$EV/$seq-traffic.log" 2>&1 & mon=$!
            sleep 1; grep -q 'NameAcquired' "$EV/$seq-traffic.log"
            stopped=0; r start; sleep 7; r read ;;
        test) start_test "$a" "$b" || echo "test_rc=$?" ;;
        restore) restore || echo "restore_rc=$?" ;;
        finish) exit 0 ;;
        *) echo 'unknown operation' ;;
    esac
done
