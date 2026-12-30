#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Read-only, on target under an existing device lease. Do not assume -b -1 or RTC order.
# Supply 2+ full UUIDs in expected order, e.g. control RAM, fault RAM, recovered production.
# Emits selected milestones only. Missing records are not evidence of a kernel hang.
set -eu
export LC_ALL=C SYSTEMD_COLORS=0
powerlog=/root/powerlog.txt
fixture=
if [ "${1:-}" = --fixture ]; then
    fixture=${2:?fixture directory}
    [ -d "$fixture" ] || exit 2
    powerlog=$fixture/powerlog.txt
    shift 2
fi
[ "$#" -ge 2 ] || { echo 'usage: sh boot-shutdown-history.sh [--fixture DIR] BOOT_UUID BOOT_UUID ...' >&2; exit 2; }
ids=''
for uuid do
    [ "${#uuid}" -eq 36 ] || exit 2
    printf '%s\n' "$uuid" | grep -Eq '^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$' || exit 2
    id=$(printf '%s' "$uuid" | tr -d '-')
    case " $ids " in *" $id "*) exit 2 ;; esac
    ids="${ids:+$ids }$id"
done

boots() {
    if [ -n "$fixture" ]; then
        awk '{print}' "$fixture/boots.txt"
    else
        journalctl --list-boots --no-pager --quiet
    fi
}
records() {
    if [ -n "$fixture" ]; then
        awk '{print}' "$fixture/$1.txt"
    else
        journalctl --boot="$1" --no-pager --quiet --no-hostname -o short-monotonic
    fi
}

# Indices only. In particular, do not dump unrelated boots or account/session data.
if list=$(boots 2>/dev/null); then
    printf '%s\n' "$list" | awk -v ids="$ids" '
        BEGIN { n=split(ids,b," ") }
        # Force string comparison even for all-decimal IDs beyond awk precision.
        $1 ~ /^-?[0-9]+$/ { for(i=1;i<=n;i++) if(("id:" $2)==("id:" b[i])) pos[i]=$1 }
        END {
            for(i=1;i<=n;i++) {
                printf "listed boot=%s index=%s", b[i], (i in pos ? pos[i] : "unknown")
                if(i>1 && i in pos && (i-1) in pos) {
                    if(pos[i]>pos[i-1]) printf " intervening_listed=%d", pos[i]-pos[i-1]-1
                    else printf " order=unexpected"
                }
                print ""
            }
        }'
else
    echo 'boot_list=unavailable'
fi

for uuid do
    id=$(printf '%s' "$uuid" | tr -d '-')
    echo "boot=$uuid"
    if [ -r "$powerlog" ]; then
        awk -v uuid="$uuid" '$1=="CLEAN-STOP" && $NF=="boot_id=" uuid {
            n++; for(i=2;i<NF;i++) if($i~/^uptime=[0-9]+$/) print "clean_stop " $i
        } END {print "clean_stop_matches=" n+0}' "$powerlog"
    else
        echo 'clean_stop_matches=unknown'
    fi
    # Preserve the producer exit status in a POSIX sh pipeline. Never print raw records.
    { rc=0; records "$id" 2>/dev/null || rc=$?; printf '\n__reader_rc=%d\n' "$rc"; } | awk '
        function event(name) { print t, name }
        /^__reader_rc=[0-9]+$/ { rc=substr($0,13); next }
        /^\[ *[0-9]+\.[0-9]+\]/ {
            t=$0; sub(/\].*/,"",t); sub(/^\[ */,"",t); last=t; lines++
            # --no-hostname leaves the sender immediately after the timestamp.
            sub(/^\[ *[0-9]+\.[0-9]+\] +/, "")
            if (/^systemd\[1\]: .*elden-powerlog\.service/) event("powerlog-unit")
            if (/^systemd\[1\]: .*Stopping timed out/) event("stop-timeout")
            if (/^systemd\[1\]: Stopped serial-getty@ttyGS0\.service /) event("gadget-getty-stopped")
            if (/^systemd\[1\]: Starting plymouth-reboot\.service /) event("plymouth-starting")
            if (/^systemd\[1\]: Received SIGRTMIN\+20 from PID [0-9]+ \(plymouthd\)/) event("plymouth-signal")
            if (/^systemd\[1\]: Started plymouth-reboot\.service /) event("plymouth-started")
            if (/^systemd\[1\]: (Failed to start plymouth-reboot\.service|plymouth-reboot\.service: .*(timed out|Failed))/) event("plymouth-failure")
            if (/^systemd\[1\]: Reached target umount\.target/) event("umount-target")
            if (/^systemd\[1\]: Reached target shutdown\.target/) event("shutdown-target")
            if (/^systemd\[1\]: Reached target final\.target/) { event("final-target"); final=t }
            if (/^systemd\[1\]: Finished systemd-reboot\.service /) event("reboot-service-finished")
            if (/^systemd\[1\]: Reached target reboot\.target/) event("reboot-target")
            if (/^systemd\[1\]: Shutting down\./) event("pid1-shutting-down")
            if (/^systemd\[1\]: Rebooting/) event("pid1-rebooting")
            if (/^systemd-journald\[[0-9]+\]: Journal stopped/) event("journal-stopped")
            if (/^(kernel: )?systemd-shutdown\[1\]:/) event("systemd-shutdown")
            if (/^kernel: .*reboot: Restarting system/) event("kernel-restart")
            if (/^kernel: .*(Kernel panic|Oops:|blocked for more than|soft lockup|hard LOCKUP)/) event("kernel-fault")
            if (final && t+0 > final+0) {
                if (/^kernel: /) {
                    kernel++
                    if (/vblank wait timed out on crtc 0$/) vblank++
                    if (/Workqueue: events drm_fb_helper_damage_work$/) damage++
                    if (/failed to set usb role:/) event("usb-role-failed")
                } else other++
            }
        }
        END {
            if (final) printf "after_final_s=%.6f kernel=%d other=%d vblank=%d damage_work=%d\n", last-final, kernel, other, vblank, damage
            printf "reader_rc=%s lines=%d last_monotonic=%s\n", (rc=="" ? "unknown" : rc), lines+0, (lines ? last : "unknown")
            if (rc!="0" || !lines) print "journal=insufficient"
        }'
done
