#!/bin/bash
# User-level native ARM64 Steam launcher (nested weston + Xwayland; legacy reference).
# See docs/STEAM-PROTON.md: phoc has no Xwayland; nested weston blocks OSK and crashes on rotation.
# The verified workaround is standalone Xwayland on the host compositor.
set -u
SECS=${1:-150}
STEAM="$HOME/.local/share/Steam"
RT=/tmp/g3-steam-user/rt
LOG=/tmp/g3-steam-user
FEED=${FEED:-$HOME/g3-steam/work/feed}
mkdir -p "$RT" "$LOG"
chmod 700 "$RT"

for p in steam steamwebhelper steamerrorreporter weston Xwayland; do
	pkill -9 -x "$p" 2>/dev/null || true
done
sleep 1

export XDG_RUNTIME_DIR=$RT WAYLAND_DISPLAY=/run/user/$(id -u)/wayland-0
weston --backend=wayland --socket=wl-g3 --xwayland \
	--width=1280 --height=800 --idle-time=0 \
	>"$LOG/weston.log" 2>&1 &
WESTON=$!
for i in $(seq 1 60); do
	[ -S "$RT/wl-g3" ] && [ -S "$RT/.X11-unix/X0" ] && break
	sleep 0.25
done
echo "weston pid=$WESTON socket=$(ls $RT | tr '\n' ' ')"
export DISPLAY=:0

# local package feed
pgrep -f "http.server 8080" >/dev/null || {
	nohup python3 -m http.server 8080 --bind 127.0.0.1 --directory "$FEED" \
		>"$LOG/feed.log" 2>&1 &
	for i in $(seq 1 40); do
		curl -fsS -o /dev/null http://127.0.0.1:8080/ 2>/dev/null && break
		sleep 0.25
	done
}

export LD_LIBRARY_PATH="$STEAM/steamrtarm64:$STEAM/lib/aarch64-linux-gnu"
export STEAM_RUNTIME=0
: > "$LOG/steam.stdout"; : > "$LOG/steam.stderr"
timeout -k 10 "$SECS" "$STEAM/steamrtarm64/steam" \
	-overridepackageurl http://127.0.0.1:8080 \
	-noreactlog -console \
	>"$LOG/steam.stdout" 2>"$LOG/steam.stderr" &
SPID=$!
echo "steam pid=$SPID start=$(date -u +%FT%TZ)"
for t in 15 30 60 90; do
	sleep $((t == 15 ? 15 : (t == 30 ? 15 : 30)))
	echo "-- t=$t"
	pgrep -c -x steam; pgrep -c -x steamwebhelper
	xdotool search --name "" getwindowname %@ 2>/dev/null | grep -v '^$' | head -10
done
wait $SPID
echo "steam rc=$? at $(date -u +%FT%TZ)"
pgrep -af steam | head -10
xwininfo -root -tree > "$LOG/xwininfo.txt" 2>&1
pkill -x steamwebhelper 2>/dev/null || true
pkill -x weston 2>/dev/null || true
