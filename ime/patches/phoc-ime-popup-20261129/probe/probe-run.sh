#!/bin/sh
# probe-run.sh — device-side runner for popup-probe (POSIX sh)
# usage: sh probe-run.sh <mode-args...>   e.g. sh probe-run.sh --popup
# env must already contain XDG_RUNTIME_DIR / WAYLAND_DISPLAY
BIN=/tmp/popup-probe
LOG=/tmp/popup-probe.$$.log
echo "== probe-run start $(date) mode=$* =="
WAYLAND_DEBUG=1 "$BIN" "$@" 2>&1 | tee "$LOG"
rc=$?
echo "== probe-run end rc=$rc log=$LOG =="
exit 0
