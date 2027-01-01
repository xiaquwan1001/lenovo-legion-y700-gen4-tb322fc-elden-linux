#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# UFS2 only. The healthy probe follows lab-device's trace contract, but
# has no terminal fault or forced reconnect mode. Never retry a write.
set -eu
export LC_ALL=C SYSTEMD_COLORS=0
umask 077
cd "$(dirname "$0")"
mode=$1 boot=$2
target=7.4.0-rc7-h2-c1-ufs2+
prod=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb
case $mode in
    pre|post|restored|clean|final) uts=$prod ;;
    ram|observe|normal|high|witness|rollback|outer|disarm|reboot) uts=$target ;;
    *) exit 2 ;;
esac
name=a600000.usb
u=/sys/class/udc/$name
bind=/sys/kernel/config/usb_gadget/g1/UDC
p=/sys/bus/platform/devices/$name/power
dbg=/sys/kernel/debug/usb/$name
h=$dbg/h2_hold
t=/sys/class/typec
tr=/sys/kernel/tracing
group=h2b_${PWD##*.}
i=$tr/instances/$group
unit=h2b-rollback-${group}
read1() { head -1 "$1"; }
identity() {
    [ "$(uname -r)" = "$uts" ] &&
        [ "$(read1 /proc/sys/kernel/random/boot_id)" = "$boot" ] &&
        [ "$(qbootctl -a | head -1)" = 'Active slot: _b' ] &&
        [ "$(tr '\000' ' ' </proc/device-tree/compatible)" = 'lenovo,elden qcom,sm8750 ' ]
}
identity || exit 2
single() {
    [ -d "$t/port0-partner" ] && [ ! -e "$t/port1-partner" ] &&
        grep -Fq '[device]' "$t/port0/data_role" && grep -Fq '[sink]' "$t/port0/power_role" &&
        [ "$(read1 "$p/runtime_status")" = active ] && [ "$(read1 "$p/control")" = on ]
}
configured() {
    single && [ "$(read1 "$bind")" = "$name" ] && [ "$(read1 "$u/state")" = configured ] &&
        [ "$(read1 "$u/function")" = g1 ] && [ "$(read1 "$u/current_speed")" = high-speed ]
}
[ "$(grep -oE 'androidboot.slot_suffix=[^ ]+' /proc/cmdline)" = androidboot.slot_suffix=_b ]
claim=/run/h2b-reboot-$boot
outer=h2b-outer-$boot
wlan() {
    route=$(ip -4 route get "${SSH_CONNECTION%% *}" | awk '{for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}')
    [ "$route" = wlan0 ]
}
no_units() {
    active=$(systemctl list-units --all --no-legend --no-pager "$@")
    [ -z "$active" ]
}
no_probes() {
    instances=$(ls -A "$tr/instances") || return 1
    probes=$(head -1 "$tr/kprobe_events") || return 1
    [ -z "$instances$probes" ]
}
# The pinned checksum list covers kernel/*.ko and three indices, not
# depmod's generated files. Reject foreign entries before cleanup, and
# remove only the inventoried names (not a recursive rm of the tree).
module_tree() (
    work=$PWD
    cd "$tree"
    [ -f h2.sha256 ] && [ ! -L h2.sha256 ] || exit 7
    [ "$(sha256sum h2.sha256 | cut -d' ' -f1)" = "$manifest" ]
    [ "$(wc -l <h2.sha256)" -eq 1516 ]
    [ -s modules.dep ] && [ -s modules.dep.bin ] || exit 7
    root=$(readlink -e .)
    awk -v root="$root" '$5 == root || index($5, root "/") == 1 {exit 1}' /proc/self/mountinfo
    awk 'NF != 2 {exit 1}
        $2 ~ /^kernel\/[[:alnum:]_+.\/-]+\.ko$/ {n++; print $2; next}
        $2 ~ /^modules\.(order|builtin|builtin\.modinfo)$/ {print $2; next}
        {exit 1} END {if (n != 1513) exit 1}' h2.sha256 >"$work/files"
    printf '%s\n' .h2-owner h2.sha256 modules.alias modules.alias.bin modules.builtin.alias.bin \
        modules.builtin.bin modules.dep modules.dep.bin modules.devname modules.softdep \
        modules.symbols modules.symbols.bin modules.weakdep >>"$work/files"
    awk '/\/\.\.?\// {exit 1}
         {print "f " $0; while (sub(/\/[^/]+$/, "")) dirs[$0]=1}
         END {for (dir in dirs) print "d " dir}' "$work/files" >"$work/expected"
    find . -xdev -mindepth 1 -printf '%y %P\n' >"$work/actual"
    sort -o "$work/expected" "$work/expected"
    sort -o "$work/actual" "$work/actual"
    cmp "$work/expected" "$work/actual"
    sha256sum -c --quiet h2.sha256
    if [ "$mode" = clean ]; then
        xargs -r -d '\n' rm -- <"$work/files"
        sort -r "$work/expected" | awk '$1=="d" {print $2}' | xargs -r -d '\n' rmdir --
    fi
    rm "$work/files" "$work/actual" "$work/expected"
)
# The two rescue timers are restricted to probes BEFORE the block witness.
# They share the exact same atomic claim as the sole normal WLAN request.
case $mode in
    outer|rollback)
        if [ "$mode" = rollback ]; then [ -f armed ] || exit 0; fi
        [ ! -e /sys/module/h2_blk_late ]
        mkdir "$claim" || exit 8
        sync; systemctl reboot; exit ;;
    disarm)
        configured || exit 4
        no_probes
        [ "$(read1 "$h")" = 'state=idle owner=0 gen=2 error=0 role_lost=0' ]
        systemctl is-active --quiet "$outer.timer"
        systemctl stop "$outer.timer"
        no_units 'h2b-outer-*' 'h2b-rollback-*'
        [ ! -e "$claim" ]
        exit ;;
    reboot)
        challenge=$3 arm_sha=$4
        [ "${#challenge}" = 36 ] && [ "${#arm_sha}" = 64 ] || exit 2
        wlan
        configured || exit 4
        [ "$(read1 "$h")" = 'state=idle owner=0 gen=2 error=0 role_lost=0' ]
        [ -d /sys/module/h2_blk_late ]
        grep -Eq 'debug_locks: +1$' /proc/lockdep_stats
        grep -Eq 'gpio29 +: out low' /sys/kernel/debug/gpio
        no_units 'h2b-outer-*' 'h2b-rollback-*'
        systemctl is-active --quiet elden-h2-drain.service
        systemctl is-active --quiet elden-shutdown-sample.service
        [ "$(read1 "$tr/instances/h2_shutdown/tracing_on")" = 1 ]
        [ "$(read1 "/var/tmp/elden-h2-trace-$boot")" = "boot=$boot clock=mono format=1" ]
        [ "$(read1 "/var/tmp/elden-shutdown-$boot/samples")" = "boot=$boot clock=MONOTONIC_us format=1" ]
        # The host verified this exact frame against the UUID and challenge.
        [ "$(read1 arm.receipt)" = "$boot $challenge $arm_sha" ]
        dd if=/dev/disk/by-partlabel/pstoredump bs=512 count=1 status=none >arm.read
        [ "$(sha256sum arm.read | cut -d' ' -f1)" = "$arm_sha" ]
        mkdir "$claim" || exit 8
        marker=$tr/instances/h2_shutdown/trace_marker
        [ -w "$marker" ]
        echo H2-reboot >"$marker"
        printf 'GO %s %s wlan0\n' "$boot" "$challenge"
        sync; systemctl reboot; exit ;;
    witness)
        [ -f armed ] && [ ! -e witnessed ] || exit 3
        wlan
        date -Ins; echo "$boot"
        status=$(read1 "$h"); echo "$status"
        state=$(read1 "$u/state"); echo "$state"
        case $status in 'state=held owner='*' error=0 role_lost=0') ;; *) exit 4 ;; esac
        [ "$state" = 'not attached' ]
        printf '%s\n' "$status" >witness.tmp
        mv witness.tmp witnessed
        exit ;;
    observe|normal|high) ;;
    *)
        # Per-boot gate. Only a tree proven absent at pre and owned by this
        # challenge at post may be removed, and only on the new production boot.
        serial=$3 token=$4 manifest=$5
        [ "${#serial}" = 8 ] && [ "${#token}" = 36 ] && [ "${#manifest}" = 64 ] || exit 2
        [ "$(grep -oE 'androidboot.serialno=[[:alnum:]]+' /proc/cmdline | cut -d= -f2)" = "$serial" ]
        sh snapshot.sh
        configured || exit 4
        grep -Eq 'gpio29 +: out low' /sys/kernel/debug/gpio
        [ "$(read1 /sys/class/power_supply/qcom-battmgr-bat/capacity)" -ge 40 ]
        pstore=$(ls -A /sys/fs/pstore)
        [ -z "$pstore" ]
        [ ! -e /sys/module/h2_blk_late ]
        no_probes
        no_units 'h2*-rollback-*' 'h2b-outer*' 'h2-rescue-*' 'elden-shutdown-sample.service' 'elden-h2-drain.service'
        tree=/lib/modules/$target
        if [ "$mode" != ram ]; then
            [ ! -e "$h" ]
            [ -s "/lib/modules/$prod/modules.dep" ]
        fi
        for f in /var/tmp/modules-deploy.tar.gz /lib/modules/.new-"$target" /lib/modules/.old-"$target".tmp; do
            [ ! -e "$f" ] && [ ! -L "$f" ] || exit 5
        done
        case $mode in
            pre|final)
                [ ! -e "$tree" ] && [ ! -L "$tree" ] || exit 6
                [ "$(read1 /sys/class/drm/card0-DSI-1/dpms)" = Off ]
                [ "$(read1 /sys/class/backlight/aw99706-backlight/bl_power)" = 4 ]
                echo 'screen=Off/4'
                echo "modules=absent challenge=$token"
                if [ "$mode" = pre ]; then
                    [ "$(df -Pk /lib/modules | awk 'NR==2{print $4}')" -ge 1048576 ]
                    jobs=$(systemctl list-jobs --no-legend --no-pager)
                    [ -z "$jobs" ]
                fi ;;
            post|ram|clean)
                [ -d "$tree" ] && [ ! -L "$tree" ] || exit 6
                [ -f "$tree/.h2-owner" ] && [ ! -L "$tree/.h2-owner" ] || exit 6
                [ "$(cat "$tree/.h2-owner")" = "$token" ]
                module_tree
                if [ "$mode" = clean ]; then
                    rmdir "$tree"
                    [ ! -e "$tree" ] && [ ! -L "$tree" ] || exit 6
                    echo "modules=removed challenge=$token manifest=$manifest"
                else
                    echo "modules=verified challenge=$token manifest=$manifest"
                fi ;;
        esac
        if [ "$mode" = ram ]; then
            head -1 "$h"
            grep -qx 'state=idle owner=0 gen=0 error=0 role_lost=0' "$h"
            for cfg in PROVE_LOCKING LOCKDEP DEBUG_ATOMIC_SLEEP USB_DWC3_H2_LAB; do
                zgrep -x "CONFIG_$cfg=y" /proc/config.gz
            done
            grep -E 'debug_locks: +1$' /proc/lockdep_stats
            systemctl mask --runtime gpu-devfreq-tune.service >/dev/null
            systemctl stop gpu-devfreq-tune.service 2>/dev/null || :
            [ "$(systemctl show gpu-devfreq-tune.service -p ActiveState --value)" = inactive ]
            df_state=$(systemctl is-enabled gpu-devfreq-tune.service 2>/dev/null || :)
            # shellcheck disable=SC2009
            df_proc=$(ps -eo comm | grep -cx gpu-devfreq-tun || :)
            echo "devfreq_state=$df_state devfreq_proc=$df_proc"
            [ "$df_state" = masked ] || [ "$df_state" = masked-runtime ]
            [ "$df_proc" = 0 ]
        fi
        echo "PASS $mode"; exit ;;
esac
exec >run.txt 2>&1
mark() { printf '%s %s\n' "$(date -Ins)" "$*"; printf '%s\n' "$*" >"$i/trace_marker"; }
fail() { echo "FAIL $*"; exit 1; }
echo "mode=$mode boot=$boot group=$group"
uname -r
grep -E 'debug_locks: +1$' /proc/lockdep_stats || fail lockdep-before
configured || fail baseline
[ -w "$h" ] && [ "$(read1 "$dbg/mode")" = device ] || fail debugfs
[ "$(read1 "$p/autosuspend_delay_ms")" = 5000 ] || fail delay
[ -z "$(ls -A /sys/fs/pstore)" ] || fail pstore
no_probes || fail tracing-busy
grep -w ttyGS0 /proc/consoles
zgrep '^CONFIG_USB_DWC3_H2_LAB=y' /proc/config.gz
grep -E 'gpio29 +: out low' /sys/kernel/debug/gpio
start=$(dmesg | awk 'sub(/^\[ */, "") {last=$1} END {print last}')
[ -n "$start" ] || fail kmsg-clock
orig=$(read1 "$h"); echo "$orig"
old=$(echo "$orig" | awk '{split($3,a,"=");print a[2]}')
case $old in ''|*[!0-9]*) fail generation ;; esac
[ "$orig" = "state=idle owner=0 gen=$old error=0 role_lost=0" ] || fail not-idle
owner=$$
gen=$((old+1))
# Use trace-local request aliases so giveback and dequeue can be joined without
# retaining pointer values or DMA addresses. No payload data is collected.
cleanup() {
    rc=$?
    trap - EXIT HUP INT TERM
    set +e
    # kprobe_profile counts hits even when the ring buffer is stopped.
    # Keep the recording interval outside the whole probe-enable interval.
    if [ -d "$i/events/$group" ]; then
        echo 0 >"$i/events/$group/enable" || rc=1
    fi
    echo 0 >"$i/tracing_on" || rc=1
    grep -H -E 'entries:|overrun:|dropped events:' "$i"/per_cpu/cpu*/stats >stats.txt || rc=1
    awk -v names="$events " 'NF && index(names," " $1 " ")' "$tr/kprobe_profile" >profile.txt
    awk '{
        sub(/addr [0-9a-f]+ offset/,"offset")
        sub(/trb [0-9a-f]+ /,"trb - "); sub(/buf [0-9a-f]+ /,"buf - ")
        if (match($0,/req [0-9a-f]+ length/)) {
            r=substr($0,RSTART,RLENGTH); if (!(r in id)) id[r]=++n
            sub(/req [0-9a-f]+ length/,"req R" id[r] " length")
        }
        print
    }' "$i/trace" >trace.txt || rc=1
    rmdir "$i" || rc=1
    for ev in $events; do printf '%s\n' "-:$group/$ev" >>"$tr/kprobe_events" || rc=1; done
    if grep -F "$group/" "$tr/kprobe_events"; then rc=1; fi
    dmesg | awk -v start="$start" 'sub(/^\[ */,"") && $1+0 > start+0 && /dwc3|a600000|UDC |usb0|ttyGS|WARNING:|BUG:|Oops|panic|timed out|[Ss][Ee]rror/ {
        sub(/request [0-9a-f]+ was/,"request <redacted> was"); print
    }' >kernel.txt
    read1 "$h"
    grep -E 'debug_locks:' /proc/lockdep_stats >lockdep.txt || rc=1
    grep -qE 'debug_locks: +1$' lockdep.txt || rc=1
    if [ -f armed ] && [ "$rc" = 0 ] && configured &&
        [ "$(read1 "$h")" = "state=idle owner=0 gen=$gen error=0 role_lost=0" ]; then
        systemctl stop "$unit.timer" && rm armed && echo 'rollback disarmed' || rc=1
    fi
    if [ -f armed ]; then
        echo 'rollback still armed'
        rc=1
    fi
    echo "exit=$rc"; exit "$rc"
}
events=''
mkdir "$i"
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
echo 0 >"$i/tracing_on"
echo mono >"$i/trace_clock"
echo 1024 >"$i/buffer_size_kb"
for ev in dwc3_readl dwc3_writel; do
    echo 'offset == 0xc704 || offset == 0xc70c || offset == 0xc708 || offset == 0xc720 || offset == 0xc40c' >"$i/events/dwc3/$ev/filter"
    echo 1 >"$i/events/dwc3/$ev/enable"
done
for ev in dwc3_event dwc3_prepare_trb dwc3_complete_trb dwc3_gadget_ep_disable dwc3_gadget_ep_enable dwc3_ep_dequeue dwc3_gadget_giveback dwc3_ep_queue dwc3_free_request; do
    echo 1 >"$i/events/dwc3/$ev/enable"
done
for ev in usb_ep_dequeue usb_gadget_connect usb_gadget_disconnect usb_gadget_set_state; do
    echo 1 >"$i/events/gadget/$ev/enable"
done
echo 'name == "a600000.usb"' >"$i/events/rpm/rpm_status/filter"
echo 1 >"$i/events/rpm/rpm_status/enable"
probe() {
    printf '%s:%s/%s %s %s\n' "$1" "$group" "$2" "$3" "${4:-}" >>"$tr/kprobe_events"
    events="$events $2"
}
for fn in dwc3_gadget_run_stop dwc3_gadget_pullup dwc3_qcom_run_stop_notifier; do
    probe p "$fn" "$fn" 'arg2=%x1:u32'
done
for fn in dwc3_h2_command dwc3_h2_quiet dwc3_interrupt dwc3_thread_interrupt dwc3_gadget_resume dwc3_gadget_start dwc3_gadget_stop dwc3_runtime_suspend dwc3_runtime_resume soft_connect_store gadget_bind_driver gadget_unbind_driver dwc3_err_recovery_work __dwc3_set_mode vbus_event_work gs_console_disconnect gs_console_complete_out; do
    probe p "$fn" "$fn"
done
for fn in dwc3_h2_arm dwc3_h2_command dwc3_h2_quiet dwc3_h2_finish dwc3_gadget_run_stop dwc3_gadget_pullup usb_gadget_h2_hold usb_gadget_h2_release usb_ep_dequeue soft_connect_store gadget_bind_driver; do
    probe r "${fn}_ret" "$fn" "ret=\$retval:s32"
done
probe p usb_gadget_h2_notify usb_gadget_h2_notify 'pulse=%x1:u8'
probe r usb_gadget_h2_notify_ret usb_gadget_h2_notify "ret=\$retval:s32"
probe r vbus_event_work_ret vbus_event_work
grep -F "$group/" "$tr/kprobe_events" >probes.txt
echo 1 >"$i/tracing_on"
echo 1 >"$i/events/$group/enable"
snapshot() {
    single || fail link
    # Parse by name, not by the order in the regset.
    line=$(awk '/^(DCTL|DSTS|DEVTEN|DALEPENA|GEVNTCOUNT\(0\)) = / {a[$1]=$3}
        END {print a["DCTL"], a["DSTS"], a["DEVTEN"], a["DALEPENA"], a["GEVNTCOUNT(0)"]}' "$dbg/regdump")
    label=$1; expected=$2
    # shellcheck disable=SC2086
    set -- $line
    [ "$#" = 5 ] || fail registers
    rs=$((($1 >> 31) & 1)); hlt=$((($2 >> 22) & 1))
    mark "SNAP $label DCTL=$1 DSTS=$2 DEVTEN=$3 DALEPENA=$4 COUNT=$5 RS=$rs HLT=$hlt $(read1 "$h") usage=$(read1 "$p/runtime_usage") udc=$(read1 "$u/state")"
    [ "$rs$hlt" = "$expected" ] || fail bits
    if [ "$expected" = 01 ]; then
        [ $((($1 & 0x40000000) | $3 | $4 | ($5 & 0xfffc))) = 0 ] || fail drain
        [ "$(read1 "$u/state")" = 'not attached' ] || fail attached
    fi
}
held() { [ "$(read1 "$h")" = "state=held owner=$owner gen=$gen error=0 role_lost=0" ] || fail held; }
command_h2() {
    single || fail link
    mark "BEGIN $*"
    printf '%s' "$*" >"$h" || fail "$*"
    mark "END $*"
}
snapshot before 10
if [ "$mode" = observe ]; then mark observe; exit 0; fi
# A separate timer can reboot this exact RAM boot even if WLAN or the host dies.
systemd-run --collect --unit="$unit" --on-active=90s --timer-property=AccuracySec=1s /bin/sh "$PWD/probe.sh" rollback "$boot"
systemctl is-active "$unit.timer"
: >armed
mark 'rollback armed'
configured || fail baseline
command_h2 prepare "$owner" "$old"
held
snapshot stopped 01
sleep 2
n=0
while [ ! -f witnessed ]; do
    [ "$n" -lt 80 ] || fail witness-timeout
    sleep 0.1; n=$((n+1))
done
[ "$(read1 witnessed)" = "$(read1 "$h")" ] || fail witness-token
mark 'WLAN confirmed'
command_h2 check "$owner" "$gen"
held
mark "TEST $mode"
if [ "$mode" = high ]; then
    command_h2 test-high "$owner" "$gen"
    sleep 1
    held
fi
mark "DONE $mode"
held
command_h2 check "$owner" "$gen"
snapshot quiet 01
held
command_h2 release "$owner" "$gen"
snapshot restart 10
n=0
while ! configured; do
    [ "$n" -lt 60 ] || fail enumeration
    sleep 0.1; n=$((n+1))
done
sleep 0.3
snapshot final 10
configured || fail final
