#!/bin/bash
# Host probe for D00 only. The Python window owns the guard and the exit trap.
set -euo pipefail
umask 077
[[ $TASK:$PHASE:$ROUND:$DEV_LEASE_MODE == D00:baseline:1:critical ]]
[[ $DEVICE_LOCK_HELD == 1 && $SER == "$DEV_LEASE_SERIAL" ]]
ctl=device/scripts/device-ctl
[[ $($ctl ssh 'uname -r; cat /proc/sys/kernel/random/boot_id') == "$UTS"$'\n'"$BOOT_ID" ]]
state=$W/tmpdir
case ${1:-} in
    restore)
        if [[ -e $state ]]; then
            read -r tmp <"$state"
            [[ $tmp =~ ^/tmp/d00-probe\.[a-zA-Z0-9]{10}$ ]]
            "$ctl" ssh "rm -f -- $tmp/frame $tmp/read $tmp/runtime $tmp/frame.dctl-new $tmp/read.dctl-new $tmp/runtime.dctl-new && rmdir $tmp && test ! -e $tmp"
            rm -- "$state"
        fi
        printf 'remote_tmp\tabsent\n' >"$E/cleanup.tsv"
        exit 0 ;;
    wake)
        [[ ! -e $state ]]
        tmp=$("$ctl" ssh 'mktemp -d /tmp/d00-probe.XXXXXXXXXX')
        [[ $tmp =~ ^/tmp/d00-probe\.[a-zA-Z0-9]{10}$ ]]
        printf '%s\n' "$tmp" >"$state"
        "$ctl" put "$O/D00/frame.sh" "$tmp/frame" --mode 600
        "$ctl" ssh "sh $tmp/frame $BOOT_ID wake" >"$E/pre-quick.txt"
        grep -Eq '^after dpms=On bl_power=0 grim_rc=0 bytes=[0-9]+$' "$E/pre-quick.txt"
        exit 0 ;;
    run) read -r tmp <"$state"; [[ $tmp =~ ^/tmp/d00-probe\.[a-zA-Z0-9]{10}$ ]] ;;
    *) exit 64 ;;
esac
cat >"$W/read.sh" <<'REMOTE'
#!/bin/sh
set -eu
export LC_ALL=C
[ "$(cat /proc/sys/kernel/random/boot_id)" = "$1" ]
[ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
kv() { printf '%s\t%s\n' "$1" "$2"; }
ui() { timeout -k 2 20 setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus WAYLAND_DISPLAY=wayland-0 "$@"; }
kv uts "$(uname -r)"; kv boot_id "$1"
kv root "$(findmnt -no SOURCE,FSTYPE /)"
kv free_kib "$(df -Pk /lib/modules | awk 'NR==2{print $4}')"
kv modules "$(wc -l </proc/modules)"
for p in phosh phoc libegl-mesa0 mesa-vulkan-drivers firmware-qcom-soc; do
    kv "$p" "$(dpkg-query -W -f='${Version}' "$p" 2>/dev/null || echo unlisted)"
done
for f in /lib/firmware/qcom/sm8750/gen80000_zap.mbn* /lib/firmware/qcom/sm8750/*/qcom_video*; do
    test ! -f "$f" || kv "fw.${f##*/}" "$(sha256sum "$f" | cut -c1-64)"
done
kv mode "$(ui wlr-randr | awk '/current/{print $1,$3,$4;exit}')"
kv egl.wayland "$(ui eglinfo -B | awk '/^Wayland platform:/{on=1;next} /^[^ ]+ platform:/{on=0} on && /OpenGL ES profile renderer:/{sub(/.*renderer: /,"");print;exit}')"
kv vulkan "$(ui vulkaninfo --summary | awk '/deviceName|driverName/{sub(/.*= /,"");print;if(++n==2)exit}' | paste -sd, -)"
kv touch "$(grep -c '^N: Name="NVTCapacitiveTouchScreen"' /proc/bus/input/devices)"
kv haptics "$(grep -c '^N: Name="aw86927-haptics"' /proc/bus/input/devices)"
kv alsa "$(awk '/^[ ]*[0-9]+ \[/{print $NF}' /proc/asound/cards | paste -sd, -)"
kv playback "$(aplay -l | grep -c '^card ')"; kv capture "$(arecord -l | grep -c '^card ')"
kv speakers "$(ui wpctl status | grep -c Speaker)"
kv wlan.driver "$(basename "$(readlink /sys/class/net/wlan0/device/driver)")"
kv wlan.associated "$(timeout 5 iw dev wlan0 link | grep -c '^Connected to')"
for f in /sys/class/typec/port[01]; do test ! -d "$f" || kv "${f##*/}" "$(cat "$f/data_role")"; done
kv thermal.zones "$(find /sys/class/thermal -name 'thermal_zone*' | wc -l)"
kv camera.entities "$(media-ctl -p -d /dev/media0 | grep -Ec 'entity [0-9]+: (gc08a8|s5kjns)')"
kv iris "$(grep -hc '^qcom_iris ' /proc/modules)"
for s in elden-sensorspd iio-sensor-proxy droidloomd bluetooth; do kv "$s" "$(systemctl is-active "$s")"; done
for f in /dev/binderfs/binder /dev/fastrpc-adsp /dev/fastrpc-cdsp /dev/dri/renderD128; do
    if test -c "$f"; then kv "$f" 1; else kv "$f" 0; fi
done
kv crash_bytes "$(cat /sys/kernel/kexec_crash_size)"; kv crash_loaded "$(cat /sys/kernel/kexec_crash_loaded)"
kv ramoops "$(dmesg | grep -c 'Registered ramoops as persistent store backend')"
kv pstore_blk "$(dmesg | grep -ic 'pstore.*registered.*blk\|pstore_blk:.*using')"
kv suspend "$(cat /sys/power/mem_sleep)"
REMOTE
sh -n "$W/read.sh"
"$ctl" put kernel/build/scripts/check-elden-daily-runtime.sh "$tmp/runtime" --mode 600
"$ctl" ssh "sh $tmp/runtime" >"$E/runtime.tsv"
"$ctl" put "$W/read.sh" "$tmp/read" --mode 600
S_TIMEOUT=180 "$ctl" ssh "sh $tmp/read $BOOT_ID" >"$E/functions.tsv"
"$ctl" ssh dmesg >"$W/dmesg.txt"
"$ctl" ssh 'cat /proc/cmdline' >"$W/cmdline.txt"
"$ctl" ssh 'systemctl --failed --plain --no-legend --no-pager; cat /sys/kernel/debug/devices_deferred' >"$W/failed-deferred.txt"
(cd "$W" && sha256sum read.sh cmdline.txt dmesg.txt failed-deferred.txt) >"$E/private.sha256"
