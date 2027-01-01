#!/bin/sh
# Device component only, inside the reviewed D02 candidate window. Run in a
# fresh private /tmp/d02-dpms.XXXXXXXXXX with both reviewed scripts present.
# Arguments come from the window identity and independent panel inventory.
set -u
umask 077
export LC_ALL=C
[ "$#" = 5 ] && [ "$1" = --capture ] || exit 64
shift
case $(pwd -P) in /tmp/d02-dpms.??????????) ;; *) exit 65 ;; esac
[ "$(stat -c %u:%a .)" = 0:700 ] && [ -f ./g1-22-dpms-test.sh ] || exit 65
slot=$(qbootctl -a) || exit 65
[ "$slot" = 'Active slot: _b' ] && [ -n "$1" ] && [ -n "$2" ] &&
	[ "$(uname -r)" = "$1" ] && [ "$(cat /proc/sys/kernel/random/boot_id)" = "$2" ] || exit 65
mkdir dpms || exit 65

# No pipelines, filtering, clearing or joining independent samples. A failed
# dmesg may have written a partial ring: retain it but record its actual rc.
snapshot() {
	boot=$(cat /proc/sys/kernel/random/boot_id) || return 65
	[ "$boot" = "$3" ] || return 65
	if [ "$1" = AFTER ]; then stamp=$(cut -d' ' -f1 /proc/uptime) || return 65; fi
	dmesg --color=never >"dpms/$2.raw"; read_rc=$?
	if [ "$1" = BEFORE ]; then stamp=$(cut -d' ' -f1 /proc/uptime) || return 65; fi
	# A truncated copy can look like a valid unchanged prefix. Publish only
	# once the complete body and its acquisition status are both present.
	printf '%s boot_id=%s uptime=%s rc=%s\n' "$1" "$boot" "$stamp" "$read_rc" >"dpms/$2.part" &&
		cat "dpms/$2.raw" >>"dpms/$2.part" && mv "dpms/$2.part" "dpms/$2.log" || return 74
	[ "$read_rc" = 0 ] || return "$read_rc"
	[ -n "$stamp" ] && [ -s "dpms/$2.raw" ] || return 65
	rm "dpms/$2.raw"
}

snapshot BEFORE before "$2" || exit "$?"
# An interrupted wait isn't a probe status. Leave the bundle incomplete rather
# than issuing a second run or allowing a successful readback to cover it up.
child=''
interrupted=0
# shellcheck disable=SC2329 # called by the signal traps
interrupt() {
	trap '' HUP INT TERM
	interrupted=$1
	# A signal may also arrive between spawning timeout and assigning $!.
	[ -n "$child" ] || return 0
	kill -TERM "$child" 2>/dev/null || :
	wait "$child" || :
	exit "$interrupted"
}
trap 'interrupt 129' HUP
trap 'interrupt 130' INT
trap 'interrupt 143' TERM
[ "$interrupted" = 0 ] || exit "$interrupted"
timeout -k 25 300 sh ./g1-22-dpms-test.sh --d02 "$@" >dpms/probe.log &
child=$!
[ "$interrupted" = 0 ] || interrupt "$interrupted"
wait "$child"; rc=$?
trap - HUP INT TERM
printf '%s\n' "$rc" >dpms/probe.rc || exit 74
snapshot AFTER after "$2"; post=$?
[ "$rc" = 0 ] || exit "$rc"
exit "$post"
