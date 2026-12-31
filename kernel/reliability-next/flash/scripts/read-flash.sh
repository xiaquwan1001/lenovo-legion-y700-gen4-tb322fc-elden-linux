#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Run under the device lease. Snapshot exported state; do not trigger, arm or clear faults.
set -eu
export LC_ALL=C
board=/proc/device-tree
led=/sys/class/leds/white:flash
node=$board/soc@0/spmi@c400000/pmic@1/led-controller@ee00
adc=$board/soc@0/spmi@c400000/pmic@0/adc@9000
zone=$board/thermal-zones/flash-ntc-thermal
check() {
    [ "$(tr '\000' ' ' <"$board/compatible")" = 'lenovo,elden qcom,sm8750 ' ]
    [ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
    [ "$(uname -r)" = "$uts" ]
    [ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
    files=$(ls -A /sys/fs/pstore)
    [ -z "$files" ]
    [ "$(readlink -f "$led/device/of_node")" = "$(readlink -f "$node")" ]
    [ "$(readlink -f "$led/device/driver")" = /sys/bus/platform/drivers/leds-qcom-flash ]
    [ "$(head -1 "$led/brightness")" = 0 ]
    [ "$(head -1 "$led/flash_strobe")" = 0 ]
}
# Keep missing properties distinct from a zero cell or a failed read.
cells() {
    if [ ! -e "$1" ]; then printf 'absent\n'; return; fi
    raw=$(od -An -v -tu4 --endian=big "$1") || return 1
    printf '%s\n' "$raw" | awk 'NF { $1=$1; print }'
}
uts=$(uname -r)
boot=$(head -1 /proc/sys/kernel/random/boot_id)
check
printf 'board\t%s\t_b\tleds-qcom-flash\twhite:flash\n' "$uts"
for name in brightness flash_strobe max_brightness max_flash_brightness max_flash_timeout; do
    value=$(head -1 "$led/$name")
    printf 'sysfs\t%s\t%s\n' "$name" "$value"
done
for name in led-sources led-max-microamp flash-max-microamp flash-max-timeout-us; do
    value=$(cells "$node/led-0/$name")
    printf 'led-0\t%s\t%s\n' "$name" "$value"
done
for name in power-supplies qcom,battery-current-limit-microamp qcom,battery-voltage-min-microvolt io-channels; do
    value=$(cells "$node/$name")
    printf 'controller\t%s\t%s\n' "$name" "$value"
done
name=absent
if [ -f "$node/io-channel-names" ]; then name=$(tr '\000' '\n' <"$node/io-channel-names"); fi
printf 'controller\tio-channel-names\t%s\n' "$name"
phandle=$(cells "$adc/phandle")
reg=$(cells "$adc/channel@145/reg")
sensors=$(cells "$zone/thermal-sensors")
printf 'adc\tphandle\t%s\nadc\tchannel@145/reg\t%s\nzone\tthermal-sensors\t%s\n' "$phandle" "$reg" "$sensors"
count=0
for path in /sys/class/thermal/thermal_zone*/type; do
    name=$(head -1 "$path")
    case "$name" in *flash*) count=$((count + 1)); printf 'thermal\tzone\t%s\n' "$name";; esac
done
printf 'thermal\tflash-zones\t%s\n' "$count"
check
printf 'end\tsame-boot\t_b\tpstore-empty\tbrightness=0\tflash_strobe=0\n'
