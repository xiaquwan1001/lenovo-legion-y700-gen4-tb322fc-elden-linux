#!/bin/sh
# uprobe-selftest2.sh — test interposer symbol uprobes (no fetch fields)
set -u
T=/sys/kernel/tracing
INTER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so
ADB="adb -s 10.177.0.2:5555"

B0=$(cat "$T/buffer_size_kb" | awk '{print $1}')
T0=$(cat "$T/tracing_on" 2>/dev/null || echo 1)
K0=$(wc -c < "$T/kprobe_events" 2>/dev/null || echo 0)
U0=$(wc -c < "$T/uprobe_events" 2>/dev/null || echo 0)
echo "before buf=$B0 on=$T0 kprobe=$K0 uprobe=$U0"

cleanup() {
  for e in u_en u_enf u_con u_pid u_pgc u_gfc; do
    echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true
  done
  echo 0 > "$T/tracing_on" 2>/dev/null || true
  echo > "$T/uprobe_events" 2>/dev/null || true
  echo > "$T/trace" 2>/dev/null || true
  echo "$B0" > "$T/buffer_size_kb" 2>/dev/null || true
  echo "$T0" > "$T/tracing_on" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

echo 0 > "$T/tracing_on"
echo > "$T/trace"
echo 2048 > "$T/buffer_size_kb"
echo > "$T/uprobe_events"

add() {
  if ! printf '%s\n' "$1" >> "$T/uprobe_events" 2>/tmp/up-err.txt; then
    echo "ADD_FAIL: $1 :: $(cat /tmp/up-err.txt 2>/dev/null)"
  else
    echo "ADD_OK: $1"
  fi
}
add "p:u_en $INTER:0x4014"
add "p:u_enf $INTER:0x401c"
add "p:u_con $INTER:0x402c"
add "p:u_pid $INTER:0x40ac"
add "p:u_pgc $INTER:0x412c"
add "p:u_gfc $INTER:0x402c"
echo "--- uprobe_events ---"
cat "$T/uprobe_events"
for e in u_en u_enf u_con u_pid u_pgc u_gfc; do
  echo 1 > "$T/events/uprobes/$e/enable" 2>/dev/null || echo "ENABLE_FAIL $e"
done
echo 1 > "$T/tracing_on"
echo "--- trigger ---"
$ADB shell 'getenforce; ls -Z / | head -2; id' 2>&1
sleep 0.4
echo "--- interposer events in trace ---"
grep -aE 'u_(en|enf|con|pid|pgc|gfc):' "$T/trace" | head -40
echo "total_trace_lines=$(wc -l < "$T/trace") interposer_lines=$(grep -acE 'u_(en|enf|con|pid|pgc|gfc):' "$T/trace")"
# trigger via shell own process too: the ssh shell is host-side not cell; so app/adb only
rm -f /tmp/up-err.txt
cleanup
trap - EXIT INT TERM
echo "after buf=$(cat "$T/buffer_size_kb") on=$(cat "$T/tracing_on") kprobe=$(wc -c < "$T/kprobe_events") uprobe=$(wc -c < "$T/uprobe_events")"
