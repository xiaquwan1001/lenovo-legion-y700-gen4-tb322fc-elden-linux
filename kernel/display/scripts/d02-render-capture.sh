#!/bin/sh
# Candidate-only D02 substep, not a launcher. Run under the reviewed outer
# window, before DPMS, in a fresh root-owned directory with the session probe.
set -u
umask 077
export LC_ALL=C
[ "$#" = 6 ] && [ "$1" = --capture ] || exit 64
uts=$2 boot=$3 connector=$4 backlight=$5 render=$6
# The combined window already holds the directory lock. Reuse its open
# file description (a separate open would conflict with our own parent).
case $(pwd -P) in
	/tmp/d02-render.??????????) exec 8<. ;;
	/tmp/d02-dpms.??????????) [ . -ef /proc/self/fd/8 ] || exit 65 ;;
	*) exit 65 ;;
esac
[ "$(stat -c %u:%a .)" = 0:700 ] || exit 65
flock -n 8 || exit 75
# GNU timeout forwards an explicit TERM and reports 143, not its own 124.
version=$(timeout --version) || exit 65
case $version in 'timeout (GNU coreutils) '*) ;; *) exit 65 ;; esac

identity() {
	slot=$(qbootctl -a) || return 65
	[ "$slot" = 'Active slot: _b' ] && [ "$(uname -r)" = "$uts" ] &&
		[ "$(cat /proc/sys/kernel/random/boot_id)" = "$boot" ] || return 65
}
phoc() {
	ps -eo pid=,uid=,gid=,comm= | awk '$4=="phoc" {print $1, $2, $3}'
}
check() {
	identity || return 65
	[ "$(phoc)" = "$session" ] || return 65
	panel=''
	for node in /sys/class/drm/card*-DSI-*; do
		[ -d "$node" ] || continue
		state=$(cat "$node/status") || return 65
		[ "$state" = connected ] || continue
		[ -z "$panel" ] || return 65
		panel=$node
	done
	set -- /sys/class/backlight/* /dev/dri/renderD*
	[ "$#" = 2 ] && [ -n "$panel" ] && [ "${panel##*/}" = "$connector" ] &&
		[ "$1" = "/sys/class/backlight/$backlight" ] && [ "$2" = "/dev/dri/$render" ] &&
		[ -c "$2" ] && [ "$(cat "$panel/dpms")" = On ] && [ "$(cat "$1/bl_power")" = 0 ] || return 65
}
identity || exit 65
# shellcheck disable=SC2009 # pgrep -x misses processes on this target
[ "$(ps -eo comm | grep -cx phoc)" = 1 ] || exit 65
session=$(phoc)
# shellcheck disable=SC2086 # exactly three numeric columns, one non-root session
set -- $session
[ "$#" = 3 ] && [ "$1" -gt 0 ] && [ "$2" -gt 0 ] && [ "$3" -gt 0 ] || exit 65
owner=$1 uid=$2 gid=$3 runtime=/run/user/$2
check || exit 65
mkdir render || exit 65
exec 3>render/run.log
log() { printf '%s\n' "$*" >&3 || exit 74; }
now() { cut -d' ' -f1 /proc/uptime; }
log "WINDOW $uts $boot $connector $backlight $render $owner $uid $gid"

snapshot() {
	identity || return 65
	if [ "$1" = AFTER ]; then stamp=$(now) || return 65; fi
	dmesg --color=never >"render/$2.raw"; read_rc=$?
	if [ "$1" = BEFORE ]; then stamp=$(now) || return 65; fi
	printf '%s boot_id=%s uptime=%s rc=%s\n' "$1" "$boot" "$stamp" "$read_rc" >"render/$2.part" &&
		cat "render/$2.raw" >>"render/$2.part" && mv "render/$2.part" "render/$2.log" || return 74
	[ "$read_rc" = 0 ] || return "$read_rc"
	[ -s "render/$2.raw" ] && rm "render/$2.raw" || return 65
}
# Run in a subshell. Never pass the root log fd, the SSH environment or X11.
ui() {
	limit=$1; shift
	cd "$runtime" || return 65
	exec timeout -k 3 "$limit" setpriv --reuid="$uid" --regid="$gid" --init-groups \
		env -i PATH=/usr/bin:/bin LC_ALL=C HOME="$runtime" XDG_RUNTIME_DIR="$runtime" \
		DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus" WAYLAND_DISPLAY=wayland-0 \
		MESA_SHADER_CACHE_DISABLE=true "$@" 3>&- </dev/null
}
query() {
	name=$1; shift
	[ "$interrupted" = 0 ] || return "$interrupted"
	check || return 65
	(ui 20 "$@") >"render/$name.log" 2>&1; code=$?
	log "QUERY $name $code"
	return "$code"
}

# The monitor's sole child must be the expected executable in the compositor
# user's session. Select a busy render FD once, then pin fd, client and task.
read_gpu() {
	[ "$(readlink "$1")" = "/dev/dri/$render" ] || return 1
	cat "/proc/$pid/fdinfo/${1##*/}" >"render/$name-$i.fdinfo" || return 74
	awk '
		$1=="drm-driver:"     { a++; if (NF!=2 || $2!="msm") exit 1 }
		$1=="drm-client-id:"  { b++; id=$2; if (NF!=2) exit 1 }
		$1=="drm-engine-gpu:" { c++; ns=$2; if (NF!=3 || $3!="ns") exit 1 }
		$1=="drm-cycles-gpu:" { d++; cy=$2; if (NF!=2) exit 1 }
		END {
			if (a!=1 || b!=1 || c!=1 || d!=1 || id!~/^[1-9][0-9]*$/ ||
			    ns!~/^[1-9][0-9]*$/ || cy!~/^[1-9][0-9]*$/) exit 1
			print id, ns, cy
		}' "render/$name-$i.fdinfo"
}
sample() {
	check || return 65
	child=$(ps -eo pid=,ppid=,uid= | awk -v p="$watch" '$2==p {print $1, $3}')
	# shellcheck disable=SC2086
	set -- $child
	[ "$#" = 2 ] && [ "$2" = "$uid" ] || return 65
	pid=$1
	actual=$(readlink "/proc/$pid/exe") || return 65
	[ "$actual" = "$exe" ] || return 65
	args=$(tr '\000' ' ' <"/proc/$pid/cmdline") || return 65
	[ "$args" = "$expected " ] || return 65
	if [ "$i" = 0 ]; then log "PROCESS $name $watch $pid $uid $actual ${args% }"; fi
	birth=$(awk -v p="$watch" '$4==p {print $22}' "/proc/$pid/stat") || return 65
	[ -n "$birth" ] || return 65
	begin=$(now) || return 65
	if [ "$i" = 0 ]; then
		fd=''
		for link in /proc/"$pid"/fd/*; do
			data=$(read_gpu "$link"); code=$?
			[ "$code" != 74 ] || return 74
			[ "$code" = 0 ] || continue
			fd=${link##*/}; break
		done
		[ -n "$fd" ] || return 65
	else
		data=$(read_gpu "/proc/$pid/fd/$fd") || return 65
	fi
	device=$(readlink "/proc/$pid/fd/$fd") || return 65
	[ "$device" = "/dev/dri/$render" ] || return 65
	end=$(now) || return 65
	# shellcheck disable=SC2086
	set -- $data
	[ "$#" = 3 ] || return 65
	key="$pid $birth $fd $1"
	log "SAMPLE $name $i $begin $end $key $2 $3 $device"
	if [ "$i" != 0 ]; then
		[ "$key" = "$previous" ] && [ "$2" -gt "$ns" ] && [ "$3" -gt "$cycles" ] || return 65
	fi
	previous=$key ns=$2 cycles=$3
}

# Only signal the direct child of this shell, never a PID found by name or
# saved by a prior invocation. wait and the directory lock cover teardown.
watch='' interrupted=0
stop() {
	# Recheck parentage on early exit, too. A stale pid is not a handle.
	[ -n "$watch" ] || return 0
	sent=1
	if awk -v p="$$" '$4==p && $2=="(timeout)" { ok=1 } END { exit !ok }' \
		"/proc/$watch/stat" 2>/dev/null; then
		kill -TERM "$watch" 2>/dev/null && sent=0
	fi
	wait "$watch"; status=$?
	# A signal while waiting can return the trap's status before reaping.
	# cancel has disabled further traps; never signal the monitor twice.
	if [ "$interrupted" != 0 ]; then wait "$watch" 2>/dev/null || :; fi
	watch=''
}
trap stop EXIT
# shellcheck disable=SC2329 # invoked by traps
cancel() {
	trap '' HUP INT TERM
	# The loop checks this even if a signal arrives before $! is assigned.
	# Send TERM only once, after the current bounded sleep or read finishes.
	interrupted=$1
}
load() {
	name=$1 exe=$2; shift 2
	expected=$*
	check || return 65
	[ "$interrupted" = 0 ] || return "$interrupted"
	log "START $name $exe"
	# A lost monitor, KILL or surviving child must block automatic recovery
	# even if the SSH channel and the last copy of the lock have gone away.
	pid=''
	: >render.active || return 74
	ui 90 stdbuf -oL "$@" >"render/$name.log" 2>&1 &
	watch=$!
	err=0 i=0
	while [ "$interrupted" = 0 ] && [ "$i" -le 6 ]; do
		if [ "$i" = 0 ]; then pause=5; else pause=10; fi
		sleep "$pause" || { err=$?; break; }
		[ "$interrupted" = 0 ] || break
		sample || { err=$?; break; }
		i=$((i+1))
	done
	stop
	log "STOP $name $i $sent $status"
	if { [ "$status" -lt 124 ] || [ "$status" = 143 ]; } &&
	   { [ -z "$pid" ] || [ ! -d "/proc/$pid" ]; }; then
		rm render.active || return 74
	fi
	[ "$interrupted" = 0 ] || return "$interrupted"
	# 124, spontaneous exit (even 0), and KILL are never completion.
	if [ "$status" != 143 ] && [ "$status" != 0 ]; then return "$status"; fi
	[ "$err" = 0 ] || return "$err"
	[ "$i $sent $status" = '7 0 143' ] && [ ! -d "/proc/$pid" ] || return 65
	check
}

run() {
	sh ./g1-22-dpms-test.sh --check-session >render/session.log || return "$?"
	grep -Fxq "PHOC_PID=$owner" render/session.log && grep -Fxq 'GET_ACTIVE=(false,)' render/session.log || return 65
	query panel wlr-randr || return "$?"
	query eglinfo eglinfo -B -p wayland || return "$?"
	query vkinfo vulkaninfo --summary || return "$?"
	# Reject ambiguous renderer fields before either workload, not just at review.
	gpu=$(awk '/^OpenGL ES profile renderer: / { sub(/^OpenGL ES profile renderer: /, ""); print }' render/eglinfo.log) || return 65
	case $gpu in 'Adreno (TM) 830'|'Adreno (TM) 830v1') ;; *) return 65 ;; esac
	# Do not fall back to another Vulkan device if GPU 0 is software.
	awk -v wanted="$gpu" '/^GPU[0-9]+:$/ { gpu=$0; if (gpu=="GPU0:") zero++ }
		gpu=="GPU0:" && $1=="deviceName" { sub(/^[^=]*=[[:space:]]*/, ""); if ($0!=wanted) exit 1; n++ }
		gpu=="GPU0:" && $1=="driverName" { sub(/^[^=]*=[[:space:]]*/, ""); if ($0!="turnip Mesa driver") exit 1; d++ }
		END { if (zero!=1 || n!=1 || d!=1) exit 1 }' render/vkinfo.log || return 65
	load egl /usr/bin/es2gears_wayland.aarch64-linux-gnu es2gears_wayland || return "$?"
	grep -Eq '^[1-9][0-9]* frames in .* FPS$' render/egl.log || return 65
	load vk /usr/bin/vkcube vkcube --wsi wayland --gpu_number 0 --width 480 --height 320
}
snapshot BEFORE before || exit "$?"
trap 'cancel 129' HUP
trap 'cancel 130' INT
trap 'cancel 143' TERM
stamp=$(now) || exit 65
log "BEGIN $stamp"
run; rc=$?
trap - HUP INT TERM
[ "$rc" != 0 ] || rc=$interrupted
stamp=$(now) || exit 65
log "END $stamp $rc"
snapshot AFTER after; post=$?
[ "$rc" = 0 ] || exit "$rc"
[ "$post" = 0 ] || exit "$post"
check || exit 65
log DONE
