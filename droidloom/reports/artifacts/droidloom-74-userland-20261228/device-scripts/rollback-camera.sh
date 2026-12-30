#!/bin/sh
# rollback-camera.sh — remove camera-v1.json (baseline=absent), verify absent, restart cell, read back baseline
set -u
CFG=/home/xuqianhui1001/.config/droidloom/camera-v1.json
echo "== pre-rollback =="
ls -l "$CFG" 2>&1; sha256sum "$CFG" 2>&1
echo "== rollback: rm -f $CFG =="
rm -f "$CFG"; echo "rm_rc=$?"
echo "== read-back baseline (absent) =="
ls -l "$CFG" 2>&1; echo "ls_rc=$?"
test ! -e "$CFG" && echo "config_absent=yes" || echo "config_absent=no"
echo "== dir listing =="
ls -la /home/xuqianhui1001/.config/droidloom/ 2>&1
