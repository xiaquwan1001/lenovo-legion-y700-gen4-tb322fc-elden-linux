#!/bin/sh
# POSIX sh; read-only in-place vs pre-deploy comparison.
set -u
B=/root/libssc2-pathb-backup-20261228
BIN=/usr/lib/aarch64-linux-gnu/libssc.so.2
say() { printf '%s\n' "$*"; }
sha() { sha256sum "$1" | awk '{print $1}'; }
say "=== compare-final-pathb $(date -Is) ==="
say "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
say "baseline_pkg=0.4.4-2.1"
say "baseline_so_sha=$(sha "$B/libssc.so.2.orig")"
say "final_pkg=$(dpkg-query -W -f='${Version}' libssc2)"
say "final_so_sha=$(sha "$BIN")"
if cmp -s "$B/libssc.so.2.orig" "$BIN"; then say "binary_delta=IDENTICAL_UNEXPECTED"; exit 1; else say "binary_delta=DIFFERENT_EXPECTED"; fi
say "baseline_symbols=$(nm -D --defined-only --with-symbol-versions "$B/libssc.so.2.orig" | wc -l)"
say "final_symbols=$(nm -D --defined-only --with-symbol-versions "$BIN" | wc -l)"
say "baseline_discovery_strings=$(strings -n 8 "$B/libssc.so.2.orig" | grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' | sort -u | tr '\n' ';')"
say "final_discovery_strings=$(strings -n 8 "$BIN" | grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' | sort -u | tr '\n' ';')"
if readelf -d "$BIN" | grep -E 'RPATH|RUNPATH'; then say "final_rpath=FAIL"; exit 1; else say "final_rpath=absent"; fi
say "comparison_gate=PASS"
