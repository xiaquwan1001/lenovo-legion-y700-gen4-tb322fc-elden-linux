#!/bin/sh
# Stage A: install nav-v2 phoc + newer phoc schema, restart greetd, wait for session,
# wake screen, unlock lockscreen with a real touch swipe, screenshot.
set -u
BASE=/tmp/navtest-intent
BAK=/root/bak-navintent-20261219
TAB=/usr/bin/phoc
SCHEMA_DIR=/usr/share/glib-2.0/schemas
SCHEMA_XML=$SCHEMA_DIR/mobi.phosh.phoc.gschema.xml
SCHEMA_BIN=$SCHEMA_DIR/gschemas.compiled
say() { echo "$*"; }

mkdir -p "$BAK" 2>/dev/null || mkdir -p "$BAK"
[ -f "$BAK/phoc.stock" ] || cp -a "$TAB" "$BAK/phoc.stock"
[ -f "$BAK/mobi.phosh.phoc.gschema.xml.stock" ] || cp -a "$SCHEMA_XML" "$BAK/mobi.phosh.phoc.gschema.xml.stock"
[ -f "$BAK/gschemas.compiled.stock" ] || cp -a "$SCHEMA_BIN" "$BAK/gschemas.compiled.stock"
say "stock_phoc_sha=$(sha256sum "$BAK/phoc.stock" | awk '{print $1}')"
say "stock_schema_sha=$(sha256sum "$BAK/mobi.phosh.phoc.gschema.xml.stock" "$BAK/gschemas.compiled.stock" | tr '\n' ' ')"

cp "$BASE/phoc" "$TAB.new" && chmod 0755 "$TAB.new" && mv -f "$TAB.new" "$TAB"
cp "$BASE/schemas/mobi.phosh.phoc.gschema.xml" "$SCHEMA_XML"
glib-compile-schemas "$SCHEMA_DIR"
say "test_phoc_sha=$(sha256sum "$TAB" | awk '{print $1}')"
systemctl reset-failed greetd 2>/dev/null 2>/dev/null
systemctl restart greetd
i=0
while [ "$i" -lt 40 ]; do
  PH=$(ps -eo comm | grep -cx phoc); PHS=$(ps -eo comm | grep -cx phosh)
  [ "$PH" -ge 1 ] && [ "$PHS" -ge 1 ] && [ -S /run/user/1001/wayland-0 ] && break
  sleep 1; i=$((i + 1))
done
say "session_up waited=${i}s phoc=$PH phosh=$PHS failed=$(systemctl --failed --no-legend | wc -l)"
sleep 3
timeout -k 3 25 /usr/local/bin/elden-wake > "$BASE/stageA-wake.log" 2>&1
say "wake_rc=$?"
sleep 1
# real touch swipe-up to unlock lockscreen: logical (300,900)->(300,400), native = *3.199219
VS_W=1904 VS_H=3040 "$BASE/uinput-touch" swipe 960 2879 960 1280 20 > "$BASE/stageA-unlock.log" 2>&1
say "unlock_swipe_rc=$?"
sleep 2
setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  timeout -k 2 10 grim /tmp/navshotA.png > "$BASE/stageA-grim.log" 2>&1
say "grim_rc=$?"
ls -l /tmp/navshotA.png 2>&1
