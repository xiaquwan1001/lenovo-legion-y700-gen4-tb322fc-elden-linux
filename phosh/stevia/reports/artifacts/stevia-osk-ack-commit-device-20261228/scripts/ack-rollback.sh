#!/bin/sh
# ack-rollback.sh <backup_path> <expected_sha256>
# Restore /usr/bin/phosh-osk-stevia from the device backup, read back sha, restart OSK unit.
# POSIX sh; run from /tmp on device.
set -u
BAK=${1:?backup_path}; EXP=${2:?expected_sha}
TGT=/usr/bin/phosh-osk-stevia
U=xuqianhui1001
UDIR=/run/user/1001
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }

sha_bak=$(sha256sum "$BAK" | cut -d' ' -f1)
echo "bak_sha=$sha_bak"
if [ "$sha_bak" != "$EXP" ]; then echo "bak_sha_mismatch expected=$EXP"; exit 2; fi
install -m755 "$BAK" "$TGT" || { echo "install_fail"; exit 1; }
echo "restored_sha=$(sha256sum "$TGT" | cut -d' ' -f1)"
echo "restored_size=$(stat -c%s "$TGT")"
runu systemctl --user daemon-reload
runu systemctl --user restart mobi.phosh.OSK
sleep 5
p=$(runu systemctl --user show -p MainPID --value mobi.phosh.OSK)
echo "osk_unit=$(runu systemctl --user is-active mobi.phosh.OSK)"
echo "osk_pid=$p"
echo "osk_exe_sha=$(sha256sum /proc/$p/exe 2>/dev/null | cut -d' ' -f1)"
echo "proc_stevia=$(ps -eo comm | grep -cx phosh-osk-stevi)"
echo "== end"
