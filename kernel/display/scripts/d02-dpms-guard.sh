#!/bin/sh
# D02 device side. All three invocations use one fresh private directory.
# Keep the lock across children: a disconnected SSH client isn't a completion.
set -eu
umask 077
export LC_ALL=C
[ "$#" -ge 3 ] || exit 64
here=$(pwd -P)
case $here in /tmp/d02-dpms.??????????) ;; *) exit 65 ;; esac
[ "$(stat -c %u:%a .)" = 0:700 ] || exit 65
exec 8<.
flock -n 8 || exit 75
identity() {
	slot=$(qbootctl -a) || return 65
	[ "$slot" = 'Active slot: _b' ] && [ "$(uname -r)" = "$1" ] &&
		[ "$(cat /proc/sys/kernel/random/boot_id)" = "$2" ] || return 65
}
identity "$2" "$3"

# A second inventory, independent of the g1-22 stdout and card numbering.
panel() {
	dsi='' bl=''
	for node in /sys/class/drm/card*-DSI-*; do
		[ -d "$node" ] || continue
		status=$(cat "$node/status") || return 65
		[ "$status" = connected ] || continue
		[ -z "$dsi" ] || return 65
		dsi=$node
	done
	for node in /sys/class/backlight/*; do
		[ -d "$node" ] || continue
		[ -z "$bl" ] || return 65
		bl=$node
	done
	[ -n "$dsi" ] && [ -n "$bl" ] || return 65
	dpms=$(cat "$dsi/dpms") || return 65
	power=$(cat "$bl/bl_power") || return 65
}

case $1 in
inventory)
	[ "$#" = 3 ] && [ ! -e dpms ] || exit 65
	panel
	printf '%s %s %s %s\n' "${dsi##*/}" "${bl##*/}" "$dpms" "$power"
	;;
capture)
	[ "$#" = 5 ] && [ ! -e dpms ] && [ ! -L dpms ] || exit 65
	panel
	[ "${dsi##*/}" = "$4" ] && [ "${bl##*/}" = "$5" ] && [ "$dpms/$power" = On/0 ] || exit 65
	rc=0
	sh ./d02-dpms-capture.sh --capture "$2" "$3" "$4" "$5" || rc=$?
	# Never publish a receipt across boots, or replace a capture failure.
	if ! identity "$2" "$3"; then
		[ "$rc" != 0 ] || rc=65
		exit "$rc"
	fi
	printf 'capture=%s\n' "$rc"
	# Include failed reads and interrupted copies, never rename them into logs.
	for file in dpms/probe.rc dpms/probe.log dpms/before.* dpms/after.*; do
		[ -f "$file" ] || continue
		sha256sum "$file" || { [ "$rc" != 0 ] || rc=74; exit "$rc"; }
	done
	exit "$rc"
	;;
restore)
	# May also run after only a partial upload. Do not signal a PID, repeat a
	# request or remove an active producer. Reject unexplained leftovers.
	result=0
	if [ -d dpms ]; then
		[ ! -L dpms ] && [ "$#" = 5 ] || exit 65
		panel
		printf 'restore=%s %s %s %s\n' "${dsi##*/}" "${bl##*/}" "$dpms" "$power"
		[ "${dsi##*/}" = "$4" ] && [ "${bl##*/}" = "$5" ] && [ "$dpms/$power" = Off/4 ] || result=65
		rm -f dpms/probe.rc dpms/probe.log
		for suffix in raw part log; do rm -f "dpms/before.$suffix" "dpms/after.$suffix"; done
		rmdir dpms
	elif [ "$#" = 5 ]; then
		result=65 # started without a verifiable capture directory
	fi
	for file in g1-22-dpms-test.sh d02-dpms-capture.sh d02-dpms-guard.sh; do
		rm -f "$file" "$file.dctl-new"
	done
	cd /tmp
	rmdir "$here"
	[ ! -e "$here" ] || exit 74
	echo removed
	exit "$result"
	;;
*) exit 64 ;;
esac
