#!/usr/bin/env python3
"""One Stevia !353 experiment per private bus, compositor and XDG tree."""
import argparse
import contextlib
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


def experiment(w, arm, case, gap, nested, uncover_delay=None, trace_lifecycle=False):
    sysroot = os.environ['SYSROOT']
    qemu = ['qemu-aarch64', '-L', sysroot]
    bindir = w / 'root/usr/bin'
    build = w / ('build-' + arm)
    mode, width, height, start, target = MODES.get(case, ('1904x3040', 118, 190, 3.2, None))
    multi = case in ('cross', 'frontcross', 'cover', 'resume')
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

        if case in ('cover', 'frontcross'):
            focus('WL-1')
        mark('start')
        # Native foot is only an input-method client. No shell or user input.
        term = stack.enter_context(daemon('foot', [w / 'foot/usr/bin/foot', '-o', 'workers=1', '/usr/bin/sleep', '180'],
                                          LD_LIBRARY_PATH=str(w / 'foot/usr/lib/x86_64-linux-gnu')))
        time.sleep(.5)
        client = stack.enter_context(daemon('osk', [*qemu, build / 'src/phosh-osk-stevia'],
                                            WAYLAND_DEBUG='client', GSETTINGS_SCHEMA_DIR=str(build / 'data'),
                                            POS_DEBUG='force-show'))
        wait_for(lambda: b"Switched to layout 'Terminal'" in Path('osk.log').read_bytes(), client)
        if uncover_delay is None:
            time.sleep(4)
        else:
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

        check()
        if case in MODES:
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
        elif multi:
            # Match the actual output of the OSK, never a host desktop window.
            trace = Path('osk.log').read_text(errors='replace')
            sid = re.search(r'get_layer_surface\(.*?, wl_surface#(\d+), .*"osk"', trace)[1]
            outputs = dict(re.findall(r'wl_output#(\d+)\.name\("(WL-[12])"', trace))
            enters = re.findall(rf'wl_surface#{sid}\.enter\(wl_output#(\d+)\)', trace)
            name = next(outputs[i] for i in reversed(enters) if i in outputs)
            other = 'WL-2' if name == 'WL-1' else 'WL-1'
            if (case == 'frontcross' or uncover_delay is not None) and name != 'WL-1':
                raise RuntimeError('expected OSK on WL-1')
            command('wlrctl', 'toplevel', 'list', WAYLAND_DISPLAY='outer')
            if case == 'resume':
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
    parser.add_argument('case', choices=['rot', 'reverse', 'life', 'cross', 'frontcross', 'cover', 'resume', 'keys', *MODES])
    parser.add_argument('--trace-lifecycle', action='store_true', help='enable OSK creation/destruction debug domains')
    parser.add_argument('--uncover-delay', type=float, help='resume: seconds to wait after second OSK ack')
    parser.add_argument('--nested', action='store_true', help='put a single Wayland output on headless Phoc')
    parser.add_argument('--gap', type=float, default=3.5)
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
    experiment(w, args.arm, args.case, args.gap, args.nested, args.uncover_delay, args.trace_lifecycle)
    return 0


if __name__ == '__main__':
    sys.exit(main())
