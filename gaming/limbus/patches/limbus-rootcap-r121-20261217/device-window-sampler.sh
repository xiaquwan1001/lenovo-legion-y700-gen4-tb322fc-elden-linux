#!/bin/sh
# device-window-sampler.sh — limbus-rootcap r121 device-side observer (POSIX sh, root; read-only w.r.t. target)
#
# Subcommands
#   --run PKG OUTDIR        R4 in-window sampler: wait for the app process, then immediately call
#                           device-mem-dump.sh --snapshot + --dump-mem in the same su invocation and grade
#                           elapsed time against WIN_END (default 2.8 s).
#   --family-tids OUTFILE   R3 helper: wait for the app process, write pid=<pid> and tids=<t1,t2,...>
#                           (from /proc/<pid>/task) so host-parse-trace.py can pass --app-pid.
#   --wait-death OUTFILE SECONDS   R2 helper: wait for the app process, then watch until it dies or SECONDS
#                           elapse; write survived_s / alive_at_end (launch + survival baseline).
#   --probe-pid             print the first matching pid (rc 0/1)
#   --classify ELAPSED      grade ELAPSED against WIN_END (0 WINDOW_OK / 3 WINDOW_MISSED / 2 RED)
#   --self-test             offline self-test (synthetic /proc + fake memdump; no device access)
#
# Why this exists: the r109 R4 runbook launched the app from the host and then did 2-3 adb round trips
# (pidof -> snapshot -> dump-mem). Each adb round trip costs ~100-300 ms, so the +0.2..+2.8 s live window
# could be missed before /proc/<pid>/mem dumping even starts. Running the observer ON the device removes
# that latency. Also: the app process comm is the package name truncated to 15 bytes by the kernel
# (com.ProjectMoon), so `pidof <full.package>` is not reliable on stock Android; /proc/*/comm scanning is.
#
# Read-only w.r.t. the target: no ptrace, no gcore, no Frida; memory is read by device-mem-dump.sh via
# /proc/<pid>/mem; .sealing_reports is never touched here. Nothing is written outside OUTDIR/OUTFILE.
#
# Timing clock: /proc/uptime (monotonic, 2-decimal resolution; same clock r24 used).
# Env overrides: PKG PROC_ROOT WIN_END WAIT_MAX POLL MEMDUMP
# Exit codes: 0 OK; 2 RED (bad args/window/memdump); 3 NO_PID_TIMEOUT; 4 WINDOW_MISSED;
#             5 SAMPLE_RED (snapshot/dump failed: TracerPid!=0, process died, or device-mem-dump RED).
set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PKG=${PKG:-com.ProjectMoon.LimbusCompany}
PROC_ROOT=${PROC_ROOT:-/proc}
WIN_END=${WIN_END:-2.8}
WAIT_MAX=${WAIT_MAX:-15}
POLL=${POLL:-0.02}
MEMDUMP=${MEMDUMP:-$SELF_DIR/device-mem-dump.sh}

die() { printf 'RED %s\n' "$*" >&2; exit 2; }

uptime_s() {
  awk '{print $1; exit}' "$PROC_ROOT/uptime" 2>/dev/null
}

win_ok() {
  awk -v e="$WIN_END" 'BEGIN{
    if (e !~ /^[0-9]+(\.[0-9]+)?$/) { print "RED win_end not decimal: " e; exit 1 }
    if (e + 0 <= 0.2) { print "RED win_end must be > 0.2: " e; exit 1 }
    if (e + 0 > 2.8) { print "RED win_end above 2.8: " e; exit 1 }
    printf "OK win_end=%s\n", e
  }'
}

classify_elapsed() {
  awk -v e="$1" -v w="$WIN_END" 'BEGIN{
    if (e !~ /^-?[0-9]+(\.[0-9]+)?$/) { print "RED elapsed not numeric: " e; exit 2 }
    if (e + 0 < 0) { print "RED elapsed negative: " e; exit 2 }
    if (e + 0 <= w + 0) { printf "WINDOW_OK elapsed=%s win_end=%s\n", e, w; exit 0 }
    printf "WINDOW_MISSED elapsed=%s win_end=%s\n", e, w; exit 3
  }'
}

# app process comm is the package name truncated to 15 bytes by the kernel (TASK_COMM_LEN-1); some
# stock builds keep only the tail (seen on 259: "n.LimbusCompany" for com.ProjectMoon.LimbusCompany).
# /proc/<pid>/cmdline carries the full package name, so match either comm form OR the cmdline token.
find_pid() {
  short=$(printf '%s' "$PKG" | cut -c1-15)
  tail15=$(printf '%s' "$PKG" | sed 's/^.*\(.\{15\}\)$/\1/')
  for c in "$PROC_ROOT"/[0-9]*/comm; do
    [ -r "$c" ] || continue
    name=""
    IFS= read -r name < "$c" 2>/dev/null || continue
    pid=${c#"$PROC_ROOT"/}
    pid=${pid%/comm}
    case "$name" in
      "$short"|"$tail15"|"$PKG")
        printf '%s\n' "$pid"
        return 0
        ;;
    esac
    if [ -r "$PROC_ROOT/$pid/cmdline" ]; then
      cmd=$(tr '\0' '\n' < "$PROC_ROOT/$pid/cmdline" 2>/dev/null | head -1)
      case "$cmd" in
        "$PKG"|"$PKG "*)
          printf '%s\n' "$pid"
          return 0
          ;;
      esac
    fi
  done
  return 1
}

# wait_pid_seen: sets PID_SEEN and T_SEEN; rc 0 found, 3 timeout (WAIT_MAX against /proc/uptime)
wait_pid_seen() {
  PID_SEEN=""; T_SEEN=""
  t_start=$(uptime_s)
  while :; do
    if PID_SEEN=$(find_pid); then
      T_SEEN=$(uptime_s)
      return 0
    fi
    now=$(uptime_s)
    if awk -v a="$t_start" -v b="$now" -v m="$WAIT_MAX" 'BEGIN{ exit !((b + 0 - a + 0) >= (m + 0)) }'; then
      return 3
    fi
    sleep "$POLL"
  done
}

cmd_probe_pid() {
  if find_pid; then return 0; else return 1; fi
}

cmd_family_tids() {
  outfile=${1:-}
  [ -n "$outfile" ] || die "family-tids needs OUTFILE"
  if ! wait_pid_seen; then
    printf 'pkg=%s\nRESULT=NO_PID_TIMEOUT wait_max=%s\n' "$PKG" "$WAIT_MAX" > "$outfile"
    printf 'NO_PID_TIMEOUT pkg=%s wait_max=%s\n' "$PKG" "$WAIT_MAX"
    return 3
  fi
  tids=""
  for t in "$PROC_ROOT/$PID_SEEN/task"/[0-9]*; do
    [ -d "$t" ] || continue
    n=${t##*/}
    if [ -z "$tids" ]; then tids=$n; else tids="$tids,$n"; fi
  done
  comm=""
  [ -r "$PROC_ROOT/$PID_SEEN/comm" ] && IFS= read -r comm < "$PROC_ROOT/$PID_SEEN/comm" 2>/dev/null
  {
    printf 'pkg=%s\n' "$PKG"
    printf 'pid=%s\n' "$PID_SEEN"
    printf 'comm=%s\n' "$comm"
    printf 't_seen_uptime=%s\n' "$T_SEEN"
    printf 'tids=%s\n' "$tids"
  } > "$outfile"
  printf 'FAMILY pid=%s comm=%s tids=%s\n' "$PID_SEEN" "$comm" "$tids"
  return 0
}

cmd_wait_death() {
  outfile=${1:-}; seconds=${2:-}
  [ -n "$outfile" ] && [ -n "$seconds" ] || die "wait-death needs OUTFILE SECONDS"
  case "$seconds" in ''|*[!0-9]*) die "wait-death seconds not uint: $seconds";; esac
  if ! wait_pid_seen; then
    printf 'pkg=%s\nRESULT=NO_PID_TIMEOUT wait_max=%s\n' "$PKG" "$WAIT_MAX" > "$outfile"
    printf 'NO_PID_TIMEOUT pkg=%s wait_max=%s\n' "$PKG" "$WAIT_MAX"
    return 3
  fi
  pid=$PID_SEEN
  t_seen=$T_SEEN
  deadline_s=$seconds
  survived=""; alive=yes
  while :; do
    if ! find_pid >/dev/null; then
      t_die=$(uptime_s)
      survived=$(awk -v a="$t_seen" -v b="$t_die" 'BEGIN{ printf "%.2f", (b + 0) - (a + 0) }')
      alive=no
      break
    fi
    now=$(uptime_s)
    if awk -v a="$t_seen" -v b="$now" -v s="$deadline_s" 'BEGIN{ exit !((b + 0 - a + 0) >= (s + 0)) }'; then
      t_end=$now
      break
    fi
    sleep "$POLL"
  done
  observed=$(awk -v a="$t_seen" -v b="${t_die:-$t_end}" 'BEGIN{ printf "%.2f", (b + 0) - (a + 0) }')
  {
    printf 'pkg=%s\n' "$PKG"
    printf 'pid=%s\n' "$pid"
    printf 't_seen_uptime=%s\n' "$t_seen"
    printf 'watch_seconds=%s\n' "$deadline_s"
    printf 'observed_s=%s\n' "$observed"
    printf 'survived_s=%s\n' "${survived:-}"
    printf 'alive_at_end=%s\n' "$alive"
  } > "$outfile"
  printf 'WAIT_DEATH pid=%s observed_s=%s survived_s=%s alive_at_end=%s\n' "$pid" "$observed" "${survived:-NA}" "$alive"
  return 0
}

cmd_run() {
  pkg=${1:-}; outdir=${2:-}
  [ -n "$pkg" ] && [ -n "$outdir" ] || die "run needs PKG OUTDIR"
  PKG=$pkg
  win_ok >/dev/null || { win_ok; return 2; }
  [ -r "$MEMDUMP" ] || die "device-mem-dump.sh unreadable: $MEMDUMP"
  [ -r "$PROC_ROOT/uptime" ] || die "proc uptime unreadable: $PROC_ROOT/uptime"
  mkdir -p "$outdir" || die "cannot create outdir: $outdir"
  timing="$outdir/window-timing.txt"

  t_start=$(uptime_s)
  if ! wait_pid_seen; then
    {
      printf 'pkg=%s\n' "$PKG"
      printf 'proc_root=%s\n' "$PROC_ROOT"
      printf 't_start_uptime=%s\n' "$t_start"
      printf 'wait_max=%s\n' "$WAIT_MAX"
      printf 'RESULT=NO_PID_TIMEOUT\n'
    } > "$timing"
    printf 'NO_PID_TIMEOUT pkg=%s wait_max=%s\n' "$PKG" "$WAIT_MAX"
    return 3
  fi
  pid=$PID_SEEN
  t_seen=$T_SEEN

  sh "$MEMDUMP" --snapshot "$pid" "$outdir" > "$outdir/snapshot.log" 2>&1
  snap_rc=$?
  t_snap=$(uptime_s)
  sh "$MEMDUMP" --dump-mem "$pid" "$outdir" > "$outdir/dump.log" 2>&1
  dump_rc=$?
  t_dump=$(uptime_s)

  elapsed=$(awk -v a="$t_seen" -v b="$t_dump" 'BEGIN{ printf "%.2f", (b + 0) - (a + 0) }')
  verdict=$(classify_elapsed "$elapsed")
  vrc=$?

  {
    printf 'pkg=%s\n' "$PKG"
    printf 'proc_root=%s\n' "$PROC_ROOT"
    printf 'pid=%s\n' "$pid"
    printf 't_start_uptime=%s\n' "$t_start"
    printf 't_seen_uptime=%s\n' "$t_seen"
    printf 't_after_snapshot_uptime=%s\n' "$t_snap"
    printf 't_after_dump_uptime=%s\n' "$t_dump"
    printf 'elapsed_seen_to_dump_s=%s\n' "$elapsed"
    printf 'win_end=%s\n' "$WIN_END"
    printf 'snapshot_rc=%s\n' "$snap_rc"
    printf 'dump_rc=%s\n' "$dump_rc"
    printf 'verdict_line=%s\n' "$verdict"
  } > "$timing"

  printf '%s\n' "$verdict"
  if [ "$snap_rc" -ne 0 ] || [ "$dump_rc" -ne 0 ]; then
    printf 'SAMPLE_RED snapshot_rc=%s dump_rc=%s (TracerPid!=0 / process died / memory read RED; sample invalid)\n' "$snap_rc" "$dump_rc"
    return 5
  fi
  if [ "$vrc" -ne 0 ]; then
    return 4
  fi
  return 0
}

cmd_selftest() {
  st_pass=0; st_fail=0
  pass() { st_pass=$((st_pass + 1)); printf 'PASS %s\n' "$1"; }
  fail() { st_fail=$((st_fail + 1)); printf 'FAIL %s\n' "$1"; }
  expect_rc() {
    desc=$1; want=$2; shift 2
    out=$("$@" 2>&1); rc=$?
    if [ "$rc" -eq "$want" ]; then pass "$desc (rc=$rc)"; else fail "$desc want rc=$want got rc=$rc out=[$out]"; fi
  }

  td="${TMPDIR:-/tmp}/rcap-sampler-selftest.$$"
  rm -rf "$td"; mkdir -p "$td/proc/1234/task/1234" "$td/proc/1234/task/1235" "$td/proc/999" "$td/emptyproc"

  # --- window parameter validation ---
  out=$(WIN_END=3.5 /bin/sh "$0" --run pkg "$td/o" 2>&1); rc=$?
  if [ "$rc" -eq 2 ]; then pass "win_end 3.5 rejected (rc=2)"; else fail "win_end 3.5 want rc=2 got rc=$rc out=[$out]"; fi
  out=$(WIN_END=0.1 /bin/sh "$0" --run pkg "$td/o" 2>&1); rc=$?
  if [ "$rc" -eq 2 ]; then pass "win_end 0.1 rejected (rc=2)"; else fail "win_end 0.1 want rc=2 got rc=$rc out=[$out]"; fi

  # --- elapsed classification ---
  t_cls() { WIN_END=2.8 /bin/sh "$0" --classify "$1"; }
  expect_rc "elapsed 0.50 -> WINDOW_OK" 0 t_cls 0.50
  expect_rc "elapsed 2.80 boundary -> WINDOW_OK" 0 t_cls 2.80
  expect_rc "elapsed 2.81 -> WINDOW_MISSED" 3 t_cls 2.81
  expect_rc "elapsed 3.10 -> WINDOW_MISSED" 3 t_cls 3.10
  expect_rc "elapsed -0.10 -> RED" 2 t_cls -0.10
  expect_rc "elapsed abc -> RED" 2 t_cls abc

  # --- find_pid on a fake /proc (app comm is truncated to 15 chars: com.ProjectMoon) ---
  printf 'com.ProjectMoon\n' > "$td/proc/1234/comm"
  printf 'init\n' > "$td/proc/999/comm"
  printf '100.00 0.00\n' > "$td/proc/uptime"
  printf '100.00 0.00\n' > "$td/emptyproc/uptime"
  out=$(PROC_ROOT="$td/proc" PKG=com.ProjectMoon.LimbusCompany /bin/sh "$0" --probe-pid 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && [ "$out" = "1234" ]; then pass "find_pid matches truncated comm com.ProjectMoon -> 1234"; else fail "find_pid got rc=$rc out=[$out]"; fi
  out=$(PROC_ROOT="$td/emptyproc" PKG=com.ProjectMoon.LimbusCompany /bin/sh "$0" --probe-pid 2>&1); rc=$?
  if [ "$rc" -eq 1 ]; then pass "find_pid no match -> rc=1"; else fail "find_pid no-match rc=$rc"; fi
  # tail-15 comm seen on stock 259 (n.LimbusCompany) must match without PKG workaround
  mkdir -p "$td/proc2/2468"
  printf 'n.LimbusCompany\n' > "$td/proc2/2468/comm"
  out=$(PROC_ROOT="$td/proc2" PKG=com.ProjectMoon.LimbusCompany /bin/sh "$0" --probe-pid 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && [ "$out" = "2468" ]; then pass "find_pid matches tail-15 comm n.LimbusCompany -> 2468"; else fail "find_pid tail-15 got rc=$rc out=[$out]"; fi
  # cmdline fallback: unrecognised comm but cmdline carries full package
  mkdir -p "$td/proc3/3579"
  printf 'some-worker\n' > "$td/proc3/3579/comm"
  printf 'com.ProjectMoon.LimbusCompany\0--flag\0' > "$td/proc3/3579/cmdline"
  out=$(PROC_ROOT="$td/proc3" PKG=com.ProjectMoon.LimbusCompany /bin/sh "$0" --probe-pid 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && [ "$out" = "3579" ]; then pass "find_pid falls back to /proc/<pid>/cmdline -> 3579"; else fail "find_pid cmdline got rc=$rc out=[$out]"; fi

  # --- --family-tids on fake /proc ---
  out=$(PROC_ROOT="$td/proc" PKG=com.ProjectMoon.LimbusCompany WAIT_MAX=5 /bin/sh "$0" --family-tids "$td/family.txt" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && grep -q '^pid=1234$' "$td/family.txt" && grep -q '^tids=1234,1235$' "$td/family.txt"; then
    pass "family-tids writes pid=1234 tids=1234,1235"
  else
    fail "family-tids rc=$rc out=[$out] file=[$(cat "$td/family.txt" 2>/dev/null | tr '\n' ' ')]"
  fi
  out=$(PROC_ROOT="$td/emptyproc" PKG=com.does.not.exist WAIT_MAX=0 /bin/sh "$0" --family-tids "$td/family-nopid.txt" 2>&1); rc=$?
  if [ "$rc" -eq 3 ] && grep -q '^RESULT=NO_PID_TIMEOUT' "$td/family-nopid.txt"; then
    pass "family-tids no pid -> rc=3 NO_PID_TIMEOUT"
  else
    fail "family-tids no-pid rc=$rc out=[$out]"
  fi

  # --- --wait-death on fake /proc (static uptime; 0 s watch => alive_at_end=yes immediately) ---
  out=$(PROC_ROOT="$td/proc" PKG=com.ProjectMoon.LimbusCompany WAIT_MAX=5 /bin/sh "$0" --wait-death "$td/death-alive.txt" 0 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && grep -q '^alive_at_end=yes$' "$td/death-alive.txt" && grep -q '^survived_s=$' "$td/death-alive.txt"; then
    pass "wait-death alive path writes alive_at_end=yes / empty survived_s"
  else
    fail "wait-death alive rc=$rc out=[$out] file=[$(cat "$td/death-alive.txt" 2>/dev/null | tr '\n' ' ')]"
  fi
  out=$(PROC_ROOT="$td/emptyproc" PKG=com.does.not.exist WAIT_MAX=0 /bin/sh "$0" --wait-death "$td/death-nopid.txt" 5 2>&1); rc=$?
  if [ "$rc" -eq 3 ]; then pass "wait-death no pid -> rc=3"; else fail "wait-death no-pid rc=$rc out=[$out]"; fi
  expect_rc "wait-death bad seconds must be RED" 2 env PROC_ROOT="$td/proc" PKG=com.ProjectMoon.LimbusCompany /bin/sh "$0" --wait-death "$td/x.txt" abc

  # --- --run positive path with a fake MEMDUMP (no real /proc/mem access) ---
  cat > "$td/fake-memdump.sh" <<'EOF'
#!/bin/sh
case "$1" in
  --snapshot) mkdir -p "$3/snapshot"; printf 'TracerPid:\t0\n' > "$3/snapshot/status"; echo "SNAPSHOT ok"; exit 0 ;;
  --dump-mem) mkdir -p "$3/regions"; printf 'fake-region\n' > "$3/regions/region_1_0.bin"; echo "DUMP_MEM_DONE regions=1"; exit 0 ;;
esac
exit 2
EOF
  out=$(PROC_ROOT="$td/proc" PKG=com.ProjectMoon.LimbusCompany MEMDUMP="$td/fake-memdump.sh" WAIT_MAX=1 \
        /bin/sh "$0" --run com.ProjectMoon.LimbusCompany "$td/out-ok" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^WINDOW_OK' && grep -q '^verdict_line=WINDOW_OK' "$td/out-ok/window-timing.txt" 2>/dev/null; then
    pass "run ok: fake memdump -> WINDOW_OK rc=0 + timing file"
  else
    fail "run positive rc=$rc out=[$out]"
  fi

  # --- --run negative: memdump RED (e.g. TracerPid!=0) must propagate rc=5 + SAMPLE_RED ---
  cat > "$td/fake-memdump-red.sh" <<'EOF'
#!/bin/sh
echo "RED TracerPid=1 nonzero" >&2
exit 2
EOF
  out=$(PROC_ROOT="$td/proc" PKG=com.ProjectMoon.LimbusCompany MEMDUMP="$td/fake-memdump-red.sh" WAIT_MAX=1 \
        /bin/sh "$0" --run com.ProjectMoon.LimbusCompany "$td/out-red" 2>&1); rc=$?
  if [ "$rc" -eq 5 ] && printf '%s' "$out" | grep -q '^SAMPLE_RED'; then
    pass "run negative: memdump RED -> rc=5 SAMPLE_RED"
  else
    fail "run negative want rc=5 got rc=$rc out=[$out]"
  fi

  # --- --run negative: no pid appears -> NO_PID_TIMEOUT rc=3 (WAIT_MAX=0 => immediate; fake uptime static) ---
  out=$(PROC_ROOT="$td/emptyproc" PKG=com.does.not.exist WAIT_MAX=0 MEMDUMP="$td/fake-memdump.sh" \
        /bin/sh "$0" --run com.does.not.exist "$td/out-nopid" 2>&1); rc=$?
  if [ "$rc" -eq 3 ] && printf '%s' "$out" | grep -q '^NO_PID_TIMEOUT'; then
    pass "run negative: no pid -> rc=3 NO_PID_TIMEOUT"
  else
    fail "no-pid want rc=3 got rc=$rc out=[$out]"
  fi

  # --- --run negative: bad args -> rc=2 ---
  expect_rc "run without args must be RED rc=2" 2 env /bin/sh "$0" --run

  # --- anti-regression: no ptrace/gcore/frida, never touches .sealing_reports ---
  body=$(awk '/^cmd_run\(\)/{f=1} f{print} f&&/^}/{exit}' "$0")
  if printf '%s\n' "$body" | grep -Eq 'ptrace|gcore|frida|sealing_reports'; then
    fail "cmd_run body mentions ptrace/gcore/frida/sealing_reports"
  else
    pass "cmd_run body has no ptrace/gcore/frida and never touches .sealing_reports"
  fi
  if grep -q 'device-mem-dump.sh' "$0"; then
    pass "default memory path is device-mem-dump.sh (/proc/<pid>/mem)"
  else
    fail "device-mem-dump.sh not referenced"
  fi

  rm -rf "$td"
  printf 'SELFTEST result=%s total=%s pass=%s fail=%s\n' \
    "$([ "$st_fail" -eq 0 ] && echo PASS || echo FAIL)" "$((st_pass + st_fail))" "$st_pass" "$st_fail"
  [ "$st_fail" -eq 0 ]
}

case "${1:-}" in
  --self-test|--selftest) cmd_selftest; exit $? ;;
  --run) shift; cmd_run "${1:-}" "${2:-}"; exit $? ;;
  --family-tids) shift; cmd_family_tids "${1:-}"; exit $? ;;
  --wait-death) shift; cmd_wait_death "${1:-}" "${2:-}"; exit $? ;;
  --probe-pid) cmd_probe_pid; exit $? ;;
  --classify) shift; classify_elapsed "${1:-}"; exit $? ;;
  *) printf 'usage: %s --self-test | --run PKG OUTDIR | --family-tids OUTFILE | --wait-death OUTFILE SECONDS | --probe-pid | --classify ELAPSED\n' "$0" >&2; exit 2 ;;
esac
