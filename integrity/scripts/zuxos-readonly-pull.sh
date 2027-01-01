#!/usr/bin/env bash
# shellcheck disable=SC2016
# zuxos-readonly-pull.sh — host-side, parameterized read-only pull for a ZUXOS (slot a) window.
#
# Covers:
#   - /odm/etc/selinux/precompiled_sepolicy (+ the three precompiled *.sha256 files)
#   - /system/etc/selinux/plat_sepolicy_and_mapping.sha256
#   - /system/etc/selinux/plat_sepolicy.cil (optional source comparison)
#   - /system/etc/seccomp_policy/ (list + pull every regular file when present)
#   - /proc/<pid>/status Seccomp/Seccomp_filters snippet (--pid PID or --package PKG resolves main pid)
#   - APK base.apk + split*.apk sha256 (--package PKG; unreadable -> denied, never a fake hash)
#
# No hardcoded user home, username, device serial, or project-external fixed path.  SERIAL and
# OUT_DIR are supplied by CLI flags or environment.  The caller must hold device-lock and set
# DEVICE_LOCK_HELD=1 (a real-device run without it is refused; self-test uses a fake ADB_BIN).
#
# Usage:
#   SERIAL=<serial> DEVICE_LOCK_HELD=1 integrity/scripts/zuxos-readonly-pull.sh pull \
#       --out DIR [--package PKG] [--pid PID]
#   SERIAL=<serial> DEVICE_LOCK_HELD=1 integrity/scripts/zuxos-readonly-pull.sh status \
#       --out DIR (--pid PID | --package PKG)
#   integrity/scripts/zuxos-readonly-pull.sh self-test
#
# Manifest columns (manifest.tsv, tab-separated):
#   path kind rc bytes expected_bytes sha256 status note artifact
# status is one of ok|missing|error|denied.  Only status=ok owns a file under artifacts/;
# missing/error/denied never land as a valid artifact (raw error text is kept under logs/).
# Remote exit-code convention: 7=missing, 9=not regular file, 13=denied; adb rc is 0 on many
# adb-shell paths, so classification uses an explicit remote probe + output validation + size.
set -uo pipefail

SELF=${BASH_SOURCE[0]}
ADB_BIN=${ADB_BIN:-adb}

MODE=""
SERIAL=${SERIAL:-}
OUT_DIR=${OUT_DIR:-}
PKG=${PACKAGE:-}
PID=${PID:-}

usage() {
  cat <<'EOF'
Usage:
  zuxos-readonly-pull.sh pull --out DIR [--serial SERIAL] [--package PKG] [--pid PID]
  zuxos-readonly-pull.sh status --out DIR [--serial SERIAL] (--pid PID | --package PKG)
  zuxos-readonly-pull.sh self-test
Environment fallbacks: SERIAL, OUT_DIR, PACKAGE, PID, ADB_BIN.
Device modes require SERIAL + OUT_DIR; caller must hold device-lock and export DEVICE_LOCK_HELD=1.
EOF
}

die() { printf 'ERROR: %s\n' "$*" >&2; exit 2; }

need_arg() {
  [ "$#" -ge 2 ] || die "missing value for $1"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    pull|status|self-test)
      [ -z "$MODE" ] || die "multiple subcommands"
      MODE=$1; shift ;;
    --serial) need_arg "$@"; SERIAL=$2; shift 2 ;;
    --out) need_arg "$@"; OUT_DIR=$2; shift 2 ;;
    --package) need_arg "$@"; PKG=$2; shift 2 ;;
    --pid) need_arg "$@"; PID=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1 (try --help)" ;;
  esac
done

[ -n "$MODE" ] || { usage >&2; exit 2; }

safe_name() {
  printf '%s' "$1" | sed 's|^/||; s|/|__|g; s|[^A-Za-z0-9._-]|_|g'
}

# Remote snippets are POSIX sh; the ": TOKEN" no-op lets the self-test fake adb dispatch them.
PROBE_SH=': ZXPROBE; p=$1; if [ ! -e "$p" ]; then printf "ZXPROBE\tmissing\t0\n"; elif [ ! -f "$p" ]; then printf "ZXPROBE\tnotfile\t0\n"; elif [ ! -r "$p" ]; then printf "ZXPROBE\tdenied\t0\n"; else sz=$(stat -c %s "$p" 2>/dev/null || wc -c < "$p" 2>/dev/null || printf "?"); printf "ZXPROBE\tok\t%s\n" "$sz"; fi'
PULL_SH=': ZXCAT; p=$1; [ -e "$p" ] || exit 7; [ -f "$p" ] || exit 9; [ -r "$p" ] || exit 13; exec cat "$p"'
DIR_SH=': ZXDIR; p=$1; if [ ! -e "$p" ]; then printf "ZXDIR\tmissing\n"; elif [ ! -d "$p" ]; then printf "ZXDIR\tnotdir\n"; elif [ ! -r "$p" ]; then printf "ZXDIR\tdenied\n"; else printf "ZXDIR\tok\n"; fi'
LIST_SH=': ZXLIST; p=$1; for f in "$p"/*; do [ -f "$f" ] || continue; printf "ZXFILE\t%s\n" "$f"; done'
PM_SH=': ZXPM; pkg=$1; pm path "$pkg" 2>&1'
PIDS_SH=': ZXPID; pkg=$1; pids=$(pidof "$pkg" 2>/dev/null); if [ -z "$pids" ]; then pids=$(ps -A 2>/dev/null | awk -v p="$pkg" "{n=NF; if (\$n==p) print \$2}"); fi; for x in $pids; do case "$x" in *[!0-9]*) ;; *) printf "ZXPID\t%s\n" "$x";; esac; done'

APK_HASH_PY='import sys, hashlib
h = hashlib.sha256(); n = 0
r = sys.stdin.buffer.read
while True:
    b = r(1 << 20)
    if not b: break
    n += len(b); h.update(b)
print(n, h.hexdigest())'

MANIFEST=""
LOGDIR=""
LAST_STATUS=""
LAST_ARTIFACT=""

init_out() {
  mkdir -p "$OUT_DIR/artifacts" "$OUT_DIR/logs" || die "cannot create OUT_DIR: $OUT_DIR"
  LOGDIR="$OUT_DIR/logs"
}

init_manifest() {
  MANIFEST=$1
  printf 'path\tkind\trc\tbytes\texpected_bytes\tsha256\tstatus\tnote\tartifact\n' > "$MANIFEST"
}

mf_write() {
  local path=$1 kind=$2 rc=$3 bytes=$4 expected=$5 sha=$6 status=$7 note=$8 artifact=$9
  note=${note//$'\t'/ }
  note=${note//$'\r'/ }
  note=${note//$'\n'/ }
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$path" "$kind" "$rc" "$bytes" "$expected" "$sha" "$status" "$note" "$artifact" >> "$MANIFEST"
}

remote_capture() { # timeout_s outfile errfile script [args...]
  local t=$1 out=$2 err=$3 script=$4; shift 4
  timeout -k 5 "$t" "$ADB_BIN" -s "$SERIAL" exec-out sh -c "$script" sh "$@" >"$out" 2>"$err"
}

detect_error_text() { # file -> prints reason, returns 0 when it looks like a remote error text
  local f=$1 first size
  first=$(head -c 512 "$f" 2>/dev/null | LC_ALL=C tr -d '\r' | head -n 1)
  case "$first" in
    "cat: "*"No such file or directory"*) printf 'cat_no_such_file'; return 0 ;;
    "cat: "*"Permission denied"*) printf 'cat_permission_denied'; return 0 ;;
    "cat: "*"not a directory"*) printf 'cat_not_a_directory'; return 0 ;;
    "cat: "*"Is a directory"*) printf 'cat_is_a_directory'; return 0 ;;
    "ls: "*"No such file or directory"*) printf 'ls_no_such_file'; return 0 ;;
    "sh: "*"not found"*) printf 'sh_not_found'; return 0 ;;
    "adb: "*"error:"*) printf 'adb_error'; return 0 ;;
    "error: "*|"Error: "*|"Exception"*) printf 'remote_error'; return 0 ;;
    "Permission denied"*) printf 'permission_denied'; return 0 ;;
  esac
  size=$(wc -c < "$f" 2>/dev/null || printf '0')
  if [ "$size" -lt 4096 ] && LC_ALL=C grep -aqE '(cat|sh|ls|adb|stat): .*(No such file or directory|Permission denied|not found)' "$f" 2>/dev/null; then
    printf 'remote_error_text'; return 0
  fi
  return 1
}

# probe_remote PATH -> global PROBE_STATUS / PROBE_SIZE / PROBE_RC / PROBE_RAW
probe_remote() {
  local p=$1 safe out tmp err
  safe=$(safe_name "$p")
  tmp=$(mktemp "$LOGDIR/${safe}.probe.out.XXXXXX") || die "mktemp failed"
  err=$(mktemp "$LOGDIR/${safe}.probe.err.XXXXXX") || die "mktemp failed"
  remote_capture 45 "$tmp" "$err" "$PROBE_SH" "$p"
  PROBE_RC=$?
  out=$(tr -d '\r' < "$tmp" 2>/dev/null || true)
  PROBE_STATUS=$(printf '%s\n' "$out" | awk -F'\t' '$1=="ZXPROBE"{print $2; exit}')
  PROBE_SIZE=$(printf '%s\n' "$out" | awk -F'\t' '$1=="ZXPROBE"{print $3; exit}')
  PROBE_RAW=$out
  rm -f "$err"
  if [ -z "$PROBE_STATUS" ]; then
    PROBE_STATUS="error"
    PROBE_RAW=$(tr '\n' '|' < "$tmp" 2>/dev/null | cut -c1-200)
  fi
  case "$PROBE_SIZE" in *[!0-9]*|"") PROBE_SIZE="?" ;; esac
  rm -f "$tmp"
}

pull_item() { # path kind
  local p=$1 kind=$2 safe rc bytes expected sha reason status note artifact tmp errf log_err
  safe=$(safe_name "$p")
  LAST_STATUS=""
  LAST_ARTIFACT="-"
  probe_remote "$p"
  case "$PROBE_STATUS" in
    missing)
      mf_write "$p" "$kind" 7 0 0 - missing "probe=missing${PROBE_RAW:+ raw=$PROBE_RAW}" -
      LAST_STATUS=missing
      return 0 ;;
    denied)
      mf_write "$p" "$kind" 13 0 0 - denied "probe=denied${PROBE_RAW:+ raw=$PROBE_RAW}" -
      LAST_STATUS=denied
      return 0 ;;
    notfile)
      mf_write "$p" "$kind" 9 0 0 - error "probe=not_regular_file" -
      LAST_STATUS=error
      return 0 ;;
    ok) : ;;
    *)
      mf_write "$p" "$kind" "${PROBE_RC:-1}" 0 "?" - error "probe_failed rc=${PROBE_RC:-?} raw=${PROBE_RAW:0:160}" -
      LAST_STATUS=error
      return 0 ;;
  esac
  expected=$PROBE_SIZE
  tmp=$(mktemp "$LOGDIR/${safe}.pull.out.XXXXXX") || die "mktemp failed"
  errf="$LOGDIR/${safe}.pull.err"
  remote_capture 180 "$tmp" "$errf" "$PULL_SH" "$p"
  rc=$?
  bytes=$(wc -c < "$tmp" | tr -d ' ')
  reason=$(detect_error_text "$tmp" || true)
  if [ -n "$reason" ]; then
    log_err="$LOGDIR/${safe}.error.txt"
    cp "$tmp" "$log_err" 2>/dev/null || true
  fi
  status=""
  note=""
  if [ "$rc" -eq 7 ]; then
    status=missing; note="pull_rc=7"
  elif [ "$rc" -eq 13 ]; then
    status=denied; note="pull_rc=13"
  elif [ -n "$reason" ]; then
    case "$reason" in
      *permission*|*denied*) status=denied ;;
      *) status=error ;;
    esac
    note="error_text=$reason rc=$rc"
  elif [ "$rc" -ne 0 ]; then
    status=error; note="pull_rc=$rc"
  elif [ "$expected" != "?" ] && [ "$bytes" != "$expected" ]; then
    status=error; note="size_mismatch expected=$expected got=$bytes"
  elif [ "$bytes" -eq 0 ] && [ "$expected" != "0" ]; then
    status=error; note="empty_output expected=${expected}"
  elif [ "$expected" = "?" ]; then
    status=error; note="unknown_remote_size"
  else
    status=ok; note="probe_size=$expected"
  fi
  if [ "$status" != "ok" ]; then
    [ -f "$tmp" ] && cp "$tmp" "$LOGDIR/${safe}.rejected.txt" 2>/dev/null || true
    rm -f "$tmp"
    mf_write "$p" "$kind" "$rc" "$bytes" "$expected" - "$status" "$note" -
    LAST_STATUS=$status
    return 0
  fi
  sha=$(sha256sum "$tmp" | awk '{print $1}')
  artifact="artifacts/${safe}"
  mv -f "$tmp" "$OUT_DIR/$artifact" || die "cannot store artifact for $p"
  mf_write "$p" "$kind" 0 "$bytes" "$expected" "$sha" ok "$note" "$artifact"
  LAST_STATUS=ok
  LAST_ARTIFACT=$artifact
}

pull_fixed_policy() {
  pull_item /odm/etc/selinux/precompiled_sepolicy policy
  pull_item /odm/etc/selinux/precompiled_sepolicy.plat_sepolicy_and_mapping.sha256 policy_sha
  pull_item /odm/etc/selinux/precompiled_sepolicy.product_sepolicy_and_mapping.sha256 policy_sha
  pull_item /odm/etc/selinux/precompiled_sepolicy.system_ext_sepolicy_and_mapping.sha256 policy_sha
  pull_item /system/etc/selinux/plat_sepolicy_and_mapping.sha256 policy_sha
  pull_item /system/etc/selinux/plat_sepolicy.cil policy_source
}

pull_seccomp_policy_dir() {
  local dir=/system/etc/seccomp_policy safe tmp err out state files=0 listing rel
  safe=$(safe_name "$dir")
  tmp=$(mktemp "$LOGDIR/${safe}.dirprobe.out.XXXXXX") || die "mktemp failed"
  err=$(mktemp "$LOGDIR/${safe}.dirprobe.err.XXXXXX") || die "mktemp failed"
  remote_capture 45 "$tmp" "$err" "$DIR_SH" "$dir"
  out=$(tr -d '\r' < "$tmp" 2>/dev/null || true)
  state=$(printf '%s\n' "$out" | awk -F'\t' '$1=="ZXDIR"{print $2; exit}')
  rm -f "$err"
  case "$state" in
    ok) : ;;
    missing)
      rm -f "$tmp"
      mf_write "$dir" seccomp_dir 7 0 0 - missing "dir_probe=missing" -
      return 0 ;;
    denied)
      rm -f "$tmp"
      mf_write "$dir" seccomp_dir 13 0 0 - denied "dir_probe=denied" -
      return 0 ;;
    *)
      rm -f "$tmp"
      mf_write "$dir" seccomp_dir 1 0 0 - error "dir_probe=${state:-failed}" -
      return 0 ;;
  esac
  rm -f "$tmp"
  listing="$OUT_DIR/seccomp_policy.ls.txt"
  tmp=$(mktemp "$LOGDIR/${safe}.list.out.XXXXXX") || die "mktemp failed"
  err=$(mktemp "$LOGDIR/${safe}.list.err.XXXXXX") || die "mktemp failed"
  remote_capture 45 "$tmp" "$err" "$LIST_SH" "$dir"
  tr -d '\r' < "$tmp" | sed -n 's/^ZXFILE\t//p' > "$listing" 2>/dev/null || true
  rm -f "$err"
  files=$(grep -c . "$listing" 2>/dev/null || true)
  files=${files:-0}
  mf_write "$dir" seccomp_dir 0 0 0 - ok "files=$files" "seccomp_policy.ls.txt"
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in
      "$dir"/*) pull_item "$rel" seccomp_policy ;;
      *) mf_write "$rel" seccomp_policy 1 0 0 - error "unexpected_list_path" - ;;
    esac
  done < "$listing"
  rm -f "$tmp"
}

apk_collect() {
  local safe tmp err out rc p paths_found=0
  if [ -z "$PKG" ]; then
    printf 'apk_skipped=no_package_provided\n' >> "$OUT_DIR/run-meta.txt"
    return 0
  fi
  safe="pm-path"
  tmp=$(mktemp "$LOGDIR/${safe}.out.XXXXXX") || die "mktemp failed"
  err=$(mktemp "$LOGDIR/${safe}.err.XXXXXX") || die "mktemp failed"
  remote_capture 45 "$tmp" "$err" "$PM_SH" "$PKG"
  rc=$?
  out=$(tr -d '\r' < "$tmp" 2>/dev/null || true)
  printf 'package=%s\npm_path_rc=%s\n' "$PKG" "$rc" >> "$OUT_DIR/run-meta.txt"
  printf '%s\n' "$out" > "$LOGDIR/pm-path.txt"
  cp "$err" "$LOGDIR/pm-path.err" 2>/dev/null || true
  rm -f "$err"
  if [ "$rc" -ne 0 ]; then
    rm -f "$tmp"
    mf_write "apk:$PKG" apk "$rc" 0 0 - error "pm_path_rc=$rc" -
    return 0
  fi
  if ! printf '%s\n' "$out" | grep -q '^package:'; then
    rm -f "$tmp"
    mf_write "apk:$PKG" apk 1 0 0 - missing "pm_path_no_package_line" -
    return 0
  fi
  printf '# path sha256 bytes\n' > "$OUT_DIR/apk-sha256.txt"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    paths_found=$((paths_found + 1))
    apk_hash_one "$p"
  done < <(printf '%s\n' "$out" | sed -n 's/^package://p')
  if [ "$paths_found" -eq 0 ]; then
    mf_write "apk:$PKG" apk 1 0 0 - missing "pm_path_no_parseable_path" -
  fi
  rm -f "$tmp"
}

apk_hash_one() {
  local p=$1 safe rc bytes expected reason status note errf tmp pyout bcount bhash
  safe=$(safe_name "$p")
  LAST_STATUS=""
  probe_remote "$p"
  case "$PROBE_STATUS" in
    missing)
      printf '# MISSING %s\n' "$p" >> "$OUT_DIR/apk-sha256.txt"
      mf_write "$p" apk 7 0 0 - missing "probe=missing" -
      return 0 ;;
    denied)
      printf '# DENIED %s\n' "$p" >> "$OUT_DIR/apk-sha256.txt"
      mf_write "$p" apk 13 0 0 - denied "probe=denied permission denied" -
      return 0 ;;
    notfile)
      mf_write "$p" apk 9 0 0 - error "probe=not_regular_file" -
      return 0 ;;
    ok) : ;;
    *)
      mf_write "$p" apk "${PROBE_RC:-1}" 0 "?" - error "probe_failed" -
      return 0 ;;
  esac
  expected=$PROBE_SIZE
  errf="$LOGDIR/${safe}.apk.err"
  pyout=$(mktemp "$LOGDIR/${safe}.apk.hash.XXXXXX") || die "mktemp failed"
  timeout -k 5 900 "$ADB_BIN" -s "$SERIAL" exec-out sh -c "$PULL_SH" sh "$p" 2>"$errf" \
    | python3 -c "$APK_HASH_PY" > "$pyout"
  rc=${PIPESTATUS[0]}
  bcount=""
  bhash=""
  if [ -s "$pyout" ]; then
    read -r bcount bhash < "$pyout" || true
  fi
  rm -f "$pyout"
  case "$bcount" in *[!0-9]*|"") bcount="?" ;; esac
  if ! printf '%s' "$bhash" | grep -qE '^[0-9a-f]{64}$'; then
    bhash="?"
  fi
  reason=$(detect_error_text "$errf" || true)
  status=ok
  note="probe_size=$expected"
  if [ "$rc" -eq 7 ]; then
    status=missing; note="pull_rc=7"
  elif [ "$rc" -eq 13 ]; then
    status=denied; note="pull_rc=13"
  elif [ -n "$reason" ]; then
    case "$reason" in
      *permission*|*denied*) status=denied ;;
      *) status=error ;;
    esac
    note="error_text=$reason rc=$rc"
  elif [ "$rc" -ne 0 ]; then
    status=error; note="pull_rc=$rc"
  elif [ "$expected" = "?" ]; then
    status=error; note="unknown_remote_size"
  elif [ "$bcount" = "?" ] || [ "$bhash" = "?" ]; then
    status=error; note="hash_pipeline_failed"
  elif [ "$bcount" != "$expected" ]; then
    status=error; note="size_mismatch expected=$expected got=$bcount"
  fi
  if [ "$status" = "ok" ]; then
    printf '%s  %s\n' "$bhash" "$p" >> "$OUT_DIR/apk-sha256.txt"
    mf_write "$p" apk 0 "$bcount" "$expected" "$bhash" ok "$note" "apk-sha256.txt"
  else
    printf '# %s %s (status=%s note=%s)\n' "$(printf '%s' "$status" | tr '[:lower:]' '[:upper:]')" "$p" "$status" "$note" >> "$OUT_DIR/apk-sha256.txt"
    mf_write "$p" apk "$rc" "$( [ "$bcount" = "?" ] && printf 0 || printf '%s' "$bcount" )" "$expected" - "$status" "$note" -
  fi
}

resolve_package_pid() {
  local tmp err out pids
  tmp=$(mktemp "$LOGDIR/pidof.out.XXXXXX") || die "mktemp failed"
  err=$(mktemp "$LOGDIR/pidof.err.XXXXXX") || die "mktemp failed"
  remote_capture 30 "$tmp" "$err" "$PIDS_SH" "$PKG"
  out=$(tr -d '\r' < "$tmp" 2>/dev/null || true)
  pids=$(printf '%s\n' "$out" | awk -F'\t' '$1=="ZXPID"{print $2}' | sort -n | uniq | tr '\n' ' ')
  pids=${pids% }
  rm -f "$tmp" "$err"
  RESOLVED_PIDS=$pids
}

pull_proc_status() { # path pid
  local path=$1 pid=$2 snippet full_art sha bytes note st
  pull_item "$path" proc_status
  if [ "$LAST_STATUS" != "ok" ]; then
    return 0
  fi
  full_art="$OUT_DIR/$LAST_ARTIFACT"
  snippet="$OUT_DIR/proc-status-seccomp.txt"
  {
    printf '# source=%s pid=%s captured_utc=%s\n' "$path" "$pid" "$(date -u +%FT%TZ)"
    LC_ALL=C sed -n -E '/^(Name|Pid|Uid|Gid|TracerPid|Seccomp|Seccomp_filters):/p' "$full_art"
  } > "$snippet"
  bytes=$(wc -c < "$snippet" | tr -d ' ')
  sha=$(sha256sum "$snippet" | awk '{print $1}')
  if grep -q '^Seccomp:' "$snippet"; then
    st=ok; note="seccomp_lines_extracted"
  else
    st=error; note="Seccomp line missing in status"
  fi
  mf_write "${path}#Seccomp" proc_status_filtered 0 "$bytes" "$bytes" "$sha" "$st" "$note" "proc-status-seccomp.txt"
}

status_collect() {
  local pid_use=""
  if [ -n "$PID" ]; then
    case "$PID" in *[!0-9]*) die "--pid must be numeric: $PID" ;; esac
    pid_use=$PID
    printf 'pid=%s\npid_source=--pid\n' "$PID" >> "$OUT_DIR/run-meta.txt"
  elif [ -n "$PKG" ]; then
    resolve_package_pid
    printf 'pid_package=%s\npid_candidates=%s\n' "$PKG" "${RESOLVED_PIDS:-}" >> "$OUT_DIR/run-meta.txt"
    if [ -z "${RESOLVED_PIDS:-}" ]; then
      mf_write "proc-status:package=$PKG" proc_status 1 0 0 - missing "no_pid_found_for_package" -
      return 0
    fi
    pid_use=$(printf '%s' "$RESOLVED_PIDS" | awk '{print $1}')
    printf 'pid_selected=%s\n' "$pid_use" >> "$OUT_DIR/run-meta.txt"
  else
    return 0
  fi
  pull_proc_status "/proc/${pid_use}/status" "$pid_use"
}

run_self_test() {
  local tmp fx fake out out2 pass=0 fail=0
  local pat_home pat_users MANIFEST_TEST
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/zuxos-pull-selftest.XXXXXX") || { echo "SELFTEST FAIL: mktemp"; exit 1; }
  cleanup_selftest_dir=$tmp
  trap 'rm -rf "$cleanup_selftest_dir"' EXIT

  pass_msg() { pass=$((pass + 1)); }
  fail_msg() { fail=$((fail + 1)); echo "SELFTEST FAIL: $*" >&2; }
  assert_eq() { # label got exp
    if [ "$2" = "$3" ]; then pass_msg; else fail_msg "$1 got=[$2] exp=[$3]"; fi
  }

  # 1) syntax + lint + no hardcoded home
  if bash -n "$SELF" 2>"$tmp/bashn.err"; then pass_msg; else fail_msg "bash -n: $(cat "$tmp/bashn.err")"; fi
  if command -v shellcheck >/dev/null 2>&1; then
    if shellcheck "$SELF" >"$tmp/shellcheck.out" 2>&1; then pass_msg; else fail_msg "shellcheck: $(head -20 "$tmp/shellcheck.out")"; fi
  else
    echo "SELFTEST NOTE: shellcheck not installed; skipped"
  fi
  pat_home="/ho""me/"
  pat_users="/Us""ers/"
  if grep -nE "$pat_home|$pat_users" "$SELF" >"$tmp/homehits" 2>/dev/null; then
    fail_msg "hardcoded home path in script: $(head -3 "$tmp/homehits")"
  else
    pass_msg
  fi

  # 2) synthetic remote tree
  fx="$tmp/fixture"
  mkdir -p "$fx/odm/etc/selinux" "$fx/system/etc/selinux" "$fx/system/etc/seccomp_policy" \
           "$fx/data/app/com.example.fixture" "$fx/proc/4242"
  printf 'policy-bytes-fixture-0123456789-ABCDEFGHIJKLMNOPQRSTUVWXYZ\n' > "$fx/odm/etc/selinux/precompiled_sepolicy"
  printf 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef  /system/etc/selinux/plat_sepolicy_and_mapping.sha256\n' \
    > "$fx/system/etc/selinux/plat_sepolicy_and_mapping.sha256"
  printf 'cat: /system/etc/selinux/plat_sepolicy.cil: No such file or directory\n' \
    > "$fx/system/etc/selinux/plat_sepolicy.cil"
  printf 'secret-sha\n' > "$fx/odm/etc/selinux/precompiled_sepolicy.product_sepolicy_and_mapping.sha256"
  chmod 000 "$fx/odm/etc/selinux/precompiled_sepolicy.product_sepolicy_and_mapping.sha256"
  printf 'allow foo\n' > "$fx/system/etc/seccomp_policy/untrusted_app.policy"
  printf 'allow bar\n' > "$fx/system/etc/seccomp_policy/system_server.policy"
  printf 'denied-policy\n' > "$fx/system/etc/seccomp_policy/app_denied.policy"
  chmod 000 "$fx/system/etc/seccomp_policy/app_denied.policy"
  printf 'BASEAPK-fixture-content\n' > "$fx/data/app/com.example.fixture/base.apk"
  printf 'SPLIT-fixture-content\n' > "$fx/data/app/com.example.fixture/split_config.arm64_v8a.apk"
  chmod 000 "$fx/data/app/com.example.fixture/split_config.arm64_v8a.apk"
  cat > "$fx/pm-path.out" <<'EOF'
package:/data/app/com.example.fixture/base.apk
package:/data/app/com.example.fixture/split_config.arm64_v8a.apk
package:/data/app/com.example.fixture/split_config.x86.apk
EOF
  printf 'ZXPID\t4242\n' > "$fx/pidof.out"
  cat > "$fx/proc/4242/status" <<'EOF'
Name:	com.example.fixture
Pid:	4242
Uid:	10105	10105	10105	10105
Gid:	10105	10105	10105	10105
TracerPid:	0
Seccomp:	2
Seccomp_filters:	1
NoNewPrivs:	1
EOF

  fake="$tmp/fake-adb"
  cat > "$fake" <<'FAKEADB'
#!/usr/bin/env bash
set -u
if [ "${1:-}" = "-s" ]; then shift 2; fi
if [ "${1:-}" = "exec-out" ]; then shift; fi
if [ "${1:-}" != "sh" ] || [ "${2:-}" != "-c" ]; then
  echo "fake-adb: unsupported invocation: $*" >&2
  exit 64
fi
script=$3
shift 4
root=${FAKE_ADB_ROOT:?}
f="${root}${1:-}"
case "$script" in
  *ZXPROBE*)
    if [ ! -e "$f" ]; then printf 'ZXPROBE\tmissing\t0\n'
    elif [ ! -f "$f" ]; then printf 'ZXPROBE\tnotfile\t0\n'
    elif [ ! -r "$f" ]; then printf 'ZXPROBE\tdenied\t0\n'
    else printf 'ZXPROBE\tok\t%s\n' "$(wc -c < "$f" | tr -d ' ')"
    fi
    ;;
  *ZXCAT*)
    [ -e "$f" ] || exit 7
    [ -f "$f" ] || exit 9
    [ -r "$f" ] || exit 13
    cat "$f"
    ;;
  *ZXDIR*)
    if [ ! -e "$f" ]; then printf 'ZXDIR\tmissing\n'
    elif [ ! -d "$f" ]; then printf 'ZXDIR\tnotdir\n'
    elif [ ! -r "$f" ]; then printf 'ZXDIR\tdenied\n'
    else printf 'ZXDIR\tok\n'
    fi
    ;;
  *ZXLIST*)
    for x in "$f"/*; do
      [ -f "$x" ] || continue
      rel=${x#"$root"}
      printf 'ZXFILE\t%s\n' "$rel"
    done
    ;;
  *ZXPM*)
    cat "$root/pm-path.out" 2>/dev/null || true
    ;;
  *ZXPID*)
    cat "$root/pidof.out" 2>/dev/null || true
    ;;
  *)
    echo "fake-adb: unsupported script token: ${script:0:60}" >&2
    exit 64
    ;;
esac
FAKEADB
  chmod +x "$fake"

  out="$tmp/out"
  if ! ADB_BIN="$fake" FAKE_ADB_ROOT="$fx" DEVICE_LOCK_HELD=1 \
      bash "$SELF" pull --out "$out" --serial SELFTEST --package com.example.fixture \
      > "$tmp/pull.log" 2>&1; then
    fail_msg "pull run failed: $(tail -20 "$tmp/pull.log")"
  else
    pass_msg
  fi
  MANIFEST_TEST="$out/manifest.tsv"
  if [ -f "$MANIFEST_TEST" ]; then pass_msg; else fail_msg "manifest.tsv missing"; fi

  # 3) manifest structural checks
  assert_eq "manifest header" \
    "$(head -1 "$MANIFEST_TEST" 2>/dev/null)" \
    "$(printf 'path\tkind\trc\tbytes\texpected_bytes\tsha256\tstatus\tnote\tartifact')"
  if awk -F'\t' 'NF!=9{print NR": NF="NF; bad=1} END{exit bad}' "$MANIFEST_TEST"; then
    pass_msg
  else
    fail_msg "manifest rows without 9 fields"
  fi
  if awk -F'\t' 'NR>1 && $7 !~ /^(ok|missing|error|denied)$/{print; bad=1} END{exit bad}' "$MANIFEST_TEST"; then
    pass_msg
  else
    fail_msg "manifest status outside enum"
  fi
  if awk -F'\t' 'NR>1 && $7!="ok" && $9!="-"{print; bad=1} END{exit bad}' "$MANIFEST_TEST"; then
    pass_msg
  else
    fail_msg "non-ok row has artifact"
  fi

  status_of() { awk -F'\t' -v p="$1" 'NR>1 && $1==p {print $7; exit}' "$MANIFEST_TEST"; }
  field_of() { awk -F'\t' -v p="$1" -v n="$2" 'NR>1 && $1==p {print $n; exit}' "$MANIFEST_TEST"; }
  assert_status() {
    local got
    got=$(status_of "$1")
    assert_eq "status $1" "$got" "$2"
  }

  assert_status /odm/etc/selinux/precompiled_sepolicy ok
  assert_status /odm/etc/selinux/precompiled_sepolicy.plat_sepolicy_and_mapping.sha256 missing
  assert_status /odm/etc/selinux/precompiled_sepolicy.product_sepolicy_and_mapping.sha256 denied
  assert_status /odm/etc/selinux/precompiled_sepolicy.system_ext_sepolicy_and_mapping.sha256 missing
  assert_status /system/etc/selinux/plat_sepolicy_and_mapping.sha256 ok
  assert_status /system/etc/selinux/plat_sepolicy.cil error
  assert_status /system/etc/seccomp_policy ok
  assert_status /system/etc/seccomp_policy/untrusted_app.policy ok
  assert_status /system/etc/seccomp_policy/app_denied.policy denied
  assert_status /data/app/com.example.fixture/base.apk ok
  assert_status /data/app/com.example.fixture/split_config.arm64_v8a.apk denied
  assert_status /data/app/com.example.fixture/split_config.x86.apk missing
  assert_status /proc/4242/status ok
  assert_status '/proc/4242/status#Seccomp' ok

  # 4) value checks: size/sha and no fake artifacts
  local exp_sha got_sha art
  exp_sha=$(sha256sum "$fx/odm/etc/selinux/precompiled_sepolicy" | awk '{print $1}')
  got_sha=$(field_of /odm/etc/selinux/precompiled_sepolicy 6)
  assert_eq "precompiled sha" "$got_sha" "$exp_sha"
  assert_eq "precompiled bytes" "$(field_of /odm/etc/selinux/precompiled_sepolicy 4)" \
    "$(wc -c < "$fx/odm/etc/selinux/precompiled_sepolicy" | tr -d ' ')"
  art=$(field_of /odm/etc/selinux/precompiled_sepolicy 9)
  if [ -f "$out/$art" ]; then pass_msg; else fail_msg "ok artifact missing: $art"; fi
  exp_sha=$(sha256sum "$fx/data/app/com.example.fixture/base.apk" | awk '{print $1}')
  got_sha=$(field_of /data/app/com.example.fixture/base.apk 6)
  assert_eq "base.apk sha" "$got_sha" "$exp_sha"
  assert_eq "denied apk sha field" "$(field_of /data/app/com.example.fixture/split_config.arm64_v8a.apk 6)" "-"
  if grep -q '^# DENIED /data/app/com.example.fixture/split_config.arm64_v8a.apk' "$out/apk-sha256.txt"; then
    pass_msg
  else
    fail_msg "apk-sha256.txt missing DENIED record"
  fi
  if grep -q '^Seccomp:[[:space:]]*2$' "$out/proc-status-seccomp.txt"; then pass_msg; else fail_msg "Seccomp snippet missing"; fi
  if grep -RIl 'No such file or directory' "$out/artifacts" >/dev/null 2>&1; then
    fail_msg "error text landed in artifacts/"
  else
    pass_msg
  fi
  # every ok row artifact exists; every non-ok artifact column is '-'
  while IFS=$'\t' read -r p _k _rc _b _e _s st _n arte; do
    [ "$p" = "path" ] && continue
    if [ "$st" = "ok" ]; then
      if [ -f "$out/$arte" ]; then pass_msg; else fail_msg "ok artifact missing for $p: $arte"; fi
    else
      assert_eq "non-ok artifact col $p" "$arte" "-"
    fi
  done < "$MANIFEST_TEST"

  # 5) standalone status mode
  out2="$tmp/out-status"
  if ADB_BIN="$fake" FAKE_ADB_ROOT="$fx" DEVICE_LOCK_HELD=1 \
      bash "$SELF" status --out "$out2" --serial SELFTEST --pid 4242 \
      > "$tmp/status.log" 2>&1; then
    pass_msg
  else
    fail_msg "status run failed: $(tail -20 "$tmp/status.log")"
  fi
  assert_eq "status manifest Seccomp row" \
    "$(awk -F'\t' 'NR>1 && $1=="/proc/4242/status#Seccomp" {print $7; exit}' "$out2/manifest-status.tsv" 2>/dev/null)" "ok"

  echo "SELFTEST $( [ "$fail" -eq 0 ] && echo PASS || echo FAIL ): pass=$pass fail=$fail"
  [ "$fail" -eq 0 ]
}

if [ "$MODE" = "self-test" ]; then
  run_self_test
  exit $?
fi

# Device modes: parameter + lock validation.
[ -n "$SERIAL" ] || die "SERIAL/--serial is required (no default serial)"
case "$SERIAL" in
  *[!A-Za-z0-9._:-]*) die "SERIAL contains unsafe characters: $SERIAL" ;;
esac
[ -n "$OUT_DIR" ] || die "OUT_DIR/--out is required"
if [ "$ADB_BIN" = "adb" ] && [ "${DEVICE_LOCK_HELD:-0}" != "1" ]; then
  die "refusing real-device run without device-lock marker: hold device-lock and export DEVICE_LOCK_HELD=1"
fi

init_out
{
  printf 'mode=%s\n' "$MODE"
  printf 'started_utc=%s\n' "$(date -u +%FT%TZ)"
  printf 'adb_bin=%s\n' "$ADB_BIN"
  printf 'serial=%s\n' "$SERIAL"
  printf 'package=%s\n' "$PKG"
  printf 'pid=%s\n' "$PID"
} > "$OUT_DIR/run-meta.txt"

if [ "$MODE" = "pull" ]; then
  init_manifest "$OUT_DIR/manifest.tsv"
  pull_fixed_policy
  pull_seccomp_policy_dir
  apk_collect
  status_collect
  printf 'finished_utc=%s\n' "$(date -u +%FT%TZ)" >> "$OUT_DIR/run-meta.txt"
  printf 'manifest=%s\n' "$OUT_DIR/manifest.tsv"
  printf 'ok_count=%s\n' "$(awk -F'\t' 'NR>1 && $7=="ok"{n++} END{print n+0}' "$MANIFEST")"
  printf 'non_ok_count=%s\n' "$(awk -F'\t' 'NR>1 && $7!="ok"{n++} END{print n+0}' "$MANIFEST")"
elif [ "$MODE" = "status" ]; then
  [ -n "$PID" ] || [ -n "$PKG" ] || die "status mode needs --pid or --package"
  init_manifest "$OUT_DIR/manifest-status.tsv"
  MANIFEST="$OUT_DIR/manifest-status.tsv"
  status_collect
  printf 'finished_utc=%s\n' "$(date -u +%FT%TZ)" >> "$OUT_DIR/run-meta.txt"
  printf 'manifest=%s\n' "$MANIFEST"
else
  die "unsupported mode: $MODE"
fi
