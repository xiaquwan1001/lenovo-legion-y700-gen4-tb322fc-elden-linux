#!/bin/sh
# ack-seq.sh <tag> <gap_seconds> <transform...> — rotate DSI-1 through the list,
# then dump the journal window (all units, short-precise) to /tmp/ack-data/<tag>/journal.txt
# POSIX sh; run from /tmp on device.
tag=${1:?tag}; gap=${2:?gap}; shift 2
U=xuqianhui1001
UDIR=/run/user/1001
OUT=/tmp/ack-data/$tag
mkdir -p "$OUT"
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
start=$(date '+%s.%N')
echo "start_epoch=$start" > "$OUT/seq.log"
echo "start_date=$(date '+%F %T.%N')" >> "$OUT/seq.log"
i=0
for t in "$@"; do
    prev=$(runu wlr-randr 2>/dev/null | sed -n 's/^ *Transform: //p' | head -1)
    now=$(date '+%s.%N')
    runu wlr-randr --output DSI-1 --transform "$t" >"$OUT/rot-$i.err" 2>&1
    rc=$?
    echo "rot=$i prev=$prev to=$t rc=$rc t=$now" >> "$OUT/seq.log"
    i=$((i + 1))
    sleep "$gap"
done
end=$(date '+%s.%N')
echo "end_epoch=$end" >> "$OUT/seq.log"
echo "end_date=$(date '+%F %T.%N')" >> "$OUT/seq.log"
sleep 1
journalctl -b --no-pager -o short-precise --since "@$start" --until "@$end" > "$OUT/journal.txt" 2>&1
echo "journal_lines=$(wc -l < "$OUT/journal.txt")" >> "$OUT/seq.log"
echo "phoc_timeouts=$(grep -c 'Timeout (3000ms)' "$OUT/journal.txt")" >> "$OUT/seq.log"
echo "phoc_assertions=$(grep -ci assertion "$OUT/journal.txt")" >> "$OUT/seq.log"
echo "seq_done tag=$tag"
cat "$OUT/seq.log"
