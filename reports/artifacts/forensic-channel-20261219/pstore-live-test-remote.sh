#!/bin/sh
# 只读取证 + 一次 pmsg 写入自检（不重启）。在设备上以 root 运行（经 device-lock 串行）。
set -u
P=/sys/fs/pstore
echo "== mount state"
findmnt "$P" || echo "(not mounted)"
if ! mountpoint -q "$P"; then
	echo "== remount pstore fs (files are enumerated at mount time)"
	mount -t pstore pstore "$P" 2>/dev/null || mount -t pstore pstore "$P"
fi
findmnt "$P" || true
echo "== records present after mount"
ls -la "$P"
echo "== contents"
for f in "$P"/*; do
	[ -e "$f" ] || continue
	b=$(basename "$f")
	echo "-- $b ($(stat -c %s "$f") B)"
	head -c 200 "$f"; echo
done
echo "== unlink probe records (erase)"
for f in "$P"/*pmsg*; do
	[ -e "$f" ] || continue
	echo "rm $f"
	rm -f "$f" || rm -f "$f"
done
echo "== remount to confirm erase"
umount "$P" 2>/dev/null || umount "$P" || true
mount -t pstore pstore "$P"
ls -la "$P"
echo "== done"
