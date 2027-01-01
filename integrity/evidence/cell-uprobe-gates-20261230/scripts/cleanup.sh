#!/bin/sh
# Clean tablet /tmp task files (window/mat/results tar) and read back.
# NOTE: /tmp/droidloom-e8f-uprobe-scripts is removed by the caller AFTER this script's own
# cleanup (avoid deleting the script while sh is still reading it).
set -u
echo "=== cleanup $(date -u +%FT%TZ) ==="
rm -rf /tmp/droidloom-gates-window /tmp/droidloom-gates-mat /tmp/droidloom-gates-results.tar.gz
echo "rm_rc=$?"
sleep 1
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "TMP_REMAINING=$(ls -d /tmp/droidloom-gates* 2>/dev/null | wc -l)"
ls -ld /tmp/droidloom-gates* 2>&1
echo "=== cleanup end $(date -u +%FT%TZ) ==="
