#!/usr/bin/env python3
"""One Stevia !353 experiment per private bus, compositor and XDG tree."""
import argparse
import contextlib
import datetime
import os
from pathlib import Path
import re
import resource
import subprocess as sp
import sys
import tempfile
import time

ROT = '90 270 normal 90 normal 180 normal 270 90 180 normal'.split()
# Additional fractional-output fixtures, not replicas of the historical phones.
MODES = {'1050': ('1920x1080', 300, 169, 2, 2.1),
         '1171': ('1082x2340', 70, 151, 2.75, 1.25)}
ANIM = ('anim-vis', 'anim-remap', 'anim-pre', 'anim-post', 'anim-cfg2')
XSCEN = ('vis', 'remap', 'pre', 'post', 'cfg2')
XCASES = tuple(f'x{fx}-{sc}' for fx in MODES for sc in XSCEN)
LIFE = ('withdraw', 'withdraw-zero', 'withdraw-name', 'busname', 'normal-exit')
OCC = {
    'occ-start-vis': ('startup', None, None),
    'occ-start-cover-early': ('startup', 'cover', 0.5),
    'occ-start-cover-late': ('startup', 'cover', 3.5),
    'occ-stable-vis': ('stable', None, None),
    'occ-stable-cover-early': ('stable', 'cover', 0.5),
    'occ-stable-cover-late': ('stable', 'cover', 3.5),
}


def mark(name):
    with open('steps.tsv', 'a') as f:
        print(name, *(os.path.getsize(p) if os.path.exists(p) else 0
                      for p in ['osk.log', 'phoc.log']), sep='\t', file=f)


@contextlib.contextmanager
def daemon(log, argv, **env):
    with open(log + '.log', 'wb') as f:
        proc = sp.Popen(argv, env=dict(os.environ, **env), stdout=f, stderr=sp.STDOUT)
        try:
            yield proc
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=4)
                except sp.TimeoutExpired:
                    proc.kill()
                    proc.wait()
            with open('exit.txt', 'a') as report:
                print(log, proc.returncode, file=report)


def wait_for(check, proc, timeout=12):
    stop = time.monotonic() + timeout
    while not check():
        if proc.poll() is not None or time.monotonic() > stop:
            raise RuntimeError(f'not ready: {proc.args}, rc={proc.poll()}')
        time.sleep(.05)


def command(*args, **env):
    out = sp.check_output(args, env=dict(os.environ, **env), timeout=8, text=True)
    with open('control.txt', 'a') as f:
        print(' '.join(str(v) for v in args).split('/usr/bin/')[-1], out, file=f)
    return out


def wait_log(pattern, proc, offset, timeout=12, path='osk.log', count=1):
    rx = re.compile(pattern)
    stop = time.monotonic() + timeout
    while True:
        data = Path(path).read_bytes()[offset:]
        m = rx.findall(data)
        if len(m) >= count:
            return m
        if proc.poll() is not None:
            raise RuntimeError(f'exited before log event: {proc.args}, rc={proc.poll()}')
        if time.monotonic() > stop:
            raise RuntimeError(f'log event timeout: {pattern!r}')
        time.sleep(.005)


def wait_quiet(proc, quiet=1.2, timeout=12, path='osk.log'):
    stop = time.monotonic() + timeout
    last, since = None, time.monotonic()
    while time.monotonic() < stop:
        if proc.poll() is not None:
            raise RuntimeError(f'exited while waiting for quiet: {proc.args}, rc={proc.poll()}')
        size = os.path.getsize(path)
        now = time.monotonic()
        if size != last:
            last, since = size, now
        elif now - since >= quiet:
            return now - since
        time.sleep(.01)
    raise RuntimeError('log did not settle')


def experiment(w, arm, case, gap, nested, uncover_delay=None, trace_lifecycle=False, osk_bin=None):
    sysroot = os.environ['SYSROOT']
    qemu = ['qemu-aarch64', '-L', sysroot]
    bindir = w / 'root/usr/bin'
    build = w / ('build-' + arm)
    occ = OCC.get(case)
    if occ:
        nested = True
    xfx = xscen = None
    if case.startswith('x') and '-' in case:
        fx, scen = case[1:].split('-', 1)
        if fx in MODES and scen in XSCEN:
            xfx, xscen = fx, scen
    if xfx:
        mode, width, height, start, target = MODES[xfx]
    else:
        mode, width, height, start, target = MODES.get(case, ('1904x3040', 118, 190, 3.2, None))
    multi = case in ('cross', 'frontcross', 'cover', 'resume', 'withdraw', 'withdraw-zero', 'withdraw-name')
    name = 'WL-1' if multi or nested else 'HEADLESS-1'
    ini = f'[output:{name}]\nmode={mode}\nscale={start}\nphys_width={width}\nphys_height={height}\n'
    if multi:
        ini = '[output:WL-1]\nscale=2\n[output:WL-2]\nscale=1.25\nx=640\n'
    Path('phoc.ini').write_text(ini)
    phoc = [*qemu, bindir / 'phoc', '--no-xwayland', '-v']
    runtime = Path(os.environ['XDG_RUNTIME_DIR'])
    os.environ.update(GSETTINGS_BACKEND='keyfile', GIO_USE_VFS='local', NO_AT_BRIDGE='1',
                      WLR_RENDERER='pixman',
                      XDG_DATA_DIRS=f'{w}/root/usr/share:{sysroot}/usr/share:/usr/share',
                      G_MESSAGES_DEBUG='phoc-layout-transaction phoc-layer-surface pos-input-surface')
    if trace_lifecycle:
        os.environ['G_MESSAGES_DEBUG'] += ' pos-app phosh-layer-surface'
    command('gsettings', 'set', 'org.gnome.desktop.a11y.applications', 'screen-keyboard-enabled', 'true')
    command('gsettings', 'set', 'org.gnome.desktop.input-sources', 'sources', "[('xkb', 'us')]")

    def randr(*args):
        return command(*qemu, bindir / 'wlr-randr', *args)

    with contextlib.ExitStack() as stack:
        back = dict(WLR_BACKENDS='headless', WLR_HEADLESS_OUTPUTS='1')
        if multi or nested:
            parent_mode = '1904x1520' if multi else mode
            Path('parent.ini').write_text(f'[output:HEADLESS-1]\nmode={parent_mode}\nscale=1\n')
            parent = stack.enter_context(daemon('parent', [*phoc, '-C', 'parent.ini', '--socket', 'outer'],
                                                 WAYLAND_DEBUG='server', **back))
            wait_for((runtime / 'outer').is_socket, parent)
            back = dict(WLR_BACKENDS='wayland', WAYLAND_DISPLAY='outer', WLR_WL_OUTPUTS='2' if multi else '1')
        server = stack.enter_context(daemon('phoc', [*phoc, '-C', 'phoc.ini', '--socket', 'inner'],
                                            WAYLAND_DEBUG='server', **back))
        wait_for((runtime / 'inner').is_socket, server)
        os.environ['WAYLAND_DISPLAY'] = 'inner'
        time.sleep(.5)
        initial = randr()
        if name not in initial or (multi and 'WL-2' not in initial):
            raise RuntimeError(initial)
        def focus(output):
            command('wlrctl', 'toplevel', 'focus', 'app_id:wlroots', 'title:wlroots - ' + output,
                    WAYLAND_DISPLAY='outer')
            time.sleep(.7)

        if case in ('cover', 'frontcross', 'withdraw', 'withdraw-zero', 'withdraw-name'):
            focus('WL-1')
        def spawn_cover():
            cover = stack.enter_context(daemon('cover', [w / 'foot/usr/bin/foot', '--fullscreen',
                '--app-id=cover', '-o', 'colors.alpha=1.0', '/usr/bin/sleep', '180'],
                WAYLAND_DISPLAY='outer', LD_LIBRARY_PATH=str(w / 'foot/usr/lib/x86_64-linux-gnu')))
            stop = time.monotonic() + 8
            listing = ''
            while time.monotonic() < stop:
                listing = command('wlrctl', 'toplevel', 'list', WAYLAND_DISPLAY='outer')
                if 'cover' in listing:
                    break
                time.sleep(.05)
            else:
                raise RuntimeError('cover toplevel not listed: ' + listing)
            command('wlrctl', 'toplevel', 'focus', 'app_id:cover', WAYLAND_DISPLAY='outer')
            time.sleep(.7)
            return cover
        if occ and occ[0] == 'startup' and occ[1] == 'cover':
            spawn_cover()
        mark('start')
        # Native foot is only an input-method client. No shell or user input.
        term = stack.enter_context(daemon('foot', [w / 'foot/usr/bin/foot', '-o', 'workers=1', '/usr/bin/sleep', '180'],
                                          LD_LIBRARY_PATH=str(w / 'foot/usr/lib/x86_64-linux-gnu')))
        time.sleep(.5)
        binary = Path(os.environ['STEVIA_OSK_BIN']) if os.environ.get('STEVIA_OSK_BIN') else build / 'src/phosh-osk-stevia'
        osk_extra = ['--allow-replacement'] if case in ('busname', 'withdraw-name') else []
        client = stack.enter_context(daemon('osk', [*qemu, binary, *osk_extra],
                                            WAYLAND_DEBUG='client', GSETTINGS_SCHEMA_DIR=str(build / 'data'),
                                            POS_DEBUG='force-show'))
        wait_for(lambda: b"Switched to layout 'Terminal'" in Path('osk.log').read_bytes(), client)
        if uncover_delay is None and case not in ANIM and not xfx and not occ:
            time.sleep(4)
        elif uncover_delay is not None:
            # In the two-output fixture WL-1 starts behind WL-2. Time from the
            # observed second OSK ack, not process launch or layout selection.
            trace = Path('osk.log').read_text(errors='replace')
            role = re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), .*"osk"', trace)[1]
            ack = f'zwlr_layer_surface_v1#{role}.ack_configure('.encode()
            wait_for(lambda: Path('osk.log').read_bytes().count(ack) >= 2, client)
            mark('second-ack')
            time.sleep(uncover_delay)

        def check():
            for p in [client, server, term]:
                if p.poll() is not None:
                    raise RuntimeError(f'exited: {p.args} rc={p.returncode}')

        def step(tag, *args, delay=3.5):
            check()
            mark(tag)
            if args:
                randr('--output', name, *args)
            time.sleep(delay)
            check()
            randr()

        def visible(tag, value):
            mark(tag)
            dbus = ('gdbus', 'call', '--session', '--dest', 'sm.puri.OSK0', '--object-path', '/sm/puri/OSK0', '--method')
            command(*dbus, 'sm.puri.OSK0.SetVisible', value)
            time.sleep(3.5)
            state = command(*dbus, 'org.freedesktop.DBus.Properties.Get', 'sm.puri.OSK0', 'Visible')
            if value not in state:
                raise RuntimeError(state)
            check()

        if occ:
            startup, covered, delay = occ
            with open('actions.tsv', 'w') as f:
                print('tag', 'wall', 'osk_bytes', 'phoc_bytes', 'parent_bytes', sep='\t', file=f)
            def act(tag):
                mark(tag)
                with open('actions.tsv', 'a') as f:
                    print(tag, datetime.datetime.now().strftime('%H:%M:%S.%f'),
                          os.path.getsize('osk.log'), os.path.getsize('phoc.log'),
                          os.path.getsize('parent.log'), sep='\t', file=f)
            def ack_after(pos, count=1):
                rx = rb'zwlr_layer_surface_v1#\d+\.ack_configure\('
                wait_for(lambda: len(list(re.finditer(rx, Path('osk.log').read_bytes()[pos:]))) >= count,
                         client, timeout=12)
            if startup == 'startup':
                if covered:
                    trace = Path('osk.log').read_text(errors='replace')
                    role = re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), .*"osk"', trace)[1]
                    ack = f'zwlr_layer_surface_v1#{role}.ack_configure('.encode()
                    wait_for(lambda: Path('osk.log').read_bytes().count(ack) >= 2, client)
                    act('second-ack')
                    time.sleep(delay)
                    act('uncover')
                    focus(name)
                    time.sleep(4.0)
                else:
                    act('observe')
                    time.sleep(4.0)
            else:
                wait_quiet(client, quiet=1.2, timeout=12)
                time.sleep(1.5)
                if covered:
                    spawn_cover()
                    act('cover')
                    time.sleep(.5)
                act('trigger')
                pos = os.path.getsize('osk.log')
                randr('--output', name, '--transform', '90')
                ack_after(pos, count=2)
                act('rotate-ack')
                if covered:
                    time.sleep(delay)
                    act('uncover')
                    focus(name)
                time.sleep(4.0)
            check()
        elif case in ANIM or xfx:
            def act(tag):
                mark(tag)
                with open('actions.tsv', 'a') as f:
                    print(tag, datetime.datetime.now().strftime('%H:%M:%S.%f'),
                          os.path.getsize('osk.log'), os.path.getsize('phoc.log'), sep='\t', file=f)

            def set_visible(tag, value, confirm=True):
                act(tag)
                dbus = ('gdbus', 'call', '--session', '--dest', 'sm.puri.OSK0',
                        '--object-path', '/sm/puri/OSK0', '--method')
                command(*dbus, 'sm.puri.OSK0.SetVisible', value)
                if confirm:
                    wait_for(lambda: value in command(*dbus, 'org.freedesktop.DBus.Properties.Get',
                                                      'sm.puri.OSK0', 'Visible'), client, timeout=8)

            def trigger_rotate():
                act('trigger')
                randr('--output', name, '--transform', '90')

            def observe_and_input():
                # Observation window after the action; timing classification uses logs only.
                time.sleep(4.0)
                if client.poll() is None:
                    act('input')
                    try:
                        command(w / 'click', '475', '555', '950', '595', '1')
                    except Exception:
                        pass
                    time.sleep(1.0)
                    act('input-done')
                else:
                    act('client-exited')

            with open('actions.tsv', 'w') as f:
                print('tag', 'wall', 'osk_bytes', 'phoc_bytes', sep='\t', file=f)
            wait_quiet(client, quiet=1.2, timeout=12)
            def click_at_current():
                geo = randr()
                mm = re.search(r'(\d+)x(\d+) px \(current\)', geo)
                ms = re.search(r'Scale: ([0-9.]+)', geo)
                if not (mm and ms):
                    raise RuntimeError(geo)
                lw = max(1, round(int(mm[1]) / float(ms[1])))
                lh = max(1, round(int(mm[2]) / float(ms[1])))
                command(w / 'click', str(lw // 2), str(lh - 40), str(lw), str(lh), '1')

            def xscale_observe():
                time.sleep(4.0)
                randr()
                if client.poll() is None:
                    act('input')
                    try:
                        click_at_current()
                    except Exception:
                        pass
                    time.sleep(1.0)
                    act('input-done')
                else:
                    act('client-exited')
                if server.poll() is None:
                    act('back')
                    command(w / 'scale', str(start), name)
                    randr()
                    time.sleep(3.5)

            def scale_trigger(value):
                act('trigger')
                command(w / 'scale', str(value), name)
                randr()

            if xfx:
                if xscen == 'vis':
                    scale_trigger(target)
                    xscale_observe()
                else:
                    set_visible('hide', 'false')
                    wait_quiet(client, quiet=1.2, timeout=12)
                    remap_pos = os.path.getsize('osk.log')
                    if xscen == 'pre':
                        act('remap')
                        dbus = ('gdbus', 'call', '--session', '--dest', 'sm.puri.OSK0',
                                '--object-path', '/sm/puri/OSK0', '--method')
                        command(*dbus, 'sm.puri.OSK0.SetVisible', 'true')
                        time.sleep(.002)
                        scale_trigger(target)
                    else:
                        set_visible('remap', 'true')
                        if xscen == 'remap':
                            wait_quiet(client, quiet=1.2, timeout=12)
                            scale_trigger(target)
                        else:
                            roles = wait_log(rb'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', client, remap_pos)
                            role, sid = (x.decode() for x in roles[0])
                            if xscen == 'post':
                                wait_log(rf'wl_surface#{sid}\.attach\(wl_buffer#'.encode(), client, remap_pos)
                            elif xscen == 'cfg2':
                                try:
                                    wait_log(rf'zwlr_layer_surface_v1#{role}\.configure\([0-9]+,'.encode(),
                                             client, remap_pos, timeout=.35, count=2)
                                except RuntimeError as exc:
                                    if 'log event timeout' not in str(exc):
                                        raise
                            scale_trigger(target)
                    xscale_observe()
            elif case == 'anim-vis':
                trigger_rotate()
                observe_and_input()
            else:
                set_visible('hide', 'false')
                wait_quiet(client, quiet=1.2, timeout=12)
                remap_pos = os.path.getsize('osk.log')
                if case == 'anim-pre':
                    # Remap first, then rotate from the fast native host client
                    # while the remap surface is still before its first attach.
                    act('remap')
                    dbus = ('gdbus', 'call', '--session', '--dest', 'sm.puri.OSK0',
                            '--object-path', '/sm/puri/OSK0', '--method')
                    command(*dbus, 'sm.puri.OSK0.SetVisible', 'true')
                    time.sleep(.002)
                    act('trigger')
                    command(w / 'rotate', '1', name)
                else:
                    set_visible('remap', 'true')
                    if case == 'anim-remap':
                        wait_quiet(client, quiet=1.2, timeout=12)
                        trigger_rotate()
                    else:
                        roles = wait_log(rb'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', client, remap_pos)
                        role, sid = (x.decode() for x in roles[0])
                        if case == 'anim-post':
                            wait_log(rf'wl_surface#{sid}\.attach\(wl_buffer#'.encode(), client, remap_pos)
                        elif case == 'anim-cfg2':
                            try:
                                wait_log(rf'zwlr_layer_surface_v1#{role}\.configure\([0-9]+,'.encode(),
                                         client, remap_pos, timeout=.35, count=2)
                            except RuntimeError as exc:
                                if 'log event timeout' not in str(exc):
                                    raise
                        trigger_rotate()
                observe_and_input()
            check()
        elif case in MODES:
            step('scale', '--scale', str(target))
            step('back', '--scale', str(start))
        elif case == 'keys':
            mark('keys')
            command(w / 'click')
            time.sleep(1)
            check()
        elif case == 'life':
            visible('hide', 'false')
            step('hidden90', '--transform', '90')
            visible('remap', 'true')
            step('visible0', '--transform', 'normal')
        elif case in ('normal-exit', 'busname'):
            mark('stable')
            if case == 'busname':
                helper = stack.enter_context(daemon('busname', [sys.executable, str(Path(__file__).with_name('busname-hold.py'))]))
                wait_for(lambda: b'owned=1' in Path('busname.log').read_bytes(), helper, timeout=5)
                mark('name-stolen')
                time.sleep(2)
                check()
                mark('stop')
                client.terminate()
                client.wait(timeout=4)
            else:
                time.sleep(1)
                check()
        elif multi:
            # Match the actual output of the OSK, never a host desktop window.
            trace = Path('osk.log').read_text(errors='replace')
            sid = re.search(r'get_layer_surface\(.*?, wl_surface#(\d+), .*"osk"', trace)[1]
            outputs = dict(re.findall(r'wl_output#(\d+)\.name\("(WL-[12])"', trace))
            enters = re.findall(rf'wl_surface#{sid}\.enter\(wl_output#(\d+)\)', trace)
            name = next(outputs[i] for i in reversed(enters) if i in outputs)
            other = 'WL-2' if name == 'WL-1' else 'WL-1'
            if (case in ('frontcross', 'withdraw', 'withdraw-zero', 'withdraw-name') or uncover_delay is not None) and name != 'WL-1':
                raise RuntimeError('expected OSK on WL-1')
            command('wlrctl', 'toplevel', 'list', WAYLAND_DISPLAY='outer')
            if case in ('withdraw', 'withdraw-zero', 'withdraw-name'):
                mark('close-' + name)
                command('wlrctl', 'toplevel', 'close', 'app_id:wlroots', 'title:wlroots - ' + name, WAYLAND_DISPLAY='outer')
                time.sleep(4)
                if name in randr():
                    raise RuntimeError('output still present')
                if case == 'withdraw-name':
                    check()
                    mark('name-stolen')
                    helper = stack.enter_context(daemon('busname', [sys.executable, str(Path(__file__).with_name('busname-hold.py'))]))
                    wait_for(lambda: b'owned=1' in Path('busname.log').read_bytes(), helper, timeout=5)
                    time.sleep(2)
                    mark('after-name-loss')
                elif case == 'withdraw-zero':
                    check()
                    mark('close-' + other)
                    command('wlrctl', 'toplevel', 'close', 'app_id:wlroots', 'title:wlroots - ' + other, WAYLAND_DISPLAY='outer')
                    time.sleep(4)
                    geo = randr()
                    if 'WL-1' in geo or 'WL-2' in geo:
                        raise RuntimeError('output remains: ' + geo)
                    mark('zero-outputs')
                    check()
                else:
                    check()
                    name = other
                    step('other90', '--transform', '90')
                    mark('input')
                    try:
                        geo = randr()
                        mm = re.search(r'(\d+)x(\d+) px \(current\)', geo)
                        ms = re.search(r'Scale: ([0-9.]+)', geo)
                        if not (mm and ms):
                            raise RuntimeError(geo)
                        lw = max(1, round(int(mm[1]) / float(ms[1])))
                        lh = max(1, round(int(mm[2]) / float(ms[1])))
                        command(w / 'click', str(lw // 2), str(lh - 40), str(lw), str(lh), '1')
                    except Exception:
                        pass
                    time.sleep(1)
                    mark('input-done')
                    check()
            elif case == 'resume':
                mark('uncover-' + name)
                focus(name)
                time.sleep(3.5)
                step('front90', '--transform', '90')
            elif case == 'cover':
                mark('focus-' + name)
                focus(name)
                step('front90', '--transform', '90')
                mark('cover-' + other)
                focus(other)
                step('covered0', '--transform', 'normal')
                step('covered90', '--transform', '90')
                mark('uncover')
                focus(name)
                time.sleep(3.5)
                step('front0', '--transform', 'normal')
            else:
                mark('close-' + name)
                command('wlrctl', 'toplevel', 'close', 'app_id:wlroots', 'title:wlroots - ' + name, WAYLAND_DISPLAY='outer')
                time.sleep(4)
                if name in randr():
                    raise RuntimeError('output still present')
                name = other
                step('other90', '--transform', '90')
        else:
            seq = ROT if case == 'rot' else list(reversed(['normal'] + ROT[:-1]))
            for i, t in enumerate(seq):
                step(f'{i}-{t}', '--transform', t, delay=gap)
            if gap < 3.5:
                time.sleep(3.5)
                check()
        mark('stop')
    if client.returncode != 0:
        raise RuntimeError(f'Stevia cleanup rc={client.returncode}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('work', type=Path)
    parser.add_argument('result', type=Path)
    parser.add_argument('arm', choices=['A', 'B', 'C'])
    parser.add_argument('case', choices=['rot', 'reverse', 'life', 'cross', 'frontcross', 'cover', 'resume', 'keys', *MODES, *ANIM, *XCASES, *OCC, *LIFE])
    parser.add_argument('--trace-lifecycle', action='store_true', help='enable OSK creation/destruction debug domains')
    parser.add_argument('--uncover-delay', type=float, help='resume: seconds to wait after second OSK ack')
    parser.add_argument('--nested', action='store_true', help='put a single Wayland output on headless Phoc')
    parser.add_argument('--gap', type=float, default=3.5)
    parser.add_argument('--osk-bin', type=Path, help='override OSK binary (diagnostic builds)')
    args = parser.parse_args()
    if args.uncover_delay is not None and (args.case != 'resume' or not 0 <= args.uncover_delay <= 10):
        parser.error('--uncover-delay needs resume and a delay between 0 and 10 s')
    w = args.work.resolve()
    if not os.environ.get('STEVIA_PRIVATE_BUS'):
        args.result.mkdir(parents=True, exist_ok=False)
        with tempfile.TemporaryDirectory(prefix='s353-') as private:
            env = dict(PATH='/usr/bin:/bin', LANG='C.UTF-8', HOME=private, XDG_RUNTIME_DIR=private,
                       DBUS_SYSTEM_BUS_ADDRESS='unix:path=' + private + '/no-system',
                       SYSROOT=os.environ.get('SYSROOT', '/opt/elden/arm64-sid'), STEVIA_PRIVATE_BUS='1')
            return sp.call(['dbus-run-session', '--', sys.executable, *sys.argv], env=env)
    if os.environ.get('HOME') != os.environ['XDG_RUNTIME_DIR'] or 'WAYLAND_DISPLAY' in os.environ:
        raise RuntimeError('refusing to run outside private session')
    os.chdir(args.result)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    if args.osk_bin:
        os.environ['STEVIA_OSK_BIN'] = str(args.osk_bin.resolve())
    experiment(w, args.arm, args.case, args.gap, args.nested, args.uncover_delay, args.trace_lifecycle)
    return 0


if __name__ == '__main__':
    sys.exit(main())
