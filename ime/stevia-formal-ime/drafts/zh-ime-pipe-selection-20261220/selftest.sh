#!/bin/bash
# selftest.sh — run the offline pipe-selection protocol selftest (no stevia process, no device).
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
exec bash "$ROOT/scripts/ime-pipe-proto-selftest.sh" "$@"
