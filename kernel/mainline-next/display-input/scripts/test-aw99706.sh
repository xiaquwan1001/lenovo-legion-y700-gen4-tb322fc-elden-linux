#!/usr/bin/env bash
# Only read pinned Linux objects. All patching and compilation happen in /tmp.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
kernel=$(cd "$here/../../.." && pwd)
linux=$(cd "${1:?usage: bash test-aw99706.sh LINUX_GIT [PW15067642.diff]}" && pwd)
v2=
if [[ $# == 2 ]]; then v2=$(realpath -e -- "$2"); elif [[ $# != 1 ]]; then exit 2; fi
t=f69035c81d74357401522b7e4275fa6d7f482a85
d=69c52fc0380212b626d5ee5d3fe4b1ee96a75790
file=drivers/video/backlight/aw99706.c
h05=$kernel/display/patches/daily-elden-20261230T044140Z/H05/0006-backlight-and-clock-phy-bindings.patch
b1=$kernel/display/drafts/aw99706-probe-b1-20261231/0001-backlight-aw99706-assert-hwen-before-reading-chip-id.patch
src() { git --no-optional-locks --no-lazy-fetch --no-replace-objects -C "$linux" "$@"; }

work=$(mktemp -d /tmp/aw99706.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
export TMPDIR=$work
printf '%s  %s\n' \
    d67cdb5fb4da9a9bfb44668017641d8db29dc4062177f926fbb02d606ea0bbf6 "$h05" \
    d2d9dafecb81b5a462acd93577302cc97c8877ecfe5a205b356699bd6fcd165e "$b1" | sha256sum -c -
python3 -B "$kernel/upstream/scripts/msg-style-check.py" "$b1"
for path in "$file" Documentation/devicetree/bindings/clock/qcom,sm8750-gcc.yaml \
        Documentation/devicetree/bindings/phy/qcom,dsi-phy-7nm.yaml; do
    mkdir -p "$(dirname "$path")"
    src show "$t:$path" > "$path"
done
check() {
    local variant=$1 blob=$2
    test "$(git hash-object "$file")" = "$blob"
    echo "$variant $blob"
    # Copy the actual read, init and probe paths, including B1's callback.
    awk '/^#define AW99706_(ID|CHIPID_REG)[[:space:]]/;
         /^static inline int aw99706_i2c_read\(/, /^}$/;
         /^static int aw99706_hw_init\(/, /^}$/;
         /^static int aw99706_chip_id_read\(/ { probe = 1 }
         /^static void aw99706_remove\(/ { exit }
         probe' "$file" > driver.inc
    cc -std=gnu11 -Wall -Wextra -Werror -I. -DVARIANT="$variant" \
        "$here/aw99706-probe.c" -o probe
    ./probe
}
check T 43f82c83f91a3a72f50eff3fb011a8055ec25bed
patches=("$h05" "$b1")
if [[ -n $v2 ]]; then
    cp -- "$v2" v2.diff
    echo '7f86f7a0147d084f1e0aa6f68fb88a07be967ab46532949746204e168a6f1252  v2.diff' | sha256sum -c -
    patches+=(v2.diff)
fi
for patch in "${patches[@]}"; do
    git apply --check --whitespace=error "$patch"
    git apply --whitespace=error "$patch"
    if [[ $patch == "$h05" ]]; then
        src show "$d:$file" > daily.c
        cmp daily.c "$file"
        check D 0e67394fdabe54f81ad4ebef3515c4f830574c72
    elif [[ $patch == "$b1" ]]; then
        check B1 0923bb388b2839792cfae8557faec7f2cbe4eb36
    else
        check V2 c6b0d0122ad695055123b5fce4cbc5885e9bd960
    fi
    git apply -R --check "$patch"
    git apply -R "$patch"
done
