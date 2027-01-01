#!/bin/sh
# Clean tablet /tmp task files (results/scripts dirs) and read back (tablet host side, root).
# NOTE: /tmp/e1e2-scripts is removed by the caller AFTER this script's own cleanup (avoid
# deleting the script while sh is still reading it).
set -u
echo "=== cleanup $(date -u +%FT%TZ) ==="
rm -rf /tmp/e1e2-20261228 /tmp/e1e2-results.tar.gz /tmp/droidloom-e1e2
echo "rm_rc=$?"
sleep 1
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "=== cleanup end $(date -u +%FT%TZ) ==="
