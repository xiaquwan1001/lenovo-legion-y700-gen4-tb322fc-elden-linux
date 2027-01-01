#!/bin/sh
# Backup all /usr/bin/droidloom* before any write (PITFALLS #913).
# usage: sh backup.sh <BACKUP_DIR>
set -u
B=${1:?backup dir required}
mkdir -p "$B" || exit 1
cp -a /usr/bin/droidloom* "$B"/ || exit 1
sha256sum /usr/bin/droidloom* > "$B/SHA256SUMS.before" 2>&1
sha256sum /etc/droidloom/cell.json > "$B/cell.json.sha256" 2>&1
echo "backup_dir=$B"
echo "backup_entries=$(ls "$B" | wc -l)"
echo "backup_zero_byte=$(find "$B" -maxdepth 1 -name 'droidloom*' -size 0 | wc -l)"
echo "--- sha256sum -c SHA256SUMS.before ---"
( cd "$B" && sha256sum -c SHA256SUMS.before ) 2>&1
echo "sha_check_rc=$?"
echo "--- SHA256SUMS.before ---"
cat "$B/SHA256SUMS.before"
echo "cell_json_sha=$(cut -d' ' -f1 "$B/cell.json.sha256")"
echo "backup_file_count=$(find "$B" -maxdepth 1 -name 'droidloom*' -type f | wc -l)"
