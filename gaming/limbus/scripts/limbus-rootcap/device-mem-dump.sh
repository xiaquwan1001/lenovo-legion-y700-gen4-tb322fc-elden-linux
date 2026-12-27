#!/bin/sh
# device-mem-dump.sh — limbus-rootcap device-side non-ptrace memory dump + /proc snapshot + read-only report enumeration
#
# 设计约束（gaming/limbus/reports/limbus-rootcap-plan-20261215.md §2 M4/M7）：
#   - 内存读取只用 /proc/<pid>/mem（内核 ptrace_may_access 权限检查，不做 ptrace attach，
#     因此不改目标 /proc/<pid>/status 的 TracerPid；AppSealing Debugger Detection 查 TracerPid）。
#     不用 gcore/ptrace/Frida。
#   - 采样窗口 = launch 后 +0.2…+2.8 s（判定在 +47–132 ms 完成，进程约 +3.1–3.9 s 被 SIGALRM 杀）。
#   - .sealing_reports 只做**只读全枚举 + 拷出**：绝不写/删/动其中任何文件
#     （app 自己对该目录 inotify watch，见 r24；外证 Appsealing-Reversal E1）。
#   - 总 dump 体积上限默认 256 MiB（MAX_DUMP_BYTES）；选中区域按 page 对齐切块。
#
# 子命令：
#   --self-test
#   --window-check START END         校验窗口（0.2 <= START < END <= 2.8）
#   --status-check STATUS_FILE       检查 TracerPid == 0（非零 = RED）
#   --maps-plan MAPS_FILE            解析 maps，输出 SELECT 行 + 体积校验（不读内存）
#   --snapshot PID OUTDIR            只读拷贝 /proc/PID/{status,environ,maps,mounts,mountstats,cmdline}
#   --dump-mem PID OUTDIR            按 --maps-plan 选区从 /proc/PID/mem 只读拷出
#   --enumerate-sealing SRC_DIR OUTDIR  只读全枚举 + 拷出 .sealing_reports 目录
set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
FIX="$SELF_DIR/fixtures"

MAX_DUMP_BYTES=${MAX_DUMP_BYTES:-268435456}
# MAPS_PATTERN: optional directed-mode regex on the maps path (e.g. 'libcovault-appsec\.so|base\.apk').
# When set, only readable regions whose path matches the pattern are selected (no ^rw/[anon: blanket),
# so a huge Unity heap can't blow the 256 MiB cap (R4 12-25 defect #7).
MAPS_PATTERN=${MAPS_PATTERN:-}
die() { printf 'RED %s\n' "$*" >&2; exit 2; }

win_check() {
  s=$1; e=$2
  awk -v s="$s" -v e="$e" 'BEGIN{
    if (s !~ /^[0-9]+(\.[0-9]+)?$/ || e !~ /^[0-9]+(\.[0-9]+)?$/) { print "RED window not decimal: " s ".." e; exit 1 }
    if (s + 0 < 0.2) { print "RED window start below 0.2: " s; exit 1 }
    if (e + 0 > 2.8) { print "RED window end above 2.8: " e; exit 1 }
    if (s + 0 >= e + 0) { print "RED window start >= end: " s ".." e; exit 1 }
    printf "OK window=%s..%s\n", s, e
  }'
}

status_check() {
  f=$1
  [ -r "$f" ] || { printf 'RED status unreadable: %s\n' "$f"; return 2; }
  tp=$(awk -F: '/^TracerPid:/{gsub(/[ \t\r]/,"",$2); print $2; exit}' "$f")
  case "$tp" in
    ''|*[!0-9]*) printf 'RED TracerPid missing/non-int: [%s]\n' "$tp"; return 2;;
  esac
  if [ "$tp" -ne 0 ]; then
    printf 'RED TracerPid=%s nonzero (ptrace/tracer contamination; sample invalid)\n' "$tp"; return 2
  fi
  printf 'OK TracerPid=0\n'
  return 0
}

# maps_plan <maps> : stdout = SELECT 行 + MAPS_SUMMARY；坏行/空/零选区/超上限 => stderr RED + 非零
maps_plan() {
  f=$1
  [ -r "$f" ] || { printf 'RED maps unreadable: %s\n' "$f" >&2; return 2; }
  awk -v maxb="$MAX_DUMP_BYTES" -v pat="$MAPS_PATTERN" '
    function hex2dec(h,   i,c,d,v,n) {
      h = tolower(h); n = length(h); v = 0
      for (i = 1; i <= n; i++) {
        c = substr(h, i, 1)
        if (c >= "0" && c <= "9") d = index("0123456789", c) - 1
        else if (c >= "a" && c <= "f") d = 10 + index("abcdef", c) - 1
        else return -1
        v = v * 16 + d
      }
      return v
    }
    BEGIN { selected = 0; malformed = 0; total = 0 }
    /^[ \t]*$/ { next }
    {
      line = $0
      sub(/^[ \t]+/, "", line)
      if (line !~ /^[0-9a-fA-F]+-[0-9a-fA-F]+[ \t]+[r-][w-][x-][ps-][ \t]+[0-9a-fA-F]+[ \t]+[0-9a-fA-F]+:[0-9a-fA-F]+[ \t]+[0-9]+([ \t]|$)/) {
        malformed++; printf "RED malformed maps line: %s\n", line > "/dev/stderr"; next
      }
      split(line, a, /[ \t]+/)
      addr = a[1]; perms = a[2]
      path = line
      sub(/^[^ \t]+[ \t]+[^ \t]+[ \t]+[^ \t]+[ \t]+[^ \t]+[ \t]+[^ \t]+[ \t]*/, "", path)
      if (path == line) path = ""
      split(addr, r, "-")
      s = hex2dec(r[1]); e = hex2dec(r[2])
      if (s < 0 || e < 0 || e <= s) { malformed++; printf "RED bad maps range: %s\n", addr > "/dev/stderr"; next }
      if (s % 4096 != 0 || (e - s) % 4096 != 0) { malformed++; printf "RED unaligned maps range: %s\n", addr > "/dev/stderr"; next }
      if (pat != "")
        sel = (substr(perms, 1, 1) == "r") && (path ~ pat)
      else
        sel = (substr(perms, 1, 1) == "r") && (path ~ /libcovault-appsec\.so|base\.apk|\[anon:|\[heap|memfd|dalvik/ || perms ~ /^rw/)
      if (sel) {
        selected++; size = e - s; total += size
        printf "SELECT %.0f %.0f %.0f %.0f %.0f %s\n", s, e, s / 4096, size / 4096, size, path
      }
    }
    END {
      printf "MAPS_SUMMARY selected=%d malformed=%d total_bytes=%.0f cap_bytes=%.0f\n", selected, malformed, total, maxb
      if (malformed > 0) exit 3
      if (selected == 0) { print "RED maps: zero selected regions (empty or unmatched)" > "/dev/stderr"; exit 2 }
      if (total > maxb) { printf "RED maps: total_bytes=%.0f exceeds cap %.0f\n", total, maxb > "/dev/stderr"; exit 4 }
      exit 0
    }
  ' "$f"
}

cmd_snapshot() {
  pid=${1:-}; outdir=${2:-}
  [ -n "$pid" ] && [ -n "$outdir" ] || die "snapshot needs PID OUTDIR"
  [ -d "/proc/$pid" ] || die "no such pid: $pid"
  mkdir -p "$outdir/snapshot"
  rc=0
  for f in status environ maps mounts mountstats cmdline; do
    if [ -r "/proc/$pid/$f" ]; then
      cat "/proc/$pid/$f" > "$outdir/snapshot/$f" 2>/dev/null || printf 'WARN copy failed: %s\n' "$f"
    else
      printf 'WARN unreadable: /proc/%s/%s\n' "$pid" "$f"
    fi
  done
  if status_check "$outdir/snapshot/status"; then rc=0; else rc=2; fi
  printf 'SNAPSHOT pid=%s outdir=%s ts=%s\n' "$pid" "$outdir" "$(date -u '+%s.%N')"
  return "$rc"
}

cmd_dump_mem() {
  pid=${1:-}; outdir=${2:-}
  [ -n "$pid" ] && [ -n "$outdir" ] || die "dump-mem needs PID OUTDIR"
  [ -r "/proc/$pid/maps" ] || die "maps unreadable for pid $pid"
  mkdir -p "$outdir/regions"
  planf="$outdir/dump-plan.txt"
  maps_plan "/proc/$pid/maps" > "$planf" || { rc=$?; cat "$planf"; return "$rc"; }
  n=0
  while IFS= read -r ln; do
    case "$ln" in
      SELECT\ *)
        set -- $ln
        # SELECT start end skip count size path...
        n=$((n + 1))
        start=$2; skip=$4; count=$5; path=${7:-}
        out="$outdir/regions/region_${n}_${start}.bin"
        dd if="/proc/$pid/mem" of="$out" bs=4096 skip="$skip" count="$count" \
          >/dev/null 2>>"$outdir/dd.stderr"
        drc=$?
        printf 'REGION n=%s start=%s skip=%s count=%s dd_rc=%s bytes=%s path=%s\n' \
          "$n" "$start" "$skip" "$count" "$drc" "$(wc -c < "$out" 2>/dev/null || echo 0)" "$path"
        ;;
    esac
  done < "$planf"
  printf 'DUMP_MEM_DONE pid=%s regions=%s outdir=%s ts=%s\n' "$pid" "$n" "$outdir" "$(date -u '+%s.%N')"
  return 0
}

cmd_enumerate_sealing() {
  src=${1:-}; outdir=${2:-}
  [ -n "$src" ] && [ -n "$outdir" ] || die "enumerate-sealing needs SRC_DIR OUTDIR"
  [ -d "$src" ] || die "sealing reports dir missing: $src"
  mkdir -p "$outdir/sealing_reports"
  # 只读：只 ls/find/sha256sum/cp -p 读出；不在此目录下创建/修改/删除任何东西。
  {
    printf 'SRC=%s\n' "$src"
    printf -- '--- ls -laR\n'
    ls -laR "$src"
    printf -- '--- sha256sum\n'
    find "$src" -type f -exec sha256sum {} \;
    printf -- '--- count\n'
    printf 'files=%s\n' "$(find "$src" -type f | wc -l)"
  } > "$outdir/sealing-enumeration.txt" 2>&1
  cp -Rp "$src/." "$outdir/sealing_reports/" 2>>"$outdir/sealing-enumeration.txt"
  printf 'ENUMERATED src=%s files=%s outdir=%s ts=%s\n' "$src" \
    "$(find "$src" -type f | wc -l)" "$outdir/sealing_reports" "$(date -u '+%s.%N')"
  return 0
}

cmd_selftest() {
  st_pass=0; st_fail=0
  expect_ok() {
    desc=$1; shift
    out=$("$@" 2>&1); rc=$?
    if [ "$rc" -eq 0 ]; then st_pass=$((st_pass + 1)); printf 'PASS %s\n' "$desc"
    else st_fail=$((st_fail + 1)); printf 'FAIL %s rc=%s out=[%s]\n' "$desc" "$rc" "$out"; fi
  }
  expect_red() {
    desc=$1; shift
    out=$("$@" 2>&1); rc=$?
    if [ "$rc" -ne 0 ]; then st_pass=$((st_pass + 1)); printf 'PASS %s (red as expected: %s)\n' "$desc" "$(printf '%s' "$out" | head -1)"
    else st_fail=$((st_fail + 1)); printf 'FAIL %s expected RED but rc=0 out=[%s]\n' "$desc" "$out"; fi
  }
  expect_grep() {
    desc=$1; pat=$2; file=$3
    if grep -q -- "$pat" "$file"; then st_pass=$((st_pass + 1)); printf 'PASS %s\n' "$desc"
    else st_fail=$((st_fail + 1)); printf 'FAIL %s missing [%s] in %s\n' "$desc" "$pat" "$file"; fi
  }

  td="${TMPDIR:-/tmp}/rcap-mem-selftest.$$"
  rm -rf "$td"; mkdir -p "$td"

  # --- 窗口校验 ---
  expect_ok "window 0.2..2.8 accepted" win_check 0.2 2.8
  expect_red "window 0.1..2.8 must be RED" win_check 0.1 2.8
  expect_red "window 0.2..3.5 must be RED" win_check 0.2 3.5
  expect_red "window reversed must be RED" win_check 2.5 1.0

  # --- TracerPid 阴性/阳性对照 ---
  expect_ok "status TracerPid=0 accepted" status_check "$FIX/status-tracer0.txt"
  expect_red "status TracerPid=1 must be RED" status_check "$FIX/status-tracer1.txt"
  : > "$td/status-empty.txt"
  expect_red "empty status file must be RED" status_check "$td/status-empty.txt"
  printf 'Name:\tLimbusCompany\n' > "$td/status-notracer.txt"
  expect_red "status without TracerPid must be RED" status_check "$td/status-notracer.txt"

  # --- maps 选区 ---
  maps_plan "$FIX/maps-good.txt" > "$td/plan-good.txt" 2> "$td/plan-good.err"
  rc=$?
  if [ "$rc" -eq 0 ] && grep -q 'MAPS_SUMMARY selected=4 malformed=0 total_bytes=23068672' "$td/plan-good.txt"; then
    st_pass=$((st_pass + 1)); printf 'PASS maps-good selects 4 regions / 22 MiB exactly\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL maps-good rc=%s out=[%s] err=[%s]\n' "$rc" "$(cat "$td/plan-good.txt")" "$(cat "$td/plan-good.err")"
  fi
  expect_grep "maps-good includes libcovault region (0x7100000000=485331304448)" "SELECT 485331304448" "$td/plan-good.txt"
  : > "$td/maps-empty.txt"
  expect_red "empty maps must be RED" maps_plan "$td/maps-empty.txt"
  expect_red "malformed maps must be RED" maps_plan "$FIX/maps-bad-malformed.txt"
  expect_red "oversized maps (over 256 MiB cap) must be RED" maps_plan "$FIX/maps-bad-oversize.txt"
  expect_red "maps over tightened cap must be RED" env MAX_DUMP_BYTES=1024 /bin/sh "$0" --maps-plan "$FIX/maps-good.txt"
  # directed pattern mode: oversized anon region is skipped when MAPS_PATTERN is set
  printf '7000000000-9000100000 rw-p 00000000 00:00 0 [anon:too-big]\n7100000000-7101000000 r-xp 00000000 fd:02 42 /data/app/x/libcovault-appsec.so\n' > "$td/maps-big-plus-so.txt"
  expect_red "big+so maps without MAPS_PATTERN still over cap -> RED" maps_plan "$td/maps-big-plus-so.txt"
  MAPS_PATTERN='libcovault-appsec\.so|base\.apk' maps_plan "$td/maps-big-plus-so.txt" > "$td/plan-directed.txt" 2>/dev/null
  rc=$?
  if [ "$rc" -eq 0 ] && grep -q 'MAPS_SUMMARY selected=1 malformed=0 total_bytes=16777216' "$td/plan-directed.txt"; then
    st_pass=$((st_pass + 1)); printf 'PASS directed MAPS_PATTERN selects only matching region (1 / 16 MiB)\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL directed MAPS_PATTERN rc=%s out=[%s]\n' "$rc" "$(cat "$td/plan-directed.txt")"
  fi
  MAPS_PATTERN='nomatch-xyz' maps_plan "$td/maps-big-plus-so.txt" >/dev/null 2>&1
  if [ $? -ne 0 ]; then
    st_pass=$((st_pass + 1)); printf 'PASS directed MAPS_PATTERN with no match is RED (zero selected)\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL directed MAPS_PATTERN no-match accepted\n'
  fi

  # --- .sealing_reports 只读枚举 ---
  cp -R "$FIX/sealing-reports-fixture" "$td/sealing-src"
  before=$(find "$td/sealing-src" -type f -exec sha256sum {} \; | sort)
  /bin/sh "$0" --enumerate-sealing "$td/sealing-src" "$td/out" > "$td/enum.out" 2>&1
  rc=$?
  after=$(find "$td/sealing-src" -type f -exec sha256sum {} \; | sort)
  ncopy=$(find "$td/out/sealing_reports" -type f 2>/dev/null | wc -l | tr -d ' ')
  if [ "$rc" -eq 0 ] && [ "$ncopy" = "2" ] && [ "$before" = "$after" ]; then
    st_pass=$((st_pass + 1)); printf 'PASS sealing enumeration copies 2 files and leaves source unchanged (read-only)\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL sealing enumeration rc=%s ncopy=%s unchanged=%s\n' "$rc" "$ncopy" "$([ "$before" = "$after" ] && echo yes || echo no)"
  fi
  expect_red "sealing enumeration missing dir must be RED" /bin/sh "$0" --enumerate-sealing "$td/no-such-dir" "$td/out2"

  # --- 负对照：sealing 枚举函数体内不得出现删除/向源目录写入动作 ---
  enum_body=$(awk '/^cmd_enumerate_sealing\(\)/{f=1} f{print} f&&/^}/{exit}' "$0")
  if printf '%s\n' "$enum_body" | grep -Eq '(^|[^a-z])rm[[:space:]]|>[>]?[[:space:]]*"\$src'; then
    st_fail=$((st_fail + 1)); printf 'FAIL enumerate_sealing body contains delete/write-to-src action\n'
  else
    st_pass=$((st_pass + 1)); printf 'PASS enumerate_sealing body is read-only (no rm / no write to src)\n'
  fi

  rm -rf "$td"
  printf 'SELFTEST result=%s total=%s pass=%s fail=%s\n' \
    "$([ "$st_fail" -eq 0 ] && echo PASS || echo FAIL)" "$((st_pass + st_fail))" "$st_pass" "$st_fail"
  [ "$st_fail" -eq 0 ]
}

printf 'screen_teardown=N/A\nscreen_teardown_reason=Android a 槽 rootcap 内存探针（无 Linux 面板；不 launch app；宿主 limbus 夹具统一收尾）\n'
case "${1:-}" in
  --self-test|--selftest) cmd_selftest ;;
  --window-check) shift; win_check "${1:-}" "${2:-}" ;;
  --status-check) shift; status_check "${1:-}" ;;
  --maps-plan) shift; maps_plan "${1:-}" ;;
  --snapshot) shift; cmd_snapshot "${1:-}" "${2:-}" ;;
  --dump-mem) shift; cmd_dump_mem "${1:-}" "${2:-}" ;;
  --enumerate-sealing) shift; cmd_enumerate_sealing "${1:-}" "${2:-}" ;;
  *)
    printf 'usage: %s --self-test | --window-check S E | --status-check FILE | --maps-plan FILE | --snapshot PID OUTDIR | --dump-mem PID OUTDIR | --enumerate-sealing SRC OUTDIR\n' "$0" >&2
    exit 2
    ;;
esac
