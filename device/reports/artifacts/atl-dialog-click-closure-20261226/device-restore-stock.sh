#!/bin/sh
# device-restore-stock.sh — restore the stock api-impl.jar (f5f765df) and clean this batch's /tmp files.
# POSIX sh; run on the device as root.
set -u
JAR=/opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
BK=/root/atl-backup-20261226-d4/api-impl.jar
echo "=== before restore"
sha256sum "$JAR" "$BK"
cp -a "$BK" "$JAR" || exit 1
chown 1000:1000 "$JAR" || true
chmod 644 "$JAR" || true
echo "=== after restore"
sha256sum "$JAR"
ls -la "$JAR"
if [ "$(sha256sum "$JAR" | cut -d' ' -f1)" = "f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057" ]; then
	echo "restore_sha_ok=yes"
	rm -rf /root/atl-backup-20261226-d4
else
	echo "restore_sha_ok=NO_STOP"
	exit 1
fi
echo "=== cleanup /tmp (this batch only)"
rm -rf /tmp/atl-run-probe /tmp/atl-run-ok /tmp/atl-run-cancel /tmp/atl-run-close \
	/tmp/atl-rt /tmp/atl-home /tmp/atl-tmp /tmp/atl-appdata \
	/tmp/atspi-atl.py /tmp/device-run-atl-click.sh /tmp/device-install-rework.sh \
	/tmp/probe-step0.sh /tmp/api-impl-rework.jar
echo "=== residue check"
ls -la /tmp/ 2>/dev/null | grep -iE 'atl|api-impl|atspi|probe' || echo "no-tmp-residue-ours"
ls -la /root/ 2>/dev/null | grep -iE 'atl|backup' || echo "no-root-atl"
echo "weston_n=$(ps -eo comm | grep -cx weston) atl_n=$(ps -eo comm | grep -cx android-translation) wl_n=$(ps -eo comm | grep -cx weston-desktop-sh)"
ls -la "$JAR"
echo "=== done"
