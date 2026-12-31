#!/usr/bin/env bash
# Single-partner H2 RAM experiment. Run from the repo root, not in parallel.
# B: preflight|pilot|series BUNDLE NEW_RESULTS
# C1: c1-preflight|c1-control|c1-pulse|c1-timeout BUNDLE NEW_RESULTS
# c1-control: existing modules only, observe/normal/high, WLAN reboot with NCM up, no fault.
# H2_SHUTDOWN_SAMPLE=1: observe control or a separately approved C1 terminal round.
# series waits for a human/agent checkpoint (touch NEW_RESULTS/continue) after normal1.
set -euo pipefail
case ${1:-} in
    preflight|pilot|series) plan=$1; variant=b ;;
    c1-preflight|c1-control|c1-pulse|c1-timeout) plan=${1#c1-}; variant=c1 ;;
    *) exit 2 ;;
esac
if [[ $plan = control && ${H2_REUSE_VERIFIED:-0} != 1 ]]; then
    echo 'c1-control requires H2_REUSE_VERIFIED=1 and the verified C1 modules' >&2; exit 2
fi
control_ready=0
bundle=$(realpath -e "${2:?bundle directory}")
out=$(realpath -m "${3:?new run directory}")
[[ -n ${H2_BOOT_IMAGE:-} && -z ${H2_BOOT_SHA256:-} ]] && {
    echo 'H2_BOOT_IMAGE requires H2_BOOT_SHA256' >&2; exit 2;
}
[[ -z ${H2_BOOT_SHA256:-} || ${H2_BOOT_SHA256} =~ ^[[:xdigit:]]{64}$ ]] || {
    echo 'H2_BOOT_SHA256 must be 64 hexadecimal characters' >&2; exit 2;
}
here=$(cd "$(dirname "$0")" && pwd)
forensic=$here/../../../forensic/scripts
sample=${H2_SHUTDOWN_SAMPLE:-0}
sample_started=0
trace_started=0
if [[ $sample != 0 ]]; then
    [[ $sample = 1 && $plan =~ ^(control|pulse|timeout)$ && ${DEV_LEASE_MODE:-} = critical && -n ${DEV_LEASE_SERIAL:-} ]] || exit 2
fi
if [[ $plan =~ ^(pulse|timeout)$ ]]; then
    [[ $sample = 1 && ${H2_REUSE_VERIFIED:-0} = 1 && ${DEVICE_LOCK_HELD:-0} = 1 ]] || {
        echo 'terminal C1 requires sampling, verified modules and the critical bridge lock' >&2; exit 2;
    }
fi
boot_image=$(realpath -e "${H2_BOOT_IMAGE:-$bundle/boot-h2.img}")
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
if [[ $sample = 1 ]]; then
    "${MUSL_CC:-$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc}" \
        -static -O2 -Wall -Wextra -Werror -o "$out/sampler" "$forensic/shutdown-sample.c"
    sample_sha=$(sha256sum "$out/sampler" | cut -d' ' -f1)
    if [[ $plan != control ]]; then
        "${MUSL_CC:-$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc}" \
            -static -O2 -Wall -Wextra -Werror -o "$out/drain" "$here/hs-mux-h2-shutdown-trace.c"
        trace_sha=$(sha256sum "$out/drain" | cut -d' ' -f1)
    fi
fi
exec > >(tee "$out/window.txt") 2>&1
window_writer=$!
# tee inherits the lease descriptor. On success close the pipe and reap it before
# dev-lease checks for unfinished descendants. Failures still require recovery.
finish_window() {
    exec 1>&- 2>&-
    wait "$window_writer"
}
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
arm_sample() {
    put "$forensic/shutdown-sample.sh" "$peer" "$ram_gate/sampler.sh"
    put "$out/sampler" "$peer" "$ram_gate/sampler"
    if [[ $plan != control ]]; then
        put "$here/hs-mux-h2-shutdown-trace.sh" "$peer" "$ram_gate/drain.sh"
        put "$out/drain" "$peer" "$ram_gate/drain"
        put "$forensic/boot-shutdown-history.sh" "$peer" "$ram_gate/history.sh"
        oob sh "$ram_gate/drain.sh" "$ram" "$trace_sha" | tee "$out/trace-arm.txt"
        trace_started=1
    fi
    oob sh "$ram_gate/sampler.sh" start "$ram" "$uts" "$sample_sha" | tee "$out/sample-arm.txt"
    sample_started=1
}
read_sample() (
    # Use a fresh production tmpdir from gate restored. Keep the root-only
    # ext4 log on transfer failure; remove only after matching both hashes.
    set -e
    put "$forensic/shutdown-sample.sh" "$TAB" "$remote/sampler.sh"
    put "$forensic/boot-shutdown-history.sh" "$TAB" "$remote/history.sh"
    usb sh "$remote/sampler.sh" readback "$ram" "$now" >"$out/sample-readback.txt"
    timeout -k 2 20 scp -q "${opts[@]}" "$TAB:/var/tmp/elden-shutdown-$ram/samples" "$out/samples.txt"
    digest=$(sha256sum "$out/samples.txt" | cut -d' ' -f1)
    grep -Fx "boot=$ram current=$now unit=absent bytes=$(stat -c %s "$out/samples.txt") sha256=$digest" "$out/sample-readback.txt"
    usb sh "$remote/sampler.sh" clean "$ram" "$now" "$digest" | tee -a "$out/sample-readback.txt"
    usb sh "$remote/history.sh" "$ram" "$now" >"$out/sample-history.txt"
)
read_trace() (
    set -e
    put "$here/hs-mux-h2-shutdown-trace.sh" "$TAB" "$remote/drain.sh"
    usb sh "$remote/drain.sh" "$ram" readback "$now" >"$out/trace-readback.txt"
    timeout -k 2 20 scp -q "${opts[@]}" "$TAB:/var/tmp/elden-h2-trace-$ram" "$out/trace.txt"
    digest=$(sha256sum "$out/trace.txt" | cut -d' ' -f1)
    grep -Fx "boot=$ram current=$now unit=absent bytes=$(stat -c %s "$out/trace.txt") sha256=$digest" "$out/trace-readback.txt"
    usb sh "$remote/drain.sh" "$ram" clean "$now" "$digest" | tee -a "$out/trace-readback.txt"
)
# shellcheck source=hs-mux-h2-live.sh
source "$here/hs-mux-h2-live.sh"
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
    local start=${2:-$SECONDS} id budget
    while ((SECONDS-start < 190)); do
        budget=$((start+190-SECONDS))
        ((budget > 0)) || break
        if id=$(timeout "$((budget < 6 ? budget : 6))" ssh -n "${opts[@]}" "$TAB" "$idcmd" 2>"$out/wait.err") && [[ $id =~ ^[a-f0-9-]{36}$ && $id != "$1" ]] && ((SECONDS-start <= 190)); then
            echo "NCM SSH boot=$id after $((SECONDS-start)) s"; now=$id; return 0
        fi
        if grep -qiE 'permission denied|host key verification failed' "$out/wait.err"; then return 2; fi
        ((SECONDS-start < 189)) || break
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
    local observer=none
    if [[ $trace_started = 1 ]]; then observer=trace; fi
    oob "systemd-run --wait --collect -p RuntimeMaxSec=30s /usr/bin/systemd-inhibit --what=sleep:idle --mode=block --who=h2-lab --why=UDC /bin/sh $remote/probe.sh $mode $ram $variant $observer" || rc=$?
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
        mv "$dir/device/armed" "$dir/device/armed.txt"
        stop; trap - EXIT
        # The EXIT trap has not rebooted yet: only the trace exists.
        python3 "$here/hs-mux-h2-c1-check.py" --trace-only "$dir"
        exit 0
    fi
    [[ ! -e $dir/device/armed ]] || exit 1
    for ((n=0;n<15;n++)); do
        if [[ $(iface "${TAB#*@}" 2>/dev/null || :) = "$net" && $(usb "$idcmd" 2>/dev/null || :) = "$ram" ]]; then
            [[ $(readlink -f "/sys/class/net/$net/device/..") = "$port" && $(head -1 "$port/speed") = 480 && $(head -1 "/sys/class/net/$net/carrier") = 1 ]]
            echo "$(date -Ins) NCM SSH same boot=$ram"
            stop; trap - EXIT
            if [[ $mode != observe || $variant = c1 ]]; then
                python3 "$here/hs-mux-h2-lab-check.py" "$dir"
            fi
            exit 0
        fi
        sleep 1
    done
    exit 1
)
# shellcheck disable=SC2329 # EXIT trap
restore() {
    local rc=$? addr=$TAB id='' reboot_rc=0
    trap - EXIT
    echo "$(date -Ins) restore experiment_rc=$rc"
    if [[ $control_ready = 1 ]]; then
        # A successful control needs both transports. Still restore on a lost witness.
        if [[ -d $port ]] && [[ $(usb "$idcmd") = "$ram" ]] && [[ $(oob "$idcmd") = "$ram" ]]; then
            addr=$peer; id=$ram
            echo "control NCM online boot=$ram reboot_via=wlan0"
        else
            echo 'FAIL control link before restore'; rc=1
        fi
    fi
    if [[ -z ${id:-} ]] && { [[ ! -d $port ]] || ! id=$(usb "$idcmd" 2>/dev/null); }; then
        addr=$peer; id=$(oob "$idcmd")
    fi
    [[ $id = "$ram" && $(run "$addr" uname -r) = "$uts" ]] || { echo 'unexpected kernel before restore'; exit 7; }
    run "$addr" dmesg >"$out/ram-dmesg.log" || rc=1
    local t0=$SECONDS observer wait_rc=0
    if [[ $trace_started = 1 ]]; then
        [[ $addr = "$peer" && ! -d $port ]] || rc=1
        printf 'request=%s boot=%s via=%s\n' "$(date -Ins)" "$ram" "$([[ $addr = "$peer" ]] && echo wlan0 || echo ncm)" >"$out/reboot-request.txt"
    fi
    if [[ $sample_started = 1 && $plan =~ ^(pulse|timeout)$ ]]; then
        # Don't wait for the reboot SSH to close before observing the old boot.
        watch_sample_live "$t0" >"$out/sample-live-window.txt" 2>&1 & observer=$!
    fi
    run "$addr" sh "$ram_gate/gate.sh" restore "$uts" "$ram" "$variant" || reboot_rc=$?
    echo "normal reboot SSH rc=$reboot_rc"
    if [[ -n ${observer:-} ]]; then
        wait_new "$ram" "$t0" || wait_rc=$?
        wait "$observer" || echo 'WARNING check sample-live-window.txt for missing evidence'
        ((wait_rc == 0)) || exit "$wait_rc"
    else
        wait_new "$ram"
    fi
    state
    [[ $now != "$old" && $(usb uname -r) = "$prod" ]]
    local restore_failed=0
    gate restored "$prod" "$now" || restore_failed=1
    device/scripts/fixture-screen-teardown.sh --out "$out" --name h2 || restore_failed=1
    if ((restore_failed)); then
        echo "FAIL production gate or screen teardown experiment_rc=$rc"; exit 1
    fi
    if [[ $sample_started = 1 ]]; then
        # Run as a simple command so the subshell's errexit is not suppressed.
        read_sample
    fi
    if [[ $trace_started = 1 ]]; then read_trace; fi
    if [[ $variant = c1 && $rc = 0 ]]; then
        if [[ $plan = control ]]; then
            python3 "$here/hs-mux-h2-c1-check.py" --wlan-control "$out" || rc=1
        else
            python3 "$here/hs-mux-h2-c1-check.py" "$out/${plan}1" || rc=1
        fi
    fi
    date -Is; echo "PASS restored production _b experiment_rc=$rc"
    finish_window || rc=1
    exit "$rc"
}
# Compare the unpacked RAM payload to the exact Image that passed QEMU.
grep -Fxq '== FULL-CHAIN PASS (4/4)' "$art/qemu.txt"
packfile=$art/pack.txt
if [[ $variant = c1 ]]; then
    packfile=$(python3 "$here/hs-mux-h2-a1-check.py" --c1-pack)
    printf 'C1 pack=%s\n' "$(basename "$(dirname "$packfile")")"
fi
pack_expected=$(awk '$2 == "boot-h2.img" {print $1}' "$packfile")
[[ $pack_expected =~ ^[[:xdigit:]]{64}$ ]]
expected_boot=${H2_BOOT_SHA256:-$pack_expected}
[[ $(sha256sum "$boot_image" | cut -d' ' -f1) = "$expected_boot" ]] || {
    echo "boot image SHA-256 mismatch: $boot_image" >&2; exit 1;
}
if [[ $variant = c1 ]]; then
    python3 "$here/hs-mux-h2-a1-check.py" --ram-image "$bundle/boot-h2.img" "$boot_image"
fi
printf 'boot image=%s sha256=%s\n' "$boot_image" "$expected_boot"
(cd "$bundle"; sha256sum -c <(grep -E '^[[:xdigit:]]{64}  (readback/|modules-h2|h2.sha256)' "$packfile"))
[[ $(gzip -dc "$bundle/readback/kernel" | sha256sum | cut -d' ' -f1) = "$(awk '/\/boot\/Image$/ {print $1}' "$art/qemu.txt")" ]]
state
[[ $(fborphans) = 0 ]]
old=$(usb "$idcmd"); [[ $old =~ ^[a-f0-9-]{36}$ ]]
SER=$(usb 'grep -oE "androidboot.serialno=[[:alnum:]]+" /proc/cmdline | cut -d= -f2')
[[ $SER =~ ^[[:alnum:]]{8}$ && $SER = "${DEV_LEASE_SERIAL:-$SER}" ]]; export SER
link "$old"
if [[ ${H2_REUSE_VERIFIED:-0} = 1 ]]; then
    gate reuse "$prod" "$old"
else
    gate pre "$prod" "$old"
fi
if [[ $plan = preflight ]]; then finish_window; exit 0; fi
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
device/scripts/fb-boot.sh "$boot_image"
wait_new "$old"
[[ $(usb uname -r) = "$uts" ]] || { state; exit 6; }
ram=$now
# Timer gate and history reader must not depend on tmp.mount surviving shutdown.
ram_gate=$(usb 'mktemp -d /run/h2b.XXXXXXXX')
[[ $ram_gate =~ ^/run/h2b\.[a-zA-Z0-9]{8}$ ]]
put "$here/hs-mux-h2-lab-gate.sh" "$TAB" "$ram_gate/gate.sh"
trap restore EXIT
state
# No USB disconnect until both an independent management link and a reboot
# fallback exist. This outer timer also covers a dead host between rounds.
usb "systemd-run --collect --unit=h2b-outer --on-active=22min /bin/sh $ram_gate/gate.sh restore $uts $ram $variant && systemctl is-active h2b-outer.timer"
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
    link "$ram"
    if [[ $plan = control ]]; then
        if [[ $sample = 1 ]]; then arm_sample; fi
        control_ready=1
        exit 0
    fi
    echo 'checkpoint: review normal1 and high1; 150 s to approve one fault'
    for ((n=0;n<75;n++)); do [[ ! -f $out/continue ]] || break; sleep 2; done
    [[ -f $out/continue ]]
    # The observer itself lasts only 150 s. Don't spend it waiting at the checkpoint.
    link "$ram"
    if [[ $sample = 1 ]]; then
        usb 'head -1 /proc/cmdline' >"$out/ram-cmdline.txt"
        sha256sum "$out/ram-cmdline.txt" | cut -d' ' -f1 >"$out/ram-cmdline.sha256"
        python3 "$here/hs-mux-h2-a1-check.py" --ram-image "$bundle/boot-h2.img" "$boot_image" "$out/ram-cmdline.txt"
        arm_sample
    fi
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
