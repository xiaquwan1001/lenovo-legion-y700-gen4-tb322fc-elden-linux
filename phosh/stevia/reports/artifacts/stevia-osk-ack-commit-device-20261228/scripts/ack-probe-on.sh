#!/bin/sh
# ack-probe-on.sh — temporary user-unit drop-in for mobi.phosh.OSK turning on
# stevia's Wayland client protocol trace + layer-surface g_debug, stderr -> /tmp/ack-stevia.log,
# then restart the unit. POSIX sh; run from /tmp.
U=xuqianhui1001
UDIR=/run/user/1001
D=/home/xuqianhui1001/.config/systemd/user/mobi.phosh.OSK.service.d
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
mkdir -p "$D" || exit 1
cat > "$D/zz-ack-probe.conf" <<'EOF'
[Service]
Environment=WAYLAND_DEBUG=client G_MESSAGES_DEBUG=phosh-layer-surface
StandardError=append:/tmp/ack-stevia.log
EOF
chown "$U:$U" "$D/zz-ack-probe.conf"
: > /tmp/ack-stevia.log; chown "$U:$U" /tmp/ack-stevia.log
runu systemctl --user daemon-reload
runu systemctl --user restart mobi.phosh.OSK
sleep 5
echo "osk_unit=$(runu systemctl --user is-active mobi.phosh.OSK)"
p=$(runu systemctl --user show -p MainPID --value mobi.phosh.OSK)
echo "osk_pid=$p"
echo "env_wayland_debug=$(tr '\0' '\n' < /proc/$p/environ | grep -c '^WAYLAND_DEBUG=client' || true)"
echo "env_g_messages_debug=$(tr '\0' '\n' < /proc/$p/environ | grep -c '^G_MESSAGES_DEBUG=phosh-layer-surface' || true)"
echo "log_bytes=$(stat -c%s /tmp/ack-stevia.log)"
echo "dropins=$(ls "$D" | tr '\n' ',')"
