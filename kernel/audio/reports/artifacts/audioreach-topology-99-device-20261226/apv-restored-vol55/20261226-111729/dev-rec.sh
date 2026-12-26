#!/bin/sh
# usage: apv-rec.sh <mon_id> <mic_id> <rate> <ms> <tone|-> <tag>
set -u
MON=$1
MIC=$2
RATE=$3
MS=$4
TONE=$5
TAG=$6
SEC=$(awk -v ms="$MS" 'BEGIN { printf "%.3f", ms / 1000 + 0.25 }')
rm -f /dev/shm/apv-$TAG-mic.raw /dev/shm/apv-$TAG-mon.raw
timeout -s INT "$SEC" pw-record --target "$MIC" --rate "$RATE" --channels 1 --format s16 /dev/shm/apv-$TAG-mic.raw >/dev/null 2>&1 &
timeout -s INT "$SEC" pw-record --target "$MON" --rate "$RATE" --channels 1 --format s16 /dev/shm/apv-$TAG-mon.raw >/dev/null 2>&1 &
if [ "$TONE" != "-" ]; then
	sleep 0.3
	timeout 8 pw-play --volume 1.0 "$TONE" >/dev/null 2>&1
	printf 'play_rc %s\n' "$?"
fi
wait
printf 'bytes mic=%s mon=%s\n' "$(stat -c%s /dev/shm/apv-$TAG-mic.raw 2>/dev/null || echo 0)" "$(stat -c%s /dev/shm/apv-$TAG-mon.raw 2>/dev/null || echo 0)"
rm -f /dev/shm/apv-$TAG-*.raw.tmp
