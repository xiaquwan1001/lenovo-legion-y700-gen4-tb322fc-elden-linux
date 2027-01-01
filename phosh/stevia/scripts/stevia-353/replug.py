#!/usr/bin/env python3
"""Prepare private copies of run.py and busname-hold.py for the S1 timing probes."""
import os
from pathlib import Path
import re
import subprocess as sp
import sys
import time


def prepare():
    src = Path(__file__).resolve().parent
    if Path.cwd() == src:
        sys.exit('run prepare in a fresh temporary directory')
    # Keep the original nested setup, initial WL-1 enter check, daemon cleanup
    # and --allow-replacement. Only substitute the withdraw-name stimulus.
    run = (src / 'run.py').read_text()
    anchor = "            if case in ('withdraw', 'withdraw-zero', 'withdraw-name'):"
    hook = """            if case == 'withdraw-name':
                from replug import exercise
                exercise(w, stack, client, check, randr, mark, command, daemon, wait_for, wait_log)
            elif case in ('withdraw', 'withdraw-zero'):"""
    hold = (src / 'busname-hold.py').read_text()
    request = 'reply = conn.call_sync('
    if run.count(anchor) != 1 or hold.count(request) != 1:
        sys.exit('fixture changed; review anchors')
    arm = """from pathlib import Path
import time
print('armed', flush=True)
while not Path('request').exists():
    time.sleep(.001)
"""
    for name, body in [('replug-run.py', run.replace(anchor, hook)),
                       ('replug-hold.py', hold.replace(request, arm + request)),
                       ('replug.py', Path(__file__).read_text())]:
        with open(name, 'x') as f:
            f.write(body)


def exercise(w, stack, client, check, randr, mark, command, daemon, wait_for, wait_log):
    if os.environ.get('STEVIA_PRIVATE_BUS') != '1' or os.environ.get('WAYLAND_DISPLAY') != 'inner':
        raise RuntimeError('private run.py session required')
    mode = Path.cwd().name.split('-')[1]
    if mode not in ('burst', 'mapped', 'closed', 'newim', 'healthy'):
        raise ValueError(mode)
    double = mode in ('burst', 'mapped')
    if not double:
        helper = stack.enter_context(daemon('busname', [sys.executable, str(Path(__file__).with_name('replug-hold.py'))]))
        wait_for(lambda: b'armed' in Path('busname.log').read_bytes(), helper, timeout=5)

    def close(name):
        mark('close-' + name)
        command('wlrctl', 'toplevel', 'close', 'app_id:wlroots', 'title:wlroots - ' + name,
                WAYLAND_DISPLAY='outer')

    pos = os.path.getsize('osk.log')
    if mode != 'healthy':
        close('WL-1')
        wait_log(rb'zwlr_layer_surface_v1#\d+\.closed\(', client, pos)
    if double:
        if mode == 'mapped':
            role = wait_log(rb'get_layer_surface\(.*?, wl_surface#(\d+), .*"osk"', client, pos)[0]
            wait_log(rb'wl_surface#' + role + rb'\.enter\(wl_output#', client, pos)
        close('WL-2')
        time.sleep(1)
        if randr().strip():
            raise RuntimeError('heads remain')
        mark('zero')
        # --on can only enable a head known to output-management. Do not
        # infer hotplug from return code, or substitute restarting Phoc.
        try:
            randr('--output', 'WL-2', '--on')
            mark('on-rc0')
        except sp.CalledProcessError as exc:
            mark('on-rc' + str(exc.returncode))
        time.sleep(2)
        if randr().strip():
            raise RuntimeError('head returned; inspect registry before classifying')
        mark('still-zero')
        check()
        return

    if mode == 'newim':
        wait_log(rb'\.get_input_method\(', client, pos)
    mark('request')
    Path('request').touch(exist_ok=False)
    wait_for(lambda: b'owned=1' in Path('busname.log').read_bytes(), helper, timeout=5)
    mark('owned')
    wait_log(rb'Has DBus name: 0', client, pos)
    time.sleep(.7)
    check()
    pos = os.path.getsize('osk.log')
    mark('release')
    helper.terminate()
    helper.wait(timeout=4)
    wait_log(rb'Has DBus name: 1', client, pos)
    wait_log(rb'zwp_input_method_v2#\d+\.activate\(', client, pos)
    mark('reactivated')
    time.sleep(2)
    if mode == 'healthy':
        geo = randr()
        if not all(n in geo for n in ('WL-1', 'WL-2')):
            raise RuntimeError(geo)
    else:
        randr('--output', 'WL-2', '--transform', '90')
        time.sleep(3.5)
        geo = randr()
        if 'WL-1' in geo or 'WL-2' not in geo or 'Transform: 90' not in geo:
            raise RuntimeError(geo)
        size = re.search(r'(\d+)x(\d+) px \(current\)', geo)
        scale = float(re.search(r'Scale: ([0-9.]+)', geo)[1])
        width, height = (round(int(n) / scale) for n in size.groups())
        mark('input')
        command(w / 'click', str(width // 2), str(height - 40), str(width), str(height), '1')
        time.sleep(1)
        mark('input-done')
    check()


if __name__ == '__main__':
    prepare()
