#!/usr/bin/env python3
"""Nested two-layer fixture for a sustained fully-offscreen inner layer probe.

Not an OSK A/C run: layerprobe.c is a host-only layer-shell client.  It keeps
the layer mapped while margin_bottom moves it completely below the inner
output, so destruction/hiding is never substituted for offscreen.
"""
import argparse
import contextlib
import os
import resource
import subprocess as sp
import sys
import tempfile
import time
from pathlib import Path

import run as base


def experiment(w, probe, margin):
    sysroot = os.environ['SYSROOT']
    qemu = ['qemu-aarch64', '-L', sysroot]
    bindir = w / 'root/usr/bin'
    mode = '1904x3040'
    Path('phoc.ini').write_text(
        f'[output:WL-1]\nmode={mode}\nscale=3.2\nphys_width=118\nphys_height=190\n')
    Path('parent.ini').write_text(f'[output:HEADLESS-1]\nmode={mode}\nscale=1\n')
    phoc = [*qemu, bindir / 'phoc', '--no-xwayland', '-v']
    runtime = Path(os.environ['XDG_RUNTIME_DIR'])
    os.environ.update(GSETTINGS_BACKEND='keyfile', GIO_USE_VFS='local', NO_AT_BRIDGE='1',
                      WLR_RENDERER='pixman',
                      XDG_DATA_DIRS=f'{w}/root/usr/share:{sysroot}/usr/share:/usr/share',
                      G_MESSAGES_DEBUG='phoc-layout-transaction phoc-layer-surface')
    base.command('gsettings', 'set', 'org.gnome.desktop.a11y.applications',
                 'screen-keyboard-enabled', 'true')
    base.command('gsettings', 'set', 'org.gnome.desktop.input-sources', 'sources',
                 "[('xkb', 'us')]")
    with contextlib.ExitStack() as stack:
        parent = stack.enter_context(base.daemon(
            'parent', [*phoc, '-C', 'parent.ini', '--socket', 'outer'],
            WAYLAND_DEBUG='server', WLR_BACKENDS='headless', WLR_HEADLESS_OUTPUTS='1'))
        base.wait_for((runtime / 'outer').is_socket, parent)
        server = stack.enter_context(base.daemon(
            'phoc', [*phoc, '-C', 'phoc.ini', '--socket', 'inner'],
            WAYLAND_DEBUG='server', WLR_BACKENDS='wayland',
            WAYLAND_DISPLAY='outer', WLR_WL_OUTPUTS='1'))
        base.wait_for((runtime / 'inner').is_socket, server)
        os.environ['WAYLAND_DISPLAY'] = 'inner'
        time.sleep(.5)
        base.mark('start')
        base.command('wlrctl', 'toplevel', 'focus', 'app_id:wlroots',
                     'title:wlroots - WL-1', WAYLAND_DISPLAY='outer')
        time.sleep(.7)
        probe_proc = stack.enter_context(base.daemon(
            'probe', [probe, str(margin)],
            WAYLAND_DEBUG='client', WAYLAND_DISPLAY='inner'))
        try:
            probe_proc.wait(timeout=10)
        except sp.TimeoutExpired:
            probe_proc.terminate()
            probe_proc.wait()
        base.mark('stop')
        time.sleep(.2)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('work', type=Path)
    ap.add_argument('result', type=Path)
    ap.add_argument('probe', type=Path)
    ap.add_argument('margin', type=int)
    args = ap.parse_args()
    w = args.work.resolve()
    if not os.environ.get('STEVIA_PRIVATE_BUS'):
        args.result.mkdir(parents=True, exist_ok=False)
        with tempfile.TemporaryDirectory(prefix='s353-occ-') as private:
            env = dict(PATH='/usr/bin:/bin', LANG='C.UTF-8', HOME=private,
                       XDG_RUNTIME_DIR=private,
                       DBUS_SYSTEM_BUS_ADDRESS='unix:path=' + private + '/no-system',
                       SYSROOT=os.environ.get('SYSROOT', '/opt/elden/arm64-sid'),
                       STEVIA_PRIVATE_BUS='1')
            return sp.call(['dbus-run-session', '--', sys.executable, *sys.argv], env=env)
    if os.environ.get('HOME') != os.environ['XDG_RUNTIME_DIR'] or 'WAYLAND_DISPLAY' in os.environ:
        raise RuntimeError('refusing to run outside private session')
    os.chdir(args.result)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    experiment(w, args.probe.resolve(), args.margin)
    return 0


if __name__ == '__main__':
    sys.exit(main())
