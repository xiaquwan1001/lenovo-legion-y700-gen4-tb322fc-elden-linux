#!/bin/bash
set -u
missing=0
while IFS= read -r p; do
  case "$p" in ''|'#'*) continue ;; esac
  [ -e "$p" ] || { echo "missing $p"; missing=$((missing+1)); }
done < .pi/plans/progress-trim-mail-20261220/expected-paths.txt
[ "$missing" -eq 0 ] || exit 1
n=0
for f in scripts/t120-drag-device-probe.sh scripts/denial-droidloom-evidence.sh scripts/ath12k-scan-rescue-matrix.sh scripts/droidloom-composer-diff/calls2.sh scripts/droidloom-composer-diff/rel.sh scripts/droidloom-symbol-matrix.sh; do
  grep -q '^# RETIRED 2026-12-20' "$f" || { echo "no RETIRED hdr $f"; exit 1; }
  n=$((n+1))
done
[ "$n" -eq 6 ] || exit 1
[ "$(grep -c $'^scripts/' versions/retired-scripts.tsv)" -ge 47 ] || { echo "retired tsv <47"; exit 1; }
bash scripts/check-doc-assets.sh >/tmp/cda.out 2>&1 || { tail -5 /tmp/cda.out; exit 1; }
python3 scripts/gen-scripts-index.py --check-struct >/dev/null 2>&1 || { echo "scripts README stale"; exit 1; }
echo "ok surface + 6 retired + doc-assets + index"
