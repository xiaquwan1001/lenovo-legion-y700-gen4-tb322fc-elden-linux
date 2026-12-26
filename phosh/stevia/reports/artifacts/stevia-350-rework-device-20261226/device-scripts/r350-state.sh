#!/bin/sh
# r350-state.sh <tag> — 设备状态快照（POSIX sh，设备侧 /tmp 运行）
tag=${1:-snap}
U=xuqianhui1001
UDIR=/run/user/1001
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
w=$(runu wlr-randr 2>/dev/null | sed -n 's/.*Transform: //p' | tr '\n' ',')
s=$(runu wlr-randr 2>/dev/null | sed -n 's/.*Scale: //p' | tr '\n' ',')
m=$(runu wlr-randr 2>/dev/null | grep -E 'px.*current' | head -1 | sed 's/^ *//')
echo "tag=$tag"
echo "date=$(date '+%F %T %z')"
echo "kernel=$(uname -r)"
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "uptime=$(cut -d' ' -f1 /proc/uptime)"
echo "sha_stevia=$(sha256sum /usr/bin/phosh-osk-stevia 2>/dev/null | cut -d' ' -f1)"
echo "size_stevia=$(stat -c%s /usr/bin/phosh-osk-stevia 2>/dev/null)"
echo "sha_stevia_dpkgdist=$(sha256sum /usr/bin/phosh-osk-stevia.dpkg-dist 2>/dev/null | cut -d' ' -f1 || echo absent)"
echo "divert_stevia=$(dpkg-divert --list 2>/dev/null | grep stevia | tr '\n' '|')"
echo "hold_stevia=$(apt-mark showhold 2>/dev/null | grep -cx phosh-osk-stevia)"
echo "hold_all=$(apt-mark showhold 2>/dev/null | tr '\n' ',')"
echo "sha_phoc=$(sha256sum /usr/bin/phoc 2>/dev/null | cut -d' ' -f1)"
echo "failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
echo "failed_list=$(systemctl --failed --no-legend 2>/dev/null | tr '\n' '|')"
echo "osk_active=$(systemctl --user -M $U@.host is-active mobi.phosh.OSK 2>/dev/null)"
echo "osk_mainpid=$(systemctl --user -M $U@.host show -p MainPID --value mobi.phosh.OSK 2>/dev/null)"
echo "greetd=$(systemctl is-active greetd 2>/dev/null)"
echo "phoc=$(ps -eo comm | grep -cx phoc)"
echo "stevia=$(ps -eo comm | grep -cx phosh-osk-stevi)"
echo "stevia_ps=$(ps -eo pid=,comm= | awk '$2=="phosh-osk-stevi"{printf "%s:%s,",$1,$2}')"
echo "transform=$w"
echo "scale=$s"
echo "mode=$m"
echo "input_sources=$(runu gsettings get org.gnome.desktop.input-sources sources 2>/dev/null)"
echo "osk_features=$(runu gsettings get mobi.phosh.osk osk-features 2>/dev/null)"
echo "toplevels=$(runu wlrctl toplevel list 2>/dev/null | tr '\n' '|')"
echo "targets=$(ps -eo pid=,args= | grep '[e]lden-osk-flow-target' | tr '\n' '|')"
echo "uinput_touch=$(ls -l /usr/local/bin/uinput-touch 2>/dev/null || echo absent)"
echo "flow_target=$(ls -l /usr/local/bin/elden-osk-flow-target 2>/dev/null || echo absent)"
echo "journal_crit=$(runu journalctl --user -u mobi.phosh.OSK --since '-2 min' --no-pager 2>/dev/null | grep -ci 'critical')"
echo "journal_asrt=$(runu journalctl --user -u mobi.phosh.OSK --since '-2 min' --no-pager 2>/dev/null | grep -ci 'assertion')"
