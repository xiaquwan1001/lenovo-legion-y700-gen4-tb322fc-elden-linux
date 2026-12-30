#!/bin/sh
# Run as a test client only. Never call ClaimProximity on the live iio service:
# the firmware may not answer; the normal ssccli timer starts *after* open_sync.
# Use a disposable, root-only cwd, a hard deadline and the verified preinstall backup.
set -eu
umask 077
cd "$(dirname "$0")"
case "$PWD" in /tmp/ssc-ppoll.*) ;; *) exit 2 ;; esac
old=${1:?preinstall backup path}
active=/usr/lib/aarch64-linux-gnu/libssc.so.2
check() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
command -v strace; command -v ssccli
check c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9 "$old"
check 2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0 "$active"
export LC_ALL=C
pid=$(systemctl show iio-sensor-proxy -p MainPID --value)
relay=$(systemctl show ssc-udp-relay -p MainPID --value)
[ "$pid" -gt 1 ] && [ "$relay" -gt 1 ] || exit 1
# The always-on relay also uses ssccli. Never stop it or treat its clients as ours.
clients() { ps -eo comm=,pid=,ppid= | awk '$1=="ssccli" {print $2,$3}' | sort; }
clients > before
awk -v p="$relay" '$2!=p {exit 1}' before
printf 'iio_pid_before=%s relay_pid_before=%s boot_id=%s\n' "$pid" "$relay" "$(head -1 /proc/sys/kernel/random/boot_id)"
awk '{print "resident_client=" $1 " parent=" $2}' before
mkdir stock pathb
ln -s "$old" stock/libssc.so.2
ln -s "$active" pathb/libssc.so.2
for arm in stock pathb pathb stock; do
    echo "=== arm=$arm utc=$(date -u +%FT%TZ)"
    lib=$PWD/$arm
    LD_LIBRARY_PATH=$lib ldd "$(command -v ssccli)" | grep -F "$lib/libssc.so.2"
    rc=0
    # -o keeps the summary separate from the client's own diagnostics. Trace only
    # the disposable process tree, never attach to iio-sensor-proxy or the relay.
    strace -f -c -o count.log -e trace=ppoll timeout -k 1 3 env LD_LIBRARY_PATH="$lib" ssccli --sensor proximity --timeout 1 > cli.log 2>&1 || rc=$?
    echo "cli_rc=$rc lines=$(wc -l < cli.log)"
    grep -E 'syscall|ppoll|total|error|failed' count.log || :
    head -c 240 cli.log; echo
    [ "$rc" = 124 ] || [ "$rc" = 0 ] || exit "$rc"
    awk '$NF=="ppoll" {print "ppoll_calls=" $4; seen=1} END {exit !seen}' count.log
    sleep 1
    clients > after; cmp before after
done
systemctl show iio-sensor-proxy ssc-udp-relay -p ActiveState -p NRestarts -p MainPID
[ "$(systemctl show iio-sensor-proxy -p MainPID --value)" = "$pid" ]
[ "$(systemctl show ssc-udp-relay -p MainPID --value)" = "$relay" ]
systemctl is-active --quiet iio-sensor-proxy
systemctl is-active --quiet ssc-udp-relay
echo "client_clean=yes resident_clients_unchanged=$(wc -l < before)"
