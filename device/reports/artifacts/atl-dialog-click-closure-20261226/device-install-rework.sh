#!/bin/sh
# device-install-rework.sh — back up the stock api-impl.jar and install the rework jar (0312a976).
# POSIX sh; run on the device as root. Only touches /root (backup) + the ATL prefix jar + /tmp.
set -u
JAR=/opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
BK=/root/atl-backup-20261226-d4
NEW=/tmp/api-impl-rework.jar
mkdir -p "$BK" || exit 1
if [ ! -f "$BK/api-impl.jar" ]; then
	cp -a "$JAR" "$BK/api-impl.jar" || exit 1
fi
echo "--- backup"
sha256sum "$BK/api-impl.jar" "$JAR"
echo "--- new jar in /tmp"
sha256sum "$NEW"
echo "--- install"
cp "$NEW" "$JAR" || exit 1
chown 1000:1000 "$JAR" || true
chmod 644 "$JAR" || true
echo "--- after"
sha256sum "$JAR"
ls -la "$JAR" "$BK/api-impl.jar"
echo "--- done"
