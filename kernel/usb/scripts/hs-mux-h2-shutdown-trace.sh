#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Run from a private staging directory on the C1 RAM boot. Independent of
# probe.sh's kprobe group. Never start/stop a shutdown transaction here.
set -eu
export LC_ALL=C SYSTEMD_COLORS=0
umask 077
cd "$(dirname "$0")"
boot=$1
[ "$(id -u)" = 0 ] && [ "${#boot}" = 36 ] || exit 2
printf '%s\n' "$boot" | grep -Eq '^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$'
current=$(head -1 /proc/sys/kernel/random/boot_id)
unit=elden-h2-drain.service
tr=/sys/kernel/tracing
i=$tr/instances/h2_shutdown
log=/var/tmp/elden-h2-trace-$boot
case $2 in
    readback|clean)
        [ "$boot" != "$current" ] && [ "$3" = "$current" ] || exit 2
        [ ! -e "$i" ] && [ -z "$(systemctl list-units --all --no-legend --no-pager "$unit")" ] || exit 2
        [ -f "$log" ] && [ ! -L "$log" ] && [ "$(stat -c '%u:%a' "$log")" = 0:600 ] || exit 2
        [ "$(head -1 "$log")" = "boot=$boot clock=mono format=1" ]
        digest=$(sha256sum "$log" | cut -d' ' -f1)
        if [ "$2" = readback ]; then
            echo "boot=$boot current=$current unit=absent bytes=$(stat -c %s "$log") sha256=$digest"
        else
            [ "$digest" = "$4" ]
            rm "$log"
            echo "PASS cleanup boot=$boot current=$current sha256=$digest"
        fi
        exit ;;
esac
[ "$boot" = "$current" ] && [ "$(uname -r)" = '7.4.0-rc7-h2-c1-1229+' ] || exit 2
[ "$(sha256sum drain | cut -d' ' -f1)" = "$2" ]
[ -z "$(ls -A "$tr/instances")" ] && [ -z "$(head -1 "$tr/kprobe_events")" ] || exit 3
[ -z "$(systemctl list-units --all --no-legend --no-pager "$unit")" ]
mkdir "$i"
# On failure leave no global probe and don't touch anyone else's instance.
trap 'rmdir "$i" || :' EXIT
echo 0 >"$i/tracing_on"
echo mono >"$i/trace_clock"
echo 128 >"$i/buffer_size_kb"
set -- dwc3_qcom_remove dwc3_core_remove dwc3_h2_debug_exit dwc3_gadget_exit \
    usb_del_gadget gadget_unbind_driver dwc3_gadget_stop dwc3_gadget_run_stop \
    dwc3_h2_command pm_runtime_barrier kernel_restart kernel_restart_prepare \
    device_shutdown syscore_shutdown machine_restart ksys_sync
# Install the allowlist BEFORE selecting the tracer. On C1 both qcom_remove
# implementations must match; a name-only kprobe could bind the wrong one.
printf '%s\n' "$@" >"$i/set_ftrace_filter"
filters=$(awk '{print $1}' "$i/set_ftrace_filter")
for fn do
    n=1; [ "$fn" != dwc3_qcom_remove ] || n=2
    [ "$(printf '%s\n' "$filters" | grep -cx "$fn")" = "$n" ] || { echo "missing filter $fn"; exit 3; }
done
[ "$(printf '%s\n' "$filters" | wc -l)" = "$(($# + 1))" ]
echo 'offset == 0xc704' >"$i/events/dwc3/dwc3_writel/filter"
echo 1 >"$i/events/dwc3/dwc3_writel/enable"
echo function >"$i/current_tracer"
printf 'boot=%s collector=%s functions=%s\n' "$boot" "$(sha256sum drain | cut -d' ' -f1)" "$*"
bin=$(mktemp -d /run/elden-h2-drain.XXXXXXXX)
install -m 700 drain "$bin/drain"
systemd-run --quiet --unit="$unit" --collect --service-type=exec \
    -p DefaultDependencies=no -p StandardOutput=null -p StandardError=null \
    -p RuntimeMaxSec=175s -p TimeoutStopSec=2s -- "$bin/drain" "$boot" "$i/trace_pipe" "$log" "$@"
props=$(systemctl show --all "$unit" -p DefaultDependencies -p Before -p After -p Conflicts \
    -p ActiveState -p MainPID -p RuntimeMaxUSec -p StandardOutput -p StandardError)
printf '%s\n' "$props"
for expect in 'DefaultDependencies=no' 'Before=' 'Conflicts=' 'ActiveState=active' 'StandardOutput=null' 'StandardError=null'; do
    printf '%s\n' "$props" | grep -qx "$expect"
done
echo 1 >"$i/tracing_on"
echo H2-armed >"$i/trace_marker"
for n in 1 2 3 4 5 6 7 8 9 10; do
    if [ -s "$log" ] && grep -q ' H2-armed$' "$log"; then break; fi
    sleep 0.1
done
[ "$(head -1 "$log")" = "boot=$boot clock=mono format=1" ]
grep -q ' H2-armed$' "$log"
trap - EXIT
echo 'PASS trace armed'
