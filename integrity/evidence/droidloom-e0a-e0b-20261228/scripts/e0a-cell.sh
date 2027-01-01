#!/bin/sh
# E0a read-only probe (cell side; executed via `adb shell sh -s`; uid=2000 shell; zero writes)
# generated 2026-12-28 from integrity/evidence/appsealing-static-20261228/unprobed-early-paths.tsv (97 paths)
# Classification primary = `stat` rc/errno (toybox `ls -ld` returns EINVAL string for some absent paths;
# `stat` prints accurate 'No such file or directory' vs 'Permission denied'); test -e/-L as secondary.
set -u
echo "PROBE_TS=$(date -u +%FT%TZ)"
echo "PROBE_ID=$(id 2>&1 | tr -d '\r')"
echo "PROBE_PATH_ENV=$PATH"
echo "PROBE_UNAME=$(uname -a 2>&1)"
echo "PROBE_GETPROP_FINGERPRINT=$(getprop ro.build.fingerprint 2>&1 | tr -d '\r')"
echo "PROBE_COMMAND_V_SU=$(command -v su 2>&1; _r=$?; echo rc=$_r)"
echo ""
probe_one() {
  _p=$1
  _st=$(stat "$_p" 2>&1); _src=$?
  if [ "$_src" -eq 0 ]; then _res=present
  elif printf "%s" "$_st" | grep -q "Permission denied"; then _res=denied
  elif printf "%s" "$_st" | grep -q "No such file"; then _res=absent
  elif [ -e "$_p" ] || [ -L "$_p" ]; then _res=present
  else _res=unknown
  fi
  if [ -e "$_p" ]; then _te=yes; else _te=no; fi
  if [ -L "$_p" ]; then _tl=yes; else _tl=no; fi
  _ls=$(ls -ld "$_p" 2>&1); _lrc=$?
  _sd=$(printf "%s" "$_st" | head -1 | tr "\n\t" "  " | cut -c1-200)
  _ld=$(printf "%s" "$_ls" | head -1 | tr "\n\t" "  " | cut -c1-200)
  printf "%s\t%s\t%s\tstat_rc=%s\ttest_e=%s\ttest_L=%s\tstat=%s\tls_rc=%s\tls=%s\n" "$_res" "$_p" "$_kind" "$_src" "$_te" "$_tl" "$_sd" "$_lrc" "$_ld"
}
echo "=== CONTROLS_POSITIVE (known-present; probe has-teeth) ==="
_kind=ctrl_pos; probe_one /system/bin/sh
_kind=ctrl_pos; probe_one /system/bin/init
_kind=ctrl_pos; probe_one /system/build.prop
_kind=ctrl_pos; probe_one /system
_kind=ctrl_pos; probe_one /data
_kind=ctrl_pos; probe_one /proc/self/status
_kind=ctrl_pos; probe_one /sys
echo "=== CONTROLS_NEGATIVE (known/expected-absent; probe-zeros) ==="
_kind=ctrl_neg; probe_one /system/bin/su
_kind=ctrl_neg; probe_one /system/xbin/su
_kind=ctrl_neg; probe_one /sbin/su
_kind=ctrl_neg; probe_one /vendor/bin/su
_kind=ctrl_neg; probe_one /vendor/xbin/su
echo "=== PATHS_97 (unprobed early-batch paths) ==="
_kind=unprobed_early
_kind=root_dot; probe_one /.subackup
_kind=sys_or_sysmodule; probe_one //sys/devices/virtual/misc/vboxguest
_kind=sys_or_sysmodule; probe_one //sys/devices/virtual/misc/vboxuser
_kind=sys_or_sysmodule; probe_one //sys/module
_kind=sys_or_sysmodule; probe_one //sys/module/vboxsf
_kind=root_or_emu_system; probe_one //system/priv-app
_kind=root_or_emu_system; probe_one //system/priv-app/LDAppStore
_kind=root_or_dev; probe_one /data/adb/magisk_simple
_kind=root_or_dev; probe_one /data/app/eu.chainfire.supersu-1.apk
_kind=emu_profile_data; probe_one /data/misc/profiles/cur/0/com.bignox.appcenter
_kind=emu_profile_data; probe_one /data/misc/profiles/cur/0/com.microvirt.memuime
_kind=emu_profile_data; probe_one /data/misc/profiles/cur/0/eu.chainfire.suhide
_kind=emu_profile_data; probe_one /data/misc/profiles/ref/com.bignox.appcenter
_kind=emu_profile_data; probe_one /data/misc/profiles/ref/com.microvirt.memuime
_kind=emu_profile_data; probe_one /data/misc/profiles/ref/eu.chainfire.suhide
_kind=emu_profile_data; probe_one /data/user/0/com.android.ld.appstore
_kind=emu_profile_data; probe_one /data/user/0/com.bignox.appcenter
_kind=emu_profile_data; probe_one /data/user/0/com.ldmnq.launcher3
_kind=emu_profile_data; probe_one /data/user_de/0/com.bignox.appcenter
_kind=emu_profile_data; probe_one /data/user_de/0/com.ldmnq.launcher3
_kind=emu_profile_data; probe_one /data/user_de/0/com.microvirt.memuime
_kind=emu_profile_data; probe_one /data/user_de/0/eu.chainfire.suhide
_kind=root_or_dev; probe_one /dev/.magisk.unblock
_kind=root_or_dev; probe_one /dev/.su.d
_kind=root_or_dev; probe_one /dev/__properties__/u:object_r:build_bootimage_prop:s0
_kind=emu_init; probe_one /init.remixos.keymap.rc
_kind=root_or_dev; probe_one /magisk/xposed/system/lib/libart-compiler.so
_kind=root_or_dev; probe_one /magisk/xposed/system/lib/libart-disassembler.so
_kind=root_or_dev; probe_one /magisk/xposed/system/lib/libart.so
_kind=root_or_dev; probe_one /magisk/xposed/system/lib/libsigchain.so
_kind=proc_zuxos_pid; probe_one /proc/28481/status
_kind=proc_zuxos_pid; probe_one /proc/28481/task
_kind=proc_zuxos_pid; probe_one /proc/28484/status
_kind=proc_zuxos_pid; probe_one /proc/28485/status
_kind=proc_zuxos_pid; probe_one /proc/28487/status
_kind=proc_zuxos_pid; probe_one /proc/28488/status
_kind=proc_zuxos_pid; probe_one /proc/28489/status
_kind=proc_zuxos_pid; probe_one /proc/28490/status
_kind=proc_zuxos_pid; probe_one /proc/28491/status
_kind=proc_zuxos_pid; probe_one /proc/28492/status
_kind=proc_zuxos_pid; probe_one /proc/28493/status
_kind=proc_zuxos_pid; probe_one /proc/28497/status
_kind=proc_zuxos_pid; probe_one /proc/28499/status
_kind=proc_zuxos_pid; probe_one /proc/28517/status
_kind=proc_zuxos_pid; probe_one /proc/28532/status
_kind=proc_zuxos_pid; probe_one /proc/28535/status
_kind=proc_zuxos_pid; probe_one /proc/28537/status
_kind=proc_zuxos_pid; probe_one /proc/28538/status
_kind=proc_zuxos_pid; probe_one /proc/28539/status
_kind=proc_zuxos_pid; probe_one /proc/28542/status
_kind=proc_zuxos_pid; probe_one /proc/28543/status
_kind=proc_zuxos_pid; probe_one /proc/28544/status
_kind=proc_zuxos_pid; probe_one /proc/modules
_kind=root_or_dev; probe_one /sbin/.magisk
_kind=root_or_dev; probe_one /sbin/magiskhide
_kind=root_or_dev; probe_one /sbin/magiskpolicy
_kind=emu_profile_data; probe_one /storage/emulated/0/Android/data/com.android.ld.appstore/files
_kind=emu_profile_data; probe_one /storage/emulated/0/Android/data/com.redfinger.appstore
_kind=root_or_dev; probe_one /su/bin/daemonsu
_kind=root_or_dev; probe_one /su/bin/su
_kind=root_or_dev; probe_one /su/xbin/su
_kind=root_or_dev; probe_one /subin
_kind=root_or_dev; probe_one /subin/daemonsu
_kind=sys_or_sysmodule; probe_one /sys/bus/pci/drivers/vboxguest/bind
_kind=sys_or_sysmodule; probe_one /sys/bus/pci/drivers/vboxguest/uevent
_kind=sys_or_sysmodule; probe_one /sys/bus/pci/drivers/vboxguest/unbind
_kind=sys_or_sysmodule; probe_one /sys/bus/platform/drivers/vfb_redfinger
_kind=sys_or_sysmodule; probe_one /sys/class/redfinger_sensor
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxguest/dev
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxguest/power
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxguest/uevent
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxuser
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxuser/dev
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxuser/power
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/misc/vboxuser/uevent
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/redfinger_audio
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/redfinger_camera
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/redfinger_gps
_kind=sys_or_sysmodule; probe_one /sys/devices/virtual/redfinger_sensor
_kind=sys_or_sysmodule; probe_one /sys/module/vboxsf/coresize
_kind=sys_or_sysmodule; probe_one /sys/module/vboxsf/notes
_kind=sys_or_sysmodule; probe_one /sys/module/vboxsf/sections
_kind=sys_or_sysmodule; probe_one /sys/module/vboxsf/srcversion
_kind=sys_or_sysmodule; probe_one /sys/module/vboxsf/uevent
_kind=root_or_emu_system; probe_one /system/app/com.mumu.launcher
_kind=root_or_emu_system; probe_one /system/app/com.mumu.store
_kind=root_or_emu_system; probe_one /system/bin/failsafe/su
_kind=root_or_emu_system; probe_one /system/etc/.installed_su_daemon
_kind=root_or_emu_system; probe_one /system/etc/init.d/99SuperSUDaemon
_kind=root_or_emu_system; probe_one /system/lib/egl/libGLESv1_CM_tiantianVM.so
_kind=root_or_emu_system; probe_one /system/lib/libsupol.so
_kind=root_or_emu_system; probe_one /system/lib64/libsupol.so
_kind=root_or_emu_system; probe_one /system/sd/xbin/su
_kind=root_or_emu_system; probe_one /system/xbin/.tmpsu
_kind=root_or_emu_system; probe_one /system/xbin/daemonsu
_kind=root_or_emu_system; probe_one /system/xbin/sugote
_kind=root_or_emu_system; probe_one /system/xbin/sugote-mksh
echo "=== EXTRAS ==="
_kind=extra_su; probe_one /vendor/bin/su
_kind=extra_su; probe_one /vendor/xbin/su
_kind=extra_su; probe_one /su
_kind=extra_dir; probe_one /su/bin
_kind=extra_dir; probe_one /su/xbin
_kind=extra_dir; probe_one /subin
_kind=extra_dir; probe_one /system/xbin
_kind=extra_dir; probe_one /vendor/bin
_kind=extra_dir; probe_one /vendor/xbin
_kind=extra_dir; probe_one /system/etc/init.d
_kind=extra_dir; probe_one /data/adb
_kind=extra_dir; probe_one /dev
_kind=extra_dir; probe_one /magisk
_kind=extra_dir; probe_one /system/sd/xbin
echo "=== DIR_LISTINGS ==="
echo "--- ls -la /system/xbin ---"; ls -la /system/xbin 2>&1 | head -40
echo "--- ls -la /vendor/bin ---"; ls -la /vendor/bin 2>&1 | head -40
echo "--- ls -la /vendor/xbin ---"; ls -la /vendor/xbin 2>&1 | head -40
echo "--- ls -la /system/etc/init.d ---"; ls -la /system/etc/init.d 2>&1 | head -40
echo "--- ls -la /data/adb ---"; ls -la /data/adb 2>&1 | head -40
echo "--- ls -la /su ---"; ls -la /su 2>&1 | head -40
echo "--- ls -la /subin ---"; ls -la /subin 2>&1 | head -40
echo "--- ls -la /magisk ---"; ls -la /magisk 2>&1 | head -40
echo "--- ls -la /system/sd ---"; ls -la /system/sd 2>&1 | head -40
echo "--- /dev entries matching su/magisk ---"; ls -la /dev 2>&1 | grep -iE "su|magisk|subind" | head -30
echo "=== SYS ==="
echo "--- ls -ld /sys/module ---"; ls -ld /sys/module 2>&1; _r=$?; echo "sysmodule_ls_rc=$_r"
echo "--- stat /sys/module ---"; stat /sys/module 2>&1; _r=$?; echo "sysmodule_stat_rc=$_r"
echo "--- test -d /sys/module ---"; if [ -d /sys/module ]; then echo sysmodule_dir=present; else echo sysmodule_dir=absent; fi
echo "--- /sys/module count ---"; ls /sys/module 2>/dev/null | wc -l
echo "--- /sys/module head ---"; ls /sys/module 2>&1 | head -30
echo "--- /sys ---"; ls -la /sys 2>&1
echo "--- /sys entries ---"; ls /sys 2>/dev/null | tr "\n" " "; echo
echo "--- /sys count ---"; ls /sys 2>/dev/null | wc -l
echo "--- /sys/class entries ---"; ls /sys/class 2>/dev/null | tr "\n" " "; echo
echo "--- /sys/class count ---"; ls /sys/class 2>/dev/null | wc -l
echo "--- /sys/fs entries ---"; ls /sys/fs 2>/dev/null | tr "\n" " "; echo
echo "--- /sys/devices entries ---"; ls /sys/devices 2>/dev/null | tr "\n" " "; echo
echo "--- /sys/bus entries ---"; ls /sys/bus 2>/dev/null | tr "\n" " "; echo
echo "--- /sys/kernel ---"; ls /sys/kernel 2>&1; _r=$?; echo "syskernel_rc=$_r"
echo "--- /sys/module entries via /proc/1/root (permission-gated) ---"; ls /proc/1/root/sys/module 2>&1 | head -5; _r=$?; echo "proc1root_sysmodule_rc=$_r"
echo "--- /proc/modules ---"; echo "lines=$(wc -l < /proc/modules 2>&1)"; head -5 /proc/modules 2>&1
echo "--- /proc/modules suspicious token lines ---"; grep -icE "kernelsu|ksu|susfs|vbox|goldfish|ranchu|qemu" /proc/modules 2>&1
echo "--- /proc/self/status selected ---"; grep -E "^(Name|TracerPid|NoNewPrivs|Seccomp|Seccomp_filters):" /proc/self/status 2>&1
echo "PROBE_END"
