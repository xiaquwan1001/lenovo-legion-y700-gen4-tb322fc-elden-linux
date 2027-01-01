#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run QEMU first, then dev-lease run elden:policy -s elden -- bash ... >sample.txt
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../../../.."
[ "$DEV_LEASE_MODE" = exclusive ]
[ "$DEV_LEASE_SERIAL" = "$(dev-lease serial elden)" ]
[ "$DEVICE_LOCK_HELD" = 1 ]
[ /proc/self/fd/9 -ef "$DEVICE_LOCK" ]
[ -z "${TAB:-}${TABLET:-}" ]
ctl=device/scripts/device-ctl
who() {
    w=$("$ctl" who)
    grep -Fxq '  状态     : 在线（Linux）  内核=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb  host=elden' <<<"$w"
    grep -q '^  active槽 : _b ' <<<"$w"
}
who
boot=$($ctl ssh 'sha256sum /proc/sys/kernel/random/boot_id')
[[ $boot =~ ^[0-9a-f]{64}[[:space:]]{2}/proc/sys/kernel/random/boot_id$ ]]
scratch=$($ctl ssh 'mktemp -d /tmp/elden-policy.XXXXXXXX')
[[ $scratch =~ ^/tmp/elden-policy\.[a-zA-Z0-9]{8}$ ]]
probe=$scratch/read-policy.sh
echo "scratch=$scratch" >&2
cleanup() {
    who
    [[ $($ctl ssh 'sha256sum /proc/sys/kernel/random/boot_id') == "$boot" ]] || exit 1
    $ctl ssh "rm -f '$probe' '$probe.dctl-new' && rmdir '$scratch' && test ! -e '$scratch'"
    who
    [[ $($ctl ssh 'sha256sum /proc/sys/kernel/random/boot_id') == "$boot" ]] || exit 1
}
trap cleanup EXIT
$ctl put "$here/read-policy.sh" "$probe" --mode 600 >&2
sha=$(sha256sum "$here/read-policy.sh" | cut -d' ' -f1)
[[ $($ctl ssh "sha256sum '$probe'") == "$sha  $probe" ]]
$ctl ssh "sh '$probe'"
trap - EXIT
cleanup
printf 'restore\tlinux_b\tsame-boot\tscratch-absent\n'
