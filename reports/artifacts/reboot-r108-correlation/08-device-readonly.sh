#!/bin/sh
echo "### findmnt /"; findmnt -no SOURCE,FSTYPE,OPTIONS / 2>&1 | head -3
echo "### mounts discard"; grep -c discard /proc/mounts 2>/dev/null; grep -o 'discard' /proc/mounts 2>/dev/null | head -2
echo "### fstrim stamp"; ls -la /var/lib/systemd/timers/ 2>&1 | head -20
echo "### timer units"; ls -la /etc/systemd/system/*.timer /usr/lib/systemd/system/fstrim.timer 2>&1 | head -20
echo "### cat fstrim.timer override"; cat /usr/lib/systemd/system/fstrim.timer 2>&1
echo "### journal fstrim any boot"; journalctl --no-pager -u fstrim.service 2>&1 | tail -10
echo "### uptime now"; cat /proc/uptime; date
