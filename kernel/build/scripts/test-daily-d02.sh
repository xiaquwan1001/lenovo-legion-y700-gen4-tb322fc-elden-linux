#!/bin/bash
# Reconstruct the frozen H09 sources, verify them, then test private copies.
# No device, signed window, previous output directory or real lease board is used.
set -euo pipefail
umask 077
cd "$(dirname "$(readlink -f "$0")")/../../.."
case ${1:-full} in full|legacy|d02|dpms|render|light|touch|hooks|recover|reference|seat|wire) suite=${1:-full} ;; *) exit 64 ;; esac
[[ $# -le 1 ]]
archive=$PWD/kernel/build/reports/artifacts/daily-elden
base=$archive-20261230T044140Z/H09
patches=$PWD/kernel/build/patches/daily-d02
mkdir -p device/out
work=$(mktemp -d "$PWD/device/out/daily-d02-test-XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export RUN=${work##*/daily-} TASK=H09
mkdir "$work"/{H09,D02}
cp "$base"/{window.sh,mock.py.txt,run-mock.sh} "$work/H09/"
mkdir "$work/H09/dpms"
cp kernel/build/scripts/{d02-dpms-window.sh,test-daily-d02-dpms.py,test-daily-d02-render.py,test-daily-d02-light.py,test-daily-d02-touch.py} \
    kernel/display/scripts/{d02-dpms-guard.sh,d02-dpms-capture.sh,g1-22-dpms-test.sh,d02-dpms.py} \
    kernel/display/scripts/{d02-render-capture.sh,d02-render.py,test-d02-render.py} \
    kernel/display/scripts/{d02-touch-capture.sh,d02-touch.py,test-d02-touch.py} \
    kernel/display/scripts/{test-d02-dpms-capture.py,test-d02-dpms.py,test-g1-22-dpms.py} "$work/H09/dpms/"
cp kernel/build/scripts/launch-daily-d02.py "$work/H09/"
fixture=$archive-20261231T020934Z/D01/fixture
cp "$fixture/hooks.sh" "$work/D02/"
aux=$work/H09/aux
mkdir "$aux"
cp kernel/build/scripts/{test-daily-d02-hooks.py,d02-hooks.sh,d02-aux.sh} "$aux/"
# Rebuild from tracked material, not a previous signed window or device/out tree.
for name in on-device.sh service elden-dpu-trace.service; do
    perl -pe 's/vk217/vk218/g; s/g304cfe78173c/g5cedc06ef711/g' "$fixture/$name" > "$aux/$name"
done
cp kernel/display/reports/artifacts/dpu-flush-20261231T011320Z/fixture/boot-stage.sh.txt "$aux/boot-stage.sh"
cp kernel/display/scripts/dpu-flush-trace.sh "$aux/trace.sh"
cp kernel/build/scripts/check-elden-daily-runtime.sh "$aux/runtime"
cp kernel/wifi-bt/scripts/elden-bt-provision.sh "$aux/provision"
p=distro/packaging/elden-userland
cp "$p/extra/usr/local/sbin/elden-sensorspd-ready" "$aux/ready"
cp "$p/extra/etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf" "$aux/condition"
cp "$p/files/usr/local/sbin/elden-sensorspd-start" "$p/files/etc/systemd/system/elden-sensorspd.service" \
   "$p/out/units/systemd/elden-hapticd.service" "$p/hooks/elden-hapticd.pre" "$p/files/etc/conf.d/elden-hapticd" "$aux/"
aarch64-linux-gnu-gcc -static -O2 -Wall -Wextra -o "$aux/hapticd" kernel/haptics/scripts/elden-hapticd.c
aarch64-linux-gnu-strip "$aux/hapticd"
(
    cd "$aux"
    sha256sum -c - <<'SHA'
cb73d22b4d7f0305a33718d21f22bc9e4872a569c255d4a34dfee9fcd7342acd  on-device.sh
d17b115033eb079903db82ba59764139dd8434e736dc3ba78f80b1314730f9b2  boot-stage.sh
718e0510df583d161484b580262bc6d69ee8f5314f553b276c0589095fdde7a0  elden-dpu-trace.service
9d9e44c163f7d57f3750c42718879acba5d982e8e88a05a68dadb2bb8e855c42  service
aca55cb143fd0506991e8031fe059b8213f8fc7f5a3e08fa0eef34d645a47bf3  hapticd
SHA
    bash -n d02-hooks.sh
    dash -n d02-aux.sh
)
printf '%s\n' "$suite" > "$work/H09/suite"
apply() { patch --batch --forward --quiet --fuzz=0 -p1 -d "$1"; }
# Extract just the H09 file diffs. Never replay D00 or source report commands.
only_h09() { awk '/^--- a\// {keep=($2 ~ /^a\/H09\//)} keep' "$1" | apply "$work"; }
for f in window.sh mock.py.txt; do
    apply "$work/H09" < "$archive-20261231T004626Z/H09/$f.diff.txt"
done
only_h09 "$archive-20261231T082443Z/H09/wake.patch"
apply "$work" < "$patches/wake-mock.patch"
only_h09 "$archive-20261231T090126Z/H09/sensor.patch"
(
    cd "$work"
    sha256sum -c - <<'SHA'
fc3b9a03da2733ee34d1d6e0e35cc20d4d614696258cd866eb3f71f76b7b55a4  H09/window.sh
d633646f4ca19d2691f9c8adfe4f0067295fe75ccb69dd9c152fb4187531230c  H09/mock.py.txt
24bb478dab60a546363955e4b4e6ab8d8b30c80c4d884e4ce9daf5dde40d05d5  H09/run-mock.sh
9bc85a082d174e93bfb09e2f559cf13e53eebfdfb422eaeb8ba032f3f8c1ccb5  D02/hooks.sh
SHA
)
if [[ $suite != legacy ]]; then
    apply "$work" < "$patches/window.patch"
    bash -n "$work/D02/hooks.sh"
    [[ $(sha256sum "$work/D02/hooks.sh" | cut -c1-64) == 551c1dca9d626c3f274f1110fcf47d18b57cbc4a8670a9833eae47aa9ec85299 ]]
fi
apply "$work" < "$patches/mock.patch"
if [[ $suite == seat ]]; then
    cp kernel/build/scripts/test-daily-d02-seat.py "$aux/"
    apply "$work" < "$patches/seat.patch"
fi
if [[ $suite == wire ]]; then
    cp kernel/build/scripts/test-daily-d02-wire.py "$aux/"
    python3 -IB kernel/display/scripts/test-d02-seat-qemu.py --wire-initrd "$work/wire"
    apply "$work" < "$patches/wire.patch"
fi
if [[ $suite == reference ]]; then
    cp "$work/D02/hooks.sh" "$aux/reference.sh"
    cp kernel/build/scripts/test-daily-d02-reference.py "$work/H09/mock.py.txt"
    patch --batch --forward --quiet --fuzz=0 -p1 -d "$work" < "$patches/reference.patch"
    bash -n "$work/H09/run-mock.sh"
    bash "$work/H09/run-mock.sh"
    exit 0
fi
bash -n "$work/H09/run-mock.sh"
# run-mock pins the local scheduler, board helper and bridge and runs bwrap
# with --unshare-all. Do not run mock.py.txt outside it, even for debugging.
if [[ $suite == full ]]; then
    # Each shard gets its own network, /dev, scheduler board, HOME, and stdout.
    # No shared lease, mutable case directory or real device, even across shards.
    pids=()
    for n in {0..3}; do
        bash "$work/H09/run-mock.sh" "$n" > "$work/$n.log" 2>&1 &
        pids+=("$!")
    done
    failed=0
    for n in {0..3}; do
        wait "${pids[n]}" || failed=1
        awk '{print}' "$work/$n.log"
    done
    (( ! failed )) || exit 1
else
    bash "$work/H09/run-mock.sh"
fi
awk -F '\t' -v suite="$suite" '
    FNR>1 {n++; if ($NF!="PASS" || $(NF-1)!=0 || seen[$2,$1]++) bad++; if ($2=="D02") d++}
    END {printf "suite=%s cases=%d D02=%d bad=%d\n",suite,n,d,bad;
         exit bad || d!=(suite=="wire"?17:suite=="seat"?1:suite=="legacy"?4:suite=="dpms"?19:suite=="render"?29:suite=="light"?31:suite=="touch"?35:suite=="hooks"?15:suite=="recover"?28:183) || n!=d+(suite=="full"?55:0)}
' "$work"/H09/isolated.*/mock.tsv
