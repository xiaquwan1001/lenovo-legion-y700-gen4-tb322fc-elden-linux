#!/bin/sh
# d2-stevia-probe-on.sh — add a temporary user-unit drop-in for mobi.phosh.OSK that
# turns on stevia's Wayland client protocol trace + layer-surface g_debug, writing
# stderr to /tmp/d2-stevia.log, then restart the unit.  POSIX sh; run from /tmp.
U=xuqianhui1001
UDIR=/run/user/1001
D=/home/xuqianhui1001/.config/systemd/user/mobi.phosh.OSK.service.d
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
mkdir -p "$D" || exit 1
cat > "$D/zz-d2-probe.conf" <<'EOF'
[Service]
Environment=WAYLAND_DEBUG=client G_MESSAGES_DEBUG=phosh-layer-surface
StandardError=append:/tmp/d2-stevia.log
EOF
chown "$U:$U" "$D/zz-d2-probe.conf"
: > /tmp/d2-stevia.log; chown "$U:$U" /tmp/d2-stevia.log
runu systemctl --user daemon-reload
runu systemctl --user restart mobi.phosh.OSK
sleep 5
echo "osk_unit=$(runu systemctl --user is-active mobi.phosh.OSK)"
echo "osk_pid=$(runu systemctl --user show -p MainPID --value mobi.phosh.OSK)"
p=$(runu systemctl --user show -p MainPID --value mobi.phosh.OSK)
echo "env_wayland_debug=$(tr '\0' '\n' < /proc/$p/environ | grep -c '^WAYLAND_DEBUG=client' || true)"
echo "env_g_messages_debug=$(tr '\0' '\n' < /proc/$p/environ | grep -c '^G_MESSAGES_DEBUG=phosh-layer-surface' || true)"
echo "log_bytes=$(stat -c%s /tmp/d2-stevia.log)"
