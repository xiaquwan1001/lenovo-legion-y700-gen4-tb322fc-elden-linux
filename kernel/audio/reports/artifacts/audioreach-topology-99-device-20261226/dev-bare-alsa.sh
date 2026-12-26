#!/bin/sh
# art99 bare-ALSA playback test (POSIX sh, device-side; adapted from the aw88461
# v4 device-test.sh: same stop-pipewire → audio-alsa-init → aplay cold/hot →
# read-only amp register probe flow). Leaves the uid-1001 PipeWire stack
# restarted at the end and reports its state.
# Usage: sh /tmp/art99-bare-alsa.sh [tone.wav]
set -u

TONE=${1:-/tmp/art99-tone.wav}
I2C=/tmp/art99-i2c.py
INIT=/tmp/art99-audio-alsa-init.sh
BUS=9
AS_USER='setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus'

reads() {
	tag=$1
	for addr in 0x34 0x37; do
		echo "-- amp $addr ($tag)"
		python3 "$I2C" read "$BUS" "$addr" 0x00,0x01,0x04,0x06 2>&1
		echo "I2C_READ_RC=$?"
	done
}

stop_user_pipewire() {
	echo "=== STOP USER PIPEWIRE (free hw:0,0 for bare ALSA) ==="
	$AS_USER systemctl --user stop pipewire-pulse.socket pipewire-pulse.service wireplumber.service pipewire.socket pipewire.service 2>&1 || true
	sleep 1
	for comm in wireplumber pipewire pipewire-pulse; do
		for pid in $(ps -eo pid,comm | awk -v c="$comm" '$2 == c {print $1}'); do
			echo "KILL_${comm}_PID=$pid"
			kill "$pid" 2>/dev/null || true
		done
	done
	sleep 1
	echo "PW_LEFT wireplumber=$(ps -eo comm | grep -cx wireplumber) pipewire=$(ps -eo comm | grep -cx pipewire) pipewire-pulse=$(ps -eo comm | grep -cx pipewire-pulse)"
	echo "PCM_STATUS=$(sed -n '1,4p' /proc/asound/card0/pcm0p/sub0/status 2>/dev/null | tr '\n' ' ')"
}

start_user_pipewire() {
	echo "=== START USER PIPEWIRE ==="
	$AS_USER systemctl --user start pipewire.socket pipewire.service wireplumber.service pipewire-pulse.socket pipewire-pulse.service 2>&1 || true
	sleep 3
	for s in pipewire pipewire.socket pipewire-pulse pipewire-pulse.socket wireplumber wireplumber-alsa-selfheal; do
		echo "unit_$s=$($AS_USER systemctl --user is-active "$s" 2>&1 | head -1)"
	done
	echo "PW_AFTER wireplumber=$(ps -eo comm | grep -cx wireplumber) pipewire=$(ps -eo comm | grep -cx pipewire) pipewire-pulse=$(ps -eo comm | grep -cx pipewire-pulse)"
}

play_once() {
	tag=$1
	log="/tmp/art99-aplay-$tag.log"
	rm -f "$log"
	aplay -D hw:0,0 "$TONE" >"$log" 2>&1 &
	pid=$!
	sleep 0.7
	echo "=== REG DURING $tag ==="
	reads "during-$tag"
	wait "$pid"
	rc=$?
	echo "APLAY_${tag}_RC=$rc"
	cat "$log"
	sleep 0.3
	echo "=== REG AFTER $tag ==="
	reads "after-$tag"
}

echo "=== META bare-alsa ==="
date -u +%FT%TZ
echo "UTS_RELEASE=$(uname -r)"
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "TPL_SHA=$(sha256sum /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin)"
echo "CMDLINE_TONEFILE=$(stat -c '%s bytes' "$TONE" 2>&1)"
echo "=== SOUND CARD ==="
cat /proc/asound/cards 2>&1 || true

echo "=== REG BEFORE ==="
reads before

stop_user_pipewire

echo "=== AUDIO ALSA INIT ==="
sh "$INIT" playback
echo "AUDIO_INIT_RC=$?"

echo "=== MIXER VALUES ==="
for n in 'SECONDARY_MI2S_RX Audio Mixer MultiMedia1' 'Left PCM Playback Volume' 'Right PCM Playback Volume'; do
	echo "control[$n]: $(amixer -c 0 sget name="$n" 2>&1 | tail -2 | tr '\n' ' ')"
done

play_once cold
sleep 1
play_once hot

echo "=== REG FINAL ==="
reads final

echo "=== RESIDUAL ==="
echo "APLAY_LEFT=$(ps -eo comm | grep -cx aplay)"
start_user_pipewire
echo "TEST_DONE=1"
