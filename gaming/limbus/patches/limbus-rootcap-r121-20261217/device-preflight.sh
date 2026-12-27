#!/bin/sh
# device-preflight.sh — limbus-rootcap r121 R3/R4 read-only preflight for the rooted Android target (POSIX sh)
#
# Purpose: before --place/sampling on the a-slot root Android target (stock TB322FC 259, 6.6.118-android15-8 GKI),
# verify every assumption the r109 kit + r121 spec make, WITHOUT writing anything:
#   - root (uid 0), kernel 6.6.118 string
#   - TRACE_ROOT=/sys/kernel/tracing present and kprobe/uprobe/trace control files writable
#   - syscall tracepoint enables present (events/syscalls/sys_enter_{openat,statx,faccessat}/enable);
#     on kernels without an events/syscalls group (stock 259) this is WARN (spec s: lines skipped), not FAIL
#   - kprobe symbols do_sys_openat2 / do_faccessat / vfs_statx present in available_filter_functions
#   - current ring buffer within the PITFALLS #843 safe envelope (buffer_size_kb <= 65536 KiB/CPU and
#     buffer_total_size_kb <= MAX_BUF_KB * NCPU when that file exists; NCPU from /proc/cpuinfo)
#   - /apex/com.android.runtime/lib64/bionic/libc.so sha256 equals the stock 259 build the r121 uprobe
#     offsets were computed from (mismatch => pull libc to host and rerun fetch-stock-libc-offsets.sh --from-libc)
#   - .sealing_reports directory presence / file count (informational only; never writes it)
#
# Read-only: no writes, no mounts, no rm. Exit 0 = PREFLIGHT_OK, 2 = PREFLIGHT_RED (>=1 FAIL).
# Env overrides (self-test / non-default paths): TRACE_ROOT LIBC_PATH EXPECT_LIBC_SHA PROC_VERSION_FILE
#   PROC_ROOT PKG SEALING_DIR MAX_BUF_KB FAKE_UID
#
# Usage: device-preflight.sh [--self-test]
set -u

TRACE_ROOT=${TRACE_ROOT:-/sys/kernel/tracing}
LIBC_PATH=${LIBC_PATH:-/apex/com.android.runtime/lib64/bionic/libc.so}
EXPECT_LIBC_SHA=${EXPECT_LIBC_SHA:-62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970}
PROC_VERSION_FILE=${PROC_VERSION_FILE:-/proc/version}
PROC_ROOT=${PROC_ROOT:-/proc}
PKG=${PKG:-com.ProjectMoon.LimbusCompany}
SEALING_DIR=${SEALING_DIR:-/data/user/0/$PKG/.sealing_reports}
MAX_BUF_KB=${MAX_BUF_KB:-65536}
KPROBE_SYMS=${KPROBE_SYMS:-"do_sys_openat2 do_faccessat vfs_statx"}
SYSCALL_EVENTS=${SYSCALL_EVENTS:-"sys_enter_openat sys_enter_statx sys_enter_faccessat"}

pf_fail=0
pf_warn=0
pf_ok=0
pf_note() { printf '%s %s\n' "$1" "$2"; }
pf_pass() { pf_ok=$((pf_ok + 1)); pf_note OK "$1"; }
pf_failc() { pf_fail=$((pf_fail + 1)); pf_note FAIL "$1"; }
pf_warnc() { pf_warn=$((pf_warn + 1)); pf_note WARN "$1"; }

num_gt() { awk -v a="$1" -v b="$2" 'BEGIN{ if (a !~ /^[0-9]+$/ || b !~ /^[0-9]+$/) exit 2; exit !((a + 0) > (b + 0)) }'; }

cmd_preflight() {
  uid=${FAKE_UID:-$(id -u 2>/dev/null || echo unknown)}
  if [ "$uid" = "0" ]; then pf_pass "root uid=0"; else pf_failc "not root: uid=$uid (need su -c)"; fi

  if [ -r "$PROC_VERSION_FILE" ] && grep -q '6\.6\.118' "$PROC_VERSION_FILE" 2>/dev/null; then
    pf_pass "kernel 6.6.118 string"
  else
    pf_warnc "kernel version line lacks 6.6.118 (read $PROC_VERSION_FILE; offsets/kprobe ABI assumed for 6.6.118 GKI)"
  fi

  if [ -d "$TRACE_ROOT" ]; then
    pf_pass "trace_root_present=$TRACE_ROOT"
  else
    pf_failc "trace_root missing: $TRACE_ROOT (tracefs not attached; see RUNBOOK R3 pre-gate)"
  fi
  for f in kprobe_events uprobe_events tracing_on buffer_size_kb; do
    if [ -e "$TRACE_ROOT/$f" ] && [ -w "$TRACE_ROOT/$f" ]; then
      pf_pass "writable $f"
    else
      pf_failc "missing or not writable: $TRACE_ROOT/$f"
    fi
  done

  if [ ! -d "$TRACE_ROOT/events/syscalls" ]; then
    pf_warnc "events/syscalls group absent on this kernel (stock 259): syscall tracepoints unavailable; spec s: lines will be skipped"
  else
    for ev in $SYSCALL_EVENTS; do
      if [ -e "$TRACE_ROOT/events/syscalls/$ev/enable" ]; then
        pf_pass "event $ev present"
      else
        pf_failc "syscall event missing: $TRACE_ROOT/events/syscalls/$ev/enable (spec s: line will fail)"
      fi
    done
  fi

  aff="$TRACE_ROOT/available_filter_functions"
  if [ -r "$aff" ]; then
    for s in $KPROBE_SYMS; do
      if grep -qw -- "$s" "$aff" 2>/dev/null; then
        pf_pass "kprobe symbol found: $s"
      else
        if [ "$s" = "vfs_statx" ]; then
          pf_warnc "kprobe symbol missing: $s (only used by the commented vfs_statx alternative)"
        else
          pf_failc "kprobe symbol missing: $s (primary spec line uses it; use pt_regs fallback lines in probes-stock-r121.spec)"
        fi
      fi
    done
  else
    pf_warnc "available_filter_functions unreadable ($aff); kprobe symbol check skipped (--place is the backstop)"
  fi

  bsk=$(cat "$TRACE_ROOT/buffer_size_kb" 2>/dev/null | head -1 | tr -d ' \r')
  case "$bsk" in
    ''|*[!0-9]*) pf_warnc "buffer_size_kb unreadable: [$bsk]" ;;
    *)
      if num_gt "$bsk" "$MAX_BUF_KB"; then
        pf_failc "buffer_size_kb=$bsk KiB/CPU exceeds safe cap $MAX_BUF_KB (PITFALLS #843); run device-ftrace-rootcap.sh --cleanup / set <= 4096 before capture"
      else
        pf_pass "buffer_size_kb=$bsk KiB/CPU within cap $MAX_BUF_KB"
      fi
      ;;
  esac
  if [ -r "$TRACE_ROOT/buffer_total_size_kb" ]; then
    btk=$(head -1 "$TRACE_ROOT/buffer_total_size_kb" 2>/dev/null | tr -d ' \r')
    # total cap scales with CPU count: buffer_total_size_kb is the sum over per-CPU ring buffers
    # (e.g. --cleanup restores 16387 KiB/CPU => 131096 KiB on 8 CPUs), so compare against MAX_BUF_KB * NCPU.
    ncpu=0
    if [ -r "$PROC_ROOT/cpuinfo" ]; then
      ncpu=$(grep -c '^processor[[:space:]]*:' "$PROC_ROOT/cpuinfo" 2>/dev/null || echo 0)
    fi
    case "$ncpu" in ''|*[!0-9]*) ncpu=0 ;; esac
    [ "$ncpu" -ge 1 ] 2>/dev/null || ncpu=${NCPU_OVERRIDE:-1}
    max_total=${MAX_TOTAL_BUF_KB:-$((MAX_BUF_KB * ncpu))}
    case "$btk" in
      ''|*[!0-9]*) pf_warnc "buffer_total_size_kb unreadable: [$btk]" ;;
      *)
        if num_gt "$btk" "$max_total"; then
          pf_failc "buffer_total_size_kb=$btk KiB exceeds safe cap $max_total (MAX_BUF_KB=$MAX_BUF_KB x ${ncpu} CPUs; PITFALLS #843)"
        else
          pf_pass "buffer_total_size_kb=$btk KiB within cap $max_total (MAX_BUF_KB=$MAX_BUF_KB x ${ncpu} CPUs)"
        fi
        ;;
    esac
  fi

  if [ -r "$LIBC_PATH" ]; then
    sz=$(wc -c < "$LIBC_PATH" 2>/dev/null | tr -d ' ')
    if command -v sha256sum >/dev/null 2>&1; then
      sha=$(sha256sum "$LIBC_PATH" 2>/dev/null | awk '{print $1}')
      if [ "$sha" = "$EXPECT_LIBC_SHA" ]; then
        pf_pass "libc sha256 matches stock 259 build ($sha size=$sz)"
      else
        pf_failc "libc sha256 MISMATCH got=$sha want=$EXPECT_LIBC_SHA size=$sz (pull $LIBC_PATH to host, rerun fetch-stock-libc-offsets.sh --from-libc)"
      fi
    else
      pf_warnc "sha256sum unavailable; libc identity not verified (size=$sz)"
    fi
  else
    pf_failc "libc unreadable: $LIBC_PATH"
  fi

  if [ -d "$SEALING_DIR" ]; then
    nfiles=$(find "$SEALING_DIR" -type f 2>/dev/null | wc -l | tr -d ' ')
    pf_note INFO "sealing_dir_present=yes files=$nfiles (read-only; never write/delete there)"
  else
    pf_note INFO "sealing_dir_present=no path=$SEALING_DIR (normal before first launch)"
  fi

  if [ "$pf_fail" -eq 0 ]; then
    printf 'PREFLIGHT_OK ok=%s warn=%s fails=0\n' "$pf_ok" "$pf_warn"
    return 0
  fi
  printf 'PREFLIGHT_RED ok=%s warn=%s fails=%s\n' "$pf_ok" "$pf_warn" "$pf_fail"
  return 2
}

# --probe-write: SELinux/DAC writability probe. Writes tracing_on=0 (the same value --place writes first).
# Only run after device-preflight.sh reports PREFLIGHT_OK and device-ftrace-rootcap.sh --cleanup.
cmd_probe_write() {
  [ -d "$TRACE_ROOT" ] || { printf 'RED trace root missing: %s\n' "$TRACE_ROOT"; return 2; }
  cur=$(head -1 "$TRACE_ROOT/tracing_on" 2>/dev/null | tr -d ' \r')
  if [ "$cur" != "0" ]; then
    printf 'WRITE_PROBE_SKIP tracing_on=%s (not 0; run device-ftrace-rootcap.sh --cleanup first)\n' "${cur:-unreadable}"
    return 2
  fi
  if printf '0\n' > "$TRACE_ROOT/tracing_on" 2>/dev/null; then
    printf 'WRITE_PROBE_OK trace_root=%s tracing_on=0 unchanged\n' "$TRACE_ROOT"
    return 0
  fi
  printf 'WRITE_PROBE_DENIED tracefs write failed: %s/tracing_on (SELinux su domain not allowed? report, do not setenforce)\n' "$TRACE_ROOT"
  return 2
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

  td="${TMPDIR:-/tmp}/rcap-preflight-selftest.$$"
  rm -rf "$td"
  tr="$td/trace"; mkdir -p "$tr/events/syscalls/sys_enter_openat" "$tr/events/syscalls/sys_enter_statx" \
    "$tr/events/syscalls/sys_enter_faccessat" "$td/proc"
  printf '0\n' > "$tr/tracing_on"
  printf '16387\n' > "$tr/buffer_size_kb"
  printf '32768\n' > "$tr/buffer_total_size_kb"
  : > "$tr/kprobe_events"
  : > "$tr/uprobe_events"
  printf 'do_sys_openat2\nvfs_statx\ndo_faccessat\nsome_other\n' > "$tr/available_filter_functions"
  for ev in sys_enter_openat sys_enter_statx sys_enter_faccessat; do : > "$tr/events/syscalls/$ev/enable"; done
  printf 'Linux version 6.6.118-android15-8-g350f378eb496-ab14943902-4k (build)\n' > "$td/version"
  printf 'fake-libc-bytes\n' > "$td/libc.so"
  lsha=$(sha256sum "$td/libc.so" | awk '{print $1}')

  run_pf() {
    env TRACE_ROOT="$tr" LIBC_PATH="$td/libc.so" EXPECT_LIBC_SHA="$lsha" \
      PROC_VERSION_FILE="$td/version" PROC_ROOT="$td/proc" SEALING_DIR="$td/no-sealing" \
      FAKE_UID=0 /bin/sh "$0"
  }
  expect_rc "good fixture passes" 0 run_pf

  # negative controls: each mutation must turn it RED
  expect_rc "non-root uid must be RED" 2 env TRACE_ROOT="$tr" LIBC_PATH="$td/libc.so" EXPECT_LIBC_SHA="$lsha" \
    PROC_VERSION_FILE="$td/version" PROC_ROOT="$td/proc" SEALING_DIR="$td/no-sealing" FAKE_UID=2000 /bin/sh "$0"
  expect_rc "missing trace root must be RED" 2 env TRACE_ROOT="$td/nope" LIBC_PATH="$td/libc.so" EXPECT_LIBC_SHA="$lsha" \
    PROC_VERSION_FILE="$td/version" PROC_ROOT="$td/proc" SEALING_DIR="$td/no-sealing" FAKE_UID=0 /bin/sh "$0"
  expect_rc "libc sha mismatch must be RED" 2 env TRACE_ROOT="$tr" LIBC_PATH="$td/libc.so" EXPECT_LIBC_SHA="deadbeef" \
    PROC_VERSION_FILE="$td/version" PROC_ROOT="$td/proc" SEALING_DIR="$td/no-sealing" FAKE_UID=0 /bin/sh "$0"

  printf '262144\n' > "$tr/buffer_size_kb"
  expect_rc "buffer_size_kb 262144 (PITFALLS #843) must be RED" 2 run_pf
  printf '16387\n' > "$tr/buffer_size_kb"

  printf '131072\n' > "$tr/buffer_total_size_kb"
  expect_rc "buffer_total_size_kb over cap must be RED" 2 run_pf
  printf '32768\n' > "$tr/buffer_total_size_kb"

  printf 'do_faccessat\nsome_other\n' > "$tr/available_filter_functions"
  expect_rc "missing primary kprobe symbol must be RED" 2 run_pf
  printf 'do_sys_openat2\nvfs_statx\ndo_faccessat\n' > "$tr/available_filter_functions"

  rm -f "$tr/events/syscalls/sys_enter_statx/enable"
  expect_rc "missing syscall event enable (group present) must be RED" 2 run_pf
  : > "$tr/events/syscalls/sys_enter_statx/enable"

  # kernel without events/syscalls group (stock 259): WARN only, must not turn the run RED
  mv "$tr/events/syscalls" "$td/syscalls.aside"
  out=$(run_pf 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -q 'WARN events/syscalls group absent'; then
    pass "missing events/syscalls group is WARN only (rc=0)"
  else
    fail "missing events/syscalls group rc=$rc out=[$out]"
  fi
  mv "$td/syscalls.aside" "$tr/events/syscalls"

  # 8-CPU total buffer: --cleanup restores 16387 KiB/CPU => 131096 KiB total must be OK
  printf 'processor\t: 0\nprocessor\t: 1\nprocessor\t: 2\nprocessor\t: 3\nprocessor\t: 4\nprocessor\t: 5\nprocessor\t: 6\nprocessor\t: 7\n' > "$td/proc/cpuinfo"
  printf '131096\n' > "$tr/buffer_total_size_kb"
  expect_rc "8-CPU buffer_total_size_kb 131096 within 8x cap -> OK" 0 run_pf
  printf '524289\n' > "$tr/buffer_total_size_kb"
  expect_rc "8-CPU buffer_total_size_kb over 8x cap must be RED" 2 run_pf
  printf '32768\n' > "$tr/buffer_total_size_kb"
  rm -f "$td/proc/cpuinfo"

  # kernel version mismatch is only a WARN (must NOT turn the run RED)
  printf 'Linux version 7.0.0-mainline\n' > "$td/version"
  expect_rc "kernel version mismatch is WARN only" 0 run_pf
  printf 'Linux version 6.6.118-android15-8-g350f378eb496-ab14943902-4k (build)\n' > "$td/version"

  # anti-regression: preflight body must stay read-only (no rm / mount / writes to trace root)
  body=$(awk '/^cmd_preflight\(\)/{f=1} f{print} f&&/^}/{exit}' "$0")
  if printf '%s\n' "$body" | grep -Eq '(^|[^a-z])(rm|mount|tee)[[:space:]]|>[[:space:]]*"\$TRACE_ROOT|>[[:space:]]*"\$LIBC_PATH'; then
    fail "preflight body contains write/rm/mount action"
  else
    pass "preflight body is read-only (no rm/mount/write into trace root or libc)"
  fi
  sealing_lines=$(printf '%s\n' "$body" | grep -E 'SEALING_DIR|sealing' | grep -E '>[[:space:]]*"?\$SEALING_DIR|>>|rm -|touch ' || true)
  if [ -n "$sealing_lines" ]; then
    fail "preflight body mutates sealing dir: $sealing_lines"
  else
    pass "preflight body never mutates .sealing_reports"
  fi

  # --probe-write selftest (fake trace root files owned by this user)
  expect_rc "probe-write on tracing_on=0 -> OK" 0 env TRACE_ROOT="$tr" /bin/sh "$0" --probe-write
  printf '1\n' > "$tr/tracing_on"
  expect_rc "probe-write on tracing_on=1 -> SKIP rc=2" 2 env TRACE_ROOT="$tr" /bin/sh "$0" --probe-write
  printf '0\n' > "$tr/tracing_on"
  expect_rc "probe-write on missing trace root -> rc=2" 2 env TRACE_ROOT="$td/nope" /bin/sh "$0" --probe-write

  rm -rf "$td"
  printf 'SELFTEST result=%s total=%s pass=%s fail=%s\n' \
    "$([ "$st_fail" -eq 0 ] && echo PASS || echo FAIL)" "$((st_pass + st_fail))" "$st_pass" "$st_fail"
  [ "$st_fail" -eq 0 ]
}

case "${1:-}" in
  --self-test|--selftest) cmd_selftest; exit $? ;;
  --probe-write) cmd_probe_write; exit $? ;;
  '') cmd_preflight; exit $? ;;
  *) printf 'usage: %s [--self-test] [--probe-write]\n' "$0" >&2; exit 2 ;;
esac
