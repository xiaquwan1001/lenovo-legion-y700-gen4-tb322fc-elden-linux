#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Target, read only. Check the exact userspace components of the A1 experiment.
# Count, but never print, journal messages between Plymouth and final.target.
set -eu
export LC_ALL=C SYSTEMD_COLORS=0
before=$(head -1 /proc/sys/kernel/random/boot_id)
echo "boot=$before uts=$(uname -r)"
[ "$before" = "$1" ]
shift
cd /usr
dpkg-query -W -f='${Package} ${Version} ${Architecture}\n' systemd plymouth libplymouth5 libsystemd-shared
sha256sum sbin/plymouthd bin/plymouth lib/aarch64-linux-gnu/plymouth/details.so \
    lib/aarch64-linux-gnu/libply-splash-core.so.5 lib/aarch64-linux-gnu/libply.so.5 \
    lib/systemd/systemd lib/systemd/systemd-executor lib/aarch64-linux-gnu/systemd/libsystemd-core-263.so \
    lib/aarch64-linux-gnu/systemd/libsystemd-shared-263.so lib/systemd/system/plymouth-reboot.service \
    lib/systemd/system/systemd-reboot.service lib/systemd/system/reboot.target
systemctl show plymouth-reboot.service -p TimeoutStartUSec -p TimeoutStopUSec -p Before -p DropInPaths
for id do
    printf '%s\n' "$id" | grep -Eq '^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$'
    echo "history=$id"
    journalctl --boot="$(printf %s "$id" | tr -d -)" --no-hostname --no-pager --quiet -o short-monotonic _PID=1 | awk '
        /^\[ *[0-9.]+\] systemd\[1\]: / {
            t=$0; sub(/\].*/,"",t); sub(/^\[ */,"",t); sub(/^\[ *[0-9.]+\] systemd\[1\]: /,"")
            if ($0 ~ /^Starting plymouth-reboot\.service /) { start=t; print "starting=" t }
            if (!start) next
            if (/^Received SIGRTMIN\+20 from PID [0-9]+ \(plymouthd\)/) {sig++; print "signal=" t}
            if (/^Started plymouth-reboot\.service /) print "started=" t
            if (/^Reached target final\.target /) {final=t; print "final=" t}
            if (final) {if (t+0>final+0) late++; next}
            if (sig>=2) {
                n++; bytes+=length($0)
                if (/^(Stopped |Stopping |Stopped target |Started |Starting |Finished |Removed slice |Reached target |Unmounted |Unmounting |Deactivated |Closed )/) { jobs++; chars+=length($0) }
            }
        }
        END {printf "signals=%d after_signal2_before_final=%d bytes=%d job_prefix=%d job_bytes=%d pid1_after_final=%d\n",sig,n,bytes,jobs,chars,late; if (!final || sig!=2) exit 1}'
done
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$before" ]
