#!/bin/bash
# Project root, clean H05 lease only. Intermediate tree, not the exported series.
set -euo pipefail
: "${RUN:?}" "${TASK:?}"
test "$TASK" = H05
H="kernel/build/reports/artifacts/daily-$RUN/H00"
T="$PWD/kernel/cache/trees/active/daily-$RUN-$TASK"
test "$(git -C "$T" rev-parse HEAD)" = 38d060ca77529cafec597c5858bb937b4a774b27
git -C "$T" diff --quiet HEAD
cmp <(awk -F '	' '$4=="H05"{print $1 FS $2 FS $3}' "$H/owners.tsv" | sort) <(awk -F '	' '$1~/^001[012]$/{print $0}' kernel/build/reports/artifacts/vk214-daily-gap-20261230/replay.tsv | grep -Fxf <(awk -F '	' '$4=="H05"{print $1 FS $2 FS $3}' "$H/owners.tsv") | sort)
printf 'series\tpath\tcheck\tapply\n'
while IFS=$'\t' read -r n p; do
    case "$p" in
    drivers/firmware/psci/psci.c|tools/testing/selftests/drivers/ntsync/ntsync.c) continue ;;
    esac
    file=$(awk -F '	' -v num="$n" '$1==num {print $2}' "$H/source.tsv")
    test -f "$file" && test -f "$T/$p"
    git -C "$T" apply --check --include="$p" "$PWD/$file"
    git -C "$T" apply --include="$p" "$PWD/$file"
    printf '%s\t%s\t0\t0\n' "$n" "$p"
done < <(awk -F '	' '$4=="H05" {print $1 FS $3}' "$H/owners.tsv"; awk -F '	' '$3=="H05" && $1=="0013" {print $1 FS $2}' "$H/additional.tsv")
