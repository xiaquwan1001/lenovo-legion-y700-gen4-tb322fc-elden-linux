#!/bin/sh
# uprobe-selftest.sh — temporary tracefs probe placement test (read-only wrt config)
# Defines uprobes on cell bionic libc + droidloom selinux_compat interposer,
# triggers via adb shell, dumps trace, then restores tracefs.
set -u
T=/sys/kernel/tracing
CELL=/proc/4209/root
LIBC=$CELL/apex/com.android.runtime/lib64/bionic/libc.so
INTER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so
ADB="adb -s 10.177.0.2:5555"

echo "boot=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
B0=$(cat "$T/buffer_size_kb" | awk '{print $1}')
T0=$(cat "$T/tracing_on" 2>/dev/null || echo 1)
K0=$(wc -c < "$T/kprobe_events" 2>/dev/null || echo 0)
U0=$(wc -c < "$T/uprobe_events" 2>/dev/null || echo 0)
echo "before buf=$B0 on=$T0 kprobe=$K0 uprobe=$U0"
echo "libc_inode=$(stat -c %i "$LIBC" 2>&1) inter_inode=$(stat -c %i "$INTER" 2>&1)"

cleanup() {
  for e in u_getenv u_pget u_pfind u_pread u_selin_en u_selin_enf u_selin_con u_selin_pid; do
    echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true
  done
  echo 0 > "$T/tracing_on" 2>/dev/null || true
  echo > "$T/uprobe_events" 2>/dev/null || true
  echo > "$T/kprobe_events" 2>/dev/null || true
  echo > "$T/trace" 2>/dev/null || true
  echo "$B0" > "$T/buffer_size_kb" 2>/dev/null || true
  echo "$T0" > "$T/tracing_on" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

echo 0 > "$T/tracing_on"
echo > "$T/trace"
echo 2048 > "$T/buffer_size_kb"
echo > "$T/uprobe_events"
{
  echo "p:u_getenv $LIBC:0x83280 key=+0(%x0):string"
  echo "p:u_pget $LIBC:0x9e290 key=+0(%x0):string"
  echo "p:u_pfind $LIBC:0x9e230 key=+0(%x0):string"
  echo "p:u_pread $LIBC:0x9e250 key=+0(%x0):string"
  echo "p:u_selin_en $INTER:0x4014 fn=is_selinux_enabled"
  echo "p:u_selin_enf $INTER:0x401c fn=security_getenforce"
  echo "p:u_selin_con $INTER:0x402c fn=getcon"
  echo "p:u_selin_pid $INTER:0x40ac fn=getpidcon"
} >> "$T/uprobe_events" 2>&1
echo "--- uprobe_events ---"
cat "$T/uprobe_events" 2>&1
for e in u_getenv u_pget u_pfind u_pread u_selin_en u_selin_enf u_selin_con u_selin_pid; do
  echo 1 > "$T/events/uprobes/$e/enable" 2>&1 || echo "ENABLE_FAIL $e"
done
echo 1 > "$T/tracing_on"

echo "--- trigger adb shell ---"
$ADB shell 'id; echo "PATH=$PATH"; getprop ro.build.fingerprint; which getenforce; getenforce 2>&1; ls -Z / 2>&1 | head -2' 2>&1
sleep 0.5

echo 0 > "$T/tracing_on"
echo "--- trace ---"
cat "$T/trace"
echo "--- trace lines: $(wc -l < "$T/trace") ---"
cleanup
trap - EXIT INT TERM
echo "after buf=$(cat "$T/buffer_size_kb") on=$(cat "$T/tracing_on") kprobe=$(wc -c < "$T/kprobe_events") uprobe=$(wc -c < "$T/uprobe_events")"
