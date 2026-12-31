#!/bin/bash
# Only run inside dev-lease run -s elden. No reboots / installs. Requires fresh QEMU control.
set -euo pipefail
cd "$(dirname "$0")/../../.."
. device/scripts/lib-ssh.sh
: "${DEV_LEASE_SERIAL:?missing device lease}" "${1:?output directory}" "${2:?probe, idle, egl or burst}"
[[ $DEV_LEASE_SERIAL == "$(dev-lease serial elden)" && $DEV_LEASE_MODE == exclusive && $DEVICE_LOCK_HELD == 1 ]]
[[ $2 =~ ^(probe|idle|egl|burst)$ && $# == 2 ]]
ctl=device/scripts/device-ctl
script=kernel/display/scripts/dpu-flush-trace.sh
out=$1
arm=$2
umask 077
mkdir "$out"
check() {
    "$ctl" who > "$out/$1.who" || return 1
    grep -q '在线（Linux）' "$out/$1.who" && grep -q 'active槽 : _b' "$out/$1.who" || return 1
    S 'set -eu; uname -r; head -1 /proc/sys/kernel/random/boot_id; qbootctl -a | head -1;
        sha256sum /dev/disk/by-partlabel/boot_b /boot/grub/grub.cfg;
        head -1 /sys/class/drm/card*-DSI-1/dpms; head -1 /sys/class/backlight/*/bl_power;
        cd /sys/kernel/tracing; test "$(head -1 events/enable)" = 0;
        ! grep -q elden_dpu_ kprobe_events || exit 1; ls -1 instances;
        systemctl --failed --plain --no-legend --no-pager; systemctl list-jobs --no-legend --no-pager --plain' 20 > "$out/$1" || return 1
    local -a x
    mapfile -t x < "$out/$1"
    [[ ${#x[@]} == 7 && ${x[0]} == 7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb &&
       ${x[1]} =~ ^[0-9a-f-]{36}$ && ${x[2]} == 'Active slot: _b' &&
       ${x[3]} == d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41'  /dev/disk/by-partlabel/boot_b' &&
       ${x[4]} == 06c23a4097f374061efe5d88908a2f1791cb99dcb5ecc5f2223fc39aead4f3ab'  /boot/grub/grub.cfg' &&
       ${x[5]} == Off && ${x[6]} == 4 ]]
}
check pre
S 'set -eu; cd /sys/class/power_supply/qcom-battmgr-bat; test "$(head -1 capacity)" -ge 35; test "$(head -1 temp)" -lt 450; head -1 capacity temp status ../qcom-battmgr-usb/online' > "$out/power"
tmp=$(S 'mktemp -d /tmp/elden-dpu.XXXXXXXX')
[[ $tmp =~ ^/tmp/elden-dpu\.[[:alnum:]]{8}$ ]]
finish() {
    rc=$?
    trap - EXIT
    S "rm -f $tmp/arm.sh && rmdir $tmp" || rc=1
    if [[ $arm != probe ]]; then
        device/scripts/fixture-screen-teardown.sh --out "$out" > "$out/blank" || rc=1
    fi
    check post && cmp "$out/pre" "$out/post" || rc=1
    printf 'result=%s\n' "$rc"
    exit "$rc"
}
trap finish EXIT
"$ctl" put "$script" "$tmp/arm.sh" --mode 600 > "$out/put"
# shellcheck disable=SC2086 # SSH_OPTS is a list of options from lib-ssh
timeout 85 ssh -n $SSH_OPTS "$TAB" "timeout -k 10s 65s sh $tmp/arm.sh $2" 2> "$out/stderr" | gzip -1 > "$out/trace.gz"
zgrep -x '# cleanup=0 final=Off/4' "$out/trace.gz"
zgrep -x '# lost=0' "$out/trace.gz"
