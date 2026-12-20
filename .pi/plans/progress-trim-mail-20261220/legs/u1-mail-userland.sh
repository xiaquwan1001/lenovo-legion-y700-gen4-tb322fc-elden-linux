#!/bin/bash
set -u
R=reports/maintainer-mail-userland-20261220.md
[ -f "$R" ] || { echo "missing $R"; exit 1; }
[ "$(wc -c < "$R")" -ge 5000 ] || { echo "too small"; exit 1; }
for k in "phosh!2005" "!418" "hexagonrpc" "need_rebase"; do grep -q "$k" "$R" || { echo "missing $k"; exit 1; }; done
echo "ok userland mail report $(wc -c < "$R") B"
