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

# vk218 AW99706 has no get_brightness: both attributes can echo a
# failed write. Check the write status as well as the two sysfs values.
level() {
	case $1 in ''|0*|*[!0-9]*) return 65 ;; esac
	[ "${#1}" -le 4 ] && [ "$1" -le 4095 ] || return 65
}
light_node() {
	[ "${bl##*/}" = aw99706-backlight ] || return 65
	ceiling=$(cat "$bl/max_brightness") && [ "$ceiling" = 4095 ] || return 65
	cookie=$(stat -Lc %d:%i "$bl/brightness") || return 65
	value=$(cat "$bl/brightness") && level "$value" || return 65
}
# The original is pinned on both sides before render, never a DT default.
bind_light() {
	kernel=$2 boot=$3 display=$4 lamp=$5 device=$6 original=$7 attr=$8
	level "$original" && [ "$(cat light.origin)" = "$kernel $boot $display $lamp $device $original $attr" ] || return 65
}
light_check() {
	identity "$kernel" "$boot" && panel && render_node && light_node || return 65
	[ "${dsi##*/} ${bl##*/} $gpu $cookie $dpms/$power" = "$display $lamp $device $attr $1" ] || return 65
}
read_level() {
	light_check "$1" && actual=$(cat "$bl/actual_brightness") &&
		[ "$value" = "$2" ] && [ "$actual" = "$2" ] || return 65
}
write_level() {
	printf '%s\n' "$1" >"$bl/brightness"
}
sample_light() {
	read_level On/0 "$2" || return 65
	stamp=$(cut -d' ' -f1 /proc/uptime) || return 65
	printf '%s %s %s %s %s %s %s %s\n' "$1" "$2" "$value" "$actual" "$ceiling" "$dpms" "$power" "$stamp" >&3 || return 74
}
step_light() {
	read_level On/0 "$1" || return 65
	# Arm before writing. Even a failed sysfs store may have changed props.
	printf '%s %s\n' "$1" "$2" >light.part && mv light.part light.pending || return 74
	write_level "$2" || return "$?"
	sleep 1 || return "$?"
	sample_light "$3" "$2"
}
rollback_light() {
	[ -f light.pending ] || return 0
	[ ! -e light.returning ] || return 65 # no second attempt after an uncertain store
	if [ -e light.restored ]; then
		[ "$(cat light.restored)" = "$original" ] || return 65
		return 0
	fi
	read -r prior requested <light.pending || return 65
	case "$prior $requested" in "$original 512"|'512 2048'|'2048 3072') ;; *) return 65 ;; esac
	light_check On/0 || return 65
	# Do not overwrite an unrelated change by another brightness controller.
	[ "$value" = "$prior" ] || [ "$value" = "$requested" ] || return 65
	printf '%s\n' "$original" >light.returning || return 74
	write_level "$original" || return "$?"
	sleep 1 || return "$?"
	read_level On/0 "$original" || return 65
	mv light.returning light.restored || return 74
}
# shellcheck disable=SC2329 # EXIT trap; never replace the first error
finish_light() {
	trap '' HUP INT TERM PIPE
	trap - EXIT
	post=0
	rollback_light || post=$?
	if [ "$post" = 0 ] && [ -f light.restored ]; then
		sample_light RESTORED "$original" || post=$?
	fi
	printf 'END %s %s\n' "$1" "$post" >&3 || post=74
	cat light.log || post=74
	[ "$1" = 0 ] || exit "$1"
	[ "$post" = 0 ] || exit "$post"
	[ -f light.restored ] || exit 65
	printf '0\n' >light.done || exit 74
	exit 0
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

# Publish only after observing the producer exit. A directory or an Off/4
# sample can also come from a probe killed during the very first cycle.
mark_done() {
	[ "$2" -lt 124 ] || return 0
	printf '%s\n' "$2" >"$1.done.part" && mv "$1.done.part" "$1.done" || return 74
}
completed() {
	[ -f "$1" ] && [ ! -L "$1" ] && IFS= read -r status <"$1" || return 65
	case $status in 0|[1-9]|[1-9][0-9]|1[01][0-9]|12[0-3]) ;; *) return 65 ;; esac
	[ "$(stat -c %s "$1")" = "$((${#status} + 1))" ] || return 65
}

case $1 in
inventory)
	[ "$#" = 3 ] && [ ! -e dpms ] && [ ! -e render ] || exit 65
	panel
	render_node
	[ ! -e light.origin ] && [ "$dpms/$power" = On/0 ] && light_node || exit 65
	actual=$(cat "$bl/actual_brightness") && [ "$value" = "$actual" ] || exit 65
	printf '%s %s %s %s %s %s %s\n' "$2" "$3" "${dsi##*/}" "${bl##*/}" "$gpu" "$value" "$cookie" >light.origin
	printf '%s %s %s %s %s %s %s\n' "${dsi##*/}" "${bl##*/}" "$dpms" "$power" "$gpu" "$value" "$cookie"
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
		if [ ! -e render.active ]; then
			mark_done render "$rc" || post=74
		fi
		header="D02R1 $here $2 $3 $4 $5 $6 $rc"
		receipt "$2" "$3" || post=$?
	else
		post=65
	fi
	[ "$rc" = 0 ] || exit "$rc"
	exit "$post"
	;;
brightness)
	[ "$#" = 8 ] && [ "$(cat render.done)" = 0 ] && [ ! -e dpms ] && [ ! -e light.log ] || exit 65
	bind_light "$@"
	# Keep stdout off the critical path until the original value is back.
	exec 3>light.log
	trap 'finish_light $?' EXIT
	trap 'exit 129' HUP
	trap 'exit 130' INT
	trap 'exit 143' TERM
	printf 'D02B1 %s %s %s %s %s %s %s %s\n' "$here" "$2" "$3" "$4" "$5" "$6" "$7" "$8" >&3
	sample_light BASE "$original" || exit "$?"
	step_light "$original" 512 LOW || exit "$?"
	step_light 512 2048 MID || exit "$?"
	step_light 2048 3072 HIGH || exit "$?"
	exit 0
	;;
touch)
	[ "$#" = 8 ] && [ ! -e dpms ] && [ ! -e touch.log ] && [ ! -e touch.done ] &&
		[ "$(cat render.done)" = 0 ] && [ "$(cat light.done)" = 0 ] && [ -f light.restored ] || exit 65
	bind_light "$@"
	read_level On/0 "$original"
	rc=0
	(ulimit -f 16384 && exec sh ./d02-touch-capture.sh --capture) >touch.log || rc=$?
	# A lost transport or signal isn't a confirmed stop. No guessed PID kills.
	post=0
	read_level On/0 "$original" || post=$?
	if [ "$post" = 0 ]; then
		mark_done touch "$rc" || post=74
	fi
	if [ "$rc" != 0 ]; then
		# Diagnostic only: a nonzero SSH status can never publish a gesture result.
		if [ "$post" = 0 ]; then cat touch.log || :; fi
		exit "$rc"
	fi
	[ "$post" = 0 ] || exit "$post"
	sum=$(sha256sum touch.log)
	printf 'D02T1 %s %s %s %s\n' "$here" "$2" "$3" "$4"
	cat touch.log
	printf 'SHA256 %s\n' "${sum%% *}"
	;;
capture)
	[ "$#" = 8 ] && [ ! -e dpms ] && [ ! -L dpms ] && [ "$(cat render.done)" = 0 ] &&
		[ "$(cat light.done)" = 0 ] && [ -f light.restored ] && [ "$(cat touch.done)" = 0 ] || exit 65
	bind_light "$@"
	read_level On/0 "$original"
	rc=0
	sh ./d02-dpms-capture.sh --capture "$2" "$3" "$4" "$5" || rc=$?
	# Never publish a receipt across boots, or replace a capture failure.
	if ! identity "$2" "$3"; then
		[ "$rc" != 0 ] || rc=65
		exit "$rc"
	fi
	mark_done dpms "$rc" || { [ "$rc" != 0 ] || rc=74; exit "$rc"; }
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
	if [ "$#" = 3 ]; then
		[ ! -e render ] && [ ! -e light.log ] && [ ! -e light.pending ] && [ ! -e dpms ] || exit 65
	else
		[ "$#" = 9 ] && [ ! -e render.active ] && [ ! -L render ] || exit 65
		completed render.done
		[ "$9" = render ] || [ "$status" = 0 ] || exit 65
		bind_light "$@"
		case $9 in
			render) [ ! -e light.log ] || exit 65 ;;
			brightness)
				[ -f light.log ] || exit 65
				rollback_light
				# Preserve even a killed producer's partial log before removing it.
				# Diagnostics only: never promote it to the lost SSH receipt.
				cat light.log >&2
				if [ -f light.pending ]; then printf 'last_request=%s\n' "$(cat light.pending)" >&2; fi
				;;
			touch|dpms)
				completed light.done
				[ "$status" = 0 ] && [ -f light.restored ] && [ -f touch.log ] || exit 65
				completed touch.done
				if [ "$9" = dpms ]; then
					[ "$status" = 0 ] && [ -d dpms ] && [ ! -L dpms ] || exit 65
					completed dpms.done
					capture_rc=$status
					completed dpms/probe.rc
					# The after-snapshot can fail after a successful probe.
					[ "$status" = 0 ] || [ "$status" = "$capture_rc" ] || exit 65
				fi
				;;
			*) exit 65 ;;
		esac
		panel
		read_level "$dpms/$power" "$original"
		printf 'restore=%s %s %s %s %s %s %s\n' "$4" "$5" "$dpms" "$power" "$gpu" "$value" "$actual"
		if [ "$9" = dpms ]; then
			[ "$dpms/$power" = Off/4 ] || exit 65
			rm -f dpms.done dpms/probe.rc dpms/probe.log
			for suffix in raw part log; do rm -f "dpms/before.$suffix" "dpms/after.$suffix"; done
			rmdir dpms
		else
			[ "$dpms/$power" = On/0 ] && [ ! -e dpms ] || exit 65
		fi
		case $9 in touch|dpms) rm -f touch.log touch.done ;; esac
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
	rm -f light.origin light.log light.part light.pending light.restored light.done
	for file in g1-22-dpms-test.sh d02-touch-capture.sh d02-render-capture.sh d02-dpms-capture.sh d02-dpms-guard.sh; do
		rm -f "$file" "$file.dctl-new"
	done
	cd /tmp
	rmdir "$here"
	[ ! -e "$here" ] || exit 74
	echo removed
	exit 0
	;;
*) exit 64 ;;
esac
