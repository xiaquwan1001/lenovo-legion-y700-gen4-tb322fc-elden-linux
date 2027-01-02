#!/usr/bin/env python3
"""Exercise a copy of device-ctl and the proposed who patch in a private bwrap root."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
import sysconfig
import time

HERE = Path(__file__).resolve()
PATCH = '0001-device-ctl-who-linux-only.patch'
BASE = {'device-ctl': 'f7a434f52f681a3a0e832b6607eaab6040adddad95e8e3e7a966ec229ddf1598',
        'lib-ssh.sh': '98fdf5f7d7ddd7d2570bcb0d598dfc8a796050860ba52a123c3379b642788960',
        'lib-device-lock.sh': 'cb5f43152c4eae50a8aafff4be384ae49b2026028c397caabd418eaf7d20c39c'}
APPLIED = 'aa7479e9573b5bfdc0ed3370f500366f4a47eadc8e2b3bcd9e2278aa9c34d051'
CTL = Path('device/scripts/device-ctl')
BRIDGE = Path('/work/bridge')
TRACE = Path('/work/calls')
TAB = 'root@192.0.2.7'  # TEST-NET, never connected
QUERY = 'uname -s && uname -r && hostname && qbootctl -a'
OPTS = '-n -F none -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o IdentityAgent=none'
LIMITED = ['who', '--linux-only']
OLD = ['echo up', 'uname -r', 'hostname', 'qbootctl -a 2>/dev/null | head -1']
UTS = '7.4.0-rc6-debug-fixture'
FRAME = f'Linux\n{UTS}\nelden\nActive slot: _b\n'.encode()


def check(ok, why):
    if not ok:
        raise RuntimeError(why)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def namespaces():
    return [str(Path('/proc/self/ns', n).stat().st_ino) for n in ('pid', 'net', 'user', 'mnt')]


def processes():
    return {int(p.name) for p in Path('/proc').iterdir() if p.name.isdigit()}


def client(name, args):
    # Do not interpret the command string. Report every call, even if rejected.
    timer = Path('/proc', str(os.getppid()))
    flags = (timer / 'cmdline').read_bytes().rstrip(b'\0').decode().split('\0')
    fd = Path('/proc/self/fd/9')
    inherited = fd.exists() and fd.samefile(BRIDGE)
    with BRIDGE.open() as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            busy = True
        else:
            busy = False
    with TRACE.open('a') as log:
        print(json.dumps([name, args, flags, inherited, busy, (timer / 'exe').samefile('/usr/bin/timeout')]), file=log)
    if name == 'adb':
        print('List of devices attached\nsample-adb\tdevice')
    elif name == 'fastboot':
        print('sample-fb\tfastboot' if args == ['devices'] else 'current-slot: b')
    elif name == 'ssh':
        case = os.environ['CASE']
        if args[-1] in OLD:
            if case == 'offline':
                return 255
            print(['up', UTS, 'elden', 'Active slot: _b'][OLD.index(args[-1])])
        elif case == 'timeout':
            time.sleep(30)  # killed by the real 8 s timeout, not a synthesized 124
        else:
            sys.stdout.buffer.write(Path('/work/frame').read_bytes())
            if case == 'offline':
                print('untrusted diagnostic', file=sys.stderr)
                return 255
    else:
        return 97
    return 0


def invoke(case, args, rc, verdict=None, frame=FRAME, target=TAB, bridge='held', legacy=False):
    TRACE.write_bytes(b'')
    Path('/work/frame').write_bytes(frame)
    env = dict(os.environ, CASE=case, TABLET=TAB, DEVICE_LOCK_HELD='1', DEVICE_LOCK=str(BRIDGE),
               DEVICE_CTL_OUT='/work/logs', SSH_OPTS='-o test-option=ignored')
    if target is not None:
        env['TAB'] = target
    if bridge == 'flag':
        del env['DEVICE_LOCK_HELD']
    elif bridge == 'wrong':
        env['DEVICE_LOCK'] = '/work/other'
    fd = os.open(BRIDGE, os.O_RDONLY)
    try:
        if fd != 9:
            os.dup2(fd, 9)
            os.close(fd)
        fcntl.flock(9, fcntl.LOCK_EX | fcntl.LOCK_NB)
        start = time.monotonic()
        result = sp.run([str(CTL), *args], stdin=sp.DEVNULL, capture_output=True, env=env,
                        pass_fds=() if bridge == 'missing' else (9,), timeout=17)
        elapsed = time.monotonic() - start
        check(os.path.samestat(os.fstat(9), BRIDGE.stat()), case + ': bridge replaced')
    finally:
        os.close(9)
    with BRIDGE.open() as released:
        fcntl.flock(released, fcntl.LOCK_EX | fcntl.LOCK_NB)
    check(processes() == {1, os.getpid()}, case + ': leftover processes')
    check(result.returncode == rc and not result.stderr, f'{case}: rc={result.returncode} stderr={len(result.stderr)}')
    calls = [json.loads(line) for line in TRACE.read_text().splitlines()]
    check(all(busy and timed for _, _, _, _, busy, timed in calls), case + ': missing lock or timeout')
    if legacy:
        expect = (['ssh', 'fastboot', 'fastboot', 'adb'] if case == 'offline' else ['ssh'] * 4 + ['adb'])
        check([c[0] for c in calls] == expect and calls[-1][1] == ['devices'] and not calls[-1][3]
              and b'sample-adb' in result.stdout, 'legacy enumeration')
        check([c[1][-1] for c in calls if c[0] == 'ssh'] == (OLD[:1] if rc else OLD), 'legacy SSH')
        if rc:
            check(calls[1][1] == ['devices'] and calls[2][1] == ['-s', 'sample-fb', 'getvar', 'current-slot']
                  and b'sample-fb' in result.stdout, 'legacy fastboot')
        return result.stdout, calls
    check(result.stdout == f'who={verdict}\n'.encode(), case + ': output')
    if verdict in ('linux_b', 'timeout', 'ssh-error', 'identity-error'):
        argv = [*OPTS.split(), TAB, QUERY]
        check(calls == [['ssh', argv, ['timeout', '-k', '5', '8', 'ssh', *argv], True, True, True]],
              case + ': unexpected transport or lock')
    else:
        check(not calls, case + ': unexpected access')
    if case == 'timeout':
        check(7.9 <= elapsed < 16, 'not the actual timeout')
        print(f'timeout={elapsed:.3f}s')


def apply(reverse=False):
    sp.run(['patch', '--batch', '--fuzz=0', '-p1', '-R' if reverse else '-N', '-i', '/in/' + PATCH],
           check=True, timeout=5, stdout=sp.DEVNULL)
    check(digest(CTL) == (BASE['device-ctl'] if reverse else APPLIED), 'patch digest')
    sp.run(['bash', '-n', str(CTL)], check=True, timeout=5)


def guest(host_ns):
    check(len(host_ns) == 4 and all(a != b for a, b in zip(host_ns, namespaces(), strict=True))
          and processes() == {1, os.getpid()} and not Path('/dev/bus').exists(), 'not isolated')
    CTL.parent.mkdir(parents=True)
    for name, expected in BASE.items():
        path = CTL.parent / name
        shutil.copyfile('/in/' + name, path)
        check(digest(path) == expected, 'base drift')
    CTL.chmod(0o700)
    for file in (BRIDGE, Path('/work/other')):
        file.touch(mode=0o600, exist_ok=False)
    for name in ('ssh', 'scp', 'adb', 'fastboot'):
        check(shutil.which(name) is None, 'real client')
        stub = Path('/mock', name)
        stub.write_text(f'#!/bin/sh\nexec python3 -IBS /in/test client {name} "$@"\n')
        stub.chmod(0o700)
    originals = [invoke(case, LIMITED, rc, legacy=True) for case, rc in [('online', 0), ('offline', 1)]]
    apply()
    for i, (case, rc) in enumerate([('online', 0), ('offline', 1)]):
        check(invoke(case, ['who'], rc, legacy=True) == originals[i], 'ordinary who changed')
    print('old option ignored: online adb=1; offline fastboot=2 adb=1; legacy unchanged=2')
    invoke('baseline', LIMITED, 0, 'linux_b')
    invoke('offline', LIMITED, 1, 'ssh-error')  # even a valid frame cannot rescue exit 255
    invoke('timeout', LIMITED, 1, 'timeout')
    malformed = [b'', FRAME[:-1], FRAME + b'\n', FRAME * 2, FRAME.replace(b'_b', b'_a'),
                 FRAME.replace(b'elden', b'other'), FRAME.replace(UTS.encode(), b'wrong'),
                 FRAME.replace(UTS.encode(), b'7.4.0-' + b'x' * 59), FRAME.replace(b'\n', b'\r\n'),
                 FRAME.replace(b'Linux', b'Linux\0'), FRAME + b'x' * 300]
    for data in malformed:
        invoke('identity', LIMITED, 1, 'identity-error', frame=data)
    bad_args = [['who', '--linux'], LIMITED * 2, [*LIMITED, 'extra'], [*LIMITED, '--yes'],
                ['--help', *LIMITED], [*LIMITED, '--selftest'], ['--linux-only', 'who'],
                ['--dry-run', *LIMITED, '--dry-run']]
    for args in bad_args:
        invoke('usage', args, 2, 'usage')
    for args in (['--dry-run', *LIMITED], ['who', '--dry-run']):
        invoke('dry', args, 0, 'dry-run')
    for target in (None, '', 'root@alias', 'root@192.0.2.256', 'root@192.0.2.7 extra'):
        invoke('target', LIMITED, 1, 'target-error', target=target)
    for bridge in ('flag', 'missing', 'wrong'):
        invoke('lock', LIMITED, 1, 'lock-error', bridge=bridge)
    check(not Path('/work/logs').exists(), 'unexpected device log')
    apply(reverse=True)
    print(f'limited ssh-only={3 + len(malformed)} no-client={len(bad_args) + 10} adb=0 fastboot=0'
          ' leftover=0 reverse=exact')


def host():
    check(len(sys.argv) == 1 and os.geteuid() != 0, 'unprivileged; no arguments')
    cmd = ['/usr/bin/bwrap', '--unshare-all', '--clearenv', '--die-with-parent', '--new-session',
           '--proc', '/proc', '--dev', '/dev', '--tmpfs', '/tmp', '--dir', '/mock', '--dir', '/work',
           '--chdir', '/work', '--setenv', 'PATH', '/mock:/usr/bin', '--setenv', 'LC_ALL', 'C',
           '--setenv', 'HOME', '/work', '--symlink', 'usr/bin', '/bin', '--symlink', 'usr/lib', '/lib',
           '--symlink', 'usr/lib64', '/lib64']
    for path in [Path('/usr/lib64'), Path('/usr/lib', sysconfig.get_config_var('MULTIARCH')),
                 Path('/usr/lib', Path('/usr/bin/python3').resolve().name)]:
        cmd.extend(['--ro-bind', str(path), str(path)])
    for name in 'python3 bash sh dirname basename date timeout patch awk sed head tr'.split():
        cmd.extend(['--ro-bind', '/usr/bin/' + name, '/usr/bin/' + name])
    patch = HERE.parents[1] / 'patches/who-linux-only' / PATCH
    for name, path in [('test', HERE), (PATCH, patch), *((name, HERE.with_name(name)) for name in BASE)]:
        check(path.resolve() == path and path.is_file(), 'fixture path')
        cmd.extend(['--ro-bind', str(path), '/in/' + name])
    print('patch', digest(patch), 'applied', APPLIED, flush=True)
    mode = '-OIBS' if sys.flags.optimize else '-IBS'
    result = sp.run([*cmd, 'python3', mode, '/in/test', 'guest', *namespaces()], stdin=sp.DEVNULL, timeout=55)
    check(result.returncode == 0, f'guest rc={result.returncode}')


if __name__ == '__main__':
    if HERE != Path('/in/test'):
        host()
    else:
        check(Path.cwd() == Path('/work') and os.environ['PATH'] == '/mock:/usr/bin', 'guest only')
        if sys.argv[1] == 'client':
            sys.exit(client(sys.argv[2], sys.argv[3:]))
        check(sys.argv[1] == 'guest', 'invalid mode')
        guest(sys.argv[2:])
