#!/bin/sh
# device-droidloom-surface-probe.sh — read-only check of Limbus AppSealing detection surfaces
# inside a droidloom cell (or any adb shell on Android). POSIX sh; no writes, no su required.
#
# Derived from the ZUXOS 1.122.0 ftrace capture (2026-12-25b): AppSealing scans legacy root paths
# at +0.08 s and +5.5 s/+10.4 s, emulator/VM paths at +0.08 s, reads /proc/modules and /sys/module,
# checks properties, /system/etc/hosts, /proc/self/maps/status, and App Check/Firebase threads probe
# /system/xbin/su + /system/app/Superuser.apk.
#
# Usage: sh device-droidloom-surface-probe.sh [OUTFILE]
# Output: TSV  check_id<TAB>status(OK|RISK|INFO)<TAB>value
set -u
OUT=${1:-}
emit() { printf '%s\t%s\t%s\n' "$1" "$2" "$3"; }

prop() {
  if command -v getprop >/dev/null 2>&1; then getprop "$1" 2>/dev/null | tr -d '\r'; fi
}
exists() { [ -e "$1" ] && echo present || echo absent; }

# 1) root / hook artifact paths observed in AppSealing's root scan
ROOT_PATHS="/data/adb/.boot_count /system/addon.d/99-magisk.sh /cache/magisk.log /cache/.disable_magisk /data/adb/magisk /data/adb/magisk.db /data/adb/magisk.img /sbin/magisk /sbin/magiskinit /sbin/su /system/bin/su /system/xbin/su /su /subin/su /data/local/su /data/local/bin/su /data/local/xbin/su /data/su /cache/su /dev/su /system/bin/.ext/su /system/bin/.ext/.su /system/usr/we-need-root/su /data/app/Superuser.apk /system/app/SuperUser.apk /system/app/Superuser.apk /data/.supersu /data/adb/ksud /data/adb/ksu /data/data/eu.chainfire.suhide /system/addon.d/51-addonsu.sh"
found=""
for p in $ROOT_PATHS; do [ -e "$p" ] && found="$found $p"; done
if [ -n "$found" ]; then emit root_paths RISK "present:$found"; else emit root_paths OK "0/$ROOT_PATHS checked absent (except expected cell dirs)"; fi

# 2) emulator / VM artifact paths observed in the +0.08 s scan
EMU_PATHS="/system/lib/libhoudini.so /system/lib64/libhoudini.so /system/lib/egl/libEGL_andy.so /fstab.andy /ueventd.andy.rc /system/etc/init.andy.sh /system/bin/andy-prop /system/bin/bstsyncfs /mnt/windows/BstSharedFolder /proc/irq/20/vboxguest /system/lib/egl/libGLES_bst.so /data/.bluestacks.prop /system/bin/bstfolderd /sys/devices/platform/hd_power /sys/devices/virtual/misc/bstpgaipc /sys/devices/virtual/misc/bst_ime /sys/devices/virtual/misc/bst_gps /data/misc/profiles/cur/0/com.ldmnq.launcher3 /data/user_de/0/com.android.ld.appstore /system/lib/libldutils.so /system/priv-app/LDAppStore /system/etc/init.leapdroid.sh /system/etc/mumu-configs /system/bin/nox-vbox-sf /system/bin/nox-prop /dev/qemu_pipe /sys/module/redfinger_audio /sys/devices/platform/vfb_redfinger.0 /sys/class/redfinger_gps /sys/class/redfinger_audio /sys/class/redfinger_camera /init.remixos.rc /system/etc/init.tiantian.sh /system/lib/egl/libGLESv2_tiantianVM.so /system/lib/egl/libEGL_tiantianVM.so /sys/module/vboxsf /sys/devices/virtual/misc/vboxguest /sys/bus/pci/drivers/vboxguest"
found=""
for p in $EMU_PATHS; do [ -e "$p" ] && found="$found $p"; done
if [ -n "$found" ]; then emit emulator_paths RISK "present:$found"; else emit emulator_paths OK "0 emulator/VM probe paths present"; fi

# 3) properties AppSealing read or that identify the image
for k in ro.build.fingerprint ro.bootimage.build.fingerprint ro.build.version.incremental \
         ro.build.product ro.build.type ro.build.tags ro.build.flavor ro.product.name \
         ro.product.device ro.product.brand ro.product.model ro.kernel.titan ro.package.name \
         ro.boot.veritymode ro.boot.verifiedbootstate ro.debuggable ro.secure; do
  v=$(prop "$k")
  case "$k:$v" in
    *:aosp_cf*|*:*droidloom*|*:*generic*|*ro.kernel.titan:1*|*ro.debuggable:1*|*ro.boot.veritymode:disabled*)
      emit "prop.$k" RISK "$v";;
    *) emit "prop.$k" INFO "${v:-<empty>}";;
  esac
done

# 4) kernel/proc surfaces
if [ -r /proc/modules ]; then
  hits=$(grep -iE 'kernelsu|ksu|susfs|vbox|goldfish|ranchu|qemu' /proc/modules 2>/dev/null | head -5 | tr '\n' ';')
  [ -n "$hits" ] && emit proc_modules RISK "$hits" || emit proc_modules OK "no ksu/vbox/goldfish/qemu module names"
  emit proc_modules_count INFO "$(wc -l </proc/modules 2>/dev/null | tr -d ' ')"
else emit proc_modules UNKNOWN "unreadable"; fi
if [ -r /proc/kallsyms ]; then
  kh=$(grep -iE 'droidloom|kernelsu|susfs|goldfish|ranchu' /proc/kallsyms 2>/dev/null | head -3 | tr '\n' ';')
  [ -n "$kh" ] && emit proc_kallsyms RISK "$kh" || emit proc_kallsyms OK "no brand strings"
else emit proc_kallsyms UNKNOWN "unreadable"; fi
if [ -r /proc/self/mounts ]; then
  mh=$(grep -iE 'droidloom|DROIDLOOM|[[:alnum:]._-]+\.img|/dev/[a-z]+[0-9]+p?[0-9]*' /proc/self/mounts 2>/dev/null | head -5 | tr '\n' ';')
  [ -n "$mh" ] && emit proc_mounts INFO "sample:$mh" || emit proc_mounts OK "no brand/host-device mounts"
  emit proc_mounts_lines INFO "$(wc -l </proc/self/mounts | tr -d ' ')"
else emit proc_mounts UNKNOWN "unreadable"; fi
if [ -r /proc/self/mountstats ]; then
  ms=$(grep -iE 'droidloom|device [^ ]+' /proc/self/mountstats 2>/dev/null | head -3 | tr '\n' ';')
  emit proc_mountstats INFO "${ms:-no-brand}"
else emit proc_mountstats UNKNOWN "unreadable"; fi
if [ -r /proc/self/environ ]; then
  eh=$(tr '\0' '\n' </proc/self/environ 2>/dev/null | grep -iE 'DROIDLOOM|LD_PRELOAD|HWASAN' | tr '\n' ';')
  [ -n "$eh" ] && emit proc_environ INFO "sample:$eh" || emit proc_environ OK "no DROIDLOOM/LD_PRELOAD"
else emit proc_environ UNKNOWN "unreadable"; fi
if [ -r /proc/self/status ]; then
  emit proc_tracerpid INFO "$(grep -m1 TracerPid /proc/self/status | tr -d '\r')"
else emit proc_tracerpid UNKNOWN "unreadable"; fi
if [ -r /system/etc/hosts ]; then
  emit hosts INFO "$(wc -l </system/etc/hosts | tr -d ' ') lines; sha=$(sha256sum /system/etc/hosts 2>/dev/null | cut -c1-16)"
else emit hosts INFO "unreadable/absent"; fi

# 5) packages
if command -v pm >/dev/null 2>&1; then
  pkgs=$(pm list packages 2>/dev/null | tr -d '\r')
  bad=$(printf '%s\n' "$pkgs" | grep -iE 'magisk|kernelsu|ksunext|supersu|superuser|xposed|lsposed|frida|lucky|bin\.mt\.plus|droidloom' | tr '\n' ';')
  [ -n "$bad" ] && emit packages_suspicious RISK "$bad" || emit packages_suspicious OK "none matched"
  printf '%s\n' "$pkgs" | grep -iE '^package:com\.google\.android\.gms$|^package:com\.android\.vending$' >/dev/null && emit packages_gms INFO "gms/vending present" || emit packages_gms INFO "gms/vending absent"
else emit packages INFO "pm unavailable"; fi

# 6) droidloom-specific chars
for f in /system/xbin /system/bin/su /data/adb; do
  if [ -d "$f" ]; then emit "ls.$f" INFO "$(ls -a "$f" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; else emit "ls.$f" INFO "$(exists "$f")"; fi
done
printf '%s\n' "$OUT" >/dev/null 2>&1
# 屏态终态：Android/droidloom 只读探针（无 Linux 面板、不启 GUI）→ 显式 N/A + 原因
emit screen_teardown INFO "N/A: Android/droidloom 只读探针（无 Linux 面板，不改屏态）"
