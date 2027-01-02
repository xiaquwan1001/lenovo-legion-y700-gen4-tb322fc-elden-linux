#!/bin/bash
# H09 D00 candidate. An exec (not a subshell) keeps the scheduler as our parent.
set -euo pipefail
[[ $# == 1 && $1 == D00 && $TASK == D00 && $0 == "$O/H09/window.sh" ]] || exit 64
exec python3 -IB kernel/build/scripts/launch-daily-d00.py --held D00 "$D00_APPROVAL"
