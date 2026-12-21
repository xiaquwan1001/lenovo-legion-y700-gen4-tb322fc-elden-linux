#!/bin/sh
echo "### charge-watch.sh"; cat /usr/local/sbin/charge-watch.sh 2>&1 | head -100
echo "### charge-watch conf"; cat /etc/conf.d/charge-watch 2>&1
echo "### charge-watch log"; ls -la /var/log/charge-watch.log; wc -c /var/log/charge-watch.log 2>&1
echo "### charge-ctl usage"; ls -la /usr/local/sbin/charge-ctl* 2>&1
echo "### unit state charge-watch"; systemctl is-active charge-watch.service 2>&1; systemctl show charge-watch.service -p ActiveEnterTimestamp -p NRestarts 2>&1
echo "### journal charge-watch boot 0 (last 20)"; journalctl -b 0 -u charge-watch.service --no-pager -n 20 2>&1
