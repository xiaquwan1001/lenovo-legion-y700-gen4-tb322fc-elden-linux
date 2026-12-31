#!/bin/sh
# Configure only an unconfigured onboard QCA adapter, never a USB controller.
# Private root-owned file: boot serial, then manufacturer's BT address. No logging of either.
set -eu
export LC_ALL=C
file=${1:?private-input}
[ "$(stat -c '%u:%a' "$file")" = 0:600 ] && [ -f "$file" ] && [ ! -L "$file" ] || exit 64
{
    read -r serial
    read -r address
} < "$file"
case "$serial" in ''|*[!A-Za-z0-9_-]*) exit 64 ;; esac
tr ' ' '\n' < /proc/cmdline | grep -Fxq "androidboot.serialno=$serial" || exit 65
printf '%s\n' "$address" | grep -Eq '^[0-9A-F][048C](:[0-9A-F]{2}){5}$' || exit 65
[ "$address" != 00:00:00:00:00:00 ] || exit 65
node=/sys/firmware/devicetree/base/soc@0/geniqup@8c0000/serial@898000/bluetooth
tr '\000' '\n' < "$node/compatible" | grep -Fxq qcom,wcn7861-bt || exit 65
[ ! -e "$node/local-bd-address" ] || exit 65
config() { timeout 4 btmgmt --index 0 config 2>/dev/null; }
missing() { printf '%s\n' "$1" | awk '/missing options:/{print $3; found++} END{exit found!=1}'; }
show() { timeout 5 bluetoothctl show 2>/dev/null; }
match() { printf '%s\n' "$1" | awk -v a="$address" '$1=="Controller" && toupper($2)==a{n++} END{exit n!=1}'; }
powered() { printf '%s\n' "$1" | grep -Eq '^[[:space:]]*Powered: yes$'; }
i=0
while :; do
    if [ "$(readlink -f /sys/class/bluetooth/hci0/device/of_node)" = "$node" ] && conf=$(config); then
        if printf '%s\n' "$conf" | grep -Eq 'supported options:[[:space:]]+public-address[[:space:]]*$' &&
           printf '%s\n' "$conf" | grep -Eq 'missing options:[[:space:]]+public-address[[:space:]]*$'; then
            break
        fi
        if current=$(show) && printf '%s\n' "$current" | grep -q '^Controller '; then
            echo 'bt-provision: already configured; refusing change'
            exit 65
        fi
    fi
    i=$((i+1)); [ "$i" -lt 60 ] || exit 66
    sleep 1
done
set -- /sys/class/bluetooth/hci[0-9]*
[ "$#" = 1 ] && [ "$1" = /sys/class/bluetooth/hci0 ] || exit 65
controllers=$(timeout 5 bluetoothctl list 2>/dev/null) || exit 65
[ -z "$controllers" ] || exit 65
# Recheck after the BlueZ query. Never infer "unconfigured" from a failed query.
[ "$(readlink -f "$1/device/of_node")" = "$node" ] || exit 65
conf=$(config) || exit 65
printf '%s\n' "$conf" | grep -Eq 'missing options:[[:space:]]+public-address[[:space:]]*$' || exit 65
echo 'bt-provision: missing public-address; no configured controller'
# MGMT Set Public Address also enforces !hdev_is_powered(). Do not power an adapter down.
timeout 8 btmgmt --index 0 public-addr "$address" >/dev/null 2>&1 || exit 67
# Set Public Address queues power_on. WCN7861 repeats its ~23 s UART
# firmware download before BlueZ can publish the configured index. Never
# reissue public-addr while waiting; measure elapsed time, not query count.
seconds() { cut -d. -f1 /proc/uptime; }
start=$(seconds)
while :; do
    if current=$(show) && match "$current"; then break; fi
    now=$(seconds)
    if [ "$((now - start))" -ge 45 ]; then
        echo 'bt-provision: no matching controller within 45s of address configuration' >&2
        exit 68
    fi
    sleep 1
done
if ! powered "$current"; then timeout 10 bluetoothctl power on >/dev/null 2>&1 || exit 69; fi
conf=$(config); remaining=$(missing "$conf"); [ -z "$remaining" ] || exit 70
current=$(show); match "$current" && powered "$current" || exit 71
echo 'bt-provision: missing clear; manufacturer address matched; powered'
