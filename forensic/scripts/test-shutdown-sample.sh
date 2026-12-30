#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Pure fixtures; exercise the same observer loop with native and arm64 syscalls.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
lab=$here/../../kernel/usb/scripts/hs-mux-h2-lab.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
boot=12345678-abcd-1234-1234-1234567890ab
cg=sys/fs/cgroup/system.slice/plymouth-reboot.service
mkdir -p "$cg" proc/sys/kernel/random
printf '%s\n' "$boot" >proc/sys/kernel/random/boot_id
printf '5\n8\n9\n10\n' >"$cg/cgroup.procs"
fixture() {
    local p=proc/$1
    mkdir -p "$p/fd" "$p/fdinfo"
    printf '%s (%s) S 1 1234\n' "$1" "$2" >"$p/stat"
    printf 'wait_woken\n' >"$p/wchan"
    printf '[<0>] wait_woken+0x1/0x5\n[<0>] n_tty_write+0x8/0x20\n' >"$p/stack"
    printf 'pos:\t0\nflags:\t%s\n' "$3" >"$p/fdinfo/9"
    ln -s "$4" "$p/fd/9"
}
fixture 1 systemd 02 /dev/console
fixture 5 plymouthd 02 /dev/ttyGS0
fixture 8 plymouth 04002 /dev/ttyGS0
fixture 9 unrelated 02 /private/omitted
fixture 10 plymouthd 02 /private/omitted
rm -f proc/8/stack
for arch in native arm64; do
    cc=cc; run=(); write=1
    if [[ $arch = arm64 ]]; then
        cc=${MUSL_CC:-$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc}
        run=(qemu-aarch64); write=64
    fi
    for p in proc/[0-9]*; do printf '%s 0x9 0xdeadbeef\n' "$write" >"$p/syscall"; done
    "$cc" -static -O2 -Wall -Wextra -Werror '-DSAMPLE_ROOT="."' "$here/shutdown-sample.c" -o sampler
    rc=0; "${run[@]}" ./sampler wrong bad || rc=$?
    [[ $rc = 2 && ! -e bad ]]
    rc=0; timeout 0.35 "${run[@]}" ./sampler "$boot" "$arch" || rc=$?
    [[ $rc = 124 ]]
    grep -Fxq "boot=$boot clock=MONOTONIC_us format=1" "$arch"
    grep -Fq ' 1 1 systemd S wait_woken write console - wait_woken,n_tty_write' "$arch"
    grep -Fq ' 5 1 plymouthd S wait_woken write ttyGS0 blocking wait_woken,n_tty_write' "$arch"
    grep -Fq ' 8 1 plymouth S wait_woken write ttyGS0 nonblock ?' "$arch"
    grep -Fq ' 10 1 plymouthd S wait_woken write other absent wait_woken,n_tty_write' "$arch"
    if grep -Eq 'omitted|unrelated|0x|deadbeef' "$arch"; then exit 1; fi
    rc=0; "${run[@]}" ./sampler "$boot" "$arch" || rc=$?
    [[ $rc = 3 ]]
    echo "PASS $arch state/wchan/stack/write-fd/flags/missing-stack/minimization/identity/exclusive-create"
done
for plan in c1-control c1-timeout c1-pulse pilot; do
    rc=0
    DEV_LEASE_MODE='' H2_REUSE_VERIFIED=1 H2_SHUTDOWN_SAMPLE=1 bash "$lab" "$plan" "$work" denied || rc=$?
    [[ $rc = 2 && ! -e denied ]]
done
echo 'PASS no observer outside critical control'
