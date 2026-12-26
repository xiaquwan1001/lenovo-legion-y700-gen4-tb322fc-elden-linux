#!/bin/sh
# art99 deploy — POSIX sh, device-side. Backs up the stock tplg (fixed path),
# then atomically installs the new tplg placed at /tmp/art99-Lenovo-Y700-Gen4-tplg.bin.
# Usage: sh /tmp/art99-deploy.sh
set -u

TPL=/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin
BACKUP_DIR=/root/art99-backup-20261226
BACKUP="$BACKUP_DIR/Lenovo-Y700-Gen4-tplg.bin.stock"
NEW=/tmp/art99-Lenovo-Y700-Gen4-tplg.bin
EXPECT_NEW=779a4465b8b6e6aa91c45fd1697417c7c46bd94be0ae98b2b9857c6eb68b6cda

echo "=== DEPLOY $(date -u +%FT%TZ) ==="
echo "STOCK_SHA_BEFORE=$(sha256sum "$TPL" 2>&1)"

mkdir -p "$BACKUP_DIR" || exit 1
cp -a "$TPL" "$BACKUP" || exit 1
echo "BACKUP_PATH=$BACKUP"
echo "BACKUP_SHA=$(sha256sum "$BACKUP" 2>&1)"
echo "BACKUP_SIZE=$(stat -c %s "$BACKUP" 2>&1)"

new_sha=$(sha256sum "$NEW" 2>/dev/null | awk '{print $1}')
echo "NEW_CANDIDATE_SHA=$new_sha"
if [ "$new_sha" != "$EXPECT_NEW" ]; then
	echo "DEPLOY_FAIL=staged-new-sha-mismatch"
	exit 3
fi
echo "NEW_CANDIDATE_SIZE=$(stat -c %s "$NEW" 2>&1)"

install -m 644 "$NEW" "$TPL.new" || exit 1
chown root:root "$TPL.new" 2>/dev/null || true
mv -f "$TPL.new" "$TPL" || exit 1

echo "TPL_SHA_AFTER=$(sha256sum "$TPL" 2>&1)"
echo "TPL_SIZE_AFTER=$(stat -c %s "$TPL" 2>&1)"
echo "TPL_STAT_AFTER=$(stat -c '%a %U:%G %y' "$TPL" 2>&1)"
ls -la /lib/firmware/qcom/sm8750/ 2>&1
after_sha=$(sha256sum "$TPL" | awk '{print $1}')
if [ "$after_sha" = "$EXPECT_NEW" ]; then echo "DEPLOY_RC=0"; else echo "DEPLOY_RC=1"; exit 1; fi
