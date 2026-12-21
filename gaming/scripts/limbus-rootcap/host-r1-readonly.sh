#!/bin/sh
# host-r1-readonly.sh — R1 read-only baseline for the rooted Android target (device-equivalent; no per-unit SN whitelist).
#
# 硬闸：
#   - **不按物理机/SN 区分**（设备等价原则：同型号单元物理等价，任务按单元当前状态分派）：
#     目标 serial 来自显式 `--serial SERIAL`，或从 `adb devices -l` 自动认领唯一一台
#     非禁用、型号 TB322FC 的本机单元；无本机在线 => 打印 BLOCKED，退出 3（不叫 H56，无 USB 接线人项）。
#   - 禁用 serial：10AF5J0FHQ0039G（vivo V2454A）、MDX5T20730009849（P40 Pro 他人机）——
#     本脚本从不把这两个 serial 传给 adb（安全线）。
#   - 只读命令：getprop / uname / su -c id / 只读 ls+cat / pm list / pm path / getenforce。
#     不 install、不 launch、不清数据、不写设备、不重启、不 fastboot、不 qdl。
#   - 本机不在 adb 列表 => BLOCKED 退出 3；在列表但未授权/离线 => 退出 4；均不执行任何设备命令。
#   - 运行前如需上机，按项目规则先 `device/scripts/device-lock.sh -w 600`；
#     `device/scripts/device-ctl who` 是「设备在 Linux 还是 Android」的现态口径，可先看它。
#
# 用法：
#   host-r1-readonly.sh --self-test
#   host-r1-readonly.sh [--serial SERIAL] [--log FILE] [--dry-run]
set -u

FORBIDDEN_1=10AF5J0FHQ0039G
FORBIDDEN_2=MDX5T20730009849
PROJECT_MODEL=TB322FC
SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
FIX="$SELF_DIR/fixtures"

serial_guard() {
  s=${1:-}
  case "$s" in
    "$FORBIDDEN_1") printf 'RED serial %s is FORBIDDEN (vivo V2454A; never touch)\n' "$s"; return 2;;
    "$FORBIDDEN_2") printf 'RED serial %s is FORBIDDEN (P40 Pro other owner; never touch)\n' "$s"; return 2;;
    '') printf 'RED serial empty\n'; return 2;;
    *) return 0;;
  esac
}

# discover_serial <adb devices -l output file> <serial-out-file>
#   0 = exactly one non-forbidden project unit (TB322FC) is online (serial written to out file)
#   3 = no project unit online (BLOCKED)  4 = present but not ready  2 = ambiguous/unreadable
discover_serial() {
  f=$1; outf=$2
  [ -r "$f" ] || { printf 'RED adb devices output unreadable: %s\n' "$f"; return 2; }
  cand=$(awk -v f1="$FORBIDDEN_1" -v f2="$FORBIDDEN_2" -v model="$PROJECT_MODEL" '
    $1=="List" || $1=="*" || NF<2 { next }
    $1==f1 || $1==f2 { next }
    index($0, "product:" model) || index($0, "model:" model) || index($0, "device:" model) {
      printf "%s\t%s\n", $1, $2
    }' "$f")
  if [ -z "$cand" ]; then
    printf 'BLOCKED: no project device (%s) online in adb list (device equivalence; not a per-unit USB item)\n' "$PROJECT_MODEL"
    return 3
  fi
  n=$(printf '%s\n' "$cand" | wc -l | tr -d ' ')
  if [ "$n" -ne 1 ]; then
    printf 'RED ambiguous: %s project devices (%s) online\n' "$n" "$PROJECT_MODEL"
    return 2
  fi
  s=$(printf '%s\n' "$cand" | awk -F '\t' '{print $1}')
  st=$(printf '%s\n' "$cand" | awk -F '\t' '{print $2}')
  printf '%s\n' "$s" > "$outf"
  if [ "$st" = device ]; then
    return 0
  fi
  printf 'PRESENT_NOT_READY serial=%s state=%s\n' "$s" "$st"
  return 4
}

# device_state <adb devices -l output file> [explicit serial] : 0 online, 3 BLOCKED, 4 not ready, 2 RED
device_state() {
  f=$1; want=${2:-}
  [ -r "$f" ] || { printf 'RED adb devices output unreadable: %s\n' "$f"; return 2; }
  if [ -n "$want" ]; then
    serial_guard "$want" >/dev/null 2>&1 || { printf 'RED serial %s not allowed (FORBIDDEN/invalid)\n' "$want"; return 2; }
    if grep -Eq "^${want}[[:space:]]+device([[:space:]]|$)" "$f"; then
      printf 'ONLINE serial=%s\n' "$want"
      return 0
    fi
    if grep -Eq "^${want}[[:space:]]" "$f"; then
      printf 'PRESENT_NOT_READY serial=%s state=%s\n' "$want" "$(grep -E "^${want}[[:space:]]" "$f" | awk '{print $2}')"
      return 4
    fi
    printf 'BLOCKED: serial %s absent from adb list (no project device online)\n' "$want"
    return 3
  fi
  sf="${TMPDIR:-/tmp}/rcap-r1-disc.$$"
  out=$(discover_serial "$f" "$sf"); rc=$?
  s=$(cat "$sf" 2>/dev/null); rm -f "$sf"
  [ -n "$out" ] && printf '%s\n' "$out"
  if [ "$rc" -eq 0 ]; then
    printf 'ONLINE serial=%s\n' "$s"
  fi
  return "$rc"
}

# read-only command list; echoes one command per line (no shell metacharacters that write)
readonly_cmds() {
  cat <<'EOF'
getprop ro.product.model
getprop ro.product.device
getprop ro.build.display.id
getprop ro.build.fingerprint
getprop ro.build.version.incremental
getprop ro.boot.verifiedbootstate
getprop ro.boot.veritymode
uname -a
getenforce
id
su -c id
su -c cat /proc/version
su -c ls -1 /data/adb/modules
su -c cat /data/adb/modules/module.prop
su -c ls /sys/kernel/susfs
su -c cat /sys/kernel/susfs/version
su -c cat /sys/kernel/susfs/status
pm list packages
pm list packages com.ProjectMoon.LimbusCompany
pm path com.ProjectMoon.LimbusCompany
EOF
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
  expect_rc() {
    desc=$1; want=$2; shift 2
    out=$("$@" 2>&1); rc=$?
    if [ "$rc" -eq "$want" ]; then st_pass=$((st_pass + 1)); printf 'PASS %s (rc=%s)\n' "$desc" "$rc"
    else st_fail=$((st_fail + 1)); printf 'FAIL %s want rc=%s got rc=%s out=[%s]\n' "$desc" "$want" "$rc" "$out"; fi
  }

  td="${TMPDIR:-/tmp}/rcap-r1-selftest.$$"
  rm -rf "$td"; mkdir -p "$td"

  # --- serial 闸：设备等价（不按物理机区分）+ 禁用 serial 必红 ---
  expect_ok "serial HA2EXB0E (current unit) allowed" serial_guard "HA2EXB0E"
  expect_ok "serial SN-SYNTHETIC-01 allowed (no per-unit whitelist)" serial_guard "SN-SYNTHETIC-01"
  expect_red "serial 10AF5J0FHQ0039G (vivo) must be RED" serial_guard "$FORBIDDEN_1"
  expect_red "serial MDX5T20730009849 (P40) must be RED" serial_guard "$FORBIDDEN_2"
  expect_red "serial empty must be RED" serial_guard ""

  # --- adb devices 合成夹具 ---
  cat > "$td/devices-local.txt" <<'EOF'
List of devices attached
HA2EXB0E               device usb:1-2 product:TB322FC model:TB322FC device:TB322FC transport_id:9
EOF
  expect_ok "local project device online fixture accepted" device_state "$td/devices-local.txt"
  expect_ok "explicit --serial on online local fixture accepted" device_state "$td/devices-local.txt" "HA2EXB0E"

  cat > "$td/devices-other-model.txt" <<'EOF'
List of devices attached
ABCD1234               device usb:1-3 product:OTHER model:OTHER device:OTHER transport_id:5
EOF
  expect_rc "non-project model device is not auto-claimed -> BLOCKED rc=3" 3 device_state "$td/devices-other-model.txt"

  cat > "$td/devices-only-forbidden.txt" <<'EOF'
List of devices attached
MDX5T20730009849       device usb:1-8 product:ELS-AN00 model:ELS-AN00 device:HWELS transport_id:4
EOF
  expect_rc "only P40 present -> BLOCKED rc=3" 3 device_state "$td/devices-only-forbidden.txt"

  cat > "$td/devices-unauth.txt" <<'EOF'
List of devices attached
HA2EXB0E               unauthorized usb:1-2 product:TB322FC model:TB322FC device:TB322FC transport_id:9
EOF
  expect_rc "local project device unauthorized -> rc=4 (needs human adb auth)" 4 device_state "$td/devices-unauth.txt"

  : > "$td/devices-empty.txt"
  expect_rc "empty adb list -> BLOCKED rc=3" 3 device_state "$td/devices-empty.txt"

  expect_rc "explicit absent serial -> BLOCKED rc=3" 3 device_state "$td/devices-local.txt" "SN-NOT-PRESENT"
  expect_rc "explicit forbidden serial -> RED rc=2" 2 device_state "$td/devices-local.txt" "$FORBIDDEN_2"

  cat > "$td/devices-two-project.txt" <<'EOF'
List of devices attached
HA2EXB0E               device usb:1-2 product:TB322FC model:TB322FC device:TB322FC transport_id:9
SN-SYNTHETIC-01        device usb:1-3 product:TB322FC model:TB322FC device:TB322FC transport_id:10
EOF
  expect_rc "two project units online -> RED ambiguous rc=2 (require --serial)" 2 device_state "$td/devices-two-project.txt"

  # --- 只读命令清单：不得含写/刷/launch 动作，不得含禁用 serial ---
  cmdlist=$(readonly_cmds)
  if printf '%s\n' "$cmdlist" | grep -Eq 'install|launch|am start|monkey|reboot|fastboot|qdl|rm |wipe|rmi|push|pull|shell rm|pm clear'; then
    st_fail=$((st_fail + 1)); printf 'FAIL readonly cmd list contains write/launch verb\n'
  else
    st_pass=$((st_pass + 1)); printf 'PASS readonly cmd list has no write/launch/flash verb\n'
  fi
  if printf '%s\n' "$cmdlist" | grep -Eq "$FORBIDDEN_1|$FORBIDDEN_2"; then
    st_fail=$((st_fail + 1)); printf 'FAIL readonly cmd list mentions forbidden serial\n'
  else
    st_pass=$((st_pass + 1)); printf 'PASS readonly cmd list never mentions forbidden serials\n'
  fi

  # --- live 主循环必须只用 $SERIAL ---
  body=$(awk '/^cmd_live\(\)/{f=1} f{print} f&&/^}/{exit}' "$0")
  if [ -n "$body" ] && printf '%s\n' "$body" | grep -q 'adb -s "\$SERIAL"' && ! printf '%s\n' "$body" | grep -Eq "$FORBIDDEN_1|$FORBIDDEN_2"; then
    st_pass=$((st_pass + 1)); printf 'PASS cmd_live body only uses $SERIAL and no forbidden serial\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL cmd_live body serial guard check failed\n'
  fi

  # --- 反回归：不得再出现按物理机 SN 的白名单或 H56 阻塞钩子 ---
  if grep -Eq "ALLOWED_""SERIAL|BLOCKED_""H56|HA2ABH""62" "$0"; then
    st_fail=$((st_fail + 1)); printf 'FAIL script contains per-unit whitelist / H56 hook\n'
  else
    st_pass=$((st_pass + 1)); printf 'PASS script has no per-unit whitelist / H56 hook\n'
  fi

  rm -rf "$td"
  printf 'SELFTEST result=%s total=%s pass=%s fail=%s\n' \
    "$([ "$st_fail" -eq 0 ] && echo PASS || echo FAIL)" "$((st_pass + st_fail))" "$st_pass" "$st_fail"
  [ "$st_fail" -eq 0 ]
}

cmd_live() {
  log=$1; dry=${2:-0}; want=${3:-}
  mkdir -p "$(dirname -- "$log")"
  {
    printf '=== host-r1-readonly %s ===\n' "$(date -u '+%F %T UTC')"
    printf '$ timeout -k 10 30 adb devices -l\n'
    timeout -k 10 30 adb devices -l 2>&1
    printf 'adb_devices_rc=%s\n' "$?"
  } > "$log" 2>&1
  cat "$log"
  SERIAL=""
  if [ -n "$want" ]; then
    if ! serial_guard "$want" >/dev/null 2>&1; then
      printf 'RED serial %s not allowed (FORBIDDEN/invalid)\n' "$want" | tee -a "$log"
      printf 'R1_RESULT=RED rc=2 (no device command executed)\n' >> "$log"
      return 2
    fi
    SERIAL=$want
    if ! grep -Eq "^${SERIAL}[[:space:]]+device([[:space:]]|$)" "$log"; then
      if grep -Eq "^${SERIAL}[[:space:]]" "$log"; then
        st=$(grep -E "^${SERIAL}[[:space:]]" "$log" | awk '{print $2}')
        printf 'PRESENT_NOT_READY serial=%s state=%s\n' "$SERIAL" "$st" | tee -a "$log"
        printf 'R1_RESULT=NOT_READY rc=4 (no device command executed)\n' >> "$log"
        return 4
      fi
      printf 'BLOCKED: serial %s absent from adb list (no project device online)\n' "$SERIAL" | tee -a "$log"
      printf 'R1_RESULT=BLOCKED rc=3 (no device command executed)\n' >> "$log"
      return 3
    fi
  else
    sf="$(dirname -- "$log")/.rcap-r1-serial.$$"
    out=$(discover_serial "$log" "$sf"); rc=$?
    SERIAL=$(cat "$sf" 2>/dev/null); rm -f "$sf"
    [ -n "$out" ] && printf '%s\n' "$out" | tee -a "$log"
    if [ "$rc" -ne 0 ]; then
      printf 'R1_RESULT=BLOCKED rc=%s (no device command executed)\n' "$rc" >> "$log"
      return "$rc"
    fi
    printf 'ONLINE serial=%s\n' "$SERIAL" | tee -a "$log"
  fi
  printf '=== read-only baseline cmds (serial=%s) ===\n' "$SERIAL" >> "$log"
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    printf '$ adb -s %s shell %s\n' "$SERIAL" "$c" >> "$log"
    if [ "$dry" = "1" ]; then
      printf '  (dry-run: not executed)\n' >> "$log"
    else
      timeout -k 5 60 adb -s "$SERIAL" shell "$c" 2>&1 | tr -d '\r' >> "$log"
      printf 'cmd_rc=%s\n' "$?" >> "$log"
    fi
  done <<EOF
$(readonly_cmds)
EOF
  printf 'R1_RESULT=DONE %s\n' "$(date -u '+%F %T UTC')" >> "$log"
  return 0
}

usage() {
  printf 'usage: %s --self-test | [--serial SERIAL] --dry-run [LOG] | [--serial SERIAL] --log LOG\n' "$0"
}

MODE=live
DRY=0
LOG="device/out/limbus-rootcap-r109-20261215/logs/r1-readonly.log"
SERIAL_OPT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --self-test|--selftest) MODE=self ;;
    --dry-run) DRY=1 ;;
    --log)
      if [ $# -lt 2 ]; then usage >&2; exit 2; fi
      shift; LOG=${1:-}
      ;;
    --serial)
      if [ $# -lt 2 ]; then usage >&2; exit 2; fi
      shift; SERIAL_OPT=${1:-}
      ;;
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; exit 2 ;;
    *) LOG=$1 ;;
  esac
  shift
done

if [ "$MODE" = self ]; then
  cmd_selftest
  exit $?
fi
cmd_live "$LOG" "$DRY" "$SERIAL_OPT"
