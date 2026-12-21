#!/bin/sh
# read-only device snapshot (r108 lane A)
set -u
echo "### HOSTNAME/DATE"; date -u; date
echo "### UNAME"; uname -a
echo "### BOOT_ID"; cat /proc/sys/kernel/random/boot_id
echo "### BTIME"; grep btime /proc/stat
echo "### UPTIME"; cat /proc/uptime
echo "### LIST-BOOTS"; journalctl --list-boots --no-pager 2>&1
echo "### POWERLOG tail 40"; tail -40 /root/powerlog.txt
echo "### POWERLOG CLEAN-STOP count"; grep -c '^CLEAN-STOP' /root/powerlog.txt
echo "### POWERLOG last 5 CLEAN-STOP"; grep '^CLEAN-STOP' /root/powerlog.txt | tail -5
echo "### PSTORE DIR"; ls -la /var/log/pstore/ 2>&1 | tail -30
echo "### ELDEN-ABL DIR"; ls -la /var/log/elden-abl/ 2>&1 | tail -30
echo "### PROBE tail 30"; tail -30 /var/log/elden-probe/probe.log
echo "### PROBE wc"; wc -l /var/log/elden-probe/probe.log
echo "### POWER SUPPLY"; for d in /sys/class/power_supply/*; do echo "-- $d"; for f in online status present capacity voltage_now current_now type; do [ -f "$d/$f" ] && printf '%s=%s\n' "$f" "$(cat "$d/$f" 2>/dev/null)"; done; done
echo "### TIMEDATECTL"; timedatectl 2>&1
echo "### FAILED UNITS"; systemctl --failed --no-pager 2>&1 | head
echo "### UPTIME -s"; uptime -s
