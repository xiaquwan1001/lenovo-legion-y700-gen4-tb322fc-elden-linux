#!/usr/bin/env bash
# Host entry: bash hs-mux-h2-single.sh observe|soft|pm|pmconnect|rebind NEW_OUTPUT_DIR
# Except observe, these disconnect the tablet's NCM + both ACM interfaces.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
case ${1:-} in observe|soft|pm|pmconnect|rebind) mode=$1 ;; *) exit 2 ;; esac
out=${2:?new output directory required}
export TAB=${TAB:-root@192.168.7.1}
# shellcheck source=../../../device/scripts/lib-device-lock.sh
source "$here/../../../device/scripts/lib-device-lock.sh"
LOCK_WAIT=3
device_lock_acquire
mkdir "$out"
exec > >(tee "$out/host.txt") 2>&1
opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ControlPath=none -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3)
# Commands are constant strings or use validated mode and mktemp tokens.
# shellcheck disable=SC2029
usb() { ssh "${opts[@]}" "$TAB" "$@"; }
iface() { ip -4 route get "$1" | awk '{for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}'; }
net=$(iface "${TAB#*@}")
[[ $(basename "$(readlink -f "/sys/class/net/$net/device/driver")") = cdc_ncm ]]
port=$(readlink -f "/sys/class/net/$net/device/..")
[[ -r $port/devnum ]]
boot=$(usb 'head -1 /proc/sys/kernel/random/boot_id')
ip4=$(usb 'ip -4 -o addr show dev wlan0 scope global' | awk 'NR==1 {split($4,a,"/");print a[1]}')
[[ $ip4 =~ ^[0-9]+(\.[0-9]+){3}$ ]]
nic=$(iface "$ip4")
[[ -n $nic && $nic != "$net" ]]
opts+=(-o "HostKeyAlias=${TAB#*@}")
peer=${TAB%@*}@$ip4
# shellcheck disable=SC2029
oob() { ssh "${opts[@]}" "$peer" "$@"; }
# shellcheck disable=SC2016
route=$(oob 'ip -4 route get "${SSH_CONNECTION%% *}"' | awk 'NR==1 {for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}')
[[ $route = wlan0 && $(oob 'head -1 /proc/sys/kernel/random/boot_id') = "$boot" ]]
echo "$(date -Ins) $mode lock=$DEVICE_LOCK_HELD NCM=cdc_ncm port=${port##*/} boot=$boot"
echo "OOB host_dev=$nic target_dev=$route host_key_alias=${TAB#*@} boot_match=yes"
for f in "$port"/*:*/driver; do [[ ! -L $f ]] || basename "$(readlink "$f")"; done
# Don't disrupt a concurrent USB SSH session. All subsequent control uses Wi-Fi.
sessions=$(oob 'ss -Hnt state established sport = :22')
if grep -Fq "${TAB#*@}:22" <<<"$sessions"; then echo 'NCM SSH busy'; exit 1; fi
remote=$(oob 'mktemp -d /tmp/h2.XXXXXXXX')
[[ $remote =~ ^/tmp/h2\.[a-zA-Z0-9]{8}$ ]]
echo "target=$remote"
scp -q "${opts[@]}" "$here/hs-mux-h2-device.sh" "$peer:$remote/probe.sh"
watch_port() {
    local old='' cur='' check=0
    while [[ ! -f $out/.stop ]]; do
        if [[ ! -d $port ]]; then cur=absent
        else cur="devnum=$(head -1 "$port/devnum" 2>/dev/null || :) speed=$(head -1 "$port/speed" 2>/dev/null || :) carrier=$(head -1 "/sys/class/net/$net/carrier" 2>/dev/null || :)"; fi
        if [[ $cur != "$old" ]]; then echo "$(date -Ins) $cur"; old=$cur; fi
        if [[ $cur = absent && $check = 0 ]]; then
            check=1
            (oob 'date -Ins; head -1 /proc/sys/kernel/random/boot_id; grep . /sys/class/udc/a600000.usb/state /sys/bus/platform/devices/a600000.usb/power/runtime_status' || echo 'mid-window SSH failed') >"$out/wifi.txt" 2>&1 &
        fi
        sleep 0.04
    done
    wait
}
watch_port >"$out/port.txt" &
watcher=$!
# shellcheck disable=SC2329 # EXIT trap
stop() { touch "$out/.stop"; wait "$watcher" || :; rm -f "$out/.stop"; }
trap stop EXIT
rc=0
oob "systemd-run --wait --collect -p RuntimeMaxSec=30s /usr/bin/systemd-inhibit --what=sleep:idle --mode=block --who=h2-single --why=UDC /bin/sh $remote/probe.sh $mode" || rc=$?
if (( rc )); then
    echo "target exit=$rc"
    if oob "test -e $remote/armed"; then sleep 39; fi
fi
scp -q "${opts[@]}" -r "$peer:$remote" "$out/device"
sha256sum "$here/hs-mux-h2-device.sh" | cut -d' ' -f1
if cmp "$here/hs-mux-h2-device.sh" "$out/device/probe.sh"; then
    rm "$out/device/probe.sh"
else
    echo 'probe copy differs'; rc=1
fi
for f in run rescue; do
    if [[ -f $out/device/$f.log ]]; then mv "$out/device/$f.log" "$out/device/$f.txt"; fi
done
tail -12 "$out/device/run.txt"
for ((n=0; n<15; n++)); do
    if [[ $(iface "${TAB#*@}") = "$net" && $(usb 'head -1 /proc/sys/kernel/random/boot_id' 2>/dev/null || :) = "$boot" ]]; then
        echo "$(date -Ins) NCM SSH boot_match=yes"
        post=$(usb 'grep . /sys/class/udc/*/state /sys/class/udc/*/current_speed /sys/kernel/config/usb_gadget/g1/UDC /sys/bus/platform/devices/a600000.usb/power/control /sys/bus/platform/devices/a600000.usb/power/runtime_status; ls /sys/class/typec; ls /sys/fs/pstore | wc -l; ls /sys/kernel/tracing/instances; grep -c "h2_" /sys/kernel/tracing/kprobe_events || :')
        echo "$post"
        for expect in state:configured current_speed:high-speed UDC:a600000.usb control:on runtime_status:active; do
            grep -Fq "/$expect" <<<"$post" || rc=1
        done
        [[ $(readlink -f "/sys/class/net/$net/device/..") = "$port" && $(head -1 "$port/speed") = 480 ]] || rc=1
        exit "$rc"
    fi
    sleep 1
done
echo 'NCM did not return; inspect target via WLAN'
exit 1
