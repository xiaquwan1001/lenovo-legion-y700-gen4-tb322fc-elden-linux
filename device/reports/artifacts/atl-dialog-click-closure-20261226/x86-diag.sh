#!/usr/bin/env bash
# x86-diag.sh — diagnose why the xdotool/X11 click is not reaching the ATL AlertDialog on the host.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
OUT="$REPO_ROOT/device/out/atl-dialog-click-closure-20261226/x86-diag"
PREFIX="$REPO_ROOT/device/out/atl-webview-dialogs-20261222-x86/prefix"
APK="$REPO_ROOT/device/out/atl-webview-dialogs-real-apk-20261222/apk/org.asafonov.accelerace_12.apk"
PROFILE=lob-remake
VSRUN="/tmp/vscreen/$PROFILE/run"

rm -rf "$OUT"; mkdir -p "$OUT/shots"

# make sure no leftover ATL from a previous run
vscreen exec "$PROFILE" -- sh -c 'xdotool search --name "asafonov.org" 2>/dev/null | wc -l' > "$OUT/pre-windows.txt" 2>&1
cat "$OUT/pre-windows.txt"

env ATL_PREFIX="$PREFIX" ATL_P2_OUT="$OUT" \
    WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
    timeout -k 10 150 bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run -t 120 -p "$PROFILE" "$APK" \
    > "$OUT/sandbox.out" 2>&1 &
SAND=$!

LOGF=""
for i in $(seq 1 120); do
    LOGF="$(find "$OUT" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
    if [ -n "$LOGF" ] && grep -aq 'showing the Dialog' "$LOGF" 2>/dev/null; then echo "[diag] dialog up after ${i}s"; break; fi
    sleep 1
done
[ -n "$LOGF" ] && grep -aq 'showing the Dialog' "$LOGF" || { echo "[diag] no dialog"; exit 2; }

vx() { vscreen exec "$PROFILE" -- sh -c "$1"; }
echo "=== windows/z-order"; vx 'for w in $(xdotool search --name "asafonov.org"); do echo "win $w: $(xdotool getwindowgeometry --shell $w | tr "\n" " ")"; done; xdotool search --name "asafonov.org" | while read w; do echo "pid_of_win=$(xdotool getwindowpid $w 2>&1)"; done' | tee "$OUT/windows.txt"
echo "=== pointer loc before"; vx 'xdotool getmouselocation' | tee "$OUT/ptr.txt"
echo "=== active window / focus"; vx 'xdotool getactivewindow 2>&1; xdotool getwindowfocus 2>&1' | tee "$OUT/focus.txt"

WS="$(ls "$VSRUN"/wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
grimshot() { XDG_RUNTIME_DIR="$VSRUN" WAYLAND_DISPLAY="$(basename "$WS")" timeout -k 5 15 grim "$1" >/dev/null 2>&1 || true; }
grimshot "$OUT/shots/00-before.png"

echo "=== move pointer only"; vx 'xdotool mousemove 1206+74 683+30 2>&1 || true; xdotool mousemove 1280 713 2>&1; xdotool getmouselocation' | tee "$OUT/move.txt"
sleep 1; grimshot "$OUT/shots/01-hover.png"

echo "=== click 1 (abs 1280,713)"; vx 'xdotool mousemove 1280 713; sleep 0.3; xdotool mousedown 1; sleep 0.2; xdotool mouseup 1' | tee "$OUT/click.txt"
sleep 2
echo "--- log after click:"
grep -ac 'dismissing the Dialog' "$LOGF" || true
python3 -c "
d=open('$LOGF','rb').read().replace(b'\x00',b'')
for l in d.split(b'\n'):
    if b'dismiss' in l or b'showing the Dialog' in l: print(l[:120])
"
grimshot "$OUT/shots/02-after-click.png"
echo "=== xdotool version"; xdotool --version 2>&1
sleep 1
kill $SAND 2>/dev/null
wait $SAND 2>/dev/null
echo "[diag] done"
