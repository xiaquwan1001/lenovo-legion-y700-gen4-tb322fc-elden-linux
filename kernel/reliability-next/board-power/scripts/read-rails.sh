#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Run under the elden lease, via collect-rails.sh. Do not toggle any supplies.
set -eu
export LC_ALL=C
dt=/sys/firmware/devicetree/base
boot=$(head -1 /proc/sys/kernel/random/boot_id)
udc=/sys/class/udc/a600000.usb
check() {
    [ "$(head -1 "$udc/state")" = configured ]
    [ "$(head -1 "$udc/current_speed")" = high-speed ]
    [ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
    [ "$(tr '\000' ' ' <"$dt/compatible")" = 'lenovo,elden qcom,sm8750 ' ]
    [ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
    pstore=$(ls -A /sys/fs/pstore)
    [ -z "$pstore" ]
}
cell() {
    [ "$(wc -c <"$1")" = 4 ] || return 1
    od -An -tu4 --endian=big "$1" | awk 'NF == 1 { print $1 }'
}
check
printf 'board\t%s\t_b\n' "$(uname -r)"
printf 'udc\t%s\t%s\n' "$(head -1 "$udc/state")" "$(head -1 "$udc/current_speed")"
for d in /sys/bus/platform/devices/88e3000.phy /sys/bus/i2c/devices/*-004f \
    /sys/bus/platform/devices/*:pmic@7:phy@fd00 /sys/bus/platform/devices/1d84000.ufs \
    /sys/bus/platform/devices/1d80000.phy; do
    driver=$(readlink -e "$d/driver")
    node=$(readlink -e "$d/of_node")
    printf 'driver\t%s\t%s\t%s\n' "${d##*/}" "${driver##*/}" "${node#"$dt"}"
    for f in "$node"/phandle "$node"/phys "$node"/*-supply; do
        [ -f "$f" ] || continue
        value=$(cell "$f")
        printf 'cell\t%s\t%s\t%s\n' "${d##*/}" "${f##*/}" "$value"
    done
done
for reg in /sys/class/regulator/regulator.*; do
    name=$(head -1 "$reg/name")
    case $name in
        vreg_s4g_0p75)
            node=$(readlink -e "$reg/of_node")
            bank=${node%/*}
            [ "$(tr -d '\000' <"$bank/qcom,pmic-id")" = g ]
            [ ! -e "$bank/vdd-s4-supply" ]
            printf 'missing\t%s\t%s\tvdd-s4-supply\n' "$name" "${node#"$dt"}" ;;
        vreg_l2d_*|vreg_l15b_*|vreg_l5b_*|vreg_l17b_*|vreg_l1d_*|vreg_l1j_*|vreg_l3g_*)
            value=$(cell "$reg/of_node/phandle")
            printf 'rail\t%s\t%s\n' "$name" "$value" ;;
    esac
done
# Keep indentation: core.c prints children three spaces deeper per parent.
printf '%s\n' summary
awk '{sub(/[[:blank:]]+$/, ""); print}' /sys/kernel/debug/regulator/regulator_summary
check
printf 'end\tsame-boot\tpstore-empty\n'
