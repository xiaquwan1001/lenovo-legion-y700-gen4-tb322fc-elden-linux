#!/usr/bin/env python3
"""Black-box D00 test. Only the bwrap guest has a scheduler, client or synthetic RUN."""
import fcntl
import hashlib
import io
import json
import os
from pathlib import Path as P
import re
import shutil
import signal
import subprocess as sp
import sys
import sysconfig
import tarfile
import time

S = P('kernel/build/scripts')
ENTRY = S / 'launch-daily-d00.py'
PLAN = P('kernel/build/drafts/vk214-daily-acceptance.md')
FRAME = P('kernel/build/reports/artifacts/daily-elden-20261231T080901Z/D00/diagnosis/frame.sh.txt')
PKG = P('distro/packaging/elden-userland')
READY = P('usr/local/sbin/elden-sensorspd-ready')
COND = P('etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf')
UNIT = P('etc/systemd/system/elden-sensorspd.service')
START = P('usr/local/sbin/elden-sensorspd-start')
RUN = 'elden-20270101T000001Z'
BATCH = 'daily-' + RUN
A, O = P('kernel/build/reports/artifacts') / BATCH, P('device/out') / BATCH
E, W = A / 'D00', O / 'D00'
R = W / 'round-1'
BASE = '38d060ca77529cafec597c5858bb937b4a774b27'
UTS = '7.4-test-g0c176e8fd5eb'
PROD = 'd726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41'
SER = 'sample-device'
CMD = 'androidboot.serialno=' + SER + ' androidboot.slot_suffix=_b elden_root=LABEL=linux'
PRE, POST, OTHER = ['00000000-0000-0000-0000-' + c*12 for c in '123']
BOARD = P('/work/user/.local/state/adb-lease')
BRIDGE = P('/tmp/elden-device-root_fixture.lock')
TRACE = P('/work/argv.jsonl')
POSTED = P('/work/rebooted')
CASE = P('/work/case')
SENSOR = P('/') / COND
LAUNCH = ['python3', '-IB', str(ENTRY)]
HOST_INPUTS = [ENTRY, PLAN, S / 'daily-acceptance.py', S / 'check-elden-daily-runtime.sh',
               P('device/scripts/lib-device-lock.sh'), PKG / 'extra' / READY, PKG / 'extra' / COND]
STUBS = [P(f) for f in ('device/scripts/device-ctl', 'device/scripts/device-regression.sh',
                        'device/scripts/fixture-screen-teardown.sh', 'device/scripts/lib-ssh.sh',
                        'phosh/ux/scripts/atspi-probe.sh', 'phosh/ux/scripts/atspi-probe.py',
                        'device/fixtures/adapters/screen.sh', 'device/fixtures/adapters/_common.sh',
                        'device/fixtures/device/screen-teardown.sh', 'device/fixtures/device/readback-restore.sh',
                        'device/fixtures/asserts/assert_lib.py')]


def check(ok, msg):
    if not ok:
        raise RuntimeError(msg)


def put(p, s, executable=False):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(s)
    if executable:
        p.chmod(0o700)
    return p


def h(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def trace(argv):
    with TRACE.open('a') as f:
        print(json.dumps(argv), file=f)


def inside():
    return (P.cwd() == P('/work/repo') and P('/in/d00').is_file() and os.geteuid() == 0 and
            not any(P(p).exists() for p in ('/run', '/home', '/dev/bus', '/sys', '/usr/bin/ssh', '/usr/bin/adb')))


# The only scheduler in this namespace. No import, invocation or mount of the real one.
def scheduler(argv, case):
    if argv[0] == 'serial':
        check(argv[1] in ('fixture', 'root@fixture'), argv)
        print(SER)
        return 0
    records = sorted(BOARD.glob('*.lease'))
    rows = [json.loads(p.read_text()) for p in records]
    for row in rows:
        if P('/work/quarantine').exists() and row['id'] == P('/work/quarantine').read_text():
            row['state'] = 'recovery'
            if case == 'expired-ttl':
                row['ageSec'] = 3550
    if argv == ['status', '-s', SER, '--json']:
        print(json.dumps(dict(kind='dev-lease', leased=len(rows), leases=rows, queue=[], free=int(not rows))))
        return 0
    trace(['dev-lease', *argv])
    mode = argv[5]
    check(argv[0] == 'run' and argv[2:9] == ['-s', SER, '--mode', mode, '--ttl', '60m', '--'] and
          argv[9:] == ['bash', str((O / 'H09/window.sh').absolute()), 'D00'], argv)
    check((mode == 'recover' and len(rows) == 1 and rows[0]['state'] == 'recovery') or
          (mode == 'critical' and not rows), 'not quarantined or nested')
    lock = BRIDGE.open('a')
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return 3
    os.dup2(lock.fileno(), 9)
    ident = f'{time.time_ns()}-{os.getpid()}'
    meta = dict(id=ident, run=True, serial=SER, owner=argv[1], mode=mode, state='held',
                ttl=3600, ageSec=1, pid=str(os.getpid()))
    path = put(BOARD / (ident + '.lease'), json.dumps(meta))
    pin = path.open()
    fcntl.flock(pin, fcntl.LOCK_EX)
    env = dict(os.environ, DEV_LEASE_MODE=mode, DEV_LEASE_SERIAL=SER, DEVICE_LOCK=str(BRIDGE),
               ELDEN_SERIAL=SER, ANDROID_SERIAL=SER, SERIAL=SER, DEVICE_LOCK_HELD='1')
    fds = (pin.fileno(),) if case == 'missing-fd' and mode == 'recover' else (pin.fileno(), 9)
    code = sp.run(argv[9:], env=env, pass_fds=fds).returncode
    if mode == 'critical' and code:
        # Status in the real scheduler derives recovery from a released flock.
        # Model that without touching the persisted bytes of the original pin.
        put(P('/work/quarantine'), ident)
    else:
        path.unlink()
        if not code:
            for r in records:
                r.unlink()
    return code


def ctl(argv, case):
    trace(['device-ctl', *argv])
    if argv == ['who']:
        slot = '_a' if case == 'slot-a' else '_b'
        print('  状态 : 在线（Linux）  内核=' + UTS + ' host=stub\n  active槽 : ' + slot)
        return 0
    if argv[0] == 'put':
        check(re.fullmatch(r'/tmp/d00-(probe|guard)\.[a-zA-Z0-9]{10}/(read|runtime|frame|sensor|condition|ready|seal)',
                           argv[2]) and argv[3:] == ['--mode', '600'], argv)
        shutil.copyfile(argv[1], argv[2])
        P(argv[2]).chmod(0o600)
        return 0
    if argv == ['wait-ssh', '180'] and POSTED.exists():
        return 0
    check(argv[0] == 'ssh' and len(argv) == 2, argv)
    return remote(argv[1], case)


def remote(cmd, case):
    post = POSTED.exists()
    recovery = os.environ['DEV_LEASE_MODE'] == 'recover'
    bid = (OTHER if recovery and case == 'boot-drift' else POST if post else PRE)
    slot = '_a' if case == 'slot-a' else '_b'
    if cmd.startswith('set -eu; uname -r;'):
        target = CMD.replace(SER, 'other') if case == 'wrong-device' and recovery else CMD
        grub = 'f' if case == 'hash-drift' and post else 'a'
        print(UTS, bid, target, 'Active slot: ' + slot, PROD + '  /dev/disk/by-partlabel/boot_b',
              grub*64 + '  /boot/grub/grub.cfg', '/dev/test', sep='\n')
    elif cmd == 'uname -r; cat /proc/sys/kernel/random/boot_id':
        print(UTS, bid, sep='\n')
    elif cmd.startswith('set -eu; cd /sys/class/power_supply;'):
        print('97\n305\nCharging\n1\nCOMMAND\nsystemd')
    elif cmd.startswith('systemctl --failed '):
        if case == 'signal-staged' and SENSOR.exists() and not recovery:
            os.kill(os.getppid(), signal.SIGTERM)
            time.sleep(3)
        if case == 'pre-recover' and SENSOR.exists() and not recovery:
            print('fixture.service failed')
        elif post and (case == 'failed-still' or (case in RECOVER_CASES and not recovery)):
            print('fixture.service failed')
    elif cmd in ('mktemp -d /tmp/d00-probe.XXXXXXXXXX', 'mktemp -d /tmp/d00-guard.XXXXXXXXXX'):
        return sp.run(cmd.split()).returncode
    elif cmd.startswith('rm -f -- '):
        if case == 'first-error' and '/d00-probe.' in cmd:
            return 76
        # Never evaluate an SSH command string: unlink only known fixture paths.
        args = cmd.split()
        root = P(args[-1])
        check(re.fullmatch(r'/tmp/d00-(probe|guard)\.[a-zA-Z0-9]{10}', str(root)), args)
        for name in args[3:args.index('&&')]:
            check(P(name).parent == root, args)
            P(name).unlink(missing_ok=True)
        root.rmdir()
    elif cmd.startswith('sh /tmp/d00-probe.'):
        tool = P(cmd.split()[1])
        check(tool.is_file(), cmd)
        if tool.name == 'frame':
            print('after dpms=On bl_power=0 grim_rc=0 bytes=75000')
        elif tool.name == 'runtime':
            print('policy0\tscmi\t0 1 2 3 4 5\npolicy6\tscmi\t6 7\nbt\tcontroller-powered')
        elif tool.name == 'read':
            print('uts\t' + UTS + '\nboot_id\t' + bid + '\negl.wayland\tAdreno 830\n/dev/dri/renderD128\t1'
                  '\nalsa\tY700\nplayback\t2\ncapture\t1\nphosh\t1\nphoc\t1\nlibegl-mesa0\t1'
                  '\nmesa-vulkan-drivers\t1\nfw.gen80000_zap.mbn\t' + 'b'*64)
        else:
            raise RuntimeError(cmd)
    elif cmd == 'sha256sum ' + str(SENSOR.parent / '.window'):
        print(h(SENSOR.parent / '.window') + '  ' + str(SENSOR.parent / '.window'))
    elif cmd.startswith('sh /tmp/d00-guard.'):
        args = cmd.split()
        check(h(P(args[1])) == h(S / 'd00-sensor.sh') and args[2] in ('stage', 'remove'), 'sensor argv')
        code = sp.run(args).returncode  # actual unmodified POSIX guard, private root, stub utilities
        if not code and case == 'lost-remove' and args[2] == 'remove':
            return 255
        if not code and case == 'signal-after' and args[2] == 'stage':
            os.kill(os.getppid(), signal.SIGTERM)
            time.sleep(3)
        return code
    elif cmd in ('cat /proc/cmdline', 'dmesg'):
        print('fixture')
    elif cmd == 'sync && systemctl reboot':
        check(not recovery and not post and SENSOR.is_file(), 'unapproved reboot')
        POSTED.touch()
    elif cmd == 'cat /proc/sys/kernel/random/boot_id':
        print(bid)
    elif cmd == 'systemctl is-system-running --wait':
        print('running')
    elif cmd.startswith('set -eu; for p in /etc/systemd/'):
        check(not SENSOR.parent.exists() and not (P('/') / READY).exists(), 'residue')
        print('MainPID=22\nNRestarts=0\nActiveState=active\nSubState=running\nResult=success\nExecMainStatus=0'
              '\nDropInPaths=\nExecCondition=\nUser=fastrpc\n660:fastrpc:fastrpc\n1\n1')
    elif cmd.startswith('journalctl -b '):
        print('sensorspd: ADSP access ready after 2s')
    else:
        raise RuntimeError('unexpected command ' + cmd)
    return 0


def doubles(originals):
    for p in STUBS:
        if p not in originals:
            put(p, '#!/bin/sh\nexec python3 -IB /in/d00 ' + p.name + ' "$@"\n', True)
    put(P('/mock/lib/dev_lease.py'), P('/in/d00').read_text())
    # Keep the fake scheduler's argv[1:3] identical to the real wrapper's exec boundary.
    put(P('/mock/dev-lease'), '#!/bin/sh\nexec python3 /mock/lib/dev_lease.py "$@"\n', True)
    put(P('/mock/uname'), '#!/bin/sh\necho ' + UTS + '\n', True)
    put(P('/mock/head'), '#!/bin/sh\nif test "$#" = 1; then exec cat; fi\n'
        'if test -f /work/rebooted; then echo ' + POST + '; else echo ' + PRE + '; fi\n', True)
    put(P('/mock/ps'), '#!/bin/sh\necho hexagonrpcd-pat\n', True)
    put(P('/mock/qbootctl'), '#!/bin/sh\necho "Active slot: _b"\n', True)
    put(P('/mock/findmnt'), '#!/bin/sh\necho /dev/test\n', True)
    cmdsha = hashlib.sha256((CMD+'\n').encode()).hexdigest()
    put(P('/mock/sha256sum'), f'''#!/bin/sh
case $1 in
    /proc/cmdline) echo {cmdsha} ;;
    /dev/disk/by-partlabel/boot_b) echo {PROD} ;;
    /boot/grub/grub.cfg) echo {'a'*64} ;;
    *) exec /usr/bin/sha256sum "$@" ;;
esac
''', True)
    put(P('/mock/systemctl'), f'''#!/bin/sh
case "$1:$3" in
    is-enabled:*) echo enabled ;;
    is-active:*) echo active ;;
    daemon-reload:*) : ;;
    show:User) echo fastrpc ;;
    show:MainPID) echo 22 ;;
    show:DropInPaths) if test -f /{COND}; then echo /{COND}; fi ;;
    show:ExecCondition) if test -f /{COND}; then echo /{READY}; fi ;;
    *) exit 97 ;;
esac
''', True)


def mock(tool, argv):
    case = CASE.read_text()
    if tool == 'dev_lease.py':
        return scheduler(argv, case)
    if tool == 'device-ctl':
        return ctl(argv, case)
    trace([tool, *argv])
    if tool == 'device-regression.sh':
        check(argv == ['--quick', '--json'] and not SENSOR.exists(), 'quick after stage')
        if case == 'first-error':
            return 37
        if case == 'signal-before':
            os.kill(os.getppid(), signal.SIGTERM)
            time.sleep(3)
        names = 'ssh session failed-units screenshot a11y audio windows topbar-color lock-state ui-row'
        print(json.dumps(dict(ok=True, rc=0, summary={'fail': 0}, checks=[
            dict(name=k, status='SKIP' if k == 'ui-row' else 'PASS') for k in names.split()])))
    elif tool == 'fixture-screen-teardown.sh':
        check(argv[0] == '--out', 'teardown argv')
        bad = case == 'screen-drift' and os.environ['DEV_LEASE_MODE'] == 'recover'
        put(P(argv[1]) / 'restore/screen-teardown.txt', 'drm_dpms=Off\nbl_power=' + ('0' if bad else '4') + '\n')
        print('screen_teardown=PASS')
    else:
        raise RuntimeError(tool)
    return 0


def fixture(case, originals=()):
    for name in HOST_INPUTS + [S / ('d00-' + k + '.sh') for k in ('window', 'sensor', 'probe')]:
        if name not in originals:
            put(name, (P('/in') / name).read_text())
    for path in (START, UNIT):
        put(P('/') / path, (P('/in') / PKG / 'files' / path).read_text())
    for ref in re.findall(r'\]\(([^)#]+)(?:#[^)]*)?\)', PLAN.read_text()):
        dest = (PLAN.parent / ref).resolve()
        check(dest.is_relative_to(P.cwd()), 'nonlocal plan reference')
        if not dest.exists():
            put(dest, 'link target')
    doubles(originals)
    E.mkdir(parents=True)
    window = put(O / 'H09/window.sh', (S / 'd00-window.sh').read_text())
    frame = put(W / 'frame.sh', (P('/in') / FRAME).read_text())
    probe = put(W / 'probe.sh', (S / 'd00-probe.sh').read_text())
    sensor = put(W / 'sensor.sh', (S / 'd00-sensor.sh').read_text())
    guard = [ENTRY, sensor, PKG / 'extra' / READY, PKG / 'extra' / COND]
    if case == 'incomplete-guards':
        guard.pop()
    guards = put(W / 'guards.sha256', ''.join(f'{h(p)}  {p}\n' for p in guard))
    items = [*HOST_INPUTS, *STUBS, window, frame, probe, sensor, guards]
    inputs = put(A / 'H09/inputs.sha256', ''.join(f'{h(p)}  {p}\n' for p in items))
    uts = '7.4-fixture'
    bundle = O / 'B01/stage' / ('modules-'+uts+'.tar.gz')
    bundle.parent.mkdir(parents=True)
    name = './kernel/elden.ko'
    ko = b'\0vermagic=' + (b'foreign' if case == 'module-uts' else uts.encode()) + b' SMP\0'
    with tarfile.open(bundle, 'w:gz') as tar:
        item = tarfile.TarInfo(name)
        item.size = len(ko)
        tar.addfile(item, io.BytesIO(ko))
    d = dict(VK='vk999', UTS=uts, TREE='b'*40, HEAD='e'*40, BASE=BASE, MODULE_COUNT='1',
             CMDLINE='elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M')
    for k in 'IMG IMAGE DT RD SLIM NEG BUNDLE'.split():
        path = bundle if k == 'BUNDLE' else put(P('device/out/boot-elden-vk999.img') if k == 'IMG' else O / 'B01' / k, k)
        d[k], d[k+'_SHA256'] = str(path), h(path)
    ident = put(A / 'B01/identity.tsv', ''.join(f'{k}\t{v}\n' for k, v in d.items()))
    source = put(A / 'H00/source.tsv', 'BASE\t' + BASE + '\t\n' + ''.join(f"{k}\t{d[k]}\t{d[k+'_SHA256']}\n" for k in ('RD', 'SLIM')))
    modules = put(A / 'B02/modules.txt', name + '\n')
    audit = put(A / 'B02/audit.txt', 'identity ' + ('f'*64 if case == 'b02-drift' else h(ident)) +
                '\nvk999 gaps 0 ' + d['IMG_SHA256'] + '\n')
    content = 'case uts refused using registered init unpack panic sha256 log image_sha initrd_sha UTC cmdline\n'.replace(' ', '\t')
    arms = 'full root reserved separate retain boundary bootconfig-tail negative with-crashkernel without-crashkernel'
    for i, arm in enumerate(arms.split()):
        image = d['NEG_SHA256' if i == 7 else 'IMAGE_SHA256']
        if case == 'q01-drift' and not i:
            image = '0'*64
        log = put(O / 'Q01' / arm / 'serial.log', f'fixture {arm}\n')
        if case == 'q01-log-alias' and arm == 'reserved':
            log.unlink()
            log.hardlink_to(O / 'Q01/root/serial.log')
        content += '\t'.join(map(str, [arm, uts, int(i in (1, 2, 4, 5, 6)), int(i == 3), int(i == 3),
                                      int(i != 7), int(i == 7), 0, h(log), log, image,
                                      d['SLIM_SHA256'], 'fixture', 'fixture']))+'\n'
    matrix = put(A / 'Q01/matrix.tsv', content)
    anchors = dict(H00=[source], H09=[window, inputs], B01=[ident], B02=[ident, modules, audit], Q01=[ident, matrix])
    rows = ''
    for card in [f'H0{n}' for n in range(10)] + ['B01', 'B02', 'Q01']:
        result = put(A / card / 'result.md', f'# {card} 1/1\n{RUN}\n'+'\n'.join(map(h, anchors.get(card, []))))
        if case == 'partial-report' and card == 'Q01':
            result.write_text(result.read_text().replace('1/1', '1/2'))
        rows += f'{card}\t{h(result)}\n'
    ledger = put(A / 'accepted.tsv', rows)
    now = int(time.time())
    review = dict(RUN=RUN, TASK='D00', TARGET='fixture', TAB='root@fixture', SCOPE='production-only',
                  IDLE='confirmed', RECOVERY='confirmed', INPUTS_SHA256=h(inputs), LEDGER_SHA256=h(ledger),
                  GUARDS_SHA256=h(guards), WINDOW_SHA256=h(window), FROM=now-60, UNTIL=now+3600, PROBE_TIMEOUT=200)
    approval = h(put(W / 'review.tsv', ''.join(f'{k}\t{v}\n' for k, v in review.items())))
    # Keep the pinned matrix intact while its underlying evidence changes.
    log = O / 'Q01/negative/serial.log'
    if case == 'q01-log-missing':
        log.unlink()
    if case == 'q01-log-drift':
        log.write_text('different run\n')
    if case == 'q01-log-symlink':
        log.rename(log.with_suffix('.other'))
        log.symlink_to('serial.other')
    if case == 'changed-report':
        put(A / 'Q01/result.md', 'edited')
    if case == 'changed-probe':
        probe.write_text(probe.read_text() + '# drift\n')
    if case == 'boot-sha':
        put(P(d['IMG']), 'wrong')
    if case == 'old-round':
        (E / 'round-1').mkdir()
    if case == 'drift-approval':
        put(W / 'review.tsv', (W / 'review.tsv').read_text() + '\n')
    return approval


EARLY = ('partial-report offline-only drift-approval old-run old-round boot-sha module-uts b02-drift q01-drift '
         'q01-log-missing q01-log-drift q01-log-symlink q01-log-alias changed-report changed-probe incomplete-guards').split()
RECOVER_CASES = ('recover pre-recover boot-drift wrong-device changed-lock missing-fd marker-drift '
                 'events-drift receipt-drift foreign-file expired failed-still busy screen-drift signal-staged '
                 'changed-pin expired-ttl seal-drift').split()
CASES = ['normal', *EARLY, 'slot-a', 'first-error', 'signal-before', 'signal-after', 'hash-drift',
         'lost-remove', *RECOVER_CASES]


def launch_args(approval, case, ticket=None):
    args = [*LAUNCH, '--recover' if ticket else '--launch', 'D00', approval]
    if ticket:
        args.append(ticket)
    env = dict(os.environ, RUN='elden-20261231T090126Z' if case == 'old-run' else RUN,
               TARGET='fixture', TAB='root@fixture')
    if case == 'offline-only':
        env['TARGET'] = 'not-fixture'
    trace(args)
    return args, env


def invoke(approval, case, ticket=None):
    args, env = launch_args(approval, case, ticket)
    result = sp.run(args, env=env, capture_output=True, text=True, timeout=70)
    return result.returncode, result.stdout, result.stderr


def guest(case):
    put(CASE, case)
    approval = fixture(case)
    frozen = [W / 'review.tsv', A / 'accepted.tsv', A / 'H09/inputs.sha256', W / 'guards.sha256']
    hashes = list(map(h, frozen))
    if case == 'normal':
        env = dict(os.environ, RUN=RUN, TARGET='fixture', TAB='root@fixture')
        sp.run([*LAUNCH, '--check', 'D00', approval], env=env, stdout=sp.DEVNULL, check=True)
        check(not TRACE.exists(), 'check touched scheduler')
    first = invoke(approval, case)
    if case == 'offline-only':
        check('offline review only' in first[2], first)
    expected = {'normal': 0, 'first-error': 37, 'signal-before': 143, 'signal-after': 143,
                'signal-staged': 143, 'lost-remove': 255}.get(case, 65)
    check(first[0] == expected, (case, first, expected))
    events = R / 'events.tsv'
    runs = list(BOARD.glob('*.lease'))
    recover = '-'
    if case in EARLY:
        check(not runs and not events.exists() and len(TRACE.read_text().splitlines()) == 1, 'early gate leaked')
    else:
        check(events.is_file() and len(runs) == int(bool(expected)), 'critical state')
        if case == 'first-error':
            check('exit\t37\t76\t-' in events.read_text(), 'lost first error')
        if case in ('signal-before', 'signal-after', 'lost-remove', 'hash-drift', 'first-error'):
            check(not (R / 'handoff.json').exists(), 'ambiguous ticket')
    if case in RECOVER_CASES:
        ticket = R / 'handoff.json'
        if case == 'changed-pin':
            runs[0].rename(BOARD / 'old')
            put(runs[0], (BOARD / 'old').read_text())
        if case == 'changed-lock':
            BRIDGE.rename(BRIDGE.with_suffix('.old'))
        if case == 'busy':
            lock = BRIDGE.open('a')
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        if case == 'seal-drift':
            (R / 'seal').write_text('foreign')
        if case == 'marker-drift':
            (SENSOR.parent / '.window').write_text('foreign')
        if case == 'foreign-file':
            put(SENSOR.parent / 'foreign.conf', 'not owned')
        if case == 'events-drift':
            events.write_text(events.read_text() + 'changed\n')
        if case == 'receipt-drift':
            receipt = E / 'round-1/stage.txt'
            check(receipt.read_bytes() == b'staged\n', 'original receipt')
            receipt.write_bytes(b'staged\r\n')
        if case == 'expired':
            data = json.loads(ticket.read_text())
            data['wall'] -= 2550
            ticket.write_text(json.dumps(data))
        old = h(events)
        second = invoke(approval, case, h(ticket))
        recover = second[0]
        check(recover == (0 if case in ('recover', 'pre-recover', 'signal-staged') else 3 if case == 'busy' else 65), (case, second))
        check(h(events) == old and bool(list(BOARD.glob('*.lease'))) == bool(recover), 'replayed or released')
        if case in ('marker-drift', 'seal-drift', 'wrong-device', 'boot-drift', 'expired', 'missing-fd',
                    'events-drift', 'receipt-drift', 'changed-lock', 'changed-pin', 'expired-ttl', 'busy'):
            after = TRACE.read_text().split('"--recover"')[-1]
            if case == 'receipt-drift':
                check('not a clean handoff' in (W / 'recover.err').read_text() and '"device-ctl"' not in after,
                      'late receipt refusal')
            check('"put"' not in after and 'teardown' not in after and 'rm -f' not in after, 'unbound cleanup')
    check(hashes == list(map(h, frozen)), 'changed inputs')
    calls = [json.loads(s) for s in TRACE.read_text().splitlines()]
    check(not any(re.search(r'boot-bootloader|fb-boot|fastboot|deploy-modules|set_active|\bflash\b', str(a))
                  for a in calls), 'forbidden action')
    boots = calls.count(['device-ctl', 'ssh', 'sync && systemctl reboot'])
    guards = [c[2].split()[2] for c in calls if c[:2] == ['device-ctl', 'ssh'] and c[2].startswith('sh /tmp/d00-guard.')]
    staged = case in RECOVER_CASES or case in ('normal', 'hash-drift', 'signal-after', 'lost-remove')
    removed = case in ('normal', 'recover', 'pre-recover', 'signal-staged', 'failed-still', 'screen-drift', 'lost-remove')
    check(boots == int(staged and case not in ('pre-recover', 'signal-after', 'signal-staged')) and
          guards == ['stage'] * int(staged) + ['remove'] * int(removed or case == 'foreign-file'),
          (case, boots, guards))
    check(SENSOR.exists() == (staged and not removed) and (P('/') / READY).exists() == SENSOR.exists(), 'residue')
    for path in (E / 'window-baseline.tsv', E / 'baseline.tsv', W / 'target.sha256'):
        check(path.exists() == (case == 'normal'), 'baseline')
    if case == 'normal' or recover == 0:
        p = E / 'round-1'
        if recover == 0:
            p /= 'recover'
        check('pid_unchanged\t1' in (p / 'cleanup.tsv').read_text() and
              'drm_dpms=Off\nbl_power=4\n' == (p / 'screen.txt').read_text() and
              not list(P('/tmp').glob('d00-*')), 'cleanup readback')
        check((E / 'round-1/post.tsv').exists() == bool(boots), 'post identity')
        data = dict(r.split('\t') for r in (p / 'restored.tsv').read_text().splitlines())
        check(data['BOOT_ID'] == (POST if boots else PRE) and data['BOOT_SHA'] == PROD
              and data['GRUB_SHA'] == 'a'*64 and data['FAILED'] == '0' and data['SCREEN'] == 'Off/4',
              'wrong restored identity')
    print('\t'.join(map(str, [case, first[0], recover, boots, ','.join(guards) or '-', int(SENSOR.exists()),
                              int(bool(list(BOARD.glob('*.lease')))), int((E / 'window-baseline.tsv').exists())])))
    if case in ('normal', 'recover'):
        print('ARGV', json.dumps(calls, separators=(',', ':')))
        # Repeatable transcript: tokenize random arguments, preserve argv boundaries,
        # order and repeat counts, and include the consumer's actual readbacks.
        table, order = [], []
        for argv in calls:
            line = json.dumps(argv, ensure_ascii=False)
            line = re.sub(r'(d00-(?:guard|probe)\.)[A-Za-z0-9]{10}', r'\1<TMP>', line)
            line = line.replace(approval, '<REVIEW>')
            if case == 'recover':
                line = line.replace(h(R / 'handoff.json'), '<HANDOFF>')
            if 'guard.<TMP>/sensor ' in line:
                line = re.sub(r'[a-f0-9]{64}(?="])', '<ROUND_SEAL_SHA>', line)
            if line not in table:
                table.append(line)
            order.append(table.index(line) + 1)
        print('TRACE', case, 'order', ','.join(map(str, order)))
        for n, line in enumerate(table, 1):
            print('TRACE', case, n, line)
        for f in ('cleanup.tsv', 'restored.tsv', 'screen.txt'):
            print('TRACE', case, f, json.dumps((p / f).read_text()))


def sandbox(root, *, binaries=(), originals=()):
    cmd = ['/usr/bin/bwrap', '--unshare-all', '--uid', '0', '--gid', '0', '--die-with-parent', '--new-session',
           '--clearenv', '--setenv', 'HOME', '/work/user', '--setenv', 'PATH', '/mock:/usr/bin',
           '--setenv', 'LC_ALL', 'C.UTF-8', '--ro-bind', '/usr/lib64', '/usr/lib64',
           '--symlink', 'usr/bin', '/bin', '--symlink', 'usr/lib', '/lib', '--symlink', 'usr/lib64', '/lib64',
           '--proc', '/proc', '--dev', '/dev', '--tmpfs', '/tmp', '--dir', '/work/repo', '--dir', '/work/user',
           '--chdir', '/work/repo', '--ro-bind', str(P(__file__).resolve()), '/in/d00']
    # Do not expose /usr/lib/android-sdk/platform-tools or OpenSSH helpers.
    for lib in (P('/usr/lib') / sysconfig.get_config_var('MULTIARCH'), P('/usr/lib') / P('/usr/bin/python3').resolve().name):
        check(lib.is_dir(), str(lib))
        cmd.extend(['--ro-bind', str(lib), str(lib)])
    common = 'bash sh python3 mkdir rm rmdir grep install cmp sha256sum ls stat dirname tr mktemp cat'.split()
    for name in [*common, *binaries]:
        cmd.extend(['--ro-bind', '/usr/bin/'+name, '/usr/bin/'+name])
    inputs = dict.fromkeys([*HOST_INPUTS, *originals])
    for p in [*inputs, FRAME, PKG / 'files' / START, PKG / 'files' / UNIT,
              *(S / ('d00-' + n + '.sh') for n in ('window', 'probe', 'sensor'))]:
        check(p.resolve() == root / p and p.is_file(), str(p))
        target = '/work/repo/' if p in originals else '/in/'
        cmd.extend(['--ro-bind', str(root / p), target + str(p)])
    return cmd


def host(cases):
    root = P(__file__).resolve().parents[3]
    os.chdir(root)
    check(cases and all(c in CASES for c in cases), 'unknown case')
    cmd = sandbox(root)
    print('case\tcritical\trecover\tordinary_reboot\tguard_argv\tresidue\tisolation\tbaseline', flush=True)
    for case in cases:
        code = sp.run(cmd + ['python3', '-IB', '/in/d00', 'guest', case], timeout=160).returncode
        check(code == 0, f'{case}: guest rc={code}')


if __name__ == '__main__':
    if P(__file__).name == 'test-daily-d00.py':
        host(sys.argv[1:] or CASES)
    else:
        check(inside(), 'sandbox missing')
        if P(__file__).name == 'dev_lease.py':
            sys.exit(mock('dev_lease.py', sys.argv[1:]))
        elif sys.argv[1] == 'guest':
            try:
                guest(sys.argv[2])
            except Exception:
                for f in [W / 'critical.err', W / 'recover.err', R / 'events.tsv', R / 'recover/events.tsv', *R.rglob('*.err')]:
                    if f.exists() and f.stat().st_size:
                        print(str(f), f.read_text()[-650:], file=sys.stderr)
                raise
        else:
            sys.exit(mock(sys.argv[1], sys.argv[2:]))
