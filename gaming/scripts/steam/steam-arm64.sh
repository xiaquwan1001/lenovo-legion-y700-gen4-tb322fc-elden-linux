#!/bin/bash
# Generic aarch64 Steam launcher for the phoc/phosh Wayland desktop.
# Legacy nested-weston route (2026-12-17/18 tablet bring-up): Steam UI needs X11,
# so start a nested weston (Wayland backend) with Xwayland and point Steam at it.
# Caveats & verified standalone-Xwayland workaround: see docs/STEAM-PROTON.md.
set -u
export XDG_RUNTIME_DIR=/run/user/$(id -u)
export WAYLAND_DISPLAY=wayland-0
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus

STEAM="$HOME/.local/share/Steam"
LOGDIR="$STEAM/logs"
LOG="$LOGDIR/launcher-gui.log"
mkdir -p "$LOGDIR"

if pgrep -x steam >/dev/null || pgrep -x steamwebhelper >/dev/null; then
    echo "Steam is already running" >> "$LOG"
    exit 0
fi

RT=/tmp/g3-steam-gui/rt
mkdir -p "$RT"
chmod 700 "$RT"

# Remove stale nested weston socket / X socket from a crashed run.
if ! pgrep -f "[w]eston --backend=wayland --socket=wl-g3" >/dev/null; then
    rm -f "$RT/wl-g3" "$RT/wl-g3.lock" "$RT/.X11-unix/X0" "$RT/.X11-unix/X1"
fi

XDG_RUNTIME_DIR=$RT WAYLAND_DISPLAY=/run/user/$(id -u)/wayland-0 \
    weston --backend=wayland --socket=wl-g3 --xwayland \
    --width=1280 --height=800 --idle-time=0 \
    >>"$LOG" 2>&1 &
WESTON=$!
cleanup() {
    kill "$WESTON" 2>/dev/null || true
}
trap cleanup EXIT

for i in $(seq 1 80); do
    [ -S "$RT/wl-g3" ] && break
    sleep 0.25
done
if [ ! -S "$RT/wl-g3" ]; then
    echo "$(date -u +%FT%TZ) nested weston failed to start" >> "$LOG"
    exit 1
fi
# Xwayland is started on demand when Steam connects to DISPLAY=:0.

export XDG_RUNTIME_DIR=$RT
export DISPLAY=:0
# phosh exports SDL_VIDEODRIVER=wayland; with XDG_RUNTIME_DIR now pointing at
# the nested compositor, force CEF/webhelper onto the X11 display.
export SDL_VIDEODRIVER=x11
unset DESKTOP_STARTUP_ID
unset WAYLAND_DISPLAY
export LD_LIBRARY_PATH="$STEAM/steamrtarm64:$STEAM/lib/aarch64-linux-gnu"
export STEAM_RUNTIME=0

echo "$(date -u +%FT%TZ) launching steam" >> "$LOG"
"$STEAM/steamrtarm64/steam" -noreactlog >>"$LOG" 2>&1
echo "$(date -u +%FT%TZ) steam exited rc=$?" >> "$LOG"
