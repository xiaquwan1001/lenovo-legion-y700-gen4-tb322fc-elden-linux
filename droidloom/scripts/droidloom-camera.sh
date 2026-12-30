#!/usr/bin/env bash
# Host CLI: droidloom-camera.sh status | enable [broker] | disable | verify-restart
# Uses a pre-existing user grant. Does not set or revoke a shared permission.
set -euo pipefail
cd "$(dirname "$0")/../.."
ctl=device/scripts/device-ctl
source device/scripts/lib-device-lock.sh
export LOCK_WAIT=0 S_TIMEOUT=780
case ${1:-} in
    status|disable|verify-restart) [[ $# == 1 ]] || exit 2 ;;
    enable) [[ $# -le 2 ]] || exit 2 ;;
    *) echo 'Usage: droidloom-camera.sh status | enable [broker] | disable | verify-restart' >&2; exit 2 ;;
esac
action=$1
if [[ $action == enable ]]; then
    candidate=${2:-device/out/droidloom-camera-74/droidloom-devices}
    [[ -f $candidate ]] || { echo "Missing tested broker: $candidate" >&2; exit 2; }
    expected=$(awk -F= '$1=="patched" {print $2}' droidloom/scripts/droidloom-camera-device.sh)
    [[ $expected =~ ^[0-9a-f]{64}$ && $(sha256sum < "$candidate") == "$expected  -" ]] || {
        echo 'Refusing untested broker (SHA-256 mismatch)' >&2; exit 2;
    }
    qemu-aarch64 -L "${SYSROOT:-/opt/elden/arm64-sid}" "$candidate" --help | grep -F -- '--camera-socket'
fi
if [[ $action != status ]]; then
    qemu=${QEMU_ASSERT:-phosh/reports/artifacts/portal-camera-e2e-20261228/qemu-serial-assert.txt}
    grep -qx 'j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1' "$qemu"
fi
umask 077
out=${EV:-device/out/droidloom-camera-runs/$(date -u +%Y%m%dT%H%M%S)-$action}
mkdir -p "$(dirname "$out")"; mkdir "$out"
device_lock_acquire
who() { "$ctl" who | awk '/^adb / {hide=1} !hide'; }
who | tee "$out/who-before.txt"
grep -q '在线（Linux）.*host=elden' "$out/who-before.txt"
if [[ $action != status ]]; then
    # shellcheck disable=SC2016  # expand on the tablet
    "$ctl" ssh 'for f in /tmp/fixture-screen-teardown.sh /tmp/fixture-readback-restore.sh; do test ! -e "$f" && test ! -L "$f" || exit 1; done'
fi
remote=$("$ctl" ssh 'mktemp -d /tmp/elden-camera.XXXXXXXX')
[[ $remote =~ ^/tmp/elden-camera\.[[:alnum:]]{8}$ ]]
finish() {
    local rc=$?
    trap - EXIT INT TERM HUP
    set +e
    if [[ -f $out/transaction.log ]] && ! grep -Eq '^(preflight_only|already_[a-z]+)=yes$' "$out/transaction.log"; then
        device/scripts/fixture-screen-teardown.sh --out "$out" --name camera || rc=1
        "$ctl" ssh 'rm -f /tmp/fixture-screen-teardown.sh /tmp/fixture-readback-restore.sh; test ! -e /tmp/fixture-screen-teardown.sh && test ! -e /tmp/fixture-readback-restore.sh && echo fixture_clean=yes' || rc=1
    fi
    if [[ -f $out/transaction.log ]] && ! grep -Eq '^(action=.* readback=PASS|already_.*=yes|rollback=PASS|preflight_only=yes)' "$out/transaction.log"; then
        echo "Check $remote before removing the rollback files." >&2; rc=1
    else
        "$ctl" ssh "rm -r -- '$remote'; test ! -e '$remote' && echo tmp_clean=yes" || rc=1
    fi
    who | tee "$out/who-after.txt" || rc=1
    echo "finish_rc=$rc evidence=$out"; exit "$rc"
}
trap finish EXIT
trap 'exit 1' INT TERM HUP
"$ctl" put droidloom/scripts/droidloom-camera-device.sh "$remote/run.sh" --mode 600
"$ctl" ssh sh "$remote/run.sh" status | tee "$out/baseline.txt"
if [[ $action != status ]]; then
    if [[ $action == enable ]]; then "$ctl" put "$candidate" "$remote/candidate" --mode 700; fi
    "$ctl" ssh sh "$remote/run.sh" "$action" 2>&1 | tee "$out/transaction.log"
fi
