#!/usr/bin/env python3
"""D00 through the unmodified, read-only controller. Never execute an SSH string."""
import contextlib
import fcntl
import hashlib
import io
import json
import os
from pathlib import Path as P
import re
import runpy
import shutil
import signal
import subprocess as sp
import sys
import time
from types import SimpleNamespace

HERE = P(__file__).resolve()
GUEST = HERE == P('/in/transport')
D = SimpleNamespace(**runpy.run_path('/in/d00' if GUEST else str(HERE.with_name('test-daily-d00.py'))))
check = D.check
CLIENT = [P('device/scripts') / name for name in ('device-ctl', 'lib-device-lock.sh', 'lib-ssh.sh')]
DELAYED = ('stage-timeout', 'stage-term')
CASES = {'stage-timeout': 124, 'stage-term': 143, 'stage-lost': 255, 'land-lost': 1, 'ok': 0}
ATTEMPTS = P('/work/attempts')
WIRE = P('/work/wire.jsonl')
DELAY = P('/work/delayed')
TAB = 'root@fixture'
OPTS = ('-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 '
        '-o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o LogLevel=ERROR').split()
WHO = {'echo up': 'up', 'uname -r': D.UTS, 'hostname': 'fixture', 'qbootctl -a 2>/dev/null | head -1': 'Active slot: _b'}
PROBE = {'frame': D.W / 'frame.sh', 'runtime': D.S / 'check-elden-daily-runtime.sh', 'read': D.R / 'baseline/read.sh'}
GUARD = {'seal': D.R / 'seal', 'sensor': D.W / 'sensor.sh', 'ready': D.PKG / 'extra' / D.READY,
         'condition': D.PKG / 'extra' / D.COND}


def boundary(tool, argv):
    # Observe, don't wrap, timeout and the Bash caller (including who subshells).
    parent = P('/proc') / str(os.getppid())
    caller = P('/proc') / re.search(r'^PPid:\s+(\d+)$', (parent / 'status').read_text(), re.M)[1]
    timer, ctl = [(p / 'cmdline').read_text().rstrip('\0').split('\0') for p in (parent, caller)]
    check(ctl[:2] == ['/bin/bash', str(CLIENT[0])] and (caller / 'exe').samefile('/bin/bash'), ctl)
    check(timer[:3] == ['timeout', '-k', '5'] and timer[4:] == [tool, *argv]
          and (parent / 'exe').samefile('/usr/bin/timeout'), timer)
    check(argv[:-2] == ['-n' if tool == 'ssh' else '-q', *OPTS], argv)
    check(os.environ['TAB'] == TAB and os.environ['DEV_LEASE_SERIAL'] == D.SER
          and os.environ['DEVICE_LOCK_HELD'] == '1' and os.environ['DEVICE_LOCK'] == str(D.BRIDGE), 'wrong target')
    pin, = D.BOARD.glob('*.lease')
    row = json.loads(pin.read_text())
    check(row['mode'] == 'critical' and row['serial'] == D.SER, 'wrong pin')
    fds = P('/proc/self/fd')
    pin_fd, = [p.name for p in fds.iterdir() if p.exists() and p.samefile(pin)]
    for fd, path in [('9', D.BRIDGE), (pin_fd, pin)]:
        check((fds / fd).samefile(path) and re.search(r'^lock:\s+\d+: FLOCK\s+ADVISORY\s+WRITE\s+' + row['pid'] + r'\s',
              (fds.parent / 'fdinfo' / fd).read_text(), re.M), 'missing scheduler flock')
    return ctl, timer


def folder(kind):
    if kind == 'guard':
        kind = 'remove' if D.POSTED.exists() else 'stage'
    return P('/work') / kind


def transfer(case, ctl, timer):
    source, dest, *mode = ctl[3:]
    dst = P(dest)
    files = GUARD if dst.name in GUARD else PROBE
    root = folder('guard' if files is GUARD else 'probe').read_text()
    src = files[dst.name]
    check(mode == ['--mode', '600'] and dst == P(root) / dst.name and src.resolve() == P(source).absolute()
          and src.is_file() and src.stat().st_size > 0, 'unexpected put')
    new = dst.with_name(dst.name + '.dctl-new')
    t, tool = timer[3:5]
    a, b = timer[-2:]
    sha = D.h(src)
    if tool == 'scp':
        check((t, a, b) == ('60', source, f'{TAB}:{new}') and not dst.exists() and not new.exists(), 'scp or replay')
        shutil.copyfile(src, new)
        check(D.h(new) == sha, 'staging bytes')
        return '', 0, 'new ' + sha
    check(a == TAB, a)
    if b == f"chmod 600 -- '{new}' && mv -f -- '{new}' '{dst}'":
        check(t == '20' and new.is_file() and not dst.exists(), 'land')
        new.chmod(0o600)
        new.replace(dst)
        check(not new.exists() and dst.stat().st_mode & 0o777 == 0o600 and D.h(dst) == sha, 'landing bytes')
        lost = case == 'land-lost' and dst.name == 'condition'
        return '', 255 if lost else 0, 'dst 600; new absent'
    path = new if new.exists() else dst
    check(t == '15' and b == f"sha256sum -- '{path}' | cut -c1-64" and D.h(path) == sha, 'SHA request')
    return D.h(path) + '\n', 0, ''


def remote(case, cmd):
    # All strings, including cleanup lists and the sensor argument vector, must match exactly.
    launch = runpy.run_path(str(D.ENTRY))
    allowed = {launch[k] for k in ('IDENTIFY', 'POWER', 'FAILED', 'READBACK')} | {
        'uname -r; cat /proc/sys/kernel/random/boot_id', 'cat /proc/cmdline', 'dmesg',
        launch['FAILED'] + '; cat /sys/kernel/debug/devices_deferred', 'sync && systemctl reboot',
        'cat /proc/sys/kernel/random/boot_id', 'systemctl is-system-running --wait',
        'sha256sum ' + str(D.SENSOR.parent / '.window'), 'journalctl -b -q -u elden-sensorspd -o cat --no-pager'}
    for kind, files in [('probe', PROBE), ('guard', GUARD)]:
        record = folder(kind)
        pattern = f'/tmp/d00-{kind}.XXXXXXXXXX'
        if cmd == 'mktemp -d ' + pattern:
            check(not record.exists(), 'repeat upload')
            root = sp.check_output(['mktemp', '-d', pattern], text=True).strip()
            check(re.fullmatch(r'/tmp/d00-' + kind + r'\.[a-zA-Z0-9]{10}', root), root)
            D.put(record, root)
            return root + '\n', 0, ''
        if not record.exists():
            continue
        root = record.read_text()
        if kind == 'probe':
            allowed.update([f'sh {root}/frame {D.PRE} wake', f'sh {root}/runtime', f'sh {root}/read {D.PRE}'])
            paths = [f'{root}/{n}{s}' for s in ('', '.dctl-new') for n in ('frame', 'read', 'runtime')]
        else:
            paths = [f'{root}/{n}{s}' for n in files for s in ('', '.dctl-new')]
            if cmd.startswith(f'sh {root}/sensor '):
                action = record.name
                args = ['sh', root + '/sensor', action, D.PRE if action == 'stage' else D.POST, D.UTS,
                        hashlib.sha256((D.CMD+'\n').encode()).hexdigest(), D.PROD, 'a'*64, '/dev/test', D.h(GUARD['seal'])]
                check(cmd == ' '.join(args) and all(D.h(P(root) / n) == D.h(p) for n, p in files.items()), 'sensor')
                out = sp.check_output(args, stdin=sp.DEVNULL).decode('ascii')  # preserve CR/LF
                check(out == ('staged\n' if action == 'stage' else 'removed 22\n'), 'device receipt')
                if case == 'stage-lost' and action == 'stage':
                    return '', 255, 'withheld ' + out.strip()
                if case in DELAYED and action == 'stage':
                    # Delay the reply, not the writer. Do not simulate a 124 exit.
                    return '', None, ('delayed staged; TERM before reply' if case == 'stage-term'
                                      else 'delayed staged; no reply at deadline')
                return out, 0, ''
        allowed.add('rm -f -- ' + ' '.join(paths) + f' && rmdir {root} && test ! -e {root}')
    check(cmd in allowed, 'not allowlisted: ' + cmd)
    with contextlib.redirect_stdout(io.StringIO()) as stdout:
        code = D.remote(cmd, case)
    return stdout.getvalue(), code, ''


def adapter(tool, argv):
    # Even a failure hidden by a pipe or stderr redirection must fail the audit.
    with ATTEMPTS.open('a') as f:
        print(tool, file=f)
    case = D.CASE.read_text()
    ctl, timer = boundary(tool, argv)
    if ctl[2] == 'put':
        out, code, observed = transfer(case, ctl, timer)
    else:
        cmd = argv[-1]
        check(tool == 'ssh' and argv[-2] == TAB, 'not fixture ssh')
        if ctl[2:] in (['who'], ['wait-ssh', '180']):
            check(timer[3] == '8' and (ctl[2] == 'who' or cmd == 'echo up'), timer)
            out, code, observed = WHO[cmd] + '\n', 0, ''
        else:
            check(ctl[2:] == ['ssh', cmd] and timer[3] == ('180' if '/read ' in cmd and cmd.startswith('sh ') else '90'), ctl)
            out, code, observed = remote(case, cmd)
    with WIRE.open('a') as f:
        print(json.dumps([ctl, timer, out, code, observed]), file=f)
    if code is None:
        if case == 'stage-term':
            signal.signal(signal.SIGTERM, signal.SIG_IGN)  # require escalation in this case only
        D.put(DELAY.with_suffix('.new'), f'{os.getpid()} {time.monotonic()}').replace(DELAY)
        time.sleep(75)  # longer than Window.call (60), shorter than device-ctl ssh (90)
        sys.stdout.write('staged\n')
        return 0
    sys.stdout.write(out)
    return code


def busy(f):
    try:
        fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return True
    return False  # retain both until the observer closes its own open descriptions


def processes():
    return {int(p.name) for p in P('/proc').iterdir() if p.name.isdigit()}


def parent(pid):
    status = P(f'/proc/{pid}/status').read_text()
    return int(re.search(r'^PPid:\s+(\d+)$', status, re.M)[1])


def observe_delay(entry, case, approval, pin, bridge):
    # In the original controller, ssh is below timeout below Bash. Confirm both
    # inherited files and target the *window*, not its group or the stuck client.
    pid, start = DELAY.read_text().split()
    ssh = int(pid)
    timer = parent(ssh)
    ctl = parent(timer)
    held = parent(ctl)
    fd = os.pidfd_open(held)
    try:
        scheduler = parent(held)
        check(parent(scheduler) == entry.pid and parent(entry.pid) == os.getpid()
              and str(scheduler) == json.loads(pin.read_text())['pid']
              and P(f'/proc/{held}/cmdline').read_text().split('\0') == [*D.LAUNCH, '--held', 'D00', approval, '']
              and P(f'/proc/{ctl}/exe').samefile('/bin/bash') and P(f'/proc/{timer}/exe').samefile('/usr/bin/timeout')
              and b'/in/transport\0ssh\0' in P(f'/proc/{ssh}/cmdline').read_bytes(), 'wrong ancestry')
        check(os.getsid(ssh) == ctl == os.getpgid(ctl) != os.getpgid(ssh), 'no separate transport group')
        fds = P(f'/proc/{ssh}/fd')
        check((fds / '9').samefile(bridge) and any(p.samefile(pin) for p in fds.iterdir()), 'wrong inherited files')
        if case == 'stage-term':
            signal.pidfd_send_signal(fd, signal.SIGTERM)
        return float(start)
    finally:
        os.close(fd)


def observe(approval, case):
    # Independent of --held and scheduler status. The private PID namespace
    # starts with just init and us. Count *all* extra tasks, including zombies,
    # immediately after wait, before reading logs or tearing down the sandbox.
    initial = processes()
    check(initial == {1, os.getpid()} and os.getpid() != 1, 'not a fresh private PID namespace')
    args, env = D.launch_args(approval, case)
    out, err = P('/work/entry.out'), P('/work/entry.err')
    with out.open('x') as stdout, err.open('x') as stderr:
        deadline = time.monotonic() + 115
        entry = sp.Popen(args, env=env, stdout=stdout, stderr=stderr, stdin=sp.DEVNULL)
        ready = DELAY if case in DELAYED else WIRE
        while not ready.exists():
            check(entry.poll() is None and time.monotonic() < deadline, 'entry stopped before observation')
            time.sleep(.01)
        pin, = D.BOARD.glob('*.lease')
        with pin.open() as p, D.BRIDGE.open() as b:
            check(busy(p) and busy(b), 'original flock missing')
            if case in DELAYED:
                start = observe_delay(entry, case, approval, pin, D.BRIDGE)
            code = entry.wait(timeout=deadline - time.monotonic())
            extra = processes() - initial
            locks = dict(extra_processes=len(extra), pin_busy=busy(p), bridge_busy=busy(b))
            if case in DELAYED:
                elapsed = time.monotonic() - start
            check(os.path.samestat(D.BRIDGE.stat(), os.fstat(b.fileno())), 'bridge replaced')
            if case == 'ok':  # scheduler unlinks on success; observer still has the original inode
                check(os.fstat(p.fileno()).st_nlink == 0, 'unexpected successful pin')
            else:
                check(os.path.samestat(pin.stat(), os.fstat(p.fileno())), 'pin replaced')
    observation = dict(busy_before=2, signal='TERM' if case == 'stage-term' else '-',
                       original_pin_linked=case != 'ok', after_exit=locks)
    if case in DELAYED:
        observation.update(separate_pgrp=True, delay_to_check_s=round(elapsed, 3))
    print('observer', case, json.dumps(observation), file=sys.stderr, flush=True)
    check(not any(locks.values()), 'controller returned with live transport or lock')
    if case in DELAYED:
        check(elapsed < (70 if case == 'stage-timeout' else 10), 'late observation')
    return (code, out.read_text(), err.read_text()), observation


def verify(case, first, observation):
    rc = CASES[case]
    ok, pending = not rc, case == 'stage-lost' or case in DELAYED
    check(first[:2] == (rc, f'D00 critical rc={rc} free={int(ok)}\n'), first)
    rows = [json.loads(line) for line in WIRE.read_text().splitlines()]
    check(ATTEMPTS.read_text().splitlines() == [r[1][4] for r in rows], 'missing or rejected transport call')
    calls = [json.loads(s) for s in D.TRACE.read_text().splitlines()]
    check([a[0] for a in calls] == ['python3', 'dev-lease', 'device-regression.sh'] +
          ([] if pending else ['fixture-screen-teardown.sh']), 'extra entry, recovery or ctl stub')
    # Each put must traverse exactly scp, temporary SHA, chmod+mv, landed SHA, in that order.
    transfers, receipts, who, actions = [], [], [], []
    for ctl, timer, *_ in rows:
        if ctl[2] == 'put':
            src, dst = map(P, ctl[3:5])
            if timer[4] == 'scp':
                transfers.append((dst, []))
            check(transfers[-1][0] == dst, 'mixed files')
            transfers[-1][1].append(timer[3])
            if len(transfers[-1][1]) == 4:
                receipts.append(f'put: {dst} sha={D.h(src)} size={src.stat().st_size}')
        elif ctl[2] == 'who':
            who.append(timer[-1])
        elif ctl[2] == 'ssh' and ctl[3].startswith('sh /tmp/d00-guard.'):
            actions.append(ctl[3].split()[2])
    names = [*PROBE, *GUARD] + (list(GUARD) if ok else [])
    check([p.name for p, _ in transfers] == names and [ts for _, ts in transfers] ==
          [['60', '15', '20', '15']] * len(receipts) + ([['60', '15', '20']] if case == 'land-lost' else []), 'put order')
    fault = {'ok': [], 'land-lost': [[255, 'dst 600; new absent']], 'stage-lost': [[255, 'withheld staged']],
             'stage-timeout': [[None, 'delayed staged; no reply at deadline']],
             'stage-term': [[None, 'delayed staged; TERM before reply']]}
    check([r[3:] for r in rows if r[3] != 0] == fault[case], 'wrong fault')
    outputs = sorted(D.R.glob('*.out'))
    actual = [s for p in outputs for s in p.read_text().splitlines() if s.startswith('put: ')]
    check(actual == receipts, 'controller receipt')
    reports = [p.read_text() for p in outputs if p.name.endswith('-who.out')]
    check(reports and who == list(WHO) * len(reports) and all(TAB in s and '内核=' + D.UTS in s and
          'active槽 : _b' in s for s in reports) and len(reports) == len(list(D.R.glob('*-identity.out'))), 'who')
    check(actions == (['stage', 'remove'] if ok else ['stage'] if pending else []) and
          sum(r[1][-1] == 'sync && systemctl reboot' for r in rows) == int(ok) == D.POSTED.exists(), 'replay or reboot')
    raw = [line.split('\t') for line in (D.R / 'events.tsv').read_text().splitlines()]
    events = [e[1:] for e in raw]
    failures = [e[1:3] for e in events if e[0] == 'end' and e[2] != '0']
    errors = [e for e in events if e[0] in ('error', 'cleanup-error')]
    check(events[-1] == ['exit', str(rc), '65' if pending else '0', '-'] and not (D.R / 'handoff.json').exists(), 'exit')
    diagnostic = ''
    if ok:
        check(not failures and not errors, 'unexpected error')
    else:
        (key, value), = failures
        check(key.endswith('-stage' if pending else '-put') and value == str(rc) and ['error', value, key] in events
              and not (D.R / (key + '.out')).read_bytes(), 'first error')
        if pending:
            check(['cleanup-error', '65', 'no guard completion; retain private upload'] in events, 'no pending marker')
            if case in DELAYED:
                start, end = [float(e[0]) for e in raw if e[2] == key and e[1] in ('start', 'end')]
                check((60 <= end - start < 65) if case == 'stage-timeout' else (0 < end - start < 5), 'outer deadline')
                diagnostic = f'stage wall={end-start:.3f}s'
        else:
            diagnostic, = [s for s in (D.R / (key + '.err')).read_text().splitlines() if '落位失败' in s]
    after = json.loads((D.W / 'critical-after.json').read_text())
    check(after['free'] == int(ok) and [r['state'] for r in after['leases']] == ([] if ok else ['recovery'])
          and len(list(D.BOARD.glob('*.lease'))) == int(not ok), 'isolation')
    evidence = D.E / 'round-1'
    check((evidence / 'baseline/cleanup.tsv').read_text() == 'remote_tmp\tabsent\n' and
          not (D.R / 'baseline/tmpdir').exists(), 'probe cleanup')
    for p in (D.E / 'baseline.tsv', D.E / 'window-baseline.tsv', D.W / 'target.sha256', evidence / 'post.tsv',
              evidence / 'stage.txt', evidence / 'remove.txt', evidence / 'restored.tsv'):
        check(p.exists() == ok, p)
    guard = P(P('/work/stage').read_text())
    check(list(P('/tmp').glob('d00-*')) == ([guard] if pending else []) and
          D.SENSOR.parent.exists() == (P('/') / D.READY).exists() == pending, 'upload or installed residue')
    if pending:
        check({p.name for p in guard.iterdir()} == set(GUARD) and all(D.h(guard / k) == D.h(v) for k, v in GUARD.items())
              and D.h(D.SENSOR) == D.h(GUARD['condition']) and D.h(P('/') / D.READY) == D.h(GUARD['ready'])
              and D.h(D.SENSOR.parent / '.window') == D.h(GUARD['seal']), 'lost private evidence')
    if ok:
        check((evidence / 'stage.txt').read_text() == 'staged\n' and (evidence / 'remove.txt').read_text() == 'removed 22\n'
              and 'pid_unchanged\t1' in (evidence / 'cleanup.tsv').read_text() and
              (evidence / 'screen.txt').read_text() == 'drm_dpms=Off\nbl_power=4\n', 'return readback')
        data = dict(line.split('\t') for line in (evidence / 'restored.tsv').read_text().splitlines())
        check(data['BOOT_ID'] == D.POST and data['BOOT_SHA'] == D.PROD and data['GRUB_SHA'] == 'a'*64 and
              data['FAILED'] == '0' and data['SCREEN'] == 'Off/4', 'return identity')
    result = dict(case=case, calls=len(rows), who=len(reports), scp=len(transfers), receipts=len(receipts),
                  guard=actions, reboot=int(D.POSTED.exists()), errors=errors, exit=events[-1][1:], free=after['free'],
                  uploads=sorted(p.name for p in guard.iterdir()) if guard.exists() else [], installed=D.SENSOR.exists(),
                  handoff=(D.R / 'handoff.json').exists(), baseline=(D.E / 'baseline.tsv').exists(),
                  diagnostic=diagnostic, **observation)
    payload = json.dumps([result, rows, actual, reports[0]], ensure_ascii=False).replace(D.h(GUARD['seal']), '<SEAL_SHA>')
    for tag in ('probe', 'stage', 'remove'):
        p = P('/work') / tag
        if p.exists():
            payload = payload.replace(p.read_text(), '/tmp/<' + tag + '>')
    print(payload)


def prepare(case):
    check(all(os.statvfs(p).f_flag & os.ST_RDONLY for p in CLIENT) and not any(shutil.which(n) for n in
          ('ssh', 'scp', 'dev-lease', 'adb', 'fastboot', 'sudo')) and not P('/usr/lib/android-sdk').exists()
          and not P('/usr/lib/openssh').exists(), 'isolation')
    D.put(D.CASE, case)
    return D.fixture(case, CLIENT)


def guest(case):
    approval = prepare(case)
    for tool in ('ssh', 'scp'):
        D.put(P('/mock') / tool, f'#!/bin/sh\nexec python3 -IB /in/transport {tool} "$@"\n', True)
    first, observation = observe(approval, case)
    if first[0] != CASES[case]:
        for path in [D.W / 'critical.err', D.R / 'events.tsv', *D.R.glob('*.err')]:
            if path.exists() and path.stat().st_size:
                print(path.name, path.read_text()[-700:], file=sys.stderr)
    verify(case, first, observation)


def host(cases):
    root = HERE.parents[3]
    os.chdir(root)
    check(cases and all(c in CASES for c in cases), 'expected: ' + ' '.join(CASES))
    cmd = D.sandbox(root, originals=CLIENT, binaries='basename date timeout wc cut sed flock'.split())
    cmd.extend(['--ro-bind', str(HERE), '/in/transport', 'python3', '-IB', '/in/transport', 'guest'])
    table = []
    for path in CLIENT:
        print('ro', D.h(path), path)
    print('OPTS', json.dumps(OPTS))
    print('id [ctl_argv, timeout_argv, stdout, rc, observation] (null = no reply)')
    for case in cases:
        raw = sp.check_output([*cmd, case], text=True, stdin=sp.DEVNULL, timeout=160)
        result, rows, receipts, who = json.loads(raw)
        if not table:
            print('first who', json.dumps(who, ensure_ascii=False))
        order = []
        for ctl, timer, *reply in rows:
            line = json.dumps([ctl, timer[:6] + ['<OPTS>'] + timer[-2:], *reply], ensure_ascii=False)
            if line not in table:
                table.append(line)
                print(len(table), line)
            order.append(table.index(line) + 1)
        print(case, 'order', ','.join(map(str, order)))
        print(case, 'ctl stdout', json.dumps(receipts))
        print('summary', json.dumps(result, ensure_ascii=False), flush=True)
        check(not any(result['after_exit'].values()), 'controller returned with live transport or lock')


if __name__ == '__main__':
    if not GUEST:
        host(sys.argv[1:] or list(CASES))
    else:
        check(D.inside() and not P('/usr/bin/scp').exists(), 'sandbox missing')
        if sys.argv[1] == 'guest':
            guest(sys.argv[2])
        else:
            check(sys.argv[1] in ('ssh', 'scp'), 'not a fixture adapter')
            sys.exit(adapter(sys.argv[1], sys.argv[2:]))
