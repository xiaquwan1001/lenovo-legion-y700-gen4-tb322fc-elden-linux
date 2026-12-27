#!/bin/sh
# u345-sample-blocks.sh — host-side sampling command blocks for r96 surfaces U3/U4/U5
# (limbus-rootcap r127 lane E).
#
# NOT EXECUTED by r127 (this lane does zero device actions). These are the exact
# commands to run once the root Android target is online and while holding
# `device/scripts/device-lock.sh -w 1800`.
#
# Usage (after exporting SERIAL, OUT, and holding the device lock):
#   sh device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh U4
#   sh device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh U3U5
#   sh device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh G0
#
# Boundaries: read-only commands only; never write/delete .sealing_reports;
# no ptrace/gcore/Frida; every adb call is wrapped in `timeout -k 5 <sec>`.
set -u
ROOT=${ROOT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}
PKG=${PKG:-com.ProjectMoon.LimbusCompany}
CLASSIFY=${CLASSIFY:-$ROOT/gaming/limbus/patches/limbus-rootcap-r127-20261217/host-u345-classify.py}
: "${SERIAL:?export SERIAL first (auto-claimed TB322FC only; never vivo/P40)}"
: "${OUT:?export OUT first}"

block_g0() {
  # runtime getprop truth (S10 in stock-259-baseline-facts.tsv). Gate for all later steps.
  mkdir -p "$OUT/g0"
  timeout -k 5 120 adb -s "$SERIAL" shell 'getprop' > "$OUT/g0/getprop.txt" 2>&1
  timeout -k 5 60 adb -s "$SERIAL" shell 'getprop ro.boot.slot_suffix; getprop ro.boot.veritymode; getprop ro.boot.verifiedbootstate; getprop ro.build.display.id' > "$OUT/g0/boot-props.txt" 2>&1
  echo "G0_OUT=$OUT/g0 (expect slot_suffix=_a; veritymode=disabled if KSU active; display.id contains ZUXOS_1.5.10.259)"
}

block_u4() {
  # U4: /proc/modules + /proc/kallsyms + /sys/module. Read-only, NO launch needed.
  mkdir -p "$OUT/u4"
  timeout -k 5 60 adb -s "$SERIAL" shell 'cat /proc/modules' > "$OUT/u4/modules-shell.txt" 2>&1
  timeout -k 5 60 adb -s "$SERIAL" shell 'su -c "cat /proc/modules"' > "$OUT/u4/modules-root.txt" 2>&1
  timeout -k 5 120 adb -s "$SERIAL" shell 'su -c "cat /proc/kallsyms"' > "$OUT/u4/kallsyms.txt" 2>&1
  timeout -k 5 60 adb -s "$SERIAL" shell 'su -c "ls /sys/module 2>&1"' > "$OUT/u4/sysmodule.txt" 2>&1
  # RED guard: if the root command failed or produced empty output, do not classify.
  if [ ! -s "$OUT/u4/modules-root.txt" ] || [ ! -s "$OUT/u4/kallsyms.txt" ]; then
    echo "RED U4 sample empty (su denied or target not root); do not classify"; exit 2
  fi
  timeout -k 5 60 python3 "$CLASSIFY" u4-kernel \
    "$OUT/u4/modules-root.txt" "$OUT/u4/kallsyms.txt" "$OUT/u4/sysmodule.txt" \
    --out "$OUT/u4/u4-verdict.tsv"
  echo "U4_OUT=$OUT/u4/u4-verdict.tsv (HIT=brand/root token exposed; CLEAN=no token; RED=bad sample)"
}

block_u3u5() {
  # U3 (/proc/self/environ) + U5 (/proc/self/mountstats) require a live app pid inside
  # the +0.2..+2.8 s window -> reuse the R4 device-side window sampler (same launch).
  mkdir -p "$OUT/u35"
  timeout -k 5 300 adb -s "$SERIAL" shell "su -c 'sh /tmp/limbus-rootcap/device-window-sampler.sh --run $PKG /tmp/limbus-rootcap/r127-u35'" > "$OUT/u35/sampler-stdout.txt" 2>&1 &
  SM=$!
  sleep 1
  timeout -k 5 60 adb -s "$SERIAL" shell logcat -c > /dev/null 2>&1
  timeout -k 5 60 adb -s "$SERIAL" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > "$OUT/u35/launch.log" 2>&1
  wait "$SM"
  timeout -k 5 120 adb -s "$SERIAL" pull /tmp/limbus-rootcap/r127-u35 "$OUT/u35/sample" > "$OUT/u35/pull.log" 2>&1
  if [ ! -s "$OUT/u35/sample/snapshot/environ" ] || [ ! -s "$OUT/u35/sample/snapshot/mountstats" ]; then
    echo "RED U3/U5 snapshot missing (WINDOW_MISSED or sample failed); see $OUT/u35"; exit 2
  fi
  timeout -k 5 60 python3 "$CLASSIFY" u3-environ "$OUT/u35/sample/snapshot/environ" --out "$OUT/u35/u3-verdict.tsv"
  timeout -k 5 60 python3 "$CLASSIFY" u5-mountstats "$OUT/u35/sample/snapshot/mountstats" --out "$OUT/u35/u5-verdict.tsv"
  echo "U3U5_OUT=$OUT/u35 (u3-verdict.tsv / u5-verdict.tsv)"
  echo "NOTE: single-variable follow-ups R5e (environ) / R5c (mountstats) need parent/user approval."
}

case "${1:-}" in
  G0) block_g0 ;;
  U4) block_u4 ;;
  U3U5) block_u3u5 ;;
  *) echo "usage: SERIAL=.. OUT=.. sh $0 G0|U4|U3U5"; exit 2 ;;
esac
