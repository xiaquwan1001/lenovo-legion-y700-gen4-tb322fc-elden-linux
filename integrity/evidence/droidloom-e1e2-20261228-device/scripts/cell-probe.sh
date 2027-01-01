#!/bin/sh
# Cell-side read-only probe (fed to `adb shell sh -s`; uid=2000 shell; zero writes).
echo "PROBE_TS=$(date -u +%FT%TZ)"
echo "PROBE_ID=$(id 2>&1 | tr -d '\r')"
echo "UNAME=$(uname -a 2>&1)"
echo "== /sys =="
echo "sys_entries=$(ls /sys 2>/dev/null | tr '\n' ' ')"
echo "== /sys/module =="
_st=$(stat /sys/module 2>&1); _rc=$?
echo "stat_rc=$_rc stat=$_st"
_ls=$(ls -ld /sys/module 2>&1); _lrc=$?
echo "ls_rc=$_lrc ls=$_ls"
echo "module_count=$(ls /sys/module 2>/dev/null | wc -l)"
echo "module_head=$(ls /sys/module 2>/dev/null | head -20 | tr '\n' ' ')"
echo "loop_max_part=$(cat /sys/module/loop/parameters/max_part 2>&1)"
test -w /sys/module; echo "test_w_rc=$?"
echo "== mounts =="
echo "mounts_lines=$(wc -l < /proc/self/mounts)"
echo "droidloom_mount_lines=$(grep -c droidloom /proc/self/mounts)"
grep ' /sys/module ' /proc/self/mounts 2>&1
echo "== /proc/modules =="
echo "proc_modules_lines=$(wc -l < /proc/modules)"
echo "== /sys/fs /sys/class =="
echo "sys_fs=$(ls /sys/fs 2>/dev/null | tr '\n' ' ')"
echo "sys_class=$(ls /sys/class 2>/dev/null | tr '\n' ' ')"
