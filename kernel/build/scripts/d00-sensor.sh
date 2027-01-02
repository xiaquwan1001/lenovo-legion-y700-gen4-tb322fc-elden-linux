#!/bin/sh
# D00 only. Run from a new private upload directory; no service start/stop.
# The host must have a receipt for stage before it may request remove.
set -eu
export LC_ALL=C
umask 077
cd "$(dirname "$0")"
[ "$(stat -c %u:%a .)" = 0:700 ]
unit=elden-sensorspd.service
base=/etc/systemd/system
d=$base/$unit.d
s=/usr/local/sbin/elden-sensorspd-ready
c=$d/20-node-ready.conf
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
match() {
    [ ! -L "$1" ] && [ -f "$1" ] && [ "$(stat -c %u:%a:%h "$1")" = "0:$2:1" ] && cmp -s "$1" "$3"
}
sha() { sum=$(sha256sum "$1") || exit 65; printf '%s' "${sum%% *}"; }
prop() { systemctl show -p "$1" --value "$unit"; }
sealed() {
    [ ! -L "$d" ] && [ -d "$d" ] && [ "$(stat -c %u:%a "$d")" = 0:700 ] &&
        [ "$(ls -A1 "$d")" = '.window
20-node-ready.conf' ] && match "$d/.window" 600 seal && match "$s" 755 ready && match "$c" 644 condition
}
empty() {
    absent "$d" && absent "$s" || exit 65
    paths=$(prop DropInPaths); exec_cond=$(prop ExecCondition)
    [ -z "$paths$exec_cond" ]
}
# Bind the actual writer too. A successful preceding SSH call is not sufficient.
[ "$#" = 8 ]
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$2" ]
[ "$(uname -r)" = "$3" ]
[ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
[ "$(sha /proc/cmdline)" = "$4" ]
[ "$(sha /dev/disk/by-partlabel/boot_b)" = "$5" ]
[ "$(sha /boot/grub/grub.cfg)" = "$6" ]
[ "$(findmnt -no SOURCE /)" = "$7" ]
[ "$(sha seal)" = "$8" ]
[ "$(sha "$base/$unit")" = 9d7e4f6480e3fbd250345b51a18d2f9fd6602e2687aaf5d6f2c5fd88e9e84490 ]
[ "$(sha /usr/local/sbin/elden-sensorspd-start)" = f453885d8f4e5141839bc5efa3e898c3337be422126ac5b068f928ddf38d8860 ]
[ "$(sha ready)" = f954f54d7fcc8f63f974c59fad3571dd30cc03d7d33e610528f7fd56abc45618 ]
[ "$(sha condition)" = 01601f8a1102d90bcb8e40826d052f18228a3e3443d3c62ea59fd10b21c41ab6 ]
[ "$(prop User)" = fastrpc ]
[ "$(systemctl is-enabled "$unit")" = enabled ]
absent /etc/elden-vk218-window || exit 65
case $1 in
stage)
    empty
    [ "$(systemctl is-active "$unit")" = active ]
    # The device contract requires ps/comm, not pgrep.
    # shellcheck disable=SC2009
    [ "$(ps -eo comm | grep -cx hexagonrpcd-pat)" = 1 ]
    mkdir -m 700 "$d"
    install -m 600 seal "$d/.window"
    install -m 755 ready "$s"
    install -m 644 condition "$c"
    sealed || exit 65
    systemctl daemon-reload
    [ "$(prop DropInPaths)" = "$c" ]
    prop ExecCondition | grep -Fq "$s"
    echo staged ;;
remove)
    sealed || exit 65
    [ "$(prop DropInPaths)" = "$c" ]
    prop ExecCondition | grep -Fq "$s"
    pid=$(prop MainPID)
    rm -- "$c" "$s" "$d/.window"
    rmdir "$d"
    systemctl daemon-reload
    empty
    [ "$(prop MainPID)" = "$pid" ]
    printf 'removed %s\n' "$pid" ;;
*) exit 64 ;;
esac
