#!/usr/bin/env python3
"""Offline source review only. Never create a daily tree, approvals or runnable files."""
import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'device/out'
B = 'kernel/build/'
S = B + 'scripts/'
A = B + 'reports/artifacts/daily-elden-'
BASE = A + '20261230T044140Z/H09/window.sh'
DIFF = A + '20261231T004626Z/H09/window.sh.diff.txt'
FIX = A + '20261231T020934Z/D01/fixture/'
EARLY = A + '20261231T080901Z/'
WAKE = A + '20261231T082443Z/H09/wake.patch'
OLD = A + '20261231T090126Z/H09/'
PATCH = B + 'patches/daily-d02/window.patch'
LAUNCH = S + 'launch-daily-d02.py'
EXTRA = 'distro/packaging/elden-userland/extra/'
DISPLAY = 'kernel/display/scripts/'
# Keys are filenames in the launcher's D02 manifest, not a staging list.
SUPPORT = {
    'hooks.sh': S + 'd02-hooks.sh', 'd02-aux.sh': S + 'd02-aux.sh',
    'runtime': S + 'check-elden-daily-runtime.sh', 'trace.sh': DISPLAY + 'dpu-flush-trace.sh',
    'boot-stage.sh': 'kernel/display/reports/artifacts/dpu-flush-20261231T011320Z/fixture/boot-stage.sh.txt',
    'identity.py': 'kernel/wifi-bt/scripts/elden-bt-identity.py',
    'provision': 'kernel/wifi-bt/scripts/elden-bt-provision.sh',
    'ready': EXTRA + 'usr/local/sbin/elden-sensorspd-ready',
    'condition': EXTRA + 'etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf',
    'hapticd': 'kernel/haptics/scripts/elden-hapticd.c',
    'd02-dpms-window.sh': S + 'd02-dpms-window.sh',
    **{n: FIX + n for n in ('on-device.sh', 'service', 'elden-dpu-trace.service')},
    **{n: DISPLAY + n for n in ('d02-dpms-guard.sh', 'd02-dpms-capture.sh', 'g1-22-dpms-test.sh',
                               'd02-dpms.py', 'd02-render-capture.sh', 'd02-render.py',
                               'd02-touch-capture.sh', 'd02-touch.py')},
}
SOURCES = sorted({BASE, DIFF, FIX + 'probe.sh', FIX + 'hooks.sh', EARLY + 'H09/probe.sh.txt',
                  EARLY + 'D00/diagnosis/frame.sh.txt', WAKE, OLD + 'sensor.patch', OLD + 'launch.sh.txt',
                  OLD + 'inputs.sha256', OLD + 'guard.sh.txt', OLD + 'sensor.sh.txt', PATCH, LAUNCH,
                  *SUPPORT.values()})
# SHA256 of sorted '<sha256>  <repo-relative path>\n' rows, including consumers.
PIN = 'c9f34228fb3e6bda0a60b137c37aaf12cf40efbe22aad6b41761013f312a8e55'
REFERENCE = '551c1dca9d626c3f274f1110fcf47d18b57cbc4a8670a9833eae47aa9ec85299'
ENV = {'PATH': '/usr/bin:/bin', 'LC_ALL': 'C', 'GIT_NO_LAZY_FETCH': '1',
       'GIT_NO_REPLACE_OBJECTS': '1', 'GIT_TERMINAL_PROMPT': '0'}


class Stop(Exception):
    pass


def need(ok, reason):
    if not ok:
        raise Stop(reason)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def cmd(*args, cwd=ROOT, data=b''):
    return sp.run(args, cwd=cwd, input=data, env=ENV, check=True,
                  capture_output=True, timeout=10).stdout


def snapshot(tree):
    # Neither git filters nor untracked neighbors are inputs. Read a single HEAD.
    commit = cmd('git', 'rev-parse', '--verify', 'HEAD').decode().strip()
    files = {}
    for name in SOURCES:
        path = tree / name
        need(path.resolve() == path and path.is_file(), 'missing/indirect: ' + name)
        blob = cmd('git', 'cat-file', 'blob', commit + ':' + name)
        need(path.read_bytes() == blob, 'worktree drift: ' + name)
        files[name] = blob
    return files


def apply(work, patch, targets):
    # Split mixed archives before patch sees them. No mock or arbitrary filename.
    parts = re.split(rb'(?m)(?=^--- a/)', patch)
    need(not parts[0], 'unexpected patch prefix')
    seen = []
    for part in parts[1:]:
        name = part.splitlines()[0][6:].decode()
        need(part.startswith(f'--- a/{name}\n+++ b/{name}\n'.encode()), 'renamed patch target')
        if name not in targets:
            continue
        seen.append(name)
        cmd('patch', '-p1', '--batch', '--forward', '--fuzz=0', '--no-backup-if-mismatch',
            cwd=work, data=part)
    need(seen == targets, 'unexpected patch sections')


def vk218(data):
    return data.replace(b'vk217', b'vk218').replace(b'g304cfe78173c', b'g5cedc06ef711')


def reconstruct(src, work):
    for card in ('H09', 'D00', 'D02'):
        (work / card).mkdir()
    window = work / 'H09/window.sh'
    probe = work / 'D00/probe.sh'
    ref = work / 'D02/hooks.sh'
    window.write_bytes(src[BASE])
    probe.write_bytes(vk218(src[FIX + 'probe.sh']))
    ref.write_bytes(src[FIX + 'hooks.sh'])
    apply(window.parent, src[DIFF], ['window.sh'])
    for name in (WAKE, OLD + 'sensor.patch'):
        apply(work, src[name], ['H09/window.sh', 'D00/probe.sh'])
    # Compare exact historical bytes, never inspect the old private directory.
    pins = {n.removeprefix('device/out/daily-elden-20261231T090126Z/'): h
            for h, n in (row.split('  ') for row in src[OLD + 'inputs.sha256'].decode().splitlines())}
    historical = {
        'H09/window.sh': window.read_bytes(), 'D00/probe.sh': probe.read_bytes(),
        'D00/frame.sh': src[EARLY + 'D00/diagnosis/frame.sh.txt'],
        'D00/guard.sh': src[OLD + 'guard.sh.txt'], 'D00/sensor.sh': src[OLD + 'sensor.sh.txt'],
        'D01/probe.sh': src[EARLY + 'H09/probe.sh.txt'], 'D01/hooks.sh': ref.read_bytes(),
        'launch.sh': src[OLD + 'launch.sh.txt'],
        'D01/boot-stage.sh': src[SUPPORT['boot-stage.sh']],
        **{'D01/' + n: vk218(src[FIX + n]) for n in ('on-device.sh', 'service', 'elden-dpu-trace.service')},
    }
    for name, data in historical.items():
        need(sha(data) == pins[name], 'historical mismatch: ' + name)
    apply(work, src[PATCH], ['H09/window.sh', 'D02/hooks.sh'])
    need(sha(ref.read_bytes()) == REFERENCE, 'reference hook mismatch')
    return historical, window.read_bytes(), ref.read_bytes()


def inspect(src, historical, window):
    # Parse the actual launcher without importing it or invoking preflight.
    tree = ast.parse(src[LAUNCH])
    pin, = [ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign)
            and isinstance(n.targets[0], ast.Name) and n.targets[0].id == 'WINDOW_SHA']
    need(sha(window) == pin, 'launcher window mismatch')
    required, = [ast.literal_eval(n.generators[0].iter) for n in ast.walk(tree)
                 if isinstance(n, ast.SetComp) and isinstance(n.generators[0].iter, ast.Tuple)]
    need(sorted(required) == sorted([*SUPPORT, 'probe.sh']), 'launcher inventory mismatch')
    need(b'$TASK == D00 || $TASK == D01' in historical['launch.sh'] and
         sha(historical['H09/window.sh']).encode() in historical['launch.sh'], 'old launch changed')
    for marker in (b"self.probe('wake')", b"4 if CARD == 'D01' else 2", b"W / 'hooks.sh' if hook else PROBE",
                   b'not a sandbox rehearsal', b"ENV.get('D02_RECOVER') == 'offline-only'", b'Round(1).resume()'):
        need(marker in window, 'window contract changed')
    need(b'/in/mock.py operator' in src[SUPPORT['d02-dpms-window.sh']], 'reassess operator')
    need(b"Path(__file__).resolve().parents[3] / 'device/backup'" in src[SUPPORT['identity.py']],
         'reassess identity lookup')
    need(b"['--check', 'D02'], ['--rehearse', 'D02']" in src[LAUNCH] and
         b"'ENV', 'D02_RECOVER'" in src[LAUNCH], 'reassess launch and recovery modes')
    rows = {}
    for name in required:
        if name == 'probe.sh':
            rows[name] = {'status': 'missing non-mock dispatcher'}
            continue
        path = SUPPORT[name]
        status = {'identity.py': 'source only: repo-relative private lookup',
                  'hapticd': 'source only: needs reviewed AArch64 build',
                  'd02-dpms-window.sh': 'sandbox only: mock operator',
                  'hooks.sh': 'sandbox only: uninstrumented'}.get(name, 'tracked source')
        digest = sha(src[path])
        if name in ('d02-render.py', 'd02-dpms.py', 'd02-touch.py'):
            need(b'OFFLINE_ONLY' in src[path], 'reassess verdict: ' + name)
            status = 'OFFLINE_ONLY verdict'
        if path.startswith(FIX):
            status, digest = 'vk218 substitution', sha(historical['D01/' + name])
        rows[name] = dict(source=path, status=status, review_sha256=digest)
    return rows


def build(src, work):
    need(sorted(src) == SOURCES, 'unexpected source set')
    hashes = {n: sha(src[n]) for n in SOURCES}
    need(sha(''.join(f'{h}  {n}\n' for n, h in hashes.items()).encode()) == PIN, 'source pin drift')
    old, window, ref = reconstruct(src, work)
    inventory = inspect(src, old, window)
    texts = {'H09/window.sh': window, 'D00/probe.sh': old['D00/probe.sh'],
             'D01/probe.sh': old['D01/probe.sh'], 'D01/hooks.sh': old['D01/hooks.sh'],
             'reference-only/hooks.sh': ref, 'D02/hooks.sh': src[SUPPORT['hooks.sh']]}
    for name, body in texts.items():
        need(b'/in/mock.py' not in body and b'run-mock' not in body, 'instrumentation: ' + name)
        cmd('bash', '--noprofile', '--norc', '-n', cwd=work, data=body)
    compile(window.split(b"<<'PY'\n", 1)[1].removesuffix(b'PY\n'), 'window', 'exec')
    return dict(purpose='OFFLINE REVIEW ONLY; no launch, recovery or approval',
                source_pin=PIN, sources=hashes, historical={n: sha(b) for n, b in old.items()},
                texts={n: dict(sha256=sha(b), text=b.decode()) for n, b in texts.items()},
                d02_required=inventory, entrypoints={
                    'D00': 'production + return; historical launcher pins old window, needs guard manifest',
                    'D01': '3 rounds; historical launcher pins old window, needs UI and fixture manifests',
                    'D02': '--check or sandbox --rehearse only; no real probe/operator',
                    'recover': 'D02 sandbox resume only; no external recovery launcher'})


def prepare(name):
    need(re.fullmatch(r'h09-review-[A-Za-z0-9_-]{1,64}', name), 'invalid review name')
    need(OUT.resolve() == OUT, 'need local device/out')
    OUT.mkdir(exist_ok=True)
    target = OUT / name
    need(not os.path.lexists(target), 'output exists')
    with tempfile.TemporaryDirectory(dir=OUT, prefix='h09-scratch-') as tmp:
        report = build(snapshot(ROOT), Path(tmp))
    # JSON strings, not a deployable shell tree. mkdir is also the race-safe refusal.
    target.mkdir(mode=0o700)
    with (target / 'review.json').open('x', encoding='utf-8') as f:
        json.dump(report, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write('\n')
    print('OFFLINE ONLY:', (target / 'review.json').relative_to(ROOT))
    for key, row in report['texts'].items():
        print(row['sha256'], key)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('name', help='fresh h09-review-NAME below device/out')
    os.umask(0o077)
    try:
        prepare(parser.parse_args().name)
    except (Stop, OSError, sp.SubprocessError, ValueError, KeyError, SyntaxError) as exc:
        print('review refused:', exc if isinstance(exc, Stop) else type(exc).__name__, file=sys.stderr)
        sys.exit(65)
