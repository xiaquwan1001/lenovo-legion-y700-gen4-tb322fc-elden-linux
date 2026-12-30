#!/bin/sh
# v19-baseline-dev.sh — 设备侧只读基线快照（POSIX sh；整文件 scp 到设备 /tmp 再 sh 跑）
# 用法: sh /tmp/v19-baseline-dev.sh <tag>   输出到 stdout；调用方重定向到 /var/tmp/v19-hwtest/<tag>.txt
TAG=${1:-baseline}
echo "### tag=$TAG ts=$(date -Is 2>/dev/null || date)"
echo "== uname =="
uname -a
echo "uname_r=$(uname -r)"
echo "== boot_id =="
cat /proc/sys/kernel/random/boot_id
echo "== uptime =="
cat /proc/uptime
echo "== cmdline =="
cat /proc/cmdline
echo "== root =="
cat /proc/mounts | head -5
echo "== net =="
ip -4 -o addr 2>/dev/null | sed 's/  */ /g'
ls /sys/class/net/ 2>/dev/null | tr '\n' ' '; echo
echo "== class/mux =="
ls -l /sys/class/mux/ 2>&1
ls /sys/kernel/debug/mux 2>&1
echo "== debug/mux (muxchip props) =="
for d in /sys/class/mux/*; do [ -e "$d" ] || continue; echo "-- $d"; ls "$d" 2>&1; done
echo "== usb_role =="
ls -l /sys/class/usb_role/ 2>&1
for r in /sys/class/usb_role/*; do [ -e "$r" ] || continue; echo "-- $r"; ls "$r" 2>&1 | tr '\n' ' '; echo; echo "   waiting_for_supplier=$(cat $r/waiting_for_supplier 2>&1) role=$(cat $r/role 2>&1)"; done
echo "== typec =="
ls /sys/class/typec/ 2>&1 | tr '\n' ' '; echo
for p in port0 port1; do
  for f in data_role power_role orientation; do
    printf '%s/%s=%s\n' "$p" "$f" "$(cat /sys/class/typec/$p/$f 2>&1)"
  done
  echo "$p-partner present: $(ls -d /sys/class/typec/$p-partner 2>/dev/null | wc -l)  waiting_for_supplier=$(cat /sys/class/typec/$p/waiting_for_supplier 2>&1)"
done
echo "== gpio29 =="
grep -i "gpio29\|gpio-29" /sys/kernel/debug/gpio 2>&1 | head -5
echo "== udc =="
ls /sys/class/udc/ 2>&1 | tr '\n' ' '; echo
for u in /sys/class/udc/*; do [ -e "$u" ] || continue; echo "-- $u state=$(cat $u/state 2>&1) function=$(cat $u/function 2>&1) speed=$(cat $u/current_speed 2>&1)"; done
echo "== gadget configfs =="
ls /sys/kernel/config/usb_gadget/ 2>&1 | tr '\n' ' '; echo
for g in /sys/kernel/config/usb_gadget/*; do [ -e "$g" ] || continue; echo "-- $g UDC=$(cat $g/UDC 2>&1) functions=$(ls $g/functions 2>&1 | tr '\n' ' ')"; done
echo "== dmesg counts =="
D=$(dmesg 2>/dev/null)
echo "devlink_fail=$(printf '%s\n' "$D" | grep -c 'Failed to create device link')"
echo "dep_cycle=$(printf '%s\n' "$D" | grep -c 'Fixed dependency cycle')"
echo "warning=$(printf '%s\n' "$D" | grep -c 'WARNING:')"
echo "panic=$(printf '%s\n' "$D" | grep -ciE 'Kernel panic')"
echo "oops=$(printf '%s\n' "$D" | grep -cE 'Oops|Call trace|Internal error')"
echo "bug=$(printf '%s\n' "$D" | grep -c 'BUG:')"
echo "usb_hs_mux_lines=$(printf '%s\n' "$D" | grep -ciE 'usb-hs-mux|usb_hs_mux|usb-hs-mux-port')"
echo "muxchip_lines=$(printf '%s\n' "$D" | grep -ciE 'mux-controller|muxchip|gpio-mux')"
echo "typec_lines=$(printf '%s\n' "$D" | grep -ciE 'typec|fsa4480|ucsi|PPM init')"
echo "== dmesg filter (usb-hs-mux|mux|typec|fsa4480|ucsi|role-switch|dwc3) =="
printf '%s\n' "$D" | grep -iE 'usb-hs-mux|usb_hs_mux|mux-controller|muxchip|gpio-mux|role-switch|typec|fsa4480|ucsi|PPM init|dwc3' | tail -60
echo "== dmesg errors (panic|oops|BUG|Call trace) =="
printf '%s\n' "$D" | grep -iE 'Kernel panic|Oops|Call trace|Internal error|BUG:' | head -20
echo "== pstore =="
ls -la /sys/fs/pstore/ 2>&1 | head -10
echo "== kprobe/tracing =="
echo "tracing_dir: $(ls -d /sys/kernel/tracing 2>&1)"
echo "kprobe_events: $(ls -l /sys/kernel/tracing/kprobe_events 2>&1)"
echo "debug_tracing: $(ls -d /sys/kernel/debug/tracing 2>&1)"
echo "tracefs_mounted: $(grep -c tracefs /proc/mounts 2>/dev/null)"
echo "available_filter_functions: $(wc -l < /sys/kernel/tracing/available_filter_functions 2>/dev/null)"
echo "== usb_hs_mux symbols in kallsyms =="
grep -E ' (usb_hs_mux_probe|usb_hs_mux_set_role|usb_role_switch_at_endpoint|mux_gpio_probe|fsa4480_probe)$' /proc/kallsyms 2>/dev/null | head -10
echo "== drivers bound =="
for drv in usb-hs-mux gpio-mux; do echo "-- $drv: $(ls -l /sys/bus/platform/drivers/$drv 2>&1 | tr '\n' ' ')"; done
echo "== of_node usb-hs-mux =="
for n in /proc/device-tree/usb-hs-mux /proc/device-tree/mux-controller; do echo "-- $n: $(ls -d $n 2>&1)"; done
echo "== processes =="
ps -eo comm 2>/dev/null | grep -cE '^(waydroid|droidloom|systemd|sshd)$'
ps -eo pid,comm 2>/dev/null | grep -E 'waydroid|droidloom|sshd|agetty' | head -10
echo "== end =="
