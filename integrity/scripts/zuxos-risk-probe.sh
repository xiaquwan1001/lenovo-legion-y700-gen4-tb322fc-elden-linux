#!/usr/bin/env bash
# zuxos-risk-probe.sh — read-only risk-control / anti-cheat check collector for ZUXOS (host side).
#
# It does NOT flash/modify system partitions. `collect` is read-only over adb; `pi` optionally
# installs the test APK (SPIC) and triggers a Play Integrity request; `limbus-baseline` launches
# Limbus and observes it without changing system state.
#
# Usage:
#   SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh collect [OUTDIR]
#   SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh pi [--install] [OUTDIR]
#   SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh limbus-baseline [SECONDS] [OUTDIR]
#   SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh list
#
# Device actions must run under device/scripts/device-lock.sh by the caller.
set -uo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
SER=${SERIAL:-HA2EXB0E}
case "$SER" in
  MDX5T20730009849|10AF5J0FHQ0039G) echo "FORBIDDEN device serial: $SER" >&2; exit 2;;
esac
ADB="timeout -k 5 30 adb -s $SER"

die() { echo "RED $*" >&2; exit 2; }
need_device() {
  $ADB get-state 2>/dev/null | grep -qx device || die "adb device $SER not online"
}

su_sh() { # su_sh <outfile> <shell command string> (device-side sh parsed by su)
  local out=$1; shift
  timeout -k 5 30 adb -s "$SER" shell "su 0 sh -c '$*'" </dev/null >"$out" 2>&1
  local rc=$?
  echo "rc=$rc" >>"$out"
  return 0
}
sv() { $ADB shell getprop "$1" </dev/null 2>/dev/null | tr -d '\r'; }

write_checks() { # write_checks OUTDIR
  local out=$1
  python3 - "$out" <<'PY'
import os, re, sys
out=sys.argv[1]
def rd(name, default=""):
    p=os.path.join(out,name)
    if not os.path.exists(p): return default
    return open(p,'r',errors='replace').read()
props={}
for line in rd('props.txt').splitlines():
    m=re.match(r'\[([^\]]+)\]: \[(.*)\]$', line.strip())
    if m: props[m.group(1)]=m.group(2)
mk=rd('modules.txt'); kallsyms=rd('kallsyms-ksu.txt'); mounts=rd('mounts.txt')
pkgs=set(l.strip().replace('package:','') for l in rd('packages.txt').splitlines() if l.strip().startswith('package:'))
seal=rd('sealing-ls.txt')
limbus=rd('limbus-pkg.txt')
prefs=rd('firebase-prefs.txt')
spic_ui=rd('spic-result.txt')
checks=[]
def add(item, value, verdict, note=""):
    checks.append((item, str(value).replace('\t',' ').replace('\n',' '), verdict, note.replace('\t',' ').replace('\n',' ')))

boot=props.get('ro.boot.verifiedbootstate','?')
add('boot.verifiedbootstate', boot, 'RISK' if boot in ('orange','yellow','red') else 'OK', 'orange=unlocked/custom; green=locked stock')
add('boot.flash.locked', props.get('ro.boot.flash.locked','?'), 'RISK' if props.get('ro.boot.flash.locked')=='0' else 'OK')
add('boot.vbmeta.device_state', props.get('ro.boot.vbmeta.device_state','?'), 'RISK' if props.get('ro.boot.vbmeta.device_state')=='unlocked' else 'OK')
add('boot.veritymode', props.get('ro.boot.veritymode','?'), 'RISK' if props.get('ro.boot.veritymode','')!='enforcing' else 'OK')
add('build.fingerprint', props.get('ro.build.fingerprint','?'), 'INFO', 'certified fingerprint check is server-side')
add('build.tags', props.get('ro.build.tags','?'), 'RISK' if 'test-keys' in props.get('ro.build.tags','') else 'OK')
add('build.type', props.get('ro.build.type','?'), 'RISK' if props.get('ro.build.type','') not in ('user','') else 'OK')
add('ro.debuggable', props.get('ro.debuggable','?'), 'RISK' if props.get('ro.debuggable')=='1' else 'OK')
add('ro.force.debuggable', props.get('ro.force.debuggable','?'), 'RISK' if props.get('ro.force.debuggable')=='1' else 'OK')
add('ro.adb.secure', props.get('ro.adb.secure','?'), 'INFO')
add('selinux', rd('selinux.txt').splitlines()[0] if rd('selinux.txt').strip() else '?', 'RISK' if 'Permissive' in rd('selinux.txt') else 'OK')
adb_en=(rd('settings.txt').splitlines()+['','','',''])[0]
devopts=(rd('settings.txt').splitlines()+['','','',''])[1]
add('settings.adb_enabled', adb_en, 'RISK' if adb_en.strip()=='1' else 'INFO', 'enabled ADB is visible to app via Settings/Global if permitted')
add('settings.developer_options', devopts, 'RISK' if devopts.strip()=='1' else 'INFO')
su_txt=rd('su-paths.txt')
su_found=bool(re.search(r'^[-l].* /system/bin/su$', su_txt, re.M))
add('root.su_path', '/system/bin/su present' if su_found else 'absent', 'RISK' if su_found else 'OK')
ksu_mod='kernelsu' in mk.lower() or 'ksu' in mk.lower()
add('root.kernel_module', 'kernelsu/ksu in /proc/modules' if ksu_mod else 'none', 'RISK' if ksu_mod else 'OK')
susfs_txt=rd('susfs.txt')
susfs_present=('No such file' not in susfs_txt) and bool(susfs_txt.strip())
add('root.sys_module_susfs', 'present' if susfs_present else 'absent', 'RISK' if susfs_present else 'OK')
add('root.data_adb', 'ksud/ksu present' if 'ksud' in rd('dataadb-ls.txt') else 'absent', 'RISK' if 'ksud' in rd('dataadb-ls.txt') else 'OK')
add('root.manager_pkg', 'com.rifsxd.ksunext' if 'com.rifsxd.ksunext' in pkgs else 'absent', 'RISK' if 'com.rifsxd.ksunext' in pkgs else 'OK')
mod_entries=[l for l in rd('modules-ls.txt').splitlines() if re.match(r'^[d-][rwx-]{9}\s', l) and not l.rstrip().endswith((' .',' ..'))]
add('root.modules_dir', 'entries='+str(len(mod_entries)), 'INFO')
add('proc.tracerpid', 'read from proc-status.txt' if 'TracerPid' in rd('proc-status.txt') else '?', 'INFO')
add('proc.seccomp', 'read from proc-status.txt' if 'Seccomp' in rd('proc-status.txt') else '?', 'INFO')
add('gms.installed', 'com.google.android.gms' if 'com.google.android.gms' in pkgs else 'absent', 'INFO')
ps_txt=rd('play-store.txt')
add('play_store.real', 'stub/absent' if 'vending-real=no' in ps_txt else ('real' if 'vending-real=maybe' in ps_txt else 'unknown'), 'INFO', ps_txt.strip().replace('\n','; ')[:220])
add('play_integrity.checker', 'com.henrikherzig.playintegritychecker' if 'com.henrikherzig.playintegritychecker' in pkgs else 'absent', 'INFO')
add('play_integrity.result', spic_ui.strip()[:300] or 'not run', 'BLOCKED' if ('-9' in spic_ui or 'CANNOT_BIND' in spic_ui or 'error' in spic_ui.lower()) else ('INFO' if spic_ui.strip() else 'INFO'))
for p in ['com.rifsxd.ksunext','com.topjohnwu.magisk','eu.chainfire.supersu','com.omkarmatn.patcher','bin.mt.plus','de.robv.android.xposed.installer','com.saurik.substrate','org.lsposed.manager','re.frida.server','com.droidloom']:
    if p in pkgs: add('pkg.suspicious', p, 'RISK')
ver=re.search(r'versionName=([^\s]+)', limbus)
vc=re.search(r'versionCode=([^\s]+)', limbus)
add('limbus.version', (ver.group(1) if ver else '?')+(' (code '+vc.group(1)+')' if vc else ''), 'INFO')
add('limbus.firebase_appcheck_pi', 'yes' if 'fire-app-check-play-integrity' in prefs else 'no', 'INFO', 'Firebase App Check Play Integrity dependency in shared_prefs')
add('limbus.sealing_reports', 'files='+str(len([l for l in seal.splitlines() if l.strip() and not l.strip().startswith(('total','drwx','rc='))])), 'INFO')
for l in seal.splitlines():
    if 'Root_Detection' in l or 'ErrCode' in l or 'msg=' in l:
        add('appsealing.report', l.strip(), 'INFO')

with open(os.path.join(out,'checks.tsv'),'w') as fh:
    fh.write('item\tvalue\tverdict\tnote\n')
    for c in checks: fh.write('\t'.join(c)+'\n')
print(f"wrote {os.path.join(out,'checks.tsv')} ({len(checks)} checks)")
for c in checks:
    if c[2] in ('RISK','BLOCKED'): print(f"{c[2]:7s} {c[0]:28s} {c[1]}  {c[3]}")
PY
}

collect() {
  local out=${1:-$ROOT/integrity/evidence/zuxos-risk-$(date +%Y%m%d-%H%M%S)}
  mkdir -p "$out"
  need_device
  date -Is >"$out/timestamp.txt"
  $ADB shell getprop </dev/null 2>/dev/null | tr -d '\r' >"$out/props.txt"
  $ADB shell getenforce </dev/null 2>/dev/null | tr -d '\r' >"$out/selinux.txt"
  $ADB shell uname -a </dev/null 2>/dev/null | tr -d '\r' >"$out/uname.txt"
  $ADB shell pm list packages </dev/null 2>/dev/null | tr -d '\r' | sort >"$out/packages.txt"
  { $ADB shell settings get global adb_enabled </dev/null; \
    $ADB shell settings get global development_settings_enabled </dev/null; \
    $ADB shell settings get global http_proxy </dev/null; \
    $ADB shell settings get secure always_on_vpn_app </dev/null; } 2>/dev/null | tr -d '\r' >"$out/settings.txt"
  su_sh "$out/su-paths.txt" 'ls -l /system/bin/su /system/xbin/su /su /data/adb/ksud 2>&1'
  su_sh "$out/dataadb-ls.txt" 'ls -la /data/adb 2>&1'
  su_sh "$out/modules-ls.txt" 'ls -la /data/adb/modules 2>&1'
  su_sh "$out/modules.txt" 'cat /proc/modules'
  su_sh "$out/kallsyms-ksu.txt" 'grep -iE "kernelsu|ksu|sukisu|susfs" /proc/kallsyms | head -20'
  su_sh "$out/mounts.txt" 'cat /proc/self/mounts'
  su_sh "$out/susfs.txt" 'ls -ld /sys/kernel/susfs 2>&1; ls /sys/kernel/susfs 2>&1'
  su_sh "$out/proc-status.txt" 'grep -E "TracerPid|Seccomp|NoNewPrivs" /proc/self/status'
  su_sh "$out/limbus-pkg.txt" 'dumpsys package com.ProjectMoon.LimbusCompany | grep -E "versionName|versionCode" | head -5'
  su_sh "$out/firebase-prefs.txt" 'cat /data/user/0/com.ProjectMoon.LimbusCompany/shared_prefs/*.xml 2>/dev/null | grep -oE "fire-app-check-play-integrity[^<\"]*" | head -3'
  su_sh "$out/sealing-ls.txt" 'find /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports -maxdepth 3 -type f 2>/dev/null; for f in /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports/*/*.ro /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports/*/*.hkr; do [ -f "$f" ] && { echo "== $f"; grep -E "Root_Detection|ErrCode|msg|hackingDetectedTimeFromLaunch" "$f"; }; done'
  # Play Store real vs updater stub
  su_sh "$out/play-store.txt" 'p=$(pm path com.android.vending 2>&1); echo "$p"; ls -l "${p#package:}" 2>&1; dumpsys package com.android.vending 2>/dev/null | grep -E "versionName|versionCode" | head -4; if echo "$p" | grep -qi updaterstub; then echo vending-real=no; else echo vending-real=maybe; fi'
  su_sh "$out/gms-version.txt" 'dumpsys package com.google.android.gms | grep -E "versionName|versionCode" | head -4'
  write_checks "$out"
  echo "OUT=$out"
}

pi() {
  local install=0 out="" apk="$ROOT/device/out/apk/spic-v1.4.0.apk"
  while [ $# -gt 0 ]; do case "$1" in --install) install=1;; --apk) shift; apk=${1:-};; *) out=$1;; esac; shift; done
  out=${out:-$ROOT/integrity/evidence/zuxos-risk-$(date +%Y%m%d-%H%M%S)}
  mkdir -p "$out"
  need_device
  if [ "$install" = 1 ]; then
    [ -r "$apk" ] || die "APK not readable: $apk"
    sha256sum "$apk" >"$out/spic-sha.txt"
    $ADB install -r "$apk" >"$out/spic-install.log" 2>&1
    grep -q Success "$out/spic-install.log" || die "install failed: $(cat "$out/spic-install.log")"
  fi
  $ADB shell input keyevent KEYCODE_WAKEUP </dev/null >/dev/null 2>&1
  $ADB shell wm dismiss-keyguard </dev/null >/dev/null 2>&1
  $ADB shell svc power stayon usb </dev/null >/dev/null 2>&1
  $ADB shell am force-stop com.henrikherzig.playintegritychecker </dev/null >/dev/null 2>&1
  $ADB shell am start -n com.henrikherzig.playintegritychecker/.MainActivity >"$out/spic-launch.log" 2>&1
  sleep 4
  $ADB shell uiautomator dump /sdcard/zx-ui1.xml </dev/null >/dev/null 2>&1
  $ADB pull /sdcard/zx-ui1.xml "$out/spic-ui1.xml" >/dev/null 2>&1
  $ADB shell screencap -p /sdcard/zx-ui1.png </dev/null >/dev/null 2>&1
  $ADB pull /sdcard/zx-ui1.png "$out/spic-ui1.png" >/dev/null 2>&1
  local tap
  tap=$(python3 - "$out/spic-ui1.xml" <<'PY'
import re,sys
s=open(sys.argv[1],errors='replace').read()
m=re.search(r'text="Make Play Integrity Request"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',s)
if m:
 x=(int(m.group(1))+int(m.group(3)))//2; y=(int(m.group(2))+int(m.group(4)))//2
 print(f"{x} {y}")
PY
)
  if [ -z "$tap" ]; then
    echo "RED Make Play Integrity Request button not found" >&2
    $ADB shell svc power stayon false </dev/null >/dev/null 2>&1
    return 3
  fi
  $ADB shell logcat -c </dev/null >/dev/null 2>&1
  $ADB shell input tap $tap </dev/null >/dev/null 2>&1
  sleep 7
  $ADB shell uiautomator dump /sdcard/zx-ui2.xml </dev/null >/dev/null 2>&1
  $ADB pull /sdcard/zx-ui2.xml "$out/spic-ui2.xml" >/dev/null 2>&1
  $ADB shell screencap -p /sdcard/zx-ui2.png </dev/null >/dev/null 2>&1
  $ADB pull /sdcard/zx-ui2.png "$out/spic-ui2.png" >/dev/null 2>&1
  $ADB shell logcat -d -s PlayCore:V IntegrityCheck:* </dev/null 2>/dev/null >"$out/spic-logcat.txt"
  python3 - "$out/spic-ui2.xml" >"$out/spic-result.txt" <<'PY'
import re,sys,html
s=open(sys.argv[1],errors='replace').read()
texts=[html.unescape(t) for t in re.findall(r'text="([^"]*)"',s)]
joined=' | '.join(t for t in texts if t.strip())
for t in texts:
    if ('MEETS_' in t or 'NO_INTEGRITY' in t or 'Integrity API error' in t or 'deviceRecognitionVerdict' in t
        or 'UNEVALUATED' in t or 'error' in t.lower() and 'integrity' in t.lower()):
        print(t.strip())
if not any(x for x in ['MEETS_','NO_INTEGRITY','Integrity API error','UNEVALUATED','deviceRecognitionVerdict'] if x in joined):
    print('NO_RESULT_TEXT: '+joined[:500])
PY
  $ADB shell svc power stayon false </dev/null >/dev/null 2>&1
  cat "$out/spic-result.txt"
}

limbus_baseline() {
  local secs=${1:-25} out=${2:-$ROOT/integrity/evidence/zuxos-risk-$(date +%Y%m%d-%H%M%S)}
  mkdir -p "$out"; need_device
  $ADB shell am force-stop com.ProjectMoon.LimbusCompany </dev/null >/dev/null 2>&1
  su_sh "$out/sealing-pre.txt" 'find /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports -maxdepth 3 -type f 2>/dev/null | sort'
  $ADB shell logcat -c </dev/null >/dev/null 2>&1
  $ADB shell monkey -p com.ProjectMoon.LimbusCompany -c android.intent.category.LAUNCHER 1 >"$out/launch.log" 2>&1
  sleep "$secs"
  $ADB shell ps -A </dev/null 2>/dev/null | tr -d '\r' | grep -E 'LimbusCompany|ProjectMoon' >"$out/ps.txt" || true
  $ADB shell logcat -d -s AppSealing:V </dev/null 2>/dev/null | tr -d '\r' >"$out/logcat-appsealing.txt"
  su_sh "$out/sealing-post.txt" 'find /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports -maxdepth 3 -type f 2>/dev/null | sort; for f in /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports/*/*.ro /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports/*/*.hkr; do [ -f "$f" ] && { echo "== $f"; grep -E "Root_Detection|ErrCode|msg|hackingDetectedTimeFromLaunch" "$f"; }; done'
  local kills alive
  kills=$(grep -c 'Kill Process' "$out/logcat-appsealing.txt" 2>/dev/null || true); kills=${kills:-0}
  alive=$(grep -c 'LimbusCompany' "$out/ps.txt" 2>/dev/null || true); alive=${alive:-0}
  {
    echo "seconds=$secs"
    echo "kill_process_count=$kills"
    echo "ps_lines=$alive"
    echo "alive=$([ "$alive" -gt 0 ] && echo yes || echo no)"
    grep -E 'Root_Detection|ErrCode|msg' "$out/sealing-post.txt" || true
  } >"$out/result.txt"
  cat "$out/result.txt"
}

# 收尾屏态终态：本工具是 adb-only Android 目标（无 Linux 面板）→ 显式 N/A + 原因；
# 对会拉起 Android UI 的 pi / limbus-baseline 模式，退出后尽力 Android 熄屏（KEYCODE_POWER/SLEEP）并记录。
teardown_android() {
  local st
  st=$($ADB shell 'dumpsys power 2>/dev/null | grep -E "mWakefulness=|mScreenOn=" | head -4' 2>/dev/null | tr -d '\r' || true)
  case "$st" in
    *Asleep*|*mScreenOn=false*) : ;;
    *Awake*|*mScreenOn=true*)
      $ADB shell input keyevent KEYCODE_POWER >/dev/null 2>&1 || true
      sleep 1.2
      st=$($ADB shell 'dumpsys power 2>/dev/null | grep -E "mWakefulness=|mScreenOn=" | head -4' 2>/dev/null | tr -d '\r' || true)
      case "$st" in
        *Asleep*|*mScreenOn=false*) : ;;
        *) $ADB shell input keyevent KEYCODE_SLEEP >/dev/null 2>&1 || true; sleep 1.0
           st=$($ADB shell 'dumpsys power 2>/dev/null | grep -E "mWakefulness=|mScreenOn=" | head -4' 2>/dev/null | tr -d '\r' || true) ;;
      esac ;;
  esac
  printf 'android_screen=%s\n' "$(printf '%s' "$st" | tr '\n' ';')"
  printf 'screen_teardown=N/A\n'
  printf 'screen_teardown_reason=adb-only Android 目标（无 Linux 面板；已尽力 Android 熄屏 KEYCODE_POWER/SLEEP，Linux dpms 读回不适用）\n'
}

case "${1:-}" in
  collect) shift; collect "${1:-}"; echo "screen_teardown=N/A"; echo "screen_teardown_reason=adb-only read-only collect（无 Linux 面板，不改屏态）";;
  pi) shift; pi "$@"; teardown_android;;
  limbus-baseline) shift; limbus_baseline "${1:-25}" "${2:-}"; teardown_android;;
  list) cat <<'EOF'
collect          read-only risk-control surface snapshot (props/selinux/root/package/store/reports)
pi [--install]   install+run SPIC, trigger Play Integrity request, capture verdict/error
limbus-baseline  launch Limbus and record alive/Kill Process/.sealing_reports
EOF
  echo "screen_teardown=N/A (host-only list: 无 Linux 面板)"
  ;;
  *) sed -n '1,30p' "$0"; exit 2;;
esac
