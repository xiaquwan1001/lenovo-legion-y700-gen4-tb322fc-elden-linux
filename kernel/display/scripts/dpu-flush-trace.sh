#!/bin/sh
# Device-side, POSIX sh, under an exclusive elden lease. See dpu-flush report.
# One private tracefs instance; never reset the global trace or other probes.
# shellcheck disable=SC2009,SC2016
# ps -eo comm is required here; $arg2 and $retval are kernel fetchargs.
set -eu
export LC_ALL=C
case ${1:-} in
    idle|egl|probe|burst|boot) arm=$1 ;;
    *) echo 'usage: sh dpu-flush-trace.sh probe|idle|egl|burst|boot' >&2; exit 2 ;;
esac
root=/sys/kernel/tracing
group=elden_dpu_$$
inst=$root/instances/$group
kp=$root/kprobe_events
created=
wake=0
state() {
    printf '%s/%s\n' "$(head -1 /sys/class/drm/card*-DSI-1/dpms)" "$(head -1 /sys/class/backlight/*/bl_power)"
}
as_user() {
    setpriv --reuid="$uid" --regid="$gid" --init-groups env HOME="$home" \
        WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR="$run" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/bus" "$@"
}
screen() {
    as_user timeout 8 gdbus call --session --dest org.gnome.ScreenSaver \
        --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive "$1" >/dev/null || return 1
    n=0
    while [ "$(state)" != "$2" ]; do
        n=$((n+1)); [ "$n" -lt 60 ] || return 1
        sleep 0.15
    done
}
cleanup() {
    rc=$?
    trap - EXIT INT TERM HUP
    set +e
    echo 0 > "$inst/tracing_on" || rc=1
    if [ "$wake" = 1 ]; then screen true Off/4 || rc=1; fi
    echo 0 > "$inst/events/enable" || rc=1
    rmdir "$inst" || rc=1
    for ev in $created; do printf '%s\n' "-:$group/$ev" >> "$kp" || rc=1; done
    [ ! -e "$root/events/$group" ] && [ ! -e "$inst" ] || rc=1
    echo "# cleanup=$rc final=$(state)"
    exit "$rc"
}
probe() {
    printf '%s\n' "$1:$group/$2 $3" >> "$kp"
    created="$2 $created"
    echo 1 > "$inst/events/$group/$2/enable"
}
mark() { printf '%s\n' "$1" > "$inst/trace_marker"; }
log() {
    echo "# $1 $(state) uptime=$(cut -d' ' -f1 /proc/uptime)"
    head -4 /sys/kernel/debug/dri/0/encoder-0/status
    dmesg | grep -E 'vblank timeout|wait for commit done returned|frame done timeout|dpu error|Failed to initialize panel|[Dd][Ss][Ii].*timing [0-9]' || :
}
if [ "$arm" != boot ]; then
    [ "$(state)" = Off/4 ]
    [ "$(ps -eo comm | grep -cx phoc)" = 1 ]
    uid=$(ps -eo uid,comm | awk '$2=="phoc"{print $1}')
    gid=$(getent passwd "$uid" | cut -d: -f4)
    home=$(getent passwd "$uid" | cut -d: -f6)
    run=/run/user/$uid
    [ "$uid" -gt 0 ] && [ -S "$run/bus" ] && [ -S "$run/wayland-0" ] || exit 3
else
    [ "$(cut -d. -f1 /proc/uptime)" -lt 20 ]
fi
[ "$(head -1 "$root/events/enable")" = 0 ]
[ ! -e "$root/events/$group" ]
[ "$(ps -eo comm | grep -cx weston-simple-e || :)" = 0 ]
echo "# arm=$arm boot=$(head -1 /proc/sys/kernel/random/boot_id) uts=$(uname -r)"
if [ "$arm" != boot ]; then log start; fi
mkdir "$inst"
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
echo 0 > "$inst/tracing_on"
echo mono > "$inst/trace_clock"
echo 4096 > "$inst/buffer_size_kb"
# Inline get_flush_register is notrace. Only sample CTL_FLUSH via native
# clear_pending_flush events and the driver's timeout printk, never poll MMIO.
for fn in dpu_encoder_phys_vid_wait_for_commit_done dpu_hw_ctl_update_pending_flush_dsc_v1; do
    grep -qx "$fn" "$root/available_filter_functions" || exit 5
done
probe r vid_wait 'dpu_encoder_phys_vid_wait_for_commit_done ret=$retval:s32'
probe p dsc_set 'dpu_hw_ctl_update_pending_flush_dsc_v1 idx=$arg2:u32'
echo 1 > "$inst/events/drm_msm_atomic/enable"
for ev in crtc_vblank_cb crtc_enable crtc_disable enc_trigger_flush enc_underrun_cb \
          hw_ctl_clear_pending_flush enc_frame_done_timeout enc_phys_vid_post_kickoff \
          enc_phys_vid_irq_enable enc_phys_vid_irq_disable kms_wait_for_commit_done; do
    echo 1 > "$inst/events/dpu/dpu_$ev/enable"
done
echo 1 > "$inst/tracing_on"
mark start
if [ "$arm" = boot ]; then
    # Passive arm; do not wait for, order or manipulate the graphical session.
    sleep 52
elif [ "$arm" != probe ]; then
    wake=1
    mark wake
    screen false On/0
    mark on
    sleep 2
    log on
    base=$(dmesg | grep -Ec 'dpu error|Failed to initialize panel' || :)
    mark "$arm"
    if [ "$arm" = egl ] || [ "$arm" = burst ]; then
        count=1; duration=15
        if [ "$arm" = burst ]; then count=24; duration=1; fi
        while [ "$count" -gt 0 ]; do
            rc=0
            as_user timeout -k 2s "${duration}s" weston-simple-egl || rc=$?
            [ "$rc" = 124 ] || exit 4
            count=$((count-1))
            if [ "$arm" = burst ]; then
                # Stop on the first new error. Keep capture and blank below.
                now=$(dmesg | grep -Ec 'dpu error|Failed to initialize panel' || :)
                [ "$now" = "$base" ] || break
            fi
        done
    else
        sleep 15
    fi
    mark end
    [ "$(state)" = On/0 ]
    log preblank
    mark blank
    screen true Off/4
    wake=0
    mark off
    sleep 1
fi
mark finish
echo 0 > "$inst/tracing_on"
log stop
awk '$1=="vid_wait" || $1=="dsc_set" {print "# hits", $1, $2, $3}' "$root/kprobe_profile"
awk '/^overrun:|^dropped events:|^commit overrun:/{n+=$NF} END{print "# lost=" n+0}' "$inst"/per_cpu/cpu*/stats
# The trace contains task names; keep raw capture private on the host.
cat "$inst/trace"
