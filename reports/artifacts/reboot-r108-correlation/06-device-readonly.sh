#!/bin/sh
echo "### CRASH META"; for f in /var/crash/kdump-19700129T003925Z.meta /var/crash/.init-19700129T003925Z.log; do echo "-- $f"; cat "$f" 2>&1; echo; done
echo "### CRASH ls"; ls -la /var/crash 2>&1
echo "### journal boot 0 kdump"; journalctl -b 0 -u kdump-load.service --no-pager -n 5 2>&1
echo "### journal boot 0 last pstore-catch"; journalctl -b 0 -u pstore-catch --no-pager -n 5 2>&1 | tail -8
echo "### abldump last boot meta"; cat /var/log/elden-abl/1797298742-c298aa27.meta 2>&1
echo "### uptime/bootid recheck"; cat /proc/sys/kernel/random/boot_id; grep btime /proc/stat; cat /proc/uptime
echo "### journal boot 0 first entry + tail time"; journalctl -b 0 -n 1 --no-pager -o short-iso 2>&1
