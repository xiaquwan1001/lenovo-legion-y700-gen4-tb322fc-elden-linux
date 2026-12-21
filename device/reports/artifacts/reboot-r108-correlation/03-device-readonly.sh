#!/bin/sh
echo "### TIMERS"; systemctl list-timers --all --no-pager 2>&1 | head -30
echo "### CRON D"; ls -la /etc/cron.d /etc/cron.daily /etc/cron.hourly 2>&1
echo "### NIGHT-AGENTS SCRIPT"; ls -la /home/xuqianhui1001/bin/night-agents.sh 2>&1; cat /home/xuqianhui1001/bin/night-agents.sh 2>&1 | head -80
echo "### NIGHT-AGENTS UNIT"; cat /etc/systemd/system/night-agents.service /etc/systemd/system/night-agents.timer 2>&1
echo "### NIGHT-AGENTS LOGS"; ls -la /home/xuqianhui1001/night-agents/ /home/xuqianhui1001/night-agents/logs 2>&1 | head -40
echo "### USER TIMERS"; su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user list-timers --all --no-pager' 2>&1 | head -20
echo "### JOURNAL HEADER EARLIEST"; journalctl --header 2>/dev/null | grep -E 'File path|Timestamp' | head -8
echo "### PROBE around 12-12 00:50-01:35"; awk '$1=="2026-12-12" && $2 >= "00:50" && $2 <= "01:35"' /var/log/elden-probe/probe.log | awk 'NR%3==1' | head -40
echo "### UNIT FILES extra (charge-watch etc)"; ls -la /etc/systemd/system/*.service /etc/systemd/system/*.timer 2>/dev/null | head -50
echo "### TIMER last/next for any night schedule"; systemctl list-timers --all --no-pager 2>&1 | grep -iE 'night|charge|probe|powerlog|abl-dump|pstore|kdump'
