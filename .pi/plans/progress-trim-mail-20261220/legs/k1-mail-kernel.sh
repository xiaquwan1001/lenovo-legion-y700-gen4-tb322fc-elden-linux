#!/bin/bash
set -u
R=reports/maintainer-mail-kernel-20261220.md
[ -f "$R" ] || { echo "missing $R"; exit 1; }
[ "$(wc -c < "$R")" -ge 5000 ] || { echo "too small"; exit 1; }
for k in "Thinh" "Bryan" "aw88461" "sashiko" "patchwork"; do grep -q "$k" "$R" || { echo "missing $k"; exit 1; }; done
echo "ok kernel mail report $(wc -c < "$R") B"
