#!/bin/bash
# From repo root after building hapticd. Helpers, no devices or real unit starts.
# Never mount host /etc, /sys, /proc, /var, /run or the real /dev in the sandbox.
set -euo pipefail
D=$(realpath "${1:-$(dirname "$0")}")
P=$PWD/distro/packaging/elden-userland
expected=0
exec bwrap --unshare-all --die-with-parent --clearenv --setenv EXPECTED "$expected" --setenv PATH /stub:/usr/bin --setenv LC_ALL C \
  --uid 0 --gid 0 --ro-bind /usr/bin /usr/bin --ro-bind /usr/lib /usr/lib --ro-bind /usr/lib64 /usr/lib64 --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
  --tmpfs /usr/lib/systemd/system --dev /dev --tmpfs /tmp --ro-bind "$P/files" /orig \
  --ro-bind "$P/extra/usr/local/sbin/elden-sensorspd-ready" /input/ready \
  --ro-bind "$P/extra/etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf" /input/condition \
  --ro-bind "$PWD/kernel/wifi-bt/scripts/elden-bt-provision.sh" /input/provision \
  --ro-bind "$P/out/units/systemd/elden-hapticd.service" /usr/lib/systemd/system/elden-hapticd.service \
  --ro-bind "$P/hooks/elden-hapticd.pre" /usr/local/libexec/elden/elden-hapticd.pre \
  --ro-bind "$P/files/etc/conf.d/elden-hapticd" /etc/conf.d/elden-hapticd \
  --ro-bind "$PWD/device/out/hapticd/elden-hapticd" /input/hapticd \
  --ro-bind "$PWD/kernel/build/scripts/check-elden-daily-runtime.sh" /input/runtime \
  --ro-bind "$D/on-device.sh" /input/apply --ro-bind "$D/service" /input/service /bin/sh -eu <<'SH'
cd /tmp
cp /input/* .
mkdir -p /stub /usr/local/sbin /etc/systemd/system/multi-user.target.wants /proc/sys/kernel/random /var/lib/bluetooth
chmod 700 /var/lib/bluetooth
mkdir -p /usr/local/bin /proc/222 /run/elden-haptic/leds/vibrator
chmod 755 /usr/local/bin
echo 0 > /run/elden-haptic/leds/vibrator/activate
ln -s /usr/local/bin/elden-hapticd /proc/222/exe
cp /orig/usr/local/sbin/elden-sensorspd-start /usr/local/sbin/
cp /orig/etc/systemd/system/elden-sensorspd.service /etc/systemd/system/
export prod=test-g0c176e8fd5eb cand=test-g304cfe78173c
export addr=$(printf '00:%02X:%02X:%02X:%02X:%02X' 1 2 3 4 5) other=$(printf '04:%02X:%02X:%02X:%02X:%02X' 11 12 13 14 15)
printf 'test\n%s\n' "$addr" >identity; chmod 600 identity
echo tok >seal; echo boot >/proc/sys/kernel/random/boot_id; echo androidboot.serialno=test >/proc/cmdline
node=/sys/firmware/devicetree/base/soc@0/geniqup@8c0000/serial@898000/bluetooth
mkdir -p "$node" /sys/class/bluetooth/hci0/device
ln -s "$node" /sys/class/bluetooth/hci0/device/of_node
printf 'qcom,wcn7861-bt\0' >"$node/compatible"
for n in 0 6; do
    dir=/sys/devices/system/cpu/cpufreq/policy$n
    mkdir -p "$dir"; echo scmi >"$dir/scaling_driver"
    seq -s ' ' "$n" "$((n == 0 ? 5 : 7))" >"$dir/related_cpus"
done
cat >/stub/mock <<'MOCK'
#!/bin/sh
set -eu
case "${0##*/}" in
sleep) if [ -f /tmp/delay ]; then chmod 660 /dev/fastrpc-adsp; fi
  if [ -f configured ]; then read -r tick </proc/uptime; echo $((tick+1)) >/proc/uptime; fi ;;
uname) echo "${uts:-$prod}" ;;
qbootctl) echo 'Active slot: _b' ;;
systemctl) case "$*" in
  *FragmentPath*) echo /usr/lib/systemd/system/elden-hapticd.service;;
  is-enabled*) echo enabled;; *MainPID*) echo 222;; *SubState*) echo auto-restart;; *ExecMainStatus*) echo 203;;
  '--no-block restart elden-hapticd') test ! -e /usr/local/bin/elden-hapticd; touch /tmp/retried;;
  *' User '*) echo fastrpc;; *NRestarts*) echo 0;; is-active*) echo active;; *DropInPaths*|daemon-reload) :;; *) exit 63;; esac ;;
ps) echo hexagonrpcd-pat; if [ -x /usr/local/bin/elden-hapticd ]; then echo elden-hapticd; fi ;;
journalctl) echo 'sensorspd: ADSP access ready after 2s'; echo 'bt-provision: missing clear; manufacturer address matched; powered' ;;
btmgmt) case "$3" in
  config) echo 'supported options: public-address '; printf 'missing options: '; if [ ! -f configured ]; then printf 'public-address '; fi; echo ;;
  public-addr) [ "$4" = "$addr" ]; echo call >>calls; echo 0 >/proc/uptime; touch configured;; *) exit 63;; esac ;;
bluetoothctl) case "$1" in
  show) if [ "${uts:-}" = "$cand" ]; then
      test -f configured
      read -r tick </proc/uptime
      [ "$tick" -ge "${publish:-0}" ] || exit 1
      a=${shown:-$addr}
    else a=$other; fi
    echo "Controller $a"; echo ' Powered: yes';;
  list) if [ -f listfail ]; then exit 1; fi;; *) exit 63;; esac ;;
*) exit 63;;
esac
MOCK
ln -s /usr/bin/mawk /stub/awk
chmod +x /stub/mock
for f in sleep uname qbootctl systemctl ps journalctl btmgmt bluetoothctl; do ln -s mock /stub/"$f"; done
check() {
    label=$1 expected=$2; shift 2
    rc=0; "$@" >out 2>&1 || rc=$?
    printf '%s\t%s\t%s\n' "$label" "$rc" "$expected"
    if [ "$rc" != "$expected" ]; then cat out >&2; exit 1; fi
}
printf 'case\trc\texpected\n'
check sensor-missing 1 sh ready
ln -s /dev/null /dev/fastrpc-adsp
check sensor-ready 0 sh ready
grep -q 'after 0s' out
# Slave PTY is private to bwrap's devpts. Exercise actual read/write mode checks.
rm /dev/fastrpc-adsp
python3 - <<'PY'
import os, subprocess
master, slave = os.openpty()
os.symlink(os.ttyname(slave), '/dev/fastrpc-adsp')
for delayed, expected in [(False, 255), (True, 0)]:
    os.fchmod(slave, 0)
    if delayed:
        open('delay', 'w').close()
    cp = subprocess.run(['sh', 'ready'], capture_output=True, text=True)
    print('sensor-' + ('delay' if delayed else 'unusable'), cp.returncode, expected, sep='\t')
    assert cp.returncode == expected
    if delayed:
        assert 'after 1s' in cp.stdout
    else:
        assert 'not usable after 90s' in cp.stderr
PY
rm delay /dev/fastrpc-adsp; touch /dev/fastrpc-adsp
check sensor-wrong-type 255 sh ready
chmod 644 service; check bt-private-mode 64 sh provision service
touch "$node/local-bd-address"; check bt-dt 65 sh provision identity; rm "$node/local-bd-address"
mkdir /sys/class/bluetooth/hci4; check bt-extra 65 sh provision identity; rmdir /sys/class/bluetooth/hci4
touch listfail; check bt-list-error 65 sh provision identity; rm listfail
touch configured; check bt-configured 65 sh provision identity; rm configured
test ! -e calls
check bt-missing 0 env uts="$cand" sh provision identity
test "$(wc -l <calls)" = 1
grep -q 'address matched; powered' out
rm configured calls
check bt-second-setup-24s "$EXPECTED" env uts="$cand" publish=24 sh provision identity
test "$(wc -l <calls)" = 1
if [ "$EXPECTED" = 68 ]; then test "$(cat /proc/uptime)" = 19; else test "$(cat /proc/uptime)" = 24; fi
rm configured calls
check bt-never-published 68 env uts="$cand" publish=999 timeout 5 sh provision identity
test "$(wc -l <calls)" = 1
if [ "$EXPECTED" = 68 ]; then test "$(cat /proc/uptime)" = 19; else test "$(cat /proc/uptime)" = 45; fi
rm configured calls
check bt-different-address 68 env uts="$cand" shown="$other" timeout 5 sh provision identity
test "$(wc -l <calls)" = 1
cache=/var/lib/bluetooth/$addr
base=/etc/elden-vk217-window
mkdir "$cache"; check cache-existing 65 sh apply stage boot "$prod" 1; test ! -e "$base"; rmdir "$cache"
h=/usr/local/bin/elden-hapticd
ln -s /tmp/missing "$h"; check haptic-link 78 sh apply stage boot "$prod" 1; rm "$h"
mv hapticd save; touch hapticd; check haptic-sha 78 sh apply stage boot "$prod" 1; mv save hapticd
check stage 0 sh apply stage boot "$prod" 1
[ "$h" -ef "$base/hapticd" ]
mv "$h" "$h.saved"; cp hapticd "$h"; check haptic-foreign 78 sh apply unstage boot "$prod" 1; test -f "$h"; mv "$h.saved" "$h"
check duplicate 65 sh apply stage boot "$prod" 1
check health 0 env uts="$cand" sh apply health boot "$cand" 1
check health-wrong-addr 72 env uts="$cand" shown="$other" sh apply health boot "$cand" 1
echo wrong >seal; check seal 65 sh apply unstage boot "$prod" 1; echo tok >seal
mkdir -p "$cache/$other"; touch "$cache/$other/info"
check paired 75 sh apply unstage boot "$prod" 1
test -f "$cache/$other/info"; rm "$cache/$other/info"; rmdir "$cache/$other"
ln -s /tmp/ready "$cache/settings"; check link 75 sh apply unstage boot "$prod" 1; rm "$cache/settings"
mkdir "$cache/cache"; touch "$cache/cache/$other" "$cache/identity" "$cache/settings"
check unstage 0 sh apply unstage boot "$prod" 1
test ! -e "$cache"; test ! -e "$base"; test -f ready; test ! -e "$h"; test -f retried
check repeat-clean 0 sh apply unstage boot "$prod" 1
SH
