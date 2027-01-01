#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# A4.C: one healthy UFS2 control, never a fault round. Preparation and the
# isolated harness are executable; hardware admission remains closed.
set -euo pipefail
umask 077
export PYTHONDONTWRITEBYTECODE=1 LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
cd "$root"
[[ ! -v H2_BLOCK_PART ]] || { echo 'STOP: H2_BLOCK_PART override forbidden' >&2; exit 2; }
[[ $# = 3 && ( $2 = C0 || $2 = C1 ) ]] || {
    echo 'usage: hs-mux-h2-ufs-healthy.sh --prepare C0|C1 PRIVATE_PARENT' >&2; exit 2;
}
ROUND=$2
OUT=$(realpath -e "$3")/$ROUND
BUNDLE=$root/device/out/h2-ufs-late-v2/bundle
IMAGE=$root/device/out/h2-ufs-late-v2-k/arch/arm64/boot/Image
UTS=7.4.0-rc7-h2-c1-ufs2+
PROD=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb
BOOT=$BUNDLE/boot-h2-ufs2.img
MODULE=$BUNDLE/h2_blk_late.ko
VARIANT_KO=$BUNDLE/modules-h2-ufs2.tar.gz
probe=$here/hs-mux-h2-ufs-healthy-device.sh
trace=$here/hs-mux-h2-ufs-healthy-trace.sh
forensic=$root/forensic/scripts
check() { python3 "$here/hs-mux-h2-ufs-healthy-check.py" "$1" "$OUT" "${@:2}"; }
event() { printf '%s\n' "$1" >>"$OUT/window.txt"; }
clock() { python3 -c 'import time; print(time.monotonic_ns())'; }
digest() { sha256sum <"$1" | cut -d' ' -f1; }
prepare() {
    local cc=${MUSL_CC:-$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc}
    mkdir -m 700 "$OUT"
    check pins >"$OUT/pins.txt"
    check storage >"$OUT/storage.sh"
    check inspection-script >"$OUT/inspect.sh"
    sh -n "$OUT/inspect.sh"
    python3 device/scripts/boot-img-cmdline.py "$BOOT" --append plymouth.ignore-serial-consoles \
        -o "$OUT/candidate.img" >"$OUT/cmdline.txt"
    python3 "$here/h2_ufs_bundle.py" "$OUT/candidate.img" --variant v2 --bundle "$BUNDLE" \
        --image "$IMAGE" | tee "$OUT/bundle-audit.txt"
    if [[ $ROUND = C1 ]]; then BOOT=$OUT/candidate.img; else rm "$OUT/candidate.img"; fi
    printf '%s %s %s %s\n' "$UTS" "$(digest "$BOOT")" "$(digest "$IMAGE")" \
        "$(digest "$BUNDLE/SHA256SUMS")" >"$OUT/input.txt"
    cmp "$OUT/input.txt" <(head -1 "$OUT/pins.txt")
    "$cc" -static -O2 -Wall -Wextra -Werror -o "$OUT/sampler" "$forensic/shutdown-sample.c"
    "$cc" -static -O2 -Wall -Wextra -Werror -o "$OUT/drain" "$here/hs-mux-h2-shutdown-trace.c"
    check observers
    device/scripts/qemu-full-chain-smoke.sh "$IMAGE" "$BUNDLE/readback/ramdisk" | tee "$OUT/qemu.txt"
    check qemu
    echo 'PREPARED OFFLINE ONLY; no hardware admission or control result'
}

# Until the same-device rollback drill and an independent rescue window are
# evidenced, no flag, environment setting or historical receipt enables I/O.
admit_device() {
    echo 'VETO: no same-device recovery drill / independent rescue window' >&2
    return 2
}
uuid_re='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
valid_uuid() { [[ $1 =~ $uuid_re && $1 != 00000000-0000-0000-0000-000000000000 ]]; }
export TAB=${TAB:-root@192.168.7.1}
opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ControlPath=none -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o "HostKeyAlias=${TAB#*@}")
run() { timeout -k 2 42 ssh -n "${opts[@]}" "$@"; }
usb() { run "$TAB" "$@"; }
oob() { run "$peer" "$@"; }
put() { timeout -k 2 20 scp -q "${opts[@]}" "$1" "$2:$3"; }
idcmd='head -1 /proc/sys/kernel/random/boot_id'
iface() { ip -4 route get "$1" | awk '{for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}'; }
ncm_link() {
    net=$(iface "${TAB#*@}") || return 1
    [[ -n $net && $(basename "$(readlink -e "/sys/class/net/$net/device/driver")") = cdc_ncm ]] || return 1
    port=$(readlink -e "/sys/class/net/$net/device/..") || return 1
    [[ $(head -1 "$port/speed") = 480 && $(head -1 "/sys/class/net/$net/carrier") = 1 ]] || return 1
    [[ ! -f $OUT/port.txt || ${port##*/} = "$(head -1 "$OUT/port.txt")" ]]
}
link() {
    local ip4 route nic
    ncm_link
    ip4=$(usb 'ip -4 -o addr show dev wlan0 scope global' | awk 'NR==1 {split($4,a,"/");print a[1]}')
    [[ $ip4 =~ ^[0-9]+(\.[0-9]+){3}$ ]]
    nic=$(iface "$ip4"); [[ -n $nic && $nic != "$net" ]]
    peer=${TAB%@*}@$ip4
    # shellcheck disable=SC2016
    route=$(oob 'ip -4 route get "${SSH_CONNECTION%% *}"' | awk 'NR==1 {for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}')
    [[ $route = wlan0 && $(oob "$idcmd") = "$1" && $(usb "$idcmd") = "$1" ]]
    if [[ ! -f $OUT/port.txt ]]; then
        printf '%s\n' "${port##*/}" >"$OUT/port.txt"
        initial_nic=$nic
    fi
    [[ $nic = "$initial_nic" ]]
    event "OOB host=$nic target=$route boot=$1 NCM=cdc_ncm port=${port##*/}"
}
auth_failure() {
    grep -qiE 'permission denied|host key verification failed|host identification has changed' "$1"
}
wait_new() {
    local previous=$1 start=$2 tick left id limit
    while :; do
        tick=$(clock)
        left=$((start + 190000000000 - tick))
        ((left > 0)) || break
        limit=$((left / 1000000))
        ((limit > 0)) || break
        if ((limit > 6000)); then limit=6000; fi
        printf -v limit '%d.%03ds' "$((limit/1000))" "$((limit%1000))"
        if id=$(timeout -k 1 "$limit" ssh -n "${opts[@]}" "$TAB" "$idcmd" 2>"$OUT/wait.err"); then
            valid_uuid "$id" || return 1
            if [[ $id != "$previous" ]]; then
                # A reachable IP alone is not proof of an NCM return. Include
                # the host route, USB port, driver and carrier in the deadline.
                [[ -s $OUT/port.txt ]] && ncm_link || return 1
                tick=$(clock)
                ((start < tick && tick - start <= 190000000000)) || break
                now=$id
                returned=$tick
                event "NCM SSH boot=$now after $(((tick-start)/1000000000)) s"
                return 0
            fi
        elif auth_failure "$OUT/wait.err"; then
            return 2
        fi
        tick=$(clock)
        (( tick + 1000000000 >= start + 190000000000 )) || sleep 1
    done
    echo 'No new NCM boot ID within 190 s'; return 1
}
wait_wlan() {
    local n addresses
    for ((n=0;n<90;n++)); do
        addresses=$(usb 'ip -4 -o addr show dev wlan0 scope global | wc -l')
        if [[ $addresses = 1 ]]; then return 0; fi
        sleep 2
    done
    echo 'wlan0 has no IPv4 address'; return 1
}

state() { device/scripts/device-ctl who | awk '/adb 侧/{stop=1} !stop'; }
newdir() {
    remote=$(run "$1" 'mktemp -d /tmp/h2b.XXXXXXXX')
    [[ $remote =~ ^/tmp/h2b\.[a-zA-Z0-9]{8}$ ]]
}
gate() {
    local label=$1 id=$2
    newdir "$TAB"
    put "$probe" "$TAB" "$remote/probe.sh"
    put "$here/hs-mux-snapshot.sh" "$TAB" "$remote/snapshot.sh"
    usb sh "$remote/probe.sh" "$label" "$id" "$SER" "$CHALLENGE" "$manifest" | tee "$OUT/$label.txt"
    if [[ $label = pre || $label = ram ]]; then
        put "$here/hs-mux-h2-c1-userspace.sh" "$TAB" "$remote/userspace.sh"
        usb sh "$remote/userspace.sh" "$id" >"$OUT/$label-userspace.txt"
        usb "rm '$remote/userspace.sh'"
    fi
    usb "set -eu; rm '$remote/probe.sh' '$remote/snapshot.sh'; rmdir '$remote'"
    check gate "$label" "$id" "$CHALLENGE"
}
unstage() {
    : "${stage:?missing storage stage}"
    usb "set -eu; rm '$stage/guard.sh' '$stage/primary' '$stage/backup'; rmdir '$stage'"
}
watch_port() {
    local last='' cur check=0
    while [[ ! -f $dir/.stop ]]; do
        if [[ ! -d $port ]]; then cur=absent
        else cur="devnum=$(head -1 "$port/devnum" 2>/dev/null || :) speed=$(head -1 "$port/speed" 2>/dev/null || :) carrier=$(head -1 "/sys/class/net/$net/carrier" 2>/dev/null || :)"; fi
        if [[ $cur != "$last" ]]; then echo "$(date -Ins) $cur"; last=$cur; fi
        if [[ $cur = absent && $check = 0 ]]; then
            check=1
            (oob sh "$remote/probe.sh" witness "$ram" || echo 'OOB failed') >"$dir/wifi.txt" 2>&1 &
        fi
        sleep 0.04
    done
    wait
}
round() (
    local mode=${1%1} dir=$OUT/$1 rc=0 watcher n sessions
    mkdir "$dir"
    exec >"$dir/host.txt" 2>&1
    echo "$(date -Ins) mode=$mode boot=$ram lock=$DEVICE_LOCK_HELD port=${port##*/}"
    # NCM and the last SSH child may still be settling. Only retry these
    # read-only gates; never retry prepare, a failed test or a restore.
    for ((n=0;n<8;n++)); do
        [[ $(oob "$idcmd") = "$ram" ]] || { echo 'boot mismatch'; exit 1; }
        sessions=$(oob 'ss -Hnt state established sport = :22')
        if [[ -n $sessions && $(wc -l <<<"$sessions") = 1 && $sessions != *"${TAB#*@}:22"* &&
              $(iface "${TAB#*@}" 2>/dev/null || :) = "$net" &&
              $(readlink -f "/sys/class/net/$net/device/..") = "$port" ]]; then break; fi
        echo "waiting for exclusive link attempt=$n sessions=$(wc -l <<<"$sessions")"
        sleep 0.4
    done
    (( n < 8 )) || { echo 'link busy'; exit 1; }
    newdir "$peer"
    echo "target=$remote"
    put "$probe" "$peer" "$remote/probe.sh"
    watch_port >"$dir/port.txt" & watcher=$!
    stop() { touch "$dir/.stop"; wait "$watcher"; rm -f "$dir/.stop"; }
    trap stop EXIT
    oob "systemd-run --wait --collect -p RuntimeMaxSec=30s /usr/bin/systemd-inhibit --what=sleep:idle --mode=block --who=h2-lab --why=UDC /bin/sh $remote/probe.sh $mode $ram" || rc=$?
    timeout -k 2 20 scp -q "${opts[@]}" -r "$peer:$remote" "$dir/device"
    cmp "$probe" "$dir/device/probe.sh"
    sha256sum "$probe" | cut -d' ' -f1
    rm "$dir/device/probe.sh"
    if [[ -f $dir/device/witnessed ]]; then mv "$dir/device/witnessed" "$dir/device/witnessed.txt"; fi
    tail -6 "$dir/device/run.txt"
    [[ $rc = 0 ]] || exit 1
    [[ ! -e $dir/device/armed ]] || exit 1
    local reply
    for ((n=0;n<15;n++)); do
        if [[ $(iface "${TAB#*@}" 2>/dev/null || :) != "$net" ]]; then sleep 1; continue; fi
        if reply=$(usb "$idcmd" 2>"$dir/reconnect.err"); then
            [[ $reply = "$ram" ]]
            ncm_link
            echo "$(date -Ins) NCM SSH same boot=$ram"
            stop; trap - EXIT
            oob "set -eu; rm -r '$remote'; [ ! -e '$remote' ]"
            python3 "$here/hs-mux-h2-lab-check.py" "$dir"
            exit 0
        elif auth_failure "$dir/reconnect.err"; then
            exit 2
        fi
        sleep 1
    done
    exit 1
)

arm_observers() {
    local kind
    check observers
    for kind in sampler drain; do put "$OUT/$kind" "$peer" "$ramdir/$kind"; done
    put "$forensic/shutdown-sample.sh" "$peer" "$ramdir/sampler.sh"
    put "$trace" "$peer" "$ramdir/drain.sh"
    oob sh "$ramdir/drain.sh" start "$ram" "$UTS" "$(digest "$OUT/drain")" >"$OUT/trace-arm.txt"
    oob sh "$ramdir/sampler.sh" start "$ram" "$UTS" "$(digest "$OUT/sampler")" >"$OUT/sample-arm.txt"
    [[ $(tail -1 "$OUT/trace-arm.txt") = 'PASS trace armed' && $(tail -1 "$OUT/sample-arm.txt") = 'PASS sampler armed' ]]
    event 'PASS trace armed'
    event 'PASS sampler armed'
}
read_observers() {
    local kind script data log sum receipt
    newdir "$TAB"
    put "$forensic/boot-shutdown-history.sh" "$TAB" "$remote/history.sh"
    usb sh "$remote/history.sh" "$ram" "$prod" >"$OUT/sample-history.txt"
    for kind in sample trace; do
        if [[ $kind = sample ]]; then
            script=$forensic/shutdown-sample.sh; data=samples; log=/var/tmp/elden-shutdown-$ram/samples
        else
            script=$trace; data=trace; log=/var/tmp/elden-h2-trace-$ram
        fi
        receipt=$OUT/$kind-readback.txt
        put "$script" "$TAB" "$remote/$kind.sh"
        usb sh "$remote/$kind.sh" readback "$ram" "$prod" >"$receipt"
        timeout -k 2 20 scp -q "${opts[@]}" "$TAB:$log" "$OUT/$data.txt"
        sum=$(digest "$OUT/$data.txt")
        grep -Fxq "boot=$ram current=$prod unit=absent bytes=$(stat -c %s "$OUT/$data.txt") sha256=$sum" "$receipt"
        sync "$OUT/$data.txt" "$receipt" "$OUT"
        usb sh "$remote/$kind.sh" clean "$ram" "$prod" "$sum" >>"$receipt"
        cat "$receipt" >>"$OUT/window.txt"
    done
    usb "set -eu; rm '$remote/history.sh' '$remote/trace.sh' '$remote/sample.sh'; rmdir '$remote'; [ ! -e '$ramdir' ]"
}

# Only one request. The reader records host monotonic time on receipt, not
# when the SSH process terminates. A failed request can still have rebooted;
# collect and safely undo attributable writes, never turn that into a pass.
request_once() {
    phase=normal-reboot
    put "$OUT/arm.receipt" "$peer" "$ramdir/arm.receipt"
    printf 'request=%s boot=%s via=wlan0 challenge=%s\n' "$(date -Ins)" "$ram" "$CHALLENGE" >"$OUT/reboot-request.txt"
    cat "$OUT/reboot-request.txt" >>"$OUT/window.txt"
    sync "$OUT"/{arm.bin,arm.txt,arm.receipt,reboot-request.txt,window.txt} "$OUT"
    requested=$(clock)
    printf '%s\n' "$requested" >"$OUT/request.ns"
    local -a status
    if oob sh "$ramdir/probe.sh" reboot "$ram" "$CHALLENGE" "$arm_sha" 2>"$OUT/request.err" |
        check go "$ram" "$CHALLENGE"; then
        status=(0 0)
    else
        status=("${PIPESTATUS[@]}")
    fi
    rc=${status[0]}; go_rc=${status[1]}
    printf 'ssh=%s go=%s\n' "$rc" "$go_rc" >"$OUT/request-status.txt"
    if ((go_rc == 0)); then cat "$OUT/go.txt" >>"$OUT/window.txt"; fi
    event "normal reboot SSH rc=$rc"
    if auth_failure "$OUT/request.err"; then
        exit 2
    fi
    phase=await-production
    wait_new "$ram" "$requested"
    prod=$now
    printf '%s\n' "$returned" >"$OUT/return.ns"
    [[ $prod != "$old" && $prod != "$ram" && $(usb uname -r) = "$PROD" ]]
    state
    gate restored "$prod"
    if ((rc == 0 && go_rc == 0)); then event "AUTO $prod"; fi
}

# Frozen A4.0 owns both writes. Verify the whole post-ARM image as well as
# the strict frame. No restore on a live RAM writer or an unknown sector.
arm_witness() {
    phase=arm-gate
    check_files
    stage_guard "$UTS" "$ram"
    [[ $(digest "$MODULE") = "$module_sha" ]]
    put "$MODULE" "$TAB" "$stage/h2_blk_late.ko"
    check_files
    : "${guard_cmd:?}" "${geometry:?}" "${primary:?}" "${secondary:?}" "${original:?}" "${part:?}"
    event "WITNESS $module_sha"
    sync "$OUT"/{window.txt,challenge.txt,input.txt,pre.txt,pre-userspace.txt,post.txt,ram.txt,ram-userspace.txt,ram-cmdline.txt} \
        "$OUT" "$OUT/.."
    phase=arm
    local arm_rc=0 post_arm
    usb "$guard_cmd arm '$geometry' $primary $secondary $original $module_sha $CHALLENGE" || arm_rc=$?
    echo "arm command rc=$arm_rc"
    usb "$guard_cmd capture '$geometry'" >"$OUT/arm.bin"
    ((arm_rc == 0))
    arm_sha=$(digest "$OUT/arm.bin")
    python3 "$here/h2-ufs-late-verify.py" --frame "$OUT/arm.bin" --kind arm --boot "$ram" --challenge "$CHALLENGE" >"$OUT/arm.txt"
    post_arm=$({ cat "$OUT/arm.bin" && tail -c +513 "$OUT/part.backup.img"; } | sha256sum | cut -d' ' -f1)
    usb "sha256sum <'$part'" >"$OUT/post-arm.txt"
    grep -Fxq "$post_arm  -" "$OUT/post-arm.txt"
    printf '%s %s %s\n' "$ram" "$CHALLENGE" "$arm_sha" >"$OUT/arm.receipt"
    event "ARM $ram $CHALLENGE $arm_sha"
    # Even if the first observer fails, a separate process can check the
    # captured ARM and whole partition. This is NOT a reboot request.
    sync "$OUT"/{arm.bin,arm.txt,arm.receipt,post-arm.txt,window.txt} "$OUT"
    unstage
}
capture_and_restore() {
    phase=capture
    stage_guard "$PROD" "$prod"
    usb "$guard_cmd capture '$geometry'" >"$OUT/line.bin"
    line_sha=$(digest "$OUT/line.bin")
    line_rc=0
    python3 "$here/h2-ufs-late-verify.py" --frame "$OUT/line.bin" --kind line --boot "$ram" \
        --challenge "$CHALLENGE" --arm-frame "$OUT/arm.bin" >"$OUT/line.txt" 2>&1 || line_rc=$?
    cat "$OUT/line.txt"
    printf 'reboot_rc=%s verify_rc=%s arm=%s line=%s\n' "$rc" "$line_rc" "$arm_sha" "$line_sha" >"$OUT/result.txt"
    if ((line_rc == 0)); then event "LINE $ram $CHALLENGE $line_sha"; fi
    # Write-ahead only: any interruption from here on may hide a completed
    # write. No retry on a missing acknowledgement, not even after a restart.
    (set -C; printf '%s %s %s %s %s %s\n' "$prod" "$ram" "$CHALLENGE" "${plan_sha:?}" "$arm_sha" "$line_sha" >"$OUT/restore.intent")
    sync "$OUT"/{restore.intent,restored.txt,line.bin,line.txt,result.txt,window.txt} "$OUT"
    restore_part
    event "RESTORE $prod $original"
    unstage
}
transaction() {
    arm_witness
    phase=observers
    arm_observers
    link "$ram"
    check_files
    event "control NCM online boot=$ram reboot_via=wlan0"
    request_once
    capture_and_restore
    phase=observer-readback
    read_observers
    ((line_rc == 0)) || exit 4
    ((rc == 0 && go_rc == 0)) || exit 5
    check timing "$ram" "$CHALLENGE" "$prod" >"$OUT/timing.txt"
}

boot_control() {
    phase=deployment
    [[ $(digest "$VARIANT_KO") = "$tar_sha" && $(digest "$BUNDLE/h2.sha256") = "$manifest" ]]
    DEPLOY_ANY_UTS=1 kernel/build/scripts/deploy-modules.sh --bundle "$VARIANT_KO" --uts "$UTS" --target "$TAB" | tee "$OUT/deploy.txt"
    put "$BUNDLE/h2.sha256" "$TAB" "/lib/modules/$UTS/h2.sha256"
    put "$OUT/challenge.txt" "$TAB" "/lib/modules/$UTS/.h2-owner"
    gate post "$old"
    event "MODULES $UTS 1516/1516 $manifest"
    phase='ram-boot'
    [[ $(digest "$BOOT") = "$boot_sha" ]]
    list=$(timeout -k 2 8 "$FB" devices); [[ -z $list ]]
    if ! device/scripts/to-fastboot.sh; then
        echo 'checking for late bootloader'
        for ((n=0;n<60;n++)); do
            if [[ -r $port/serial && $(head -1 "$port/serial") = "$SER" ]] && fbdevices "$SER"; then break; fi
            sleep 2
        done
    fi
    [[ $(head -1 "$port/serial") = "$SER" && $(fborphans) = 0 ]]
    device/scripts/fb-boot.sh --check
    [[ $(digest "$BOOT") = "$boot_sha" ]]
    device/scripts/fb-boot.sh "$BOOT"
    event "BOOT $ROUND $boot_sha"
    wait_new "$old" "$(clock)"
    ram=$now
    [[ $(usb uname -r) = "$UTS" ]]
    state
    wait_wlan
    link "$ram"
    gate ram "$ram"
    usb dmesg >"$OUT/before-probe.log"
    if grep -E 'WARNING:|BUG:|Oops:|Kernel panic|timed out|SError:' "$OUT/before-probe.log" |
        grep -vE 'WARNING: drivers/(clk/clk.c:.* at clk_core_(unprepare|disable)|gpu/drm/drm_vblank.c:1329 at drm_crtc_wait_one_vblank)|msm_dpu ae01000.display-controller: .*vblank wait timed out on crtc 0$'; then
        exit 1
    fi
    usb 'head -1 /proc/cmdline' >"$OUT/ram-cmdline.txt"
    check prior "$old" "$ram" "$CHALLENGE" "${port##*/}" "$SER"
}
healthy_probes() {
    phase=healthy-rounds
    ramdir=$(usb 'mktemp -d /run/h2b.XXXXXXXX')
    [[ $ramdir =~ ^/run/h2b\.[a-zA-Z0-9]{8}$ ]]
    put "$probe" "$TAB" "$ramdir/probe.sh"
    usb "systemd-run --collect --unit=h2b-outer-$ram --on-active=22min /bin/sh '$ramdir/probe.sh' outer '$ram' && systemctl is-active h2b-outer-$ram.timer"
    local label
    for label in observe normal1 high1; do
        round "$label"
        check probe "$label" "$ram" "${port##*/}" >>"$OUT/window.txt"
    done
    # No rescue timer can race an ARM or generate a second reboot request.
    oob sh "$ramdir/probe.sh" disarm "$ram"
}
final_state() {
    phase=cleanup
    gate clean "$prod"
    wait_wlan
    link "$prod"
    local screen_dir
    screen_dir=$(mktemp -d "$OUT/screen.XXXXXXXX")
    device/scripts/fixture-screen-teardown.sh --out "$screen_dir" --name h2 >"$OUT/screen.txt"
    mv "$screen_dir/restore" "$OUT/restore"
    mv "$screen_dir/logs" "$OUT/restore/logs"
    rmdir "$screen_dir"
    state
    gate final "$prod"
    event "CLEAN boot=$prod modules=absent staging=absent timers=absent probes=absent"
    event "SCREEN boot=$prod Off/4"
}
# The in-lease check runs before an exit 0. A separate release check outside
# dev-lease is mandatory: an unfinished descendant may still pin the lease.
control() {
    phase=preflight
    state
    old=$(usb "$idcmd"); valid_uuid "$old"
    SER=$(usb 'grep -oE "androidboot.serialno=[[:alnum:]]+" /proc/cmdline | cut -d= -f2')
    [[ $SER =~ ^[[:alnum:]]{8}$ && $SER = "$DEV_LEASE_SERIAL" && $(fborphans) = 0 ]]
    export SER
    CHALLENGE=$(head -1 /proc/sys/kernel/random/uuid)
    valid_uuid "$CHALLENGE"
    echo "$CHALLENGE" >"$OUT/challenge.txt"
    event "LEASE critical bridge=held boot=$old"
    wait_wlan
    link "$old"
    gate pre "$old"
    check baseline "$old" "$CHALLENGE" "${port##*/}" "$initial_nic" "$SER"
    backup_part
    check backup "$old" "$CHALLENGE" "$SER"
    sync "$OUT/part.orig.sha256" "$OUT"
    unstage
    event "BACKUP $old $CHALLENGE ${plan_sha:?}"
    boot_control
    healthy_probes
    check observers
    transaction
    final_state
    phase=evidence
    check close "$SER"
}

case $1 in
    --prepare) prepare; exit 0 ;;
    --device) admit_device || exit 2 ;;
    *) exit 2 ;;
esac
[[ ${DEVICE_LOCK_HELD:-0} = 1 && ${DEV_LEASE_MODE:-} = critical && -n ${DEV_LEASE_SERIAL:-} ]] || exit 2
unset FB_ALLOW_ACTIVE_A
# shellcheck source=../../../device/scripts/lib-device-lock.sh
source "$here/../../../device/scripts/lib-device-lock.sh"
: "${LOCK_WAIT:=3}"
device_lock_acquire
[[ $(readlink /proc/$$/fd/9) = "$(device_lock_path)" ]] && flock -n 9 || exit 3
# shellcheck source=../../../device/scripts/lib-fastboot.sh
source "$here/../../../device/scripts/lib-fastboot.sh"
prepare
exec > >(tee "$OUT/raw.txt") 2>&1
window_writer=$!
phase=preflight
# Local notification only. Never infer a safe device write from an exit status.
finish_window() {
    local rc=$?
    if ((rc)); then
        printf 'STOP phase=%s rc=%d: retain %s; notify operator; no retry or reboot\n' \
            "$phase" "$rc" "$OUT" | tee "$OUT/STOP.txt" >&2 || :
    fi
    exec 1>&- 2>&-
    wait "$window_writer" || exit 1
    exit "$rc"
}
trap finish_window EXIT
mapfile -t pins <"$OUT/pins.txt"
read -r _ boot_sha image_sha _ <<<"${pins[0]}"
manifest=${pins[1]}; module_sha=${pins[2]}; tar_sha=${pins[3]}
[[ $(digest "$IMAGE") = "$image_sha" && $(digest "$BUNDLE/readback/ramdisk") = "${pins[4]}" ]]
# The library contains only the hash-pinned storage functions, no entrypoint.
cmp "$OUT/storage.sh" <(check storage)
# shellcheck disable=SC1090
source "$OUT/storage.sh"
control
