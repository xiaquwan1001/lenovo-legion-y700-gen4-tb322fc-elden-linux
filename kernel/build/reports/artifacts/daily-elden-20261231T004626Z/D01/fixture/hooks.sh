#!/bin/bash
set -euo pipefail
umask 077
[[ $DEVICE_LOCK_HELD == 1 && $DEV_LEASE_SERIAL == "$SER" && $TASK == D01 && $ROUND =~ ^[123]$ ]]
[[ $DEV_LEASE_MODE == critical || ( $DEV_LEASE_MODE == recover && $1 == unstage ) ]]
case $PHASE:$1 in baseline:stage|baseline:unstage|candidate:health) ;; *) exit 64;; esac
D=$O/D01
ctl=device/scripts/device-ctl
[[ $($ctl ssh 'uname -r; cat /proc/sys/kernel/random/boot_id') == "$UTS"$'\n'"$BOOT_ID" ]]
sha256sum -c "$D/inputs.sha256" >/dev/null
src=distro/packaging/elden-userland/extra
key=$W/private-addr
seal=$D/round-$ROUND/seal
if [[ $1 == stage ]]; then
    [[ ! -e $seal && ! -e $key ]]
    python3 -c 'import secrets;print(secrets.token_hex(32))' > "$seal"
fi
[[ -s $seal ]]
tmp=$($ctl ssh 'mktemp -d /tmp/daily-aux.XXXXXXXXXX')
[[ $tmp =~ ^/tmp/daily-aux\.[a-zA-Z0-9]{10}$ ]]
cleanup() {
    rm -f -- "$key"
    "$ctl" ssh "rm -rf -- $tmp && test ! -e $tmp"
}
trap cleanup EXIT
put(){ "$ctl" put "$1" "$tmp/$2" --mode 600 >/dev/null; }
put "$D/on-device.sh" apply
put kernel/build/scripts/check-elden-daily-runtime.sh runtime
put "$seal" seal
if [[ $1 != health ]]; then
    put "$D/service" service
    if [[ $1 == stage ]]; then put device/out/hapticd/elden-hapticd hapticd; fi
    put kernel/wifi-bt/scripts/elden-bt-provision.sh provision
    put "$src/usr/local/sbin/elden-sensorspd-ready" ready
    put "$src/etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf" condition
fi
python3 -B kernel/wifi-bt/scripts/elden-bt-identity.py "$key"
put "$key" identity
rm -f -- "$key"
S_TIMEOUT=90 "$ctl" ssh "sh $tmp/apply $1 $BOOT_ID $UTS $ROUND" > "$E/$1.txt"
