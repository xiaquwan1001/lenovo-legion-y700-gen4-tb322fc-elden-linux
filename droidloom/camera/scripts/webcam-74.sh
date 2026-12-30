#!/usr/bin/env bash
# Offline, host-only. Input: fresh release-74 source root, no build output.
# Test each patch independently and together; --build also cross-builds
# the deployment candidate. Never edit the input tree or overwrite a candidate.
set -euo pipefail
if (( $# < 1 || $# > 2 )) || [[ ${2:-} != '' && $2 != --build ]]; then
    echo 'Usage: webcam-74.sh DIR-OF-PRISTINE-74 [--build]' >&2; exit 2
fi
src=$(realpath "$1")
cd "$(dirname "$0")/../../.."
out=$PWD/device/out/droidloom-camera-74
mkdir -p "$out"
w=$(mktemp -d "$out/work.XXXXXXXX")
trap 'rm -rf -- "$w"' EXIT
c=runtime/droidloom-devices/src/webcam/pipewire.c
patches=droidloom/camera/patches/droidloom-74-optional-rate-20261228
printf '%s  %s\n' 0aeca1741a0278fb8b63ac5a32de5997b0b32e5500db423b33fe0c971d0cd9b6 "$src/$c" | sha256sum -c -
if [[ ${2:-} == --build ]]; then
    [[ -f $src/Cargo.lock && ! -e $src/target && $w != "$src/"* ]]
    cp -a -- "$src" "$w/src"
else
    install -D -m 600 "$src/$c" "$w/src/$c"
fi
flags=$(pkg-config --cflags --libs libpipewire-0.3)
read -ra args <<< "$flags"
test_adapter() {
    cc -std=c11 -D_GNU_SOURCE -Wall -Wextra -O1 -I"$(dirname "$w/src/$c")" \
        droidloom/camera/scripts/webcam-74-test.c "${args[@]}" -o "$w/test"
    "$w/test" "$1"
}
rate=$patches/0001-webcam-allow-missing-raw-framerate.patch
location=$patches/0002-webcam-read-location-from-node-info.patch
apply() { patch -d "$w/src" -p1 --batch --forward --fuzz=0 < "$1"; }
test_adapter upstream
apply "$location"
test_adapter location
cp -- "$src/$c" "$w/src/$c"
apply "$rate"
test_adapter rate
apply "$location"
test_adapter both
printf '%s  %s\n' 1dfbfd940fd5dba3dc0211bdf0919a4216531b752cc1a874bf35f4dc014fb64d "$w/src/$c" | sha256sum -c -
[[ ${2:-} == --build ]] || exit 0
export SYSROOT=${SYSROOT:-/opt/elden/arm64-sid} WRAP=$w/cc-sysroot.sh SRC=$w/src
export CARGO_BUILD_JOBS=${CARGO_BUILD_JOBS:-3} RUSTUP_TOOLCHAIN=1.93.0 CARGO_NET_OFFLINE=true
nice -n 10 bash droidloom/scripts/build-droidloom-userland-crates.sh droidloom-devices
bin=$SRC/target/aarch64-unknown-linux-gnu/release/droidloom-devices
sha256sum "$bin"
expected=$(awk -F= '$1=="patched" {print $2}' droidloom/scripts/droidloom-camera-device.sh)
printf '%s  %s\n' "$expected" "$bin" | sha256sum -c -
qemu-aarch64 -L "$SYSROOT" "$bin" --help | grep -F -- '--camera-socket'
dest=$out/droidloom-devices
if [[ -e $dest ]]; then cmp "$bin" "$dest"; else ln -T "$bin" "$dest"; fi
sha256sum "$dest"
