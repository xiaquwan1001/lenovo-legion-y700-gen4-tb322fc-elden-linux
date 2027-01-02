"""H09 sandbox adapters. Never run an SSH string or connect to a service."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import secrets

HERE = Path('/in/aux')
ROOT = Path('/tmp') / ('units-' + Path.cwd().name)
WINDOW = ROOT / 'etc/elden-vk218-window'
TRACE = ROOT / 'etc/elden-dpu-trace'
RUN = ROOT / 'run/elden-dpu-trace'
HAPTIC = ROOT / 'usr/local/bin/elden-hapticd'
PAYLOAD = 'on-device.sh service boot-stage.sh elden-dpu-trace.service runtime identity.py provision ready condition trace.sh hapticd d02-aux.sh'.split()
HOOKS = [
    ('aux-nofile', 65, 0, 0), ('aux-put', 11, 0, 0), ('aux-put-time', 124, 0, 0),
    ('aux-damaged', 74, 0, 0), ('aux-seal', 65, 1, 1), ('aux-lost', 76, 1, 1),
    ('aux-trace', 76, 1, 1), ('aux-first', 76, 1, 1), ('aux-runtime', 73, 1, 1), ('aux-both', 73, 1, 1),
    ('aux-foreign', 78, 1, 1), ('aux-surface', 65, 1, 1), ('aux-keyboard', 124, 1, 1),
    ('aux-close', 124, 1, 0),
]
# expected recover rc, ordinary reboots, unstage calls, blank calls
RECOVERY = {'ok': (0, 1, 1, 1), 'holder': (65, 0, 0, 0), 'offline': (1, 0, 0, 0),
            'boot': (65, 0, 0, 0), 'seal': (65, 0, 0, 0), 'lock': (75, 0, 0, 0),
            'grub': (65, 1, 0, 0), 'failed': (65, 1, 1, 0), 'blank': (65, 1, 1, 1),
            'late': (65, 0, 0, 0), 'missing': (65, 0, 0, 0), 'script': (65, 0, 0, 0)}
# The original 12 drop the brightness response. New keys name the lost step.
PASS = (0, 1, 1, 1)
STOP = (65, 0, 0, 0)
BUSY = (75, 0, 0, 0)
RECOVERY.update({
    'render-ok': PASS, 'render-empty': STOP, 'render-active': STOP, 'render-lock': BUSY, 'render-race': STOP,
    'touch-ok': PASS, 'touch-missing': STOP, 'touch-bad': STOP, 'touch-close': BUSY, 'touch-pending': STOP,
    'dpms-ok': PASS, 'dpms-stop': STOP, 'dpms-missing': STOP, 'dpms-readback': STOP,
    'dpms-operator': STOP, 'dpms-lock': BUSY,
})
RECOVER = [('resume-' + k, 255, 1, 0) for k in RECOVERY]


def real(case):
    return case == 'ok' or case.startswith(('aux-', 'resume-', 'seat-', 'wire-'))


def write(path, text, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(mode)
    return path


STUB = r'''#!/bin/sh
set -eu
case "${0##*/}" in
id) [ "$*" = -u ]; echo 0 ;;
stat) case "$2" in
    %u|%u:*) fmt=$(printf '%s' "$2" | sed 's/%u/0/g;s/%g/0/g'); exec /usr/bin/stat "$1" "$fmt" "$3" ;;
    *) exec /usr/bin/stat "$@" ;; esac ;;
uname) echo "$UTS" ;;
qbootctl) echo 'Active slot: _b' ;;
systemd-analyze) [ "$1" = verify ] ;;
systemctl) case "$*" in
    *LoadState*) echo not-found ;; *FragmentPath*) echo "$ROOT/usr/lib/systemd/system/elden-hapticd.service" ;;
    *elden-dpu-trace.service*) echo ActiveState=inactive; echo Result=success ;;
    is-enabled*) echo enabled ;; *MainPID*) echo 222 ;; *SubState*) echo auto-restart ;; *ExecMainStatus*) echo 203 ;;
    '--no-block restart elden-hapticd') test ! -e "$ROOT/usr/local/bin/elden-hapticd"; touch "$ROOT/restarted" ;;
    *' User '*) echo fastrpc ;; *NRestarts*) echo 0 ;; is-active*) echo active ;; *DropInPaths*|daemon-reload) : ;; *) exit 63 ;; esac ;;
ps) echo hexagonrpcd-pat; if [ -x "$ROOT/usr/local/bin/elden-hapticd" ]; then echo elden-hapticd; fi ;;
journalctl) echo 'sensorspd: ADSP access ready after 2s'; echo 'bt-provision: missing clear; manufacturer address matched; powered'
    if [ "$PHASE" = candidate ] && { [ "$CASE" = aux-runtime ] || [ "$CASE" = aux-both ] || [ "$CASE" = aux-first ]; }; then echo 'Permission denied'; fi ;;
btmgmt) echo 'missing options: ' ;;
bluetoothctl) if [ "$PHASE" = candidate ]; then a=00:01:02:03:04:05; else a=04:11:12:13:14:15; fi
    echo "Controller $a"; echo ' Powered: yes' ;;
*) exit 63 ;;
esac
'''


def install(directory, case):
    paths = []
    for name in PAYLOAD:
        path = directory / name
        if not real(case):
            write(path, 'fixture ' + name)
        elif name == 'identity.py':
            write(path, "import sys\nwith open(sys.argv[1], 'x') as f: f.write('Fixture01\\n00:01:02:03:04:05\\n')\n")
        elif name in ('on-device.sh', 'boot-stage.sh', 'runtime', 'd02-aux.sh'):
            # Only redirect absolute hardware/service roots. Preserve the checks,
            # including hardlinks, real file modes and original script hashes.
            data = (HERE / name).read_text()
            data = re.sub(r'(?<![\w/])/(?=(?:etc|proc|sys|var|run|usr)/|dev/fastrpc-adsp)', str(ROOT) + '/', data)
            write(path, data)
        else:
            shutil.copyfile(HERE / name, path)
        if not (name == 'provision' and case == 'aux-nofile'):
            paths.append(path)
    if real(case):
        for name in ('usr/local/sbin/elden-sensorspd-start', 'etc/systemd/system/elden-sensorspd.service',
                     'usr/lib/systemd/system/elden-hapticd.service', 'usr/local/libexec/elden/elden-hapticd.pre',
                     'etc/conf.d/elden-hapticd'):
            path = ROOT / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(HERE / path.name, path)
        for name in ('etc/systemd/system/multi-user.target.wants', 'usr/local/bin', 'proc/222',
                     'sys/kernel/tracing/instances', 'var/lib/bluetooth'):
            (ROOT / name).mkdir(parents=True, exist_ok=True)
        HAPTIC.parent.chmod(0o755)
        (ROOT / 'var/lib/bluetooth').chmod(0o700)
        (ROOT / 'proc/222/exe').symlink_to(HAPTIC)
        for n, cpus in ((0, '0 1 2 3 4 5'), (6, '6 7')):
            cpu = ROOT / f'sys/devices/system/cpu/cpufreq/policy{n}'
            write(cpu / 'related_cpus', cpus + '\n')
            write(cpu / 'scaling_driver', 'scmi\n')
        write(ROOT / 'run/elden-haptic/leds/vibrator/activate', '0\n')
        write(ROOT / 'dev/fastrpc-adsp', '')
        write(ROOT / 'sys/kernel/tracing/kprobe_events', '')
        write(ROOT / 'proc/cmdline', 'androidboot.serialno=Fixture01\n')
        stub = write(ROOT / 'bin/stub', STUB, 0o700)
        for name in 'id stat uname qbootctl systemd-analyze systemctl ps journalctl btmgmt bluetoothctl'.split():
            (stub.parent / name).symlink_to('stub')
    return paths


def operator(case, argv, state, reply, boot):
    op, tmp, current, pin = argv
    assert state['mode'] == 'candidate' and tmp == state['dpms'] and boot == current
    if op == 'keyboard':
        w = Path(os.environ['W'])
        assert pin == hashlib.sha256((w / 'touch.log').read_bytes()).hexdigest()
        assert (w / 'touch.sha256').read_text() == pin + '\n' and (w / 'touch.rc').read_text() == '0\n'
    else:
        assert pin == '-'
    if Path('/in/suite').read_text().strip() == 'wire':
        import runpy
        runpy.run_path(str(HERE / 'test-daily-d02-wire.py'))['operator'](case, argv, state, reply)
    if Path('/in/suite').read_text().strip() == 'seat':
        import runpy
        runpy.run_path(str(HERE / 'test-daily-d02-seat.py'))['handoff'](case, argv, state, reply)
    if op == 'surface':
        assert state['lit'] and not state.get('touched')
        state['surface'] = True
        if case == 'aux-surface':
            reply('OFFLINE_ONLY wrong-boot')
        data = 'blank-unlocked portrait idle-inhibited'
    elif op == 'keyboard':
        assert state['surface'] and state['touched'] and not state.get('started')
        assert (Path(os.environ['E']) / 'touch.tsv').is_file()
        if case in ('aux-keyboard', 'aux-close'):
            reply(code=124)
        state['surface'] = False
        data = 'gestures-ended osk-shown echo cleared hidden surface-closed idle-restored'
    else:
        assert op == 'close' and state['surface']
        if case in ('aux-close', 'resume-touch-close'):
            reply(code=75)
        state['surface'] = False
        data = 'surface-closed idle-restored'
    reply(f'OFFLINE_ONLY {tmp} {boot} {pin} {data}')


def device(case, argv, state, reply, uts, boot):
    assert Path.cwd().parent == Path('/work') and Path('/mock/dev-lease').is_file()
    assert real(case) and os.environ['BOOT_ID'] == boot and os.environ['UTS'] == uts
    assert os.environ['DEVICE_LOCK_HELD'] == '1'
    action = 'health' if state['mode'] == 'candidate' else 'unstage' if state.get('aux') else 'stage'
    if argv[0] == 'ssh' and 'mktemp' in argv[1]:
        assert os.environ['S_TIMEOUT'] == '5'
        assert argv[1] == (f'test "$(uname -r)" = {uts} && test "$(cat /proc/sys/kernel/random/boot_id)" = {boot}'
                           ' && mktemp -d /tmp/daily-aux.XXXXXXXXXX')
        state['action'] = action
        state['aux'] = '/tmp/daily-aux.' + secrets.token_hex(5)
        Path(state['aux']).mkdir(mode=0o700)
        reply(state['aux'])
    tmp = Path(state['aux'])
    action = state['action']
    packet = tmp / 'pack'
    if argv[0] == 'put':
        assert argv[2:] == [str(packet), '--mode', '600'] and not packet.exists()
        assert Path(argv[1]) == Path(os.environ['W']) / (action + '.pack')
        assert Path(argv[1]).read_text().count('base64 -d >') == {'stage': 12, 'health': 4, 'unstage': 11}[action]
        shutil.copyfile(argv[1], packet)
        packet.chmod(0o600)
        if action == 'stage' and case in ('aux-put', 'aux-put-time'):
            packet.rename(tmp / 'pack.dctl-new')
            reply(code=11 if case == 'aux-put' else 124)
        reply()
    cmd = argv[1]
    assert argv[0] == 'ssh' and cmd.startswith(f'cd {tmp} && ')
    if 'flock -n .' in cmd:
        files = 'pack pack.dctl-new apply runtime seal service hapticd provision ready condition identity boot-stage.sh elden-dpu-trace.service trace.sh'
        assert cmd == f"cd {tmp} && flock -n . sh -c 'rm -f -- {files} && rmdir {tmp} && test ! -e {tmp}'"
        assert os.environ['S_TIMEOUT'] == '5'
        if case == 'aux-both' and action == 'health':
            reply(code=75)
        fd = os.open(tmp, os.O_RDONLY)
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        for name in files.split():
            (tmp / name).unlink(missing_ok=True)
        tmp.rmdir()
        reply()
    if 'cmp -s seal' in cmd:
        assert cmd == f'cd {tmp} && cmp -s seal /run/elden-dpu-trace/seal && cat /run/elden-dpu-trace/trace'
        assert (tmp / 'seal').read_bytes() == (RUN / 'seal').read_bytes() and os.environ['S_TIMEOUT'] == '8'
        reply((RUN / 'trace').read_text().rstrip())
    digest = hashlib.sha256(packet.read_bytes()).hexdigest()
    assert os.environ['S_TIMEOUT'] == '45'
    assert cmd == f"cd {tmp} && test \"$(sha256sum pack)\" = '{digest}  pack' && sh ./pack {action} {boot} {uts} 1"
    write(ROOT / 'proc/sys/kernel/random/boot_id', boot + '\n')
    if action == 'stage' and case == 'aux-damaged':
        reply(code=74)  # no bound completion; never auto-unstage
    if action == 'health':
        assert (TRACE / 'armed').exists() and HAPTIC.samefile(WINDOW / 'hapticd')
        (TRACE / 'armed').unlink()
        RUN.mkdir()
        shutil.copyfile(TRACE / 'seal', RUN / 'seal')
        loss = int(case in ('aux-lost', 'aux-first'))
        write(RUN / 'trace', f'# arm=boot boot={boot} uts={uts}\ndpu_enc_trigger_flush:\n# lost={loss}\n# cleanup=0 final=1\n')
        if case == 'aux-trace':
            (RUN / 'seal').write_text('wrong')
        if case == 'aux-seal':
            (WINDOW / 'seal').write_text('wrong')
    if action == 'unstage':
        if case == 'aux-foreign':
            HAPTIC.unlink()
            shutil.copyfile(WINDOW / 'hapticd', HAPTIC)
        if RUN.exists():
            shutil.rmtree(RUN)  # tmpfs reset on production boot
    run = sp.run(['sh', './pack', action, boot, uts, '1'], cwd=tmp, stdin=sp.DEVNULL,
                 env=dict(ROOT=str(ROOT), PATH=str(ROOT / 'bin') + ':/usr/bin', PHASE=os.environ['PHASE'],
                          CASE=case, UTS=uts), text=True, stdout=sp.PIPE, timeout=8)
    reply(run.stdout.removesuffix('\n'), run.returncode)


def verify(key, env, calls, events, must):
    w = Path(env['W']) / 'round-1'
    actions = [a[0] for t, a in calls if t == 'hooks']
    puts = [a for _, a in calls if a[0] == 'put' and '/tmp/daily-aux.' in a[2]]
    if key.startswith('wire-'):
        import runpy
        runpy.run_path(str(HERE / 'test-daily-d02-wire.py'))['verify'](key, env, calls, events, must)
        return
    if key.startswith('seat-'):
        import runpy
        runpy.run_path(str(HERE / 'test-daily-d02-seat.py'))['verify'](key, env, calls, events, must)
        return
    n = 1 if key == 'aux-damaged' else 2 if key in ('aux-put', 'aux-put-time', 'aux-close') or key.startswith('resume-') else 3
    must(len(puts) == n and len(set(a[2] for a in puts)) == n, 'single-packet')
    must(not any((w / phase / (op + '.pack')).exists() for phase, op in
                 [('baseline','stage'), ('baseline','unstage'), ('candidate','health')]) and not list(w.glob('*/private-addr')), 'private-cleanup')
    must((w / 'hook.pending').exists() == (key == 'aux-damaged'), 'pending-boundary')
    if key in ('aux-put', 'aux-put-time', 'aux-damaged'):
        must('health' not in actions, 'stage-stopped')
    elif key in ('aux-seal', 'aux-trace', 'aux-runtime', 'aux-both', 'aux-lost', 'aux-first'):
        must(not any(t == 'device-regression.sh' for t, _ in calls), 'health-stopped')
    if key == 'aux-seal':
        must('exit\t65\trestore\t65' in events and WINDOW.exists(), 'foreign-seal-preserved')
    if key == 'aux-first':
        must('runtime_rc' not in (w / 'candidate/health.out').read_text() and
             (w / 'candidate/health.status').read_text() == '76\t0\n', 'trace-before-runtime')
    if key == 'aux-both':
        must((w / 'candidate/health.status').read_text() == '73\t75\n', 'preserve-hook-error')
    if key == 'aux-foreign':
        must(HAPTIC.exists() and not HAPTIC.samefile(WINDOW / 'hapticd'), 'foreign-haptic-preserved')
    if key in ('ok', 'aux-keyboard', 'aux-close', 'aux-surface'):
        ops = [a[0] for t, a in calls if t == 'operator']
        must(ops == ['surface'] + ['keyboard'] * (key != 'aux-surface') + ['close'] * (key != 'ok'), 'surface-order')
        must(any(' capture ' in a[-1] for _, a in calls) == (key == 'ok'), 'keyboard-before-dpms')
        if key == 'aux-close':
            must('exit\t124\trestore\t75' in events, 'surface-quarantine')
    if not key.startswith('resume-') and key not in ('aux-foreign', 'aux-seal', 'aux-close'):
        must(not any(path.exists() for path in (TRACE, WINDOW, HAPTIC)), 'units-absent')
    if key == 'ok':
        must((ROOT / 'restarted').is_file() and (w / 'candidate/trace.gz').stat().st_size, 'runtime-real')


def recover(key, env, window, events, must):
    fault = key.removeprefix('resume-')
    expected, reboots, unstages, blanks = RECOVERY[fault]
    path = Path('state.json')
    state = json.loads(path.read_text())
    w = Path(env['W'])
    rd = w / 'round-1'
    assert state['mode'] == 'unknown' and 'exit\t255\trestore\t1\tlast-mode\tunknown' in events
    tmp = Path(state['dpms'])
    wd = rd / 'candidate'
    e = Path(env['E']) / 'round-1'
    stage = state['lost'] if state['lost'] != 'capture' else 'dpms'
    steps = {'render': ('render/capture.rc', 'render.receipt', 'renderer.txt'),
             'brightness': ('brightness.rc', 'brightness.log', 'brightness.tsv'),
             'touch': ('touch.rc', 'touch.log', 'touch.tsv'), 'dpms': ('capture.rc', 'receipt', 'dpms.tsv')}
    lost_rc, lost_reply, _ = steps[stage]
    def verdicts():
        return {name: (e / 'candidate' / name).read_bytes() for _, _, name in steps.values()
                if (e / 'candidate' / name).exists()}
    prior = verdicts()
    must(list(prior) == [row[2] for row in list(steps.values())[:list(steps).index(stage)]], 'no-lost-result')
    must((rd / 'interrupted.json').is_file(), 'handoff-record')
    if fault == 'render-empty':
        (tmp / 'render.done').write_bytes(b'')
    elif fault == 'render-active':
        (tmp / 'render.active').touch()
    elif fault == 'touch-bad':
        (tmp / 'touch.done').write_bytes(b'0\n143\n')
    elif fault == 'touch-missing':
        (tmp / 'touch.done').unlink()
    elif fault == 'touch-pending':
        (wd / 'surface.pending').unlink()
    elif fault == 'dpms-operator':
        (wd / 'operator.log').write_text('wrong round\n')
    elif fault == 'dpms-stop':
        assert (tmp / 'calls').read_text() == 'true\n' and (tmp / 'dpms/probe.rc').read_text() == '137\n'
        assert 'SCREEN_TEARDOWN=' not in (tmp / 'dpms/probe.log').read_text()
    elif fault == 'dpms-missing':
        (tmp / 'dpms.done').unlink()
    if fault != 'offline':
        state.update(mode='candidate', seq=4 if fault == 'boot' else 2)
        path.write_text(json.dumps(state))
    if fault == 'holder':
        (w / 'critical.id').write_text('wrong')
    elif fault == 'seal':
        (rd / 'seal').write_text('wrong')
    elif fault == 'missing':
        (rd / 'candidate/remote').unlink()
    elif fault == 'script':
        (w / 'd02-dpms-window.sh').write_text('exit 0')
    elif fault == 'late':
        record = rd / 'interrupted.json'
        data = json.loads(record.read_text())
        data['start'] -= 2701
        record.write_text(json.dumps(data))
    elif fault.endswith('lock'):
        fd = os.open(state['dpms'], os.O_RDONLY)
        fcntl.flock(fd, fcntl.LOCK_EX)
    calls = Path('/out/argv.jsonl')
    offset = calls.stat().st_size
    run = sp.run(['dev-lease', 'run', 'elden:' + env['RUN'] + '-D02-recover', '-s', env['SER'], '--mode', 'recover',
                  '--ttl', '100m', '--', 'bash', str(window), 'D02'], env=dict(env, D02_RECOVER='offline-only'),
                 stdin=sp.DEVNULL, capture_output=True, text=True, timeout=45)
    if fault.endswith('lock'):
        os.close(fd)
    info = json.loads(sp.check_output(['dev-lease', 'status', '-s', env['SER'], '--json'], env=env))
    rows = [json.loads(line) for line in calls.read_bytes()[offset:].splitlines()]
    argv = [row['argv'] for row in rows]
    if run.returncode != expected:
        print(key, 'recover', run.returncode, run.stderr, flush=True)
    must(run.returncode == expected, 'recover-rc')
    must(info['free'] == int(not expected) and [r['state'] for r in info['leases']] == ['recovery'] * bool(expected), 'recover-release')
    before = fault in ('late', 'holder', 'seal', 'missing', 'script', 'touch-pending', 'dpms-operator')
    must(not argv if before else argv[:1] == [['who']], 'recover-first')
    must(not any(a[0] in ('fb-boot', '--yes', 'run', 'stage', 'health', 'get', 'keyboard', 'surface') or
                 re.search(r'\b(flash|erase|format|set[-_]active|slot-switch|dd|kexec|edl)\b',' '.join(a))
                 for a in argv), 'never-retry')
    reboot = argv.count(['ssh', 'sync && systemctl reboot'])
    unstage = argv.count(['unstage'])
    blank = sum(r['tool'] == 'fixture-screen-teardown.sh' for r in rows)
    must((reboot, unstage, blank) == (reboots, unstages, blanks), 'recover-order')
    cleanup = not before and fault not in ('offline', 'boot', 'render-race')
    close = [r['argv'][0] for r in rows if r['tool'] == 'operator']
    must(argv.count(['restore']) == int(cleanup), 'recover-cleanup')
    must(close == ['close'] * (cleanup and stage == 'touch'), 'recover-close')
    guard = [a for a in argv if str(tmp) in ' '.join(a) and a[0] != 'close']
    must(len(guard) == int(cleanup and fault != 'touch-close') and all(
        a[0] == 'ssh' and 'guard.sh restore ' in a[1] and a[1].endswith(' ' + stage) for a in guard), 'restore-only')
    must((e / 'events.tsv').read_text() == events and verdicts() == prior, 'original-result')
    must((wd / lost_rc).read_bytes() == b'255\n' and not (wd / lost_reply).stat().st_size, 'lost-receipt')
    if stage == 'touch' and cleanup:
        must((wd / 'surface.pending').exists() == (fault == 'touch-close'), 'close-required')
    if reboots:
        power = 'Off 4' if stage == 'dpms' else 'On 0'
        must((wd / 'restore.log').read_text() ==
             f'restore=card1-DSI-1 aw99706-backlight {power} renderD129 913 913\nremoved\n', 'recovered-display')
        must(not tmp.exists() and argv.index(['restore']) < argv.index(['ssh', 'sync && systemctl reboot']), 'removed-first')
    else:
        must(tmp.exists(), 'preserve-uncertain')
    if not expected:
        must(not any(p.exists() for p in (WINDOW, TRACE, HAPTIC)), 'recovered-cleanup')
        must((e / 'recovery.tsv').read_text().endswith('recovered\toriginal-rc\t255\tlast-mode\tproduction\n'), 'returned')
    print(key, 'recover', run.returncode, 'reboot', reboot, 'unstage', unstage, 'blank', blank, 'free', info['free'],
          'lost', stage, 'close', len(close), 'guard', len(guard), flush=True)
