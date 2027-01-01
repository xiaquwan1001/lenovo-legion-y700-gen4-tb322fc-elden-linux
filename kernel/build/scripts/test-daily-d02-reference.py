"""Control only: run the pinned, card/round-only D01 port, not a new launcher."""
import hashlib
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess as sp
import sys
import time
import secrets

HERE = Path('/in/aux')
ROOT = Path('/work')
F = os.environ
SER = 'Fixture01'
PROD = '7.4.0-fixture-g0c176e8fd5eb'
KERNEL = '7.4.0-debug-vk218-suspend-rustbinder-g5cedc06ef711'
FILES = 'apply runtime seal service hapticd provision ready condition identity boot-stage.sh elden-dpu-trace.service trace.sh'.split()


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def stub():
    # Only fixed commands are recognized. In particular, never interpret the
    # reference's rm -rf, trace reader, shell pipelines or unit manager string.
    assert F['DEVICE_LOCK_HELD'] == '1' and F['DEV_LEASE_MODE'] == 'critical' and F['DEV_LEASE_SERIAL'] == SER
    op, *args = sys.argv[2:]
    w = Path(F['W'])
    phase, case = F['STEP'], F['CASE']
    if case == 'deadline':
        state_file = w / 'state.json'
        state = json.loads(state_file.read_text()) if state_file.exists() else {'mode': 'production'}
        def reply(text='', code=0):
            state_file.write_text(json.dumps(state))
            if text:
                print(text)
            raise SystemExit(code)
        if op == 'put':
            assert args[1] == state['aux'] + '/pack'
            shutil.copyfile(args[0], args[1] + '.dctl-new')
            write(w / 'put-start', str(time.monotonic()))
            time.sleep(40)  # real GNU timeout, not an injected 124
            return 99
        aux['device']('ok', [op, *args], state, reply, PROD, F['BOOT_ID'])
    path = w / (phase + '.tmp')
    if op == 'ssh' and args == ['uname -r; cat /proc/sys/kernel/random/boot_id']:
        print(F['UTS'], F['BOOT_ID'], sep='\n')
        return 0
    if op == 'ssh' and args == ['mktemp -d /tmp/daily-aux.XXXXXXXXXX']:
        tmp = Path('/tmp/daily-aux.' + secrets.token_hex(5))
        tmp.mkdir(mode=0o700)
        path.write_text(str(tmp))
        print(tmp)
        return 0
    tmp = Path(path.read_text())
    assert tmp.parent == Path('/tmp') and tmp.name.startswith('daily-aux.')
    if op == 'put':
        src, dst, flag, mode = args
        assert (flag, mode) == ('--mode', '600') and Path(dst).parent == tmp and Path(dst).name in FILES
        assert not Path(dst).exists() and Path(src).resolve().is_relative_to(Path.cwd())
        shutil.copyfile(src, dst)
        Path(dst).chmod(0o600)
        with (w / (phase + '.puts')).open('a') as f:
            print(Path(dst).name, file=f)
        return 0
    if op == 'trace':
        assert phase == 'health'
        command, seconds = args
        if seconds == '30':
            assert f'cmp -s {tmp}/seal /run/elden-dpu-trace/seal' in command
            assert (tmp / 'seal').read_bytes() == (ROOT_FS / 'etc/elden-dpu-trace/seal').read_bytes()
            print(f"# arm=boot boot={F['BOOT_ID']} uts={F['UTS']}\n# lost={int(case != 'normal')}\n# cleanup=0 final=1\ndpu_enc_trigger_flush:")
        elif seconds == '15':
            assert command.startswith('systemctl show ')
            print('Result=success\nActiveState=inactive')
        else:
            assert seconds == '10' and command.startswith('cd /sys/kernel/tracing ')
        return 0
    assert op == 'ssh'
    if args == [f'rm -rf -- {tmp} && test ! -e {tmp}']:
        for name in FILES:
            (tmp / name).unlink(missing_ok=True)
        tmp.rmdir()
        return 0
    argv = ['apply', phase, F['BOOT_ID'], F['UTS'], '1']
    if args == [f"sh {tmp}/boot-stage.sh " + ('stage' if phase == 'stage' else 'drop')]:
        assert phase != 'health'
        argv = ['boot-stage.sh', 'stage' if phase == 'stage' else 'drop']
    else:
        assert args == [f"sh {tmp}/" + ' '.join(argv)]
    env = dict(ROOT=str(ROOT_FS), PATH=str(ROOT_FS / 'bin') + ':/usr/bin', PHASE=F['PHASE'],
               CASE='aux-runtime' if case == 'double' else 'ok', UTS=F['UTS'])
    return sp.run(['sh', *argv], cwd=tmp, env=env, stdin=sp.DEVNULL, timeout=8).returncode


def sequence():
    work = Path(F['O']) / 'D02'
    rd = work / 'round-1'
    rd.mkdir()
    result = []
    for i, step in enumerate(('stage', 'health', 'unstage'), 1):
        phase = 'candidate' if step == 'health' else 'baseline'
        w = rd / phase
        e = rd / ('report-' + phase)
        w.mkdir(exist_ok=True)
        e.mkdir(exist_ok=True)
        boot = f'00000000-0000-4000-8000-{i:012d}'
        write(ROOT_FS / 'proc/sys/kernel/random/boot_id', boot + '\n')
        env = dict(F, W=str(w), E=str(e), STEP=step, PHASE=phase, UTS=KERNEL if i == 2 else PROD, BOOT_ID=boot)
        result.append(sp.run(['bash', str(work / 'hooks.sh'), step], env=env, timeout=20).returncode)
        uploaded = (w / (step + '.puts')).read_text().splitlines()
        expected = FILES if i == 1 else ['apply', 'runtime', 'seal', 'identity'] if i == 2 else [f for f in FILES if f != 'hapticd']
        assert uploaded == expected and not Path((w / (step + '.tmp')).read_text()).exists()
        assert not (w / 'private-addr').exists()
    assert not any(p.exists() for p in (aux['WINDOW'], aux['TRACE'], aux['HAPTIC']))
    assert result == [0, {'normal': 0, 'trace': 76, 'double': 73}[F['CASE']], 0]
    print(F['CASE'], 'puts=12/4/11', 'rc=' + '/'.join(map(str, result)), flush=True)
    return result[1]


def main():
    for case in ('normal', 'trace', 'double', 'deadline'):
        root = ROOT / case
        root.mkdir()
        os.chdir(root)
        home = root / 'home'
        write(home / '.config/host-budget/devices.json', json.dumps({SER: dict(aliases=['no-hardware', 'root@mock.invalid'],
              lock='/tmp/elden-device-root_mock_invalid.lock')}))
        work = root / 'D02'
        work.mkdir()
        files = runpy.run_path(str(HERE / 'test-daily-d02-hooks.py'))['install'](work, 'ok')
        hooks = work / 'hooks.sh'
        shutil.copyfile(HERE / 'reference.sh', hooks)
        assert sha(hooks) == '551c1dca9d626c3f274f1110fcf47d18b57cbc4a8670a9833eae47aa9ec85299'
        files.append(hooks)
        for name, dest in [('runtime', 'kernel/build/scripts/check-elden-daily-runtime.sh'),
                           ('identity.py', 'kernel/wifi-bt/scripts/elden-bt-identity.py'),
                           ('hapticd', 'device/out/hapticd/elden-hapticd'), ('trace.sh', 'kernel/display/scripts/dpu-flush-trace.sh'),
                           ('provision', 'kernel/wifi-bt/scripts/elden-bt-provision.sh'),
                           ('ready', 'distro/packaging/elden-userland/extra/usr/local/sbin/elden-sensorspd-ready'),
                           ('condition', 'distro/packaging/elden-userland/extra/etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf')]:
            target = root / dest
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(work / name, target)
            files.append(target)
        if case == 'deadline':
            shutil.copyfile(HERE / 'd02-hooks.sh', hooks)
        write(work / 'inputs.sha256', ''.join(f'{sha(f)}  {f.relative_to(root)}\n' for f in files))
        write(root / 'device/scripts/device-ctl', '#!/bin/sh\nexec python3 -IB /in/mock.py ctl "$@"\n', 0o700)
        write(root / 'device/scripts/lib-ssh.sh', 'S() { python3 -IB /in/mock.py ctl trace "$@"; }\n')
        env = dict(F, HOME=str(home), TASK='D02', RUN='offline-fixture', SER=SER, O=str(root), CASE=case, ROUND='1', TAB='root@mock.invalid')
        command = ['python3', '-IB', '/in/mock.py', 'sequence']
        if case == 'deadline':
            w = work / 'round-1/baseline'
            e = root / 'e/D02/round-1/baseline'
            w.mkdir(parents=True)
            e.mkdir(parents=True)
            env.update(STEP='stage', W=str(w), A=str(root/'e'), E=str(e), UTS=PROD, PHASE='baseline',
                       D02_INPUTS_SHA256=sha(work/'inputs.sha256'), BOOT_ID='00000000-0000-4000-8000-000000000001')
            command = ['bash', str(hooks), 'stage']
        rc = sp.run(['dev-lease', 'run', 'elden:offline-fixture-D02', '-s', SER, '--mode', 'critical', '--ttl', '5m',
                     '--', *command], env=env, timeout=65).returncode
        info = json.loads(sp.check_output(['dev-lease', 'status', '-s', SER, '--json'], env=env))
        if case == 'deadline':
            elapsed = time.monotonic() - float((w / 'put-start').read_text())
            assert 23 < elapsed < 35 and (w / 'stage.status').read_text() == '124\t0\n'
            assert not any(p.exists() for p in (w/'stage.pack', w/'private-addr', Path((w/'stage.remote').read_text().strip()),
                                               w.parent/'hook.pending', ROOT_FS/'etc/elden-vk218-window'))
            print('deadline', f'{elapsed:.2f}s', 'rc', rc, 'post=0')
        assert rc == {'normal': 0, 'trace': 76, 'double': 73, 'deadline': 124}[case]
        assert [r['state'] for r in info['leases']] == ['recovery'] * bool(rc)
    print('reference=3/3 deadline=1/1 offline only')


if __name__ == '__main__':
    assert __debug__ and ROOT in (Path.cwd(), *Path.cwd().parents) and Path('/mock/dev-lease').exists()
    assert not any(Path(p).exists() for p in ('/dev/bus', '/run', '/home'))
    aux = runpy.run_path(str(HERE / 'test-daily-d02-hooks.py'))
    write, ROOT_FS = aux['write'], aux['ROOT']
    if len(sys.argv) == 1:
        main()
    else:
        sys.exit(sequence() if sys.argv[1] == 'sequence' else stub())
