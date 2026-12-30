#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Offline fixtures only. No device, live journal or real powerlog required.
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
run() { sh ./boot-shutdown-history.sh --fixture "$tmp" "$@"; }
invalid() {
    rc=0
    run "$@" >"$tmp/out" 2>/dev/null || rc=$?
    [ "$rc" -eq 2 ] && [ ! -s "$tmp/out" ] || exit 1
}

# The last decimal digit must not be lost to numeric comparison in awk.
a=11111111-1111-1111-1111-111111111111
b=11111111-1111-1111-1111-111111111112
c=aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee
id_a=$(printf %s "$a" | tr -d '-')
id_b=$(printf %s "$b" | tr -d '-')
id_c=$(printf %s "$c" | tr -d '-')
printf 'IDX BOOT ID\n -2 %s\n -1 unrelated\n 0 %s\n' "$id_a" "$id_b" >"$tmp/boots.txt"
printf '%s\n' "CLEAN-STOP 2026-12-29 01:02:03 uptime=80 boot_id=$a" \
    "private service list boot_id=$b" "CLEAN-STOP uptime=44 boot_id=${b}0" >"$tmp/powerlog.txt"
printf '%s\n' '[  79.000012] systemd[1]: Starting plymouth-reboot.service - Show Plymouth Reboot Screen...' \
    '[  79.100012] systemd[1]: Started plymouth-reboot.service - Show Plymouth Reboot Screen.' \
    '[  80.000012] systemd[1]: Reached target shutdown.target - System Shutdown.' \
    '[  80.000022] systemd[1]: Reached target final.target - Late Shutdown Services.' \
    '[  80.000032] systemd[1]: Finished systemd-reboot.service - System Reboot.' \
    '[  80.000123] systemd[1]: Reached target reboot.target - System Reboot.' \
    '[  80.050012] systemd-journald[18]: Journal stopped' >"$tmp/$id_a.txt"
printf '%s\n' '[  76.111111] app[2]: private systemd[1]: Rebooting.' \
    '[  83.123456] kernel: unrelated private data' \
    '[  84.000000] systemd[1]: Starting plymouth-reboot.service - Show Plymouth Reboot Screen...' \
    '[  84.010000] systemd[1]: Received SIGRTMIN+20 from PID 17 (plymouthd).' \
    '[  86.125000] systemd[1]: Reached target final.target - Late Shutdown Services.' \
    '[  87.100000] kernel: drm: vblank wait timed out on crtc 0' \
    '[ 572.250000] kernel: Workqueue: events drm_fb_helper_damage_work' >"$tmp/$id_b.txt"
run "$a" "$b" "$c" >"$tmp/out"
# Reader failure codes differ between awk implementations.
grep -Eq '^reader_rc=[1-9][0-9]* lines=0 last_monotonic=unknown$' "$tmp/out"
awk '/^reader_rc=[1-9]/ { $1="reader_rc=nonzero" } {print}' "$tmp/out" >"$tmp/normalized"
diff -u - "$tmp/normalized" <<EOF
listed boot=$id_a index=-2
listed boot=$id_b index=0 intervening_listed=1
listed boot=$id_c index=unknown
boot=$a
clean_stop uptime=80
clean_stop_matches=1
79.000012 plymouth-starting
79.100012 plymouth-started
80.000012 shutdown-target
80.000022 final-target
80.000032 reboot-service-finished
80.000123 reboot-target
80.050012 journal-stopped
after_final_s=0.049990 kernel=0 other=3 vblank=0 damage_work=0
reader_rc=0 lines=7 last_monotonic=80.050012
boot=$b
clean_stop_matches=0
84.000000 plymouth-starting
84.010000 plymouth-signal
86.125000 final-target
after_final_s=486.125000 kernel=2 other=0 vblank=1 damage_work=1
reader_rc=0 lines=7 last_monotonic=572.250000
boot=$c
clean_stop_matches=0
reader_rc=nonzero lines=0 last_monotonic=unknown
journal=insufficient
EOF
printf '%s\n' 'PASS boot gap, marker present/absent, exact milestones, no raw messages, missing journal'
: >"$tmp/$id_c.txt"
run "$b" "$a" "$c" >"$tmp/out"
grep -Fxq "listed boot=$id_a index=-2 order=unexpected" "$tmp/out"
grep -Fxq 'reader_rc=0 lines=0 last_monotonic=unknown' "$tmp/out"
grep -Fxq 'journal=insufficient' "$tmp/out"
rm "$tmp/boots.txt" "$tmp/powerlog.txt"
run "$a" "$b" >"$tmp/out"
grep -Fxq 'boot_list=unavailable' "$tmp/out"
[ "$(grep -Fxc 'clean_stop_matches=unknown' "$tmp/out")" -eq 2 ]
printf '%s\n' 'PASS unexpected order, empty journal, missing boot list and powerlog'
invalid "$a"
invalid "$a" bad
invalid "$a" "$b
extra"
invalid "$a" "$b" "$a"
printf '%s\n' 'PASS too few, malformed, multiline and duplicate UUIDs: rc=2, no output'
