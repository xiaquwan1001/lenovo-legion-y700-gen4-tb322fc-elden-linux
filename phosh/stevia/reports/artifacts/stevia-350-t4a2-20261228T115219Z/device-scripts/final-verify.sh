#!/bin/sh
# final-verify.sh — kill any lingering fixture target + print final clean state
for p in $(ps -eo pid=,args= | grep '[e]lden-osk-flow-target' | awk '{print $1}'); do
	kill -KILL "$p" 2>/dev/null || true
done
sleep 0.3
echo "targets=$(ps -eo pid=,args= | grep '[e]lden-osk-flow-target' | tr '\n' '|')"
echo "tmp_stevia=$(ls -d /tmp/stevia-* /tmp/fixture-* /tmp/elden-osk-flow* /tmp/r350-* /tmp/tcal-* /tmp/atspi-probe* 2>/dev/null | tr '\n' ',')"
echo "toplevels=$(runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlrctl toplevel list | tr '\n' '|')"
echo "sha_stevia=$(sha256sum /usr/bin/phosh-osk-stevia | cut -c1-64)"
echo "sha_uinput=$(sha256sum /usr/local/bin/uinput-touch | cut -c1-64)"
echo "osk_mainpid=$(systemctl --user -M xuqianhui1001@.host show -p MainPID --value mobi.phosh.OSK)"
echo "stevia_ps=$(ps -eo comm | grep -cx phosh-osk-stevi)"
rm -f /tmp/final-verify.sh
