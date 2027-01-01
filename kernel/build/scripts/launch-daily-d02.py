#!/usr/bin/env python3
"""D02 only. --check reads local files; --rehearse only runs in the H09 sandbox.

Never create a review, edit a ledger, stage a script or choose a default device.
The signed D00/D01-only window is deliberately incompatible with this entry.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
WINDOW_SHA = '6e1d378f90a8a68051f01aeaea43d527c1de2330592aa230fe00a71e2ea05a82'


class Stop(Exception):
    pass


def require(ok, reason):
    if not ok:
        raise Stop(reason)


def digest(path):
    require(path.is_file() and path.resolve() == path, 'missing or indirect input')
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def query(*argv):
    p = sp.run(argv, stdin=sp.DEVNULL, capture_output=True, text=True, timeout=15)
    require(not p.returncode, 'host check failed')
    return p.stdout.strip()


def manifest(path, required):
    seen = set()
    for row in path.read_text().splitlines():
        sha, sep, name = row.partition('  ')
        p = ROOT / name
        require(sep and not Path(name).is_absolute() and p not in seen and
                p.is_relative_to(ROOT) and digest(p) == sha, 'invalid or changed manifest entry')
        seen.add(p)
    require(required <= seen, 'incomplete manifest')


def preflight():
    run, target, tab = (os.environ[k] for k in ('RUN', 'TARGET', 'TAB'))
    require(re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]{0,63}', run) and target and
            re.fullmatch(r'root@[A-Za-z0-9][A-Za-z0-9.-]*', tab), 'bad RUN/TARGET/TAB')
    require(not any(k in os.environ for k in ('DEV_LEASE_MODE', 'DEVICE_LOCK_HELD', 'DEV_LEASE_DIR',
                                              'DEV_LEASE_CONFIG', 'BASH_ENV', 'ENV', 'D02_RECOVER')), 'not a clean outer window')
    a = ROOT / 'kernel/build/reports/artifacts' / ('daily-' + run)
    o = ROOT / 'device/out' / ('daily-' + run)
    e, w = a / 'D02', o / 'D02'
    require(all(p.is_dir() and p.resolve() == p for p in (e, w)), 'missing D02 directories')
    previous = {'result.md', 'stdout', 'stderr', 'lease-after.json'}
    require(not any(p.name.startswith('round-') or p.name in previous
                    for d in (w, e) for p in d.iterdir()), 'previous attempt')
    ready = query('python3', '-IB', 'kernel/build/scripts/daily-acceptance.py', 'ready', '--run', run)
    require(sum(s.startswith('D02\t真机\t60min\tD01\t') for s in ready.splitlines()) == 1, 'D02 not ready')
    window = o / 'H09/window.sh'
    h09 = a / 'H09/inputs.sha256'
    require(digest(window) == WINDOW_SHA, 'wrong H09 revision')
    for card, path in [('H00', a / 'H00/source.tsv'), ('H09', window), ('H09', h09),
                       ('B01', a / 'B01/identity.tsv'), ('D00', a / 'D00/window-baseline.tsv')]:
        require(re.search(r'(?<![a-f0-9])' + digest(path) + r'(?![a-f0-9])',
                          (a / card / 'result.md').read_text()), card + ' unbound input')
    review = w / 'review.tsv'
    require(review.is_file() and review.resolve() == review, 'no review')
    expected = dict(RUN=run, TASK='D02', TARGET=target, TAB=tab, IDLE='confirmed', RECOVERY='confirmed',
                    WINDOW_SHA256=WINDOW_SHA, PROBE_SHA256=digest(w / 'probe.sh'),
                    HOOKS_SHA256=digest(w / 'hooks.sh'), INPUTS_SHA256=digest(w / 'inputs.sha256'))
    rows = review.read_text().splitlines()
    data = dict(line.split('\t') for line in rows)
    until, timeout = int(data.pop('UNTIL')), int(data.pop('PROBE_TIMEOUT'))
    now = time.time()
    require(len(rows) == len(expected) + 2 and data == expected and now + 3600 < until < now + 86400
            and timeout == 1830, 'invalid review or budget')
    manifest(h09, {window, Path(__file__).resolve()})
    manifest(w / 'inputs.sha256', {w / f for f in ('probe.sh', 'hooks.sh', 'service', 'on-device.sh',
                                                   'boot-stage.sh', 'elden-dpu-trace.service',
                                                   'identity.py', 'provision', 'ready', 'condition', 'runtime',
                                                   'hapticd', 'trace.sh', 'd02-aux.sh',
                                                   'd02-dpms-window.sh', 'd02-dpms-guard.sh',
                                                   'd02-dpms-capture.sh', 'g1-22-dpms-test.sh',
                                                   'd02-dpms.py', 'd02-render-capture.sh', 'd02-render.py',
                                                   'd02-touch-capture.sh', 'd02-touch.py')})
    return dict(os.environ, TASK='D02', A=str(a), O=str(o), W=str(w), E=str(e)), window


def rehearse(env, window):
    # This prototype has no real launch mode. The sandbox has a synthetic
    # scheduler board, a private /dev and no hardware clients or session bus.
    require(ROOT.parent == Path('/work') and Path('/in/suite').is_file() and
            Path('/mock/dev-lease').is_file() and not Path('/dev/bus').exists() and
            not Path('/run').exists() and not Path('/home').exists() and
            env['RUN'] == 'offline-fixture' and env['PATH'] == '/mock:/usr/bin', 'outside sandbox')
    serial = query('dev-lease', 'serial', env['TARGET'])
    require(serial and serial not in (env['TARGET'], env['TAB']) and
            serial == query('dev-lease', 'serial', env['TAB']),
            'device binding mismatch')
    env['SER'] = serial
    w = Path(env['W'])
    with (w / 'stdout').open('xb') as out, (w / 'stderr').open('xb') as err:
        rc = sp.run(['dev-lease', 'run', f"elden:{env['RUN']}-D02", '-s', serial, '--mode', 'critical',
                     '--ttl', '100m', '--', 'bash', str(window), 'D02'], env=env, stdin=sp.DEVNULL,
                    stdout=out, stderr=err).returncode
    try:
        status = query('dev-lease', 'status', '-s', serial, '--json')
        with (w / 'lease-after.json').open('x') as f:
            f.write(status + '\n')
        free = json.loads(status)['free'] == 1
    except (Stop, ValueError, KeyError, TypeError, OSError, sp.TimeoutExpired):
        free = False
    print(f'D02 rc={rc} lease_free={int(free)}')
    return (rc if rc >= 0 else 128 - rc) or (0 if free else 70)


def main():
    if sys.argv[1:] not in (['--check', 'D02'], ['--rehearse', 'D02']):
        print('usage: launch-daily-d02.py --check|--rehearse D02', file=sys.stderr)
        return 64
    os.umask(0o077)
    os.chdir(ROOT)
    try:
        env, window = preflight()
        if sys.argv[1] == '--check':
            print('D02 local inputs only; no lease or device checks')
            return 0
        return rehearse(env, window)
    except (Stop, KeyError, OSError, ValueError, sp.TimeoutExpired) as exc:
        # Never echo device IDs, arbitrary input or command lines.
        print('D02 stopped:', str(exc) if isinstance(exc, Stop) else type(exc).__name__, file=sys.stderr)
        return 65


if __name__ == '__main__':
    sys.exit(main())
