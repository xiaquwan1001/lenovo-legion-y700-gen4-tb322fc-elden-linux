#!/usr/bin/env python3
"""Guest-only regression: interrupt a single patched who through a real timeout."""
import ctypes
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess as sp
import sys
import sysconfig
import time

HERE = Path(__file__).resolve()
TEST = Path('/in/test')
PATCH = '0001-device-ctl-who-linux-only.patch'
INPUTS = {
    'device-ctl': 'f7a434f52f681a3a0e832b6607eaab6040adddad95e8e3e7a966ec229ddf1598',
    'lib-ssh.sh': '98fdf5f7d7ddd7d2570bcb0d598dfc8a796050860ba52a123c3379b642788960',
    'lib-device-lock.sh': 'cb5f43152c4eae50a8aafff4be384ae49b2026028c397caabd418eaf7d20c39c',
    PATCH: '3f005c4c2b1a7c108c0a80d22f31401b7bdcaff2363b3de4699e18e487b8b19b',
}
APPLIED = 'aa7479e9573b5bfdc0ed3370f500366f4a47eadc8e2b3bcd9e2278aa9c34d051'
CTL = Path('/work/device/scripts/device-ctl')
TOOLS = 'python3 bash sh dirname basename date timeout patch'.split()
CLIENTS = ('ssh', 'scp', 'adb', 'fastboot')
ENV = {'PATH': '/mock:/usr/bin', 'LC_ALL': 'C', 'HOME': '/work'}
TAB = 'root@192.0.2.7'  # TEST-NET; only a literal argument to the stub
QUERY = 'uname -s && uname -r && hostname && qbootctl -a'
OPTIONS = ('-n -F none -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes '
           '-o UpdateHostKeys=no -o IdentityAgent=none')
SSH = [*OPTIONS.split(), TAB, QUERY]
LOCK = fcntl.LOCK_EX | fcntl.LOCK_NB
PEEK = os.WEXITED | os.WNOHANG | os.WNOWAIT
ACTION, GRACE, REAP, WINDOW = 2, 0.25, 1.5, 4  # seconds; includes time for the independent check

# Only the control may emit a reply, and only after inspection. Interrupt cases
# keep both inherited locks and resist TERM; there is no timed self-release.
STUB = r'''#!/usr/bin/python3 -IBS
import json, os, signal, sys, time
from pathlib import Path

name = Path(sys.argv[0]).name
with open('calls', 'a') as log:
    print(json.dumps([name, sys.argv[1:]]), file=log)
if name != 'ssh' or sys.argv[1:] != EXPECTED:
    sys.exit(97)
signal.signal(signal.SIGTERM, signal.SIG_IGN)
Path('starting').write_text(str(os.getpid()))
Path('starting').rename('ready')
if Path.cwd().name == 'normal':
    while not Path('reply').exists():
        time.sleep(.005)
    print('Linux\n7.4.0-rc6-debug-fixture\nelden\nActive slot: _b')
else:
    while True:
        signal.pause()
'''.replace('EXPECTED', repr(SSH))


def check(ok, why):
    if not ok:
        raise RuntimeError(why)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def namespaces():
    return [str(Path('/proc/self/ns', key).stat().st_ino) for key in ('pid', 'net', 'user', 'mnt')]


def processes():
    return {int(p.name) for p in Path('/proc').iterdir() if p.name.isdigit()}


def host():
    # Same runtime mounts as test-who-linux-only, fewer binaries, no host devices.
    check(len(sys.argv) == 1 and os.geteuid() != 0 and sys.platform == 'linux', 'non-root Linux; no arguments')
    cmd = ['/usr/bin/bwrap', '--unshare-all', '--clearenv', '--die-with-parent', '--new-session',
           '--proc', '/proc', '--dir', '/dev', '--tmpfs', '/tmp', '--dir', '/mock', '--dir', '/work',
           '--chdir', '/work', '--symlink', 'usr/bin', '/bin', '--symlink', 'usr/lib', '/lib',
           '--symlink', 'usr/lib64', '/lib64']
    for key, value in ENV.items():
        cmd.extend(['--setenv', key, value])
    for path in [Path('/usr/lib64'), Path('/usr/lib', sysconfig.get_config_var('MULTIARCH')),
                 Path('/usr/lib', Path('/usr/bin/python3').resolve().name), *(Path('/usr/bin', n) for n in TOOLS)]:
        cmd.extend(['--ro-bind', str(path), str(path)])
    for name in ['test', *INPUTS]:
        path = HERE if name == 'test' else HERE.with_name(name)
        if name == PATCH:
            path = HERE.parents[1] / 'patches/who-linux-only' / name
        check(path.resolve() == path and path.is_file(), 'fixture path')
        if name != 'test':
            check(digest(path) == INPUTS[name], 'host input drift')
        cmd.extend(['--ro-bind', str(path), '/in/' + name])
    os.closerange(3, os.sysconf('SC_OPEN_MAX'))
    os.execve(cmd[0], [*cmd, 'python3', '-IBS', str(TEST), *namespaces()], {})


def prepare(host_ns):
    check(HERE == TEST and Path.cwd() == Path('/work') and len(host_ns) == 4
          and all(a != b for a, b in zip(namespaces(), host_ns, strict=True))
          and os.getpid() != 1 and processes() == {1, os.getpid()}, 'private namespaces required')
    check(set(os.environ) <= set(ENV) | {'PWD'} and all(os.getenv(k) == v for k, v in ENV.items())
          and not any(Path(p).exists() for p in ('/home', '/run', '/root', '/sys'))
          and not any(Path('/dev').iterdir()) and set(p.name for p in Path('/usr/bin').iterdir()) == set(TOOLS)
          and not any(shutil.which(n) for n in CLIENTS), 'unexpected guest access')
    Path('/dev/null').touch(mode=0o600, exist_ok=False)  # private scratch file, not a device
    CTL.parent.mkdir(parents=True)
    for name, expected in INPUTS.items():
        path = Path('/in', name)
        if name != PATCH:
            path = shutil.copyfile(path, CTL.with_name(name))
        check(digest(path) == expected, 'guest input drift')
    CTL.chmod(0o700)
    sp.run(['patch', '--batch', '--fuzz=0', '-p1', '-N', '-i', '/in/' + PATCH], check=True,
           stdin=sp.DEVNULL, stdout=sp.DEVNULL, timeout=5)
    check(digest(CTL) == APPLIED, 'applied drift')
    sp.run(['bash', '-n', str(CTL)], check=True, timeout=5)
    for name in CLIENTS:
        stub = Path('/mock', name)
        stub.write_text(STUB)
        stub.chmod(0o700)
    print('namespaces=pid,net,user,mnt env=clean host_devices=0 real_clients=0', flush=True)
    for name, expected in INPUTS.items():
        print(name, expected)
    print('applied', APPLIED, flush=True)


# No CLI or import path to the supervisor outside this verified guest.
if __name__ != '__main__':
    raise ImportError('standalone guest test only')
if HERE != TEST:
    host()
prepare(sys.argv[1:])


def now():
    return time.clock_gettime(time.CLOCK_BOOTTIME)


def empty():
    try:
        os.waitid(os.P_ALL, 0, PEEK)  # None is a live child, not ECHILD
    except ChildProcessError:
        return True
    return False


def drain(proc, end, reaped):
    # The single waiter owns only this tree. Each parent exit can expose new
    # direct children across groups. Neither a /proc snapshot nor leader exit
    # ends the loop. Check parentage and signal via the same pidfd (#983).
    escalate = now() + GRACE
    sent = set()
    while not empty():
        if now() >= end:
            return False
        for pid in map(int, Path('/proc/thread-self/children').read_text().split()):
            fd = os.pidfd_open(pid)
            try:
                status = os.waitid(os.P_PIDFD, fd, PEEK)
                if status is not None:
                    if pid == proc.pid:
                        proc.wait()
                    else:
                        os.waitid(os.P_PIDFD, fd, os.WEXITED)
                        reaped.append([pid, status.si_code, status.si_status])
                    continue
                sig = signal.SIGTERM if now() < escalate else signal.SIGKILL
                if (pid, sig) not in sent:
                    try:
                        signal.pidfd_send_signal(fd, sig)
                    except ProcessLookupError:
                        pass  # still require wait and ECHILD
                    sent.add((pid, sig))
            finally:
                os.close(fd)
        time.sleep(.005)
    return now() < end


def supervise(start):
    check(HERE == TEST and len(list(Path('/proc/self/task').iterdir())) == 1 and empty()
          and signal.getsignal(signal.SIGCHLD) == signal.SIG_DFL, 'not an exclusive guest waiter')
    check(ctypes.CDLL(None).prctl(36, 1, 0, 0, 0) == 0, 'PR_SET_CHILD_SUBREAPER')
    pending = []
    signal.signal(signal.SIGTERM, lambda sig, _: pending.append(sig))
    for fd, name in ((8, 'pin'), (9, 'bridge')):
        with open(name, 'rb') as lock:
            os.dup2(lock.fileno(), fd)
        fcntl.flock(fd, LOCK)
    env = dict(ENV, TAB=TAB, DEVICE_LOCK_HELD='1', DEVICE_LOCK=str(Path('bridge').absolute()))
    with open('out', 'xb') as out, open('err', 'xb') as err:
        proc = sp.Popen([str(CTL), 'who', '--linux-only'], env=env, pass_fds=(8, 9),
                        start_new_session=True, stdin=sp.DEVNULL, stdout=out, stderr=err)
        while True:
            status = proc.poll()
            if status:
                first = status if status > 0 else 128 - status
            elif pending:
                first = 128 + pending[0]
            elif now() >= start + ACTION:
                first = 124
            elif status == 0:
                first = 0 if empty() else 65
            else:
                time.sleep(.005)
                continue
            break
        # Freeze the first error before signalling or reaping any survivors.
        stop = now()
        print(Path.cwd().name, f'frozen_first={first} at_ms={(stop-start)*1000:.1f}', flush=True)
        reaped = []
        clean = drain(proc, min(stop + REAP, start + WINDOW), reaped)
        if not first and pending:
            first = 128 + pending[0]
        result = dict(first=first, at=stop - start, cleanup=0 if clean else 65,
                      reaped=reaped, terms=len(pending), leader=proc.returncode)
        Path('result').write_text(json.dumps(result))
        return first or result['cleanup']  # no follow-up, retry or recovery


def parent(pid):
    rows = Path(f'/proc/{pid}/status').read_text().splitlines()
    return next(int(line.split()[1]) for line in rows if line.startswith('PPid:'))


def argv(pid):
    return Path(f'/proc/{pid}/cmdline').read_bytes().decode().split('\0')[:-1]


def busy(file, mode=fcntl.LOCK_EX):
    try:
        fcntl.flock(file, mode | fcntl.LOCK_NB)
    except BlockingIOError:
        return True
    return False  # keep the lock until close


def inspect_live(owner, ssh, locks):
    timer, ctl = parent(ssh), os.getsid(ssh)
    check(parent(owner) == os.getpid() and parent(ctl) == owner and ctl == os.getpgid(ctl) != os.getpgid(ssh),
          'wrong supervisor, session or transport group')
    check(Path(f'/proc/{ctl}/exe').samefile('/bin/bash') and argv(ctl) == ['/bin/bash', str(CTL), 'who', '--linux-only'],
          'wrong controller')
    # rrun is the left side of a pipeline; Bash may retain a subshell there.
    caller = parent(timer)
    check(caller == ctl or (parent(caller) == ctl and Path(f'/proc/{caller}/exe').samefile('/bin/bash')),
          'wrong pipeline')
    check(Path(f'/proc/{timer}/exe').samefile('/usr/bin/timeout')
          and argv(timer) == ['timeout', '-k', '5', '8', 'ssh', *SSH]
          and Path(f'/proc/{ssh}/exe').samefile('/usr/bin/python3')
          and argv(ssh) == ['/usr/bin/python3', '-IBS', '/mock/ssh', *SSH], 'wrong timeout or client')
    for fd, file in enumerate(locks, 8):
        for pid in (owner, ctl, timer, ssh):
            # An open of the same inode is not proof of inheriting its lock.
            rows = Path(f'/proc/{pid}/fdinfo/{fd}').read_text().splitlines()
            held = any(row.split()[2:6] == ['FLOCK', 'ADVISORY', 'WRITE', str(owner)]
                       for row in rows if row.startswith('lock:'))
            check(held and os.path.samestat(os.fstat(file.fileno()), Path(f'/proc/{pid}/fd/{fd}').stat()),
                  'wrong inherited lock or owner')
        check(busy(file) and busy(file, fcntl.LOCK_SH), 'original not exclusively locked')


def observe(case, expected):
    initial = processes()
    check(initial == {1, os.getpid()} and empty() and digest(CTL) == APPLIED, 'dirty start')
    root = Path('/work', case)
    root.mkdir()
    os.chdir(root)
    with open('pin', 'xb+') as pin, open('bridge', 'xb+') as bridge:
        locks = (pin, bridge)
        start = now()
        owner = os.fork()
        if not owner:
            pin.close()
            bridge.close()
            os._exit(supervise(start))
        handle = os.pidfd_open(owner)
        try:
            while not Path('ready').exists():
                check(now() < start + ACTION and os.waitid(os.P_PIDFD, handle, PEEK) is None, 'no live stub')
                time.sleep(.005)
            ssh = int(Path('ready').read_text())
            inspect_live(owner, ssh, locks)
            check(Path('calls').read_text().splitlines() == [json.dumps(['ssh', SSH])], 'unexpected initial access')
            live = now() - start
            check(live < ACTION, 'missed interruption point')
            if case == 'normal':
                Path('reply').touch(exist_ok=False)
            elif case == 'term':
                signal.pidfd_send_signal(handle, signal.SIGTERM)  # supervisor only
            while (exit_info := os.waitid(os.P_PIDFD, handle, os.WEXITED | os.WNOHANG)) is None:
                check(now() < start + WINDOW, 'supervisor exceeded window')
                time.sleep(.002)
        finally:
            os.close(handle)
        extra = processes() - initial  # includes zombies, before any log reads or teardown
        exclusive = [not busy(f) for f in locks]  # both original descriptions stay open
        print(case, f'live_ms={live*1000:.1f} inherited=8,9 other_pgrp=1 busy=2 extra={len(extra)}'
              f' exclusive={sum(exclusive)} exit={exit_info.si_status}', flush=True)
        check(not extra and empty() and all(exclusive), 'local exit not established')
        for f in locks:
            with open(f.name, 'rb') as contender:
                check(os.path.samestat(os.fstat(f.fileno()), os.fstat(contender.fileno()))
                      and busy(contender, fcntl.LOCK_SH), 'lock replaced or not exclusive')
        elapsed = now() - start
    result = json.loads(Path('result').read_text())
    calls = [json.loads(line) for line in Path('calls').read_text().splitlines()]
    direct = [ssh, os.CLD_KILLED, signal.SIGKILL] in result['reaped']
    print(case, f"first={result['first']} term_in={result['terms']}"
          f" leader={result['leader']} adopted_ssh_kill_wait={int(direct)} local_cleanup={result['cleanup']}"
          f" elapsed_ms={elapsed*1000:.1f}", flush=True)
    check(calls == [['ssh', SSH]], 'unexpected access')
    check(exit_info.si_code == os.CLD_EXITED and exit_info.si_status == result['first'] == expected
          and result['cleanup'] == 0 and result['terms'] == int(case == 'term') and elapsed < WINDOW,
          'first error, local cleanup or budget')
    check(live <= result['at'] <= elapsed and (result['at'] >= ACTION) == (case == 'timeout'), 'wrong deadline')
    check(Path('out').read_bytes() == (b'' if expected else b'who=linux_b\n') and not Path('err').stat().st_size,
          'unexpected reply')
    if expected:
        check(direct and result['leader'] not in (None, 0), 'missing adopted SSH wait')
    else:
        check(result['leader'] == 0 and not result['reaped'], 'dirty control')
    print(case, f'ssh=1 other=0 reply={int(not expected)} echild=1 continued=0', flush=True)


print(f'action_s={ACTION} grace_s={GRACE} reap_s={REAP} window_s={WINDOW} inner_s=8 target=TEST-NET-1', flush=True)
for scenario, code in [('normal', 0), ('timeout', 124), ('term', 143)]:
    observe(scenario, code)
