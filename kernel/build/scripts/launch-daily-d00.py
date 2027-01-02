#!/usr/bin/env python3
"""D00 production-only review candidate. No review generation or acceptance edits."""
import csv
import ctypes
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import signal
import subprocess as sp
import sys
import tarfile
import time

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / 'kernel/build/scripts'
EXTRA = ROOT / 'distro/packaging/elden-userland/extra'
READY = EXTRA / 'usr/local/sbin/elden-sensorspd-ready'
COND = EXTRA / 'etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf'
CTL = 'device/scripts/device-ctl'
BLANK = 'device/scripts/fixture-screen-teardown.sh'
QUICK = 'device/scripts/device-regression.sh'
ATSPI = 'phosh/ux/scripts/atspi-probe.sh'
PROD = 'd726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41'
BASE = '38d060ca77529cafec597c5858bb937b4a774b27'
SUFFIX = 'g0c176e8fd5eb'
HEX = r'[0-9a-f]{64}'
BOOT = r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'
UTS = r'[0-9][a-zA-Z0-9._+-]{1,63}'
BUDGET, RESERVE = 2700, 600
SIGNALS = (signal.SIGINT, signal.SIGHUP, signal.SIGTERM)
REAP_SECONDS = 1.0  # shared by TERM, escalation and wait; reserved inside the window
PR_SET_CHILD_SUBREAPER = 36
PEEK = os.WEXITED | os.WNOHANG | os.WNOWAIT


class Stop(Exception):
    def __init__(self, why, rc=65):
        super().__init__(why)
        self.rc = rc


def need(ok, why):
    if not ok:
        raise Stop(why)


def regular(path):
    need(path.resolve() == path and path.is_file() and path.stat().st_size, 'missing or indirect input')
    return path


def sha(path):
    with regular(path).open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def save(path, data):
    with path.open('x') as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())


def dump(path, rows):
    save(path, ''.join(f'{k}\t{v}\n' for k, v in rows.items()))


def fields(path):
    rows = [s.split('\t') for s in regular(path).read_text().splitlines()]
    need(all(len(r) == 2 and all(v and v.isprintable() for v in r) for r in rows)
         and len(dict(rows)) == len(rows), 'invalid TSV')
    return dict(rows)


def local(*args):
    p = sp.run(args, timeout=10, stdin=sp.DEVNULL, capture_output=True, text=True)
    need(p.returncode == 0, 'host check failed')
    return p.stdout.strip()


def anchored(path, *artifacts):
    report = regular(path / 'result.md').read_text()
    verdict = re.fullmatch(r'# ' + path.name + r' ([1-9][0-9]*)/([1-9][0-9]*)', report.splitlines()[0])
    need(verdict and verdict[1] == verdict[2] and re.search(r'(?<![\w-])' + RUN + r'(?![\w-])', report),
         'wrong batch or incomplete report')
    for item in artifacts:
        need(re.search(r'(?<![0-9a-f])' + sha(item) + r'(?![0-9a-f])', report), path.name + ' anchor')


def manifest(path, required):
    rows = regular(path).read_text().splitlines()
    need(len(rows) == len(required) and set(rows) == {f'{sha(f)}  {f.relative_to(ROOT)}' for f in required},
         'incomplete, duplicate or changed manifest')


def scripts():
    guards = W / 'guards.sha256'
    guard = {SCRIPT / 'launch-daily-d00.py', W / 'sensor.sh', READY, COND}
    manifest(guards, guard)
    need(sha(READY) == 'f954f54d7fcc8f63f974c59fad3571dd30cc03d7d33e610528f7fd56abc45618'
         and sha(COND) == '01601f8a1102d90bcb8e40826d052f18228a3e3443d3c62ea59fd10b21c41ab6', 'sensor inputs')
    files = {WINDOW, W / 'frame.sh', W / 'probe.sh', guards, SCRIPT / 'daily-acceptance.py',
             SCRIPT / 'check-elden-daily-runtime.sh', ROOT / 'kernel/build/drafts/vk214-daily-acceptance.md'}
    files.update(ROOT / p for p in (CTL, BLANK, QUICK, ATSPI, 'phosh/ux/scripts/atspi-probe.py',
                 'device/scripts/lib-device-lock.sh', 'device/scripts/lib-ssh.sh',
                 'device/fixtures/adapters/screen.sh', 'device/fixtures/adapters/_common.sh',
                 'device/fixtures/device/screen-teardown.sh', 'device/fixtures/device/readback-restore.sh',
                 'device/fixtures/asserts/assert_lib.py'))
    manifest(INPUTS, files | guard)
    for path in (WINDOW, W / 'probe.sh', W / 'sensor.sh'):
        need(sha(path) == sha(SCRIPT / ('d00-' + path.name)), 'wrong D00 version')
    need(sha(W / 'frame.sh') == '4f5a2f71ded03de5337bb33ffdcad243e2e640a1dd0333a22fe5de0685da5ae8', 'frame')


def build():
    source = A / 'H00/source.tsv'
    ident = A / 'B01/identity.tsv'
    modules, audit, matrix = A / 'B02/modules.txt', A / 'B02/audit.txt', A / 'Q01/matrix.tsv'
    anchored(A / 'H00', source)
    anchored(A / 'B01', ident)
    anchored(A / 'B02', ident, modules, audit)
    anchored(A / 'Q01', ident, matrix)
    d = fields(ident)
    files = 'IMG IMAGE DT RD SLIM BUNDLE NEG'.split()
    need(set(d) == set('VK BASE HEAD TREE UTS CMDLINE MODULE_COUNT'.split() + files + [k+'_SHA256' for k in files])
         and d['BASE'] == BASE and all(re.fullmatch('[a-f0-9]{40}', d[k]) for k in ('HEAD', 'TREE'))
         and re.fullmatch(r'vk[1-9][0-9]*', d['VK']) and re.fullmatch(UTS, d['UTS'])
         and not d['UTS'].endswith(SUFFIX) and re.fullmatch('[1-9][0-9]{0,5}', d['MODULE_COUNT'])
         and d['IMG'] == 'device/out/boot-elden-' + d['VK'] + '.img'
         and ROOT / d['BUNDLE'] == O / ('B01/stage/modules-' + d['UTS'] + '.tar.gz'), 'B01 identity')
    src = [line.split('\t') for line in source.read_text().splitlines()]
    need([r[1] for r in src if r[0] == 'BASE'] == [BASE], 'H00 base')
    for k in ('RD', 'SLIM'):
        need([r for r in src if r[0] == k] == [[k, d[k], d[k+'_SHA256']]], 'H00 mismatch')
    for k in files:
        need(re.fullmatch(r'[a-zA-Z0-9_+.-]+(?:/[a-zA-Z0-9_+.-]+)*', d[k])
             and str(Path(d[k])) == d[k] and '..' not in Path(d[k]).parts
             and sha(ROOT / d[k]) == d[k+'_SHA256'], k + ' mismatch')
    need(len({d[k+'_SHA256'] for k in files}) == len(files), 'aliased artifacts')
    for token in ('elden_root=LABEL=linux', 'androidboot.slot_suffix=_b', 'crashkernel=640M'):
        unique(d['CMDLINE'], token)
    need(not re.search(r'(?:^| )(init=|rdinit=|retain_initrd|ramoops\.|memmap=|bootconfig|kexec|androidboot.serialno=)',
                       d['CMDLINE']), 'experimental cmdline')
    lines = audit.read_text().splitlines()
    need(lines[0] == 'identity ' + sha(ident) and f"{d['VK']} gaps 0 {d['IMG_SHA256']}" in lines, 'B02 package')
    names = set()
    with tarfile.open(ROOT / d['BUNDLE'], 'r:gz') as bundle:
        for obj in bundle:
            name = obj.name.removeprefix('./')
            need(obj.isfile() and 0 < obj.size < 128 * 1024**2 and name not in names and
                 re.fullmatch(r'(?:[\w+-][\w.+-]*/)*[\w+-][\w.+-]*\.ko', name), 'module member')
            vm = re.findall(rb'(?:^|\0)vermagic=([^\0 ]+)(?: |\0)', bundle.extractfile(obj).read())
            need(vm == [d['UTS'].encode()], 'module UTS')
            names.add(name)
    need(sorted(names) == sorted(n.removeprefix('./') for n in modules.read_text().splitlines())
         and len(names) == int(d['MODULE_COUNT']), 'B02 module set')
    arms = 'full root reserved separate retain boundary bootconfig-tail negative with-crashkernel without-crashkernel'
    with matrix.open() as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    need([r['case'] for r in rows] == arms.split(), 'Q01 arms')
    guard_arms = {'root', 'reserved', 'retain', 'boundary', 'bootconfig-tail'}
    logs = set()
    for row in rows:
        arm = row['case']
        neg = arm == 'negative'
        need(all(re.fullmatch(r'[0-9]+', row[k]) for k in ('refused', 'using', 'registered', 'init', 'unpack', 'panic'))
             and row['image_sha'] == d['NEG_SHA256' if neg else 'IMAGE_SHA256']
             and re.fullmatch(HEX, row['sha256']) and re.fullmatch(HEX, row['initrd_sha'])
             and row['log'].startswith('device/out/daily-' + RUN + '/Q01/') and '..' not in Path(row['log']).parts,
             'Q01 package')
        # The matrix pins expected bytes, not the presence of independent logs.
        log = ROOT / row['log']
        need(sha(log) == row['sha256'], 'Q01 log digest')
        key = tuple(inode(log))
        need(key not in logs, 'Q01 arms share a log')
        logs.add(key)
        if not arm.endswith('crashkernel') and arm != 'bootconfig-tail':
            need(row['initrd_sha'] == d['SLIM_SHA256'], 'Q01 slim')
        if neg:
            need(row['init'] == '0' and int(row['unpack']) > 0, 'Q01 control')
        else:
            need(row['uts'] == d['UTS'] and int(row['init']) > 0 and row['unpack'] == row['panic'] == '0'
                 and (int(row['refused']) > 0) == (arm in guard_arms)
                 and all((int(row[k]) > 0) == (arm == 'separate') for k in ('registered', 'using')), 'Q01 result')
    return str(ROOT / d['IMG'])


def unique(cmd, token):
    need([w for w in cmd.split() if w.startswith(token.split('=')[0] + '=')] == [token], 'cmdline mismatch')


def verify():
    need(sha(REVIEW) == APPROVAL, 'review changed')
    info = fields(REVIEW)
    start, until = int(info.pop('FROM')), int(info.pop('UNTIL'))
    need(info == dict(RUN=RUN, TASK='D00', TARGET=TARGET, TAB=TAB, IDLE='confirmed', RECOVERY='confirmed',
                      SCOPE='production-only', INPUTS_SHA256=sha(INPUTS), GUARDS_SHA256=sha(W / 'guards.sha256'),
                      LEDGER_SHA256=sha(A / 'accepted.tsv'), WINDOW_SHA256=sha(WINDOW), PROBE_TIMEOUT='200')
         and start <= time.time() < until <= start + 86400, 'review or time')
    scripts()
    return until


def preflight(held):
    until = verify()
    if not RECOVER:
        allowed = {'frame.sh', 'probe.sh', 'guards.sha256', 'sensor.sh', 'review.tsv'}
        if held:
            allowed.update(('critical.out', 'critical.err'))
        need(time.time() + BUDGET < until and not any(E.iterdir())
             and {p.name for p in W.iterdir()} == allowed,
             'previous attempt or budget')
    ready = local('python3', '-IB', str(SCRIPT / 'daily-acceptance.py'), 'ready', '--run', RUN)
    need(sum(s.startswith('D00\t真机\t45min\tH09,Q01\t') for s in ready.splitlines()) == 1, 'D00 not ready')
    anchored(A / 'H09', WINDOW, INPUTS)
    return build()


def status():
    data = json.loads(local('dev-lease', 'status', '-s', SER, '--json'))
    need(data['kind'] == 'dev-lease' and data['leased'] == len(data['leases']), 'scheduler response')
    return data


def resolve():
    serial = local('dev-lease', 'serial', TARGET)
    need(re.fullmatch('[A-Za-z0-9_.+-]+', serial) and serial not in (TARGET, TAB)
         and serial == local('dev-lease', 'serial', TAB), 'target or bridge')
    return serial


def inode(path):
    st = regular(path).stat() if path.suffix == '.lease' else path.stat()
    return [st.st_dev, st.st_ino]


def locked(fd, path):
    proc = Path('/proc/self')
    link = proc / 'fd' / str(fd)
    return (link.exists() and link.samefile(path) and
            re.search(r'^lock:\s+\d+: FLOCK\s+ADVISORY\s+WRITE\s+' + str(PARENT) + r'\s',
                      (proc / 'fdinfo' / str(fd)).read_text(), re.M))


def lease(remaining):
    env = os.environ
    need(os.getppid() == PARENT and env.get('DEV_LEASE_MODE') == MODE and env.get('DEVICE_LOCK_HELD') == '1'
         and all(env.get(k) == SER for k in ('DEV_LEASE_SERIAL', 'ELDEN_SERIAL', 'ANDROID_SERIAL', 'SERIAL'))
         and resolve() == SER, 'wrong lease environment')
    parent = Path(f'/proc/{PARENT}/cmdline').read_bytes().split(b'\0')
    scheduler = Path(shutil.which('dev-lease')).resolve().parent / 'lib/dev_lease.py'
    need(parent[1:3] == [os.fsencode(scheduler), b'run'], 'not foreground scheduler child')
    rows = status()['leases']
    need(len(rows) == 1 + int(RECOVER) and all(r['run'] is True and r['serial'] == SER and
         re.fullmatch(r'\d+-\d+', r['id']) and 0 <= r['ageSec'] < r['ttl'] == 3600 for r in rows), 'holders')
    held, = [r for r in rows if r['state'] == 'held']
    need(held['mode'] == MODE and held['pid'] == str(PARENT) and held['owner'] == OWNER
         and held['ttl'] - held['ageSec'] > remaining, 'owner or TTL')
    board = Path.home() / '.local/state/adb-lease'
    pin = board / (held['id'] + '.lease')
    pins = [int(p.name) for p in Path('/proc/self/fd').iterdir() if p.exists() and locked(p.name, pin)]
    bridge = Path(local('bash', '-c', 'unset DEVICE_LOCK; . device/scripts/lib-device-lock.sh; device_lock_path'))
    need(len(pins) == 1 and bridge.resolve() == bridge and str(bridge) == env['DEVICE_LOCK'] and locked(9, bridge),
         'missing lifetime pin or bridge')
    old, = [r for r in rows if r['mode'] == 'critical']
    need(old['owner'] == ORIGINAL and old['state'] == ('recovery' if RECOVER else 'held')
         and old['ttl'] - old['ageSec'] > remaining, 'not original quarantine')
    path = board / (old['id'] + '.lease')
    return (pins[0], 9), dict(owner=ORIGINAL, id=old['id'], pid=old['pid'], serial=digest(SER),
                              lease=inode(path), record=sha(path), bridge=inode(bridge), host=host_boot())


def host_boot():
    return Path('/proc/sys/kernel/random/boot_id').read_text().strip()


def boot_time():
    return time.clock_gettime(time.CLOCK_BOOTTIME)


def rc(exc):
    return getattr(exc, 'rc', 70)


def reason(exc):
    return str(exc) if isinstance(exc, Stop) else type(exc).__name__


def interrupt(sig, _):
    raise Stop('interrupted', 128 + sig)


def no_children():
    # None means a live child, not ECHILD. Never consume another waiter's status.
    try:
        os.waitid(os.P_ALL, 0, PEEK)
    except ChildProcessError:
        return True
    return False


def drain(proc, left):
    # Only this call can have children. When a parent dies the kernel reparents
    # its children here, even across process groups/sessions. Repeat until ECHILD:
    # /proc/.../children is a discovery aid, not a complete or atomic snapshot.
    end = boot_time() + REAP_SECONDS
    sent = set()
    while not no_children():
        remaining = min(end - boot_time(), left())
        if remaining <= 0:
            return False
        sig = signal.SIGTERM if remaining > REAP_SECONDS / 2 else signal.SIGKILL
        for pid in map(int, Path('/proc/thread-self/children').read_text().split()):
            fd = os.pidfd_open(pid)
            try:
                # Check parentage and signal the *same* process, never a numeric
                # PID/PGID from a scan. Only the single-threaded window reaps.
                if os.waitid(os.P_PIDFD, fd, PEEK) is not None:
                    if pid == proc.pid and proc.returncode is None:
                        proc.poll()
                    else:
                        os.waitid(os.P_PIDFD, fd, os.WEXITED | os.WNOHANG)
                elif (pid, sig) not in sent:
                    try:
                        signal.pidfd_send_signal(fd, sig)
                    except ProcessLookupError:
                        pass  # still require a wait and ECHILD
                    sent.add((pid, sig))
            finally:
                os.close(fd)
        if not no_children():
            time.sleep(min(.005, remaining))
    return True


def timed(argv, env, fds, limit, out, err, left, accept):
    need(len(list(Path('/proc/self/task').iterdir())) == 1 and signal.getsignal(signal.SIGCHLD) == signal.SIG_DFL
         and no_children(), 'not an exclusive child supervisor')
    end = boot_time() + limit
    pending = []
    previous = {sig: signal.getsignal(sig) for sig in SIGNALS}
    # No raising handler between spawn and the last wait. Leave the probe
    # cleanup's own deferred-signal handlers alone.
    for sig in SIGNALS:
        if previous[sig] == interrupt:
            signal.signal(sig, lambda s, _: pending.append(s))
    code = 0
    try:
        if pending:
            return 128 + pending[0]
        proc = sp.Popen(argv, env=env, pass_fds=fds, stdin=sp.DEVNULL, stdout=out, stderr=err,
                        start_new_session=True)
        try:
            while not pending:
                remaining = min(end - boot_time(), left() - REAP_SECONDS)
                if remaining <= 0:
                    code = 124
                    break
                status = proc.poll()
                if status is not None:
                    code = status if status >= 0 else 128 - status
                    break
                time.sleep(min(.01, remaining))
        finally:
            if not no_children():
                # An accepted leader status (also 1 for settle or 255 for
                # return-id) must never mask an interrupt or a leftover worker.
                if code in accept:
                    code = 128 + pending[0] if pending else 65
                try:
                    if not drain(proc, left):
                        raise Stop('transport exit unconfirmed', code)
                except OSError as exc:
                    raise Stop('transport wait failed', code) from exc
    finally:
        for sig, handler in previous.items():
            signal.signal(sig, handler)
    return 128 + pending[0] if pending and code in accept else code


IDENTIFY = ('set -eu; uname -r; cat /proc/sys/kernel/random/boot_id; cat /proc/cmdline; '
            'qbootctl -a | head -1; sha256sum /dev/disk/by-partlabel/boot_b /boot/grub/grub.cfg; findmnt -no SOURCE /')
POWER = ('set -eu; cd /sys/class/power_supply; cat qcom-battmgr-bat/capacity qcom-battmgr-bat/temp '
         'qcom-battmgr-bat/status qcom-battmgr-usb/online; systemctl reboot --help | grep -q -- --reboot-argument; '
         'systemctl list-jobs --plain --no-pager --no-legend; ps -eo comm')
FAILED = 'systemctl --failed --plain --no-legend --no-pager'
DROP = '/etc/systemd/system/elden-sensorspd.service.d'
HELPER = '/usr/local/sbin/elden-sensorspd-ready'
READBACK = (f'set -eu; for p in {DROP} {HELPER}; do test ! -e "$p" && test ! -L "$p" || exit 65; done; '
            'systemctl show --all elden-sensorspd -p MainPID -p NRestarts -p ActiveState -p SubState -p Result '
            '-p ExecMainStatus -p DropInPaths -p ExecCondition -p User; stat -Lc %a:%U:%G /dev/fastrpc-adsp; '
            'ps -eo comm | grep -cx hexagonrpcd-pat; timeout 5 bluetoothctl show | grep -c "Powered: yes"')


class Window:
    def __init__(self, image, start, wall):
        self.fds, self.original = lease(300 if RECOVER else BUDGET)
        self.pending = False
        self.quiet = True
        self.start, self.wall = start, wall
        self.budget = BUDGET if RECOVER else BUDGET - RESERVE
        self.handoff = None
        self.restore = 0
        self.w, self.e = W / 'round-1', E / 'round-1'
        if RECOVER:
            self.read_handoff()
            self.w, self.e = self.w / 'recover', self.e / 'recover'
        for d in (self.w, self.e):
            d.mkdir()
            (d / 'baseline').mkdir()
        self.env = dict(os.environ, PHASE='baseline', ROUND='1', W=str(self.w / 'baseline'), E=str(self.e / 'baseline'),
                        IMG=image, DEVICE_CTL_OUT=str(self.w / 'ctl'), S_TIMEOUT='90', ATSPI_PROBE=str(ROOT / ATSPI),
                        DEVICE_REGRESSION_OUT=str(self.w / 'quick'), OUT_ROOT=str(self.w / 'extra'))
        self.seq = 0
        self.events = self.w / 'events.tsv'
        self.log('enter', MODE)

    def log(self, *items):
        with self.events.open('a') as f:
            print(f'{boot_time()-self.start:.3f}', *items, sep='\t', file=f, flush=True)

    def left(self):
        elapsed = max(boot_time() - self.start, time.time() - self.wall)
        return min(self.budget - elapsed, UNTIL - time.time())

    def check(self):
        need(self.quiet, 'transport exit unconfirmed')
        verify()
        remaining = BUDGET - max(boot_time() - self.start, time.time() - self.wall)
        need(lease(remaining) == (self.fds, self.original), 'changed lock')
        need(self.left() > 0, 'budget expired')

    def call(self, tag, *argv, limit=60, accept=(0,), raw=False):
        need(self.quiet, 'transport exit unconfirmed')
        need(os.getppid() == PARENT, 'lost scheduler')
        self.seq += 1
        key = f'{self.seq:03}-{tag}'
        out, err = [self.w / (key + ext) for ext in ('.out', '.err')]
        self.log('start', key)
        with out.open('xb') as stdout, err.open('xb') as stderr:
            timeout = min(self.left() - REAP_SECONDS, limit)
            if timeout <= 0:
                raise Stop('budget expired', 124)
            # Any unconfirmed exit bars cleanup calls and recovery tickets.
            self.quiet = False
            code = timed(argv, self.env, self.fds, timeout, stdout, stderr, self.left, accept)
            self.quiet = True
        self.log('end', key, code, *(sha(f) if f.stat().st_size else digest('') for f in (out, err)))
        if code not in accept:
            raise Stop(key, code)
        return out.read_bytes() if raw else out.read_text()

    def ssh(self, tag, cmd, **kw):
        return self.call(tag, CTL, 'ssh', cmd, **kw)

    def identity(self, expected=None, fresh=False):
        self.check()
        who = self.call('who', CTL, 'who')
        need(re.findall(r'^\s*active槽\s*:\s*(\S+)', who, re.M) == ['_b'], 'not active b')
        uts, boot, cmd, slot, bs, gs, root = self.ssh('identity', IDENTIFY).splitlines()
        need(re.findall(r'^\s*状态\s*:\s*在线（Linux）\s+内核=(\S+)', who, re.M) == [uts]
             and re.fullmatch(UTS, uts) and uts.endswith(SUFFIX) and re.fullmatch(BOOT, boot)
             and slot == 'Active slot: _b' and bs == PROD + '  /dev/disk/by-partlabel/boot_b'
             and re.fullmatch(HEX + r'  /boot/grub/grub\.cfg', gs) and re.fullmatch(r'/dev/[\w/.-]+', root),
             'production identity')
        for token in ('androidboot.serialno=' + SER, 'androidboot.slot_suffix=_b', 'elden_root=LABEL=linux'):
            unique(cmd, token)
        state = dict(UTS=uts, BOOT_ID=boot, SLOT='b', BOOT_SHA=PROD, GRUB_SHA=gs[:64], ROOT=root,
                     CMD_SHA=digest(cmd+'\n'))
        if expected:
            need((boot != expected['BOOT_ID']) == fresh and dict(expected, BOOT_ID=boot) == state, 'identity drift')
        self.env.update(UTS=uts, BOOT_ID=boot)
        self.log('production', boot)
        return state

    def health(self, tag):
        soc, temp, status, online, *procs = self.ssh(tag + '-power', POWER).splitlines()
        need(35 <= int(soc) <= 100 and 0 <= int(temp) < 450 and online in ('0', '1')
             and status in ('Full', 'Charging', 'Discharging', 'Not charging') and procs[0].strip() == 'COMMAND'
             and len(procs) > 1 and not {'apt', 'apt-get', 'dpkg', 'rsync'}.intersection(procs), 'power or busy')
        dump(self.e / (tag + '-power.tsv'), dict(SOC=soc, TEMP=temp, STATUS=status, ONLINE=online))
        need(not self.ssh(tag + '-failed', FAILED).strip(), 'failed units')

    def probe(self, action):
        self.check()
        self.call(action, 'bash', str(W / 'probe.sh'), action, limit=200 if action == 'run' else 120)

    def measure(self):
        self.probe('wake')
        self.check()
        quick = json.loads(self.call('quick', 'bash', QUICK, '--quick', '--json', limit=300))
        states = {r['name']: r['status'] for r in quick['checks']}
        save(self.e / 'quick.json', json.dumps(states, sort_keys=True) + '\n')
        must = {'ssh', 'session', 'failed-units', 'screenshot', 'a11y', 'audio'}
        need(quick['ok'] is True and quick['rc'] == quick['summary']['fail'] == 0
             and len(states) == len(quick['checks']) and set(states.values()) <= {'PASS', 'SKIP'}
             and set(states) == must | {'windows', 'topbar-color', 'lock-state', 'ui-row'}
             and all(states[k] == 'PASS' for k in must), 'quick failed or incomplete')
        self.probe('run')
        info = fields(self.e / 'baseline/functions.tsv')
        need(info['uts'] == self.pre['UTS'] and info['boot_id'] == self.pre['BOOT_ID']
             and re.search(r'Adreno.*830', info['egl.wayland']) and info['/dev/dri/renderD128'] == '1'
             and info['alsa'] and int(info['playback']) > 0 and int(info['capture']) > 0
             and all(info[k] != 'unlisted' for k in ('phosh', 'phoc', 'libegl-mesa0', 'mesa-vulkan-drivers'))
             and any(k.startswith('fw.gen80000_zap.mbn') and re.fullmatch(HEX, v) for k, v in info.items()),
             'inventory')
        need((self.e / 'baseline/runtime.tsv').read_text().splitlines() == [
            'policy0\tscmi\t0 1 2 3 4 5', 'policy6\tscmi\t6 7', 'bt\tcontroller-powered'], 'runtime')

    def guard(self, action, state):
        self.identity(state)
        seal = W / 'round-1/seal'
        if action == 'stage':
            save(seal, secrets.token_hex(32) + '\n')
            self.seal = sha(seal)
        need(sha(seal) == self.seal, 'changed round marker')
        files = {'seal': seal, 'sensor': W / 'sensor.sh', 'ready': READY, 'condition': COND}
        tmp = self.ssh('tmp', 'mktemp -d /tmp/d00-guard.XXXXXXXXXX').strip()
        need(re.fullmatch(r'/tmp/d00-guard\.[a-zA-Z0-9]{10}', tmp), 'guard tmpdir')
        try:
            for name, path in files.items():
                self.check()
                self.call('put', CTL, 'put', str(path), tmp + '/' + name, '--mode', '600')
            self.identity(state)
            args = [state[k] for k in ('BOOT_ID', 'UTS', 'CMD_SHA', 'BOOT_SHA', 'GRUB_SHA', 'ROOT')]
            cmd = ' '.join(['sh', tmp + '/sensor', action, *args, self.seal])
            # Bound cleanup must still have time for its own readbacks.
            need(self.left() > (180 if action == 'remove' else RESERVE), 'insufficient guard budget')
            self.pending = True
            # A zero transport status is not a receipt. Keep the upload and
            # suppress screen cleanup until the exact wire bytes are known.
            receipt = self.ssh(action, cmd, raw=True)
            if action == 'stage':
                need(receipt == b'staged\n', 'stage receipt')
            else:
                need(re.fullmatch(rb'removed [1-9][0-9]*\n', receipt), 'remove receipt')
            self.pending = False
            result = receipt.decode('ascii')
        finally:
            primary = sys.exc_info()[1]
            try:
                if self.pending:
                    # A disconnected remote writer could still be using the upload.
                    raise Stop('no guard completion; retain private upload')
                if primary:
                    self.budget = BUDGET
                self.identity(state)
                paths = ' '.join(tmp+'/'+name+end for name in files for end in ('', '.dctl-new'))
                self.ssh('drop', f'rm -f -- {paths} && rmdir {tmp} && test ! -e {tmp}')
            except Exception as exc:
                if not primary:
                    raise
                self.error(exc, cleanup=True)
        save(self.e / (action+'.txt'), result)
        return result.strip().split()[-1]

    def readback(self, pid, post):
        raw = self.ssh('readback', READBACK).splitlines()
        need(raw[-3:] == ['660:fastrpc:fastrpc', '1', '1'] and len(raw) == 12 and
             set(raw[:-3]) == {'MainPID=' + pid, 'NRestarts=0', 'ActiveState=active', 'SubState=running',
                              'Result=success', 'ExecMainStatus=0', 'DropInPaths=', 'ExecCondition=', 'User=fastrpc'},
             'service or cleanup drift')
        report = dict(condition='absent', helper='absent', dropins=0, listener=1, pid_unchanged=1,
                      restarts=0, bluetooth_powered=1)
        if post:
            journal = self.ssh('unit', 'journalctl -b -q -u elden-sensorspd -o cat --no-pager')
            self.ssh('kernel', 'dmesg')
            waits = re.findall(r'^sensorspd: ADSP access ready after (\d+)s$', journal, re.M)
            need(len(waits) == 1 and int(waits[0]) <= 90 and 'Permission denied' not in journal, 'sensor journal')
            report.update(ready_s=waits[0], denied=0)
        dump(self.e / 'cleanup.tsv', report)

    def screen(self, state):
        self.identity(state)
        screen = self.w / 'screen'
        out = self.call('blank', BLANK, '--out', str(screen), limit=90)
        lines = regular(screen / 'restore/screen-teardown.txt').read_text().splitlines()
        states = [s for s in lines if s.startswith(('drm_dpms=', 'bl_power='))]
        save(self.e / 'screen.txt', '\n'.join(states)+'\n')
        need('screen_teardown=PASS' in out.splitlines() and set(states) == {'drm_dpms=Off', 'bl_power=4'}, 'screen')

    def error(self, exc, cleanup=False):
        if cleanup:
            self.restore = self.restore or rc(exc)
        self.log('cleanup-error' if cleanup else 'error', rc(exc), reason(exc))

    def cleanup(self, fn, *args):
        try:
            fn(*args)
            return True
        except Exception as exc:
            self.error(exc, cleanup=True)
            return False

    def reboot(self):
        # No pre-boot recovery ticket once the reboot might have been sent.
        self.handoff = None
        self.identity(self.pre)
        self.ssh('reboot', 'sync && systemctl reboot', limit=25)
        end = boot_time() + 180
        while boot_time() < end:
            self.call('wait', CTL, 'wait-ssh', '180', limit=end-boot_time())
            seen = self.ssh('return-id', 'cat /proc/sys/kernel/random/boot_id',
                            limit=min(12, end-boot_time()), accept=(0, 255)).strip()
            if re.fullmatch(BOOT, seen) and seen != self.pre['BOOT_ID']:
                state = self.identity(self.pre, fresh=True)
                need(seen == state['BOOT_ID'], 'second boot')
                dump(self.e / 'post.tsv', state)
                self.handoff = 'post'
                return state
            time.sleep(2)
        raise Stop('no fresh boot', 124)

    def read_handoff(self):
        # Caller supplied digest is a second review, not self-issued authority.
        ticket = self.w / 'handoff.json'
        need(sha(ticket) == HANDOFF, 'unreviewed recovery')
        data = json.loads(ticket.read_text())
        stage = data['state']
        need(stage in ('pre', 'post') and data['approval'] == APPROVAL and data['lock'] == self.original
             and data['events'] == sha(self.w / 'events.tsv') and data['first'] in range(1, 256)
             and (self.w / 'events.tsv').read_text().splitlines()[-1].split('\t')[1:] ==
             ['exit', str(data['first']), '0', stage] and data['seal'] == sha(self.w / 'seal')
             and data['identity'] == sha(self.e / (stage+'.tsv')) and data['pre'] == sha(self.e / 'pre.tsv')
             and regular(self.e / 'stage.txt').read_bytes() == b'staged\n'
             and fields(self.e / 'baseline/cleanup.tsv') == {'remote_tmp': 'absent'}
             and not (self.e / 'remove.txt').exists(), 'not a clean handoff')
        self.start, self.wall = data['start'], data['wall']
        need(0 <= boot_time() - self.start < BUDGET and 0 <= time.time() - self.wall < BUDGET
             and self.left() > 300, 'original budget exhausted')
        self.handoff, self.seal = stage, data['seal']
        self.pre = fields(self.e / 'pre.tsv')
        self.bound = fields(self.e / (stage+'.tsv'))
        need(dict(self.pre, BOOT_ID=self.bound['BOOT_ID']) == self.bound and
             (self.bound['BOOT_ID'] != self.pre['BOOT_ID']) == (stage == 'post'), 'wrong recovery boot')

    def finish(self, state, post):
        # From here no replay: even a lost remove reply is ambiguous.
        self.handoff = None
        self.identity(state)
        # Before uploading anything under recovery, compare the installed seal.
        line = self.ssh('marker', f'sha256sum {DROP}/.window')
        need(line == f'{self.seal}  {DROP}/.window\n', 'foreign or absent marker')
        try:
            pid = self.guard('remove', state)
            self.readback(pid, post)
        finally:
            if not self.pending and not self.cleanup(self.screen, state) and sys.exc_info()[1] is None:
                raise Stop('screen cleanup', self.restore)
        self.identity(state)
        self.health('final')
        self.check()
        self.log('verified', 'production', 'failed=0', 'absent', 'Off/4')
        dump(self.e / 'restored.tsv', dict(state, FAILED=0, CONDITION='absent', SCREEN='Off/4'))

    def execute(self):
        if RECOVER:
            self.finish(self.bound, self.handoff == 'post')
            return
        self.pre = self.identity()
        dump(self.e / 'pre.tsv', self.pre)
        self.health('pre')
        try:
            self.measure()
            self.guard('stage', self.pre)
        finally:
            # Use the reserve on timeout. Defer a signal during probe cleanup;
            # never silently reboot past it.
            self.budget = BUDGET
            interrupted = []
            for sig in SIGNALS:
                signal.signal(sig, lambda s, _: interrupted.append(s))
            restored = self.cleanup(self.identity, self.pre) and self.cleanup(self.probe, 'restore')
            if not self.pending and (not restored or sys.exc_info()[1]):
                self.cleanup(self.screen, self.pre)
            for sig in SIGNALS:
                signal.signal(sig, interrupt)
        if not restored:
            return
        self.identity(self.pre)
        self.handoff = 'pre'
        if interrupted:
            interrupt(interrupted[0], None)
        self.budget = BUDGET - RESERVE
        self.health('before-return')
        need(self.left() > RESERVE, 'insufficient return budget')
        state = self.reboot()
        # Save a fully validated boot *before* settle/failed can reject unstage.
        settled = self.ssh('settle', 'systemctl is-system-running --wait', limit=100, accept=(0, 1))
        need(settled.strip() in ('running', 'degraded'), 'settle')
        self.health('post')
        self.budget = BUDGET
        self.finish(state, True)

    def run(self):
        # --held only: an exec'd, single-purpose process, never the scheduler.
        need(hasattr(os, 'P_PIDFD') and hasattr(os, 'pidfd_open') and hasattr(signal, 'pidfd_send_signal')
             and Path('/proc/thread-self/children').is_file()
             and ctypes.CDLL(None).prctl(PR_SET_CHILD_SUBREAPER, 1, 0, 0, 0) == 0, 'cannot supervise descendants')
        for sig in SIGNALS:
            signal.signal(sig, interrupt)
        first = 0
        try:
            self.execute()
        except Exception as exc:
            first = rc(exc)
            self.error(exc)
        finally:
            for sig in SIGNALS:
                signal.signal(sig, signal.SIG_IGN)
        try:
            self.record_exit(first)
        except Exception:
            if not (first or self.restore):
                raise
            print('D00: incomplete exit evidence', file=sys.stderr)
        return first or self.restore

    def record_exit(self, first):
        stage = self.handoff if first and self.quiet and not self.restore and not RECOVER else None
        self.log('exit', first, self.restore, stage or '-')
        if stage:
            record = dict(approval=APPROVAL, lock=self.original, events=sha(self.events), first=first,
                          seal=self.seal, start=self.start, wall=self.wall, state=stage,
                          identity=sha(self.e / (stage+'.tsv')), pre=sha(self.e / 'pre.tsv'))
            save(self.w / 'handoff.json', json.dumps(record, sort_keys=True)+'\n')


def outer(start, wall):
    # No nested runs, no wait, no automatic recover and no release command.
    env = {k: os.environ[k] for k in ('PATH', 'HOME', 'RUN', 'TARGET', 'TAB')}
    env.update(LC_ALL='C.UTF-8', TASK='D00', A=str(A), O=str(O), W=str(W), E=str(E), SER=SER,
               D00_APPROVAL=APPROVAL, D00_HANDOFF=HANDOFF, D00_START=str(start), D00_WALL=str(wall))
    if RECOVER:
        need(sha(W / 'round-1/handoff.json') == HANDOFF, 'handoff digest')
        state = status()['leases']
        need(len(state) == 1 and state[0]['state'] == 'recovery' and state[0]['owner'] == ORIGINAL,
             'not original quarantine')
    label = 'recover' if RECOVER else 'critical'
    args = ['dev-lease', 'run', OWNER, '-s', SER, '--mode', MODE, '--ttl', '60m', '--', 'bash', str(WINDOW), 'D00']
    with (W / (label+'.out')).open('xb') as out, (W / (label+'.err')).open('xb') as err:
        pending = []
        p = None

        def forward(sig, _):
            if p is None:
                pending.append(sig)
            else:
                p.send_signal(sig)

        for sig in SIGNALS:
            signal.signal(sig, forward)
        p = sp.Popen(args, env=env, stdin=sp.DEVNULL, stdout=out, stderr=err, start_new_session=True)
        for sig in pending:
            p.send_signal(sig)
        p.wait()
    code = p.returncode if p.returncode >= 0 else 128-p.returncode
    free = False
    try:
        data = status()
        save(W / (label+'-after.json'), json.dumps(data)+'\n')
        free = data['free'] == 1 and not data['leases'] and not data['queue']
    except Exception:
        if not code:
            raise
    print(f'D00 {label} rc={code} free={int(free)}')
    if code:
        return code
    need(free, 'release unconfirmed')
    if not RECOVER:
        pre = fields(E / 'round-1/pre.tsv')
        pre.pop('CMD_SHA')
        pre['FAILED'] = '-'
        details = fields(E / 'round-1/baseline/functions.tsv')
        versions = {k: v for k, v in details.items() if k.startswith('fw.') or k in
                    ('phosh', 'phoc', 'libegl-mesa0', 'mesa-vulkan-drivers', 'firmware-qcom-soc')}
        dump(E / 'baseline.tsv', dict(pre, **versions, RETURN_BOOT=fields(E / 'round-1/restored.tsv')['BOOT_ID'],
                                      CONDITION='absent', SCREEN='Off/4', LEASE='free'))
        save(W / 'target.sha256', digest(SER)+'\n')
        dump(E / 'window-baseline.tsv', pre)
    return 0


def main(argv):
    global RUN, TARGET, TAB, SER, A, E, O, W, WINDOW, INPUTS, REVIEW, APPROVAL, HANDOFF, UNTIL
    global MODE, ORIGINAL, OWNER, RECOVER, PARENT
    start, wall = boot_time(), time.time()
    if len(argv) not in (3, 4) or argv[0] not in ('--check', '--launch', '--recover', '--held') or argv[1] != 'D00':
        return 64
    os.umask(0o077)
    os.chdir(ROOT)
    PARENT = os.getppid()
    action, _, APPROVAL = argv[:3]
    held = action == '--held'
    need(len(argv) == (4 if action == '--recover' else 3) and re.fullmatch(HEX, APPROVAL), 'arguments')
    HANDOFF = os.environ['D00_HANDOFF'] if held else (argv[3] if action == '--recover' else '')
    RECOVER = bool(HANDOFF)
    need((action != '--recover' or RECOVER) and (not RECOVER or re.fullmatch(HEX, HANDOFF)), 'recovery review')
    RUN, TARGET, TAB = (os.environ[k] for k in ('RUN', 'TARGET', 'TAB'))
    need(re.fullmatch(r'elden-\d{8}T\d{6}Z', RUN) and RUN > 'elden-20261231T235959Z'
         and dt.datetime.strptime(RUN, 'elden-%Y%m%dT%H%M%SZ') <= dt.datetime.now(dt.UTC).replace(tzinfo=None)
         and re.fullmatch('[A-Za-z0-9_][A-Za-z0-9_.+-]*', TARGET)
         and re.fullmatch('root@[A-Za-z0-9][A-Za-z0-9.-]*', TAB), 'invalid or old batch')
    need(not any(k in os.environ for k in ('BASH_ENV', 'ENV', 'DEV_LEASE_DIR', 'DEV_LEASE_CONFIG'))
         and (held or not any(k in os.environ for k in ('DEV_LEASE_MODE', 'DEVICE_LOCK', 'DEVICE_LOCK_HELD',
                                                       'D00_APPROVAL', 'D00_HANDOFF'))), 'unclean environment')
    MODE = 'recover' if RECOVER else 'critical'
    ORIGINAL = 'elden:' + RUN + '-D00'
    OWNER = ORIGINAL + ('-recover' if RECOVER else '')
    A = ROOT / 'kernel/build/reports/artifacts' / ('daily-' + RUN)
    O = ROOT / 'device/out' / ('daily-' + RUN)
    E, W = A / 'D00', O / 'D00'
    REVIEW, WINDOW, INPUTS = W / 'review.tsv', O / 'H09/window.sh', A / 'H09/inputs.sha256'
    need(all(d.resolve() == d and d.is_dir() for d in (E, W)), 'missing or indirect D00 directory')
    if action != '--check':
        # Review candidate only. No environment flag, argument or review grants live operation.
        need(ROOT == Path('/work/repo') and Path('/mock/dev-lease').is_file() and Path('/in/d00').is_file()
             and not any(Path(p).exists() for p in ('/home', '/run', '/dev/bus', '/sys'))
             and os.environ['PATH'] == '/mock:/usr/bin' and TARGET == 'fixture', 'offline review only')
    image = preflight(held)
    UNTIL = verify()
    if action == '--check':
        print('D00 local review only; no authority to launch')
        return 0
    SER = resolve()
    if held:
        need(all(os.environ[k] == v for k, v in dict(SER=SER, A=str(A), E=str(E), O=str(O), W=str(W),
                                                     TASK='D00', D00_APPROVAL=APPROVAL).items()), 'wrong window')
        start, wall = float(os.environ['D00_START']), float(os.environ['D00_WALL'])
        need(0 <= boot_time()-start < BUDGET and 0 <= time.time()-wall < BUDGET, 'expired launch')
        return Window(image, start, wall).run()
    return outer(start, wall)


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Exception as exc:
        print('D00 stopped:', reason(exc), file=sys.stderr)
        sys.exit(rc(exc))
