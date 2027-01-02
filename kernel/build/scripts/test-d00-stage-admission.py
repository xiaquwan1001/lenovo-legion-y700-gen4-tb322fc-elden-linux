#!/usr/bin/env python3
"""Two independent simulated peers. No controller, transport, remove or recovery."""
import hashlib
import os
from pathlib import Path as P
import runpy
import signal
import stat
import subprocess as sp
import sys
from types import SimpleNamespace

HERE = P(__file__).resolve()
GUEST = HERE == P('/in/admission-test')
F = SimpleNamespace(**runpy.run_path('/in/fence-test' if GUEST else str(HERE.with_name('test-d00-writer-fence.py'))))
D, I, T, check = F.D, F.I, F.T, F.check
ROUND = P('/work/admission')
INHERITED = P('/work/inherited')
SENSOR = P('/work/sensor-exec')
ENV = dict(F.ENV, PATH=f'{I.TOOLS}:' + F.ENV['PATH'])
ENTRY = ['/usr/bin/sh', '/in/admission']


def private(path, mode):
    s = path.lstat()
    kind = stat.S_ISDIR(s.st_mode) if mode == 0o700 else stat.S_ISREG(s.st_mode) and s.st_nlink == 1
    check(kind and s.st_uid == s.st_gid == 0 and stat.S_IMODE(s.st_mode) == mode, 'private object')
    return s


def fixture():
    F.setup()  # Files, identity, command log and the FIFO before the second install, not the old trial.
    # The admission shell uses an absolute interpreter; only its exec of the sensor hits this shim.
    D.put(I.TOOLS / 'sh', '''#!/bin/sh
set -eu
test "$#" = 9 && test "$1:$2" = ./sensor:stage || exit 97
test /proc/self/fd/8 -ef seal
printf 'sensor stage\\n' >> /work/sensor-exec
exec /usr/bin/sh "$@"
''', True)
    ROUND.mkdir(mode=0o700)
    args = [F.key(F.SEAL.stat()), F.key(ROUND.stat()), D.PRE, D.UTS, I.CMD_SHA, D.PROD,
            'a' * 64, '/dev/test', D.h(F.SEAL)]
    grant = ('\n'.join(['d00-v1', 'quarantined', *args]) + '\n').encode()
    (ROUND / 'grant').write_bytes(grant)
    return args, grant


def audit(args, grant, decision=None):
    original = F.inputs()
    check({p.name for p in F.GUARD.iterdir()} == set(original), 'upload set')
    private(F.GUARD, 0o700)
    for name, data in original.items():
        path = F.GUARD / name
        private(path, 0o600)
        check(path.read_bytes() == data, 'upload changed')
    check(F.key(F.SEAL.stat()) == args[0] and F.key(private(ROUND, 0o700)) == args[1], 'anchor')
    private(ROUND / 'grant', 0o600)
    check((ROUND / 'grant').read_bytes() == grant, 'grant changed')
    expected = {'grant'}
    if decision:
        expected.add(decision)
        private(ROUND / decision, 0o700)
        check(not list((ROUND / decision).iterdir()), 'unexpected decision contents')
    check({p.name for p in ROUND.iterdir()} == expected, 'decision set')
    for path in (D.TRACE, T.ATTEMPTS, D.POSTED):
        check(not os.path.lexists(path), 'unexpected controller action')


def peer(op, args, status, out=b'', err=b''):
    # No inherited lock, writer status, transcript or receipt handed to another actor.
    result = sp.run([*ENTRY, op, *args], cwd=F.GUARD, env=F.ENV if op == 'inspect' else ENV,
                    stdin=sp.DEVNULL, capture_output=True, timeout=5)
    check((result.returncode, result.stdout, result.stderr) == (status, out, err),
          f'{op} expected {status}, got {result.returncode}: {result.stdout!r} {result.stderr!r}')


def close_first(args, grant, initial):
    gate = 'echo ready; read -r go && test "$go" = go && exec "$@"'
    writer = sp.Popen(['/usr/bin/sh', '-c', gate, 'gate', *ENTRY, 'stage', *args], cwd=F.GUARD,
                      env=ENV, stdin=sp.PIPE, stdout=sp.PIPE, stderr=sp.PIPE, start_new_session=True)
    check(writer.stdout.readline() == b'ready\n', 'writer not at barrier')
    peer('inspect', args, 66, err=b'open-unknown\n')
    peer('close', args, 0, b'closed\n')
    check(writer.poll() is None and T.processes() == initial | {writer.pid}, 'closer not retired')
    audit(args, grant, 'closed')
    mark = (ROUND / 'closed').stat()
    out, err = writer.communicate(b'go\n', timeout=5)
    check((writer.returncode, out, err) == (77, b'', b'closed\n'), 'late writer not refused')
    peer('inspect', args, 0, b'closed-empty\n')
    audit(args, grant, 'closed')
    check(os.path.samestat(mark, (ROUND / 'closed').stat()) and
          INHERITED.read_text().splitlines() == [f'mkdir -m 700 {ROUND}/closed'], 'closure changed')
    for path in (I.LOG, SENSOR, I.MARKER.parent, I.HELPER):
        check(not os.path.lexists(path), 'unexpected sensor, service or install')
    print('close-first open=66 close=0 late=77 inspect=closed-empty sensor=0 installed=0 upload=4')


def writer_first(args, grant, initial):
    writer = sp.Popen([*ENTRY, 'stage', *args], cwd=F.GUARD, env=ENV, stdin=sp.DEVNULL,
                      stdout=sp.PIPE, stderr=sp.PIPE, start_new_session=True)
    child = int(I.receive(I.PAUSED, writer))
    check(T.parent(child) == writer.pid and T.processes() == initial | {writer.pid, child}, 'writer tree')
    for pid in (writer.pid, child):
        check(P(f'/proc/{pid}/fd/8').samefile(F.SEAL), 'seal not inherited')
    check(P(f'/proc/{child}/fd/0').samefile(I.RESUME), 'not at second install')
    audit(args, grant, 'claimed')
    mark = (ROUND / 'claimed').stat()
    first = I.MARKER.stat()
    I.files(F.GUARD, F.inputs(), False)
    I.actions(False)
    peer('close', args, 75, err=b'busy\n')
    peer('inspect', args, 75, err=b'busy\n')
    audit(args, grant, 'claimed')
    I.files(F.GUARD, F.inputs(), False)
    I.actions(False)
    print('writer-first marker-only=1/3 inherited=2 close=75 inspect=75')
    I.RESUME.write_text('continue\n')
    out, err = writer.communicate(timeout=5)
    check((writer.returncode, out, err) == (0, b'staged\n', b''), 'stage receipt')
    peer('inspect', args, 0, b'claimed-installed-not-restored\n')
    audit(args, grant, 'claimed')
    check(os.path.samestat(mark, (ROUND / 'claimed').stat()) and os.path.samestat(first, I.MARKER.stat()),
          'claim or installed marker replaced')
    I.files(F.GUARD, F.inputs(), True)
    actions = I.actions(True)
    check(SENSOR.read_bytes() == b'sensor stage\n' and INHERITED.read_text().splitlines() ==
          [f'mkdir -m 700 {ROUND}/claimed', *actions[:5], f'mkdir -m 700 {I.MARKER.parent}', *actions[-3:]],
          'unexpected sensor, mkdir or service calls')
    print('writer-exit stage=0 observer-bytes=7 inspect=claimed-installed-not-restored '
          'sensor=1 reload=1 installed=3 upload=4')


def bad_identity(args, grant, initial):
    # Correct bytes alone used to be enough for the closer to commit a decision.
    D.put(P('/mock/qbootctl'), '''#!/bin/sh
test "$#" = 1 && test "$1" = -a || exit 97
printf 'Active slot: _b\\n'
printf 'slot rc=37\\n' >> /work/slot-query
exit 37
''', True)
    peer('close', args, 65, err=b'round-drift\n')
    check(P('/work/slot-query').read_bytes() == b'slot rc=37\n', 'slot not checked exactly once')
    audit(args, grant)
    for path in (I.LOG, INHERITED, SENSOR, I.MARKER.parent, I.HELPER):
        check(not os.path.lexists(path), 'mutation on failed identity')
    check(T.processes() == initial, 'process leak')
    print('slot-output=expected slot-rc=37 close=65 decisions=0 sensor=0 upload=4 extra=0 restored=0')


def guest(order, ns):
    initial = T.processes()
    check(D.inside() and initial == {1, os.getpid()} and os.getpid() != 1 and len(ns) == 4 and
          all(a != b for a, b in zip(I.namespaces(), ns, strict=True)), 'sandbox')
    check(not any(P('/usr/bin', name).exists() for name in ('scp', 'fastboot', 'dev-lease')) and
          all(os.statvfs(p).f_flag & os.ST_RDONLY for p in [*T.CLIENT, '/in/admission', HERE]), 'mounts')
    signal.alarm(30)
    os.umask(0o077)
    args, grant = fixture()
    audit(args, grant)
    if order == 'bad-slot':
        return bad_identity(args, grant, initial)
    if order == 'close':
        close_first(args, grant, initial)
    else:
        check(order == 'writer', 'order')
        writer_first(args, grant, initial)
    peer('inspect', [*args[:2], D.OTHER, *args[3:]], 65, err=b'round-drift\n')
    # Same bytes, mode and name, but not the original locked object. Never reset the decision.
    # Keep the original inode linked throughout the negative control, even on reuse-prone filesystems.
    with F.SEAL.open('rb') as held:
        check(not T.busy(held), 'peer still holds the seal')
        F.SEAL.rename('/tmp/original-seal')
        F.SEAL.write_bytes(held.read())
        check(F.key(private(F.SEAL, 0o600)) != args[0] and D.h(F.SEAL) == args[-1], 'drift setup')
        peer('inspect', args, 65, err=b'object-drift\n')
    check(T.processes() == initial, 'process leak')
    print(f'{order} round-drift=65 same-bytes-new-inode=65 extra=0 restored=0', flush=True)


def host():
    check(os.geteuid() != 0 and len(sys.argv) == 1, 'unprivileged host only; no arguments')
    root = HERE.parents[3]
    os.chdir(root)
    admission = D.S.parent / 'patches/d00-stage-admission/admission.sh'
    cmd = D.sandbox(root, originals=T.CLIENT, binaries=['flock'])
    cmd.extend(['--ro-bind', str(T.HERE), '/in/transport', '--ro-bind', str(I.HERE), '/in/inflight'])
    paths = sorted(P(cmd[i+1]).relative_to(root) for i, arg in enumerate(cmd)
                   if arg == '--ro-bind' and P(cmd[i+1]).is_relative_to(root))
    manifest = ''.join(f'{D.h(p)}  {p}\n' for p in paths)
    check(len(set(paths)) == len(paths) == 18 and hashlib.sha256(manifest.encode()).hexdigest() == F.PIN,
          'input drift')
    check(F.HERE.resolve() == root / D.S / 'test-d00-writer-fence.py' and
          D.h(F.HERE) == '9f5e06a52cbc32b6fe365accf512150b3e6dbacd6ceb947c7d920bed185147b8' and
          admission.resolve() == root / admission and
          D.h(admission) == '8fae84fd1ae3e39526cac4e9f4f8592a56a86c166147c208c21a29b31b2419f4', 'draft drift')
    print('sha256 inputs', F.PIN, 'draft', D.h(admission), 'test', D.h(HERE), flush=True)
    cmd.extend(['--ro-bind', str(F.HERE), '/in/fence-test', '--ro-bind', str(root / admission), '/in/admission',
                '--ro-bind', str(HERE), '/in/admission-test', 'python3', '-IB', '/in/admission-test'])
    for order in ('bad-slot', 'close', 'writer'):
        sp.run([*cmd, order, *I.namespaces()], stdin=sp.DEVNULL, timeout=40, check=True)


if __name__ == '__main__':
    if GUEST:
        guest(sys.argv[1], sys.argv[2:])
    else:
        host()
