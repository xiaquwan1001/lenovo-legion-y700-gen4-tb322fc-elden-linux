#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Target-side inventory, not a load test. No writes, full NVMEM or raw FDT dump.
set -eu
export LC_ALL=C
boot=$(head -1 /proc/sys/kernel/random/boot_id)
[ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
[ "$(tr '\000' ' ' </proc/device-tree/compatible)" = 'lenovo,elden qcom,sm8750 ' ]
[ -z "$(ls -A /sys/fs/pstore)" ]
set -- /sys/bus/nvmem/devices/*/cells/gpu-speed-bin@*
[ "$#" = 1 ] && [ -f "$1" ] || exit 1
fuse=$(od -An -tu2 --endian=little "$1" | awk 'NF == 1 {print $1}')
set -- /sys/class/devfreq/*.gpu
[ "$#" = 1 ] && [ -d "$1" ] || exit 1
df=$1
gpu=$df/device/of_node
u32() { od -An -tu4 --endian=big "$1" | awk 'NF==1 {print $1}'; }
[ "$(u32 "$gpu/operating-points-v2")" = "$(u32 "$gpu/opp-table/phandle")" ]
phandle=$(u32 "$gpu/phandle")
[ -n "$phandle" ]
compatible=$(tr '\000' '\n' <"$gpu/compatible" | head -1)
printf 'board\t%s\t_b\t%s\t%s\n' "$(uname -r)" "$compatible" "$fuse"
printf 'available\t%s\n' "$(head -1 "$df/available_frequencies")"
for opp in "$gpu"/opp-table/opp-*; do
    [ -d "$opp" ] || continue
    if [ -e "$opp/status" ]; then [ "$(tr -d '\000' <"$opp/status")" = okay ]; fi
    hz=$(od -An -tu8 --endian=big "$opp/opp-hz" | awk 'NF==1 {print $1}')
    printf 'opp\t%s\t%s\n' "$hz" "$(u32 "$opp/opp-supported-hw")"
done
for z in /sys/class/thermal/thermal_zone*; do
    zone=$(head -1 "$z/type")
    case $zone in gpuss[0-7]-thermal) ;; *) continue ;; esac
    [ "$(head -1 "$z/mode")" = enabled ]
    tz=/proc/device-tree/thermal-zones/$zone
    printf 'zone\t%s\t%s\t%s\n' "$zone" "$(head -1 "$z/policy")" "$(head -1 "$z/temp")"
    for map in "$tz"/cooling-maps/*; do
        [ -d "$map" ] || continue
        # Three numeric cells: GPU phandle, lower, upper.
        # shellcheck disable=SC2046
        set -- $(od -An -tu4 --endian=big "$map/cooling-device")
        [ "$#" = 3 ] && [ "$1" = "$phandle" ] || exit 1
        trip=$(u32 "$map/trip")
        [ -n "$trip" ]
        for t in "$tz"/trips/*; do
            [ -f "$t/phandle" ] || continue
            [ "$(u32 "$t/phandle")" = "$trip" ] || continue
            printf 'map\t%s\t%s\t%s\t%s\t%s\n' "$zone" "${t##*/}" "$(u32 "$t/temperature")" "$2" "$3"
        done
    done
    for link in "$z"/cdev*_trip_point; do
        idx=$(head -1 "$link")
        cdev=${link%_trip_point}
        [ "$(head -1 "$cdev/type")" = "devfreq-${df##*/}" ]
        [ "$(head -1 "$z/trip_point_${idx}_type")" = passive ]
        printf 'bind\t%s\t%s\t%s\t%s\t%s\n' "$zone" "$idx" "$(head -1 "$z/trip_point_${idx}_temp")" \
            "$(basename "$(readlink -f "$cdev")")" "$(head -1 "$cdev/max_state")"
    done
done
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
[ -z "$(ls -A /sys/fs/pstore)" ]
printf 'end\tsame-boot\tpstore-empty\n'
