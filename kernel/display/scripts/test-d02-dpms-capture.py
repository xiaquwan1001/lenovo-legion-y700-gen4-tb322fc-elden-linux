#!/usr/bin/env python3
"""Exercise the D02 device collector, real probe and host parser on isolated copies."""
from pathlib import Path
import runpy
import subprocess
import time

HERE = Path(__file__).resolve().parent
T = runpy.run_path(str(HERE / 'test-d02-dpms.py'))
F = T['FIXTURE']
BOOT = T['BOOT']
CAPTURE = (HERE / 'd02-dpms-capture.sh').read_text()
RING = r'''
dmesg() {
    [ "$*" = --color=never ] || return 97
    if [ "$side" = outer ] && [ -e calls ]; then n=$(awk 'END {print NR}' calls); fi
    echo "$side:$n" >> reads
    case "$CASE:$side:$n" in empty:inner:0) return 0 ;; esac
    echo '[    1.000000] old vblank timeout'
    echo
    echo '[    2.000000] ready'
    case "$CASE:$side:$n" in
        before-error:outer:0) return 7 ;;
        base-error:inner:0) return 8 ;;
        after-error:inner:40) return 9 ;;
        post-error:outer:41|on-rc:outer:3) return 10 ;;
        late-pll:outer:41|truncated:outer:41) echo '[  202.100000] DSI PLL lock failed' ;;
    esac
    return 0
}
'''
OUTER = r'''
pwd() { echo /tmp/d02-dpms.0123456789; }
stat() { echo 0:700; }
uname() { echo mock; }
qbootctl() {
    [ "$1" = -a ] || return 97
    if [ "$CASE" = slot-a ]; then echo 'Active slot: _a'; else echo 'Active slot: _b'; fi
    if [ "$CASE" = slot-error ]; then return 9; fi
    return 0
}
cat() {
    if [ "$CASE:$1" = truncated:dpms/after.raw ]; then
        # A prefix ending at a line boundary would be accepted without .part.
        head -n 3 dpms/after.raw
        return 6
    fi
    command cat "$@"
}
side=outer
n=0
'''
# The outer shell has its own counter, independent of the child's shell variables.
OUTER += RING
INNER = RING + r'''
side=inner
now=42
sleep() {
    now=$((now + $1))
    echo "$now 0" > proc/uptime
    case "$CASE:$n" in
        term-off:1|term-on:2) kill -TERM "$$" ;;
        hup-on:2) kill -HUP "$$" ;;
        parent-term:2|timeout:2)
            : > waiting
            turn=0
            while [ "$cancelled" = 0 ] && [ "$turn" -lt 100 ]; do
                /bin/sleep 0.02
                turn=$((turn + 1))
            done ;;
    esac
}
'''


def check(condition, *detail):
    if not condition:
        raise AssertionError(detail)


def run(case, status, sequence='', error='probe.rc', pairs=0, *, target=None):
    with F['sandbox'](case, ('mkdir', 'rm', 'mv', 'timeout', 'sh')) as (root, env):
        probe = F['STUBS'] + INNER + F['remap'](F['PROBE'].read_text())
        (root / F['PROBE'].name).write_text(probe)
        collector = F['remap'](CAPTURE)
        if case == 'timeout':
            collector = collector.replace('timeout -k 25 300 sh', 'timeout -k 25 1 sh')
        (root / 'capture.sh').write_text(OUTER + collector)
        args = target or ['mock', BOOT, 'card1-DSI-1', 'panel']
        bundle = root / 'dpms'
        if case == 'reused':
            bundle.mkdir()
            (bundle / 'probe.rc').write_text('untouched\n')
        cmd = ['/bin/sh', 'capture.sh', '--capture', *args]
        with subprocess.Popen(cmd, cwd=root, env=env, stdin=subprocess.DEVNULL,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True) as p:
            if case == 'parent-term':
                deadline = time.monotonic() + 3
                while not (root / 'waiting').exists() and time.monotonic() < deadline and p.poll() is None:
                    time.sleep(.01)
                p.terminate()
            stdout, stderr = p.communicate(timeout=8)
        # dash may diagnose the foreground sleep killed with the timeout group.
        check(p.returncode == status and not stdout and (not stderr or case == 'reused' or
              (case in ('parent-term', 'timeout') and stderr.strip() == 'Terminated')),
              case, p.returncode, stdout, stderr)
        calls = (root / 'calls').read_text().splitlines() if (root / 'calls').exists() else []
        check(calls == [{'F': 'false', 'T': 'true'}[s] for s in sequence], case, calls)
        if case == 'reused':
            check((bundle / 'probe.rc').read_text() == 'untouched\n', case)
            print(case, 'rc=65 previous output unchanged')
            return
        files = {f.name: f.read_text() for f in bundle.glob('*') if f.suffix in ('.log', '.rc')}
        log = files.get('probe.log', '')
        if calls:
            check('FINAL_DPMS=Off\nFINAL_BL_POWER=4\nSCREEN_TEARDOWN=PASS\n' in log, case, log)
        if case == 'normal':
            check((root / 'reads').read_text().splitlines() == ['outer:0', 'inner:0', 'inner:40', 'outer:41'],
                  case, 'unexpected snapshot order')
            check(len(list(bundle.iterdir())) == 4, case)
        if case == 'parent-term':
            check('probe.rc' not in files and 'after.log' not in files, case)
        if case == 'truncated':
            partial = (bundle / 'after.part').read_text().splitlines()[1:]
            check(partial == files['before.log'].splitlines()[1:] and 'after.log' not in files, case)
            check('PLL lock failed' in (bundle / 'after.raw').read_text(), case)
        if case in ('term-on', 'term-off', 'hup-on', 'timeout', 'on-rc', 'after-error', 'empty', 'base-error'):
            check(files.get('probe.rc') == f'{status}\n', case, files.get('probe.rc'))
        if case in ('post-error', 'on-rc'):
            check(' rc=10\n' in files['after.log'], case)
        if case == 'before-error':
            check(' rc=7\n' in files['before.log'] and not log, case)
        print(f'capture {case}: rc={p.returncode} calls={len(calls)}')
        T['consume'](case, bundle if bundle.exists() else root, error, pairs)


def main():
    full = 'TF' * 20 + 'T'
    run('normal', 0, full, '', 20)
    run('late-pll', 0, full, 'PLL review after.log:5', 20)
    run('reused', 65)
    run('slot-a', 65)
    run('slot-error', 65)
    run('wrong-boot', 65, target=['mock', '0' + BOOT[1:], 'card1-DSI-1', 'panel'])
    run('wrong-uts', 65, target=['other', BOOT, 'card1-DSI-1', 'panel'])
    run('wrong-dsi', 3, error='BASE_VBLANK', target=['mock', BOOT, 'card0-DSI-1', 'panel'])
    run('wrong-bl', 3, error='BASE_VBLANK', target=['mock', BOOT, 'card1-DSI-1', 'other'])
    run('check-off', 3, error='DPMS_BEFORE')
    for case in ('two-connected', 'two-lights', 'no-owner', 'active-on'):
        run(case, 3, error='BASE_VBLANK')
    run('before-error', 7)
    run('base-error', 8, error='BASE_VBLANK')
    run('empty', 4, error='BASE_VBLANK')
    run('after-error', 9, full, 'AFTER_VBLANK', 20)
    run('post-error', 10, full, 'insufficient snapshot', 20)
    run('truncated', 74, full, 'after.log: No such file', 20)
    run('on-rc', 17, 'TFT', 'CYCLE_1_ON_RC=17', 1)
    run('term-off', 143, 'TT', 'CYCLE_1_ON')
    run('term-on', 143, 'TFT', 'CYCLE_2_OFF', 1)
    run('hup-on', 129, 'TFT', 'CYCLE_2_OFF', 1)
    run('parent-term', 143, 'TFT')
    run('timeout', 124, 'TFT', 'CYCLE_2_OFF', 1)


if __name__ == '__main__':
    main()
