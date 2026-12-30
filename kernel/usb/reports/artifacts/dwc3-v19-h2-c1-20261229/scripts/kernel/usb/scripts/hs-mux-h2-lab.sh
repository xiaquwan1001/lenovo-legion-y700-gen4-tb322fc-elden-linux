#!/usr/bin/env bash
# Single-partner H2 RAM experiment. Run from the repo root, not in parallel.
# B: preflight|pilot|series BUNDLE NEW_RESULTS
# C1: c1-preflight|c1-pulse|c1-timeout BUNDLE NEW_RESULTS (one fault per RAM boot)
# series waits for a human/agent checkpoint (touch NEW_RESULTS/continue) after normal1.
set -euo pipefail
case ${1:-} in
    preflight|pilot|series) plan=$1; variant=b ;;
    c1-preflight|c1-pulse|c1-timeout) plan=${1#c1-}; variant=c1 ;;
    *) exit 2 ;;
esac
bundle=$(realpath -e "${2:?bundle directory}")
out=$(realpath -m "${3:?new run directory}")
here=$(cd "$(dirname "$0")" && pwd)
prod=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb
if [[ $variant = c1 ]]; then
    art=$here/../reports/artifacts/dwc3-v19-h2-c1-20261229
    uts=7.4.0-rc7-h2-c1-1229+
else
    art=$here/../reports/artifacts/dwc3-v19-h2-held-b-20261229
    uts=7.4.0-rc7-h2-held-b-1229+
fi
export TAB=${TAB:-root@192.168.7.1}
unset FB_ALLOW_ACTIVE_A
# shellcheck source=../../../device/scripts/lib-device-lock.sh
source "$here/../../../device/scripts/lib-device-lock.sh"
: "${LOCK_WAIT:=3}"
device_lock_acquire
[[ $(readlink /proc/$$/fd/9) = "$(device_lock_path)" ]] && flock -n 9 || exit 3
# shellcheck source=../../../device/scripts/lib-fastboot.sh
source "$here/../../../device/scripts/lib-fastboot.sh"
mkdir "$out"
exec > >(tee "$out/window.txt") 2>&1
date -Is
echo "device lock=$DEVICE_LOCK_HELD fd=9 pid=$$ variant=$variant plan=$plan"
state() { device/scripts/device-ctl who | awk '/adb 侧/{stop=1} !stop'; }
opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ControlPath=none -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o "HostKeyAlias=${TAB#*@}")
# All interpolated remote args are validated tokens or local constants.
# shellcheck disable=SC2029
run() { timeout -k 2 42 ssh -n "${opts[@]}" "$@"; }
usb() { run "$TAB" "$@"; }
oob() { run "$peer" "$@"; }
put() { timeout -k 2 20 scp -q "${opts[@]}" "$1" "$2:$3"; }
idcmd='head -1 /proc/sys/kernel/random/boot_id'
newdir() {
    remote=$(run "$1" 'mktemp -d /tmp/h2b.XXXXXXXX')
    [[ $remote =~ ^/tmp/h2b\.[a-zA-Z0-9]{8}$ ]]
}
gate() {
    newdir "$TAB"
    put "$here/hs-mux-h2-lab-gate.sh" "$TAB" "$remote/gate.sh"
    put "$here/hs-mux-snapshot.sh" "$TAB" "$remote/snapshot.sh"
    if [[ $1 = post || $1 = reuse ]]; then put "$bundle/h2.sha256" "$TAB" "$remote/h2.sha256"; fi
    usb sh "$remote/gate.sh" "$@" "$variant" | tee "$out/$1.txt"
}
iface() { ip -4 route get "$1" | awk '{for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}'; }
link() {
    local ip4 route nic
    net=$(iface "${TAB#*@}")
    [[ $(basename "$(readlink -f "/sys/class/net/$net/device/driver")") = cdc_ncm ]]
    port=$(readlink -f "/sys/class/net/$net/device/..")
    [[ $(head -1 "$port/speed") = 480 && $(head -1 "/sys/class/net/$net/carrier") = 1 ]]
    ip4=$(usb 'ip -4 -o addr show dev wlan0 scope global' | awk 'NR==1 {split($4,a,"/");print a[1]}')
    [[ $ip4 =~ ^[0-9]+(\.[0-9]+){3}$ ]]
    nic=$(iface "$ip4"); [[ -n $nic && $nic != "$net" ]]
    peer=${TAB%@*}@$ip4
    # shellcheck disable=SC2016
    route=$(oob 'ip -4 route get "${SSH_CONNECTION%% *}"' | awk 'NR==1 {for(i=1;i<NF;i++) if($i=="dev") print $(i+1)}')
    [[ $route = wlan0 && $(oob "$idcmd") = "$1" && $(usb "$idcmd") = "$1" ]]
    echo "OOB host=$nic target=$route boot=$1 NCM=cdc_ncm port=${port##*/}"
}
wait_new() {
    local start=$SECONDS id
    while ((SECONDS-start < 190)); do
        if id=$(timeout 6 ssh -n "${opts[@]}" "$TAB" "$idcmd" 2>"$out/wait.err") && [[ $id =~ ^[a-f0-9-]{36}$ && $id != "$1" ]]; then
            echo "NCM SSH boot=$id after $((SECONDS-start)) s"; now=$id; return 0
        fi
        if grep -qiE 'permission denied|host key verification failed' "$out/wait.err"; then return 2; fi
        sleep 2
    done
    echo 'No new NCM boot ID within 190 s'; return 1
}
watch_port() {
    local last='' cur check=0
    while [[ ! -f $dir/.stop ]]; do
        if [[ ! -d $port ]]; then cur=absent
        else cur="devnum=$(head -1 "$port/devnum" 2>/dev/null || :) speed=$(head -1 "$port/speed" 2>/dev/null || :) carrier=$(head -1 "/sys/class/net/$net/carrier" 2>/dev/null || :)"; fi
        if [[ $cur != "$last" ]]; then echo "$(date -Ins) $cur"; last=$cur; fi
        if [[ $cur = absent && $check = 0 ]]; then
            check=1
            (oob sh "$remote/probe.sh" witness "$ram" "$variant" || echo 'OOB failed') >"$dir/wifi.txt" 2>&1 &
        fi
        sleep 0.04
    done
    wait
}
round() (
    local mode=$1 dir=$out/$1$2 rc=0 watcher n sessions
    mkdir "$dir"
    exec > >(tee "$dir/host.txt") 2>&1
    echo "$(date -Ins) mode=$mode boot=$ram lock=$DEVICE_LOCK_HELD port=${port##*/}"
    # NCM and the last SSH child may still be settling. Only retry these
    # read-only gates; never retry prepare, a failed test or a restore.
    for ((n=0;n<8;n++)); do
        [[ $(oob "$idcmd") = "$ram" ]] || { echo 'boot mismatch'; exit 1; }
        sessions=$(oob 'ss -Hnt state established sport = :22')
        if [[ -n $sessions && $(wc -l <<<"$sessions") = 1 && $sessions != *"${TAB#*@}:22"* &&
              $(iface "${TAB#*@}" 2>/dev/null || :) = "$net" &&
              $(readlink -f "/sys/class/net/$net/device/..") = "$port" ]]; then break; fi
        echo "waiting for exclusive link attempt=$n sessions=$(wc -l <<<"$sessions")"
        sleep 0.4
    done
    (( n < 8 )) || { echo 'link busy'; exit 1; }
    newdir "$peer"
    echo "target=$remote"
    put "$here/hs-mux-h2-lab-device.sh" "$peer" "$remote/probe.sh"
    watch_port >"$dir/port.txt" & watcher=$!
    stop() { touch "$dir/.stop"; wait "$watcher" || :; rm -f "$dir/.stop"; }
    trap stop EXIT
    oob "systemd-run --wait --collect -p RuntimeMaxSec=30s /usr/bin/systemd-inhibit --what=sleep:idle --mode=block --who=h2-lab --why=UDC /bin/sh $remote/probe.sh $mode $ram $variant" || rc=$?
    timeout -k 2 20 scp -q "${opts[@]}" -r "$peer:$remote" "$dir/device"
    cmp "$here/hs-mux-h2-lab-device.sh" "$dir/device/probe.sh"
    sha256sum "$here/hs-mux-h2-lab-device.sh" | cut -d' ' -f1
    rm "$dir/device/probe.sh"
    if [[ -f $dir/device/witnessed ]]; then mv "$dir/device/witnessed" "$dir/device/witnessed.txt"; fi
    tail -6 "$dir/device/run.txt"
    [[ $rc = 0 ]] || exit 1
    if [[ $mode = pulse || $mode = timeout ]]; then
        [[ -f $dir/device/armed && ! -d $port && $(oob "$idcmd") = "$ram" ]]
        echo "$(date -Ins) WLAN SSH fenced boot=$ram USB absent"
        stop; trap - EXIT
        python3 "$here/hs-mux-h2-c1-check.py" "$dir"
        exit 0
    fi
    [[ ! -e $dir/device/armed ]] || exit 1
    for ((n=0;n<15;n++)); do
        if [[ $(iface "${TAB#*@}" 2>/dev/null || :) = "$net" && $(usb "$idcmd" 2>/dev/null || :) = "$ram" ]]; then
            [[ $(readlink -f "/sys/class/net/$net/device/..") = "$port" && $(head -1 "$port/speed") = 480 && $(head -1 "/sys/class/net/$net/carrier") = 1 ]]
            echo "$(date -Ins) NCM SSH same boot=$ram"
            stop; trap - EXIT
            if [[ $mode != observe ]]; then
                if [[ $mode = pulse || $mode = timeout ]]; then
                    python3 "$here/hs-mux-h2-c1-check.py" "$dir"
                else
                    python3 "$here/hs-mux-h2-lab-check.py" "$dir"
                fi
            fi
            exit 0
        fi
        sleep 1
    done
    exit 1
)
# shellcheck disable=SC2329 # EXIT trap
restore() {
    local rc=$? addr=$TAB id reboot_rc=0
    trap - EXIT
    echo "$(date -Ins) restore experiment_rc=$rc"
    if [[ ! -d $port ]] || ! id=$(usb "$idcmd" 2>/dev/null); then
        addr=$peer; id=$(oob "$idcmd")
    fi
    [[ $id = "$ram" && $(run "$addr" uname -r) = "$uts" ]] || { echo 'unexpected kernel before restore'; exit 7; }
    run "$addr" dmesg >"$out/ram-dmesg.log" || rc=1
    run "$addr" sh "$ram_gate/gate.sh" restore "$uts" "$ram" "$variant" || reboot_rc=$?
    echo "normal reboot SSH rc=$reboot_rc"
    wait_new "$ram"; state
    [[ $now != "$old" && $(usb uname -r) = "$prod" ]]
    gate restored "$prod" "$now" || rc=1
    device/scripts/fixture-screen-teardown.sh --out "$out" --name h2 || rc=1
    date -Is; echo "PASS restored production _b experiment_rc=$rc"; exit "$rc"
}
# Compare the unpacked RAM payload to the exact Image that passed QEMU.
grep -Fxq '== FULL-CHAIN PASS (4/4)' "$art/qemu.txt"
(cd "$bundle"; sha256sum -c <(grep -E '^[[:xdigit:]]{64}  (readback/|boot-h2|modules-h2|h2.sha256)' "$art/pack.txt"))
[[ $(gzip -dc "$bundle/readback/kernel" | sha256sum | cut -d' ' -f1) = "$(awk '/\/boot\/Image$/ {print $1}' "$art/qemu.txt")" ]]
state
[[ $(fborphans) = 0 ]]
old=$(usb "$idcmd"); [[ $old =~ ^[a-f0-9-]{36}$ ]]
SER=$(usb 'grep -oE "androidboot.serialno=[[:alnum:]]+" /proc/cmdline | cut -d= -f2')
[[ $SER =~ ^[[:alnum:]]{8}$ ]]; export SER
link "$old"
if [[ ${H2_REUSE_VERIFIED:-0} = 1 ]]; then
    gate reuse "$prod" "$old"
else
    gate pre "$prod" "$old"
fi
if [[ $plan = preflight ]]; then exit 0; fi
list=$(timeout -k 2 8 "$FB" devices); [[ -z $list ]]
if [[ ${H2_REUSE_VERIFIED:-0} != 1 ]]; then
    DEPLOY_ANY_UTS=1 kernel/build/scripts/deploy-modules.sh --bundle "$bundle/modules-h2.tar.gz" --uts "$uts" --target "$TAB"
    gate post "$prod" "$old"
fi
[[ $(fborphans) = 0 ]]
date -Is
# A shutdown can close SSH (255) before the wrapper sees its exit status.
# Never resend reboot, never infer success from SSH loss. Require the same
# serial at the same port and run the normal slot/channel guards regardless.
if ! device/scripts/to-fastboot.sh; then
    echo 'checking for a late bootloader on the original port'
    for ((n=0;n<60;n++)); do
        if [[ -r $port/serial && $(head -1 "$port/serial") = "$SER" ]] && fbdevices "$SER"; then break; fi
        sleep 2
    done
fi
[[ $(head -1 "$port/serial") = "$SER" && $(fborphans) = 0 ]]
device/scripts/fb-boot.sh --check
device/scripts/fb-boot.sh "$bundle/boot-h2.img"
wait_new "$old"
[[ $(usb uname -r) = "$uts" ]] || { state; exit 6; }
ram=$now
newdir "$TAB"; ram_gate=$remote
put "$here/hs-mux-h2-lab-gate.sh" "$TAB" "$ram_gate/gate.sh"
trap restore EXIT
state
# No USB disconnect until both an independent management link and a reboot
# fallback exist. This outer timer also covers a dead host between rounds.
usb 'systemd-run --collect --unit=h2b-outer --on-active=22min /usr/bin/systemctl reboot; systemctl is-active h2b-outer.timer'
for ((n=0;n<45;n++)); do
    if [[ $(usb 'ip -4 -o addr show dev wlan0 scope global 2>/dev/null | wc -l') = 1 ]]; then break; fi
    sleep 2
done
usb 'date -Ins; ls /sys/bus/pci/devices; ls /sys/class/net; readlink -f /sys/class/net/wlan0/device/driver; grep -E "pcie|wcn" /sys/kernel/debug/devices_deferred || :'
gate ram "$uts" "$ram"
link "$ram"
usb 'dmesg' >"$out/before-probe.log"
if grep -E 'WARNING:|BUG:|Oops:|Kernel panic|timed out|SError:' "$out/before-probe.log" | grep -vE 'WARNING: drivers/(clk/clk.c:.* at clk_core_(unprepare|disable)|gpu/drm/drm_vblank.c:1329 at drm_crtc_wait_one_vblank)|msm_dpu ae01000.display-controller: .*vblank wait timed out on crtc 0$'; then exit 1; fi
round observe ''
round normal 1
if [[ $variant = c1 ]]; then
    round high 1
    echo 'checkpoint: review normal1 and high1; 150 s to approve one fault'
    for ((n=0;n<75;n++)); do [[ ! -f $out/continue ]] || break; sleep 2; done
    [[ -f $out/continue ]]
    round "$plan" 1
elif [[ $plan = series ]]; then
    echo 'checkpoint: review normal1; 240 s to approve, else return to production'
    for ((n=0;n<120;n++)); do [[ ! -f $out/continue ]] || break; sleep 2; done
    [[ -f $out/continue ]]
    for ((i=1;i<=10;i++)); do
        for mode in normal connect rebind pm race stale; do
            if [[ $mode = normal && $i = 1 ]]; then continue; fi
            round "$mode" "$i"
        done
    done
fi
