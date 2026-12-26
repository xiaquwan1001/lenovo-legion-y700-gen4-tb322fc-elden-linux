#!/bin/sh
# probe-step0.sh — read-only device state probe for D4 (ATL !383/!379 click closure)
echo "=== who/state"
uname -r
tr ' ' '\n' < /proc/cmdline | grep -E 'slot_suffix|elden_root'
echo "=== weston modules"
ls -la /usr/lib/aarch64-linux-gnu/libweston-16/ 2>&1
echo "=== weston version"
weston --version 2>&1
dpkg-query -W -f='${Package} ${Version}\n' weston libweston-16-0 2>&1
echo "=== tools"
for t in weston wtype ydotool ydotoolc wlrctl grim uinput-touch python3 gdbus xdotool xvncviewer vncviewer; do
  printf '%s: %s\n' "$t" "$(command -v $t 2>/dev/null || echo absent)"
done
echo "=== ps"
echo "weston_n=$(ps -eo comm | grep -cx weston) atl_n=$(ps -eo comm | grep -cx android-translation) phoc_n=$(ps -eo comm | grep -cx phoc) phosh_n=$(ps -eo comm | grep -cx phosh)"
echo "=== jar state"
sha256sum /opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar 2>&1
ls -la /opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar 2>&1
echo "=== tmp residue"
ls -la /tmp/ 2>&1 | grep -iE 'atl|api-impl|probe' || echo "no-tmp-residue"
ls -la /root/ 2>&1 | grep -iE 'atl|backup' || echo "no-root-atl"
echo "=== session/bus"
ls -l /run/user/1001/wayland-0 /run/user/1001/bus 2>&1
loginctl list-sessions --no-legend 2>&1
echo "=== drm/power"
cat /sys/class/drm/card0-DSI-1/enabled /sys/class/drm/card0-DSI-1/dpms 2>&1
echo "=== a11y bus"
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user list 2>&1 | grep -i -E 'a11y|org.a11y.Bus' || echo "no-a11y-bus"
echo "=== apk"
ls -la /home/xuqianhui1001/*.apk 2>&1
sha256sum /home/xuqianhui1001/atl-accelerace.apk 2>&1
echo "=== done"
