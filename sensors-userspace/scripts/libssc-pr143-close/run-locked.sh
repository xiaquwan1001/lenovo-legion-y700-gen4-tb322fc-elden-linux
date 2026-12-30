#!/bin/bash
# Run with device-lock.sh; all writes are confined to a fresh tmpfs directory.
set -euo pipefail
: "${DEVICE_LOCK_HELD:?run via device/scripts/device-lock.sh}"
[[ $DEVICE_LOCK_HELD == 1 ]]
sc=$(cd "$(dirname "$0")" && pwd)
ctl=$sc/../../../device/scripts/device-ctl
probe=${1:?pass path to QEMU-tested ssc143-observe}
out=${2:?pass fresh output directory}
[[ -s $probe && ! -e $out ]]
mkdir -p "$out"
"$ctl" who | awk 'NR<=4' > "$out/who.txt"
snapshot() {
    # shellcheck disable=SC2016 # Expansion on tablet, not host.
    "$ctl" ssh 'set -e; test "$(hostname)" = elden; test "$(findmnt -n -T /tmp -o FSTYPE)" = tmpfs; hostname; uname -r; dpkg-query -W libqmi-glib5 libglib2.0-0t64 libprotobuf-c1; sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2 /usr/bin/ssccli; systemctl show -p Id -p MainPID -p NRestarts -p ActiveState iio-sensor-proxy.service ssc-udp-relay.service; printf "ssccli="; ps -eo comm | grep -cx ssccli || :; printf "probe="; ps -eo comm | grep -cx ssc143-observe || :; head -n1 /sys/class/drm/card*-DSI-*/dpms'
}
snapshot > "$out/pre.txt"
[[ $(grep -cx 'ActiveState=active' "$out/pre.txt") == 2 ]]
grep -qx 'probe=0' "$out/pre.txt"
remote=$("$ctl" ssh 'umask 077; mktemp -d /tmp/ssc143.XXXXXXXX')
[[ $remote =~ ^/tmp/ssc143\.[[:alnum:]]{8}$ ]]
# shellcheck disable=SC2329 # Invoked by the EXIT trap.
cleanup() {
    "$ctl" ssh "rm -rf -- '$remote' && test ! -e '$remote' && echo TMP_CLEAN=1" | tee "$out/cleanup.txt"
    snapshot > "$out/post.txt"
    diff -u "$out/pre.txt" "$out/post.txt"
}
trap cleanup EXIT
"$ctl" put "$probe" "$remote/ssc143-observe" --mode 700
"$ctl" put "$sc/device-run.sh" "$remote/run.sh" --mode 600
"$ctl" ssh "cd '$remote' && date -Iseconds && sha256sum ssc143-observe run.sh" > "$out/identity.txt"
rc=0
S_TIMEOUT=125 "$ctl" ssh "timeout -k 3 110 sh '$remote/run.sh'" > "$out/windows.txt" || rc=$?
printf 'run_rc=%s\n' "$rc"
"$ctl" ssh "cd '$remote' && tar czf trace.tgz -- *.log"
"$ctl" get "$remote/trace.tgz" "$out/trace.tgz"
tar -xzf "$out/trace.tgz" -C "$out" --no-same-owner
(cd "$out" && sha256sum -- *.log > traces.sha256)
exit "$rc"
