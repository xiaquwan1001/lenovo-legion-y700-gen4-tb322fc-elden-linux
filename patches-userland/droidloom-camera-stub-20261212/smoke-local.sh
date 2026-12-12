#!/bin/bash
# 本地烟测（不碰设备）：私有 dbus-daemon + 桩 + gdbus 调用，验证 GVariant 形状与方法错误名。
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
STUB="$HERE/droidloom-braun-camera-stub"
T=$(mktemp -d)
trap 'kill "$BUS_PID" 2>/dev/null || true; wait "$BUS_PID" 2>/dev/null || true; rm -rf "$T"' EXIT

cat >"$T/bus.conf" <<'EOF'
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>system</type>
  <listen>unix:path=/tmp/droidloom-stub-test-bus</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow user="*"/>
    <allow own="*"/>
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
    <allow send_type="method_call"/>
    <allow send_type="signal"/>
    <allow receive_type="method_call"/>
    <allow receive_type="method_return"/>
    <allow receive_type="error"/>
    <allow receive_type="signal"/>
  </policy>
</busconfig>
EOF
rm -f /tmp/droidloom-stub-test-bus
dbus-daemon --config-file="$T/bus.conf" --nofork &
BUS_PID=$!
for _ in $(seq 50); do [ -S /tmp/droidloom-stub-test-bus ] && break; sleep 0.1; done

export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/droidloom-stub-test-bus
"$STUB" & STUB_PID=$!
for _ in $(seq 50); do
  if gdbus call --system --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
       --method org.freedesktop.DBus.NameHasOwner org.braun 2>/dev/null | grep -q true; then break; fi
  sleep 0.1
done

echo "=== name owner"
gdbus call --system --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
  --method org.freedesktop.DBus.GetNameOwner org.braun
echo "=== Properties.Get(org.braun.Camera1, Cameras)"
gdbus call --system --dest org.braun --object-path /org/braun \
  --method org.freedesktop.DBus.Properties.Get org.braun.Camera1 Cameras
echo "=== Properties.GetAll(org.braun.Camera1)"
gdbus call --system --dest org.braun --object-path /org/braun \
  --method org.freedesktop.DBus.Properties.GetAll org.braun.Camera1
echo "=== Connect (期望 NotSupported)"
gdbus call --system --dest org.braun --object-path /org/braun \
  --method org.braun.Camera1.Connect || echo "rc=$? (期望非 0)"
echo "=== Introspect"
gdbus introspect --system --dest org.braun --object-path /org/braun
kill "$STUB_PID" 2>/dev/null || true
wait "$STUB_PID" 2>/dev/null || true
echo "SMOKE DONE"
