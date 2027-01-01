#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# One read-only vk212 snapshot, no governor, boost or load changes.
set -eu
export LC_ALL=C
cpu=/sys/devices/system/cpu
boot=$(head -1 /proc/sys/kernel/random/boot_id)
check() {
    [ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
    [ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
    [ "$(tr '\000' ' ' </sys/firmware/devicetree/base/compatible)" = 'lenovo,elden qcom,sm8750 ' ]
    [ "$(head -1 "$cpu/online")" = 0-7 ]
    [ "$(head -1 /sys/class/udc/a600000.usb/state)" = configured ]
    entries=$(ls -A /sys/fs/pstore)
    [ -z "$entries" ]
}
check
printf 'board %s _b %s\n' "$(uname -r)" "$(date -u +%FT%TZ)"
for c in "$cpu"/cpu[0-7]; do
    for f in operating-points-v2 interconnects; do
        [ ! -e "$c/of_node/$f" ] || exit 1
    done
    [ -d "$c/of_node" ]
    link=$(readlink -e "$c/cpufreq")
    printf 'cpu %s %s no-opp-no-icc\n' "${c##*/}" "${link##*/}"
done
for i in 0 6; do
    p=$cpu/cpufreq/policy$i
    for attr in scaling_driver related_cpus scaling_governor boost scaling_min_freq scaling_max_freq \
        scaling_available_frequencies scaling_boost_frequencies; do
        awk -v i="$i" -v attr="$attr" '{$1=$1; print "policy",i,attr (NF && $0 != "" ? " " $0 : "")}' "$p/$attr"
    done
    for d in /sys/kernel/debug/opp/cpu"$i"/opp:*; do
        printf 'opp %s' "$i"
        for f in rate_hz level available dynamic turbo; do
            value=$(head -1 "$d/$f")
            printf ' %s' "$value"
        done
        [ ! -e "$d/icc-path-0" ] || exit 1
        printf ' no-path\n'
    done
    awk -v i="$i" '{print "ticks",i,$1,$2}' "$p/stats/time_in_state"
done
for n in 1 2 3 4 5 6; do
    for i in 0 6; do
        p=$cpu/cpufreq/policy$i
        now=$(head -1 "$p/cpuinfo_cur_freq")
        printf 'current %s %s %s\n' "$i" "$n" "$now"
    done
    sleep 0.2
done
# Preserve both node aggregates and any cpuN consumer, even under another node.
awk '/^[^ -]/ {node=$1; if ($1 ~ /^(chm_apps|qns_llcc|llcc_mc|ebi)(@|$)/) print "node",$1,$2,$3}
     /^  cpu[0-9]+ +/ {print "request",node,$1,$2,$3,$4}' /sys/kernel/debug/interconnect/interconnect_summary
check
printf 'end same-boot pstore-empty\n'
