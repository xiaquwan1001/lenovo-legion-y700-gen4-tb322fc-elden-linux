#!/bin/sh
# Offline peer only. No creation/reset of grants here. All actors must use this
# protocol, the original upload and the same private, append-only round directory.
set -eu
export LC_ALL=C
umask 077
[ "$PWD" = /tmp/d00-guard.test000001 ] && [ -f /in/admission-test ] &&
    [ ! -e /sys ] && [ ! -e /run ] && [ "$#" = 10 ] || exit 64
op=$1 lock=$2 anchor=$3
shift 3
case $op in stage|close|inspect) ;; *) exit 64 ;; esac
round=/work/admission
unit=elden-sensorspd.service
d=/etc/systemd/system/$unit.d
helper=/usr/local/sbin/elden-sensorspd-ready
condition=$d/20-node-ready.conf
extra=/in/distro/packaging/elden-userland/extra

deny() { printf '%s\n' "$1" >&2; exit "$2"; }
unknown() { deny state-unknown 66; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
# A tool may print the expected line before failing. Check its own status,
# not just the exit code of the enclosing test. Keep the line terminator.
line_is() {
    expected=$1
    shift
    answer=$("$@" && printf .) || return 1
    [ "$answer" = "$expected
." ]
}
private() { [ ! -L "$1" ] && [ -d "$1" ] && line_is 0:0:700 stat -c %u:%g:%a "$1"; }
regular() {
    [ ! -L "$1" ] && [ -f "$1" ] && line_is "0:0:$2:1" stat -c %u:%g:%a:%h "$1"
}
# Exact set in C glob order (ordinary, then hidden), including dangling links.
entries() {
    folder=$1
    shift
    for item in "$folder"/* "$folder"/.[!.]* "$folder"/..?*; do
        if absent "$item"; then continue; fi
        [ "$#" -gt 0 ] && [ "${item##*/}" = "$1" ] || return 1
        shift
    done
    [ "$#" -eq 0 ]
}
sha_is() {
    sum=$(sha256sum "$1") || return 1
    [ "${sum%% *}" = "$2" ]
}
property() {
    # Preserve the trailing LF; the fixture returns zero bytes when absent.
    value=$(systemctl show -p "$1" --value "$unit" && printf .) || return 1
    [ "$value" = "$2." ]
}
empty() { absent "$d" && absent "$helper"; }
decision() {
    if entries "$round" "$1" grant && private "$round/$1"; then entries "$round/$1"; else return 1; fi
}

if ! private . || ! regular seal 600; then deny object-drift 65; fi
exec 8<seal
if flock -xn -E 75 8; then :; else
    case $? in 75) deny busy 75 ;; *) unknown ;; esac
fi
# Nothing checked before this point grants admission. Recheck the open object,
# the visible name, identity and the explicit positive grant under this flock.
same_objects() {
    line_is "$lock:0:0:600:1" stat -Lc %d:%i:%u:%g:%a:%h /proc/self/fd/8 &&
        regular seal 600 && line_is "$lock" stat -c %d:%i seal &&
        private "$round" && line_is "$anchor" stat -c %d:%i "$round"
}
same_round() {
    sha_is /proc/self/fd/8 "$7" && line_is "$1" head -1 /proc/sys/kernel/random/boot_id &&
        line_is "$2" uname -r && line_is 'Active slot: _b' qbootctl -a &&
        sha_is /proc/cmdline "$3" && sha_is /dev/disk/by-partlabel/boot_b "$4" &&
        sha_is /boot/grub/grub.cfg "$5" && line_is "$6" findmnt -no SOURCE /
}
originals() {
    private . && entries . condition ready seal sensor && regular sensor 600 &&
        regular ready 600 && regular condition 600 && cmp -s sensor /in/kernel/build/scripts/d00-sensor.sh &&
        cmp -s ready "$extra$helper" && cmp -s condition "$extra$condition"
}
same_objects || deny object-drift 65
same_round "$@" || deny round-drift 65
originals || deny upload-drift 65
regular "$round/grant" 600 || unknown
printf '%s\n' d00-v1 quarantined "$lock" "$anchor" "$@" | cmp -s - "$round/grant" || unknown
if entries "$round" grant; then state=open
elif decision closed; then state=closed
elif decision claimed; then state=claimed
else unknown
fi

case $op:$state in
    close:open|stage:open)
        empty || unknown
        if [ "$op" = close ]; then mark=closed; else mark=claimed; fi
        # Linearization point. No transition back to open, even if exec fails.
        mkdir -m 700 "$round/$mark" || unknown
        decision "$mark" || unknown
        if [ "$op" = close ]; then printf 'closed\n'; exit 0; fi
        # No unlock/reopen or legacy wrapper between consumption and sensor.
        exec sh ./sensor stage "$@" ;;
    inspect:open) deny open-unknown 66 ;;
    inspect:closed)
        if ! empty || ! property DropInPaths '' || ! property ExecCondition ''; then unknown; fi
        printf 'closed-empty\n' ;;
    inspect:claimed)
        if private "$d" && entries "$d" 20-node-ready.conf .window &&
            regular "$d/.window" 600 && cmp -s "$d/.window" seal &&
            regular "$helper" 755 && cmp -s "$helper" ready &&
            regular "$condition" 644 && cmp -s "$condition" condition &&
            property DropInPaths "$condition
" && property ExecCondition "$helper
"; then
            printf 'claimed-installed-not-restored\n'
        else unknown; fi ;;
    *) deny "$state" 77 ;;
esac
