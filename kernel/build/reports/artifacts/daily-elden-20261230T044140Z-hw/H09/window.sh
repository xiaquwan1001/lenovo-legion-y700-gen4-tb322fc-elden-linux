#!/bin/bash
# H09: foreground child of ONE critical dev-lease run. No dry-run/override path.
set -euo pipefail
[[ $# == 1 && $1 == D0[0-9] && $1 == "$TASK" ]] || exit 64
# exec preserves the scheduler as our direct parent, including its lifetime pin.
exec python3 -I -B - "$0" "$1" <<'PY'
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess as sp
import sys
import tarfile
import time

ROOT = Path.cwd()
ENV = os.environ
CARD = sys.argv[2]
RUN = ENV['RUN']
SER = ENV['SER']
TAB = ENV['TAB']
A = ROOT / 'kernel/build/reports/artifacts' / ('daily-' + RUN)
O = ROOT / 'device/out' / ('daily-' + RUN)
E, W = A / CARD, O / CARD
PROBE = W / 'probe.sh'
UI = ROOT / 'phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh'
CTL = 'device/scripts/device-ctl'
FB = 'device/scripts/fb-boot.sh'
PROD_SHA = 'd726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41'
PROD_SUFFIX = 'g0c176e8fd5eb'
BASE = '38d060ca77529cafec597c5858bb937b4a774b27'
UTS_RE = r'[0-9][a-zA-Z0-9._+-]{1,63}'
SHA_RE = r'[0-9a-f]{64}'
BOOT_RE = r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'
START = time.monotonic()
PARENT = os.getppid()


class Stop(Exception):
    def __init__(self, message, rc=65):
        super().__init__(message)
        self.rc = rc


def check(ok, what):
    if not ok:
        raise Stop(what)


def sha(path):
    with path.open('rb') as fp:
        return hashlib.file_digest(fp, 'sha256').hexdigest()


def tsv(data, keys=None):
    out = {}
    for line in data.splitlines():
        parts = line.split('\t')
        check(len(parts) == 2 and all(x and x.isprintable() for x in parts), 'bad TSV')
        k, v = parts
        check(k not in out and (keys is None or k in keys), 'unknown/duplicate key')
        out[k] = v
    check(keys is None or set(out) == set(keys), 'missing keys')
    return out


def dump(path, rows):
    path.write_text(''.join(f'{k}\t{v}\n' for k, v in rows.items()))


def host(*args):
    # No shell; lease metadata and target stay out of the evidence tree.
    p = sp.run(args, timeout=10, stdin=sp.DEVNULL, capture_output=True, text=True)
    check(p.returncode == 0, 'host gate failed')
    return p.stdout.strip()


def locked(fd, path):
    fdroot = Path('/proc/self')
    if not (fdroot / 'fd' / str(fd)).samefile(path):
        return False
    locks = (fdroot / 'fdinfo' / str(fd)).read_text()
    return bool(re.search(r'^lock:\s+\d+: FLOCK\s+ADVISORY\s+WRITE\s+' + str(PARENT) + r'\s', locks, re.M))


def lease(budget):
    # Do not trust a label, status alone, a manually exported flag or an open fd.
    check(not any(k in ENV for k in ('DEV_LEASE_CONFIG', 'DEV_LEASE_DIR')), 'alternate scheduler')
    check(ENV.get('DEV_LEASE_MODE') == 'critical' and ENV.get('DEVICE_LOCK_HELD') == '1'
          and all(ENV.get(k) == SER for k in ('DEV_LEASE_SERIAL', 'ELDEN_SERIAL', 'ANDROID_SERIAL', 'SERIAL')),
          'missing critical bridge')
    parent = Path(f'/proc/{PARENT}/cmdline').read_bytes().split(b'\0')
    scheduler = Path(shutil.which('dev-lease')).resolve().parent / 'lib/dev_lease.py'
    check(len(parent) > 2 and os.fsdecode(parent[1]) == str(scheduler) and parent[2] == b'run', 'not run child')
    check(ENV['TARGET'] != SER and host('dev-lease', 'serial', ENV['TARGET']) == SER, 'wrong target')
    rows = json.loads(host('dev-lease', 'status', '-s', SER, '--json'))['leases']
    check(len(rows) == 1, 'not sole holder')
    row = rows[0]
    check(row['owner'] == f'elden:{RUN}-{CARD}' and row['mode'] == 'critical' and row['state'] == 'held'
          and row['run'] is True and row['serial'] == SER and row['pid'] == str(PARENT)
          and 0 <= row['ageSec'] < row['ttl'] - budget and row['ttl'] <= 86400
          and re.fullmatch(r'\d+-\d+', row['id']), 'lease identity/TTL')
    path = Path.home() / '.local/state/adb-lease' / (row['id'] + '.lease')
    pins = [int(f.name) for f in Path('/proc/self/fd').iterdir() if f.exists() and locked(f.name, path)]
    bridge = host('bash', '-c', 'unset DEVICE_LOCK; . device/scripts/lib-device-lock.sh; device_lock_path')
    check(len(pins) == 1 and bridge == ENV['DEVICE_LOCK'] and locked(9, bridge), 'missing pin or TAB bridge')
    return (pins[0], 9)


def anchored(card, file):
    report = (A / card / 'result.md').read_text()
    check(re.search(r'(?<![a-f0-9])' + sha(file) + r'(?![a-f0-9])', report), card + ' unbound artifact')


def plan():
    # Reuse the actual DAG and the digests of ALL accepted reports. Never source a report.
    ready = host('python3', '-I', '-B', 'kernel/build/scripts/daily-acceptance.py', 'ready', '--run', RUN)
    rows = [line.split('\t') for line in ready.splitlines() if line.startswith(CARD + '\t')]
    check(len(rows) == 1 and rows[0][1] == '真机', 'task not ready')
    done = tsv((A / 'accepted.tsv').read_text())
    check({'H09', 'B01', 'B02', 'Q01'} <= done.keys(), 'missing acceptance')
    anchored('H09', O / 'H09/window.sh')
    anchored('B01', A / 'B01/identity.tsv')
    anchored('H00', A / 'H00/source.tsv')
    return int(rows[0][2].removesuffix('min')) * 60


def identity():
    files = 'IMG IMAGE DT RD SLIM BUNDLE NEG'.split()
    keys = 'VK BASE HEAD TREE UTS CMDLINE MODULE_COUNT'.split() + files + [x + '_SHA256' for x in files]
    d = tsv((A / 'B01/identity.tsv').read_text(), keys)
    check(d['BASE'] == BASE and all(re.fullmatch('[a-f0-9]{40}', d[k]) for k in ('TREE', 'HEAD')),
          'wrong kernel lineage')
    check(re.fullmatch(r'vk[1-9][0-9]*', d['VK']) and re.fullmatch(UTS_RE, d['UTS'])
          and not d['UTS'].endswith(PROD_SUFFIX) and re.fullmatch('[1-9][0-9]{0,5}', d['MODULE_COUNT']),
          'bad build identity')
    check(d['IMG'] == 'device/out/boot-elden-' + d['VK'] + '.img' and
          d['BUNDLE'] == f"device/out/daily-{RUN}/B01/stage/modules-{d['UTS']}.tar.gz", 'wrong output name')
    src = [s.split('\t') for s in (A / 'H00/source.tsv').read_text().splitlines()]
    for k in ('RD', 'SLIM'):
        check([r for r in src if r[0] == k] == [[k, d[k], d[k+'_SHA256']]], 'H00 input changed')
    for k in files:
        name = d[k]
        path = ROOT / name
        check(re.fullmatch(r'[A-Za-z0-9_+.-]+(?:/[A-Za-z0-9_+.-]+)*', name)
              and path.resolve() == path and path.is_file() and path.stat().st_size > 0
              and re.fullmatch(SHA_RE, d[k+'_SHA256']) and sha(path) == d[k+'_SHA256'], k + ' path/SHA')
    check(len({d[k+'_SHA256'] for k in files}) == len(files), 'aliased artifact')
    cmd = d['CMDLINE'].split()
    for token in ('elden_root=LABEL=linux', 'androidboot.slot_suffix=_b', 'crashkernel=640M'):
        check([x for x in cmd if x.startswith(token.split('=')[0]+'=')] == [token], 'bad cmdline')
    check(not re.search(r'(?:^| )(?:init=|rdinit=|retain_initrd|ramoops\.|memmap=|bootconfig|kexec|androidboot.serialno=)',
                        d['CMDLINE']), 'experimental cmdline')
    return d


def manifest(d):
    # B01 --stage has uncompressed .ko files only. Do not extract an archive.
    modules = {}
    size = 0
    with tarfile.open(d['BUNDLE'], 'r:gz') as bundle:
        for obj in bundle:
            name = obj.name.removeprefix('./')
            check(obj.isfile() and re.fullmatch(r'(?:[A-Za-z0-9_+-][\w.+-]*/)*[A-Za-z0-9_+-][\w.+-]*\.ko', name)
                  and name not in modules and 0 < obj.size < 128*1024**2, 'unsafe module')
            data = bundle.extractfile(obj).read()
            vm = re.findall(rb'(?:^|\x00)vermagic=([^\x00]+)\x00', data)
            check(len(vm) == 1 and vm[0].split()[0] == d['UTS'].encode(), 'bundle vermagic')
            modules[name] = (hashlib.sha256(data).hexdigest(), vm[0].decode().strip())
            size += len(data)
    names = [n.removeprefix('./') for n in (A / 'B02/modules.txt').read_text().splitlines()]
    check(sorted(names) == sorted(modules) and len(names) == int(d['MODULE_COUNT']), 'B02 module list')
    return modules, size


# POSIX sh. One entire file via device-ctl put after target/UTS/boot identity.
REMOTE = r'''#!/bin/sh
set -efu
export LC_ALL=C
kv() { printf '%s\t%s\n' "$1" "$2"; }
failed() { systemctl --failed --plain --no-legend --no-pager; }
case "$1" in
state)
    id=$(cat /proc/sys/kernel/random/boot_id); kv BOOT_ID "$id"
    uts=$(uname -r); kv UTS "$uts"
    boot=$(sha256sum /dev/disk/by-partlabel/boot_b); kv BOOT_SHA "$(printf '%s' "$boot" | cut -c1-64)"
    grub=$(sha256sum /boot/grub/grub.cfg); kv GRUB_SHA "$(printf '%s' "$grub" | cut -c1-64)"
    ;;
power)
    bat=/sys/class/power_supply/qcom-battmgr-bat
    usb=/sys/class/power_supply/qcom-battmgr-usb
    kv SOC "$(cat "$bat/capacity")"; kv STATUS "$(cat "$bat/status")"
    kv TEMP "$(cat "$bat/temp")"; kv ONLINE "$(cat "$usb/online")"
    kv ROOT "$(findmnt -no SOURCE /)"
    test -x /usr/bin/systemctl && test -r /boot/grub/grub.cfg || exit 70
    systemctl reboot --help | grep -q -- --reboot-argument || exit 70
    jobs=$(systemctl list-jobs --no-legend --no-pager --plain)
    if test -n "$jobs"; then kv JOBS 1; else kv JOBS 0; fi
    ps -eo comm >/dev/null
    for p in apt apt-get dpkg rsync; do kv "$p" "$(ps -eo comm | grep -cx "$p")"; done
    ;;
space)
    for d in "/lib/modules/$2" "/lib/modules/.new-$2" "/lib/modules/.old-$2.tmp" /var/tmp/modules-deploy.tar.gz; do
        test ! -e "$d" && test ! -L "$d" || exit 71
    done
    for d in /lib/modules /var/tmp; do df -Pk "$d" | awk 'NR==2{print $4}'; done
    ;;
modules)
    dir=/lib/modules/$2
    test -d "$dir" && test ! -L "$dir" || exit 72
    cd "$dir"
    test -s modules.dep && test ! -L modules.dep || exit 72
    paths=$(find . -name '*.ko*')
    for m in $paths; do
        test -f "$m" && test ! -L "$m" || exit 72
        digest=$(sha256sum "$m"); vm=$(modinfo -F vermagic "$m")
        printf '%s\t%s\t%s\n' "$(printf '%s' "$m" | cut -c3-)" "$(printf '%s' "$digest" | cut -c1-64)" "$vm"
    done
    echo '---DEP---'; cat modules.dep
    ;;
dt)
    cd /sys/firmware/devicetree/base
    g=soc@0/gpu@3d00000; m=soc@0/gmu@3d6c000; r=reserved-memory/ramoops@c2000000
    tr '\000' '\n' < compatible | grep -Fx lenovo,elden
    tr '\000' '\n' < "$g/compatible" | grep -Fx qcom,adreno-44050001
    for d in "$g" "$m"; do
        test -d "$d" || exit 73
        if test -e "$d/status"; then tr -d '\000' < "$d/status" | grep -Ex 'okay|ok' >/dev/null; fi
    done
    tr -d '\000' < "$g/zap-shader/firmware-name" | grep -Fx qcom/sm8750/gen80000_zap.mbn
    tr -d '\000' < "$r/status" | grep -Fx disabled
    od -An -tx1 "$r/reg" | tr -d '[:space:]' | grep -Fx 00000000c20000000000000000400000
    ;;
sample)
    kv UPTIME "$(cut -d. -f1 /proc/uptime)"
    kv BOOT_ID "$(cat /proc/sys/kernel/random/boot_id)"
    for p in phoc phosh phosh-osk-stevi; do kv "$p" "$(ps -eo comm | grep -cx "$p")"; done
    for n in /dev/dri/renderD128 /dev/snd/controlC0 /dev/fastrpc-adsp; do
        if test -c "$n"; then kv "$n" 1; else kv "$n" 0; fi
    done
    kv ALSA "$(grep -Ec '^[[:space:]]*[0-9]+[[:space:]]+\[' /proc/asound/cards)"
    ;;
settle) systemctl is-system-running --wait || test "$?" = 1 ;;
failed) failed ;;
services) systemctl list-units --all --type=service --plain --no-legend --no-pager ;;
deferred) cat /sys/kernel/debug/devices_deferred ;;
dmesg) dmesg ;;
*) exit 64 ;;
esac
'''


def failed(raw):
    units = [line.split()[0] for line in raw.splitlines() if line.strip()]
    check(all(re.fullmatch(r'[\w@:+.\\-]+', n) for n in units), 'bad failed-unit record')
    return {hashlib.sha256(n.encode()).hexdigest() for n in units}


def approved():
    keys = {'RUN', 'TASK', 'TARGET', 'TAB', 'PROBE_SHA256', 'WINDOW_SHA256', 'IDLE', 'RECOVERY', 'UNTIL', 'PROBE_TIMEOUT'}
    if CARD == 'D01':
        # Current shared --ui path compiles ON the tablet. Never run it, even if signed off.
        check(UI.resolve() == UI and sha(UI) != '0f5f1c75816bf3a576922b151836d7fc69f4d4b7185abb118ce05bdb182a5a26'
              and not re.search(r'(?<![-\w])(?:gcc|cc|clang)\s+-', UI.read_text()), 'D01 blocked: tablet compiler in --ui')
        keys.add('UI_SHA256')
    approval = tsv((W / 'review.tsv').read_text(), keys)
    if CARD == 'D01':
        check(approval['UI_SHA256'] == sha(UI), 'UI not reviewed')
    for k in ('RUN', 'TASK', 'TARGET', 'TAB'):
        check(approval[k] == ENV[k], 'approval mismatch')
    check(approval['IDLE'] == approval['RECOVERY'] == 'confirmed' and
          approval['PROBE_SHA256'] == sha(PROBE) and approval['WINDOW_SHA256'] == sha(O / 'H09/window.sh')
          and time.time() + BUDGET < int(approval['UNTIL']) < time.time() + 86400, 'invalid review')
    check(0 < int(approval['PROBE_TIMEOUT']) <= BUDGET, 'invalid probe timeout')
    return approval


def log(path, text):
    with path.open('a') as out:
        print(dt.datetime.now(dt.UTC).isoformat(timespec='seconds'), text, sep='\t', file=out)


def reason(exc):
    # Never insert e.g. a CalledProcessError (full argv), arbitrary probe text or TAB here.
    return str(exc) if isinstance(exc, Stop) else type(exc).__name__


def trap(sig, _frame):
    raise Stop('signal ' + str(sig), 128 + sig)


SIGNALS = (signal.SIGHUP, signal.SIGINT, signal.SIGTERM)


class Round:
    def __init__(self, n):
        self.n = n
        self.w = W / ('round-' + str(n))
        self.e = E / self.w.name
        self.w.mkdir(mode=0o700)
        self.e.mkdir(mode=0o700)
        self.trace = self.e / 'events.tsv'
        self.script = self.w / 'inspect.sh'
        self.script.write_text(REMOTE)
        self.remote = None
        self.phase = 'baseline'
        self.mode = 'unknown'
        self.recovery = False
        self.clean = self.d00_return = self.transition = False
        self.i = 0
        self.curr = self.pre = None
        self.uts = None
        self.env = dict(ENV, DEVICE_CTL_OUT=str(self.w / 'ctl'), SOFT_BL_WAIT='180',
                        OUT_ROOT=str(self.w / 'regression-extra'),
                        S_TIMEOUT='90', ATSPI_PROBE=str(ROOT / 'phosh/ux/scripts/atspi-probe.sh'))

    def run(self, tag, *argv, limit=45, env=None, accept=(0,)):
        # Monotonic wall budget, 15% held back from work for cleanup/restore.
        end = START + BUDGET * (1 if self.recovery else .85)
        left = min(limit, end - time.monotonic())
        check(left > 0, 'wall budget expired')
        check(os.getppid() == PARENT, 'lost scheduler')
        self.i += 1
        key = f'{self.i:03}-{tag}'
        raw = self.w / (key + '.out')
        err = self.w / (key + '.err')
        log(self.trace, 'start\t' + key)
        with raw.open('xb') as out, err.open('xb') as stderr:
            p = sp.Popen(argv, env=env or self.env, pass_fds=FDS, stdin=sp.DEVNULL, stdout=out,
                         stderr=stderr, start_new_session=True)
            try:
                rc = p.wait(left)
            except (sp.TimeoutExpired, Stop) as exc:
                # Kill the group, not just its leader. No unattended probe.
                for sig in (signal.SIGTERM, signal.SIGKILL):
                    try:
                        os.killpg(p.pid, sig)
                    except ProcessLookupError:
                        break
                    if sig == signal.SIGTERM:
                        time.sleep(1)
                p.wait()
                rc = exc.rc if isinstance(exc, Stop) else 124
        rc = 128 - rc if rc < 0 else rc
        log(self.trace, f'end\t{key}\t{rc}\t{sha(raw)}\t{sha(err)}')
        if rc not in accept:
            raise Stop(key + ' failed', rc)
        return raw.read_text(errors='replace')

    def ssh(self, tag, cmd, **opts):
        return self.run(tag, CTL, 'ssh', cmd, **opts)

    def identify(self, tag, expected=None, boot=None):
        self.mode = 'unknown'
        who = self.run(tag + '-who', CTL, 'who', limit=60)
        check(re.search(r'^\s*状态\s*:\s*在线（Linux）', who, re.M)
              and re.findall(r'^\s*active槽\s*:\s*(\S+)', who, re.M) == ['_b'], 'not Linux active=b')
        data = self.ssh(tag + '-identity', 'uname -r; cat /proc/sys/kernel/random/boot_id; cat /proc/cmdline')
        uts, bid, cmd = data.splitlines()
        check(re.fullmatch(UTS_RE, uts) and re.fullmatch(BOOT_RE, bid) and ('内核='+uts+' ') in who,
              'inconsistent identity')
        for key, value in [('androidboot.serialno', SER), ('androidboot.slot_suffix', '_b'), ('elden_root', 'LABEL=linux')]:
            check([w for w in cmd.split() if w.startswith(key+'=')] == [key+'='+value], 'target/cmdline mismatch')
        self.mode = 'Linux-b-unconfirmed'
        check((uts == expected if expected else uts.endswith(PROD_SUFFIX)) and (not boot or bid == boot), 'UTS/boot_id drift')
        self.mode = 'production' if uts.endswith(PROD_SUFFIX) else 'candidate'
        log(self.trace, f'{self.mode}\t{uts}\t{bid}\tb')
        return uts, bid, cmd

    def upload(self):
        # Unique private device directory. Never reuse another window's /tmp file.
        path = self.ssh('tmpdir', 'mktemp -d /tmp/daily.XXXXXXXXXX').strip()
        check(re.fullmatch('/tmp/daily[.][A-Za-z0-9]{10}', path), 'bad tmpdir')
        self.remote = path
        self.run('put', CTL, 'put', str(self.script), path + '/inspect.sh', '--mode', '600')

    def drop(self):
        if self.remote:
            path = self.remote
            self.remote = None
            self.ssh('drop', f'rm -f -- {path}/inspect.sh {path}/inspect.sh.dctl-new && rmdir {path}')

    def read(self, what, arg='', **opts):
        check(self.remote is not None, 'no uploaded helper')
        return self.ssh(what, f'sh {self.remote}/inspect.sh {what}' + (' '+arg if arg else ''), **opts)

    def production(self, tag, *, rebooted=False):
        uts, bid, cmd = self.identify(tag, self.uts)
        if rebooted:
            check(bid not in SEEN, 'no fresh production boot')
        elif self.n > 1:
            check(bid == LAST_POST, 'between-round reboot')
        self.uts, self.curr = uts, bid
        SEEN.add(bid)
        try:
            self.upload()
            if rebooted:
                check(self.read('settle', limit=90).strip() in ('running','degraded'), 'system not settled')
            values = tsv(self.read('state'), {'UTS', 'BOOT_ID', 'BOOT_SHA', 'GRUB_SHA'})
            check(values['BOOT_ID'] == bid and values['UTS'] == uts and re.fullmatch(SHA_RE, values['GRUB_SHA']),
                  'state identity')
            power = tsv(self.read('power'))
            failures = failed(self.read('failed'))
            values.update(SLOT='b', FAILED=','.join(sorted(failures)) or '-', ROOT=power['ROOT'])
            dump(self.e / (tag+'.tsv'), {**values, **power})
            check(values['BOOT_SHA'] == PROD_SHA and re.fullmatch(r'/dev/[\w/.-]+', power['ROOT']), 'boot_b or root drift')
            if self.pre or BASELINE:
                ref = self.pre or BASELINE
                check(all(values[k] == ref[k] for k in ('UTS', 'BOOT_SHA', 'GRUB_SHA', 'SLOT', 'ROOT')) and
                      failures <= set(ref['FAILED'].split(',')), 'production drift or new failed units')
            if not rebooted:
                check(int(power['SOC']) in range(70 if CARD == 'D08' else 35, 101)
                      and 0 <= int(power['TEMP']) < 450 and power['ONLINE'] in ('0','1')
                      and power['STATUS'] in ('Full','Charging','Discharging','Not charging')
                      and all(power[k] == '0' for k in ('JOBS','apt','apt-get','dpkg','rsync')), 'power or idle gate')
        finally:
            self.drop_preserving_error()
        return values

    def modules(self):
        self.identify('module', self.uts, self.pre['BOOT_ID'])
        try:
            self.upload()
            u = ID['UTS']
            if CARD == 'D01' and self.n == 1:
                free = self.read('space', u).splitlines()
                check(len(free) == 2 and min(map(int, free))*1024 > 2*MOD_SIZE + 64*1024**2, 'module space')
                check(sha(Path(ID['BUNDLE'])) == ID['BUNDLE_SHA256'], 'bundle drift')
                self.run('deploy', 'kernel/build/scripts/deploy-modules.sh', '--bundle', str(ROOT/ID['BUNDLE']),
                         '--uts', u, '--target', TAB, '--lock', env=dict(self.env, DEPLOY_ANY_UTS='1'), limit=300)
            rows, deps = self.read('modules', u, limit=300, env=dict(self.env, S_TIMEOUT='290')).split('---DEP---\n')
            actual = {}
            for line in rows.splitlines():
                path, digest, vm = line.split('\t')
                check(path not in actual, 'duplicate module')
                actual[path] = (digest, vm.strip())
            depnames = []
            for line in deps.splitlines():
                path, links = line.split(':', 1)
                depnames.append(path)
                check(set(links.split()) <= MODULES.keys(), 'unresolved dependency')
            log(self.trace, f'modules\t{len(actual)}\t{len(depnames)}\t{len(MODULES)}')
            check(actual == MODULES and sorted(depnames) == sorted(MODULES), 'module hashes/vermagic/dependencies')
        finally:
            self.drop_preserving_error()

    def drop_preserving_error(self):
        failed_before_cleanup = sys.exception() is not None
        try:
            self.drop()
        except Exception as exc:
            log(self.trace, 'tmp-cleanup-error\t' + reason(exc))
            if not failed_before_cleanup:
                raise

    def sample(self, seconds):
        up = int(self.ssh('uptime', 'cut -d. -f1 /proc/uptime'))
        if up < seconds:
            self.run('wait-' + str(seconds), 'sleep', str(seconds - up), limit=seconds + 5)
        sample = tsv(self.read('sample'))
        check(sample['BOOT_ID'] == self.curr and int(sample['UPTIME']) >= seconds, 'bad sample time/boot')
        data = {name: self.read(name, limit=95) for name in ('dmesg', 'failed', 'services', 'deferred')}
        fault = re.compile(r'Kernel panic|Oops[: ]|WARNING:|\bBUG: |unpack(?:ing)? (?:error|failed)|'
                           r'DSI PLL.*failed|pixel clk.*(?:fail|error|-[1-9])|vblank.*(?:timeout|timed out)|'
                           r'clk.*(?:failed to|timeout)|(?:smmu|iommu).*(?:\bfault|translation error)|'
                           r'(?:firmware|remoteproc|[acm]dsp|gmu|ath12k).*(?:crash|fatal|timed out|timeout)|'
                           r'Unknown symbol|disagrees about version|version magic .*should be|module verification failed|'
                           r'invalid module format|failed to (?:load|insert) module|Unknown GPU revision', re.I)
        count = sum(bool(fault.search(line)) for line in data['dmesg'].splitlines())
        bad = failed(data['failed'])
        summary = dict(sample, faults=count, failed=len(bad), deferred=len(data['deferred'].splitlines()),
                       services=len(data['services'].splitlines()), init=int('Run /init as init process' in data['dmesg']))
        dump(self.e / f'sample-{seconds}.tsv', summary)
        if seconds == 180:
            check(not bad and data['services'].strip() and int(sample['ALSA']) > 0 and all(
                sample[x] == '1' for x in ('phoc','phosh','phosh-osk-stevi','/dev/dri/renderD128',
                                           '/dev/snd/controlC0','/dev/fastrpc-adsp')), 'unhealthy at 180s')
        return count == 0 and summary['init'] == 1

    def regression(self, flag):
        if flag == '--ui':
            check(UI.resolve() == UI and sha(UI) == REVIEWED['UI_SHA256'], 'UI drift')
        name = flag[2:]
        raw = self.run(name, 'bash', 'device/scripts/device-regression.sh', flag, '--json', limit=300,
                       env=dict(self.env, DEVICE_REGRESSION_OUT=str(self.w / self.phase / name)))
        obj = json.loads(raw)
        statuses = {row['name']: row['status'] for row in obj['checks']}
        check(len(statuses) == len(obj['checks']) and obj['ok'] is True and obj['rc'] == 0
              and obj['summary']['fail'] == 0 and set(statuses.values()) <= {'PASS','SKIP'}, 'quick/UI failure')
        (self.e / (name + '.json')).write_text(json.dumps(statuses, sort_keys=True) + '\n')
        must = {'ssh','session','failed-units','screenshot','a11y','audio'}
        if name == 'ui':
            must.add('ui-row')
        check(statuses.keys() == {'ssh','session','failed-units','screenshot','a11y','audio','windows',
                                  'topbar-color','lock-state','ui-row'}, 'incomplete regression')
        if self.phase == 'candidate':
            check(all(statuses[k] == 'PASS' for k in must), 'required check skipped')

    def probe(self, action):
        check(PROBE.resolve() == PROBE and sha(PROBE) == REVIEWED['PROBE_SHA256'], 'probe changed')
        ws, es = self.w / self.phase, self.e / self.phase
        for p in (ws, es):
            p.mkdir(exist_ok=True)
        env = dict(self.env, PHASE=self.phase, ROUND=str(self.n), E=str(es), W=str(ws), IMG=str(ROOT/ID['IMG']),
                   UTS=self.uts if self.phase == 'baseline' else ID['UTS'], BOOT_ID=self.curr)
        self.run(self.phase+'-'+action, 'bash', str(PROBE), action, limit=int(REVIEWED['PROBE_TIMEOUT']) if action=='run' else 120, env=env)

    def test(self):
        self.clean = True
        if self.phase == 'candidate' or CARD == 'D00':
            self.regression('--quick')
        if CARD == 'D01' and self.n == 3:
            self.regression('--ui')
        self.probe('run')

    def cleanup(self):
        if self.clean:
            self.clean = False
            self.probe('restore')

    def bl(self):
        self.mode = 'transition'
        self.run('soft', CTL, '--yes', 'boot-bootloader', limit=220)
        guard = self.run('slot', FB, '--check', limit=80)
        check('OK active=b' in guard and 'active=a' not in guard, 'fastboot slot mismatch')
        self.mode = 'guarded-bl-b'

    def execute(self):
        self.pre = self.production('pre')
        if CARD != 'D01':
            self.d00_return = CARD == 'D00'
            self.test()
            if CARD == 'D00':
                return
            self.identify('baseline-clean', self.uts, self.pre['BOOT_ID'])
            self.cleanup()
            check(self.production('after-baseline')['BOOT_ID'] == self.pre['BOOT_ID'], 'A rebooted')
        self.modules()
        check(identity() == ID, 'B01 changed')
        self.identify('handoff', self.uts, self.pre['BOOT_ID'])
        check(BUDGET * .85 - (time.monotonic()-START) > 480, 'insufficient time for another boot')
        self.transition = True
        self.bl()
        check(sha(Path(ID['IMG'])) == ID['IMG_SHA256'], 'image drift')
        self.mode = 'transition'
        self.run('ram', CTL, 'fb-boot', str(ROOT / ID['IMG']), limit=110)
        self.run('candidate-ssh', CTL, 'wait-ssh', '180', limit=180)
        _, bid, cmd = self.identify('candidate', ID['UTS'])
        check(bid not in SEEN, 'reused boot_id')
        SEEN.add(bid)
        self.phase, self.curr = 'candidate', bid
        declared = ID['CMDLINE'].split()
        check(cmd.split()[:len(declared)] == declared and cmd.split().count('crashkernel=640M') == 1, 'cmdline drift')
        self.upload()
        self.read('dt')
        first = self.sample(60)
        late = self.sample(180)
        check(first and late, 'boot log fault or missing /init')
        self.identify('before-probe', ID['UTS'], bid)
        self.test()

    def screen(self):
        # Fixture includes hostname and SSH diagnostics. Stage its E privately, publish only measurements.
        evidence = self.w / 'screen'
        status = self.run('blank', 'device/scripts/fixture-screen-teardown.sh', '--out', str(evidence),
                          env=dict(self.env, E=str(evidence)), limit=90)
        raw = evidence / 'restore/screen-teardown.txt'
        rb = raw.read_text().splitlines()
        states = [x for x in rb if re.fullmatch(r'(?:drm_dpms=(?:On|Off)|bl_power=[0-9]+)',x)]
        log(self.trace, 'screen\t'+sha(raw))
        (self.e / 'screen.txt').write_text('\n'.join(states)+'\n')
        check('screen_teardown=PASS' in status.splitlines() and ('drm_dpms=Off' in states or 'bl_power=4' in states),
              'no off readback')

    def restore(self, ok):
        global LAST_POST
        self.recovery = True
        if not self.pre:
            return  # no authorized transition, no guessed restart
        errors = []

        def attempt(fn):
            try:
                fn()
            except Exception as exc:
                log(self.trace, 'recovery-error\t' + reason(exc))
                errors.append(exc)

        if self.transition or self.d00_return:
            # If mode/target cannot be proved, do NOT try another cable/device/command.
            if self.mode == 'guarded-bl-b':
                # Expected BL only, after a successful check. Recheck before the ordinary reboot.
                self.from_bl()
            else:
                if self.transition and self.phase != 'candidate':
                    # Lost SSH at handoff: only a positively identified fresh candidate is recoverable.
                    _, bid, _ = self.identify('recover', ID['UTS'])
                    check(bid not in SEEN, 'ambiguous candidate identity')
                    self.phase, self.curr = 'candidate', bid
                expect = ID['UTS'] if self.phase == 'candidate' else self.uts
                self.identify('guard', expect, self.curr)
                attempt(self.cleanup)
                self.identify('after-clean', expect, self.curr)
                attempt(self.drop)
                if CARD == 'D07' and ok and not errors:
                    self.bl()
                    self.from_bl()
                else:
                    self.mode = 'returning'
                    attempt(lambda: self.ssh('reboot', 'sync && systemctl reboot', limit=25))
            # systemctl may return while the OLD sshd still accepts connections. No second reboot.
            until = time.monotonic() + 180
            while time.monotonic() < until:
                self.run('return-ssh', CTL, 'wait-ssh', '180', limit=until-time.monotonic())
                seen = self.ssh('return-id', 'cat /proc/sys/kernel/random/boot_id',
                                limit=min(12, until-time.monotonic()), accept=(0,255)).strip()
                if re.fullmatch(BOOT_RE, seen) and seen != self.curr:
                    break
                time.sleep(2)
            else:
                raise Stop('no fresh return in 180s', 124)
            post = self.production('post', rebooted=True)
            LAST_POST = post['BOOT_ID']
            attempt(self.screen)
            if CARD == 'D00' and ok and not errors:
                dump(E / 'window-baseline.tsv', self.pre)
                (W / 'target.sha256').write_text(hashlib.sha256(SER.encode()).hexdigest()+'\n')
        elif self.clean or self.mode == 'production':
            self.identify('no-boot', self.uts, self.pre['BOOT_ID'])
            attempt(self.cleanup)
            self.identify('no-boot-readback', self.uts, self.pre['BOOT_ID'])
            attempt(self.screen)
        if errors:
            raise errors[0]

    def from_bl(self):
        check(self.mode == 'guarded-bl-b' and 'OK active=b' in self.run('return-slot', FB, '--check', limit=80),
              'unknown bootloader slot')
        self.mode = 'returning'
        self.run('bl-return', 'bash', '-c', '. device/scripts/lib-fastboot.sh; fbx reboot', limit=40)

    def window(self):
        primary = restore = 0
        try:
            self.execute()
        except Exception as exc:
            primary = getattr(exc, 'rc', 70)
            log(self.trace, f'error\t{primary}\t{reason(exc)}')
        finally:
            # EXIT trap: a cleanup error can never turn a failed trial green or mask its status.
            for sig in SIGNALS:
                signal.signal(sig, signal.SIG_IGN)
            try:
                self.restore(primary == 0)
            except Exception as exc:
                restore = getattr(exc, 'rc', 70)
                log(self.trace, f'restore-error\t{restore}\t{reason(exc)}')
            finally:
                for sig in SIGNALS:
                    signal.signal(sig, trap)
                log(self.trace, f'exit\t{primary}\trestore\t{restore}\tlast-mode\t{self.mode}')
        return primary or restore


os.umask(0o077)
try:
    check(re.fullmatch('[A-Za-z0-9][A-Za-z0-9_-]{0,63}', RUN) and re.fullmatch('D0[0-9]', CARD)
          and ENV.get('TASK') == CARD and re.fullmatch(r'root@[A-Za-z0-9][A-Za-z0-9.-]*', TAB)
          and SER and all(ENV[k] == str(p) and p.resolve() == p for k,p in [('A',A),('O',O),('E',E),('W',W)])
          and Path(sys.argv[1]).resolve() == O / 'H09/window.sh' and PROBE.resolve() == PROBE, 'bad invocation')
    for key in ('FB_ALLOW_ACTIVE_A','FB','FB_BIN','_SB_FB_BIN','_SB_REBOOT_CMD','DEVICE_CTL','SOFT_BL_LOADED',
                'SSH_OPTS','DEVICE_CTL_GEOM','GTK4_ROW_PROBE','DEPLOY_ANY_UTS','BASH_ENV','ENV','TABLET',
                'TOPBAR_TOL','A11Y_MIN_ACTIONS','SHOT_MIN_BYTES','FIXTURE_DRY_RUN','DEVICE_CTL_PX_PNG','UI_ROW'):
        ENV.pop(key, None)
    BUDGET = plan()
    FDS = lease(BUDGET)
    REVIEWED = approved()
    ID = identity()
    MODULES, MOD_SIZE = manifest(ID)
    LAST_POST = None
    BASELINE = None
    SEEN = set()
    if CARD != 'D00':
        ref = A / 'D00/window-baseline.tsv'
        anchored('D00', ref)
        BASELINE = tsv(ref.read_text(), {'BOOT_ID','UTS','BOOT_SHA','GRUB_SHA','FAILED','SLOT','ROOT'})
        check((O / 'D00/target.sha256').read_text().strip() == hashlib.sha256(SER.encode()).hexdigest(), 'D00 target')
        SEEN.add(BASELINE['BOOT_ID'])
    for sig in SIGNALS:
        signal.signal(sig, trap)
    for number in range(1, 4 if CARD == 'D01' else 2):
        status = Round(number).window()
        if status:
            raise Stop('critical: inspect round events and lease status', status)
except Exception as error:
    print('H09:', reason(error), file=sys.stderr)
    sys.exit(getattr(error, 'rc', 70))
PY
