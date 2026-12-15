#!/bin/sh
echo "### NIGHT-AGENTS summary.log"; cat /home/xuqianhui1001/night-agents/logs/summary.log 2>&1
echo "### NIGHT-AGENTS last-status"; cat /home/xuqianhui1001/night-agents/logs/last-status.txt 2>&1
echo "### NIGHT-AGENTS median.log head 40"; head -40 /home/xuqianhui1001/night-agents/logs/median.log 2>&1
echo "### NIGHT-AGENTS target_epoch"; cat /home/xuqianhui1001/night-agents/target_epoch 2>&1
echo "### fstrim service status"; systemctl status fstrim.service --no-pager 2>&1 | head -20
echo "### elden-crash-rotate timer"; cat /etc/systemd/system/elden-crash-rotate.timer 2>&1
echo "### resource-sample timer"; cat /etc/systemd/system/elden-resource-sample.timer 2>&1
echo "### charge-watch service"; cat /etc/systemd/system/charge-watch.service 2>&1
echo "### probe service"; cat /etc/systemd/system/elden-probe.service 2>&1
echo "### powerlog service"; cat /etc/systemd/system/elden-powerlog.service 2>&1
