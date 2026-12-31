#!/usr/bin/env bash
# H2-C1 experimental UFS-defer + block-witness normal reboot control.
# Run through dev-lease --mode critical; takes the repository bridge flock too.
set -euo pipefail
umask 077
export PYTHONDONTWRITEBYTECODE=1
[[ ! -v H2_BLOCK_PART ]] || { echo 'STOP: H2_BLOCK_PART override forbidden' >&2; exit 2; }
OUT=$(realpath -m "${1:?output directory}")
BUNDLE=$(realpath -e "${2:-device/out/h2-ufs-late/bundle}")
[[ ${DEVICE_LOCK_HELD:-0} = 1 && ${DEV_LEASE_MODE:-} = critical && -n ${DEV_LEASE_SERIAL:-} ]] || {
    echo 'requires dev-lease --mode critical and bridge lock' >&2; exit 2;
}
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
cd "$root"
export TAB=${TAB:-root@192.168.7.1}
unset FB_ALLOW_ACTIVE_A
# shellcheck source=../../../device/scripts/lib-device-lock.sh
source "$here/../../../device/scripts/lib-device-lock.sh"
: "${LOCK_WAIT:=3}"
device_lock_acquire
[[ $(readlink /proc/$$/fd/9) = "$(device_lock_path)" ]] && flock -n 9 || exit 3
# shellcheck source=../../../device/scripts/lib-fastboot.sh
source "$here/../../../device/scripts/lib-fastboot.sh"
mkdir "$OUT"
exec > >(tee "$OUT/window.txt") 2>&1
window_writer=$!
phase=preflight
# Local notification only. Never infer a safe device write from an exit status.
finish_window() {
    local rc=$?
    if ((rc)); then
        printf 'STOP phase=%s rc=%d: retain %s; notify operator; no retry or reboot\n' \
            "$phase" "$rc" "$OUT" | tee "$OUT/STOP.txt" >&2 || :
    fi
    exec 1>&- 2>&-
    wait "$window_writer" || exit 1
    exit "$rc"
}
trap finish_window EXIT
BOOT=$BUNDLE/boot-h2-ufs1.img
MODULE=$BUNDLE/h2_blk_late.ko
UTS=7.4.0-rc7-h2-c1-ufs1+
PROD=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb
VARIANT_KO=$BUNDLE/modules-h2-ufs1.tar.gz
CHALLENGE=$(cat /proc/sys/kernel/random/uuid)
uuid_re='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
valid_uuid() { [[ $1 =~ $uuid_re && $1 != 00000000-0000-0000-0000-000000000000 ]]; }
valid_uuid "$CHALLENGE"
opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ControlPath=none -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o "HostKeyAlias=${TAB#*@}")
run() { timeout -k 2 42 ssh -n "${opts[@]}" "$@"; }
usb() { run "$TAB" "$@"; }
oob() { run "$peer" "$@"; }
put() { timeout -k 2 20 scp -q "${opts[@]}" "$1" "$2:$3"; }
idcmd='head -1 /proc/sys/kernel/random/boot_id'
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
        if id=$(timeout "$((budget < 6 ? budget : 6))" ssh -n "${opts[@]}" "$TAB" "$idcmd" 2>"$OUT/wait.err") && valid_uuid "$id" && [[ $id != "$1" ]] && ((SECONDS-start <= 190)); then
            echo "NCM SSH boot=$id after $((SECONDS-start)) s"; now=$id; return 0
        fi
        ((SECONDS-start < 189)) || break
        sleep 2
    done
    echo 'No new NCM boot ID within 190 s'; return 1
}
wait_wlan() {
    local n
    for ((n=0;n<90;n++)); do
        if [[ $(usb 'ip -4 -o addr show dev wlan0 scope global 2>/dev/null | wc -l' 2>/dev/null || :) = 1 ]]; then return 0; fi
        sleep 2
    done
    echo 'wlan0 has no IPv4 address'; return 1
}
# One POSIX helper per boot, run in a private directory. Repeat identity,
# topology, GPT and *current* full-partition checks inside each write command.
write_guard() {
    cat >"$OUT/guard.sh" <<'GUARD'
#!/bin/sh
set -eu
cd "$(dirname "$0")"
serial=$1 uts=$2 boot=$3 op=$4
[ "$(uname -r)" = "$uts" ]
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
[ "$(grep -oE 'androidboot.serialno=[[:alnum:]]+' /proc/cmdline | cut -d= -f2)" = "$serial" ]
slot=$(qbootctl -a)
[ "$(printf '%s\n' "$slot" | head -1)" = 'Active slot: _b' ]
[ "$(tr '\000' ' ' </proc/device-tree/compatible)" = 'lenovo,elden qcom,sm8750 ' ]
pstore=$(ls -A /sys/fs/pstore)
[ -z "$pstore" ]
if [ "$op" != capture ]; then [ ! -e /sys/module/h2_blk_late ]; fi
p=$(readlink -e /dev/disk/by-partlabel/pstoredump)
printf '%s\n' "$p" | grep -Eq '^/dev/sda[1-9][0-9]*$'
[ -b "$p" ]
[ -b /dev/sda ]
sys=$(readlink -e "/sys/class/block/$(basename "$p")")
[ "$(dirname "$sys")" = "$(readlink -e /sys/class/block/sda)" ]
num=$(head -1 "$sys/partition")
[ "$p" = "/dev/sda$num" ]
grep -Fxq 'PARTNAME=pstoredump' "$sys/uevent"
for node in /dev/sda "$p"; do
    dev=$(stat -c '0x%t 0x%T' "$node")
    # shellcheck disable=SC2086
    mm=$(printf '%d:%d' $dev)
    [ "$mm" = "$(head -1 "/sys/class/block/$(basename "$node")/dev")" ]
    [ "$(blockdev --getss "$node")" = 4096 ]
done
holders=$(ls -A "$sys/holders")
[ -z "$holders" ]
awk -v id="$mm" '$3==id {exit 1}' /proc/self/mountinfo
awk -v p="$p" '$1==p {exit 1}' /proc/swaps
bytes=$(blockdev --getsize64 "$p")
[ "$bytes" = 125829120 ]
[ "$(( $(head -1 "$sys/size") * 512 ))" = "$bytes" ]
start=$(head -1 "$sys/start")
disk=$(blockdev --getsize64 /dev/sda)
sectors=$(head -1 /sys/class/block/sda/size)
[ "$((sectors * 512))" = "$disk" ]
[ "$((disk % 4096))" = 0 ]
[ "$((start % 8))" = 0 ]
geometry="$p $mm $num $((start / 8)) $bytes /dev/sda $disk 4096"
if [ "$op" = probe ]; then printf '%s\n' "$geometry"; exit 0; fi
[ "$geometry" = "$5" ]
# Capture even if the backup or GPT hashes have since changed. The write
# operations below, unlike capture, require both checks to pass again.
if [ "$op" = capture ]; then
    exec dd if="$p" bs=512 count=1 status=none
fi
hash() {
    sum=$(sha256sum "$1") || return 1
    printf '%.64s\n' "$sum"
}
dd if=/dev/sda bs=4096 count=6 status=none >primary
[ "$(hash primary)" = "$6" ]
dd if=/dev/sda bs=4096 skip=$((disk / 4096 - 5)) count=5 status=none >backup
[ "$(hash backup)" = "$7" ]
current=$8
case "$op" in
check) [ "$(hash "$p")" = "$current" ] ;;
arm)
    [ "$(hash h2_blk_late.ko)" = "$9" ]
    [ "$(hash "$p")" = "$current" ]
    insmod ./h2_blk_late.ko boot_id="$boot" challenge="${10}" blkdev="$p" offset=0 debug=1
    rm h2_blk_late.ko
    [ -d /sys/module/h2_blk_late ] ;;
restore)
    [ ! -e /sys/kernel/debug/usb/a600000.usb/h2_hold ]
    [ "$(stat -c %s sector)" = 4096 ]
    [ "$(hash sector)" = "$9" ]
    [ "$(hash "$p")" = "$current" ]
    dd if=sector of="$p" bs=4096 count=1 conv=notrunc,fsync status=none
    hash "$p"
    rm sector ;;
*) exit 1 ;;
esac
GUARD
    helper_sha=$(digest "$OUT/guard.sh")
}
digest() { sha256sum <"$1" | cut -d' ' -f1; }
stage_guard() {
    stage="/tmp/h2-$CHALLENGE-$2"
    usb "mkdir -m 700 '$stage'"
    put "$OUT/guard.sh" "$TAB" "$stage/guard.sh"
    local sum
    sum=$(usb "sha256sum <'$stage/guard.sh'")
    [[ ${sum%% *} = "$helper_sha" ]]
    guard_cmd="sh '$stage/guard.sh' '$SER' '$1' '$2'"
}
# Only accept the 4 KiB UFS layout used by the repository's LUN0 tools.
verify_gpt() {
    python3 - "$OUT" "$geometry" <<'PY'
from pathlib import Path
import struct, sys, zlib, uuid

out = Path(sys.argv[1])
part, dev, num, start, size, disk, capacity, sector = sys.argv[2].split()
block = int(sector)
last = int(capacity) // block - 1

def require(ok):
    if not ok:
        sys.exit('STOP: invalid GPT pair or pstoredump geometry')

def table(name, index, here, other, array):
    raw = (out / name).read_bytes()
    require(len(raw) == (6 if index == 1 else 5) * block)
    header = bytearray(raw[index*block:index*block+92])
    sig, rev, length, crc, reserved, cur, alt, lo, hi, guid, lba, n, width, checksum = \
        struct.unpack('<8sIIIIQQQQ16sQIII', header)
    header[16:20] = bytes(4)
    require((sig, rev, length, reserved) == (b'EFI PART', 65536, 92, 0))
    require(zlib.crc32(header) == crc and guid != bytes(16))
    require((cur, alt, lba) == (here, other, array) and 6 <= lo <= hi < last-4)
    require(1 <= n <= 128 and width == 128)
    offset = (array - (0 if index == 1 else last-4)) * block
    entries = raw[offset:offset+n*width]
    require(len(entries) == n*width and zlib.crc32(entries) == checksum)
    return guid, lo, hi, entries

primary = table('gpt0-primary.bin', 1, 1, last, 2)
require(primary == table('gpt0-backup.bin', 4, last, 1, last-4))
guid, lo, hi, entries = primary
matches = []
for i, (kind, ident, a, b, attrs, label) in enumerate(struct.iter_unpack('<16s16sQQQ72s', entries), 1):
    if kind == bytes(16):
        continue
    if label.decode('utf-16le').rstrip('\0') == 'pstoredump':
        require(i == int(num) and lo <= a <= b <= hi and ident != bytes(16))
        require(a == int(start) and (b-a+1)*block == int(size))
        matches.append(ident)
    else:
        require(b < int(start) or a >= int(start) + int(size)//block)
require(len(matches) == 1)
print('disk_guid=', uuid.UUID(bytes_le=guid), 'partuuid=', uuid.UUID(bytes_le=matches[0]))
PY
}
check_files() {
    [[ $(digest "$OUT/rollback.txt") = "$plan_sha" ]]
    (cd "$OUT" && sha256sum --quiet -c rollback.txt && cmp -n 4096 sector part.backup.img)
}
backup_part() {
    phase=backup
    write_guard
    stage_guard "$PROD" "$old"
    geometry=$(usb "$guard_cmd probe")
    [[ $geometry =~ ^/dev/sda[1-9][0-9]*' '[0-9]+:[0-9]+' '[0-9]+' '[0-9]+' 125829120 /dev/sda '[1-9][0-9]{7,13}' 4096'$ ]]
    local capacity fingerprint guids
    read -r part _ _ _ _ _ capacity _ <<<"$geometry"
    usb 'dd if=/dev/sda bs=4096 count=6 status=none' >"$OUT/gpt0-primary.bin"
    usb "dd if=/dev/sda bs=4096 skip=$((capacity/4096-5)) count=5 status=none" >"$OUT/gpt0-backup.bin"
    guids=$(verify_gpt)
    fingerprint=$(printf %s "$SER" | sha256sum | cut -d' ' -f1)
    usb "dd if=$part bs=1M status=none" >"$OUT/part.backup.img"
    [[ $(stat -c %s "$OUT/part.backup.img") = 125829120 ]]
    original=$(digest "$OUT/part.backup.img")
    echo "$original" >"$OUT/part.orig.sha256"
    primary=$(digest "$OUT/gpt0-primary.bin")
    secondary=$(digest "$OUT/gpt0-backup.bin")
    head -c 4096 "$OUT/part.backup.img" >"$OUT/sector"
    sector_sha=$(digest "$OUT/sector")
    cat >"$OUT/rollback.txt" <<EOF
# prod=$PROD slot=_b boot=$old serial_sha256=$fingerprint challenge=$CHALLENGE
# pstoredump: path dev_t number start_LBA bytes disk disk_bytes LBA_bytes
# $geometry
# $guids
# Only on verified same production device, GPT and matching tail: restore
# part.backup.img[0:4096] (sector) to $part offset 0, fsync, verify full SHA.
# Otherwise STOP, retain this directory, notify operator. Never rewrite GPT.
$original  part.backup.img
$sector_sha  sector
$primary  gpt0-primary.bin
$secondary  gpt0-backup.bin
$helper_sha  guard.sh
EOF
    plan_sha=$(digest "$OUT/rollback.txt")
    sync "$OUT"/{rollback.txt,guard.sh,part.backup.img,sector,gpt0-*.bin} "$OUT"
    check_files
    usb "$guard_cmd check '$geometry' $primary $secondary $original"
    echo "BACKUP pstoredump bytes=125829120 sha256=$original plan=$plan_sha"
}
# Evidence quality and attribution are separate. Even a rejected LINE must
# be from this run (or the exact ARM) before we may undo our own write.
attribute_frame() {
    python3 - "$here" "$OUT" "$ram" "$CHALLENGE" <<'PY'
from pathlib import Path
import sys, uuid, zlib
sys.path.insert(0, sys.argv[1])
from h2_ufs_late_frame import FRAME, LINE, SLOT_BYTES
out = Path(sys.argv[2])
slot = (out / 'line.bin').read_bytes()
if slot == (out / 'arm.bin').read_bytes():
    print('ARM only')
    sys.exit(0)
if len(slot) != SLOT_BYTES:
    sys.exit('STOP: incomplete sector')
v, kind, n, boot, token, *_, data, crc = FRAME.unpack_from(slot)
if not (v == 1 and kind in (LINE, 3) and n <= len(data) and not any(data[n:])
        and not any(slot[FRAME.size:]) and zlib.crc32(slot[:FRAME.size-4]) == crc
        and boot == uuid.UUID(sys.argv[3]).bytes and token == uuid.UUID(sys.argv[4]).bytes):
    sys.exit('STOP: sector ownership uncertain')
PY
}
restore_part() {
    phase=restore-gate
    check_files
    [[ $(digest "$OUT/arm.bin") = "$arm_sha" && $(digest "$OUT/line.bin") = "$line_sha" ]]
    attribute_frame
    local current readback
    current=$({ cat "$OUT/line.bin" && tail -c +513 "$OUT/part.backup.img"; } | sha256sum | cut -d' ' -f1)
    echo "pre_restore_expected=$current" >"$OUT/restore.txt"
    put "$OUT/sector" "$TAB" "$stage/sector"
    # Repeat all live guards after staging. No retry, including on lost ACK.
    check_files
    phase=restore-or-readback
    readback=$(usb "$guard_cmd restore '$geometry' $primary $secondary $current $sector_sha")
    echo "readback=$readback expected=$original" >>"$OUT/restore.txt"
    [[ $readback = "$original" ]]
    echo "PASS pstoredump restored sha256=$readback"
}
ram_gate() {
    local uts=$1 boot=$2
    usb "set -eu
[ \"\$(uname -r)\" = '$uts' ]
[ \"\$(head -1 /proc/sys/kernel/random/boot_id)\" = '$boot' ]
[ \"\$(qbootctl -a | head -1)\" = 'Active slot: _b' ]
[ \"\$(tr '\\000' ' ' </proc/device-tree/compatible)\" = 'lenovo,elden qcom,sm8750 ' ]
[ -e /sys/class/typec/port0-partner ]
[ ! -e /sys/class/typec/port1-partner ]
grep -Fq '[device]' /sys/class/typec/port0/data_role
grep -Fq '[sink]' /sys/class/typec/port0/power_role
u=/sys/class/udc/a600000.usb
[ \"\$(head -1 \"\$u/state\")\" = configured ]
[ \"\$(head -1 \"\$u/current_speed\")\" = high-speed ]
[ \"\$(head -1 /sys/class/power_supply/qcom-battmgr-bat/capacity)\" -ge 40 ]
pstore=\$(ls -A /sys/fs/pstore)
[ -z \"\$pstore\" ]
instances=\$(ls -A /sys/kernel/tracing/instances)
probes=\$(head -1 /sys/kernel/tracing/kprobe_events)
[ -z \"\$instances\" ]
[ -z \"\$probes\" ]
[ ! -e /sys/module/h2_blk_late ]
for cfg in USB_DWC3_H2_LAB PROVE_LOCKING LOCKDEP DEBUG_ATOMIC_SLEEP; do
    zgrep -Fx \"CONFIG_\${cfg}=y\" /proc/config.gz
done
grep -Eq 'debug_locks: +1$' /proc/lockdep_stats
systemctl mask --runtime gpu-devfreq-tune.service >/dev/null
systemctl stop gpu-devfreq-tune.service 2>/dev/null || :
df_state=\$(systemctl is-enabled gpu-devfreq-tune.service 2>/dev/null || :)
df_proc=\$(ps -eo comm | grep -cx gpu-devfreq-tun || :)
echo \"devfreq_state=\$df_state devfreq_proc=\$df_proc\"
echo PASS ram" | tee "$OUT/ram.txt"
}
prod_gate() {
    local uts=$1 boot=$2 label=$3
    usb "set -eu
[ \"\$(uname -r)\" = '$uts' ]
[ \"\$(head -1 /proc/sys/kernel/random/boot_id)\" = '$boot' ]
[ \"\$(qbootctl -a | head -1)\" = 'Active slot: _b' ]
[ \"\$(tr '\\000' ' ' </proc/device-tree/compatible)\" = 'lenovo,elden qcom,sm8750 ' ]
pstore=\$(ls -A /sys/fs/pstore)
[ -z \"\$pstore\" ]
[ ! -e /sys/kernel/debug/usb/a600000.usb/h2_hold ]
[ -e /sys/class/typec/port0-partner ]
[ ! -e /sys/class/typec/port1-partner ]
grep -Fq '[device]' /sys/class/typec/port0/data_role
grep -Fq '[sink]' /sys/class/typec/port0/power_role
u=/sys/class/udc/a600000.usb
[ \"\$(head -1 \"\$u/state\")\" = configured ]
[ \"\$(head -1 \"\$u/current_speed\")\" = high-speed ]
[ \"\$(head -1 /sys/class/power_supply/qcom-battmgr-bat/capacity)\" -ge 40 ]
echo PASS $label" | tee "$OUT/$label.txt"
}
# Verify local inputs against the pinned manifest.
(cd "$BUNDLE" && sha256sum -c --quiet SHA256SUMS && echo "PASS local bundle hashes")
echo "boot image=$BOOT sha256=$(sha256sum "$BOOT" | cut -d' ' -f1)"
date -Is
old=$(usb "$idcmd"); valid_uuid "$old"
[[ $(usb uname -r) = "$PROD" ]]
SER=$(usb 'grep -oE "androidboot.serialno=[[:alnum:]]+" /proc/cmdline | cut -d= -f2')
[[ $SER =~ ^[[:alnum:]]{8}$ && $SER = "${DEV_LEASE_SERIAL:-$SER}" ]]
export SER
state() { device/scripts/device-ctl who | awk '/adb 侧/{stop=1} !stop'; }
state
[[ $(fborphans) = 0 ]]
wait_wlan
link "$old"
prod_gate "$PROD" "$old" pre
backup_part
phase=deploy-and-ram-boot
# Deploy variant modules under the new UTS.
# shellcheck disable=SC2016
free_k=$(usb 'df -Pk /lib/modules | awk "NR==2{print \$4}"')
(( free_k >= 1048576 ))
DEPLOY_ANY_UTS=1 kernel/build/scripts/deploy-modules.sh --bundle "$VARIANT_KO" --uts "$UTS" --target "$TAB" | tee "$OUT/deploy.txt"
put "$BUNDLE/h2.sha256" "$TAB" "/lib/modules/$UTS/h2.sha256"
usb "cd /lib/modules/$UTS && [ \$(wc -l <h2.sha256) -eq 1516 ] && sha256sum -c --quiet h2.sha256 && echo 'PASS variant modules 1516/1516'" | tee -a "$OUT/deploy.txt"
# RAM boot the variant image.
list=$(timeout -k 2 8 "$FB" devices); [[ -z $list ]]
if ! device/scripts/to-fastboot.sh; then
    echo 'checking for late bootloader'; for ((n=0;n<60;n++)); do
        if [[ -r $port/serial && $(head -1 "$port/serial") = "$SER" ]] && fbdevices "$SER"; then break; fi; sleep 2; done
fi
[[ $(head -1 "$port/serial") = "$SER" && $(fborphans) = 0 ]]
device/scripts/fb-boot.sh --check
device/scripts/fb-boot.sh "$BOOT"
wait_new "$old"
ram=$now
[[ $(usb uname -r) = "$UTS" ]]
state
wait_wlan
link "$ram"
ram_gate "$UTS" "$ram"
phase=arm-gate
check_files
stage_guard "$UTS" "$ram"
module_sha=$(digest "$MODULE")
put "$MODULE" "$TAB" "$stage/h2_blk_late.ko"
check_files
phase=arm
# A failed insmod may already have written ARM. Save whatever is readable,
# but do not reboot or attempt to undo a live writer in RAM.
arm_rc=0
usb "$guard_cmd arm '$geometry' $primary $secondary $original $module_sha $CHALLENGE" || arm_rc=$?
echo "arm command rc=$arm_rc"
usb "$guard_cmd capture '$geometry'" >"$OUT/arm.bin"
((arm_rc == 0))
arm_sha=$(digest "$OUT/arm.bin")
python3 "$here/h2-ufs-late-verify.py" --frame "$OUT/arm.bin" --kind arm --boot "$ram" --challenge "$CHALLENGE" 2>&1 | tee "$OUT/arm.txt"
link "$ram"
check_files
phase=normal-reboot
printf 'request=%s boot=%s via=wlan0 challenge=%s\n' "$(date -Ins)" "$ram" "$CHALLENGE" >"$OUT/reboot-request.txt"
sync "$OUT"/{arm.bin,arm.txt,reboot-request.txt} "$OUT"
rc=0
requested=$SECONDS
run "$peer" "set -eu; [ \"\$($idcmd)\" = '$ram' ]; sync; systemctl reboot" || rc=$?
echo "normal reboot SSH rc=$rc"
phase=await-production
wait_new "$ram" "$requested"
prod=$now
[[ $prod != "$old" && $prod != "$ram" ]]
[[ $(usb uname -r) = "$PROD" ]]
state
prod_gate "$PROD" "$prod" restored
phase=capture
stage_guard "$PROD" "$prod"
usb "$guard_cmd capture '$geometry'" >"$OUT/line.bin"
line_sha=$(digest "$OUT/line.bin")
line_rc=0
python3 "$here/h2-ufs-late-verify.py" --frame "$OUT/line.bin" --kind line --boot "$ram" \
    --challenge "$CHALLENGE" --arm-frame "$OUT/arm.bin" >"$OUT/line.txt" 2>&1 || line_rc=$?
cat "$OUT/line.txt"
printf 'reboot_rc=%s verify_rc=%s arm=%s line=%s\n' "$rc" "$line_rc" "$arm_sha" "$line_sha" >"$OUT/result.txt"
sync "$OUT"/{line.bin,line.txt,result.txt} "$OUT"
restore_part
phase=final-state
wait_wlan
link "$prod"
device/scripts/fixture-screen-teardown.sh --out "$OUT" --name h2ufs | tee "$OUT/screen.txt"
state
phase=evidence
((line_rc == 0)) || exit 4
((rc == 0)) || exit 5
echo "PASS UFS-defer normal reboot control old=$old ram=$ram prod=$prod"
