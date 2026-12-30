#!/bin/sh
# Target side, invoked only by hs-mux-h2-single.sh in a private /tmp directory.
# One already configured HS partner on elden. No writes to role, mux or MMIO.
set -eu
export LC_ALL=C
umask 077
cd "$(dirname "$0")"
name=a600000.usb
u=/sys/class/udc/$name
b=/sys/kernel/config/usb_gadget/g1/UDC
d=/sys/bus/platform/devices/$name
p=$d/power
dbg=/sys/kernel/debug/usb/$name
t=/sys/class/typec
tr=/sys/kernel/tracing
group=h2_$(basename "$PWD" | cut -d. -f2)
i=$tr/instances/$group
unit=h2-rescue-${group}
read1() { head -n 1 "$1"; }
single() {
    [ -d "$t/port0-partner" ] && [ ! -e "$t/port1-partner" ] &&
        grep -Fq '[device]' "$t/port0/data_role" && grep -Fq '[sink]' "$t/port0/power_role"
}
active() {
    [ "$(read1 "$p/control")" = on ] && [ "$(read1 "$p/runtime_status")" = active ] &&
        [ "$(readlink -f "$d/driver")" = /sys/bus/platform/drivers/dwc3-qcom ]
}
# Fail closed on a different board/register layout. Read only two aligned u32s
# with clocks pinned; never sample MMIO or debugfs in the autosuspend interval.
board() {
    [ "$(tr '\000' ' ' </proc/device-tree/compatible)" = 'lenovo,elden qcom,sm8750 ' ] &&
        grep -aq 'qcom,sm8750-dwc3' "$d/of_node/compatible" &&
        [ "$(od -An -tx1 "$d/of_node/reg" | tr -d ' \n')" = 000000000a60000000000000000fc100 ] &&
        grep -q '^0a60c100-0a6f8800 : a600000.usb ' /proc/iomem
}
recover() {
    [ -f armed ] || return 0
    echo "rescue $(date -Ins)"
    board || return 1
    if [ "$(read1 "$p/control")" != on ]; then echo on >"$p/control"; fi
    single && active || return 1
    cur=$(read1 "$b")
    if [ -z "$cur" ] && [ -f rebinding ]; then
        echo "restoring binding $name"
        echo "$name" >"$b"
    elif [ "$cur" = "$name" ] && [ "$(read1 "$u/state")" = 'not attached' ]; then
        echo 'restoring soft_connect'
        echo connect >"$u/soft_connect"
    fi
    sleep 2
    grep . "$p/control" "$p/runtime_status" "$b" "$u/state" "$u/current_speed"
    [ "$(read1 "$u/state")" = configured ]
}
case ${1:-} in
    rescue) exec >>rescue.log 2>&1; recover; exit ;;
    observe|soft|pm|pmconnect|rebind) mode=$1 ;;
    *) exit 2 ;;
esac
exec >run.log 2>&1
log() { printf '%s %s\n' "$(date -Ins)" "$*"; }
mark() { log "$*"; printf '%s\n' "$*" >"$i/trace_marker"; }
fail() { log "FAIL: $*"; exit 1; }
log "mode=$mode group=$group"
uname -r
read1 /proc/sys/kernel/random/boot_id
if ! board || ! single || ! active; then fail board-or-link; fi
[ "$(read1 "$b")" = "$name" ] && [ "$(read1 "$u/function")" = g1 ] &&
    [ "$(read1 "$u/current_speed")" = high-speed ] && [ "$(read1 "$u/state")" = configured ] || fail baseline
[ "$(read1 "$dbg/mode")" = device ] || fail mode
[ "$(read1 "$p/autosuspend_delay_ms")" = 5000 ] || fail delay
[ -w "$u/soft_connect" ] && [ -w "$tr/kprobe_events" ] || fail interfaces
ls "$t" /sys/class/usb_role /sys/class/udc /sys/kernel/config/usb_gadget/g1/functions
readlink -f "$t/port0"; readlink -f "$d/driver"
grep . "$t"/port?/data_role "$t"/port?/power_role "$p/control" "$p/autosuspend_delay_ms" "$p/runtime_enabled"
grep -w 'ttyGS0' /proc/consoles || :
zgrep -E '^(CONFIG_(KPROBE_EVENTS|STRICT_DEVMEM|USB_DWC3_QCOM)=|# CONFIG_FAULT_INJECTION )' /proc/config.gz
grep -E '^pin 29 ' /sys/kernel/debug/pinctrl/f100000.pinctrl/pinmux-pins
od -An -tx1 "$d/of_node/reg"; grep '^0a60c100-' /proc/iomem
# printk timestamps may lag uptime/mono. Delimit in the printk clock itself.
start=$(dmesg | awk 'sub(/^\[[ ]*/, "") {last=$1} END {print last}')
[ -n "$start" ] || fail kmsg-clock
log "kmsg_after=$start"
cleanup() {
    rc=$?
    trap - EXIT HUP INT TERM
    set +e
    if [ -e armed ]; then
        if [ "$rc" != 0 ]; then sh "$PWD/probe.sh" rescue; fi
        if [ "$(read1 "$u/state")" = configured ] && active && [ "$(read1 "$b")" = "$name" ]; then
            rm -f armed rebinding
            systemctl stop "$unit.timer"
            log 'rescue disarmed'
        else
            log 'rescue still armed'; rc=1
        fi
    fi
    echo 0 >"$i/tracing_on"
    # kprobe_profile lists event names without their group.
    awk -v names="$events " 'NF && index(names, " " $1 " ")' "$tr/kprobe_profile" >profile.txt
    grep -H -E 'entries:|overrun:|dropped events:' "$i"/per_cpu/cpu*/stats >stats.txt
    # Redact hashed pointers; retain the controller base, offsets, timestamps and values.
    sed -E 's/addr [0-9a-f]+ offset/offset/g; s/req [0-9a-f]+ length/req <redacted> length/g' "$i/trace" >trace.txt
    rmdir "$i" || rc=1
    for ev in $events; do printf '%s\n' "-:$group/$ev" >>"$tr/kprobe_events" || rc=1; done
    if grep -F "$group/" "$tr/kprobe_events"; then rc=1; fi
    dmesg | awk -v start="$start" 'sub(/^\[[ ]*/,"") && $1+0 > start+0 && /dwc3|a600000|UDC |usb0|ttyGS|WARNING:|BUG:|Oops|panic|timed out|[Ss][Ee]rror/ {
        sub(/request [0-9a-f]+ was/, "request <redacted> was"); print
    }' >kernel.txt
    log "exit=$rc"; exit "$rc"
}
events=''
mkdir "$i"
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
echo 0 >"$i/tracing_on"
echo mono >"$i/trace_clock"
echo 512 >"$i/buffer_size_kb"
for ev in dwc3_readl dwc3_writel; do
    echo 'offset == 0xc704 || offset == 0xc70c' >"$i/events/dwc3/$ev/filter"
    echo 1 >"$i/events/dwc3/$ev/enable"
done
for ev in usb_ep_dequeue usb_gadget_connect usb_gadget_disconnect usb_gadget_set_state usb_gadget_activate usb_gadget_deactivate usb_gadget_vbus_connect usb_gadget_vbus_disconnect; do
    echo 1 >"$i/events/gadget/$ev/enable"
done
echo 'name == "a600000.usb"' >"$i/events/rpm/rpm_status/filter"
echo 1 >"$i/events/rpm/rpm_status/enable"
probe() {
    printf '%s:%s/%s %s %s\n' "$1" "$group" "$2" "$3" "${4:-}" >>"$tr/kprobe_events"
    events="$events $2"
}
for fn in dwc3_gadget_run_stop dwc3_gadget_pullup dwc3_qcom_run_stop_notifier dwc3_qcom_set_role_notifier; do
    probe p "$fn" "$fn" 'arg2=%x1:u32'
done
for fn in dwc3_gadget_soft_disconnect dwc3_gadget_suspend dwc3_gadget_resume dwc3_runtime_suspend dwc3_runtime_resume dwc3_core_soft_reset dwc3_gadget_start dwc3_gadget_stop soft_connect_store gadget_bind_driver gadget_unbind_driver dwc3_err_recovery_work __dwc3_set_mode vbus_event_work acm_disable gserial_disconnect gs_console_disconnect; do
    probe p "$fn" "$fn"
done
for fn in dwc3_gadget_run_stop dwc3_gadget_pullup dwc3_gadget_soft_disconnect dwc3_gadget_suspend dwc3_gadget_resume dwc3_runtime_suspend dwc3_runtime_resume dwc3_core_soft_reset dwc3_gadget_start dwc3_gadget_stop soft_connect_store gadget_bind_driver usb_ep_dequeue; do
    probe r "${fn}_ret" "$fn" "ret=\$retval:s32"
done
grep -F "$group/" "$tr/kprobe_events" >probes.txt
echo 1 >"$i/events/$group/enable"
echo 1 >"$i/tracing_on"
snapshot() {
    if ! single || ! active; then fail "unsafe snapshot $1"; fi
    regs=$(awk '/^(DCTL|DSTS|DEVTEN|DALEPENA) = / {print $1,$3}' "$dbg/regdump")
    ctl=$(echo "$regs" | awk '$1=="DCTL" {print $2}')
    sts=$(echo "$regs" | awk '$1=="DSTS" {print $2}')
    [ -n "$ctl" ] && [ -n "$sts" ] || fail regdump
    run=$(( (ctl >> 31) & 1 )); hlt=$(( (sts >> 22) & 1 ))
    hs=$(busybox devmem 0x0a6f8810 32); ss=$(busybox devmem 0x0a6f8830 32)
    state=$(read1 "$u/state")
    mark "SNAP $1 DCTL=$ctl DSTS=$sts RS=$run HLT=$hlt HS=$hs SS=$ss state=$state speed=$(read1 "$u/current_speed") bind=$(read1 "$b") usage=$(read1 "$p/runtime_usage")"
    echo "$regs" | grep -E '^(DEVTEN|DALEPENA) '
    [ "$run$hlt" = "$2" ] || fail "unexpected RUN_STOP/HLT at $1"
}
write_udc() {
    if ! single || ! active; then fail "unsafe $1"; fi
    mark "BEGIN $1"
    case $1 in
        unbind) : >rebinding; printf '\n' >"$b" ;;
        bind) echo "$name" >"$b" ;;
        *) printf '%s' "$1" >"$u/soft_connect" ;;
    esac
    mark "END $1"
}
snapshot before 10
if [ "$mode" = observe ]; then mark 'observe only'; exit 0; fi
# systemd owns both the experiment and the separate rollback timer. Neither
# depends on the SSH session or the USB link staying up.
systemd-run --collect --unit="$unit" --on-active=35s --timer-property=AccuracySec=1s /bin/sh "$PWD/probe.sh" rescue
systemctl is-active "$unit.timer"
: >armed
mark 'rescue armed'
write_udc disconnect
snapshot stopped 01
sleep 1
snapshot dwell 01
case $mode in
    soft)
        write_udc disconnect
        snapshot retry 01
        sleep 1
        snapshot quiet 01 ;;
    pm|pmconnect)
        mark 'BEGIN auto'
        echo auto >"$p/control"
        n=0
        while [ "$n" -le 40 ]; do
            status=$(read1 "$p/runtime_status")
            log "rpm=$status usage=$(read1 "$p/runtime_usage")"
            [ "$status" != suspended ] || break
            sleep 0.25; n=$((n+1))
        done
        mark "END auto status=$status"
        if [ "$mode" = pmconnect ] && [ "$status" = suspended ]; then
            single || fail partner
            mark 'BEGIN connect-suspended'
            printf connect >"$u/soft_connect"
            mark 'END connect-suspended'
        fi
        mark 'BEGIN on'; echo on >"$p/control"; mark 'END on'
        if [ "$mode" = pm ]; then snapshot resumed 01; sleep 1; snapshot quiet 01; fi ;;
    rebind)
        write_udc unbind
        sleep 1
        snapshot unbound 01
        [ -z "$(read1 "$b")" ] || fail unbind
        write_udc bind ;;
esac
case $mode in
    rebind) : ;;
    pmconnect) [ "$status" = suspended ] || write_udc connect ;;
    *) write_udc connect ;;
esac
snapshot restart 10
n=0
while [ "$(read1 "$u/state")" != configured ]; do
    [ "$n" -lt 50 ] || fail enumeration
    sleep 0.1; n=$((n+1))
done
sleep 1
snapshot final 10
[ "$state" = configured ] && [ "$(read1 "$u/current_speed")" = high-speed ] || fail final
case $mode in
    pm|pmconnect) [ "$status" = suspended ] || fail no-runtime-suspend ;;
esac
