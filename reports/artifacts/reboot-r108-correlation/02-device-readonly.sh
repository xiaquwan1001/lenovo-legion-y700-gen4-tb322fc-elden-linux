#!/bin/sh
echo "### LOG DIR"; ls -la /var/log/ | head -60
echo "### DMESG FILES"; ls -la /var/log/dmesg* 2>&1 | head -40
echo "### PSTORE 12-15-000003 power/usb lines"; grep -aiE 'ucsi|typec|vbus|dwc3|input_current|charge-icl|chg=|usb' /var/log/pstore/20261215-000003-console-pstore_blk-0 | tail -40
echo "### PSTORE 12-15-000003 tail 15"; tail -15 /var/log/pstore/20261215-000003-console-pstore_blk-0
echo "### PSTORE 12-15-093912 power/usb lines tail"; grep -aiE 'ucsi|typec|vbus|dwc3|input_current|charge-icl|chg=' /var/log/pstore/20261215-093912-console-pstore_blk-0 | tail -20
echo "### PSTORE 12-15-093912 head 5"; head -5 /var/log/pstore/20261215-093912-console-pstore_blk-0
echo "### PSTORE 12-15-093912 tail 5"; tail -5 /var/log/pstore/20261215-093912-console-pstore_blk-0
echo "### PROBE BOOT BOUNDARIES"; awk '/^[0-9][0-9][0-9][0-9]-/{u=$3; sub("up=","",u); u=u+0; if (prev>0 && u<prev-30) printf "prev=%s | next=%s\n", prevline, $0; prev=u; prevline=$0}' /var/log/elden-probe/probe.log | head -60
echo "### PROBE head 3"; head -3 /var/log/elden-probe/probe.log
echo "### JOURNAL BOOT 0 last 3"; journalctl -b 0 -n 3 --no-pager -o short-iso 2>&1
echo "### JOURNAL BOOT 0 unclean"; journalctl -b 0 --no-pager 2>&1 | grep -c 'corrupted or uncleanly'
echo "### CRASH DIR"; ls -la /var/crash 2>&1 | tail -10
echo "### POWERLOG 12-14..12-15 CLEAN"; grep '^CLEAN-STOP 2026-12-1[45]' /root/powerlog.txt
