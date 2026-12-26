#!/bin/sh
# run-selftests.sh — run every limbus-rootcap script's --self-test, capture raw logs + summary.
# Usage: gaming/limbus/scripts/limbus-rootcap/run-selftests.sh [LOGDIR]
set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(cd "$SELF_DIR/../../../.." && pwd)
LOGDIR=${1:-$ROOT/device/out/limbus-rootcap-r109-20261215/logs}
mkdir -p "$LOGDIR"

SUMMARY="$LOGDIR/selftest-summary.tsv"
printf 'script\tresult\trc\tlog\n' > "$SUMMARY"
fail=0

run_sh() {
  name=$1; shift
  log="$LOGDIR/$name.selftest.log"
  {
    printf '# cmd: sh %s --self-test\n' "$*"
    printf '# date: %s\n' "$(date -u '+%F %T UTC')"
  } > "$log"
  sh "$@" --self-test >> "$log" 2>&1
  rc=$?
  printf 'exit=%s\n' "$rc" >> "$log"
  if [ "$rc" -eq 0 ]; then res=PASS; else res=FAIL; fail=1; fi
  printf '%s\t%s\t%s\t%s\n' "$name" "$res" "$rc" "$log" >> "$SUMMARY"
  printf '%-28s %s (rc=%s) log=%s\n' "$name" "$res" "$rc" "$log"
}

run_py() {
  name=$1; shift
  log="$LOGDIR/$name.selftest.log"
  {
    printf '# cmd: python3 %s --self-test\n' "$*"
    printf '# date: %s\n' "$(date -u '+%F %T UTC')"
  } > "$log"
  python3 "$@" --self-test >> "$log" 2>&1
  rc=$?
  printf 'exit=%s\n' "$rc" >> "$log"
  if [ "$rc" -eq 0 ]; then res=PASS; else res=FAIL; fail=1; fi
  printf '%s\t%s\t%s\t%s\n' "$name" "$res" "$rc" "$log" >> "$SUMMARY"
  printf '%-28s %s (rc=%s) log=%s\n' "$name" "$res" "$rc" "$log"
}

run_sh  ftrace-rootcap "$SELF_DIR/device-ftrace-rootcap.sh"
run_sh  mem-dump       "$SELF_DIR/device-mem-dump.sh"
run_sh  r1-readonly    "$SELF_DIR/host-r1-readonly.sh"
run_py  parse-trace    "$SELF_DIR/host-parse-trace.py"
run_py  diff-props     "$SELF_DIR/host-diff-props.py"
run_py  scan-strings   "$SELF_DIR/host-scan-memory-strings.py"

printf 'OVERALL %s\n' "$([ "$fail" -eq 0 ] && echo PASS || echo FAIL)" | tee -a "$SUMMARY" >/dev/null
cat "$SUMMARY"
exit "$fail"
