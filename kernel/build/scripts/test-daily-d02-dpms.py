"""H09 bwrap fixture only. Dispatch fixed argv, never evaluate an SSH string."""
from pathlib import Path
import csv
import hashlib
import os
import runpy
import shutil
import subprocess as sp
import secrets

HERE = Path('/in/dpms')
FILES = ('d02-dpms-window.sh', 'd02-dpms-guard.sh', 'g1-22-dpms-test.sh',
         'd02-dpms-capture.sh', 'd02-dpms.py')
PRE = ('no-consumer', 'short-dpms')
# case, H09 exit, simulated RAM entries, ordinary returns
CASES = [(key, 65, 0, 0) for key in PRE] + [
    ('dpms-drift', 65, 1, 1), ('dpms-short', 124, 1, 1), ('dpms-put', 11, 1, 1),
    ('dpms-panel', 65, 1, 1), ('dpms-boot', 65, 1, 0), ('dpms-rc', 17, 1, 1),
    ('dpms-pll', 1, 1, 1), ('dpms-copy', 74, 1, 1), ('dpms-timeout', 124, 1, 0),
    ('dpms-lost', 255, 1, 0), ('dpms-get', 12, 1, 1), ('dpms-truncated', 74, 1, 1),
    ('dpms-busy', 75, 1, 0), ('dpms-readback', 65, 1, 0), ('dpms-both', 17, 1, 0),
    ('dpms-consumer', 65, 1, 1),
]


def install(directory):
    return [Path(shutil.copyfile(HERE / name, directory / name)) for name in FILES]


def device(case, argv, state, reply, uts, boot):
    assert Path('/mock/dev-lease').exists() and Path.cwd().parent == Path('/work')
    assert state['mode'] == 'candidate' and os.environ['BOOT_ID'] == boot
    assert os.environ['DEVICE_LOCK_HELD'] == '1' and os.environ['DEV_LEASE_MODE'] == 'critical'
    if argv == ['ssh', 'mktemp -d /tmp/d02-dpms.XXXXXXXXXX']:
        assert 'dpms' not in state
        state['dpms'] = '/tmp/d02-dpms.' + secrets.token_hex(5)
        Path(state['dpms']).mkdir(mode=0o700)
        reply(state['dpms'])
    tmp = Path(state['dpms'])
    if argv[0] == 'put':
        src = Path(argv[1])
        assert src.name in FILES[1:4] and argv[2:] == [str(tmp / src.name), '--mode', '600']
        assert src.read_bytes() == (HERE / src.name).read_bytes()
        if case == 'dpms-put':
            shutil.copyfile(src, argv[2] + '.dctl-new')
            reply(code=11)
        shutil.copyfile(src, argv[2])
        reply()
    if argv[0] == 'get':
        src, dst = map(Path, argv[1:])
        assert src.parent == tmp / 'dpms' and dst == Path(os.environ['W']) / 'dpms' / (src.name + '.download')
        assert not dst.exists()
        if case == 'dpms-consumer' and src.name == 'after.log':
            (Path(os.environ['O']) / 'D02/d02-dpms.py').write_text('raise SystemExit(0)')
        data = src.read_bytes()
        if src.name == 'after.log' and case in ('dpms-get', 'dpms-truncated'):
            data = data[:-1]
        dst.write_bytes(data)
        reply(code=12 if case == 'dpms-get' and src.name == 'after.log' else 0)
    assert argv[0] == 'ssh'
    cmd = argv[1]
    guard = FILES[1]
    if case == 'dpms-put':
        assert cmd == f'rm -f -- {tmp}/{guard}.dctl-new {tmp}/{guard} && rmdir {tmp} && test ! -e {tmp}'
        (tmp / (guard + '.dctl-new')).unlink()
        tmp.rmdir()
        reply()
    prefix = f'cd {tmp} && sh ./{guard} '
    assert cmd.startswith(prefix)
    action, *args = cmd[len(prefix):].split()
    assert action in ('inventory', 'capture', 'restore') and args[:2] == [uts, boot]
    assert args[2:] == (['card1-DSI-1', 'panel'] if action == 'capture' or
                        action == 'restore' and state.get('started') else [])
    assert os.environ['S_TIMEOUT'] == ('360' if action == 'capture' else '20')
    if action == 'capture':
        assert not state.get('started')
        state['started'] = True
        if case == 'dpms-lost':
            state['mode'] = 'unknown'
            reply(code=255)
        if case == 'dpms-timeout':
            reply(code=124)
    if action == 'restore' and case in ('dpms-busy', 'dpms-both'):
        # Actual nonblocking lock conflict, not a canned return code.
        import fcntl
        fd = os.open(tmp, os.O_RDONLY)
        fcntl.flock(fd, fcntl.LOCK_EX)
    fake = {'dpms-panel': 'two-connected', 'dpms-pll': 'late-pll', 'dpms-rc': 'on-rc',
            'dpms-both': 'on-rc', 'dpms-copy': 'truncated'}.get(case, 'normal')
    result = simulate(tmp, action, args, fake, case)
    reply(result.stdout.removesuffix('\n'), result.returncode)


def simulate(tmp, action, args, fake, case):
    """Use the same mock bus, boot files and clock as the standalone capture tests."""
    test = runpy.run_path(str(HERE / 'test-d02-dpms-capture.py'))
    fixture = test['F']
    panel = Path('sys/class/drm/card1-DSI-1/dpms')
    backlight = Path('sys/class/backlight/panel/bl_power')
    boot = Path('proc/sys/kernel/random/boot_id')
    tablet = Path('/tmp') / ('tablet-' + Path.cwd().name)
    if action == 'inventory':
        with fixture['sandbox'](fake) as (root, _):
            for name in ('sys', 'proc', 'run'):
                (root / name).rename(tmp / name)
        (tmp / boot).write_text(args[1] + '\n')
    outer = test['OUTER'].replace('echo mock;', 'echo ' + args[0] + ';')
    if action == 'capture':
        if case == 'dpms-boot':
            (tmp / boot).write_text('wrong-boot\n')
        probe = fixture['STUBS'].replace('echo mock;', 'echo ' + args[0] + ';')
        for name, stubs in [(FILES[2], probe + test['INNER']), (FILES[3], outer)]:
            file = tmp / name
            file.write_text(stubs + fixture['remap'](file.read_text()))
    # Move mock-only files out before the real rmdir and keep the final
    # sysfs state readable. Do not help the guard clean any payload or logs.
    body = fixture['remap']((HERE / FILES[1]).read_text())
    if action == 'restore':
        tablet.mkdir()
        for name in ('sys', 'proc', 'run', 'calls', 'queries', 'reads'):
            if (tmp / name).exists():
                (tmp / name).rename(tablet / name)
        if case == 'dpms-readback':
            (tablet / backlight).write_text('0\n')
        for name in ('sys', 'proc'):
            body = body.replace('./' + name + '/', str(tablet / name) + '/')
    # Use real pwd and flock, stub only root ownership and hardware calls.
    (tmp / FILES[1]).write_text(outer[outer.index('stat()'):] + body)
    env = dict(PATH='/usr/bin', CASE=fake, PANEL=str(panel), BL_FILE=str(backlight), DEST=':1.42')
    return sp.run(['sh', './' + FILES[1], action, *args], cwd=tmp, env=env, timeout=7,
                  stdin=sp.DEVNULL, stdout=sp.PIPE, text=True)


def verify(key, env, calls, events, must):
    path = Path(env['W']) / 'round-1/candidate'
    args = [a for tool, a in calls if tool == 'device-ctl' and '/tmp/d02-dpms.' in ' '.join(a)]
    if key == 'ok' or key.startswith('dpms-'):
        early = key in ('dpms-drift', 'dpms-put', 'dpms-short', 'dpms-panel')
        must(sum(' capture ' in a[-1] for a in args) == int(not early), 'single-capture')
        must(sum(a[0] == 'get' for a in args) == (0 if early or key in ('dpms-boot', 'dpms-timeout', 'dpms-lost')
                                                else 5 if key in ('dpms-copy', 'dpms-rc', 'dpms-both') else 4), 'get-count')
        if key == 'dpms-drift':
            must(not args, 'drift-before-upload')
            return
        tmp = Path((path / 'remote').read_text().split()[1])
        must(tmp.exists() == (key in ('dpms-busy', 'dpms-both', 'dpms-boot', 'dpms-lost')), 'remote-cleanup')
        must(sum(' restore ' in a[-1] for a in args) == int(key not in ('dpms-put', 'dpms-lost')), 'restore-once')
        if key in ('dpms-busy', 'dpms-both', 'dpms-boot', 'dpms-readback', 'dpms-timeout'):
            must('D02 cleanup unconfirmed; quarantine' in events, 'quarantine')
        if key == 'dpms-consumer':
            must(not (path / 'verdict').exists() and (path / 'consume.rc').read_text() == '65\n', 'late-drift')
        if key == 'dpms-both':
            must('exit\t17\trestore\t75' in events, 'preserve-first-error')
        if key in ('dpms-get', 'dpms-truncated'):
            must(not (path / 'dpms/after.log').exists() and (path / 'dpms/after.log.download').exists(), 'no-publish')
        if key == 'dpms-pll':
            must('PLL review after.log:5' in (path / 'verdict').read_text(), 'after-teardown')
        if key == 'dpms-copy':
            must((path / 'dpms/after.raw').exists() and not (path / 'dpms/after.log').exists(), 'partial-ring')
        if key == 'ok' or key in ('dpms-rc', 'dpms-pll', 'dpms-both'):
            with (Path(env['E']) / 'round-1/candidate/dpms.tsv').open() as f:
                rows = list(csv.DictReader(f, delimiter='\t'))
            ok = key == 'ok'
            must(len(rows) == (20 if ok or key == 'dpms-pll' else 1), 'pairs')
            must(all(r['bundle_verdict'] == ('OFFLINE_ONLY' if ok else 'REJECT') for r in rows), 'verdict')
            if ok:
                must(Path('/tmp/tablet-D02-ok/calls').read_text().splitlines() == ['true', 'false'] * 20 + ['true'], 'requests')
                must((path / 'restore.log').read_text() == 'restore=card1-DSI-1 panel Off 4\nremoved\n', 'off-readback')
                for line in (path / 'receipt').read_text().splitlines()[1:]:
                    want, name = line.split()
                    must(hashlib.sha256((path / name).read_bytes()).hexdigest() == want, 'receipt-sha')
    elif key not in ('unstage-fail', 'blank-split', 'blank-stale', 'blank-missing'):
        must(not args, 'no-dpms-on-prior-failure')
