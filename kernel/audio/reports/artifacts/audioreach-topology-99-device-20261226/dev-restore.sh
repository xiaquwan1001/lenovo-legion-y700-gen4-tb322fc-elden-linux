#!/bin/sh
# art99 restore — POSIX sh, device-side. Restores the stock tplg from the backup
# written by dev-deploy.sh and verifies its sha256.
# Usage: sh /tmp/art99-restore.sh
set -u

TPL=/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin
BACKUP=/root/art99-backup-20261226/Lenovo-Y700-Gen4-tplg.bin.stock
EXPECT_STOCK=c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42

echo "=== RESTORE $(date -u +%FT%TZ) ==="
echo "TPL_SHA_BEFORE=$(sha256sum "$TPL" 2>&1)"
b_sha=$(sha256sum "$BACKUP" 2>/dev/null | awk '{print $1}')
echo "BACKUP_SHA=$b_sha"
if [ "$b_sha" != "$EXPECT_STOCK" ]; then
	echo "RESTORE_FAIL=backup-sha-mismatch"
	exit 3
fi
install -m 644 "$BACKUP" "$TPL.new" || exit 1
chown root:root "$TPL.new" 2>/dev/null || true
mv -f "$TPL.new" "$TPL" || exit 1
echo "TPL_SHA_AFTER=$(sha256sum "$TPL" 2>&1)"
echo "TPL_SIZE_AFTER=$(stat -c %s "$TPL" 2>&1)"
ls -la /lib/firmware/qcom/sm8750/ 2>&1
after_sha=$(sha256sum "$TPL" | awk '{print $1}')
if [ "$after_sha" = "$EXPECT_STOCK" ]; then echo "RESTORE_RC=0"; else echo "RESTORE_RC=1"; exit 1; fi
