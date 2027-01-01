#!/bin/bash
# Reconstruct the frozen H09 sources, verify them, then test private copies.
# No device, signed window, previous output directory or real lease board is used.
set -euo pipefail
umask 077
cd "$(dirname "$(readlink -f "$0")")/../../.."
case ${1:-full} in full|legacy|d02|dpms|render|light|touch) suite=${1:-full} ;; *) exit 64 ;; esac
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
cp "$archive-20261231T020934Z/D01/fixture/hooks.sh" "$work/D02/"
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
bash -n "$work/H09/run-mock.sh"
# run-mock pins the local scheduler, board helper and bridge and runs bwrap
# with --unshare-all. Do not run mock.py.txt outside it, even for debugging.
bash "$work/H09/run-mock.sh"
awk -F '\t' -v suite="$suite" '
    NR>1 {n++; if ($NF!="PASS" || $(NF-1)!=0) bad++; if ($2=="D02") d++}
    END {printf "suite=%s cases=%d D02=%d bad=%d\n",suite,n,d,bad;
         exit bad || d!=(suite=="legacy"?4:suite=="dpms"?19:suite=="render"?29:suite=="light"?31:suite=="touch"?35:141) || n!=d+(suite=="full"?55:0)}
' "$work"/H09/isolated.*/mock.tsv
