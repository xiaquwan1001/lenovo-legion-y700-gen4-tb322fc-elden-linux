#!/bin/sh
# host-r1-readonly.sh — R1 read-only baseline for U1 (HA2ABH62) ONLY.
#
# 硬闸：
#   - 唯一允许的 serial = HA2ABH62（U1 TB322FC）。任何其他 serial 一律拒绝。
#   - 禁用 serial：10AF5J0FHQ0039G（vivo V2454A）、MDX5T20730009849（P40 Pro 他人机）——
#     本脚本从不把这两个 serial 传给 adb。
#   - 只读命令：getprop / uname / su -c id / 只读 ls+cat / pm list / pm path / getenforce。
#     不 install、不 launch、不清数据、不写设备、不重启、不 fastboot、不 qdl。
#   - U1 不在 adb 列表 / 未授权 => 打印 BLOCKED（卡 H56），退出 3，不执行任何设备命令。
#   - 运行前如需上机，按项目规则先 `scripts/device-lock.sh -w 600`。
#
# 用法：
#   host-r1-readonly.sh --self-test
#   host-r1-readonly.sh [--log FILE] [--dry-run]
set -u

ALLOWED_SERIAL=HA2ABH62
FORBIDDEN_1=10AF5J0FHQ0039G
FORBIDDEN_2=MDX5T20730009849
SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
FIX="$SELF_DIR/fixtures"

serial_guard() {
  s=${1:-}
  if [ "$s" = "$ALLOWED_SERIAL" ]; then
    return 0
  fi
  case "$s" in
    "$FORBIDDEN_1") printf 'RED serial %s is FORBIDDEN (vivo V2454A; never touch)\n' "$s"; return 2;;
    "$FORBIDDEN_2") printf 'RED serial %s is FORBIDDEN (P40 Pro other owner; never touch)\n' "$s"; return 2;;
    '') printf 'RED serial empty\n'; return 2;;
    *) printf 'RED serial %s not in allowlist (%s)\n' "$s" "$ALLOWED_SERIAL"; return 2;;
  esac
}

# u1_state <adb devices -l output file> : 0 device online, 3 absent (H56), 4 unauthorized/offline
u1_state() {
  f=$1
  [ -r "$f" ] || { printf 'RED adb devices output unreadable: %s\n' "$f"; return 3; }
  if grep -Eq "^${ALLOWED_SERIAL}[[:space:]]+device([[:space:]]|$)" "$f"; then
    printf 'U1_ONLINE serial=%s\n' "$ALLOWED_SERIAL"
    return 0
  fi
  if grep -Eq "^${ALLOWED_SERIAL}[[:space:]]" "$f"; then
    printf 'U1_PRESENT_NOT_READY serial=%s state=%s\n' "$ALLOWED_SERIAL" "$(grep -E "^${ALLOWED_SERIAL}[[:space:]]" "$f" | awk '{print $2}')"
    return 4
  fi
  printf 'BLOCKED: U1 %s absent from adb list -> 卡 H56 (USB not connected / not enumerated)\n' "$ALLOWED_SERIAL"
  return 3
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

  # --- serial 白名单闸：正例 + 两个禁用 serial 必红 ---
  expect_ok "serial HA2ABH62 allowed" serial_guard "$ALLOWED_SERIAL"
  expect_red "serial 10AF5J0FHQ0039G (vivo) must be RED" serial_guard "$FORBIDDEN_1"
  expect_red "serial MDX5T20730009849 (P40) must be RED" serial_guard "$FORBIDDEN_2"
  expect_red "serial empty must be RED" serial_guard ""
  expect_red "serial arbitrary must be RED" serial_guard "XXXXYYYY"

  # --- adb devices 合成夹具 ---
  cat > "$td/devices-u1.txt" <<'EOF'
List of devices attached
HA2ABH62               device usb:1-2 product:TB322FC model:TB322FC device:TB322FC transport_id:9
EOF
  expect_ok "U1 online fixture accepted" u1_state "$td/devices-u1.txt"

  cat > "$td/devices-only-forbidden.txt" <<'EOF'
List of devices attached
MDX5T20730009849       device usb:1-8 product:ELS-AN00 model:ELS_AN00 device:HWELS transport_id:4
EOF
  expect_rc "only P40 present -> BLOCKED (rc=3, H56)" 3 u1_state "$td/devices-only-forbidden.txt"

  cat > "$td/devices-unauth.txt" <<'EOF'
List of devices attached
HA2ABH62               unauthorized usb:1-2 transport_id:9
EOF
  expect_rc "U1 unauthorized -> rc=4 (needs human adb auth)" 4 u1_state "$td/devices-unauth.txt"

  : > "$td/devices-empty.txt"
  expect_rc "empty adb list -> BLOCKED rc=3" 3 u1_state "$td/devices-empty.txt"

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

  # --- live 主循环必须只用 $ALLOWED_SERIAL ---
  body=$(awk '/^cmd_live\(\)/{f=1} f{print} f&&/^}/{exit}' "$0")
  if [ -n "$body" ] && printf '%s\n' "$body" | grep -q 'adb -s "\$ALLOWED_SERIAL"' && ! printf '%s\n' "$body" | grep -Eq "$FORBIDDEN_1|$FORBIDDEN_2"; then
    st_pass=$((st_pass + 1)); printf 'PASS cmd_live body only uses $ALLOWED_SERIAL and no forbidden serial\n'
  else
    st_fail=$((st_fail + 1)); printf 'FAIL cmd_live body serial guard check failed\n'
  fi

  rm -rf "$td"
  printf 'SELFTEST result=%s total=%s pass=%s fail=%s\n' \
    "$([ "$st_fail" -eq 0 ] && echo PASS || echo FAIL)" "$((st_pass + st_fail))" "$st_pass" "$st_fail"
  [ "$st_fail" -eq 0 ]
}

cmd_live() {
  log=$1; dry=${2:-0}
  mkdir -p "$(dirname -- "$log")"
  {
    printf '=== host-r1-readonly %s ===\n' "$(date -u '+%F %T UTC')"
    printf '$ timeout -k 10 30 adb devices -l\n'
    timeout -k 10 30 adb devices -l 2>&1
    printf 'adb_devices_rc=%s\n' "$?"
  } > "$log" 2>&1
  cat "$log"
  u1_state "$log" > "$log.u1_state" 2>&1
  st=$?
  cat "$log.u1_state"
  if [ "$st" -ne 0 ]; then
    printf 'R1_RESULT=BLOCKED_H56 rc=%s (no device command executed)\n' "$st" >> "$log"
    return "$st"
  fi
  printf '=== read-only baseline cmds (serial=%s) ===\n' "$ALLOWED_SERIAL" >> "$log"
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    printf '$ adb -s %s shell %s\n' "$ALLOWED_SERIAL" "$c" >> "$log"
    if [ "$dry" = "1" ]; then
      printf '  (dry-run: not executed)\n' >> "$log"
    else
      timeout -k 5 60 adb -s "$ALLOWED_SERIAL" shell "$c" 2>&1 | tr -d '\r' >> "$log"
      printf 'cmd_rc=%s\n' "$?" >> "$log"
    fi
  done <<EOF
$(readonly_cmds)
EOF
  printf 'R1_RESULT=DONE %s\n' "$(date -u '+%F %T UTC')" >> "$log"
  return 0
}

case "${1:-}" in
  --self-test|--selftest) cmd_selftest ;;
  --dry-run)
    shift
    cmd_live "${1:-out/limbus-rootcap-r109-20261215/logs/r1-readonly.log}" 1
    ;;
  --log)
    shift
    cmd_live "${1:-out/limbus-rootcap-r109-20261215/logs/r1-readonly.log}" 0
    ;;
  '')
    cmd_live "out/limbus-rootcap-r109-20261215/logs/r1-readonly.log" 0
    ;;
  *)
    printf 'usage: %s --self-test | --dry-run [LOG] | --log LOG\n' "$0" >&2
    exit 2
    ;;
esac
