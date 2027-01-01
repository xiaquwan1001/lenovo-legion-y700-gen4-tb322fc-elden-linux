#!/usr/bin/env python3
"""Private bus + real GI, no system session, Wayland server, or hardware."""
import ctypes
import os
from pathlib import Path
import select
import socket
import subprocess as sp
import sys
import time

AUDIT = Path(__file__).with_name('d02-seat-audit.sh')
SM, SS, OSK = 'org.gnome.SessionManager', 'org.gnome.ScreenSaver', 'sm.puri.OSK0'
BUS = 'org.freedesktop.DBus'


def service():
    from gi.repository import Gio, GLib
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    xml = Gio.DBusNodeInfo.new_for_xml(f'''<node>
    <interface name="{SM}"><method name="IsInhibited"><arg type="u" direction="in"/>
    <arg type="b" direction="out"/></method></interface>
    <interface name="{SS}"><method name="GetActive"><arg type="b" direction="out"/></method></interface>
    <interface name="{OSK}"><property name="Visible" type="b" access="read"/></interface></node>''')

    def record(name):
        with open('calls', 'a') as out:
            print(name, file=out)
        return Path('case').read_text()

    def method(conn, sender, path, iface, name, args, reply):
        case = record(name)
        if name == 'IsInhibited':
            assert args.unpack() == (8,)
            if case == 'drop':
                bus.call_sync(BUS, '/org/freedesktop/DBus', BUS, 'ReleaseName', GLib.Variant('(s)', (SS,)),
                              GLib.VariantType.new('(u)'), Gio.DBusCallFlags.NONE, 500, None)
            if case == 'swap':
                Path('wayland-0').unlink()
                with socket.socket(socket.AF_UNIX) as replacement:
                    replacement.bind('wayland-0')
            if case == 'no-idle':
                reply.return_dbus_error('io.elden.NoIdle', 'injected')
                return
            if case == 'observer':
                value = Path('calls').read_text().split().count(name) in (2, 3)
            else:
                value = case == 'busy'
        else:
            assert name == 'GetActive'
            value = case not in ('lit', 'observer')
        reply.return_value(GLib.Variant('(b)', (value,)))

    def prop(conn, sender, path, iface, name):
        assert name == 'Visible'
        return GLib.Variant('b', record(name) == 'visible')

    register = getattr(bus, 'register_object_with_closures2', bus.register_object)
    for iface in xml.interfaces:
        register('/' + iface.name.replace('.', '/'), iface, method, prop)
        assert bus.call_sync(BUS, '/org/freedesktop/DBus', BUS, 'RequestName',
                             GLib.Variant('(su)', (iface.name, 4)), GLib.VariantType.new('(u)'),
                             Gio.DBusCallFlags.NONE, 500, None).unpack() == (1,)
    print('ready', flush=True)
    GLib.MainLoop().run()


def observer():
    # Real H09 observer, independent connection. There is no compositor: count
    # any attempt to connect, even if GTK then tolerates failed initialization.
    Path('case').write_text('observer')
    Path('calls').write_text('')
    env = dict(os.environ, HOME=str(Path.cwd()), XDG_RUNTIME_DIR=str(Path.cwd()), WAYLAND_DISPLAY='inner',
               GDK_BACKEND='wayland', GSK_RENDERER='cairo', GTK_A11Y='none', GIO_USE_VFS='local',
               GSETTINGS_BACKEND='keyfile')
    local, remote = socket.socketpair(type=socket.SOCK_SEQPACKET)
    with socket.socket(socket.AF_UNIX) as endpoint, local, remote:
        endpoint.bind('inner')
        endpoint.listen()
        clients = []
        # Accept but do not speak Wayland. A bus-only observer should not wait
        # for a compositor round trip or write any diagnostics on its reply fd.
        start = time.monotonic()
        with sp.Popen([sys.executable, '-IB', '/test/d02-surface.py', '--observe'], env=env,
                      stdin=remote, stdout=remote, stderr=sp.STDOUT) as proc:
            try:
                remote.close()
                peer = None
                for i, phase in enumerate(('initial', 'ready', 'keyboard', 'restored')):
                    nonce = f'{i:032x}'.encode()
                    local.sendall(nonce + b' ' + phase.encode() + b'\n')
                    end = time.monotonic() + 3
                    while True:
                        ready = select.select([endpoint, local], [], [], max(0, end - time.monotonic()))[0]
                        if not ready or time.monotonic() >= end:
                            print(f'timeout phase={phase} elapsed={time.monotonic()-start:.3f} '
                                  f'wayland_attempts={len(clients)} service_calls={len(Path("calls").read_text().split())}',
                                  flush=True)
                            raise AssertionError('observer timeout')
                        if endpoint in ready:
                            clients.append(endpoint.accept()[0])
                        if local in ready:
                            break
                    reply = local.recv(129).split()
                    assert len(reply) == 4 and reply[0] == nonce and len(set(reply[1:])) == 1, reply
                    assert peer in (None, reply[1])
                    peer = reply[1]
                local.shutdown(socket.SHUT_WR)
                assert proc.wait(timeout=2) == 0 and not local.recv(1)
            finally:
                if proc.poll() is None:
                    proc.kill()
                for client in clients:
                    client.close()
        assert not select.select([endpoint], [], [], 0)[0]
        assert Path('calls').read_text().split() == ['IsInhibited', 'GetActive', 'Visible'] * 4
        print(f'observer phases=4 elapsed={time.monotonic()-start:.3f} wayland_attempts={len(clients)}', flush=True)
        assert not clients


def exercise():
    # Replace only the board, outer privilege drop, and imported shell paths.
    # The real process name, group identity (except supplementary groups), bus
    # socket, service UID, inode checks and all read-only methods are exercised.
    assert not Path('/run').exists() and not Path('/dev/input').exists() and os.getuid() != 0
    assert ctypes.CDLL(None).prctl(15, b'phoc', 0, 0, 0) == 0
    uid = os.getuid()
    root = Path('/tmp/d02')
    root.mkdir(mode=0o700)
    os.chdir(root)
    source = AUDIT.read_text().replace('$(id -u)', '0').replace('cd /\n', 'cd ' + str(root) + '\n')
    source = source.replace('runtime=/run/user/$2', 'runtime=' + str(root))
    source = source.replace('setpriv --reuid="$2" --regid="$3" --clear-groups ', '')
    source = source.replace('and not os.getgroups()', '')
    source = source.replace('/sys/class/', './sys/class/').replace('/proc/sys/', './proc/sys/')
    source = source.replace('/proc/device-tree/', './proc/device-tree/')
    for path, value in [('proc/sys/kernel/random/boot_id', 'boot'), ('proc/device-tree/compatible', 'lenovo,elden\0'),
                        ('sys/class/drm/card0-DSI-1/status', 'connected'), ('sys/class/drm/card0-DSI-1/dpms', 'Off'),
                        ('sys/class/backlight/aw99706-backlight/bl_power', '4')]:
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        Path(path).write_text(value)
    addr = f'unix:path={root}/bus'
    os.environ['DBUS_SESSION_BUS_ADDRESS'] = addr
    with socket.socket(socket.AF_UNIX) as wayland:
        wayland.bind('wayland-0')  # deliberately not listening
        daemon = sp.Popen(['dbus-daemon', '--session', '--nofork', '--print-address=1', '--address=' + addr],
                          stdout=sp.PIPE)
        assert daemon.stdout.readline().startswith(addr.encode())
        peer = sp.Popen([sys.executable, '-IB', __file__, 'service'], stdout=sp.PIPE)
        assert peer.stdout.readline() == b'ready\n'
        all_reads = 'GetActive Visible IsInhibited'.split()
        try:
            observer()
            for case, count in [('ok', 3), ('busy', 3), ('other-boot', 0), ('bad-mode', 0), ('symlink', 0),
                                ('uid', 0), ('lit', 1), ('visible', 2), ('no-idle', 3), ('swap', 3), ('drop', 3)]:
                Path('calls').write_text('')
                Path('case').write_text(case)
                root.chmod(0o755 if case == 'bad-mode' else 0o700)
                if case == 'symlink':
                    Path('wayland-0').rename('old')
                    Path('wayland-0').symlink_to('old')
                code = source.replace('== uid, \'service uid\'', f'== {uid+1}, \'service uid\'') if case == 'uid' else source
                Path('probe').write_text(code)
                run = sp.run(['sh', 'probe', os.uname().release, 'wrong' if case == 'other-boot' else 'boot'],
                             text=True, capture_output=True, timeout=14)
                if case == 'symlink':
                    Path('wayland-0').unlink()
                    Path('old').rename('wayland-0')
                ok = case in ('ok', 'busy')  # inventory, not permission to run
                assert (run.returncode == 0) == ok and ('PRODUCTION_ONLY' in run.stdout) == ok, (case, run)
                assert Path('calls').read_text().split() == all_reads[:count], (case, run)
                if ok:
                    assert f'IDLE inhibited={int(case == "busy")}' in run.stdout and 'initialized=0' in run.stdout
                if case in ('swap', 'uid', 'drop'):
                    assert {'swap': 'seat drift', 'uid': 'service uid', 'drop': 'NameHasNoOwner'}[case] in run.stderr
                print(case, run.returncode, count)
        finally:
            for p in (peer, daemon):
                p.terminate()
                p.wait(timeout=2)
    print('OFFLINE_ONLY 11/11')


if __name__ == '__main__':
    if not __debug__ or os.getuid() == 0:
        raise SystemExit(64)
    if len(sys.argv) == 1:
        os.execvp('bwrap', ['bwrap', '--unshare-all', '--die-with-parent', '--new-session', '--clearenv',
            '--cap-drop', 'ALL', '--ro-bind', '/usr', '/usr', '--symlink', 'usr/lib', '/lib',
            '--symlink', 'usr/lib64', '/lib64', '--symlink', 'usr/bin', '/bin', '--dev', '/dev', '--proc', '/proc',
            '--tmpfs', '/tmp', '--tmpfs', '/usr/share/dbus-1/services', '--ro-bind', '/etc/passwd', '/etc/passwd',
            '--ro-bind', os.path.realpath('/usr/bin/awk'), '/etc/alternatives/awk',
            '--ro-bind', '/etc/fonts', '/etc/fonts', '--ro-bind', '/etc/group', '/etc/group',
            '--ro-bind', str(AUDIT), '/' + AUDIT.name,
            '--ro-bind', str(AUDIT.with_name('d02-surface.py')), '/test/d02-surface.py',
            '--ro-bind', __file__, '/test/test-d02-surface.py',
            '--ro-bind', __file__, '/test.py', '--setenv', 'PATH', '/usr/bin:/bin', '--setenv', 'LANG', 'C.UTF-8',
            '/usr/bin/python3', '-IB', '/test.py', 'exercise'])
    elif Path(__file__) == Path('/test.py') and not Path('/run').exists():
        {'exercise': exercise, 'service': service}[sys.argv[1]]()
    else:
        raise SystemExit(64)
