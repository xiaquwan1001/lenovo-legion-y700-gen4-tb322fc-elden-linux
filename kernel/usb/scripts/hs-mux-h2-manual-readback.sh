#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# After human recovery ONLY. Never invokes fastboot, reboot or the restore trap.
# dev-lease run elden:h2-manual -s y700 --mode recover -- bash ... FAILED_RUN
set -euo pipefail
umask 077
[[ $# = 1 && ${DEV_LEASE_MODE:-} = recover && ${DEVICE_LOCK_HELD:-0} = 1 && -n ${DEV_LEASE_SERIAL:-} ]] || exit 2
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
run=$(realpath -e "$1")
cd "$root"
# shellcheck source=../../../device/scripts/lib-device-lock.sh
source "$root/device/scripts/lib-device-lock.sh"
[[ $(readlink /proc/$$/fd/9) = "$(device_lock_path)" ]] && flock -n 9 || exit 3
# Require a recorded timeout, not a stalled, still running, or successful run.
grep -Fxq 'No new NCM boot ID within 190 s' "$run/window.txt"
[[ ! -e $run/restored.txt ]]
python3 "$here/hs-mux-h2-c1-check.py" --trace-only "$run/pulse1"
ram=$(awk -F= '/^boot_id=/{print $2}' "$run/ram.txt")
old=$(awk -F= '/^boot_id=/{print $2}' "$run/reuse.txt")
prod=$(awk -F= '/^uts=/{print $2}' "$run/reuse.txt")
[[ $ram =~ ^[0-9a-f-]{36}$ && $old =~ ^[0-9a-f-]{36}$ && $prod = 7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb ]]
grep -q "^boot=$ram collector=" "$run/trace-arm.txt"
grep -q "^boot=$ram uts=" "$run/sample-arm.txt"
export TAB=${TAB:-root@192.168.7.1}
opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ControlPath=none -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3)
# shellcheck disable=SC2029
usb() { timeout -k 2 45 ssh -n "${opts[@]}" "$TAB" "$@"; }
copy() { timeout -k 2 35 scp -q "${opts[@]}" "$@"; }
idcmd='head -1 /proc/sys/kernel/random/boot_id'
now=$(usb "$idcmd")
[[ $now =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ && $now != "$ram" && $now != "$old" ]]
[[ $(usb uname -r) = "$prod" && $(usb 'qbootctl -a | head -1') = 'Active slot: _b' ]]
[[ $(usb 'grep -oE "androidboot.serialno=[[:alnum:]]+" /proc/cmdline | cut -d= -f2') = "$DEV_LEASE_SERIAL" ]]
out=$(mktemp -d "$run/manual.XXXXXXXX")
echo "manual readback: $out"
{ date -Is; echo "manual ram=$ram production=$now"; device/scripts/device-ctl who | awk '/adb 侧/{stop=1} !stop'; } | tee "$out/manual.txt"
tmp=$(usb 'mktemp -d /tmp/h2b.XXXXXXXX')
[[ $tmp =~ ^/tmp/h2b\.[a-zA-Z0-9]{8}$ ]]
copy "$here/hs-mux-h2-lab-gate.sh" "$TAB:$tmp/gate.sh"
copy "$here/hs-mux-snapshot.sh" "$TAB:$tmp/snapshot.sh"
copy "$root/forensic/scripts/shutdown-sample.sh" "$TAB:$tmp/sampler.sh"
copy "$root/forensic/scripts/boot-shutdown-history.sh" "$TAB:$tmp/history.sh"
copy "$here/hs-mux-h2-shutdown-trace.sh" "$TAB:$tmp/drain.sh"
rc=0
usb sh "$tmp/gate.sh" restored "$prod" "$now" c1 | tee "$out/restored.txt" || rc=1
device/scripts/fixture-screen-teardown.sh --out "$out" --name h2 || rc=1
usb sh "$tmp/history.sh" "$ram" "$now" >"$out/sample-history.txt" || rc=1
# Fetch independently. A damaged or missing log must not suppress the other.
for kind in sample trace; do
    if [[ $kind = sample ]]; then
        args=("$tmp/sampler.sh" readback "$ram" "$now")
        src=/var/tmp/elden-shutdown-$ram/samples; dest=samples.txt; clock=MONOTONIC_us
    else
        args=("$tmp/drain.sh" "$ram" readback "$now")
        src=/var/tmp/elden-h2-trace-$ram; dest=trace.txt; clock=mono
    fi
    if ! usb sh "${args[@]}" >"$out/$kind-readback.txt" || ! copy "$TAB:$src" "$out/$dest.part"; then
        echo "FAIL $kind transfer; keep sources"; rc=1; continue
    fi
    digest=$(sha256sum "$out/$dest.part" | cut -d' ' -f1)
    if [[ $(head -1 "$out/$dest.part") != "boot=$ram clock=$clock format=1" ]] ||
       ! grep -Fx "boot=$ram current=$now unit=absent bytes=$(stat -c %s "$out/$dest.part") sha256=$digest" "$out/$kind-readback.txt"; then
        echo "FAIL $kind receipt; keep sources"; rc=1; continue
    fi
    mv "$out/$dest.part" "$out/$dest"
done
[[ $rc = 0 && $(usb "$idcmd") = "$now" ]] || exit 1
for key in "boot_id=$now" "uname_r=$prod" drm_dpms=Off bl_power=4; do
    grep -Fxq "$key" "$out/restore/screen-teardown-h2.txt"
done
cp "$run"/{trace,sample}-arm.txt "$out/"
python3 - "$here" "$out" "$ram" "$now" <<'PY'
import runpy, sys
from pathlib import Path
here, out, ram, now = sys.argv[1:]
check = runpy.run_path(str(Path(here) / 'hs-mux-h2-a1-check.py'))
check['fault_files'](Path(out), ram, now)
history = (Path(out) / 'sample-history.txt').read_text().splitlines()
if [s for s in history if s.startswith('boot=')] != ['boot=' + ram, 'boot=' + now] or 'journal=insufficient' in history:
    sys.exit('insufficient history; keep sources')
PY
sample_sha=$(sha256sum "$out/samples.txt" | cut -d' ' -f1)
trace_sha=$(sha256sum "$out/trace.txt" | cut -d' ' -f1)
usb sh "$tmp/sampler.sh" clean "$ram" "$now" "$sample_sha" | tee -a "$out/sample-readback.txt" | grep -Fx "PASS cleanup boot=$ram current=$now sha256=$sample_sha"
usb sh "$tmp/drain.sh" "$ram" clean "$now" "$trace_sha" | tee -a "$out/trace-readback.txt" | grep -Fx "PASS cleanup boot=$ram current=$now sha256=$trace_sha"
echo "PASS manual readback only; NOT automatic recovery" | tee -a "$out/manual.txt"
