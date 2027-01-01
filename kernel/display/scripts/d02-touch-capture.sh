#!/bin/sh
# Called by the D02 guard under its directory lock. No grab option, no injection,
# no scan of /dev/input and no keyboard capture. Keep the raw stream in W only.
set -eu
umask 077
export LC_ALL=C
[ "$#" = 1 ] && [ "$1" = --capture ] || exit 64
here=$(pwd -P)
case $here in /tmp/d02-dpms.??????????) ;; *) exit 65 ;; esac
[ "$(readlink -e /proc/self/fd/8)" = "$here" ] && flock -n 8 || exit 75
[ "$(cat light.done)" = 0 ] && [ ! -e dpms ] || exit 65

# Require the same unique NVT SPI handler in proc, the input class and the
# character device. Neither the event number nor the SPI bus number is fixed.
source_node() {
	row=$(awk 'BEGIN { RS=""; FS="\n" }
		/^I: Bus=001c / {
			n=0; h=0; s=0
			for (i=1;i<=NF;i++) {
				if ($i=="N: Name=\"NVTCapacitiveTouchScreen\"") n++
				if (sub(/^S: Sysfs=/,"",$i)) { path=$i; s++ }
				if (sub(/^H: Handlers=/,"",$i)) {
					k=split($i,a," ")
					for (j=1;j<=k;j++) if (a[j] ~ /^event[0-9]+$/) { ev=a[j]; h++ }
				}
			}
			if (n) {
				if (n!=1 || h!=1 || s!=1) exit 1
				print ev, path; matches++
			}
		}
		END { if (matches!=1) exit 1 }' /proc/bus/input/devices) || exit 65
	event=${row%% *} path=${row#* }
	printf '%s\n' "$path" | grep -Eq '^/devices/platform/soc@0/ac0000\.geniqup/a90000\.spi/spi_master/spi[0-9]+/spi[0-9]+\.0/input/input[0-9]+$' || exit 65
	dev=/dev/input/$event
	class=/sys/class/input/$event
	input=/sys$path
	parent=${input%/input/input*}
	[ -c "$dev" ] && [ ! -L "$dev" ] && [ "$(readlink -e "$class")" = "$input/$event" ] &&
		[ "$(readlink -e "$class/device")" = "$input" ] || exit 65
	rdev=$(stat -Lc %Hr:%Lr "$dev")
	cookie=$(stat -Lc %d:%i "$dev")
	[ "$rdev" = "$(cat "$class/dev")" ] && [ "$(cat "$input/id/bustype")" = 001c ] &&
		[ "$(cat "$input/name")" = NVTCapacitiveTouchScreen ] && [ "$(cat "$input/properties")" = 2 ] &&
		[ "$(readlink -e "$parent/subsystem")" = /sys/bus/spi ] || exit 65
	driver=$(readlink -e "$parent/driver")
	dt=$(readlink -e "$parent/of_node")
	compat=$(tr '\000' '\n' <"$dt/compatible")
	[ "$driver" = /sys/bus/spi/drivers/novatek-nvt36xxx-spi ] &&
		[ "$dt" = /sys/firmware/devicetree/base/soc@0/geniqup@ac0000/spi@a90000/touchscreen@0 ] &&
		[ "$compat" = novatek,nt36536-ts ] || exit 65
	node="$event $rdev $cookie $path ${driver##*/} $compat"
	evtest --query "$dev" EV_KEY BTN_TOUCH || exit 65
}

sample() {
	uptime=$(cut -d' ' -f1 /proc/uptime)
	realtime=$(date +%s.%N)
	printf '%s %s %s %s\n' "$1" "$uptime" "$realtime" "$node"
}

source_node
origin=$node
sample BEFORE
# evtest 1.36 prints unbuffered to a file and runs until interrupted. Only
# the local 120s deadline is expected; verify both clocks on the host too.
rc=0
timeout -k 5 120 evtest "$dev" || rc=$?
case $rc in 124) ;; 0) exit 65 ;; *) exit "$rc" ;; esac
source_node
[ "$origin" = "$node" ] || exit 65
sample AFTER
printf 'END %s\n' "$rc"
