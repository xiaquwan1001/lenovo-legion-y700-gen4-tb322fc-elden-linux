#!/bin/sh
# ack-deploy.sh <tmp_new> <expected_sha256> <backup_path>
# Back up the in-service /usr/bin/phosh-osk-stevia first, verify the staged file,
# install it, read back sha, then restart the OSK user unit and read back the
# running exe sha. POSIX sh; run from /tmp on device.
set -u
NEW=${1:?tmp_new}; EXP=${2:?expected_sha}; BAK=${3:?backup_path}
TGT=/usr/bin/phosh-osk-stevia
U=xuqianhui1001
UDIR=/run/user/1001
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }

echo "== backup"
if [ ! -f "$BAK" ]; then
    cp -a "$TGT" "$BAK" || { echo "backup_fail"; exit 1; }
else
    echo "backup_exists_keep"
fi
echo "bak_sha=$(sha256sum "$BAK" | cut -d' ' -f1)"
echo "bak_size=$(stat -c%s "$BAK")"

echo "== staged verify"
sha_new=$(sha256sum "$NEW" | cut -d' ' -f1)
echo "staged_sha=$sha_new"
echo "staged_size=$(stat -c%s "$NEW")"
echo "staged_missing_libs=$(ldd "$NEW" 2>&1 | grep -c 'not found')"
if [ "$sha_new" != "$EXP" ]; then echo "staged_sha_mismatch expected=$EXP"; exit 2; fi

echo "== install"
install -m755 "$NEW" "$TGT" || { echo "install_fail"; exit 1; }
echo "installed_sha=$(sha256sum "$TGT" | cut -d' ' -f1)"
echo "installed_size=$(stat -c%s "$TGT")"

echo "== restart OSK unit"
runu systemctl --user daemon-reload
runu systemctl --user restart mobi.phosh.OSK
sleep 5
p=$(runu systemctl --user show -p MainPID --value mobi.phosh.OSK)
echo "osk_unit=$(runu systemctl --user is-active mobi.phosh.OSK)"
echo "osk_pid=$p"
echo "osk_exe_sha=$(sha256sum /proc/$p/exe 2>/dev/null | cut -d' ' -f1)"
echo "proc_stevia=$(ps -eo comm | grep -cx phosh-osk-stevi)"
echo "proc_stevia_pids=$(ps -eo pid,comm | awk '$2=="phosh-osk-stevi" {print $1}' | tr '\n' ',')"
echo "failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
echo "== end"
