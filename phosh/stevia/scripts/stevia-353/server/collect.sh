#!/bin/sh
# Offline host-side collection for Stevia !353 stock-Phoc server evidence.
# Read-only on inputs; no device-ctl/ssh/network/git/restart. Writes only --out.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$here/../../../../.." && pwd)
out=$(realpath -m "${1:?usage: collect.sh NEW_OUTPUT_DIRECTORY}")
cd "$root"
python3 -B "$here/test_analyse_server.py"
mkdir "$out"
python3 -B "$here/analyse_server.py" --out "$out"
( cd "$out" && sha256sum summary.json transactions.tsv serial-evidence.tsv \
    controls.tsv device-negative-controls.json > SHA256SUMS.txt )
echo "ok: $out"
