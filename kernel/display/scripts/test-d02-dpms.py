#!/usr/bin/env python3
"""Run the current isolated probe fixture, then exercise the offline consumer CLI."""
import csv
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
FIXTURE = runpy.run_path(str(HERE / 'test-g1-22-dpms.py'))
BOOT = '11111111-2222-4333-8444-555555555555'
OLD = '[    1.000000] DSI PLL(0) lock failed\n[    2.000000] ready\n'
BEFORE = f'BEFORE boot_id={BOOT} uptime=41 rc=0\n' + OLD
# The 20-pair probe finishes at 202. Exercise messages outside its own counters.
LATE = '[  202.500000] normal\n'
AFTER = f'AFTER boot_id={BOOT} uptime=203 rc=0\n' + OLD + LATE


def capture(case='normal', cycles=20, code=0, **kw):
    # Reuse the existing remapped /sys, /proc, /run and allowlisted PATH.
    # Only change its fake clock. Record stdout AND actual returncode, not DONE.
    check = FIXTURE['check']
    clock = '''
    now=42
    sleep() { now=$((now + $1)); echo "$now 0" > proc/uptime; }
    '''
    result = check(FIXTURE['PROBE'].read_text(), case, code, cycles=cycles, extra_stubs=clock, **kw)
    return {'probe.log': result.stdout, 'probe.rc': f'{result.returncode}\n',
            'before.log': BEFORE, 'after.log': AFTER}


def change(files, old, new, name='probe.log'):
    if files[name].count(old) != 1:
        raise AssertionError(old)
    return {**files, name: files[name].replace(old, new)}


def test(label, files, error='', pairs=20):
    with tempfile.TemporaryDirectory(prefix='d02-dpms-') as tmp:
        root = Path(tmp)
        for name, value in files.items():
            if value is not None:
                (root / name).write_text(value, encoding='utf-8')
        consume(label, root, error, pairs)


def consume(label, root, error, pairs):
    p = subprocess.run([sys.executable, '-IB', HERE / 'd02-dpms.py', root,
                        '--uts', 'mock', '--boot-id', BOOT,
                        '--connector', 'card1-DSI-1', '--backlight', 'panel'],
                       env={}, capture_output=True, text=True, timeout=5)
    if p.returncode != int(bool(error)) or error not in p.stderr:
        raise AssertionError((label, p.returncode, p.stdout, p.stderr))
    with (root / 'dpms.tsv').open(newline='') as out:
        rows = list(csv.DictReader(out, delimiter='\t'))
    verdict = 'REJECT' if error else 'OFFLINE_ONLY'
    if len(rows) != pairs or any(r['bundle_verdict'] != verdict for r in rows):
        raise AssertionError((label, rows))
    for i, row in enumerate(rows, 1):
        if not error and list(row.values()) != [str(i), 'card1-DSI-1', 'panel', '0', 'Off',
                                               '4', '0', 'On', '0', '0', verdict]:
            raise AssertionError((label, row))
    if label == 'first-error' and (rows[0]['on_rc'], rows[0]['probe_rc']) != ('17', '17'):
        raise AssertionError(rows)
    print(f'{label:20} rc={p.returncode}', p.stderr.strip() or p.stdout.strip())


def test_brightness():
    remote = '/tmp/d02-dpms.1234567890'
    header = f'D02B1 {remote} mock {BOOT} card1-DSI-1 aw99706-backlight renderD129 1024 9:81'
    log = '\n'.join([header, 'BASE 1024 1024 1024 4095 On 0 203.03', 'LOW 512 512 512 4095 On 0 204.05',
                     'MID 2048 2048 2048 4095 On 0 205.05', 'HIGH 3072 3072 3072 4095 On 0 206.06',
                     'RESTORED 1024 1024 1024 4095 On 0 207.20', 'END 0 0', ''])
    variants = [('1024 9:81', '1025 9:81'), ('9:81', '9:80'), (BOOT, BOOT[::-1]), ('card1-', 'card2-'),
                ('4095', '4094'), ('On 0', 'On 4'), ('512 512 512', '512 511 512'),
                ('2048 2048 2048', '2048 2048 511'), ('RESTORED 1024 1024 1024', 'RESTORED 1024 1024 512'),
                ('203.03', '202.99'), ('205.05', '205.04'), ('END 0 0', 'END 0 0\nEND 0 0'),
                ('END 0 0\n', 'END 0 0'), ('END 0 0', 'END 0 0\0'), ('\n', '\r\n')]
    with tempfile.TemporaryDirectory(prefix='d02-light-') as tmp:
        root = Path(tmp)
        raw, rc, out = (root / ('brightness.' + suffix) for suffix in ('log', 'rc', 'tsv'))
        (root / 'after.log').write_text(AFTER)
        cmd = [sys.executable, '-IB', HERE / 'd02-dpms.py', root / 'dpms', '--brightness-only',
               '--brightness', remote, 'renderD129', '1024', '9:81', '--uts', 'mock', '--boot-id', BOOT,
               '--connector', 'card1-DSI-1', '--backlight', 'aw99706-backlight',
               '--render-after', root / 'after.log', '--out', out]

        def check(data, status, expected):
            raw.write_text(data)
            rc.write_text(f'{status}\n')
            p = subprocess.run(cmd, env={}, capture_output=True, text=True, timeout=5)
            if p.returncode != expected or (expected and 'REJECT' not in p.stderr):
                raise AssertionError((data, status, p))

        check(log, 0, 0)
        valid = out.read_bytes()
        check(log, 0, 1)
        if valid.count(b'OFFLINE_ONLY') != 5 or out.read_bytes() != valid:
            raise AssertionError('lost or replaced brightness evidence')
        out.unlink()
        check(log, 124, 1)
        for old, new in variants:
            check(log.replace(old, new, 1), 0, 1)
        if out.exists():
            raise AssertionError('published rejected brightness receipt')
        print(f'brightness: one valid, {len(variants)+2} rejected')


def main():
    test_brightness()
    good = capture()
    test('current-20', good)
    test('short-19', capture(cycles=19), 'CYCLE_20_OFF', 19)
    test('extra-21', capture(cycles=21), 'AFTER_VBLANK')
    test('on-error-pass', capture('on-rc', code=17, completed=1), 'CYCLE_1_ON_RC=17', 1)
    test('first-error', capture('two-errors', code=17, completed=1, final='Off 4 FAIL',
                                lines=['FINAL_OFF_RC=19']), 'CYCLE_1_ON_RC=17', 1)
    off = 'CYCLE_1_OFF_RC=0 OFF_DPMS=Off OFF_BL_POWER=4\n'
    on = 'CYCLE_1_ON_RC=0 ON_DPMS=On ON_BL_POWER=0\n'
    for label, old, new, error, pairs in (
            ('reverse-phases', off + on, on + off, 'CYCLE_1_OFF', 0),
            ('missing-on', on, '', 'CYCLE_1_ON', 0),
            ('off-bl', off, off.replace('POWER=4', 'POWER=na'), 'CYCLE_1_OFF_BL_POWER', 1),
            ('on-dpms', on, on.replace('DPMS=On', 'DPMS=Off'), 'CYCLE_1_ON_DPMS', 1),
            ('repeat', 'CYCLE_2_OFF', 'CYCLE_1_OFF', 'CYCLE_2_OFF', 1),
            ('out-of-order', 'CYCLE_4_ON', 'CYCLE_5_ON', 'CYCLE_4_ON', 3),
            ('wrong-card', 'card1-DSI-1', 'card0-DSI-1', 'DRM_CONNECTOR', 0),
            ('wrong-short', '\nCONN=DSI-1', '\nCONN=DSI-2', 'CONN=', 0),
            ('wrong-backlight', 'BACKLIGHT=panel', 'BACKLIGHT=other', 'BACKLIGHT=', 0),
            ('starts-off', 'DPMS_BEFORE=On', 'DPMS_BEFORE=Off', 'DPMS_BEFORE', 0),
            ('off-rc', 'CYCLE_7_OFF_RC=0', 'CYCLE_7_OFF_RC=23', 'CYCLE_7_OFF_RC=23', 7),
            ('off-dpms', 'CYCLE_9_OFF_RC=0 OFF_DPMS=Off', 'CYCLE_9_OFF_RC=0 OFF_DPMS=On',
             'CYCLE_9_OFF_DPMS=On', 9),
            ('on-bl', 'ON_BL_POWER=0\nAFTER', 'ON_BL_POWER=4\nAFTER', 'CYCLE_20_ON_BL', 20),
            ('final-request', 'FINAL_OFF_RC=0', 'FINAL_OFF_RC=19', 'FINAL_OFF_RC', 20),
            ('final-dpms', 'FINAL_DPMS=Off', 'FINAL_DPMS=On', 'FINAL_DPMS', 20),
            ('final-bl', 'FINAL_BL_POWER=4', 'FINAL_BL_POWER=0', 'FINAL_BL_POWER', 20),
            ('teardown', 'TEARDOWN=PASS', 'TEARDOWN=FAIL', 'TEARDOWN', 20),
            ('early-end', 'UPTIME_AFTER=202', 'UPTIME_AFTER=45', 'short uptime', 20),
            ('truncated', 'DONE\n', '', 'DONE', 20),
            ('concatenated', 'DONE\n', 'DONE\nDONE\n', 'extra data', 20),
            ('counter-rollback', 'BASE_VBLANK=0', 'BASE_VBLANK=1', 'VBLANK 1->0', 20),
            ('no-count', 'BASE_VBLANK=0', 'BASE_VBLANK=', 'BASE_VBLANK', 0)):
        test(label, change(good, old, new), error, pairs)
    for key in ('VBLANK', 'PPM', 'DPU_WAIT'):
        test(key, change(good, f'AFTER_{key}=0', f'AFTER_{key}=1'), f'{key} 0->1')
    for name in ('probe.rc', 'before.log', 'after.log'):
        test('missing-' + name, {**good, name: None}, name, 0 if name == 'probe.rc' else 20)
    test('bad-rc', {**good, 'probe.rc': '0\n1\n'}, 'invalid probe.rc', 0)
    test('process-only', {**good, 'probe.rc': '17\n'}, 'probe.rc=17')
    test('empty', {**good, 'before.log': ''}, 'before.log')
    test('failed-snapshot', change(good, 'rc=0', 'rc=1', 'after.log'), 'insufficient')
    test('boot', change(good, BOOT, '0' + BOOT[1:], 'after.log'), 'coverage')
    test('borrowed-probe', change(good, BOOT, '0' + BOOT[1:]), 'window identity', 0)
    test('wrong-uts', change(good, 'UNAME=mock', 'UNAME=other'), 'window identity', 0)
    test('other-window', {k: v.replace(BOOT, '0' + BOOT[1:]) for k, v in good.items()},
         'window identity', 0)
    test('unknown-boot', change(good, BOOT, '0' * 8 + '-0000-0000-0000-' + '0' * 12),
         'empty boot identity', 0)
    test('missing-pid', change(good, 'PHOC_PID=234', 'PHOC_PID=none'), 'PHOC_PID', 0)
    test('wrong-display', change(good, 'wayland-0', 'wayland-1'), 'WAYLAND_DISPLAY', 0)
    test('too-early', change(good, 'uptime=203', 'uptime=201', 'after.log'), 'coverage')
    test('rotated', change(good, 'ready', 'other', 'after.log'), 'prefix')
    test('bad-record', change(good, LATE, '???\n', 'after.log'), 'invalid record')
    test('future-record', change(good, '2.000000', '92.000000', 'before.log'), 'future record')
    test('quiet', change(good, LATE, '', 'after.log'))
    blank = {k: v.replace('failed\n[', 'failed\n\n[') for k, v in good.items()}
    test('blank-between', blank)
    test('blank-removed', {**blank, 'after.log': AFTER}, 'prefix')
    test('blank-then-error', change(blank, 'normal', 'vblank', 'after.log'), 'review after.log:5')
    for label, body in [('leading', '\n' + OLD), ('trailing', OLD + '\n'), ('only', '\n'),
                        ('consecutive', OLD.replace('failed\n', 'failed\n\n\n')),
                        ('spaces', OLD.replace('failed\n', 'failed\n   \n'))]:
        test('blank-' + label, change(good, OLD, body, 'before.log'), 'invalid record')
    # Same pre-existing errors in both snapshots are not new. Probe must agree.
    old = {k: v.replace('ready', 'vblank timeout') for k, v in good.items()}
    test('probe-undercount', old, 'independent=1')
    test('old-consistent', {**old, 'probe.log': old['probe.log'].replace('VBLANK=0', 'VBLANK=1')})
    for label, msg, error in [('pll', 'DSI PLL(0) lock failed', 'PLL'),
                              ('pixel', 'clk_set_rate(pixel_clk) = -22', 'PIXEL'),
                              ('pixel-clock', 'failed to set pixel clock', 'PIXEL'),
                              ('pixel-clk', 'pixel clk, -22', 'PIXEL'),
                              ('pclk', 'disp_cc_mdss_pclk1_clk_src failed', 'PIXEL'),
                              ('vblank', 'vblank wait timed out', 'VBLANK'),
                              ('commit', 'wait for commit done returned -110', 'VBLANK'),
                              ('late-ppm', 'PPM init failed', 'PPM')]:
        test(label, change(good, 'normal', msg, 'after.log'), f'{error} review after.log:4')


if __name__ == '__main__':
    main()
