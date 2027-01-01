#!/bin/bash
# Host entry. Entire tablet window, including error handling, under one flock.
set -euo pipefail
umask 077
s=$(dirname "$(realpath "$0")")
root=$(realpath "$s/../../../..")
cd "$root"
d=device/scripts/device-ctl
if [[ ${1:-} != --held ]]; then
    if [[ $# != 3 || ! $1 =~ ^(smoke|matrix|life|capture)$ ]]; then
        echo 'usage: device-window.sh smoke|matrix|life|capture WORKDIR BOOT.manifest' >&2
        exit 2
    fi
    w=$(realpath -e "$2")
    tag=stevia-353-$(date -u +%Y%m%dT%H%M%SZ)
    out=$root/device/out/$tag
    mkdir -m700 "$out"
    echo "out=$out"
    "$s/preflight.sh" "$w" "$w/$tag-control" "$3" device/out/initramfs-slim.cpio.gz >"$out/preflight.log" 2>&1
    cp "$w/$tag-control/"{inputs.sha256,qmp/serial-assert.txt} "$out/"
    grep -Fx 'host_control=PASS device=NOT_TESTED' "$out/preflight.log"
    python3 -B "$s/check-replay.py" "$w/matrix" | tee "$out/replay.log"
    exec device/scripts/device-lock.sh -w "${DEVICE_LOCK_WAIT:-0}" bash "$s/device-window.sh" --held "$1" "$w" "$out"
fi
[[ $DEVICE_LOCK_HELD == 1 && -e /proc/$$/fd/9 ]]
mode=$2 w=$3 out=$4
exec > >(tee "$out/window.log") 2>&1
"$d" who >"$out/who.txt"
grep '在线（Linux）.*host=elden$' "$out/who.txt"
"$d" lock-state | tee "$out/lock-state.txt" | grep -Fx state=no
remote=$("$d" ssh 'umask 077; mktemp -d /tmp/stevia-353.XXXXXXXX')
[[ $remote =~ ^/tmp/stevia-353\.[[:alnum:]]{8}$ ]]
echo "private=$remote"
remote_created=1 attempted=0
finish() {
    local rc=$? clean=1
    trap - EXIT INT TERM HUP
    set +e
    if (( attempted )); then
        # Never race a still-running remote job. The remote EXIT trap restores
        # the session even on a dropped SSH connection.
        S_TIMEOUT=1480 "$d" ssh "flock -w 1440 '$remote/window.lock' test -f '$remote/restored'" || clean=0
        device/scripts/fixture-screen-teardown.sh --out "$out" | tee "$out/screen.log" || clean=0
        grep -Fxq drm_dpms=Off "$out/restore/screen-teardown.txt" || clean=0
        grep -Fxq bl_power=4 "$out/restore/screen-teardown.txt" || clean=0
        "$d" lock-state | tee "$out/lock-final.txt" | grep -Fx state=no || clean=0
        S_TIMEOUT=40 "$d" ssh "tar -C '$remote' -czf '$remote/raw.tgz' data" &&
            "$d" get "$remote/raw.tgz" "$out/raw.tgz" &&
            tar -C "$out" --no-same-owner -xzf "$out/raw.tgz" || clean=0
    fi
    if (( remote_created && clean )); then
        "$d" ssh "rm -rf -- '$remote' && test ! -e '$remote'" || rc=1
    elif (( remote_created )); then
        echo "CHECK RESTORE/ARTIFACTS: retained $remote" >&2
        rc=1
    fi
    echo "window_rc=$rc cleanup=$clean"
    exit "$rc"
}
trap finish EXIT
trap 'exit 130' INT TERM HUP
for a in A C; do
    "$d" put "$w/build-$a/src/phosh-osk-stevia" "$remote/$a" --mode 700
done
"$d" put "$w/build-A/data/gschemas.compiled" "$remote/gschemas.compiled" --mode 600
awk '$2 ~ /^build-[AC]\/src\/phosh-osk-stevia$/ {print $1"  "substr($2,7,1)}' "$out/inputs.sha256" >"$out/files.sha256"
echo '3b782f270552176faca6ddd30a85be7c96ef4e9379723c1084e08691fa558103  gschemas.compiled' >>"$out/files.sha256"
[[ $(wc -l <"$out/files.sha256") == 3 ]]
"$d" put "$out/files.sha256" "$remote/files.sha256"
if [[ $mode == capture ]]; then
    tool=$root/device/out/tools/jitter-capture
    [[ -x $tool ]] || { echo "missing $tool" >&2; exit 2; }
    sha256sum "$tool" | awk '{print $1"  jitter-capture"}' >"$out/tools.sha256"
    "$d" put "$tool" "$remote/jitter-capture" --mode 700
    "$d" put "$out/tools.sha256" "$remote/tools.sha256"
fi
"$d" put "$s/device-run.sh" "$remote/run.sh"
attempted=1
S_TIMEOUT=1500 "$d" ssh "cd '$remote' && flock -n window.lock sh ./run.sh '$mode'"
