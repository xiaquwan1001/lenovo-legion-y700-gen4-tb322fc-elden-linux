#!/bin/sh
# Live-session real-touchscreen test for wp_navigation_intent_v1 on the tablet.
# Temporarily swaps /usr/bin/phoc for the aarch64 nav-v2 build, restarts greetd,
# runs nav-toy-gtk inside the live phosh session, injects real touch events via
# uinput-touch (left/right edge swipes), then ALWAYS restores the stock phoc.
# Runs entirely under /tmp/navtest-intent (except the backed-up/restored /usr/bin/phoc).
set -u
BASE=/tmp/navtest-intent
RUN=$BASE/run-live
BAK=/root/bak-navintent-20261219
TAB=/usr/bin/phoc
STOCK_SHA=0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882
RESTORED=0
say() { echo "$*"; }

SCHEMA_DIR=/usr/share/glib-2.0/schemas
SCHEMA_XML=$SCHEMA_DIR/mobi.phosh.phoc.gschema.xml
SCHEMA_BIN=$SCHEMA_DIR/gschemas.compiled

restore() {
  [ "$RESTORED" = 1 ] && return 0
  RESTORED=1
  say "== restore: put stock phoc + stock schema back + restart greetd"
  cp -a "$BAK/phoc.stock" "$TAB.new" && chmod 0755 "$TAB.new" && mv -f "$TAB.new" "$TAB"
  [ -f "$BAK/mobi.phosh.phoc.gschema.xml.stock" ] && cp -a "$BAK/mobi.phosh.phoc.gschema.xml.stock" "$SCHEMA_XML"
  [ -f "$BAK/gschemas.compiled.stock" ] && cp -a "$BAK/gschemas.compiled.stock" "$SCHEMA_BIN"
  systemctl reset-failed greetd 2>/dev/null
  systemctl restart greetd
  sleep 12
  say "restored_sha=$(sha256sum "$TAB" | awk '{print $1}')"
  say "restored_schema=$(sha256sum "$SCHEMA_XML" "$SCHEMA_BIN" | tr '\n' ' ')"
  say "after_restore failed=$(systemctl --failed --no-legend | wc -l) phoc=$(ps -eo comm | grep -cx phoc) phosh=$(ps -eo comm | grep -cx phosh) wayland=$(ls /run/user/1001/wayland-0 2>/dev/null)"
  say "uname=$(uname -r)"
}
trap 'restore' EXIT INT TERM

mkdir -p "$BAK" "$RUN"
chmod 700 "$RUN"
# 1) backup stock phoc (idempotent) and verify sha
[ -f "$BAK/phoc.stock" ] || cp -a "$TAB" "$BAK/phoc.stock"
BSHA=$(sha256sum "$BAK/phoc.stock" | awk '{print $1}')
say "backup=$BAK/phoc.stock sha=$BSHA expected=$STOCK_SHA"
[ "$BSHA" = "$STOCK_SHA" ] || { say "BACKUP_MISMATCH"; exit 1; }

# 1b) backup stock schema files (phoc build expects newer phoc schema key hide-cursor-timeout)
[ -f "$BAK/mobi.phosh.phoc.gschema.xml.stock" ] || cp -a "$SCHEMA_XML" "$BAK/mobi.phosh.phoc.gschema.xml.stock"
[ -f "$BAK/gschemas.compiled.stock" ] || cp -a "$SCHEMA_BIN" "$BAK/gschemas.compiled.stock"
say "schema_backup=$(sha256sum "$BAK/mobi.phosh.phoc.gschema.xml.stock" "$BAK/gschemas.compiled.stock" | tr '\n' ' ')"

# 2) swap in the test phoc + its schema (newer phoc schema adds hide-cursor-timeout; extra key only)
cp "$BASE/phoc" "$TAB.new" && chmod 0755 "$TAB.new" && mv -f "$TAB.new" "$TAB"
cp "$BASE/schemas/mobi.phosh.phoc.gschema.xml" "$SCHEMA_XML"
glib-compile-schemas "$SCHEMA_DIR"
say "test_sha=$(sha256sum "$TAB" | awk '{print $1}')"
say "strings_nav=$(strings "$TAB" | grep -c wp_navigation_intent_manager_v1)"
say "schema_keys=$(gsettings list-keys mobi.phosh.phoc | tr '\n' ',')"
systemctl reset-failed greetd 2>/dev/null
systemctl restart greetd

# 3) wait for phoc + phosh + wayland socket
i=0
while [ "$i" -lt 45 ]; do
  PH=$(ps -eo comm | grep -cx phoc)
  PHS=$(ps -eo comm | grep -cx phosh)
  [ "$PH" -ge 1 ] && [ "$PHS" -ge 1 ] && [ -S /run/user/1001/wayland-0 ] && break
  sleep 1
  i=$((i + 1))
done
say "after_start waited=${i}s phoc=$PH phosh=$PHS failed=$(systemctl --failed --no-legend | wc -l)"
if [ "$PH" -lt 1 ] || [ "$PHS" -lt 1 ]; then
  say "SESSION_START_FAILED"
  say "journal=$(journalctl -b -n 15 -u greetd --no-pager 2>&1 | tr '\n' '|')"
  exit 1
fi
sleep 3
say "wlr_randr=$(setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr 2>&1 | grep -E 'Enabled:|Scale:|Transform:|current' | tr '\n' ' ')"
timeout -k 3 25 /usr/local/bin/elden-wake > "$RUN/wake.log" 2>&1
say "wake_rc=$?"

# 4) launch toy inside the live session (as user 1001)
chown 1001:1001 "$RUN" 2>/dev/null
setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
  WAYLAND_DEBUG=1 GSETTINGS_BACKEND=memory \
  "$BASE/nav-toy-gtk" > "$RUN/toy.log" 2>&1 &
TOY=$!
sleep 5
if kill -0 "$TOY" 2>/dev/null; then say "toy_alive=yes"; else say "toy_alive=no"; fi

# 5) real touchscreen events via uinput: focus tap + edge swipes
# geometry: mode 1904x3040, Transform normal, Scale 3.199219 => native = logical*scale
export VS_W=1904 VS_H=3040
# focus tap at logical (300,400) -> native (960,1280)
"$BASE/uinput-touch" tap 960 1280 > "$RUN/utap.log" 2>&1
say "tap_rc=$?"
sleep 2
# nav-only edge zone: x=20 logical (native 64) is inside nav edge (<32) but outside
# the pre-existing PhocGestureEdgeSwipe edge band (<=16)
"$BASE/uinput-touch" swipe 64 1520 1280 1520 20 > "$RUN/uswipe1.log" 2>&1
say "swipe1_left_navonly_rc=$?"
sleep 2
# right edge nav-only: x=575 logical (native 1840), 20.1 logical px from right edge
"$BASE/uinput-touch" swipe 1840 1520 640 1520 20 > "$RUN/uswipe2.log" 2>&1
say "swipe2_right_navonly_rc=$?"
sleep 2
"$BASE/uinput-touch" swipe 64 1520 1280 1520 20 > "$RUN/uswipe3.log" 2>&1
say "swipe3_left_navonly_rc=$?"
sleep 2
# conflict case: x=8 logical (native 26) is inside both nav edge (<32) and edge-swipe band (<=16)
"$BASE/uinput-touch" swipe 26 1520 1280 1520 20 > "$RUN/uswipe4.log" 2>&1
say "swipe4_left_edgeconflict_rc=$?"
sleep 2

# 6) stop toy, dump evidence
kill "$TOY" 2>/dev/null
wait "$TOY" 2>/dev/null
say "===TOYGT"
grep -E 'Message|intent|set_availability|get_navigation_intent|navigation_intent' "$RUN/toy.log" | head -80
say "===TOYLOGSIZE"
wc -c "$RUN/toy.log"
say "===PHOCPROC"
ps -eo pid,user,comm | grep -E 'phoc|phosh' | grep -v grep
say "===DONE_LIVE_TEST"
