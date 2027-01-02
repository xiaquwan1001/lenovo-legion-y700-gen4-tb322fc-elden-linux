#!/usr/bin/env python3
"""One peer-side stage inside bwrap. A separate reader never grants cleanup."""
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
GUEST = HERE == P('/in/fence-test')
I = SimpleNamespace(**runpy.run_path('/in/inflight' if GUEST else str(HERE.with_name('test-d00-inflight.py'))))
D, T, check = I.D, I.T, I.check
GUARD = P('/tmp/d00-guard.test000001')
SEAL = GUARD / 'seal'
ENV = {'PATH': '/mock:/usr/bin', 'LC_ALL': 'C'}
PIN = '65a7049d05402850531ad1db31d55621538443f58fbee208ac683a690102a8e9'


def inputs():
    return {'seal': b'c' * 64 + b'\n', 'sensor': (P('/in') / D.S / 'd00-sensor.sh').read_bytes(),
            **{name: (P('/in') / D.PKG / 'extra' / path).read_bytes()
               for name, path in [('ready', D.READY), ('condition', D.COND)]}}


def key(s):
    return f'{s.st_dev}:{s.st_ino}'


def sample(expected):
    # A fresh process, independent open description, no writer pid, wait status
    # or transcript. Never infer that a not-yet-started writer has retired.
    fd = os.open(SEAL, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, 'rb') as f:
        if T.busy(f):
            return 'busy'
        s = os.fstat(fd)
        if key(s) != expected or not os.path.samestat(s, SEAL.lstat()):
            return 'object-drift'
        original = inputs()
        d = GUARD.lstat()
        check(stat.S_ISDIR(d.st_mode) and stat.S_IMODE(d.st_mode) == 0o700 and d.st_uid == d.st_gid == 0
              and {p.name for p in GUARD.iterdir()} == set(original), 'upload directory')
        for name, data in original.items():
            path = GUARD / name
            meta = path.lstat()
            check(stat.S_ISREG(meta.st_mode) and meta.st_uid == meta.st_gid == 0 and meta.st_nlink == 1
                  and stat.S_IMODE(meta.st_mode) == 0o600 and path.read_bytes() == data, 'upload')
        check(f.read() == original['seal'], 'round')
        # Read the same synthetic identity that sensor validates. These are
        # fixture commands, not remote responses passed in by the writer.
        for argv, value in [('head -1 /proc/sys/kernel/random/boot_id', D.PRE), ('uname -r', D.UTS),
                            ('qbootctl -a', 'Active slot: _b'), ('findmnt -no SOURCE /', '/dev/test'),
                            ('sha256sum /proc/cmdline', I.CMD_SHA), ('sha256sum /dev/disk/by-partlabel/boot_b', D.PROD),
                            ('sha256sum /boot/grub/grub.cfg', 'a' * 64)]:
            check(sp.check_output(argv.split(), env=ENV) == (value + '\n').encode(), 'fixture identity')
        empty = not os.path.lexists(I.MARKER.parent) and not os.path.lexists(I.HELPER)
        if not empty:
            I.files(GUARD, original, True)
        for prop, value in [('DropInPaths', D.SENSOR), ('ExecCondition', I.HELPER)]:
            out = sp.check_output(['systemctl', 'show', '-p', prop, '--value', D.UNIT.name], env=ENV)
            check(out == (b'' if empty else f'{value}\n'.encode()), 'fixture properties')
        check(os.path.samestat(s, SEAL.lstat()), 'changed during read')
        return 'empty-unknown' if empty else 'installed-not-restored'


def observe(point, expected, want):
    result = sp.run(['python3', '-IB', str(HERE), 'sample', expected], env=ENV,
                    stdin=sp.DEVNULL, stdout=sp.PIPE, timeout=5, check=True)
    check(result.stdout == (want + '\n').encode(), point)
    print(point, want, flush=True)


def setup():
    D.doubles(T.CLIENT)
    for p in (D.START, D.UNIT):
        D.put(P('/') / p, (P('/in') / D.PKG / 'files' / p).read_text())
    GUARD.mkdir(mode=0o700)
    for name, data in inputs().items():
        (GUARD / name).write_bytes(data)
        (GUARD / name).chmod(0o600)
    I.setup()  # same install barrier and call log as the original inflight example
    # Independently reopen at the first mutation and last service read.
    # Only flock's explicit contention status is evidence of a busy seal.
    for tool in ('mkdir', 'systemctl'):
        real = '/usr/bin/mkdir' if tool == 'mkdir' else '/mock/systemctl'
        D.put(I.TOOLS / tool, f'''#!/bin/sh
set -eu
test /proc/self/fd/8 -ef seal
exec 7<seal
if flock -xn -E 76 7; then exit 97; else test "$?" = 76; fi
exec 7<&-
printf '%s %s\\n' {tool} "$*" >> /work/inherited
{real} "$@"
if test {tool} = systemctl; then printf 'systemctl %s\\n' "$*" >> {I.LOG}; fi
''', True)


def guest(ns):
    initial = T.processes()
    check(initial == {1, os.getpid()} and os.getpid() != 1 and len(ns) == 4
          and all(a != b for a, b in zip(I.namespaces(), ns, strict=True)), 'namespaces')
    check(not any(P('/usr/bin', p).exists() for p in ('scp', 'dev-lease', 'fastboot'))
          and all(os.statvfs(p).f_flag & os.ST_RDONLY for p in T.CLIENT), 'sandbox')
    signal.alarm(30)
    setup()
    anchor = SEAL.stat()
    expected = key(anchor)
    # Delay a real writer before it opens seal. The first reader cannot know
    # that a process has already been launched and is waiting for its input.
    args = [expected, D.h(GUARD / 'sensor'), 'stage', D.PRE, D.UTS, I.CMD_SHA, D.PROD,
            'a' * 64, '/dev/test', D.h(SEAL)]
    gate = 'echo ready; read -r go && test "$go" = go && exec sh /in/stage "$@"'
    writer = sp.Popen(['sh', '-c', gate, 'delay', *args], cwd=GUARD, start_new_session=True,
                      env=dict(ENV, PATH=f'{I.TOOLS}:' + ENV['PATH']), stdin=sp.PIPE, stdout=sp.PIPE)
    check(writer.stdout.readline() == b'ready\n', 'before lock')
    observe('before-lock', expected, 'empty-unknown')
    writer.stdin.write(b'go\n')
    writer.stdin.flush()
    child = int(I.receive(I.PAUSED, writer))
    check(T.parent(child) == writer.pid and T.processes() - initial == {writer.pid, child}
          and all(os.path.samestat(anchor, P(f'/proc/{pid}/fd/8').stat()) for pid in (writer.pid, child)),
          'sensor and install must both inherit the original seal')
    # Only the fixture observer inspects the partial write. The independent
    # sampler must reject it without inspecting the installed files.
    I.files(GUARD, inputs(), False)
    I.actions(False)
    observe('marker-only', expected, 'busy')
    I.RESUME.write_text('continue\n')
    out, _ = writer.communicate(timeout=5)
    check(writer.returncode == 0 and out == b'staged\n' and T.processes() == initial, 'writer exit')
    actions = I.actions(True)
    inherited = P('/work/inherited').read_text().splitlines()
    check(inherited == actions[:5] + ['mkdir -m 700 ' + str(I.MARKER.parent)] + actions[-3:], 'fd inheritance')
    observe('after-wait', expected, 'installed-not-restored')
    # Replace only after the peer exits. An idle byte-identical replacement
    # must not speak for the originally reviewed inode.
    replacement = P('/tmp/new-seal')
    replacement.write_bytes(SEAL.read_bytes())
    replacement.chmod(0o600)
    replacement.replace(SEAL)
    check(key(SEAL.stat()) != expected and SEAL.read_bytes() == inputs()['seal'], 'negative control')
    observe('same-bytes-new-inode', expected, 'object-drift')
    I.files(GUARD, inputs(), True)
    check(T.processes() == initial and I.actions(True) == actions, 'unexpected late activity')
    print('stage=1 inherited=mkdir,sensor,install,systemctl reload=1 upload=4 installed=3 restored=0')


def host():
    check(os.geteuid() != 0 and len(sys.argv) == 1, 'unprivileged; no arguments')
    root = HERE.parents[3]
    os.chdir(root)
    wrapper = D.S.parent / 'patches/d00-writer-fence/stage.sh'
    cmd = D.sandbox(root, originals=T.CLIENT, binaries=['flock'])
    cmd.extend(['--ro-bind', str(T.HERE), '/in/transport', '--ro-bind', str(I.HERE), '/in/inflight'])
    # Normalize both relative and absolute test imports to repository paths.
    paths = sorted(P(cmd[i+1]).relative_to(root) for i, arg in enumerate(cmd)
                   if arg == '--ro-bind' and P(cmd[i+1]).is_relative_to(root))
    manifest = ''.join(f'{D.h(p)}  {p}\n' for p in paths)
    check(len(set(paths)) == len(paths) == 18 and hashlib.sha256(manifest.encode()).hexdigest() == PIN, 'input drift')
    check(wrapper.resolve() == root / wrapper and wrapper.is_file(), 'wrapper path')
    print('sha256 inputs', PIN, 'wrapper', D.h(wrapper), 'test', D.h(HERE), flush=True)
    cmd.extend(['--ro-bind', str(root / wrapper), '/in/stage', '--ro-bind', str(HERE), '/in/fence-test',
                'python3', '-IB', '/in/fence-test', 'guest', *I.namespaces()])
    sp.run(cmd, stdin=sp.DEVNULL, timeout=40, check=True)


if __name__ == '__main__':
    if not GUEST:
        host()
    else:
        check(D.inside(), 'not in isolated guest')
        if sys.argv[1] == 'sample':
            print(sample(sys.argv[2]))
        else:
            check(sys.argv[1] == 'guest', 'unexpected mode')
            guest(sys.argv[2:])
