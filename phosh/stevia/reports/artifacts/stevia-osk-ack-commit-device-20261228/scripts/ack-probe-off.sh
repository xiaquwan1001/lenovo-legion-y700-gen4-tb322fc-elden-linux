#!/bin/sh
# ack-probe-off.sh — remove the temporary drop-in and restart the OSK unit
U=xuqianhui1001
UDIR=/run/user/1001
D=/home/xuqianhui1001/.config/systemd/user/mobi.phosh.OSK.service.d
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
rm -f "$D/zz-ack-probe.conf" || exit 1
runu systemctl --user daemon-reload
runu systemctl --user restart mobi.phosh.OSK
sleep 5
echo "osk_unit=$(runu systemctl --user is-active mobi.phosh.OSK)"
p=$(runu systemctl --user show -p MainPID --value mobi.phosh.OSK)
echo "osk_pid=$p"
echo "dropins=$(ls "$D" | tr '\n' ',')"
echo "env_wayland_debug=$(tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep -c '^WAYLAND_DEBUG=' || true)"
echo "env_pos_debug=$(tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep -c '^POS_DEBUG=force-completion' || true)"
echo "osk_exe_sha=$(sha256sum /proc/$p/exe 2>/dev/null | cut -d' ' -f1)"
