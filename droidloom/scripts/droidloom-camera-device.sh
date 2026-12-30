#!/bin/sh
# Y700 Linux, POSIX sh. Run from a root-owned staging directory via droidloom-camera.sh.
# Install only for the Phosh user; don't touch the system broker or the shared
# empty-app-ID permission. A changed vendor broker automatically takes precedence.
set -eu
umask 077
cd "$(dirname "$0")"
case "$PWD" in /tmp/elden-camera.????????) ;; *) exit 2 ;; esac
action=${1:?status|enable|disable|verify-restart}
case "$action" in status|enable|disable|verify-restart) ;; *) exit 2 ;; esac
uid=$(ps -eo uid=,comm= | awk '$2=="phosh" {print $1}')
case "$uid" in ''|0|*[!0-9]*) exit 1 ;; esac
home=$(getent passwd "$uid" | cut -d: -f6)
run=/run/user/$uid
as_user() {
    setpriv --reuid="$uid" --regid="$(id -g "$uid")" --init-groups env HOME="$home" \
        XDG_RUNTIME_DIR="$run" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/bus" "$@"
}
usys() { as_user timeout 45 systemctl --user "$@"; }
cell() { timeout 10 adb -s "${CELL_SERIAL:-10.177.0.2:5555}" shell "$@" | tr -d '\r'; }
boot() { cell getprop sys.boot_completed; }
start_id=$(head -1 /proc/sys/kernel/random/boot_id)
service=droidloom-devices.service
vendor=/usr/bin/droidloom-devices
base=8030d9aa9f059caf5882cc82fb70822db3885228bfede3661b3fc9c53cc1115b
patched=4676f1cbc2a8b49daedae102c47833b4765cc4a8d99eacbe54d6991c6b95523e
app=$home/.local/elden-camera-74
drop=$home/.config/systemd/user/$service.d
conf=$drop/70-elden-camera.conf
cam=$home/.config/droidloom/camera-v1.json
store=org.freedesktop.impl.portal.PermissionStore
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
check() { printf '%s  %s\n' "$1" "$2" | sha256sum --status -c -; }
policy() {
    as_user timeout 6 busctl --user call "$store" /org/freedesktop/impl/portal/PermissionStore "$store" Lookup ss devices camera
}
files() {
    for f in "$vendor" "$app/broker" "$app/run" "$conf" "$cam" "$home/.local/share/flatpak/db/devices"; do
        if absent "$f"; then echo "absent=$f"; else
            [ -f "$f" ] && [ ! -L "$f" ] || return 1
            as_user sha256sum "$f" || return 1
        fi
    done
}
status() {
    echo "utc=$(date -u +%FT%TZ) boot_id=$(head -1 /proc/sys/kernel/random/boot_id) uid=$uid"
    printf 'devices/camera='; policy 2>&1 || :
    files
    usys show "$service" -p MainPID -p DropInPaths -p ActiveState -p NRestarts
    pid=$(usys show "$service" -p MainPID --value)
    if [ "$pid" -gt 1 ]; then echo "broker=$(readlink "/proc/$pid/exe")"; fi
    echo "boot_completed=$(boot)"; as_user timeout 12 droidloomctl status | tail -1
    echo "system_failed=$(systemctl --failed --no-legend | wc -l) user_failed=$(usys --failed --no-legend | wc -l)"
    cell dumpsys media.camera | grep -E '^Number of (camera devices|public camera devices)|^    Facing:' > cameras
    head -20 cameras
}
check_cameras() {
    grep -qx 'Number of camera devices: 2' cameras &&
    grep -qx 'Number of public camera devices visible to API1: 2' cameras &&
    grep -qx '    Facing: Back' cameras && grep -qx '    Facing: Front' cameras
}
no_prompt() {
    for bus_name in mobi.phosh.Shell.Portal org.freedesktop.impl.portal.desktop.gtk; do
        tree=$(as_user timeout 6 busctl --user tree --list "$bus_name") || return 1
        case "$tree" in */request/*) echo "Pending request on $bus_name; refusing" >&2; return 1 ;; esac
    done
    echo live_pending_requests=0
}
[ -d "$home" ] && [ -S "$run/bus" ] || exit 1
if [ "$action" = status ]; then status; exit 0; fi
trap 'echo preflight_only=yes' EXIT
status
for dir in "$home/.local" "$home/.config" "$home/.config/droidloom" "$home/.config/systemd" "$home/.config/systemd/user"; do
    [ -d "$dir" ] && [ ! -L "$dir" ] || exit 1
done
printf '%s\n' '{"webcams":true}' > camera.json
printf '%s\n' '[Service]' 'ExecStart=' 'ExecStart=%h/.local/elden-camera-74/run' > unit.conf
# This launcher is user-owned and never runs as root. Fail back to the upstream
# program if either binary changed, e.g. after a Droidloom upgrade.
cat > launcher <<EOF
#!/bin/sh
set -eu
if printf '%s  %s\\n' '$base' '$vendor' '$patched' "\$HOME/.local/elden-camera-74/broker" | sha256sum --status -c -; then
    exec "\$HOME/.local/elden-camera-74/broker"
fi
exec '$vendor'
EOF
managed() {
    [ -d "$app" ] && [ ! -L "$app" ] && [ -d "$drop" ] && [ ! -L "$drop" ] || return 1
    for f in "$cam" "$conf" "$app/run" "$app/broker"; do [ -f "$f" ] && [ ! -L "$f" ] || return 1; done
    cmp -s camera.json "$cam" && cmp -s unit.conf "$conf" && cmp -s launcher "$app/run" && check "$patched" "$app/broker"
}
if absent "$app" && absent "$drop" && absent "$cam"; then
    before=off
elif managed; then
    before=on
else
    echo 'Unmanaged or modified camera files; refusing to overwrite.' >&2; exit 1
fi
if [ "$action" != disable ]; then
    grep -Eq '"release": *74([,}]|$)' /usr/share/droidloom/package.json
    check "$base" "$vendor"
    if [ "$action" = enable ]; then check "$patched" candidate; else [ "$before" = on ]; fi
    [ "$(policy)" = 'a{sas}v 1 "" 1 "yes" y 0' ] || { echo 'No matching desktop grant. Not granting other host applications access.' >&2; exit 1; }
    if [ "$before" = on ]; then
        [ "$(readlink "/proc/$pid/exe")" = "$app/broker" ]; check_cameras
        [ "$(usys show "$service" -p DropInPaths --value)" = "$conf" ]
        if [ "$action" = enable ]; then echo 'already_enabled=yes'; exit 0; fi
    else
        grep -qx 'Number of camera devices: 0' cameras
        [ -z "$(usys show "$service" -p DropInPaths --value)" ]
        [ "$(readlink "/proc/$pid/exe")" = "$vendor" ]
    fi
else
    if [ "$before" = off ]; then echo 'already_disabled=yes'; exit 0; fi
    [ "$(usys show "$service" -p DropInPaths --value)" = "$conf" ]
    cp "$app/broker" candidate; check "$patched" candidate
fi
[ "$(boot)" = 1 ]; [ -z "$(systemctl --failed --no-legend)" ]; [ -z "$(usys --failed --no-legend)" ]
# Avoid disrupting another foreground task, permission dialog or open client.
usys is-active --quiet droidloom.service; systemctl is-active --quiet droidloomd.service
as_user timeout 12 droidloomctl status | grep -F 'Android is ready'
no_prompt
cell dumpsys activity activities | grep -Eq 'topResumedActivity=.* com[.]android[.]droidloom[.]home/' || {
    echo 'Return Android to Droidloom Home before restarting the cell.' >&2; exit 1;
}
cell dumpsys media.camera | grep -A1 '^Active Camera Clients:' | grep -Fxq '[]' || {
    echo 'Camera busy.' >&2; exit 1;
}
echo 'android_home=yes active_camera_clients=0'
cp cameras baseline-cameras
files > baseline
policy > original-policy 2>&1 || :
write_user() {
    # Restoring after a partial removal may encounter an unchanged file.
    if ! absent "$2"; then [ ! -L "$2" ] && cmp "$1" "$2"; return; fi
    # Publish complete files as the desktop user, with no overwrite.
    # shellcheck disable=SC2016  # positional arguments belong to the child sh
    as_user sh -eu -c '
        tmp=$(mktemp "$1.XXXXXXXX")
        cleanup() { rm -f -- "$tmp"; }
        trap cleanup EXIT
        dd bs=1M status=none > "$tmp"
        chmod "$2" "$tmp"
        ln -T -- "$tmp" "$1"
    ' sh "$2" "$3" < "$1" || return 1
    cmp "$1" "$2"
}
ensure_dir() {
    if absent "$1"; then as_user mkdir -m 700 "$1"; else [ -d "$1" ] && [ ! -L "$1" ]; fi
}
install_files() {
    ensure_dir "$app" || return 1
    write_user candidate "$app/broker" 700 || return 1
    write_user launcher "$app/run" 700 || return 1
    ensure_dir "$drop" || return 1
    write_user unit.conf "$conf" 600 || return 1
    write_user camera.json "$cam" 600 || return 1
    managed
}
remove_one() { if ! absent "$2"; then [ ! -L "$2" ] && cmp "$1" "$2" && as_user rm -- "$2"; fi; }
remove_files() {
    remove_one camera.json "$cam" || return 1
    remove_one unit.conf "$conf" || return 1
    remove_one launcher "$app/run" || return 1
    remove_one candidate "$app/broker" || return 1
    for dir in "$drop" "$app"; do if [ -d "$dir" ]; then as_user rmdir "$dir" || return 1; fi; done
}
stop_cell() {
    usys stop droidloom.service || return 1
    timeout 90 systemctl stop droidloomd.service || return 1
    [ "$(usys show "$service" -p MainPID --value)" = 0 ] || return 1
    devices=$(timeout 6 adb devices) || return 1
    if printf '%s\n' "$devices" | awk -v s="${CELL_SERIAL:-10.177.0.2:5555}" '$1==s && $2=="device" {ok=1} END {exit !ok}'; then return 1; fi
    echo 'adb_gone=yes'
}
start_cell() {
    usys daemon-reload || return 1
    timeout 60 systemctl start droidloomd.service || return 1
    usys start droidloom.service || return 1
    deadline=$(( $(date +%s) + 70 ))
    while [ "$(date +%s)" -lt "$deadline" ]; do
        if [ "$(boot 2>/dev/null)" = 1 ] && as_user timeout 8 droidloomctl status | grep -F 'Android is ready'; then
            echo "double_green=yes adb_boot=1 ctl=ready"; return 0
        fi
        sleep 2
    done
    return 1
}
# Audit only method headers, never portal contents. This is a bounded monitor;
# it is not part of the installed service or future Droidloom starts.
monitor=
trace_start() {
    as_user timeout 18 stdbuf -oL dbus-monitor --session --profile \
        "type='method_call',interface='org.freedesktop.portal.Camera'" \
        "type='method_call',interface='org.freedesktop.impl.portal.Access',member='AccessDialog'" > trace &
    monitor=$!
    sleep 1
    grep -q NameAcquired trace
}
trace_check() {
    wait "$monitor" || [ "$?" = 124 ] || return 1
    monitor=
    awk '$1=="mc" && $8=="AccessCamera" {access++; sender=$4}
         $1=="mc" && $8=="OpenPipeWireRemote" && $4==sender {remote++}
         $1=="mc" && $8=="AccessDialog" {dialog++}
         END {printf "AccessCamera=%d OpenPipeWireRemote=%d AccessDialog=%d\n",access,remote,dialog;
              exit !(access==1 && remote==1 && !dialog)}' trace
}
changed=0
recover() {
    trap - EXIT HUP INT TERM
    echo 'Failed; restoring the previous state.' >&2
    if [ -n "$monitor" ]; then wait "$monitor" || :; fi
    if [ "$changed" = 1 ]; then
        stop_cell || exit 2
        if [ "$before" = on ]; then install_files || exit 2; else remove_files || exit 2; fi
    fi
    start_cell || exit 2
    files > after; cmp baseline after || exit 2
    sleep 4; status; cmp baseline-cameras cameras || exit 2
    echo rollback=PASS; exit 1
}
trap recover EXIT
trap 'exit 1' HUP INT TERM
old_pid=$pid
stop_cell
case "$action" in
    enable) changed=1; install_files; trace_start ;;
    disable) changed=1; remove_files ;;
    verify-restart) trace_start ;;
esac
since=$(date +%s)
start_cell
sleep 7
status
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$start_id" ]
[ -z "$(systemctl --failed --no-legend)" ]; [ -z "$(usys --failed --no-legend)" ]
[ "$(usys show "$service" -p NRestarts --value)" = 0 ]
policy > after-policy 2>&1 || :; cmp original-policy after-policy
[ "$pid" -gt 1 ] && [ "$pid" != "$old_pid" ] || exit 1
if [ "$action" = verify-restart ]; then
    files > after; cmp baseline after; echo 'files_unchanged=yes'
fi
if [ "$action" != disable ]; then
    managed; [ "$(readlink "/proc/$pid/exe")" = "$app/broker" ]
    check_cameras; trace_check; no_prompt
    tr '\0' '\n' < "/proc/$pid/environ" | grep -Fx "DBUS_SESSION_BUS_ADDRESS=unix:path=$run/bus"
    as_user journalctl --user -u "$service" -u xdg-desktop-portal --since "@$since" -o cat --no-pager > journal
    if grep -Ei 'UnknownMethod|no webcams|not granted|no PipeWire remote' journal; then exit 1; fi
    echo 'portal_errors=0'
else
    [ "$(readlink "/proc/$pid/exe")" = "$vendor" ]; absent "$cam"; absent "$app"; absent "$drop"
    if check "$base" "$vendor"; then grep -qx 'Number of camera devices: 0' cameras; fi
fi
trap - EXIT INT TERM HUP
echo "action=$action readback=PASS policy_unchanged=yes"
