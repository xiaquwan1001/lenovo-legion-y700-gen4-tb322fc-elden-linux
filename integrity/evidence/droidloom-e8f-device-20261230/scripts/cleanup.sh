#!/bin/sh
# Clean tablet /tmp task files (results/materials dirs) and read back (tablet host side, root).
# NOTE: /tmp/droidloom-e8f-scripts is removed by the caller AFTER this script's own cleanup
# (avoid deleting the script while sh is still reading it).
set -u
echo "=== cleanup $(date -u +%FT%TZ) ==="
rm -rf /tmp/droidloom-e8f-window /tmp/droidloom-e8f-mat /tmp/droidloom-e8f-results.tar.gz
echo "rm_rc=$?"
sleep 1
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "TMP_E8F_REMAINING=$(ls -d /tmp/droidloom-e8f* 2>/dev/null | wc -l)"
ls -ld /tmp/droidloom-e8f* 2>&1
echo "=== cleanup end $(date -u +%FT%TZ) ==="
