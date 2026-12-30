#!/bin/sh
# Gates for a single elden RAM boot. Invoked from a private directory via sh.
# pgrep on the target can miss exact process names.
set -eu
g_rc=0
trap 'g_rc=$?; [ "$g_rc" = 0 ] || echo "FAIL gate rc=$g_rc"' EXIT
cd "$(dirname "$0")"
mode=$1
uts=$2
boot=$3
case $4 in
    b) target=7.4.0-rc7-h2-held-b-1229+ ;;
    c1) target=7.4.0-rc7-h2-c1-1229+ ;;
    *) exit 2 ;;
esac
[ "$(uname -r)" = "$uts" ]
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
[ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
[ "$(tr '\000' ' ' </proc/device-tree/compatible)" = 'lenovo,elden qcom,sm8750 ' ]
if [ "$mode" = restore ]; then
    [ "$uts" = "$target" ]
    # WLAN, the outer timer and the per-round rollback share a single
    # atomic claim. A failed command is NOT permission to retry this boot.
    mkdir "/run/h2b-reboot-$boot" || exit 8
    marker=/sys/kernel/tracing/instances/h2_shutdown/trace_marker
    if [ -w "$marker" ]; then echo H2-reboot >"$marker" || :; fi
    sync
    systemctl reboot
    exit
fi
sh snapshot.sh
[ -e /sys/class/typec/port0-partner ] && [ ! -e /sys/class/typec/port1-partner ] || exit 3
grep -Fq '[device]' /sys/class/typec/port0/data_role
grep -Fq '[sink]' /sys/class/typec/port0/power_role
u=/sys/class/udc/a600000.usb
p=/sys/bus/platform/devices/a600000.usb/power
[ "$(head -1 "$u/state")" = configured ]
[ "$(head -1 "$u/current_speed")" = high-speed ]
[ "$(head -1 /sys/kernel/config/usb_gadget/g1/UDC)" = a600000.usb ]
[ "$(head -1 /sys/class/power_supply/qcom-battmgr-bat/capacity)" -ge 40 ]
[ -z "$(ls -A /sys/fs/pstore)" ]
[ -z "$(ls -A /sys/kernel/tracing/instances)" ]
[ -z "$(head -1 /sys/kernel/tracing/kprobe_events)" ]
[ -z "$(systemctl list-units --all --no-legend --no-pager 'h2*-rollback-*' 'h2-rescue-*')" ]
grep . "$p/control" "$p/runtime_status" "$p/autosuspend_delay_ms"
[ "$(head -1 "$p/control")" = on ] && [ "$(head -1 "$p/runtime_status")" = active ] || exit 4
case $mode in
    pre|post|reuse)
        [ "$uts" != "$target" ]
        free_k=$(df -Pk /lib/modules | awk 'NR==2{print $4}')
        # shellcheck disable=SC2009
        n_sshd=$(ps -eo comm | grep -cx sshd-session)
        n_who=$(who | grep -c ' (' || :)
        # shellcheck disable=SC2009
        n_proc=$(ps -eo comm | grep -Ec '^(apt|dpkg|apt-get|dd|rsync|kexec|scp|sftp-server|tar|fio)$' || :)
        jobs=$(systemctl list-jobs --no-legend --no-pager)
        echo "precheck free_k=$free_k sshd=$n_sshd who=$n_who procs=$n_proc jobs=[$jobs]"
        [ "$free_k" -ge 1048576 ]
        [ "$n_sshd" -le 2 ]
        [ "$n_who" -le 1 ]
        [ "$n_proc" -eq 0 ]
        [ -z "$jobs" ] || { echo "FAIL gate jobs"; exit 5; }
        for f in /var/tmp/modules-deploy.tar.gz /lib/modules/.new-"$target" /lib/modules/.old-"$target".tmp; do
            [ ! -e "$f" ] && [ ! -L "$f" ] || { echo "FAIL gate leftover $f"; exit 5; }
        done
        if [ "$mode" = pre ]; then
            [ ! -e "/lib/modules/$target" ] && [ ! -L "/lib/modules/$target" ] || exit 6
        else
            manifest=$PWD/h2.sha256
            cd "/lib/modules/$target"
            [ -s modules.dep ] && [ -s modules.dep.bin ] || exit 7
            [ "$(find kernel -type f -name '*.ko' | wc -l)" -eq 1513 ]
            [ "$(wc -l <"$manifest")" -eq 1516 ]
            sha256sum -c --quiet "$manifest"
            echo 'SHA-256 1516/1516: 1513 modules + order + builtin + builtin.modinfo'
        fi ;;
    ram)
        [ "$uts" = "$target" ]
        h=/sys/kernel/debug/usb/a600000.usb/h2_hold
        head -1 "$h"
        grep -qx 'state=idle owner=0 gen=0 error=0 role_lost=0' "$h"
        grep -E 'gpio29 +: out low' /sys/kernel/debug/gpio
        for sw in a600000.usb usb-hs-mux-port0 usb-hs-mux-port1; do
            [ -e "/sys/class/usb_role/$sw-role-switch" ]
        done
        if [ "$4" = c1 ]; then
            for cfg in PROVE_LOCKING LOCKDEP DEBUG_ATOMIC_SLEEP USB_DWC3_H2_LAB; do
                zgrep -x "CONFIG_$cfg=y" /proc/config.gz
            done
            grep -E 'debug_locks: +1$' /proc/lockdep_stats
            systemctl mask --runtime gpu-devfreq-tune.service >/dev/null
            systemctl stop gpu-devfreq-tune.service 2>/dev/null || :
            df_state=$(systemctl is-enabled gpu-devfreq-tune.service 2>/dev/null || :)
            # shellcheck disable=SC2009 # pgrep -x misses exact short comm names
            df_proc=$(ps -eo comm | grep -cx gpu-devfreq-tun || :)
            echo "devfreq_state=$df_state devfreq_proc=$df_proc"
            [ "$df_state" = masked ] || [ "$df_state" = masked-runtime ]
            [ "$df_proc" = 0 ]
            echo 'gpu-devfreq-tune.service masked; unrelated runtime lockdep trigger isolated'
        fi
        zgrep -E '^CONFIG_(USB_DWC3_H2_LAB|ATH12K|POWER_SEQUENCING_QCOM_WCN|PCI_PWRCTRL_PWRSEQ)=y' /proc/config.gz ;;
    restored) [ ! -e /sys/kernel/debug/usb/a600000.usb/h2_hold ] ;;
    *) exit 2 ;;
esac
echo "PASS $mode"
