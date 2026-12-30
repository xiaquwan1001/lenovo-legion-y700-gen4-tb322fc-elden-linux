#!/bin/sh
# Run via hs-mux-h2-lab.sh only. Never force a reconnect on a failed hold.
set -eu
export LC_ALL=C
umask 077
cd "$(dirname "$0")"
mode=$1
boot=$2
variant=$3
case $variant in
    b) target=7.4.0-rc7-h2-held-b-1229+ ;;
    c1) target=7.4.0-rc7-h2-c1-1229+ ;;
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
    [ "$(uname -r)" = "$target" ] &&
        [ "$(read1 /proc/sys/kernel/random/boot_id)" = "$boot" ] &&
        [ "$(qbootctl -a | head -1)" = 'Active slot: _b' ] &&
        [ "$(tr '\000' ' ' </proc/device-tree/compatible)" = 'lenovo,elden qcom,sm8750 ' ]
}
identity || exit 2
case $mode in
    rollback)
        [ -f armed ] || exit 0
        mkdir "/run/h2b-reboot-$boot" || exit 8
        sync; systemctl reboot; exit ;;
    witness)
        [ -f armed ] && [ ! -e witnessed ] || exit 3
        # Invoked by a separate WLAN SSH only after host USB disappearance.
        route=$(ip -4 route get "${SSH_CONNECTION%% *}" | awk '{for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}')
        [ "$route" = wlan0 ]
        date -Ins; echo "$boot"
        status=$(read1 "$h"); echo "$status"
        state=$(read1 "$u/state"); echo "$state"
        case $status in
            'state=held owner='*' error=0 role_lost=0') ;;
            'state=fenced owner='*' error=-110 role_lost=0') [ "$variant" = c1 ] ;;
            *) exit 4 ;;
        esac
        [ "$state" = 'not attached' ]
        printf '%s\n' "$status" >witness.tmp
        mv witness.tmp witnessed
        exit ;;
    observe|normal|connect|race|pm|rebind|stale) ;;
    high|pulse|timeout) [ "$variant" = c1 ] ;;
    *) exit 2 ;;
esac
exec >run.txt 2>&1
mark() { printf '%s %s\n' "$(date -Ins)" "$*"; printf '%s\n' "$*" >"$i/trace_marker"; }
fail() { echo "FAIL $*"; exit 1; }
single() {
    [ -d "$t/port0-partner" ] && [ ! -e "$t/port1-partner" ] &&
        grep -Fq '[device]' "$t/port0/data_role" && grep -Fq '[sink]' "$t/port0/power_role" &&
        [ "$(read1 "$p/runtime_status")" = active ] && [ "$(read1 "$p/control")" = on ]
}
configured() {
    single && [ "$(read1 "$bind")" = "$name" ] && [ "$(read1 "$u/state")" = configured ] &&
        [ "$(read1 "$u/function")" = g1 ] && [ "$(read1 "$u/current_speed")" = high-speed ]
}
echo "mode=$mode boot=$boot group=$group"
uname -r
lockdep() {
    if [ "$variant" = c1 ]; then
        grep -E 'debug_locks: +1$' /proc/lockdep_stats || return 1
    fi
}
lockdep || fail lockdep-before
configured || fail baseline
[ -w "$h" ] && [ "$(read1 "$dbg/mode")" = device ] || fail debugfs
[ "$(read1 "$p/autosuspend_delay_ms")" = 5000 ] || fail delay
[ -z "$(ls -A /sys/fs/pstore)" ] || fail pstore
expected=''
if [ "${4:-}" = trace ]; then
    [ "$variant" = c1 ] || fail trace-variant
    [ "$mode" = pulse ] || [ "$mode" = timeout ] || fail trace-mode
    expected=h2_shutdown
    systemctl is-active --quiet elden-h2-drain.service || fail trace-inactive
    [ "$(read1 "$tr/instances/$expected/tracing_on")" = 1 ] || fail trace-inactive
    [ "$(read1 "/var/tmp/elden-h2-trace-$boot")" = "boot=$boot clock=mono format=1" ] || fail trace-boot
fi
[ "$(ls -A "$tr/instances")" = "$expected" ] && [ -z "$(head -1 "$tr/kprobe_events")" ] || fail tracing-busy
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
        [ "$terminal" = 1 ] && systemctl is-active "$unit.timer" || rc=1
    fi
    echo "exit=$rc"; exit "$rc"
}
events=''
terminal=0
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
if [ "$variant" = c1 ]; then
    probe p usb_gadget_h2_notify usb_gadget_h2_notify 'pulse=%x1:u8'
    probe r usb_gadget_h2_notify_ret usb_gadget_h2_notify "ret=\$retval:s32"
    probe r vbus_event_work_ret vbus_event_work
fi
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
reject() {
    if printf '%s' "$2" >"$1"; then fail "unexpected accept: $2"; fi
}
snapshot before 10
if [ "$mode" = observe ]; then mark observe; exit 0; fi
# A separate timer can reboot this exact RAM boot even if WLAN or the host dies.
systemd-run --collect --unit="$unit" --on-active=90s --timer-property=AccuracySec=1s /bin/sh "$PWD/probe.sh" rollback "$boot" "$variant"
systemctl is-active "$unit.timer"
: >armed
mark 'rollback armed'
configured || fail baseline
fenced() { [ "$(read1 "$h")" = "state=fenced owner=$owner gen=$gen error=$1 role_lost=0" ] || fail fenced; }
if [ "$mode" = timeout ]; then
    mark "BEGIN test-timeout $owner $old"
    reject "$h" "test-timeout $owner $old"
    fenced -110
    mark "END test-timeout $owner $old"
else
    command_h2 prepare "$owner" "$old"
    held
fi
snapshot stopped 01
sleep 2
n=0
while [ ! -f witnessed ]; do
    [ "$n" -lt 80 ] || fail witness-timeout
    sleep 0.1; n=$((n+1))
done
[ "$(read1 witnessed)" = "$(read1 "$h")" ] || fail witness-token
mark 'WLAN confirmed'
# A fault ends this RAM boot. No unlock, retry, reconnect or register write.
# Leave both independent reboot timers live until the host reboots via WLAN.
terminal_fault() {
    fenced "$1"
    mark 'BEGIN sticky-check'
    reject "$h" "check $owner $gen"
    fenced "$1"
    snapshot fenced 01
    sleep 2
    fenced "$1"
    snapshot final 01
    lockdep || fail lockdep-fault
    terminal=1
    exit 0
}
if [ "$mode" = timeout ]; then terminal_fault -110; fi
command_h2 check "$owner" "$gen"
held
mark "TEST $mode"
case $mode in
    high|pulse)
        command_h2 "test-$mode" "$owner" "$gen"
        sleep 1
        held ;;
    connect) reject "$u/soft_connect" connect ;;
    race)
        pids=''
        for n in 1 2 3 4 5 6 7 8; do
            (reject "$u/soft_connect" connect) & pids="$pids $!"
        done
        for pid in $pids; do wait "$pid" || fail race; done ;;
    stale)
        reject "$h" "prepare $owner $gen"
        reject "$h" "release $owner $old"
        reject "$h" "release $((owner+1)) $gen" ;;
    pm)
        echo auto >"$p/control"
        for n in 1 2 3 4 5 6 7 8; do
            sleep 1
            status=$(read1 "$p/runtime_status"); usage=$(read1 "$p/runtime_usage")
            mark "AUTO $n status=$status usage=$usage"
            [ "$status" = active ] && [ "$usage" -ge 1 ] || fail pm
        done
        echo on >"$p/control" ;;
    rebind)
        printf '\n' >"$bind"
        [ -z "$(read1 "$bind")" ] || fail unbind
        reject "$bind" "$name"
        [ -z "$(read1 "$bind")" ] || fail rebind ;;
esac
mark "DONE $mode"
held
command_h2 check "$owner" "$gen"
snapshot quiet 01
held
case $mode in
    pulse)
        mark "BEGIN release $owner $gen"
        reject "$h" "release $owner $gen"
        fenced -116
        mark "END release $owner $gen"
        terminal_fault -116 ;;
    rebind|stale)
        command_h2 drop "$owner" "$gen"
        snapshot dropped 01
        [ "$(read1 "$h")" = "state=idle owner=0 gen=$gen error=0 role_lost=0" ] || fail drop
        mark 'BEGIN restore'
        if [ "$mode" = rebind ]; then printf '%s' "$name" >"$bind"; else printf connect >"$u/soft_connect"; fi
        mark 'END restore' ;;
    *) command_h2 release "$owner" "$gen" ;;
esac
snapshot restart 10
n=0
while ! configured; do
    [ "$n" -lt 60 ] || fail enumeration
    sleep 0.1; n=$((n+1))
done
sleep 0.3
snapshot final 10
configured || fail final
