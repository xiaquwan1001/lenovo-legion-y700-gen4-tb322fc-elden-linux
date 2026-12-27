#!/bin/sh
# device-ftrace-rootcap.sh — limbus-rootcap device-side ftrace placement/cleanup (POSIX sh)
#
# 用途：在带 root 的安卓目标（设备等价，不按 SN/物理机区分；本机 a 槽 stock 259 + root 套件）上，
#       为「limbus 反作弊判定瞬间读取集」布 kprobe/uprobe + 少量 syscall 事件，并在用后完整清理。
# 设计约束（gaming/limbus/reports/limbus-rootcap-plan-20261215.md §2）：
#   - 环形缓冲上限 4096 KiB/CPU（默认 2048）；超过即 RED 拒绝 —— PITFALLS #843（256 MB/CPU 曾致设备硬复位）。
#   - 判定在 launch 后 47–132 ms 完成，进程约 +3.1–3.9 s 被 SIGALRM 杀；trace 用环形缓冲回看，
#     因此本脚本默认窗口 = +0.2…+2.8 s（内存 dump 活窗，见 device-mem-dump.sh）。
#   - 必须用 process_vm_readv // /proc/<pid>/mem 做内存 dump（非 ptrace），见 device-mem-dump.sh。
#   - 本脚本只做布点/清理/锚点/计划验证，**本身不 launch 任何 app、不写 app 数据**。
#
# 子命令：
#   --self-test            离线自测（合成夹具 + 阴性对照；不碰设备）
#   --plan SPEC            离线打印将要执行的设备命令并做全部校验（不写设备）
#   --place SPEC           实际布点（写 tracefs 临时探针）
#   --anchor T0FILE        写时间锚（host UTC + /proc/uptime）与窗口参数
#   --cleanup              关 trace、清 kprobe/uprobe/trace、还原缓冲并打印 TRACE_CLEANED
#
# 环境变量：TRACE_ROOT（默认 /sys/kernel/tracing）、BUF_KB（默认 2048）、WIN_START（0.2）、WIN_END（2.8）
set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
FIX="$SELF_DIR/fixtures"

TRACE_ROOT=${TRACE_ROOT:-/sys/kernel/tracing}
BUF_KB=${BUF_KB:-2048}
MAX_BUF_KB=4096
MIN_BUF_KB=256
RESTORE_BUF_KB=${RESTORE_BUF_KB:-16387}
WIN_START=${WIN_START:-0.2}
WIN_END=${WIN_END:-2.8}
PKG=${PKG:-com.ProjectMoon.LimbusCompany}

die() { printf 'RED %s\n' "$*" >&2; exit 2; }

buf_ok() {
  kb=$1
  case "$kb" in ''|*[!0-9]*) printf 'RED buffer_size_kb not uint: %s\n' "$kb"; return 1;; esac
  if [ "$kb" -lt "$MIN_BUF_KB" ]; then
    printf 'RED buffer_size_kb=%s below min %s\n' "$kb" "$MIN_BUF_KB"; return 1
  fi
  if [ "$kb" -gt "$MAX_BUF_KB" ]; then
    printf 'RED buffer_size_kb=%s exceeds cap %s (PITFALLS #843)\n' "$kb" "$MAX_BUF_KB"; return 1
  fi
  printf 'OK buffer_size_kb=%s (cap=%s)\n' "$kb" "$MAX_BUF_KB"
  return 0
}

win_ok() {
  s=$1; e=$2
  awk -v s="$s" -v e="$e" 'BEGIN{
    if (s !~ /^[0-9]+(\.[0-9]+)?$/ || e !~ /^[0-9]+(\.[0-9]+)?$/) { print "RED window not decimal: " s ".." e; exit 1 }
    if (s + 0 < 0.2) { print "RED window start below 0.2: " s; exit 1 }
    if (e + 0 > 2.8) { print "RED window end above 2.8: " e; exit 1 }
    if (s + 0 >= e + 0) { print "RED window start >= end: " s ".." e; exit 1 }
    printf "OK window=%s..%s\n", s, e
  }'
}

# spec_validate <spec> : 校验探针说明书并输出规范化行：
#   ENABLE <group/event>            -> 启用 /events/<group/event>/enable
#   KPROBE <p:name sym fields>      -> 追加到 kprobe_events
#   UPROBE <p:name lib:off fields>  -> 追加到 uprobe_events
# 任何坏行 / 空 spec / 重名 / 非法 offset 均 RED（非零退出）。
spec_validate() {
  spec=$1
  [ -r "$spec" ] || { printf 'RED spec unreadable: %s\n' "$spec"; return 2; }
  count=0
  names=""
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue;; esac
    case "$line" in
      s:*)
        ev=${line#s:}
        case "$ev" in
          */*) ;;
          *) printf 'RED bad s: event path: %s\n' "$line"; return 2;;
        esac
        case "$ev" in *[!A-Za-z0-9_/]*) printf 'RED bad s: event chars: %s\n' "$line"; return 2;; esac
        printf 'ENABLE %s\n' "$ev"
        count=$((count + 1))
        ;;
      k:*|r:*)
        kind=${line%%:*}; rest=${line#*:}
        # shellcheck disable=SC2086
        set -- $rest
        [ "$#" -ge 2 ] || { printf 'RED missing name/symbol: %s\n' "$line"; return 2; }
        name=$1; sym=$2; shift 2
        case "$name" in ''|*[!A-Za-z0-9_]*) printf 'RED bad probe name: %s\n' "$name"; return 2;; esac
        case "$sym" in ''|*[!A-Za-z0-9_.]*) printf 'RED bad kprobe symbol: %s\n' "$sym"; return 2;; esac
        if printf '%s\n' "$names" | grep -qx -- "$name"; then
          printf 'RED duplicate probe name: %s\n' "$name"; return 2
        fi
        names="$names$name
"
        fields=""
        for f in "$@"; do fields="$fields $f"; done
        if [ "$kind" = "k" ]; then
          printf 'KPROBE p:%s %s%s\n' "$name" "$sym" "$fields"
        else
          printf 'KPROBE r:%s %s%s\n' "$name" "$sym" "$fields"
        fi
        count=$((count + 1))
        ;;
      u:*)
        rest=${line#u:}
        # shellcheck disable=SC2086
        set -- $rest
        [ "$#" -ge 1 ] || { printf 'RED missing uprobe name: %s\n' "$line"; return 2; }
        name=$1; shift
        case "$name" in ''|*[!A-Za-z0-9_]*) printf 'RED bad probe name: %s\n' "$name"; return 2;; esac
        [ "$#" -ge 1 ] || { printf 'RED missing uprobe target: %s\n' "$line"; return 2; }
        target=$1; shift
        case "$target" in
          *:0x[0-9a-fA-F][0-9a-fA-F]*) ;;
          *) printf 'RED bad uprobe target/offset: %s\n' "$line"; return 2;;
        esac
        lib=${target%:*}
        off=${target##*:}
        case "$lib" in /*) ;; *) printf 'RED uprobe lib must be absolute: %s\n' "$lib"; return 2;; esac
        case "$off" in *[!0-9a-fA-Fx]*) printf 'RED bad uprobe offset: %s\n' "$off"; return 2;; esac
        if printf '%s\n' "$names" | grep -qx -- "$name"; then
          printf 'RED duplicate probe name: %s\n' "$name"; return 2
        fi
        names="$names$name
"
        fields=""
        for f in "$@"; do fields="$fields $f"; done
        printf 'UPROBE p:%s %s:%s%s\n' "$name" "$lib" "$off" "$fields"
        count=$((count + 1))
        ;;
      *)
        printf 'RED unknown spec prefix: %s\n' "$line"; return 2
        ;;
    esac
  done < "$spec"
  [ "$count" -gt 0 ] || { printf 'RED empty probe spec: %s\n' "$spec"; return 2; }
  printf 'SPEC_OK count=%s\n' "$count"
  return 0
}

# probe_evpath <KPROBE|UPROBE line> -> events/<group>/<event> (tracefs id)
probe_evpath() {
  kind=${1%% *}
  rest=${1#* }
  tok=${rest%% *}
  name=${tok#?:}
  case "$kind" in
    KPROBE) printf 'kprobes/%s\n' "$name" ;;
    UPROBE) printf 'uprobes/%s\n' "$name" ;;
  esac
}

cmd_plan() {
  spec=${1:-}
  [ -n "$spec" ] || die "plan needs SPEC"
  buf_ok "$BUF_KB" >/dev/null || { buf_ok "$BUF_KB"; return 2; }
  win_ok "$WIN_START" "$WIN_END" >/dev/null || { win_ok "$WIN_START" "$WIN_END"; return 2; }
  tmp="${TMPDIR:-/tmp}/rcap-plan.$$"
  spec_validate "$spec" > "$tmp" || { cat "$tmp"; rm -f "$tmp"; return 2; }
  printf 'PLAN trace_root=%s buf_kb=%s window=%s..%s pkg=%s\n' "$TRACE_ROOT" "$BUF_KB" "$WIN_START" "$WIN_END" "$PKG"
  printf "echo 0 > %s/tracing_on\n" "$TRACE_ROOT"
  printf "echo %s > %s/buffer_size_kb\n" "$BUF_KB" "$TRACE_ROOT"
  printf "echo > %s/kprobe_events\n" "$TRACE_ROOT"
  printf "echo > %s/uprobe_events\n" "$TRACE_ROOT"
  printf "echo > %s/trace\n" "$TRACE_ROOT"
  printf "echo nop > %s/current_tracer\n" "$TRACE_ROOT"
  while IFS= read -r pl; do
    case "$pl" in
      KPROBE\ *) printf "echo '%s' >> %s/kprobe_events\n" "${pl#KPROBE }" "$TRACE_ROOT"
        printf "echo 1 > %s/events/%s/enable\n" "$TRACE_ROOT" "$(probe_evpath "$pl")";;
      UPROBE\ *) printf "echo '%s' >> %s/uprobe_events\n" "${pl#UPROBE }" "$TRACE_ROOT"
        printf "echo 1 > %s/events/%s/enable\n" "$TRACE_ROOT" "$(probe_evpath "$pl")";;
      ENABLE\ *) printf "echo 1 > %s/events/%s/enable\n" "$TRACE_ROOT" "${pl#ENABLE }";;
    esac
  done < "$tmp"
  printf "echo 1 > %s/tracing_on\n" "$TRACE_ROOT"
  cat "$tmp" | grep -E '^(KPROBE|UPROBE|ENABLE) ' | sed 's/^/STEP /'
  rm -f "$tmp"
  return 0
}

cmd_place() {
  spec=${1:-}
  [ -n "$spec" ] || die "place needs SPEC"
  cmd_plan "$spec" >/dev/null || return 2
  tmp="${TMPDIR:-/tmp}/rcap-place.$$"
  spec_validate "$spec" > "$tmp" || { cat "$tmp"; rm -f "$tmp"; return 2; }
  [ -d "$TRACE_ROOT" ] || { rm -f "$tmp"; die "trace root missing: $TRACE_ROOT"; }

  w() { printf '%s\n' "$2" > "$1" || { rm -f "$tmp"; die "write failed: $1"; }; }
  w "$TRACE_ROOT/tracing_on" 0
  w "$TRACE_ROOT/buffer_size_kb" "$BUF_KB"
  w "$TRACE_ROOT/kprobe_events" ""
  w "$TRACE_ROOT/uprobe_events" ""
  w "$TRACE_ROOT/trace" ""
  w "$TRACE_ROOT/current_tracer" nop

  while IFS= read -r pl; do
    case "$pl" in
      KPROBE\ *) printf '%s\n' "${pl#KPROBE }" >> "$TRACE_ROOT/kprobe_events" || { rm -f "$tmp"; die "kprobe define failed: ${pl#KPROBE }"; }
        # creating an event does not enable it (events/enable was reset to 0 by --cleanup):
        # enable each probe event explicitly or the ring buffer stays empty (R3 12-25 defect #3)
        w "$TRACE_ROOT/events/$(probe_evpath "$pl")/enable" 1;;
      UPROBE\ *) printf '%s\n' "${pl#UPROBE }" >> "$TRACE_ROOT/uprobe_events" || { rm -f "$tmp"; die "uprobe define failed: ${pl#UPROBE }"; }
        w "$TRACE_ROOT/events/$(probe_evpath "$pl")/enable" 1;;
      ENABLE\ *) w "$TRACE_ROOT/events/${pl#ENABLE }/enable" 1;;
    esac
  done < "$tmp"
  rm -f "$tmp"

  rb=$(cat "$TRACE_ROOT/buffer_size_kb" 2>/dev/null | head -1)
  buf_ok "$rb" || die "readback buffer_size_kb bad: $rb"
  w "$TRACE_ROOT/tracing_on" 1
  printf 'PLACED trace_root=%s buffer_size_kb=%s kprobe_bytes=%s uprobe_bytes=%s %s\n' \
    "$TRACE_ROOT" "$rb" "$(wc -c < "$TRACE_ROOT/kprobe_events" 2>/dev/null)" \
    "$(wc -c < "$TRACE_ROOT/uprobe_events" 2>/dev/null)" "$(date '+%F %T %Z')"
  return 0
}

cmd_anchor() {
  t0file=${1:-}
  [ -n "$t0file" ] || die "anchor needs T0FILE"
  win_ok "$WIN_START" "$WIN_END" >/dev/null || { win_ok "$WIN_START" "$WIN_END"; return 2; }
  {
    printf 'host_utc=%s\n' "$(date -u '+%s.%N')"
    printf 'uptime=%s\n' "$(awk '{print $1}' /proc/uptime 2>/dev/null)"
    printf 'win_start=%s\n' "$WIN_START"
    printf 'win_end=%s\n' "$WIN_END"
    printf 'pkg=%s\n' "$PKG"
    printf 'note=mem dump window is +0.2..+2.8 s after launch; trace keeps ring buffer lookback\n'
  } > "$t0file" || die "anchor write failed: $t0file"
  cat "$t0file"
  return 0
}

cmd_cleanup() {
  [ -d "$TRACE_ROOT" ] || die "trace root missing: $TRACE_ROOT"
  w() { printf '%s\n' "$2" > "$1" 2>/dev/null; }
  w "$TRACE_ROOT/tracing_on" 0
  w "$TRACE_ROOT/events/enable" 0
  w "$TRACE_ROOT/kprobe_events" ""
  w "$TRACE_ROOT/uprobe_events" ""
  w "$TRACE_ROOT/trace" ""
  w "$TRACE_ROOT/buffer_size_kb" "$RESTORE_BUF_KB"
  printf -- '--- cleanup verification\n'
  printf 'tracing_on=%s\n' "$(cat "$TRACE_ROOT/tracing_on" 2>/dev/null)"
  printf 'buffer_size_kb=%s\n' "$(cat "$TRACE_ROOT/buffer_size_kb" 2>/dev/null | head -1)"
  printf 'kprobe_events_bytes=%s\n' "$(wc -c < "$TRACE_ROOT/kprobe_events" 2>/dev/null)"
  printf 'uprobe_events_bytes=%s\n' "$(wc -c < "$TRACE_ROOT/uprobe_events" 2>/dev/null)"
  printf 'trace_bytes=%s\n' "$(wc -c < "$TRACE_ROOT/trace" 2>/dev/null)"
  printf 'current_tracer=%s\n' "$(cat "$TRACE_ROOT/current_tracer" 2>/dev/null)"
  printf 'TRACE_CLEANED %s\n' "$(date '+%F %T %Z')"
  return 0
}

cmd_selftest() {
  st_pass=0; st_fail=0
  expect_ok() {
    desc=$1; shift
    out=$("$@" 2>&1); rc=$?
    if [ "$rc" -eq 0 ]; then
      st_pass=$((st_pass + 1)); printf 'PASS %s\n' "$desc"
    else
      st_fail=$((st_fail + 1)); printf 'FAIL %s rc=%s out=[%s]\n' "$desc" "$rc" "$out"
    fi
  }
  expect_red() {
    desc=$1; shift
    out=$("$@" 2>&1); rc=$?
    if [ "$rc" -ne 0 ]; then
      st_pass=$((st_pass + 1)); printf 'PASS %s (red as expected: %s)\n' "$desc" "$(printf '%s' "$out" | head -1)"
    else
      st_fail=$((st_fail + 1)); printf 'FAIL %s expected RED but rc=0 out=[%s]\n' "$desc" "$out"
    fi
  }

  td="${TMPDIR:-/tmp}/rcap-ftrace-selftest.$$"
  rm -rf "$td"; mkdir -p "$td"

  # --- 正例 ---
  expect_ok "buf 2048 within cap" buf_ok 2048
  expect_ok "buf 4096 at cap boundary" buf_ok 4096
  expect_ok "win 0.2..2.8 accepted" win_ok 0.2 2.8
  expect_ok "spec good fixture validated" spec_validate "$FIX/probes-good.spec"

  # --- 阴性对照：缓冲上限 / 坏值必红（PITFALLS #843）---
  expect_red "buf 8192 over cap must be RED" buf_ok 8192
  expect_red "buf 0 must be RED" buf_ok 0
  expect_red "buf non-numeric must be RED" buf_ok abc

  # --- 阴性对照：窗口边界/坏值必红 ---
  expect_red "win start 0.1 below 0.2 must be RED" win_ok 0.1 2.8
  expect_red "win end 3.5 above 2.8 must be RED" win_ok 0.2 3.5
  expect_red "win reversed must be RED" win_ok 2.0 1.0
  expect_red "win non-numeric must be RED" win_ok abc 2.8

  # --- 阴性对照：空/坏 spec 必红 ---
  : > "$td/spec-empty.spec"
  expect_red "empty spec must be RED" spec_validate "$td/spec-empty.spec"

  printf 'u:bad /apex/libc.so:0xZZZZ key=+0(%%x0):string\n' > "$td/spec-badoff.spec"
  expect_red "bad uprobe offset must be RED" spec_validate "$td/spec-badoff.spec"

  printf 'k:dup dup_sym a=+0($arg1):string\nk:dup dup_sym2 a=+0($arg1):string\n' > "$td/spec-dup.spec"
  expect_red "duplicate probe name must be RED" spec_validate "$td/spec-dup.spec"

  printf 'x:weird something\n' > "$td/spec-badprefix.spec"
  expect_red "unknown prefix must be RED" spec_validate "$td/spec-badprefix.spec"

  printf 'k:onlyname\n' > "$td/spec-short.spec"
  expect_red "missing symbol must be RED" spec_validate "$td/spec-short.spec"

  printf 'u:rel libc.so:0x9e230 key=+0(%%x0):string\n' > "$td/spec-relpath.spec"
  expect_red "relative uprobe lib path must be RED" spec_validate "$td/spec-relpath.spec"

  # --- plan 离线：不碰 TRACE_ROOT（指向不存在目录仍成功，且不创建文件）---
  TRACE_ROOT="$td/does-not-exist" /bin/sh "$0" --plan "$FIX/probes-good.spec" > "$td/plan.out" 2>&1
  rc=$?
  if [ "$rc" -eq 0 ] && grep -q 'buffer_size_kb' "$td/plan.out" && [ ! -e "$td/does-not-exist" ]; then
    st_pass=$((st_pass + 1)); printf 'PASS plan offline output + no device write\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL plan offline rc=%s exists=%s\n' "$rc" "$([ -e "$td/does-not-exist" ] && echo yes || echo no)"
  fi
  if grep -q "echo 1 > .*/events/kprobes/rcap_openat2/enable" "$td/plan.out" && \
     grep -q "echo 1 > .*/events/uprobes/rcap_pfind/enable" "$td/plan.out"; then
    st_pass=$((st_pass + 1)); printf 'PASS plan enables every created kprobe/uprobe event\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL plan missing per-probe enable lines\n'
  fi
  BUF_KB=8192 /bin/sh "$0" --plan "$FIX/probes-good.spec" > "$td/plan-bad.out" 2>&1
  if [ $? -ne 0 ]; then
    st_pass=$((st_pass + 1)); printf 'PASS plan with BUF_KB=8192 rejected (red)\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL plan with BUF_KB=8192 was accepted\n'
  fi

  rm -rf "$td"
  printf 'SELFTEST result=%s total=%s pass=%s fail=%s\n' \
    "$([ "$st_fail" -eq 0 ] && echo PASS || echo FAIL)" "$((st_pass + st_fail))" "$st_pass" "$st_fail"
  [ "$st_fail" -eq 0 ]
}

printf 'screen_teardown=N/A\nscreen_teardown_reason=Android a 槽 rootcap 探针（无 Linux 面板；不 launch app；宿主 limbus 夹具统一收尾）\n'
case "${1:-}" in
  --self-test|--selftest) cmd_selftest ;;
  --plan) shift; cmd_plan "${1:-}" ;;
  --place) shift; cmd_place "${1:-}" ;;
  --anchor) shift; cmd_anchor "${1:-}" ;;
  --cleanup) cmd_cleanup ;;
  *)
    printf 'usage: %s --self-test | --plan SPEC | --place SPEC | --anchor T0FILE | --cleanup\n' "$0" >&2
    exit 2
    ;;
esac
