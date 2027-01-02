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
         'd02-dpms-capture.sh', 'd02-render-capture.sh', 'd02-touch-capture.sh',
         'd02-dpms.py', 'd02-render.py', 'd02-touch.py')
render = runpy.run_path(str(HERE / 'test-daily-d02-render.py'))
light = runpy.run_path(str(HERE / 'test-daily-d02-light.py'))
touch = runpy.run_path(str(HERE / 'test-daily-d02-touch.py'))
LAMP = light['LAMP']
PRE = ('no-consumer', 'short-dpms', 'no-render', 'no-touch')
# case, H09 exit, simulated RAM entries, ordinary returns
CASES = [(key, 65, 0, 0) for key in PRE[:2]] + [
    ('dpms-drift', 65, 1, 1), ('dpms-short', 124, 1, 1), ('dpms-put', 11, 1, 1),
    ('dpms-panel', 65, 1, 1), ('dpms-boot', 65, 1, 0), ('dpms-rc', 17, 1, 1),
    ('dpms-pll', 1, 1, 1), ('dpms-copy', 74, 1, 1), ('dpms-timeout', 124, 1, 0),
    ('dpms-lost', 255, 1, 0), ('dpms-get', 12, 1, 1), ('dpms-truncated', 74, 1, 1),
    ('dpms-busy', 75, 1, 0), ('dpms-readback', 65, 1, 0), ('dpms-both', 17, 1, 0),
    ('dpms-consumer', 65, 1, 1),
]


def cases(suite):
    extra = [('no-render', 65, 0, 0), *render['CASES']]
    lights = [('light-' + k, rc, 1, reboots) for k, (rc, reboots, _) in light['CASES'].items()]
    touches = [('no-touch', 65, 0, 0)] + [('touch-' + k, rc, 1, reboots)
                                         for k, (rc, reboots) in touch['CASES'].items()]
    return {'render': extra, 'dpms': CASES, 'light': lights, 'touch': touches}.get(
        suite, CASES + extra + lights + touches)


def install(directory):
    return [Path(shutil.copyfile(HERE / name, directory / name)) for name in FILES]


def device(case, argv, state, reply, uts, boot):
    assert Path('/mock/dev-lease').exists() and Path.cwd().parent == Path('/work')
    assert state['mode'] == 'candidate' and os.environ['BOOT_ID'] == boot
    assert os.environ['DEVICE_LOCK_HELD'] == '1'
    assert os.environ['DEV_LEASE_MODE'] == 'critical' or (os.environ['DEV_LEASE_MODE'] == 'recover' and
            argv[0] == 'ssh' and ' restore ' in argv[1])
    if argv == ['ssh', 'mktemp -d /tmp/d02-dpms.XXXXXXXXXX']:
        assert 'dpms' not in state
        state['dpms'] = '/tmp/d02-dpms.' + secrets.token_hex(5)
        Path(state['dpms']).mkdir(mode=0o700)
        reply(state['dpms'])
    tmp = Path(state['dpms'])
    if argv[0] == 'put':
        src = Path(argv[1])
        assert src.name in FILES[1:6] and argv[2:] == [str(tmp / src.name), '--mode', '600']
        assert src.read_bytes() == (HERE / src.name).read_bytes()
        if case == 'dpms-put' or (case, src.name) in (('render-put', FILES[4]), ('touch-put', FILES[5])):
            shutil.copyfile(src, argv[2] + '.dctl-new')
            reply(code=11)
        shutil.copyfile(src, argv[2])
        reply()
    if argv[0] == 'get':
        src, dst = map(Path, argv[1:])
        if src == tmp / 'render.pack':
            assert dst == Path(os.environ['W']) / 'render.pack.download' and not dst.exists()
            if case == 'render-consumer':
                (Path(os.environ['O']) / 'D02/d02-render.py').write_text('raise SystemExit(0)')
            data = src.read_bytes()
            dst.write_bytes(data[:-1] if case in ('render-get', 'render-truncated') else data)
            reply(code=12 if case == 'render-get' else 0)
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
    assert action in ('inventory', 'render', 'brightness', 'touch', 'capture', 'restore') and args[:2] == [uts, boot]
    nodes = ['card1-DSI-1', LAMP, 'renderD129']
    if action != 'render' and state.get('rendered'):
        nodes.extend(state['light'])
        if action == 'restore':
            nodes.append('dpms' if state.get('started') else 'touch' if state.get('touched') else
                         'brightness' if state.get('lit') else 'render')
    assert args[2:] == (nodes if action == 'render' or state.get('rendered') else [])
    assert os.environ['S_TIMEOUT'] == ('360' if action in ('render', 'capture') else '160' if action == 'touch' else '20')
    if action == 'render':
        assert not state.get('rendered')
        state['rendered'] = True
        if case == 'render-lost':
            state['mode'] = 'unknown'
            reply(code=255)
        if case in ('render-timeout', 'render-busy'):
            reply(code=124)
    if action == 'brightness':
        assert not state.get('lit') and state.get('rendered')
        state['lit'] = True
    if action == 'touch':
        assert state.get('lit') and not state.get('touched')
        state['touched'] = True
        if case == 'touch-lost':
            state['mode'] = 'unknown'
            reply(code=255)
        if case in ('touch-timeout', 'touch-busy'):
            reply(code=124)
    if action == 'capture':
        assert not state.get('started') and state.get('touched')
        if case == 'touch-late':
            path = Path(os.environ['W']) / 'touch.log'
            head, body = path.read_text().split('\n', 1)
            data = body.rsplit('SHA256 ', 1)[0].replace('value 1904\n', 'value 1914\n', 1)
            path.write_text(head + '\n' + data + 'SHA256 ' + hashlib.sha256(data.encode()).hexdigest() + '\n')
        state['started'] = True
        if case == 'dpms-lost':
            state['mode'] = 'unknown'
            reply(code=255)
        if case == 'dpms-timeout':
            reply(code=124)
    if action == 'restore' and case in ('dpms-busy', 'dpms-both', 'render-busy', 'render-both', 'light-busy',
                                        'touch-busy', 'touch-both'):
        # Actual nonblocking lock conflict, not a canned return code.
        import fcntl
        fd = os.open(tmp, os.O_RDONLY)
        fcntl.flock(fd, fcntl.LOCK_EX)
    fake = {'dpms-panel': 'two-connected', 'dpms-pll': 'late-pll', 'dpms-rc': 'on-rc',
            'dpms-both': 'on-rc', 'dpms-copy': 'truncated'}.get(case, 'normal')
    result = simulate(tmp, action, args, render['FAKE'].get(case, fake), case)
    if action == 'touch' and Path('/in/suite').read_text().strip() == 'wire':
        assert result.returncode == 0
        wire = runpy.run_path('/in/aux/test-daily-d02-wire.py')
        rc, data = wire['exchange'](case, 'touch', str(tmp), boot, body=result.stdout.encode())
        if case == 'resume-touch-ok':
            assert rc == 255 and not data
            state.update(mode='unknown', lost=action)
        import sys
        sys.stdout.buffer.write(data)
        reply(code=rc)
    if case.startswith('resume-'):
        # Execute the actual guard first. Lose its reply, not the request.
        kind = case.split('-')[1]
        lose = {'render': 'render', 'touch': 'touch', 'dpms': 'capture'}.get(kind, 'brightness')
        if action == lose:
            assert result.returncode == (137 if case == 'resume-dpms-stop' else 0)
            state.update(mode='unknown', lost=action)
            reply(code=255)
    receipt = result.stdout.removesuffix('\n')
    if action == 'inventory' and not result.returncode:
        state['light'] = receipt.split()[-2:]
    if action == 'touch':
        receipt = touch['alter'](case, receipt)
        if case in ('seat-lost', 'seat-orphan'):
            state['mode'] = 'unknown'
            reply(code=255)
    if action == 'brightness':
        if case == 'touch-drift':
            (Path(os.environ['O']) / 'D02/d02-touch-capture.sh').write_text('changed')
        reply(*light['alter'](tmp, case, receipt, result.returncode, state))
    if action == 'render' and not result.returncode:
        receipt = render['alter'](tmp, receipt, case)
    reply(receipt, result.returncode)


def simulate(tmp, action, args, fake, case):
    """Use the same mock bus, boot files and clock as the standalone capture tests."""
    test = runpy.run_path(str(HERE / 'test-d02-dpms-capture.py'))
    fixture = test['F']
    panel = Path('sys/class/drm/card1-DSI-1/dpms')
    backlight = Path('sys/class/backlight') / LAMP / 'bl_power'
    boot = Path('proc/sys/kernel/random/boot_id')
    tablet = Path('/tmp') / ('tablet-' + Path.cwd().name)
    if action == 'inventory':
        with fixture['sandbox'](fake) as (root, _):
            for name in ('sys', 'proc', 'run'):
                (root / name).rename(tmp / name)
        (tmp / boot).write_text(args[1] + '\n')
        light['setup'](tmp, case)
        (tmp / 'dev/dri').mkdir(parents=True)
        (tmp / 'dev/dri/renderD129').touch()
        if case == 'render-nodes':
            (tmp / 'dev/dri/renderD128').touch()

    def version(script):
        return script.replace('echo mock;', 'echo ' + args[0] + ';')

    def ring(script):
        # The same synthetic uptime and kernel log persist between probes.
        marker = "echo '[  122.000000] marker'"
        if case == 'render-gap':
            marker += "; echo '[  172.000000] GPU reset'"
        if case == 'touch-gap':
            marker += "; echo '[  250.000000] spi3.0: touch timeout'"
        if case == 'light-driver':
            marker += "; echo '[  174.000000] aw99706: write failed'"
        return script.replace('old vblank timeout', 'old GMU firmware fault').replace(
            "echo '[    2.000000] ready'", "echo '[    2.000000] ready'; " + marker).replace(
            'now=42', 'now=296')

    outer = version(ring(test['OUTER']))
    if action == 'render':
        (tmp / FILES[2]).write_text(version(fixture['STUBS']) + fixture['remap']((HERE / FILES[2]).read_text()))
        render['setup'](tmp, args[0], case, fake)
    if action == 'touch':
        touch['setup'](tmp, case)
    if action == 'capture':
        if case == 'touch-overlap':
            (tmp / 'proc/uptime').write_text('295 0\n')
        if case == 'dpms-boot':
            (tmp / boot).write_text('wrong-boot\n')
        if case == 'render-clock':
            # Inside a valid kernel snapshot (>122), but before render AFTER (172).
            (tmp / 'proc/uptime').write_text('171 0\n')
        probe = version(fixture['STUBS'])
        inner = ring(test['INNER'])
        if case == 'resume-dpms-stop':
            # Real SIGKILL in the private probe, after just the first Off.
            inner = inner.replace('sleep() {', 'sleep() { kill -KILL "$$";')
        for name, stubs in [(FILES[2], probe + inner), (FILES[3], outer)]:
            (tmp / name).write_text(stubs + fixture['remap']((HERE / name).read_text()))
    # Move mock-only files out before the real rmdir and keep the final
    # sysfs state readable. Do not help the guard clean any payload or logs.
    body = fixture['remap']((HERE / FILES[1]).read_text())
    body = body.replace('/dev/dri/', './dev/dri/').replace('[ -c "$1" ]', '[ -f "$1" ]')
    body = light['instrument'](body, tmp, action, case)
    if action == 'restore':
        tablet.mkdir()
        for name in ('sys', 'proc', 'dev', 'bin', 'run', 'calls', 'queries', 'reads', 'argv',
                     'child.egl', 'child.vk', 'gone-*'):
            for p in tmp.glob(name):
                p.rename(tablet / p.name)
        if case == 'render-readback':
            (tablet / 'dev/dri/renderD129').rename(tablet / 'dev/dri/renderD130')
        if case in ('dpms-readback', 'resume-dpms-readback'):
            (tablet / backlight).write_text('0\n')
        for name in ('sys', 'proc', 'dev'):
            body = body.replace('./' + name + '/', str(tablet / name) + '/')
    # Use real pwd and flock, stub only root ownership and hardware calls.
    helpers = outer[outer.index('stat()'):].replace('stat() { echo 0:700; }',
        'stat() { if [ "$*" = "-c %u:%a ." ]; then echo 0:700; else command stat "$@"; fi; }')
    (tmp / FILES[1]).write_text(helpers + body)
    env = dict(PATH='./bin:/usr/bin', CASE=fake, FAULT=case.removeprefix('light-'),
               PANEL=str(panel), BL_FILE=str(backlight), DEST=':1.42')
    seat = action == 'touch' and Path('/in/suite').read_text().strip() == 'seat'
    if seat:
        runpy.run_path('/in/aux/test-daily-d02-seat.py')['reader'](tmp, case, env)
    return sp.run(['sh', './' + FILES[1], action, *args], cwd=tmp, env=env, timeout=150 if seat else 7,
                  stdin=sp.DEVNULL, stdout=sp.PIPE, text=True)


def verify(key, env, calls, events, must):
    path = Path(env['W']) / 'round-1/candidate'
    args = [a for tool, a in calls if tool == 'device-ctl' and '/tmp/d02-dpms.' in ' '.join(a)]
    if key == 'ok' or key.startswith('touch-'):
        touch['verify'](key, env, args, events, must)
        if key != 'ok':
            return
    if key == 'ok' or key.startswith('light-'):
        light['verify'](key, env, args, events, must)
        if key != 'ok':
            return
    if key == 'ok' or key.startswith('render-'):
        render['verify'](key, env, args, events, must)
        if key != 'ok':
            return
    if key == 'ok' or key.startswith('dpms-'):
        args = [a for a in args if not a[1].endswith('/render.pack')]
        early = key in ('dpms-drift', 'dpms-put', 'dpms-short', 'dpms-panel')
        must(sum(' capture ' in a[-1] for a in args) == int(not early), 'single-capture')
        must(sum(a[0] == 'get' for a in args) == (0 if early or key in ('dpms-boot', 'dpms-timeout', 'dpms-lost')
                                                else 5 if key in ('dpms-copy', 'dpms-rc', 'dpms-both') else 4), 'get-count')
        if key == 'dpms-drift':
            must(not args, 'drift-before-upload')
            return
        tmp = Path((path / 'remote').read_text().split()[1])
        must(tmp.exists() == (key in ('dpms-busy', 'dpms-both', 'dpms-boot', 'dpms-lost', 'dpms-timeout',
                                      'dpms-readback')), 'remote-cleanup')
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
            must('PLL review after.log:6' in (path / 'verdict').read_text(), 'after-teardown')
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
                must((path / 'restore.log').read_text() == f'restore=card1-DSI-1 {LAMP} Off 4 renderD129 913 913\nremoved\n', 'off-readback')
                for line in (path / 'receipt').read_text().splitlines()[1:]:
                    want, name = line.split()
                    must(hashlib.sha256((path / name).read_bytes()).hexdigest() == want, 'receipt-sha')
    elif key not in ('unstage-fail', 'blank-split', 'blank-stale', 'blank-missing'):
        must(not args, 'no-dpms-on-prior-failure')
