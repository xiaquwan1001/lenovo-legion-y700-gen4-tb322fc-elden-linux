#!/usr/bin/env python3
"""One D00 stage, two independent children of the bwrap observer, no real peer."""
import hashlib
import json
import os
from pathlib import Path as P
import re
import runpy
import select
import signal
import stat
import subprocess as sp
import sys
from types import SimpleNamespace

HERE = P(__file__).resolve()
GUEST = HERE == P('/in/inflight')
TRANSPORT = P('/in/transport') if GUEST else HERE.with_name('test-daily-d00-transport.py')
T = SimpleNamespace(**runpy.run_path(str(TRANSPORT)))
D, check = T.D, T.check
CASE = 'stage-inflight'
E = D.E / 'round-1'
MARKER, HELPER = D.SENSOR.parent / '.window', P('/') / D.READY
REQUEST, DROP, PAUSED, RESUME = [P('/work') / n for n in ('request', 'disconnect', 'paused', 'resume')]
TOOLS, LOG = P('/work/writer'), P('/work/actions')
CMD_SHA = hashlib.sha256((D.CMD+'\n').encode()).hexdigest()
# #983 stage-lost: expanded argv/stdout/rc (not the observer's comment), puts and first who.
CONTROL = '703b9c5f6581a9fe4f84dcf0f94a1e0db860dd73f3bda34006a0cd4b1f0d0aa7'


def report(point, **data):
    print(point, json.dumps(data, separators=(',', ':')), flush=True)


def stage_args():
    root = T.folder('stage').read_text()
    check(re.fullmatch(r'/tmp/d00-guard\.[a-zA-Z0-9]{10}', root), 'not fixture guard')
    return ['sh', root+'/sensor', 'stage', D.PRE, D.UTS, CMD_SHA, D.PROD, 'a'*64, '/dev/test', D.h(T.GUARD['seal'])]


def probe_tail():
    root = T.folder('probe').read_text()
    files = ' '.join(f'{root}/{n}{s}' for s in ('', '.dctl-new') for n in ('frame', 'read', 'runtime'))
    return [*T.WHO, runpy.run_path(str(D.ENTRY))['IDENTIFY'], 'uname -r; cat /proc/sys/kernel/random/boot_id',
            f'rm -f -- {files} && rmdir {root} && test ! -e {root}']


def adapter(tool, argv):
    cmd = argv[-1]
    once = P('/work/requested')
    if once.exists() and (tool != 'ssh' or cmd not in probe_tail()):
        # Keep even an attempt hidden by the caller's stderr redirection.
        with T.ATTEMPTS.open('a') as f:
            print('rejected', file=f)
        raise RuntimeError('unexpected command after disconnect')
    if tool != 'ssh' or not cmd.startswith('sh /tmp/d00-guard.'):
        return T.adapter(tool, argv)
    # The controller's descendant never starts a writer or waits for its result.
    once.touch(exist_ok=False)
    with T.ATTEMPTS.open('a') as f:
        print(tool, file=f)
    ctl, timer = T.boundary(tool, argv)
    check(argv[-2] == T.TAB and ctl[2:] == ['ssh', cmd] and timer[3] == '90' and cmd == ' '.join(stage_args()),
          'unexpected sensor command')
    REQUEST.write_text(json.dumps([os.getpid(), cmd]))
    check(DROP.read_text() == 'disconnect', 'disconnect handshake')
    with T.WIRE.open('a') as f:
        print(json.dumps([ctl, timer, '', 255, 'after seal, before ready']), file=f)
    return 255


def setup():
    for fifo in (REQUEST, DROP, PAUSED, RESUME):
        os.mkfifo(fifo, 0o600)
    for tool in ('ssh', 'scp'):
        D.put(P('/mock') / tool, f'#!/bin/sh\nexec python3 -IB /in/inflight {tool} "$@"\n', True)
    # Only the independent sh sees this PATH prefix. Log successful calls, not
    # guessed effects. The real install of seal has returned before ready starts.
    D.put(TOOLS / 'install', f'''#!/bin/sh
set -eu
case "$*" in
    '-m 600 seal {MARKER}'|'-m 644 condition {D.SENSOR}') ;;
    '-m 755 ready {HELPER}')
        exec 0<> {RESUME}
        printf %s "$$" > {PAUSED}
        read -r go
        test "$go" = continue
        exec 0</dev/null ;;
    *) exit 97 ;;
esac
/usr/bin/install "$@"
printf 'install %s\\n' "$*" >> {LOG}
''', True)
    for name in ('systemctl', 'ps'):
        D.put(TOOLS / name, f'''#!/bin/sh
set -eu
/mock/{name} "$@"
printf '{name} %s\\n' "$*" >> {LOG}
''', True)


def receive(fifo, child):
    # The sender stays alive for the acknowledgement. If it exits earlier,
    # report that instead of waiting on a FIFO nobody can open for writing.
    fd = os.pidfd_open(child.pid)
    try:
        with os.fdopen(os.open(fifo, os.O_RDONLY | os.O_NONBLOCK), 'rb', buffering=0) as pipe:
            ready, _, _ = select.select([pipe, fd], [], [])
            if fd in ready:
                raise RuntimeError(f'{fifo.name}: producer exited rc={child.wait()}')
            os.set_blocking(pipe.fileno(), True)
            return pipe.read()
    finally:
        os.close(fd)


def files(guard, original, complete):
    def mode(path, expected, data=None):
        s = path.lstat()
        check(path.resolve() == path and s.st_uid == s.st_gid == 0 and stat.S_IMODE(s.st_mode) == expected, 'owner/mode')
        if data is None:
            check(stat.S_ISDIR(s.st_mode), 'not directory')
        else:
            check(stat.S_ISREG(s.st_mode) and s.st_nlink == 1 and path.read_bytes() == data, 'file bytes/links')
        return f'{expected:04o}'

    dirs = {'guard': mode(guard, 0o700), 'dropin': mode(MARKER.parent, 0o700)}
    check({p.name for p in guard.iterdir()} == set(original), 'upload set')
    uploads = {n: mode(guard / n, 0o600, data) for n, data in original.items()}
    check(set(MARKER.parent.iterdir()) == ({MARKER, D.SENSOR} if complete else {MARKER}), 'drop-in set')
    installed = {'.window': mode(MARKER, 0o600, original['seal'])}
    if complete:
        installed.update(ready=mode(HELPER, 0o755, original['ready']),
                         condition=mode(D.SENSOR, 0o644, original['condition']))
    else:
        check(not os.path.lexists(HELPER), 'premature helper')
    return dict(dirs=dirs, upload=uploads, installed=installed)


def actions(complete):
    unit = D.UNIT.name
    props = [f'systemctl show -p {p} --value {unit}' for p in ('User', 'DropInPaths', 'ExecCondition')]
    expected = [props[0], f'systemctl is-enabled {unit}', *props[1:], f'systemctl is-active {unit}',
                'ps -eo comm', f'install -m 600 seal {MARKER}']
    if complete:
        expected.extend([f'install -m 755 ready {HELPER}', f'install -m 644 condition {D.SENSOR}',
                         'systemctl daemon-reload', *props[1:]])
    actual = LOG.read_text().splitlines()
    check(actual == expected, 'install or service call order')
    return actual


def blocked(writer, gate, pin):
    check(writer.poll() is None and T.parent(writer.pid) == os.getpid() and T.parent(gate) == writer.pid
          and os.getsid(writer.pid) == os.getsid(gate) == writer.pid and P(f'/proc/{gate}/fd/0').samefile(RESUME)
          and not select.select([writer.stdout], [], [], 0)[0], 'not waiting for ready or premature receipt')
    install = ['/bin/sh', str(TOOLS / 'install'), '-m', '755', 'ready', str(HELPER)]
    for pid, args in [(writer.pid, stage_args()), (gate, install)]:
        proc = P('/proc') / str(pid)
        check((proc / 'cmdline').read_text().split('\0') == [*args, ''] and (proc / 'exe').samefile('/bin/sh'),
              'unexpected writer or gate')
        check(not any(fd.samefile(lock) for fd in (proc / 'fd').iterdir() for lock in (pin, D.BRIDGE)),
              'writer inherited controller fd')


def wire():
    rows = [json.loads(s) for s in T.WIRE.read_text().splitlines()]
    check(T.ATTEMPTS.read_text().splitlines() == [r[1][4] for r in rows], 'unaccounted adapter call')
    i, = [i for i, r in enumerate(rows) if r[3] != 0]
    writers = [n for n, row in enumerate(rows) if row[0][2] == 'ssh' and row[0][3].startswith('sh /tmp/d00-guard.')]
    check(writers == [i] and rows[i][0][2:] == ['ssh', ' '.join(stage_args())] and rows[i][2:4] == ['', 255]
          and [r[1][-1] for r in rows[i+1:]] == probe_tail(), 'wrong loss or extra cleanup')
    outputs = sorted(D.R.glob('*.out'))
    puts = [s for p in outputs for s in p.read_text().splitlines() if s.startswith('put: ')]
    who = [p.read_text() for p in outputs if p.name.endswith('-who.out')]
    trace = [[ctl, timer[:6]+['<OPTS>']+timer[-2:], out, rc] for ctl, timer, out, rc, _ in rows]
    data = json.dumps([trace, puts, who[0]], separators=(',', ':')).replace(D.h(T.GUARD['seal']), '<SEAL_SHA>')
    for tag in ('probe', 'stage'):
        data = data.replace(T.folder(tag).read_text(), '/tmp/<' + tag + '>')
    digest = hashlib.sha256(data.encode()).hexdigest()
    check(digest == CONTROL and len(puts) == 7 and who == [who[0]]*4, 'not the stage-lost control trace')
    return dict(calls=len(rows), stage_calls=len(writers), stage_at=i+1, puts=len(puts), who=len(who), trace=digest)


def verdict(pin, record, guard):
    events = [s.split('\t')[1:] for s in (D.R / 'events.tsv').read_text().splitlines()]
    starts = [e[1] for e in events if e[0] == 'start']
    ends = [e for e in events if e[0] == 'end']
    failed, = [e for e in ends if e[2] != '0']
    errors = [e for e in events if e[0] in ('error', 'cleanup-error')]
    raw = (D.R / '017-stage.out').read_bytes()
    check(starts == [e[1] for e in ends] and starts[-4:] == ['017-stage', '018-who', '019-identity', '020-restore']
          and failed[1:4] == ['017-stage', '255', hashlib.sha256(raw).hexdigest()] and raw == b''
          and events[-1] == ['exit', '255', '65', '-'] and errors == [
              ['cleanup-error', '65', 'no guard completion; retain private upload'], ['error', '255', '017-stage']],
          'wrong first error, cleanup or exit')
    calls = [json.loads(s)[0] for s in D.TRACE.read_text().splitlines()]
    check(calls == ['python3', 'dev-lease', 'device-regression.sh'], 'extra window, recovery or blank')
    check(list(P('/tmp').glob('d00-*')) == [guard] and not (D.R / 'baseline/tmpdir').exists()
          and (E / 'baseline/cleanup.tsv').read_bytes() == b'remote_tmp\tabsent\n', 'probe cleanup')
    forbidden = ('stage.txt', 'post.tsv', 'remove.txt', 'screen.txt', 'cleanup.tsv', 'restored.tsv')
    check(not any(os.path.lexists(p) for p in [D.POSTED, D.R / 'handoff.json', D.E / 'baseline.tsv',
              D.E / 'window-baseline.tsv', D.W / 'target.sha256', *(E / n for n in forbidden)]), 'false completion')
    state = json.loads((D.W / 'critical-after.json').read_text())
    check(list(D.BOARD.glob('*.lease')) == [pin] and pin.stem == record['id'] == P('/work/quarantine').read_text()
          and json.loads(pin.read_text()) == record and record['owner'] == 'elden:'+D.RUN+'-D00'
          and record['mode'] == 'critical' and record['serial'] == D.SER and record['state'] == 'held'
          and state['leases'] == [dict(record, state='recovery')] and not state['queue'] and state['free'] == 0,
          'original quarantine lost')
    return dict(**wire(), errors=errors, exit=events[-1][1:], tail=starts[-3:], received_B=len(raw),
                quarantine=len(state['leases']), free=state['free'], replay=0, remove=0, handoff=0,
                blank=0, reboot=0, baseline=0)


def observe(approval, initial):
    args, env = D.launch_args(approval, CASE)
    entry = sp.Popen(args, env=env, stdin=sp.DEVNULL, stdout=sp.PIPE)
    ssh, cmd = json.loads(receive(REQUEST, entry))
    pin, = D.BOARD.glob('*.lease')
    record = json.loads(pin.read_text())
    timer = T.parent(ssh)
    held = T.parent(T.parent(timer))  # device-ctl, then --held
    scheduler = T.parent(held)
    check(P(f'/proc/{held}/cmdline').read_text().split('\0') == [*D.LAUNCH, '--held', 'D00', approval, '']
          and str(scheduler) == record['pid'] and T.parent(scheduler) == entry.pid and T.parent(entry.pid) == os.getpid(),
          'not the entry transport')
    argv = stage_args()  # construct from fixture constants; never execute the SSH string
    guard = P(argv[1]).parent
    original = {n: p.read_bytes() for n, p in T.GUARD.items()}
    identity = runpy.run_path(str(D.ENTRY))['fields']((E / 'pre.tsv').resolve())
    check(identity == dict(UTS=D.UTS, BOOT_ID=D.PRE, SLOT='b', BOOT_SHA=D.PROD, GRUB_SHA='a'*64,
                           ROOT='/dev/test', CMD_SHA=CMD_SHA) and cmd == ' '.join(argv)
          and re.fullmatch(rb'[0-9a-f]{64}\n', original['seal']) and not os.path.lexists(MARKER.parent)
          and not os.path.lexists(HELPER) and original['sensor'] == (P('/in') / D.S / 'd00-sensor.sh').read_bytes()
          and all((guard / n).read_bytes() == data for n, data in original.items()), 'stage inputs or identity')
    writer = sp.Popen(argv, start_new_session=True, close_fds=True, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.PIPE,
                      env={'PATH': f'{TOOLS}:/mock:/usr/bin', 'LC_ALL': 'C'})
    gate = int(receive(PAUSED, writer))
    with pin.open() as p, D.BRIDGE.open() as b:
        check(T.busy(p) and T.busy(b), 'original locks not held')
        blocked(writer, gate, pin)
        marker = MARKER.stat()
        partial = files(guard, original, False)
        before = actions(False)
        report('before-loss', original_busy=2, writer='observer/sh/install-ready', lock_fds=0,
               simulated_identity=sorted(identity), actions=before, **partial)
        DROP.write_text('disconnect')
        rc = entry.wait()
        extra = T.processes() - initial
        check(extra == {writer.pid, gate} and not T.busy(p) and not T.busy(b)
              and all(os.path.samestat(path.stat(), os.fstat(f.fileno())) for path, f in [(pin, p), (D.BRIDGE, b)]),
              'entry returned with live transport, wrong process set or lock')
        blocked(writer, gate, pin)
        check(rc == 255 and entry.stdout.read() == b'D00 critical rc=255 free=0\n' and actions(False) == before
              and os.path.samestat(marker, MARKER.stat()) and files(guard, original, False) == partial, 'at entry exit')
        report('entry-exit', rc=rc, controller_left=0, original_exclusive=2, writer_subtree=len(extra), lock_fds=0,
               stdout_ready=False, **partial)
    result = verdict(pin, record, guard)
    report('controller', **result)
    RESUME.write_text('continue\n')
    out, err = writer.communicate()
    check(writer.returncode == 0 and (out, err) == (b'staged\n', b'') and T.processes() == initial, 'writer exit')
    report('writer-wait', rc=writer.returncode, observer_hex=out.hex(), extra_processes=0)
    final = files(guard, original, True)
    check(os.path.samestat(marker, MARKER.stat()) and verdict(pin, record, guard) == result, 'late state change')
    report('readback', actions=actions(True)[len(before):], same_marker=True, controller_unchanged=True,
           restored=False, **final)


def namespaces():
    return [str(os.stat('/proc/self/ns/'+n).st_ino) for n in ('pid', 'net', 'user', 'mnt')]


def guest(host_ns):
    initial = T.processes()
    check(all(a != b for a, b in zip(namespaces(), host_ns, strict=True)) and os.getpid() != 1
          and initial == {1, os.getpid()} and os.environ['PATH'] == '/mock:/usr/bin', 'not private namespaces')
    approval = T.prepare(CASE)
    setup()
    signal.alarm(90)  # fail closed on a broken FIFO; no timeout is evidence of a checkpoint
    observe(approval, initial)


def host():
    check(len(sys.argv) == 1 and os.geteuid() != 0, 'unprivileged only, no arguments')
    root = HERE.parents[3]
    os.chdir(root)
    cmd = D.sandbox(root, originals=T.CLIENT, binaries='basename date timeout wc cut sed flock'.split())
    cmd.extend(['--ro-bind', str(TRANSPORT), '/in/transport', '--ro-bind', str(HERE), '/in/inflight',
                'python3', '-IB', '/in/inflight', 'guest', *namespaces()])
    report('sha256', **{p.name: D.h(p) for p in [HERE, D.ENTRY, D.S / 'd00-sensor.sh', D.S / 'test-daily-d00.py',
                                               TRANSPORT, *T.CLIENT]})
    code = sp.run(cmd, stdin=sp.DEVNULL, timeout=110).returncode
    check(code == 0, f'guest rc={code}')


if __name__ == '__main__':
    if not GUEST:
        host()
    else:
        check(D.inside() and not P('/usr/bin/scp').exists(), 'sandbox missing')
        if sys.argv[1] == 'guest':
            guest(sys.argv[2:])
        else:
            check(sys.argv[1] in ('ssh', 'scp'), 'not a fixture adapter')
            sys.exit(adapter(sys.argv[1], sys.argv[2:]))
