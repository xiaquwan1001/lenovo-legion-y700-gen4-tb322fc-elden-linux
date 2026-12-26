#!/bin/sh
# d2-probe.sh — read-only device probe (POSIX sh, run on device from /tmp)
# usage: sh /tmp/d2-probe.sh <tag>
tag=${1:-probe}
echo "== tag=$tag date=$(date '+%F %T') kernel=$(uname -r) uptime=$(cut -d' ' -f1 /proc/uptime)"
echo "== phoc"
echo "sha_phoc=$(sha256sum /usr/bin/phoc | cut -d' ' -f1)"
echo "size_phoc=$(stat -c%s /usr/bin/phoc)"
echo "sha_dpkgdist=$(sha256sum /usr/bin/phoc.dpkg-dist 2>/dev/null | cut -d' ' -f1 || echo absent)"
echo "divert_phoc=$(dpkg-divert --list 2>/dev/null | grep -c phoc)"
echo "hold_all=$(apt-mark showhold 2>/dev/null | tr '\n' ',')"
echo "opt059=$(ls -d /opt/elden-phoc-059 2>/dev/null || echo absent)"
echo "gschema_sha=$(sha256sum /usr/share/glib-2.0/schemas/mobi.phosh.phoc.gschema.xml | cut -d' ' -f1)"
echo "gschema_compiled_sha=$(sha256sum /usr/share/glib-2.0/schemas/gschemas.compiled | cut -d' ' -f1)"
echo "session_user_sha=$(sha256sum /usr/local/sbin/elden-session-user 2>/dev/null | cut -d' ' -f1)"
echo "== services/processes"
echo "greetd=$(systemctl is-active greetd 2>/dev/null)"
echo "failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
for n in phoc phosh foot squeekboard stevia wvkbd; do
  printf 'proc_%s=%s\n' "$n" "$(ps -eo comm | grep -cx "$n")"
done
echo "== ps all (comm,pid) filtered"
ps -eo pid,comm | grep -E 'phoc|phosh|foot|osk|stevia|squeek|wvkbd|gjs' | tr '\n' ' '; echo
echo "== journal counters (this boot, _COMM=phoc)"
J='journalctl -b --no-pager _COMM=phoc'
echo "to=$(journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -c 'Timeout (3000ms)')"
echo "asrt=$(journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -ci assertion)"
echo "crit=$(journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -ci critical)"
echo "boots=$(journalctl --list-boots --no-pager 2>/dev/null | wc -l | tr -d ' ')"
echo "== boot/prio (first/last 3 boots)"
journalctl --list-boots --no-pager 2>/dev/null | tail -3
echo "== packages"
dpkg -l 2>/dev/null | grep -iE 'phosh|phoc|stevia|squeek|wvkbd' | awk '{print $2, $3}'
echo "== session user script tail"
tail -4 /usr/local/sbin/elden-session-user 2>/dev/null
echo "== transform"
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus wlr-randr 2>/dev/null | grep -E 'DSI-1|Transform|Scale|1904|3040'
echo "== /tmp leftovers"
ls -d /tmp/r126* /tmp/d2* /root/r126* /root/d2* 2>&1 | head -20
echo "== end"
