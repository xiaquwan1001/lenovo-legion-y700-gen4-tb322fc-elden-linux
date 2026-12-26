#!/bin/sh
# d2-probe2.sh — read-only: process tree, env of stevia, osk surface owner
echo "== process tree (phoc/phosh/stevia/foot)"
ps -eo pid,ppid,comm,args | grep -E 'phoc|phosh|stevia|foot' | grep -v grep | cut -c1-160
echo "== stevia pid + environ"
p=$(ps -eo pid,comm | awk '$2 ~ /phosh-osk-stevi/ {print $1}' | head -1)
echo "stevia_pid=$p"
if [ -n "$p" ]; then
  tr '\0' '\n' < /proc/$p/environ | grep -E 'WAYLAND|XDG|G_MESSAGES|DBUS|GTK|GDK' | sort
  echo "cmdline=$(tr '\0' ' ' < /proc/$p/cmdline)"
fi
echo "== phosh pid environ"
q=$(ps -eo pid,comm | awk '$2 == "phosh" {print $1}' | head -1)
echo "phosh_pid=$q cmdline=$(tr '\0' ' ' < /proc/$q/cmdline 2>/dev/null)"
tr '\0' '\n' < /proc/$q/environ 2>/dev/null | grep -E 'WAYLAND|XDG|G_MESSAGES|DBUS' | sort
echo "== phoc cmdline"
r=$(ps -eo pid,comm | awk '$2 == "phoc" {print $1}' | head -1)
echo "phoc_pid=$r cmdline=$(tr '\0' ' ' < /proc/$r/cmdline 2>/dev/null)"
tr '\0' '\n' < /proc/$r/environ 2>/dev/null | grep -E 'WAYLAND|XDG|G_MESSAGES|DBUS|WLR' | sort
echo "== which stevia binary / debug symbols"
command -v phosh-osk-stevia; ls -l /usr/bin/phosh-osk-stevi* 2>/dev/null
echo "== journal: phoc debug domains currently enabled?"
journalctl -b --no-pager _COMM=phoc 2>/dev/null | tail -5
echo "== end"
