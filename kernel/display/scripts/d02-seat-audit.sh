#!/bin/sh
# Read-only production inventory, not a D02 launcher. Run as a whole file under
# the device lease, after who and a same-boot Off/4 snapshot. Never wake the seat.
set -eu
[ "$#" = 2 ] && [ "$(id -u)" = 0 ] || exit 64
uts=$1 boot=$2
cd /
identity() {
	# shellcheck disable=SC2009 # pgrep -x has false negatives on the target
	[ "$(uname -r)" = "$uts" ] && [ "$(cat /proc/sys/kernel/random/boot_id)" = "$boot" ] &&
		grep -azqx 'lenovo,elden' /proc/device-tree/compatible &&
		[ "$(cat /sys/class/drm/card0-DSI-1/status)" = connected ] &&
		[ "$(cat /sys/class/drm/card0-DSI-1/dpms)" = Off ] &&
		[ "$(cat /sys/class/backlight/aw99706-backlight/bl_power)" = 4 ] &&
		[ "$(ps -eo comm | grep -cx phoc)" = 1 ] || return 65
	ps -eo pid=,uid=,gid=,comm= | awk '$4=="phoc" { print $1, $2, $3 }'
}
seat=$(identity) || exit 65
# shellcheck disable=SC2086 # exactly three numeric process fields
set -- $seat
[ "$#" = 3 ] && [ "$1" -gt 0 ] && [ "$2" -gt 0 ] && [ "$3" -gt 0 ] || exit 65
runtime=/run/user/$2
# Match the controller's supplementary groups. No display, input, user home,
# bytecode cache or service activation. Only this unprivileged process uses Gio.
timeout -k 1 10 setpriv --reuid="$2" --regid="$3" --clear-groups env -i \
	PATH=/usr/bin:/bin LANG=C.UTF-8 HOME=/nonexistent XDG_RUNTIME_DIR="$runtime" \
	DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus" WAYLAND_DISPLAY=/dev/null \
	GDK_BACKEND=wayland GSETTINGS_BACKEND=memory GTK_A11Y=none GIO_USE_VFS=local \
	/usr/bin/python3 -IBu - "$@" <<'PY'
import os
from pathlib import Path
import re
import stat
import sys


def require(ok, why):
    if not ok:
        raise SystemExit(why)


pid, uid, gid = map(int, sys.argv[1:])
require(os.getresuid() == (uid,) * 3 and os.getresgid() == (gid,) * 3 and not os.getgroups(), 'credentials')
run = Path(os.environ['XDG_RUNTIME_DIR'])


def snapshot():
    proc = Path(f'/proc/{pid}/stat').read_text().split()
    require(proc[1] == '(phoc)' and run.resolve() == run, 'phoc or runtime')
    result = [proc[21]]
    for node in (run, run / 'bus', run / 'wayland-0'):
        info = node.lstat()
        if node == run:
            kind = info.st_mode == (stat.S_IFDIR | 0o700)
        else:
            kind = stat.S_ISSOCK(info.st_mode)
        require(kind and info.st_uid == uid, 'desktop endpoint')
        result.append((info.st_dev, info.st_ino))
    return result


initial = snapshot()
print('PHOC uid=%d gid=%d groups=0 runtime=0700 sockets=2 python=%s' % (uid, gid, sys.version.split()[0]))
import gi

gi.disable_legacy_autoinit()
from gi.repository import Gio, GLib

bus = Gio.bus_get_sync(Gio.BusType.SESSION)
DBUS = 'org.freedesktop.DBus'
SM, SS, OSK = 'org.gnome.SessionManager', 'org.gnome.ScreenSaver', 'sm.puri.OSK0'


def call(dest, iface, method, result, sig='()', args=(), *, path=None):
    path = '/' + (path or iface).replace('.', '/')
    return bus.call_sync(dest, path, iface, method, GLib.Variant(sig, args), GLib.VariantType.new(result),
                         Gio.DBusCallFlags.NO_AUTO_START, 500, None).unpack()[0]


def owners():
    result = {}
    for name in (SM, SS, OSK):
        peer = call(DBUS, DBUS, 'GetNameOwner', '(s)', '(s)', (name,))
        require(re.fullmatch(r':[0-9]+\.[0-9]+', peer), 'not unique')
        require(call(DBUS, DBUS, 'GetConnectionUnixUser', '(u)', '(s)', (peer,)) == uid, 'service uid')
        result[name] = peer
    return result


peers = owners()
print('BUS owners=3 uid=phoc')
active = call(peers[SS], SS, 'GetActive', '(b)')
require(active is True, 'not blank')
visible = call(peers[OSK], 'org.freedesktop.DBus.Properties', 'Get', '(v)', '(ss)', (OSK, 'Visible'), path=OSK)
require(visible is False, 'visible OSK')
print('SCREEN active=true visible=false')
for lib, version in [('Gtk', '4.0'), ('GdkWayland', '4.0'), ('GLibUnix', '2.0')]:
    gi.require_version(lib, version)
from gi.repository import GdkWayland, GLibUnix, Gtk

require(not Gtk.is_initialized() and all(map(callable, (GdkWayland.WaylandDisplay, GLibUnix.signal_add,
        Gtk.Entry.set_enable_undo, Gtk.Window.is_fullscreen))) and Gtk.InputHints.PRIVATE, 'GTK API')
print('IMPORT gi=%s gtk=%d.%d.%d initialized=0' % (gi.__version__, Gtk.get_major_version(),
                                                  Gtk.get_minor_version(), Gtk.get_micro_version()))
idle = call(peers[SM], SM, 'IsInhibited', '(b)', '(u)', (8,))
require(type(idle) is bool, 'idle reply')
print('IDLE inhibited=%d' % idle)
require(owners() == peers and snapshot() == initial, 'seat drift')
PY
[ "$(identity)" = "$seat" ] || exit 65
printf '%s\n' 'PRODUCTION_ONLY stable=1 Off/4'
