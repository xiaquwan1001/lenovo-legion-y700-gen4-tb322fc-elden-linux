#!/bin/bash
# H09 child, D00/D01 only. No device selection, boot, lease, installer or shell sourcing.
set -euo pipefail
umask 077
[[ ${DEV_LEASE_MODE:-} == critical && $DEVICE_LOCK_HELD == 1 && $SER == "$DEV_LEASE_SERIAL" ]]
[[ $TASK:$PHASE == D00:baseline || $TASK:$PHASE == D01:candidate || $TASK:$PHASE == D01:baseline ]]
ctl=device/scripts/device-ctl
[[ $($ctl ssh 'uname -r; cat /proc/sys/kernel/random/boot_id') == "$UTS"$'\n'"$BOOT_ID" ]]
if [[ $TASK == D01 && ( $1 == stage || $1 == health || $1 == unstage ) ]]; then
    exec bash "$O/D01/hooks.sh" "$1"
fi
state=$W/tmpdir
cleanup() {
    [[ -f $state ]] || return 0
    local tmp
    read -r tmp < "$state"
    [[ $tmp =~ ^/tmp/daily-fn\.[a-zA-Z0-9]{10}$ ]] || return 1
    "$ctl" ssh "rm -f -- $tmp/read.sh $tmp/read.sh.dctl-new $tmp/runtime.sh $tmp/runtime.sh.dctl-new && rmdir $tmp && test ! -e $tmp"
    rm -- "$state"
}
case ${1:-} in
    restore)
        cleanup
        printf 'remote_tmp	absent
' > "$E/cleanup.tsv"
        if [[ $TASK == D01 && $ROUND == 3 && $PHASE == candidate ]] && grep -Fxq 'ui_fixture=ready' "$E/health.txt"; then
            "$ctl" ssh 'setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user stop elden-vk217-cc.service && test "$(ps -eo comm |grep -cx gnome-control-c)" = 0'
            printf 'ui_fixture	stopped
' >> "$E/cleanup.tsv"
        fi
        exit 0 ;;
    run) [[ ! -e $state ]] ;;
    *) exit 64 ;;
esac
cat > "$W/read.sh" <<'REMOTE'
#!/bin/sh
# No radio/network changes, mic, camera capture or display settings changes.
set -u
export LC_ALL=C
kv() { printf '%s\t%s\n' "$1" "$2"; }
readval() { if test -r "$2"; then kv "$1" "$(cat "$2")"; else kv "$1" absent; fi; }
ui() { timeout -k 2 20 setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus WAYLAND_DISPLAY=wayland-0 "$@"; }
kv uts "$(uname -r)"
readval boot_id /proc/sys/kernel/random/boot_id
kv root "$(findmnt -no SOURCE,FSTYPE /)"
kv free_kib "$(df -Pk /lib/modules | awk 'NR==2{print $4}')"
kv modules "$(wc -l </proc/modules)"
kv failures "$(systemctl --failed --no-legend --no-pager --plain | wc -l)"
for p in phosh phoc libegl-mesa0 mesa-vulkan-drivers firmware-qcom-soc; do
    kv "$p" "$(dpkg-query -W -f='${Version}' "$p" 2>/dev/null || echo unlisted)"
done
for f in /lib/firmware/qcom/sm8750/gen80000_zap.mbn* /lib/firmware/qcom/sm8750/*/qcom_video*; do
    test -f "$f" && kv "fw.${f##*/}" "$(sha256sum "$f" | cut -c1-64)"
done
for f in /sys/class/drm/card*-DSI-*/status; do test ! -e "$f" || readval DSI "$f"; done
for f in /sys/class/backlight/*; do test ! -d "$f" || readval "backlight.${f##*/}" "$f/actual_brightness"; done
kv mode "$(ui wlr-randr | awk '/current/{print $1,$3,$4;exit}')"
kv egl.wayland "$(ui eglinfo -B | awk '/^Wayland platform:/{on=1;next} /^[^ ]+ platform:/{on=0} on && /OpenGL ES profile renderer:/{sub(/.*renderer: /,"");print;exit}')"
kv vulkan "$(ui vulkaninfo --summary | awk '/deviceName|driverName/{sub(/.*= /,"");print;if(++n==2)exit}' | paste -sd, -)"
# Rendering workloads belong to D02. No interactive client in the read-only inventory.
kv sensors.service_restarts "$(systemctl show -p NRestarts --value elden-sensorspd)"
kv sensors.listener "$(ps -eo comm | grep -cx hexagonrpcd-pat)"
kv sensors.node "$(stat -Lc %a:%U:%G /dev/fastrpc-adsp)"
kv sensors.denials "$(journalctl -b -u elden-sensorspd --no-pager -o cat | grep -c 'Permission denied')"
kv touch "$(grep -c '^N: Name="NVTCapacitiveTouchScreen"' /proc/bus/input/devices)"
kv haptics "$(grep -c '^N: Name="aw86927-haptics"' /proc/bus/input/devices)"
kv alsa "$(awk '/^[ ]*[0-9]+ \[/{print $NF}' /proc/asound/cards | paste -sd, -)"
kv playback "$(aplay -l | grep -c '^card ')"; kv capture "$(arecord -l | grep -c '^card ')"
kv speakers "$(ui wpctl status | grep -c Speaker)"
for chip in aw88461 wl2868c gt9764 s5kjns gc08a8; do
    n=0; for f in /sys/bus/i2c/devices/*/name; do
        if grep -qx "$chip" "$f" && test -L "${f%/*}/driver"; then n=$((n+1)); fi
    done; kv "bound.$chip" "$n"
done
kv vfe "$(grep -h '^msm_vfe' /sys/class/video4linux/*/name | wc -l)"
kv camera.entities "$(media-ctl -p -d /dev/media0 | grep -Ec 'entity [0-9]+: (gc08a8|s5kjns)')"
kv iris "$(grep -hc '^qcom_iris ' /proc/modules)"
kv video.nodes "$(find /sys/class/video4linux -maxdepth 1 -name 'video*' -mindepth 1 | wc -l)"
for s in elden-sensorspd iio-sensor-proxy droidloomd bluetooth; do kv "$s" "$(systemctl is-active "$s")"; done
for f in /sys/class/remoteproc/remoteproc*; do test ! -e "$f/name" || readval "rproc.$(cat "$f/name")" "$f/state"; done
for f in /dev/binderfs/binder /dev/fastrpc-adsp /dev/fastrpc-cdsp /dev/dri/renderD128; do if test -c "$f"; then kv "$f" 1; else kv "$f" 0; fi; done
kv wlan.driver "$(basename "$(readlink /sys/class/net/wlan0/device/driver)")"
readval wlan.state /sys/class/net/wlan0/operstate
kv wlan.associated "$(timeout 5 iw dev wlan0 link | grep -c '^Connected to')"
kv bt.controller "$(timeout 5 bluetoothctl show | grep -c '^Controller ')"
kv bt.powered "$(timeout 5 bluetoothctl show | grep -c 'Powered: yes')"
for f in /sys/class/typec/port[01]; do test ! -d "$f" || readval "${f##*/}" "$f/data_role"; done
for f in status capacity temp current_now voltage_now charge_counter; do readval "bat.$f" "/sys/class/power_supply/qcom-battmgr-bat/$f"; done
readval usb.online /sys/class/power_supply/qcom-battmgr-usb/online
kv thermal.zones "$(find /sys/class/thermal -name 'thermal_zone*' | wc -l)"
for f in /sys/bus/iio/devices/iio:device*/in_temp*_input; do test ! -r "$f" || readval "adc.${f##*/}" "$f"; done
readval crash_bytes /sys/kernel/kexec_crash_size
readval crash_loaded /sys/kernel/kexec_crash_loaded
kv ramoops "$(dmesg | grep -c 'Registered ramoops as persistent store backend')"
kv pstore_blk "$(dmesg | grep -ic 'pstore.*registered.*blk\|pstore_blk:.*using')"
kv kernel_log_sha "$(dmesg | sha256sum | cut -c1-64)"
kv deferred "$(wc -l < /sys/kernel/debug/devices_deferred)"
REMOTE
sh -n "$W/read.sh"
tmp=$("$ctl" ssh 'mktemp -d /tmp/daily-fn.XXXXXXXXXX')
[[ $tmp =~ ^/tmp/daily-fn\.[a-zA-Z0-9]{10}$ ]]
printf '%s\n' "$tmp" > "$state"
trap cleanup EXIT
if [[ $TASK == D00 ]]; then
    "$ctl" put kernel/build/scripts/check-elden-daily-runtime.sh "$tmp/runtime.sh" --mode 600
    "$ctl" ssh "sh $tmp/runtime.sh" > "$E/runtime.tsv"
fi
"$ctl" put "$W/read.sh" "$tmp/read.sh" --mode 600
S_TIMEOUT=180 "$ctl" ssh "sh $tmp/read.sh" > "$E/functions.tsv"
"$ctl" ssh dmesg > "$W/dmesg.txt"
"$ctl" ssh 'cat /proc/cmdline' > "$W/cmdline.txt"
"$ctl" ssh 'systemctl --failed --plain --no-legend --no-pager; cat /sys/kernel/debug/devices_deferred' > "$W/failed-deferred.txt"
(cd "$W" && sha256sum read.sh cmdline.txt dmesg.txt failed-deferred.txt) > "$E/private.sha256"
grep -Fxq $'uts\t'"$UTS" "$E/functions.tsv"
grep -Fxq $'boot_id\t'"$BOOT_ID" "$E/functions.tsv"
