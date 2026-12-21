#!/bin/sh
echo "### BOOT_ID"; cat /proc/sys/kernel/random/boot_id; grep btime /proc/stat; cat /proc/uptime
echo "### CLEAN-STOP tail 6"; grep '^CLEAN-STOP' /root/powerlog.txt | tail -6
echo "### c298aa27 CLEAN-STOP count"; grep -c 'c298aa27-9ff3-4fb8-9177-b9b0c7ccf45e' /root/powerlog.txt
echo "### PSTORE tail 6"; ls -la /var/log/pstore/ | tail -6
echo "### ELDEN-ABL tail 4"; ls -la /var/log/elden-abl/ | tail -4
echo "### JOURNAL boot 0 first 2 + unclean"; journalctl -b 0 --no-pager -o short-iso 2>&1 | head -2; journalctl -b 0 --no-pager 2>&1 | grep -c 'corrupted or uncleanly'
echo "### FAILED"; systemctl --failed --no-pager 2>&1 | head -5
echo "### HB unit"; systemctl is-active elden-hb.service 2>&1; ls -la /etc/systemd/system/elden-hb.service 2>&1
