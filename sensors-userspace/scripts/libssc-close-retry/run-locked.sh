#!/bin/bash
# Invoke via device/scripts/device-lock.sh. Uploads the prepared bundle into a
# new mode-0700 tmpfs directory, runs tablet.sh, and snapshots/system-cleans the
# device state before and after. No installation, daemon management or mock.
set -euo pipefail
[[ ${DEVICE_LOCK_HELD:-} == 1 ]] || exit 125
sc=$(cd "$(dirname "$0")" && pwd)
dev=$(realpath "$sc/../../../device/scripts")
ctl=$dev/device-ctl
ready=$(realpath "${1:?prepare.sh output directory}")
evidence=$(realpath "${2:?directory with qemu-serial-assert.txt}")
bundle=$ready/bundle
out=$evidence/device
[[ ! -e $out ]]
grep -qx 'j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1' "$evidence/qemu-serial-assert.txt"
grep -q '^result=PASS$' "$evidence/qemu-summary.txt"
grep -qx 'RETRY_PASS=30' "$evidence/mock-matrix.txt"
grep -qx 'JOB_RC=0' "$evidence/mock-matrix.txt"
cp "$ready/build-info.txt" "$evidence/build-info.txt"
cd "$bundle"
sha256sum -c sums
cmp tablet.sh "$sc/tablet.sh"
mkdir "$out"
"$ctl" who | awk 'NR<=4' > "$out/who.txt"
grep -q '在线（Linux）.*host=elden' "$out/who.txt"
snapshot() {
    # shellcheck disable=SC2016 # variables expanded on tablet
    "$ctl" ssh 'export LC_ALL=C; set -e; test "$(hostname)" = elden; test "$(findmnt -n -T /tmp -o FSTYPE)" = tmpfs; uname -r; sha256sum /proc/sys/kernel/random/boot_id /usr/lib/aarch64-linux-gnu/libssc.so.2 /usr/bin/ssccli; dpkg-query -W libssc2 libqmi-glib5 libglib2.0-0t64 libprotobuf-c1; systemctl show -p Id -p ActiveState -p MainPID -p NRestarts iio-sensor-proxy.service ssc-udp-relay.service; for app in ssccli reclose; do printf "%s=" "$app"; ps -eo comm | grep -cx "$app" || :; done; head -n1 /sys/class/drm/card*-DSI-*/dpms'
}
snapshot > "$out/pre.txt"
grep -q '^2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0  /usr/lib/aarch64-linux-gnu/libssc.so.2$' "$out/pre.txt"
[[ $(grep -cx 'ActiveState=active' "$out/pre.txt") == 2 ]]
grep -qx 'reclose=0' "$out/pre.txt"
grep -qx 'Off' "$out/pre.txt"
remote=$("$ctl" ssh 'umask 077; mktemp -d /tmp/ssc-reclose.XXXXXXXX')
[[ $remote =~ ^/tmp/ssc-reclose\.[[:alnum:]]{8}$ ]]
# shellcheck disable=SC2329 # EXIT hook
cleanup() {
    local rc=$?
    trap - EXIT
    "$ctl" ssh "rm -rf -- '$remote' && test ! -e '$remote' && echo TMP_CLEAN=1" | tee "$out/cleanup.txt" || rc=1
    "$dev/fixture-screen-teardown.sh" --out "$out" || rc=1
    snapshot > "$out/post.txt" || rc=1
    diff -u "$out/pre.txt" "$out/post.txt" || rc=1
    exit "$rc"
}
trap cleanup EXIT
"$ctl" ssh "cd '$remote' && mkdir main-base main-clear svc-base svc-clear"
for file in reclose tablet.sh sums \
    main-base/libssc.so.2 main-clear/libssc.so.2 svc-base/libssc.so.2 svc-clear/libssc.so.2; do
    "$ctl" put "$file" "$remote/$file" --mode 700
done
"$ctl" ssh "export LC_ALL=C; cd '$remote' && date -Iseconds && sha256sum sums && sha256sum -c sums" > "$out/identity.txt"
grep -Fxq "$(sha256sum sums)" "$out/identity.txt"
rc=0
S_TIMEOUT=340 "$ctl" ssh "timeout -k 3 320 sh '$remote/tablet.sh'" > "$out/run.txt" || rc=$?
echo "run_rc=$rc" | tee -a "$out/run.txt"
"$ctl" ssh "cd '$remote' && tar czf trace.tgz -- *.log"
"$ctl" get "$remote/trace.tgz" "$out/trace.tgz"
tar -xzf "$out/trace.tgz" -C "$out" --no-same-owner --no-same-permissions
(cd "$out"; sha256sum -- *.log > traces.sha256)
exit "$rc"
