#!/usr/bin/env python3
"""Only run via test-d02-surface.sh. No screenshots, physical input or device access."""
import argparse
import contextlib
from decimal import Decimal
import hashlib
import os
from pathlib import Path
import re
import runpy
import secrets
import struct
import subprocess as sp
import sys
import time

if (not __debug__ or os.environ.get('XDG_RUNTIME_DIR') != '/tmp/d02' or os.environ.get('WAYLAND_DISPLAY') != 'inner'
        or Path('/run').exists() or Path('/dev/input').exists() or not Path('/test/click').is_file()):
    raise SystemExit('private sandbox required')

import gi

gi.require_version('UMockdev', '1.0')
from gi.repository import Gio, GLib, UMockdev

QEMU = ['qemu-aarch64', '-L', '/arm']
SM = 'org.gnome.SessionManager'
SS = 'org.gnome.ScreenSaver'
OSK = 'sm.puri.OSK0'
XML = f'''<node><interface name="{SM}">
<method name="Inhibit"><arg type="s"/><arg type="u"/><arg type="s"/><arg type="u"/><arg type="u" direction="out"/></method>
<method name="Uninhibit"><arg type="u"/></method>
<method name="IsInhibited"><arg type="u"/><arg type="b" direction="out"/></method></interface>
<interface name="{SS}"><method name="GetActive"><arg type="b" direction="out"/></method></interface></node>'''
FIX = runpy.run_path('/test/test-d02-evtest.py')
TOUCH = FIX['TOUCH']
TARGETS = TOUCH['TARGETS']


def session():
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    holder = observer = None
    released = False
    window = Path('/in/suite').is_file()

    def call(conn, sender, path, interface, method, params, inv):
        nonlocal holder, observer, released
        fault = Path('fault').read_text()
        if method == 'Inhibit':
            assert params.unpack() == ('io.elden.D02', 0, 'D02 touch', 8) and not holder
            if window:
                assert observer and observer != sender
            holder = sender
            print('hold', flush=True)
            result = GLib.Variant('(u)', (156,))
        elif method == 'Uninhibit':
            assert params.unpack() == (156,) and holder == sender
            holder = None
            released = True
            print('release', flush=True)
            result = GLib.Variant('()', ())
        elif method == 'IsInhibited':
            assert params.unpack() == (8,)
            if window and observer is None:
                observer = sender
            if sender == observer:
                print('readback', 'released' if released else 'held' if holder else 'idle', flush=True)
                if released and os.environ.get('D02_SEAT_CASE') in ('blind', 'resume-touch-close'):
                    inv.return_dbus_error('io.elden.Test.NoReadback', 'injected observer fault')
                    return
            result = GLib.Variant('(b)', (fault in ('busy', 'sticky') or bool(holder and fault != 'lost'),))
        else:
            assert method == 'GetActive'
            result = GLib.Variant('(b)', (fault == 'blank',))
        inv.return_value(result)

    xml = Gio.DBusNodeInfo.new_for_xml(XML)
    for interface in xml.interfaces:
        bus.register_object('/' + interface.name.replace('.', '/'), interface, call)
        Gio.bus_own_name_on_connection(bus, interface.name, Gio.BusNameOwnerFlags.NONE, None, None)
    GLib.MainLoop().run()


@contextlib.contextmanager
def daemon(name, argv, **env):
    with open(name, 'wb') as log:
        proc = sp.Popen(argv, stdin=sp.PIPE, stdout=log, stderr=sp.STDOUT, env=dict(os.environ, **env))
        try:
            yield proc
        except Exception:
            print(name, 'tail:', Path(name).read_text(errors='replace')[-(750 if name == 'ui' else 300):], file=sys.stderr)
            raise
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=4)
                except sp.TimeoutExpired:
                    proc.kill()
                    proc.wait()
            proc.stdin.close()


def wait(condition, proc, timeout=10):
    end = time.monotonic() + timeout
    while not condition():
        if proc.poll() is not None or time.monotonic() >= end:
            raise RuntimeError(f'not ready: {proc.args} rc={proc.poll()}')
        time.sleep(.025)


def command(*argv):
    return sp.check_output(argv, timeout=9, text=True)


def owner(name):
    return 'true' in command('gdbus', 'call', '--session', '-d', 'org.freedesktop.DBus', '-o',
                             '/org/freedesktop/DBus', '-m', 'org.freedesktop.DBus.NameHasOwner', name)


def click(x, y, count=1):
    command('/test/click', str(x), str(y), '595', '950', str(count))


def sample_clock(label):
    return f"{label} {time.monotonic():.2f} {time.time():.9f} {FIX['FIXTURE']['NODE']}\n"


def replay(fd, rows, target):
    for _ in range({'DUAL': 4, 'SWIPE': 7}.get(target, 2)):
        stamp = time.time_ns() // 1000
        for row in rows:
            _, _, typ, code, value = row.split()
            packet = struct.pack('llHHi', *divmod(stamp, 1000000), int(typ, 16), int(code, 16), int(value))
            assert os.write(fd, packet) == len(packet)
            if typ == '0000':
                break
        time.sleep(.012)


def capture(ui, send, events, full):
    """A private mock fd, not the compositor's pointer. Replay only after each cue."""
    dev = FIX['DEV']
    testbed = UMockdev.Testbed.new()
    assert testbed.add_from_file('device') and testbed.load_ioctl(dev, 'ioctl')
    fd = testbed.get_dev_fd(dev)
    assert fd >= 0
    rows = iter(Path('events').read_text().splitlines())
    begin = sample_clock('BEFORE')
    start = time.monotonic()
    cues = []
    duration = 120 if full else 6
    with daemon('raw', ['/test/timer', '-k', '5', str(duration), '/test/evtest', dev],
                LD_PRELOAD='/test/preload.so', UMOCKDEV_DIR=testbed.get_root_dir()) as reader:
        wait(lambda: 'Testing ... (interrupt to exit)\n' in Path('raw').read_text(), reader, 3)
        header = iter(Path('raw').read_text().splitlines())
        TOUCH['read_header'](header)
        assert next(header, None) is None
        send('begin')
        for n, target in enumerate(TARGETS):
            wait(lambda: len(events()) >= n + 2, ui, 14)
            assert events()[n + 1] == 'cue-' + target and reader.poll() is None
            cues.append(Decimal(time.time_ns() // 1000) / 1000000)
            replay(fd, rows, target)
        assert next(rows, None) is None
        wait(lambda: 'rest' in events(), ui, 14)
        cues.append(Decimal(time.time_ns() // 1000) / 1000000)
        prompts = time.monotonic() - start
        assert reader.poll() is None and reader.wait(timeout=32) == 124
    elapsed = time.monotonic() - start
    end = sample_clock('AFTER')
    raw = Path('raw').read_text()
    gestures = TOUCH['gestures'](iter(raw.splitlines()), cues[0], cues[-1])
    for n, (target, (frames, release)) in enumerate(zip(TARGETS, gestures, strict=True)):
        assert cues[n] <= frames[0][0] < release < cues[n + 1]
        TOUCH['measure'](target, frames, release)
    if full:
        assert 94 <= prompts < 100
        envelope = begin + raw + end + 'END 124\n'
        args = argparse.Namespace(root=Path.cwd(), remote='/tmp/d02-dpms.0123456789', connector='card1-DSI-1',
                                  uts='7.4-test', boot_id='01234567-0000-0000-0000-000000000001',
                                  after=Decimal(0), until=None, pin=None)
        head = f'D02T1 {args.remote} {args.uts} {args.boot_id} {args.connector}\n'
        Path('touch.log').write_text(head + envelope + 'SHA256 ' + hashlib.sha256(envelope.encode()).hexdigest() + '\n')
        Path('touch.rc').write_text('0\n')  # simulated SSH only
        result = TOUCH['receipt'](args)
        TOUCH['report'](Path('touch.tsv'), result)
        assert len(result[0]) == Path('touch.tsv').read_text().count('OFFLINE_ONLY') == 12
    print(f'evtest seconds={elapsed:.2f} rest={prompts:.2f} lines={len(raw.splitlines())} synthetic=12/12', flush=True)


def protocol(trace):
    # Order and endpoint identity on the server, not just the OSK's intention.
    calls = re.findall(r'zwp_(text_input_v3|input_method_v2)#(\d+)[.](enable|disable|activate|deactivate|commit_string)\(([^)]*)\)', trace)
    assert len({num for iface, num, *_ in calls if iface == 'input_method_v2'}) == 1
    assert len({num for iface, num, *_ in calls if iface == 'text_input_v3'}) == 1
    actual = [(iface, op, arg) for iface, _, op, arg in calls]
    im, text = 'input_method_v2', 'text_input_v3'
    assert actual == ([(text, 'enable', ''), (im, 'activate', '')] +
                      [(im, 'commit_string', '"v"'), (text, 'commit_string', '"v"')] * 2 +
                      [(text, 'disable', ''), (im, 'deactivate', '')]), actual


def check_layout(trace):
    """One keyboard lifetime. GTK's xdg_surface acks aren't layer acks."""
    roles = re.findall(r'get_layer_surface\(new id (zwlr_layer_surface_v1#\d+), wl_surface#\d+, [^\n]+"osk"\)', trace)
    assert len(roles) == trace.count('.get_layer_surface(') == 1, roles
    role = roles[0]
    configs = re.findall(r'zwlr_layer_surface_v1#\d+[.]configure\((\d+), 595, 200\)', trace)
    assert len(configs) == 1, configs
    serial = configs[0]
    # Check the entire sequence, not just counts or reusable Wayland ids.
    steps = ['Starting new layout transaction', f'{role}.configure({serial}, 595, 200)',
             f'new pending serial {serial}', f'{role}.ack_configure({serial})',
             f"layer-surface ack'ed serial {serial}", 'Would apply layout transaction', f'{role}.destroy()']
    watched = re.compile(r"layout transaction|new pending serial |ack'ed serial |"
                         r'zwlr_layer_surface_v1#\d+[.](?:configure|ack_configure|destroy)\(')
    observed = [line for line in trace.splitlines() if watched.search(line)]
    assert len(observed) == len(steps) and all(line.endswith(step) for line, step in zip(observed, steps)), steps
    return role, serial


def reject_layout_mutations(trace, role, serial):
    ack = f'{role}.ack_configure({serial})'
    current = f"layer-surface ack'ed serial {serial}"
    for old, new in [(ack, ack.replace('zwlr_layer_surface_v1', 'xdg_surface')),
                     (ack, ack.replace(role, role + '0')), (ack, ack.replace(serial + ')', '0)')),
                     (ack, ack + '\n' + ack), (current, current + '0'), (role + '.destroy()', '')]:
        try:
            check_layout(trace.replace(old, new, 1))
        except AssertionError:
            continue
        raise AssertionError(f'accepted mutation: {old} -> {new}')
    print('layout mutations rejected=6/6', flush=True)


def fast_client(key, tag):
    surface = runpy.run_path('/test/d02-surface.py')['Surface']
    panel = surface(tag, (.25,) * 12)
    if key == 'empty-row':
        for col in (1, 3):
            panel.grid.remove(panel.grid.get_child_at(col, 3))
    if key == 'old-focus':
        def disable_first(*_):
            panel.entry.set_text('')
            panel.entry.set_sensitive(False)
            panel.clear.set_sensitive(False)
            panel.window.set_focus(None)
            panel.stage = 'hiding'
            panel.deadline = time.monotonic() + 3
            panel.event('cleared')
        panel.clear_text = disable_first
    return panel.run()


def sample(key, full):
    tag = secrets.token_hex(16)
    program = ['python3', '-IB', '/test/d02-surface.py', tag]
    if not full:
        program = ['python3', '-IB', __file__, 'fast', key, tag]
    fault = Path('fault')
    fault.write_text(key if key in ('busy', 'blank') else '')
    offset = Path('session').stat().st_size
    phoc = Path('phoc')
    mark = phoc.stat().st_size
    start = time.monotonic()
    ready = 0
    with daemon('ui', program) as ui:
        def events():
            return [row.split(' ')[2] for row in Path('ui').read_text().splitlines() if row.startswith('OFFLINE_ONLY ' + tag + ' ')]

        def until(event):
            wait(lambda: event in events(), ui, 9)

        def send(op):
            ui.stdin.write(f'{tag} {op}\n'.encode())
            ui.stdin.flush()

        if key not in ('busy', 'blank', 'empty-row'):
            until('ready')
            ready = time.monotonic() - start
            assert ready < 9
            if key == 'eof':
                ui.stdin.close()
            elif key == 'signal':
                ui.terminate()
            elif key == 'lost':
                fault.write_text(key)
            elif key == 'order':
                send('verified')
            elif key == 'repeat':
                send('begin')
                until('cue-TL')
                send('begin')
            elif key == 'stale':
                ui.stdin.write(b'wrong begin\n')
                ui.stdin.flush()
            elif key == 'rotate':
                command(*QEMU, '/test/wlr-randr', '--output', 'HEADLESS-1', '--transform', '90')
            else:
                if key == 'ok':
                    capture(ui, send, events, full)
                else:
                    send('begin')
                    until('rest')
                assert events() == ['ready', *('cue-' + t for t in TARGETS), 'rest']
                assert not re.search(rb'zwp_text_input_v3#\d+[.]enable', phoc.read_bytes()[mark:])
                keyboard_start = time.monotonic()
                send('verified')
                until('shown')
                time.sleep(2)
                if key == 'wrong':
                    click(180, 850)
                else:
                    click(297, 850, 2)
                    until('echo')
                    if key == 'sticky':
                        fault.write_text(key)
                    click(290, 192)
                    if key == 'old-focus':
                        until('cleared')
                        time.sleep(1)
                        assert ui.poll() is None and 'empty-hidden' not in events()
                        assert not re.search(rb'zwp_text_input_v3#\d+[.]disable', phoc.read_bytes()[mark:])
                        assert 'true' in command('gdbus', 'call', '--session', '-d', OSK, '-o', '/sm/puri/OSK0',
                                                 '-m', 'org.freedesktop.DBus.Properties.Get', OSK, 'Visible')
                    else:
                        until('empty-hidden')
        rc = ui.wait(timeout=8)
        actual = events()
        calls = Path('session').read_text()[offset:].splitlines()
        print(f'{key} rc={rc} open={ready:.2f} idle={len(calls)}', ' '.join(actual), flush=True)
        assert calls == ([] if key in ('busy', 'blank') else ['hold', 'release'])
        if key in ('wrong', 'old-focus'):
            # Error exits destroy the window, then the OSK animates out. This
            # teardown must not count as an in-window hide or leak into the
            # next case. Keep the success path's pre-close checks separate.
            assert 'empty-hidden' not in actual
            end = time.monotonic() + 2
            while not re.search(rb'zwlr_layer_surface_v1#\d+[.]destroy\(\)', phoc.read_bytes()[mark:]):
                assert time.monotonic() < end, 'missing keyboard teardown after failure'
                time.sleep(.025)
        if key in ('ok', 'sticky', 'wrong', 'old-focus'):
            trace = phoc.read_bytes()[mark:].decode()
            role, serial = check_layout(trace)
            print(f'{key} {role} serial={serial} ack=1 current=1 applied=1 destroy=1', flush=True)
            if key == 'ok':
                reject_layout_mutations(trace, role, serial)
        if key in ('ok', 'sticky'):
            protocol(trace)
            assert role + '.destroy()' in trace.split('.deactivate()')[-1]
            print(f'{key} keyboard={time.monotonic() - keyboard_start:.2f} IM=2 text-input=2 disable=1 destroy=1', flush=True)
            tail = ['closed'] if key == 'ok' else ['release-failed', 'stop-release']
            assert rc == (0 if key == 'ok' else 65) and actual == [
                'ready', *('cue-' + t for t in TARGETS), 'rest', 'entry', 'shown', 'echo', 'cleared', 'empty-hidden', *tail]
        else:
            assert rc == 65 and 'closed' not in actual
            reason = {'busy': 'idle', 'stale': 'order', 'lost': 'idle', 'wrong': 'wrong-echo', 'rotate': 'portrait',
                      'empty-row': 'targets', 'repeat': 'order', 'old-focus': 'timeout'}.get(key, key)
            assert actual[-1] == 'stop-' + reason
            if key not in ('old-focus', 'wrong'):
                assert 'entry' not in actual
        if key == 'rotate':
            command(*QEMU, '/test/wlr-randr', '--output', 'HEADLESS-1', '--transform', 'normal')
        assert not any(x in Path('ui').read_text() for x in ('Traceback', 'CRITICAL', 'Gtk-WARNING'))


def startup(arm):
    # Isolate the hidden OSK's first lifetime. No D02 client has run yet.
    log = Path('phoc').read_text()
    assert log.count('.get_layer_surface(') == log.count('Starting new layout transaction') == 1
    assert log.count('.ack_configure(') == log.count('new pending serial ') == 1
    assert 'zwp_input_method_v2' in log and '.activate()' not in log
    role, surface = re.findall(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), [^\n]+"osk"\)', log)[0]
    layer = 'zwlr_layer_surface_v1#' + role
    main = 'wl_surface#' + surface
    serial, = re.findall(layer + r'[.]configure\((\d+), 595, 200\)', log)
    before, ack, tail = log.partition(f'{layer}.ack_configure({serial})')
    assert f'{layer}.configure({serial}, 595, 200)' in before
    interval, destroy, after = tail.partition(layer + '.destroy()')
    assert ack and destroy and main + '.destroy()' in after and main + '.attach(' not in log
    assert main + '.commit()' not in after and layer + '.set_margin(0, 0, -200, 0)' in log
    assert log.count('new pending serial ' + serial + '\n') == 1 and 'CRITICAL' not in log
    commits = interval.count(main + '.commit()')
    current = interval.count("ack'ed serial " + serial + '\n')
    timeouts = after.count('Timeout (3000ms) expired with 1 configures pending')
    for n, line in enumerate(log.splitlines(), 1):
        if any(s in line for s in ('.get_layer_surface(', layer + '.', main + '.', 'Starting new layout',
                                   'pending serial:', "ack'ed serial", 'Timeout (', 'Would apply layout')):
            print(f'P{n}', re.sub('0x[0-9a-f]+', '<ptr>', line))
    print(f'BASELINE {arm} serial={serial} ack=1 commit={commits} current={current} timeout={timeouts}', flush=True)
    assert log.count('Timeout (') == timeouts and log.count('Would apply layout transaction') == 1
    assert (commits, current, timeouts) in ((0, 0, 1), (1, 1, 0))
    assert log.count("ack'ed serial ") == current
    assert ('Would apply layout transaction' in interval) == bool(current)
    if current:
        assert interval.index(main + '.commit()') < interval.index("ack'ed serial ") < interval.index('Would apply layout')
    else:
        assert after.index('Timeout (3000ms)') < after.index('Would apply layout')
    return len(log.encode()), timeouts


def main():
    kind, arm = sys.argv[1:]
    assert kind in ('quick', 'full', 'startup', 'window') and arm in ('A', 'B', 'C')
    FIX['prepare'](Path.cwd())
    Path('fault').write_text('')
    Path('phoc.ini').write_text('[output:HEADLESS-1]\nmode=1904x3040\nscale=3.2\nphys_width=118\nphys_height=190\n')
    command('gsettings', 'set', 'org.gnome.desktop.a11y.applications', 'screen-keyboard-enabled', 'true')
    command('gsettings', 'set', 'org.gnome.desktop.input-sources', 'sources', "[('xkb', 'us')]")
    with contextlib.ExitStack() as stack:
        stub = stack.enter_context(daemon('session', ['python3', '-IB', __file__, 'session']))
        wait(lambda: owner(SM) and owner(SS), stub)
        phoc = stack.enter_context(daemon('phoc', [*QEMU, '/test/phoc', '--no-xwayland', '-C', 'phoc.ini', '--socket', 'inner'],
                                          WAYLAND_DEBUG='server',
                                          G_MESSAGES_DEBUG='phoc-layout-transaction phoc-layer-surface'))
        wait(lambda: Path('/tmp/d02/inner').is_socket(), phoc)
        mode = command(*QEMU, '/test/wlr-randr')
        assert mode.count('Enabled: yes') == 1 and '1904x3040 px (current)' in mode and 'Transform: normal' in mode
        print(mode, flush=True)
        osk = stack.enter_context(daemon('osk', [*QEMU, '/test/phosh-osk-stevia'], WAYLAND_DEBUG='client',
                                         GSETTINGS_SCHEMA_DIR='/test/schema'))
        wait(lambda: owner(OSK) and 'ack_configure(' in Path('osk').read_text(), osk, 18)
        time.sleep(3.5)
        beginning, fault = startup(arm)
        assert osk.poll() is None and phoc.poll() is None and stub.poll() is None
        if kind == 'window':
            assert Path('/in/suite').read_text().strip() == 'seat' and Path('/mock/dev-lease').is_file()
            runpy.run_path('/in/aux/test-daily-d02-seat.py')['window'](globals())
            time.sleep(3.5)
            assert osk.poll() is None and phoc.poll() is None and stub.poll() is None
            trace = Path('phoc').read_bytes()[beginning:].decode()
            assert not re.search('Timeout [(]|CRITICAL', trace)
            print(f'OFFLINE_ONLY {arm} window startup_timeout={fault} new_timeout=0 no physical evidence')
            return fault
        if kind == 'startup':
            print(f'OFFLINE_ONLY {arm} startup startup_timeout={fault} no physical evidence')
            return fault
        cases = ['ok', 'busy', 'blank', 'lost', 'empty-row', 'order', 'stale', 'repeat', 'eof', 'signal',
                 'sticky', 'wrong', 'old-focus', 'rotate']
        for key in cases:
            sample(key, kind == 'full' and key == 'ok')
            assert osk.poll() is None and phoc.poll() is None and stub.poll() is None
        time.sleep(3.5)  # include a late timeout even for the last case
        assert osk.poll() is None and phoc.poll() is None
        trace = Path('phoc').read_bytes()[beginning:].decode()
        assert trace.count('Starting new layout transaction') == trace.count('Would apply layout transaction') == 4
        layer_acks = len(re.findall(r'zwlr_layer_surface_v1#\d+[.]ack_configure\(', trace))
        xdg_acks = len(re.findall(r'xdg_surface#\d+[.]ack_configure\(', trace))
        print(f'post-startup layer_acks={layer_acks} xdg_acks={xdg_acks}', flush=True)
        assert trace.count('.get_layer_surface(') == trace.count("ack'ed serial ") == layer_acks == 4
        assert trace.count('.ack_configure(') == layer_acks + xdg_acks
        issues = [s for s in trace.splitlines() if re.search('Timeout [(]|CRITICAL', s)]
        assert not issues, issues
        print(f'OFFLINE_ONLY {arm} {kind} surface={len(cases)}/{len(cases)} startup_timeout={fault} '
              'new_timeout=0 current=4/4 no physical evidence')
        return fault  # preserve the compositor failure even when every surface case matched


if __name__ == '__main__':
    if sys.argv[1:] == ['session']:
        session()
    elif sys.argv[1:2] == ['fast']:
        sys.exit(fast_client(*sys.argv[2:]))
    else:
        sys.exit(main())
