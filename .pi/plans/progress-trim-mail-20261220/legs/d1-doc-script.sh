#!/bin/bash
set -u
R=reports/doc-script-audit-20261220.md
[ -f "$R" ] || { echo "missing $R"; exit 1; }
[ "$(wc -c < "$R")" -ge 5000 ] || { echo "too small"; exit 1; }
grep -q "A 类 = 6" "$R" || { echo "missing A-class count"; exit 1; }
grep -q "retired-scripts.tsv" "$R" || { echo "missing retired ledger"; exit 1; }
echo "ok doc/script audit $(wc -c < "$R") B"
