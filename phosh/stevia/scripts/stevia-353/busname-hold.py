#!/usr/bin/env python3
"""Request the private session's sm.puri.OSK0 name and hold it until terminated."""
import sys
import gi
gi.require_version('GLib', '2.0')
from gi.repository import Gio, GLib

conn = Gio.bus_get_sync(Gio.BusType.SESSION, None)
reply = conn.call_sync('org.freedesktop.DBus', '/org/freedesktop/DBus',
                       'org.freedesktop.DBus', 'RequestName',
                       GLib.Variant('(su)', ('sm.puri.OSK0', 2)),
                       None, Gio.DBusCallFlags.NONE, -1, None)
result = reply.unpack()[0]
print(f'owned={result}', flush=True)
if result != 1:
    sys.exit(1)
GLib.MainLoop().run()
