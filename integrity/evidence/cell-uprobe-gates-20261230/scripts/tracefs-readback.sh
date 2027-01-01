#!/bin/sh
# Final read-only tracefs + state readback (tablet host side, root).
set -u
T=/sys/kernel/tracing
TARGET_USER=xuqianhui1001
RUN_UID=1001
echo "=== tracefs-readback $(date -u +%FT%TZ) ==="
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "buffer_size_kb=$(cat "$T/buffer_size_kb" 2>&1 | awk '{print $1}') tracing_on=$(cat "$T/tracing_on" 2>&1) kprobe_events_bytes=$(wc -c < "$T/kprobe_events" 2>&1) uprobe_events_bytes=$(wc -c < "$T/uprobe_events" 2>&1)"
echo "uprobe_dirs=$(ls "$T/events/uprobes" 2>/dev/null | wc -l) kprobe_dirs=$(ls "$T/events/kprobes" 2>/dev/null | wc -l) trace_bytes=$(wc -c < "$T/trace" 2>&1)"
echo "droidloomctl=$(timeout -k 5 20 runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus droidloomctl status 2>&1 | tr '\n' ' ')"
echo "--- /usr/bin/droidloom* shas ---"
sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland 2>&1
echo "cell_json_sha=$(sha256sum /etc/droidloom/cell.json 2>&1 | awk '{print $1}')"
echo "interposer=$(sha256sum /usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so 2>&1)"
echo "=== tracefs-readback end $(date -u +%FT%TZ) ==="
