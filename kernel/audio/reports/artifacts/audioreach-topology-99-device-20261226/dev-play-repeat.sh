#!/bin/sh
# art99 play-repeat — POSIX sh, device-side. Repeats bare-ALSA playback with
# `timeout -k` and, if a play hangs, dumps aplay wchan/state, the PCM status
# and the dmesg tail, then kills it. PipeWire must already be stopped.
# Usage: sh /tmp/art99-play-repeat.sh [n] [tagprefix]
set -u

N=${1:-4}
PFX=${2:-p}
i=0
while [ "$i" -lt "$N" ]; do
	i=$((i + 1))
	tag="$PFX$i"
	s=$(date +%s)
	timeout -k 5 15 aplay -D hw:0,0 /tmp/art99-tone.wav >"/tmp/art99-aplay-$tag.log" 2>&1 &
	tpid=$!
	j=0
	while kill -0 "$tpid" 2>/dev/null && [ "$j" -lt 20 ]; do sleep 1; j=$((j + 1)); done
	if kill -0 "$tpid" 2>/dev/null; then
		echo "HANG tag=$tag waited=${j}s"
		for p in $(ps -eo pid,comm | awk '$2 == "aplay" {print $1}'); do
			echo "aplay_pid=$p state=$(awk '/^State/{print $2,$3}' "/proc/$p/status" 2>/dev/null) wchan=$(cat "/proc/$p/wchan" 2>/dev/null)"
		done
		echo "pcm_status=$(sed -n '1,4p' /proc/asound/card0/pcm0p/sub0/status 2>&1 | tr '\n' ' ')"
		echo "dmesg_tail:"
		dmesg | tail -8
		kill -9 "$tpid" 2>/dev/null
		sleep 1
	else
		wait "$tpid"
		rc=$?
		e=$(date +%s)
		echo "OK tag=$tag rc=$rc secs=$((e - s))"
	fi
	sleep 1
done
echo "APLAY_LEFT=$(ps -eo comm | grep -cx aplay)"
echo "REPEAT_DONE=1"
