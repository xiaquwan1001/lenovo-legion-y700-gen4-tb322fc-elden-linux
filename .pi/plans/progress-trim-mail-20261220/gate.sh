#!/usr/bin/env bash
set -u
HERE=$(cd -- "$(dirname -- "$0")" && pwd)
REPO=$(git -C "$HERE" rev-parse --show-toplevel 2>/dev/null) || REPO=''
[ -n "$REPO" ] || REPO=$(cd -- "$HERE/../../.." && pwd)
ONLY=${1:-}
. "${GATEKIT:-$HOME/.pi/agent/bin/gatekit.sh}"
gk_init 'progress-trim-mail-20261220 gate'
chk 'K1 kernel maintainer mail check report' bash "$HERE/legs/k1-mail-kernel.sh"
chk 'U1 userland forge check report' bash "$HERE/legs/u1-mail-userland.sh"
chk 'D1 doc/script audit report' bash "$HERE/legs/d1-doc-script.sh"
chk 'P1 progress summary + doc sink + HUMAN active count' bash "$HERE/legs/p1-progress.sh"
chk 'E1 surface + 6 retired scripts + doc-assets + index' bash "$HERE/legs/e1-surface.sh"
finish
