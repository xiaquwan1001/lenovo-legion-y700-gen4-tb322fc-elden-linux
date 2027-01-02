#!/bin/sh
# Sandbox-only stage wrapper. The private test root supplies the original sensor.
# Never a remove, recovery, or permission to act on an idle lock.
set -eu
[ "$PWD" = /tmp/d00-guard.test000001 ] && [ -f /in/fence-test ] &&
    [ ! -e /sys ] && [ ! -e /run ] && [ "$#" = 10 ] && [ "$3" = stage ] || exit 64
expected=$1
sensor_sha=$2
shift 2
[ "$(stat -c %u:%a .)" = 0:700 ] && [ ! -L seal ] && [ -f seal ] || exit 65
exec 8<seal
flock -xn 8 || exit 75
# A replacement with the same bytes is a different lock domain.
[ "$(stat -Lc %d:%i:%u:%g:%a:%h /proc/self/fd/8)" = "$expected:0:0:600:1" ]
[ "$(stat -c %d:%i seal)" = "$expected" ]
[ ! -L sensor ] && [ -f sensor ] || exit 65
sum=$(sha256sum sensor)
[ "${sum%% *}" = "$sensor_sha" ]
# Keep fd 8 across exec and through the foreground install/service helpers.
# sensor checks the seal digest ($8), boot identity and service state before mkdir.
exec sh ./sensor "$@"
