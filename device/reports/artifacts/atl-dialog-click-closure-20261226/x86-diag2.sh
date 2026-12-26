#!/usr/bin/env bash
# x86-diag2.sh — scan click positions / try 3 injection channels (xdotool XTEST, sway cursor, wlrctl).
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
OUT="$REPO_ROOT/device/out/atl-dialog-click-closure-20261226/x86-diag2"
PREFIX="$REPO_ROOT/device/out/atl-webview-dialogs-20261222-x86/prefix"
APK="$REPO_ROOT/device/out/atl-webview-dialogs-real-apk-20261222/apk/org.asafonov.accelerace_12.apk"
PROFILE=lob-remake
VSRUN="/tmp/vscreen/$PROFILE/run"

rm -rf "$OUT"; mkdir -p "$OUT/shots"

env ATL_PREFIX="$PREFIX" ATL_P2_OUT="$OUT" \
    WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
    timeout -k 10 170 bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run -t 140 -p "$PROFILE" "$APK" \
    > "$OUT/sandbox.out" 2>&1 &
SAND=$!

LOGF=""
for i in $(seq 1 120); do
    LOGF="$(find "$OUT" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
    if [ -n "$LOGF" ] && grep -aq 'showing the Dialog' "$LOGF" 2>/dev/null; then echo "[diag2] dialog up after ${i}s"; break; fi
    sleep 1
done
[ -n "$LOGF" ] && grep -aq 'showing the Dialog' "$LOGF" || { echo "[diag2] no dialog"; exit 2; }

SOCK="$(ls -t "$VSRUN"/sway-ipc.*.sock | head -1)"
echo "[diag2] SWAYSOCK=$SOCK"
vx() { SWAYSOCK="$SOCK" vscreen exec "$PROFILE" -- sh -c "$1"; }
ndis() { python3 -c "
d=open('$LOGF','rb').read().replace(b'\x00',b'')
print(d.count(b'dismissing the Dialog'))"; }

echo "=== A) xdotool absolute click scan over the dialog window (1206,683 148x74)"
for y in 8 16 24 30 38 46 54 62 70; do
  for x in 20 50 74 100 130; do
    vx "xdotool mousemove $((1206+x)) $((683+y)); sleep 0.05; xdotool click 1" >/dev/null 2>&1
    sleep 0.6
    n=$(ndis)
    echo "  click rel=($x,$y) dismissing=$n"
    if [ "$n" -gt 0 ]; then echo "  HIT via xdotool at $x,$y"; break 2; fi
  done
done

if [ "$(ndis)" -eq 0 ]; then
  echo "=== B) sway seat cursor set + press"
  vx "swaymsg seat seat0 cursor set 1280 713; sleep 0.2; swaymsg seat seat0 cursor press button1; sleep 0.15; swaymsg seat seat0 cursor release button1" 2>&1 | tee "$OUT/swaymsg.txt"
  sleep 1.5; echo "  dismissing=$(ndis)"
fi
if [ "$(ndis)" -eq 0 ]; then
  echo "=== C) wlrctl pointer"
  vx "wlrctl pointer move 1280 713; sleep 0.2; wlrctl pointer click left" 2>&1 | tee "$OUT/wlrctl.txt"
  sleep 1.5; echo "  dismissing=$(ndis)"
fi

echo "=== log dialog lines"
python3 -c "
d=open('$LOGF','rb').read().replace(b'\x00',b'')
for i,l in enumerate(d.split(b'\n'),1):
    if b'dismiss' in l or b'showing the Dialog' in l or b'making an Alert' in l or b'timed out' in l: print(i, l[:120])
"
WS="$(ls "$VSRUN"/wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
XDG_RUNTIME_DIR="$VSRUN" WAYLAND_DISPLAY="$(basename "$WS")" timeout -k 5 15 grim "$OUT/shots/after.png" >/dev/null 2>&1 || true
sleep 1
kill $SAND 2>/dev/null; wait $SAND 2>/dev/null
echo "[diag2] done"
