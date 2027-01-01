#!/bin/sh
# D02 device side. All invocations use one fresh private directory.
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

render_node() {
	set -- /dev/dri/renderD*
	[ "$#" = 1 ] && [ -c "$1" ] || return 65
	gpu=${1##*/}
}

# A bounded regular-file stream, not a general archive. Only a failed
# capture can include unfinished snapshots or omit members. The host also
# validates each frame against an independent list before writing anything.
member() {
	case $1 in
		render/run.log|render/session.log|render/panel.log|render/eglinfo.log|render/vkinfo.log|\
		render/egl.log|render/vk.log|render/before.log|render/after.log|\
		render/egl-[0-6].fdinfo|render/vk-[0-6].fdinfo) ;;
		render/before.raw|render/after.raw|render/before.part|render/after.part) [ "$2" != 0 ] ;;
		*) return 1 ;;
	esac
}
pack() {
	[ -d render ] && [ ! -L render ] || return 1
	printf '%s\n' "$header" || return 1
	count=0 total=0
	for file in render/* render/.[!.]* render/..?*; do
		[ -e "$file" ] || [ -L "$file" ] || continue
		member "$file" "$rc" && [ -f "$file" ] && [ ! -L "$file" ] &&
			[ "$(stat -c %h "$file")" = 1 ] || return 1
		size=$(stat -c %s "$file") || return 1
		[ "$size" -le 16777216 ] && [ $((total+size)) -le 33554432 ] || return 1
		total=$((total+size)) count=$((count+1))
		sum=$(sha256sum "$file") || return 1
		printf 'F %s %s %s\n' "${file#render/}" "$size" "${sum%% *}" && cat "$file" || return 1
	done
	[ "$rc" != 0 ] || [ "$count" = 23 ] || return 1
	printf 'END %s\n' "$count"
}
receipt() {
	pack >render.pack.part && mv render.pack.part render.pack || return 74
	size=$(stat -c %s render.pack) && sum=$(sha256sum render.pack) || return 74
	identity "$1" "$2" || return 65
	printf '%s %s %s\n' "$header" "$size" "${sum%% *}" || return 74
}

case $1 in
inventory)
	[ "$#" = 3 ] && [ ! -e dpms ] && [ ! -e render ] || exit 65
	panel
	render_node
	printf '%s %s %s %s %s\n' "${dsi##*/}" "${bl##*/}" "$dpms" "$power" "$gpu"
	;;
render)
	[ "$#" = 6 ] && [ ! -e render ] && [ ! -L render ] && [ ! -e dpms ] && [ ! -e render.done ] || exit 65
	panel
	render_node
	[ "${dsi##*/}" = "$4" ] && [ "${bl##*/}" = "$5" ] && [ "$gpu" = "$6" ] && [ "$dpms/$power" = On/0 ] || exit 65
	rc=0 post=0
	sh ./d02-render-capture.sh --capture "$2" "$3" "$4" "$5" "$6" || rc=$?
	if identity "$2" "$3"; then
		# Distinct from the transport status. No completion marker after
		# death of the guard or an unconfirmed workload shutdown.
		if [ ! -e render.active ] && [ "$rc" -lt 124 ]; then
			printf '%s\n' "$rc" >render.done || post=74
		fi
		header="D02R1 $here $2 $3 $4 $5 $6 $rc"
		receipt "$2" "$3" || post=$?
	else
		post=65
	fi
	[ "$rc" = 0 ] || exit "$rc"
	exit "$post"
	;;
capture)
	[ "$#" = 6 ] && [ ! -e dpms ] && [ ! -L dpms ] && [ "$(cat render.done)" = 0 ] || exit 65
	render_node
	[ "$gpu" = "$6" ] || exit 65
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
	if [ "$#" != 3 ]; then
		[ "$#" = 6 ] || { [ "$#" = 7 ] && [ "$7" = dpms ]; } || exit 65
		[ -f render.done ] && [ ! -e render.active ] && [ ! -L render ] || exit 65
		panel
		render_node
		[ "${dsi##*/}" = "$4" ] && [ "${bl##*/}" = "$5" ] && [ "$gpu" = "$6" ] || exit 65
		printf 'restore=%s %s %s %s %s\n' "$4" "$5" "$dpms" "$power" "$gpu"
		if [ "$#" = 7 ]; then
			[ -d dpms ] && [ ! -L dpms ] || exit 65
			[ "$dpms/$power" = Off/4 ] || result=65
			rm -f dpms/probe.rc dpms/probe.log
			for suffix in raw part log; do rm -f "dpms/before.$suffix" "dpms/after.$suffix"; done
			rmdir dpms
		else
			[ "$dpms/$power" = On/0 ] && [ ! -e dpms ] || exit 65
		fi
		if [ -d render ]; then
			for file in render/*; do
				[ -e "$file" ] || [ -L "$file" ] || continue
				member "$file" 1 || exit 65
				rm -f "$file"
			done
			rmdir render
		fi
		rm -f render.pack render.pack.part render.done
	fi
	for file in g1-22-dpms-test.sh d02-render-capture.sh d02-dpms-capture.sh d02-dpms-guard.sh; do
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
