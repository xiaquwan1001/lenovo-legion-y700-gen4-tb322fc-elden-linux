#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Read-only snapshot for an elden single-connector RAM test. Run on the target.
set -eu
value() {
    if [ -r "$1" ]; then head -n 1 "$1"; else printf 'absent\n'; fi
}
printf 'uts=%s\nboot_id=%s\n' "$(uname -r)" "$(value /proc/sys/kernel/random/boot_id)"
printf 'uptime=%s\n' "$(value /proc/uptime)"
qbootctl -a
grep -o 'androidboot.slot_suffix=[^ ]*' /proc/cmdline || :
printf 'pstore=%s\n' "$(find /sys/fs/pstore -mindepth 1 | wc -l)"
printf 'battery=%s\n' "$(value /sys/class/power_supply/qcom-battmgr-bat/capacity)"
for n in 0 1; do
    p=/sys/class/typec/port$n
    partner=0
    if [ -e "$p-partner" ]; then partner=1; fi
    printf 'port%s partner=%s data=%s power=%s\n' "$n" "$partner" "$(value "$p/data_role")" "$(value "$p/power_role")"
done
for sw in /sys/class/usb_role/*; do
    [ -e "$sw" ] || continue
    printf 'switch=%s waiting_for_supplier=%s role=%s\n' "${sw##*/}" "$(value "$sw/waiting_for_supplier")" "$(value "$sw/role")"
done
for chip in /sys/class/mux/*; do
    [ -e "$chip" ] || continue
    printf 'chip=%s\n' "${chip##*/}"
done
for d in /sys/class/udc/*; do
    [ -e "$d" ] || continue
    printf 'udc=%s state=%s speed=%s function=%s\n' "${d##*/}" "$(value "$d/state")" "$(value "$d/current_speed")" "$(value "$d/function")"
done
printf 'g1=%s\n' "$(value /sys/kernel/config/usb_gadget/g1/UDC)"
grep -E 'gpio29 +:|gpio-29 ' /sys/kernel/debug/gpio || :
awk '$3 ~ /^(usb_hs_mux_probe|usb_hs_mux_set_role|usb_role_switch_register_group|usb_role_switch_at_endpoint|fsa4480_probe|mux_gpio_probe)$/ {print "symbol=" $3}' /proc/kallsyms
printf 'loaded_modules=%s\n' "$(wc -l < /proc/modules)"
