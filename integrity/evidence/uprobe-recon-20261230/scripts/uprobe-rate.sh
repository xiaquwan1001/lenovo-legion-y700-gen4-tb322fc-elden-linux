#!/bin/sh
# uprobe-rate.sh — measure idle event rate for libc getenv/property uprobes (2s)
set -u
T=/sys/kernel/tracing
LIBC=/proc/4209/root/apex/com.android.runtime/lib64/bionic/libc.so
B0=$(cat "$T/buffer_size_kb" | awk '{print $1}')
T0=$(cat "$T/tracing_on" 2>/dev/null || echo 1)
cleanup() {
  for e in r_getenv r_pget r_pfind; do echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true; done
  echo 0 > "$T/tracing_on" 2>/dev/null || true
  echo > "$T/uprobe_events" 2>/dev/null || true
  echo > "$T/trace" 2>/dev/null || true
  echo "$B0" > "$T/buffer_size_kb" 2>/dev/null || true
  echo "$T0" > "$T/tracing_on" 2>/dev/null || true
}
trap cleanup EXIT INT TERM
echo 0 > "$T/tracing_on"
echo > "$T/trace"
echo 16384 > "$T/buffer_size_kb"
echo > "$T/uprobe_events"
printf '%s\n' "p:r_getenv $LIBC:0x83280 key=+0(%x0):string" >> "$T/uprobe_events"
printf '%s\n' "p:r_pget $LIBC:0x9e290 key=+0(%x0):string" >> "$T/uprobe_events"
printf '%s\n' "p:r_pfind $LIBC:0x9e230 key=+0(%x0):string" >> "$T/uprobe_events"
for e in r_getenv r_pget r_pfind; do echo 1 > "$T/events/uprobes/$e/enable"; done
echo 1 > "$T/tracing_on"
sleep 2
echo 0 > "$T/tracing_on"
echo "idle_2s_lines=$(wc -l < "$T/trace") getenv=$(grep -ac 'r_getenv:' "$T/trace") pget=$(grep -ac 'r_pget:' "$T/trace") pfind=$(grep -ac 'r_pfind:' "$T/trace")"
echo "overrun=$(grep -a 'overwritten' "$T/trace" | head -1)"
echo "--- top pget keys ---"
grep -a 'r_pget:' "$T/trace" | sed 's/.*key="\([^"]*\)".*/\1/' | sort | uniq -c | sort -rn | head -15
cleanup
trap - EXIT INT TERM
echo "after buf=$(cat "$T/buffer_size_kb") on=$(cat "$T/tracing_on") uprobe=$(wc -c < "$T/uprobe_events")"
