#!/usr/bin/env bash
# x86-click-probe.sh — host (x86_64) feasibility probe for the ATL dialog click closure.
#
# Validates (before spending device time):
#   * the log signature of a real click on the Accelerrace JS-confirm dialog
#     (OK -> dismissing the Dialog x2 -> second "making an AlertDialog$Builder"/"showing the Dialog";
#      Cancel -> dismissing the Dialog x2, NO second dialog);
#   * the click harness mechanics (window geometry -> absolute XTEST click).
#
# usage: x86-click-probe.sh <ok|cancel|snap> [out-dir]
# Env:   CLICK_X / CLICK_Y  pointer position relative to the asafonov.org dialog window
#                           (defaults 20,24 = OK row; 20,58 = Cancel row)
#        ATL_X86_PREFIX     x86 ATL prefix (default: 2026-12-22 real-APK x86 prefix)
# Uses: vscreen (headless sway; profile lob-remake), grim, xdotool, bwrap via atl-sandbox.sh.
set -uo pipefail

ARM="${1:?usage: x86-click-probe.sh <ok|cancel|snap> [out-dir]}"
REPO_ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
OUT="${2:-$REPO_ROOT/device/out/atl-dialog-click-closure-20261226/x86-$ARM}"
PREFIX="${ATL_X86_PREFIX:-$REPO_ROOT/device/out/atl-webview-dialogs-20261222-x86/prefix}"
APK="$REPO_ROOT/device/out/atl-webview-dialogs-real-apk-20261222/apk/org.asafonov.accelerace_12.apk"
PROFILE=lob-remake
VSRUN="/tmp/vscreen/$PROFILE/run"

rm -rf "$OUT"; mkdir -p "$OUT/shots"
echo "[probe] arm=$ARM out=$OUT"

# no stale ATL windows: they would sit at the same coords and eat the click
stale="$(vscreen exec "$PROFILE" -- sh -c 'xdotool search --name "asafonov.org" 2>/dev/null | wc -l' 2>/dev/null || echo '?')"
echo "[probe] stale_asafonov_windows=$stale"
if [ "${stale:-0}" != "0" ]; then echo "[probe] ABORT: stale window(s) in profile $PROFILE"; exit 3; fi

env ATL_PREFIX="$PREFIX" ATL_P2_OUT="$OUT" \
    WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
    timeout -k 10 200 \
    bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run -t 150 -p "$PROFILE" "$APK" \
    > "$OUT/sandbox.out" 2>&1 &
SAND=$!

clean() { python3 - "$1" "$2" <<'PY'
import sys
with open(sys.argv[1],'rb') as f, open(sys.argv[2],'wb') as o:
    for raw in f:
        o.write(raw.replace(b'\x00', b''))
PY
}

LOGF=""; up_secs=0
for i in $(seq 1 130); do
    LOGF="$(find "$OUT" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
    if [ -n "$LOGF" ] && grep -aq 'showing the Dialog' "$LOGF" 2>/dev/null; then
        up_secs=$i; echo "[probe] dialog up after ${i}s"; cp "$LOGF" "$OUT/atl-at-dialog.log"; break
    fi
    sleep 1
done
if [ -z "$LOGF" ] || ! grep -aq 'showing the Dialog' "$LOGF" 2>/dev/null; then
    echo "[probe] FAIL: dialog never shown"; kill $SAND 2>/dev/null; exit 2
fi

WS="$(ls "$VSRUN"/wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
grimshot() { [ -n "$WS" ] || return 0
    XDG_RUNTIME_DIR="$VSRUN" WAYLAND_DISPLAY="$(basename "$WS")" timeout -k 5 15 grim "$1" >/dev/null 2>&1 || true; }
grimshot "$OUT/shots/dialog.png"

vscreen exec "$PROFILE" -- sh -c '
    for name in "asafonov.org" "Accelerrace"; do
        echo "== search $name"
        for w in $(xdotool search --name "^$name\$" 2>/dev/null); do
            echo "win=$w geo=$(xdotool getwindowgeometry --shell "$w" 2>/dev/null | tr "\n" " ")"
        done
    done
' > "$OUT/windows.txt" 2>&1
cat "$OUT/windows.txt"

if [ "$ARM" = snap ]; then
    kill $SAND 2>/dev/null; wait $SAND 2>/dev/null
else
    if [ "$ARM" = ok ]; then RX="${CLICK_X:-20}"; RY="${CLICK_Y:-24}"; else RX="${CLICK_X:-20}"; RY="${CLICK_Y:-58}"; fi
    vscreen exec "$PROFILE" -- sh -c "
        w=\$(xdotool search --name '^asafonov.org\$' | tail -1)
        geo=\$(xdotool getwindowgeometry --shell \"\$w\")
        X=\$(echo \"\$geo\" | sed -n 's/^X=//p'); Y=\$(echo \"\$geo\" | sed -n 's/^Y=//p')
        echo \"click win=\$w abs=\$((X+$RX)),\$((Y+$RY)) rel=$RX,$RY\"
        xdotool mousemove \$((X+$RX)) \$((Y+$RY))
        sleep 0.2
        xdotool click 1
    " > "$OUT/click.txt" 2>&1
    cat "$OUT/click.txt"
    sleep 4
    grimshot "$OUT/shots/after-click.png"
    t0=$(date +%s); second=no
    ndis=$(grep -ac 'dismissing the Dialog' "$LOGF" 2>/dev/null || true)
    for i in $(seq 1 30); do
        sleep 1
        n=$(grep -ac 'showing the Dialog' "$LOGF" 2>/dev/null || true)
        if [ "${n:-0}" -ge 2 ]; then second="yes@+$(( $(date +%s) - t0 + 4 ))s"; break; fi
    done
    echo "dismissing_after_click=$ndis" | tee "$OUT/second.txt"
    echo "second_dialog=$second" | tee -a "$OUT/second.txt"
    sleep 2
    kill $SAND 2>/dev/null; wait $SAND 2>/dev/null
fi

CL="$OUT/atl-clean.log"
clean "$LOGF" "$CL"
{
  echo "arm=$ARM"
  echo "dialog_up_after_secs=$up_secs"
  echo "--- counts (clean log)"
  for pat in 'showing the Dialog' 'making an AlertDialog$Builder' 'setOnDismissListener' 'dismissing the Dialog' \
             'timed out waiting for the JsResult' 'NoSuchMethodError' 'JNI DETECTED ERROR' 'Fatal signal' 'SIGABRT' 'SIGSEGV'; do
    printf '  %-45s %s\n' "$pat" "$(grep -cF -- "$pat" "$CL" 2>/dev/null || true)"
  done
  echo "--- timeline (grep -n)"
  grep -nF -e 'showing the Dialog' -e 'dismissing the Dialog' -e 'making an AlertDialog$Builder' -e 'setOnDismissListener' "$CL" 2>/dev/null
} > "$OUT/summary.txt"
cat "$OUT/summary.txt"
