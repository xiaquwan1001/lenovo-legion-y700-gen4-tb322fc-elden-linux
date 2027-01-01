#!/bin/bash
# Native GTK4 + emulated Phoc/Stevia in a throwaway seat, no host input or bus.
# A = unmodified, B = state-only commit control, C = queue_draw control.
# A startup timeout is a failure even if all surface cases match.
set -euo pipefail
mode=${1:-quick}
arm=${2:-A}
[[ $# -le 2 && $mode =~ ^(quick|full|startup)$ && $arm =~ ^[ABC]$ ]] || {
    echo 'usage: test-d02-surface.sh [quick|full|startup] [A|B|C]' >&2
    exit 64
}
here=$(cd -- "$(dirname -- "$0")" && pwd -P)
# shellcheck source=test-d02-seat-env.sh
source "$here/test-d02-seat-env.sh"
ulimit -c 0
exec "$timer" -k 5 240 bwrap --unshare-all --die-with-parent --new-session --clearenv --cap-drop ALL \
    --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
    --dev /dev --proc /proc --tmpfs /tmp --chdir /tmp --setenv PATH /usr/bin:/bin --setenv LANG C.UTF-8 \
    "${seat_args[@]}" \
    bash -ec 'mkdir -m 700 /tmp/d02; exec dbus-run-session -- python3 -IB /test/test-d02-surface.py "$@"' -- "$mode" "$arm"
