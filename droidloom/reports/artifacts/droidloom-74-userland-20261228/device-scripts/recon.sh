#!/bin/sh
# recon.sh — read-only userland recon for t-20261228-9c2fc8 (no writes)
echo "== utc =="; date -u +%Y-%m-%dT%H:%M:%SZ
echo "== boot_id =="; cat /proc/sys/kernel/random/boot_id
echo "== uname =="; uname -a
echo "== release =="; grep -o '"release": [0-9]*' /usr/share/droidloom/package.json
echo "== failed-units =="; systemctl --failed --no-legend
echo "== failed-count =="; systemctl --failed --no-legend | wc -l
echo "== droidloomctl-status =="; timeout -k 25 30 droidloomctl status
echo "== procs =="; ps -eo user,pid,comm | grep -E 'droidloom|[w]ayland|[p]hoc'
echo "== getent 1001 =="; getent passwd 1001 2>&1
echo "== run/user =="; ls -l /run/user 2>&1
echo "== home dirs =="; ls -l /home 2>&1
echo "== camera config root =="; ls -la /root/.config/droidloom/ 2>&1
echo "== camera config home =="; for d in /home/*/.config/droidloom; do echo "-- $d"; ls -la "$d" 2>&1; done
echo "== camera-v1.json search =="; find /root/.config /home -maxdepth 4 -name 'camera-v1.json' 2>/dev/null || true
echo "== camera count =="; adb -s 10.177.0.2:5555 shell dumpsys media.camera | grep "Number of camera devices"
echo "== sensors =="; adb -s 10.177.0.2:5555 shell dumpsys sensorservice | head -3
echo "== portal pkgs =="; dpkg-query -W 'xdg-desktop-portal*' 2>&1
echo "== portal files =="; ls -l /usr/share/xdg-desktop-portal/portals/ 2>&1; ls -l /usr/libexec/xdg-desktop-portal* 2>&1; ls -l /usr/lib/xdg-desktop-portal* 2>&1
echo "== portal procs =="; ps -eo user,pid,args | grep -E '[x]dg-desktop-portal|[p]ipewire' || true
echo "== wayland strings camera =="; strings /usr/bin/droidloom-wayland | grep -E 'camera-v1|webcams' | head -10
echo "== audio tools =="; for c in pw-record pw-play pactl wpctl pipewire wireplumber; do printf '%s: ' "$c"; command -v "$c" || echo MISSING; done
echo "== audio sinks (1001) =="; U=$(getent passwd 1001 | cut -d: -f1); echo "user=$U"; runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 pactl list short sinks 2>&1
echo "== audio sink details (1001) =="; runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 pactl list sinks 2>&1 | grep -E 'Sink #|Name:|State:|Mute:|Volume:|Description:' | head -40
echo "== audio wpctl (1001) =="; runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 wpctl status 2>&1 | head -40
echo "== tmp existing =="; ls -ld /tmp/droidloom-74-review /tmp/droidloom-74 2>&1
echo "== tmp files count =="; ls /tmp | wc -l
