#!/usr/bin/env python3
"""仓根离线回归。只在私有临时目录运行改写了绝对路径的副本。"""
import argparse
from contextlib import contextmanager
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import tempfile

PROBE = Path(__file__).with_name('g1-22-dpms-test.sh')
OLD = '85c53451297fdee3afbf155bababcf8839ea3b0b'
STUBS = r'''
uname() { echo mock; }
pidof() { return 1; }  # legacy only
ps() {
    case "$*" in
        '-eo comm') echo phoc; if [ "$CASE" = multi ]; then echo phoc; fi ;;
        '-eo pid=,uid=,gid=,comm=')
            case $CASE in
                root) echo '234 0 0 phoc' ;;
                restart) if [ -e calls ]; then echo '321 1009 1110 phoc'; else echo '234 1009 1110 phoc'; fi ;;
                *) echo '234 1009 1110 phoc' ;;
            esac ;;
        *) exit 99 ;;
    esac
}
setpriv() {
    run=./run/user/1009
    [ "$1 $2 $3 $4 $5 $6 $7 $8 $9" = "--reuid=1009 --regid=1110 --init-groups env -i PATH=/usr/bin:/bin HOME=$run XDG_RUNTIME_DIR=$run DBUS_SESSION_BUS_ADDRESS=unix:path=$run/bus" ] || return 98
    shift 9
    case "$*" in
        'timeout 10 gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.GetNameOwner org.gnome.ScreenSaver')
            echo owner >> queries
            if [ "$CASE" = no-owner ]; then return 1; fi
            if [ "$CASE" = not-unique ]; then echo "('org.gnome.ScreenSaver',)"; else echo "(':1.42',)"; fi ;;
        'timeout 10 gdbus call --session --dest :1.42 --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive')
            echo active >> queries
            case $CASE in no-active) return 1;; bad-active) echo '()';; check-off|active-on) echo '(true,)' ;; *) echo '(false,)' ;; esac ;;
        'timeout 10 gdbus call --session --dest :1.42 --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive '*)
            shift; timeout "$@" ;;
        *) return 98 ;;
    esac
}
dmesg() { echo '[    2.000000] ready'; }
sleep() {
    if [ "$1:$CASE" = 0.25:late ]; then echo 4 > "$BL_FILE"; fi
    if [ "$1:$CASE" = 0.25:late-wake ]; then echo 0 > "$BL_FILE"; fi
    return 0
}
timeout() {
    [ "$*" = "10 gdbus call --session --dest $DEST --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive ${11}" ] || return 98
    echo "${11}" >> calls
    n=$((n + 1))
    case ${11} in
        true)  echo Off > "$PANEL"; echo 4 > "$BL_FILE" ;;
        false) echo On > "$PANEL"; echo 0 > "$BL_FILE" ;;
        *) return 99 ;;
    esac
    case "$n:$CASE" in
        1:off-rc) return 23 ;;
        1:wrong) echo Off > sys/class/drm/card0-DSI-1/dpms; echo On > "$PANEL" ;;
        1:no-off-bl) : > "$BL_FILE" ;;
        2:on-rc|2:two-errors) return 17 ;;
        2:bad-on-bl|2:late-wake) echo 4 > "$BL_FILE" ;;
        3:final-rc|3:two-errors) return 19 ;;
        3:only-dpms|3:late) echo 0 > "$BL_FILE" ;;
        3:only-bl) echo On > "$PANEL" ;;
        3:no-dpms) : > "$PANEL" ;;
        3:no-bl) : > "$BL_FILE" ;;
    esac
    return 0
}
n=0
'''


def remap(source):
    copy = re.sub(r'/(proc|run|sys)/', r'./\1/', source)
    if re.search(r'(?<!\.)(?<!\./proc)/(proc|run|sys)/', copy):
        raise ValueError('unmapped device path')
    return copy


@contextmanager
def sandbox(case, extra_commands=()):
    with tempfile.TemporaryDirectory(prefix='dpms-') as tmp:
        root = Path(tmp)
        commands = root / 'bin'
        commands.mkdir()
        for cmd in ('awk', 'basename', 'cat', 'cut', 'grep', 'head', 'sed', *extra_commands):
            (commands / cmd).symlink_to(shutil.which(cmd, path=os.defpath))
        boot = root / 'proc/sys/kernel/random/boot_id'
        boot.parent.mkdir(parents=True)
        boot.write_text('11111111-2222-4333-8444-555555555555\n')
        run = root / 'run/user/1009'
        run.mkdir(parents=True)
        for node in ['bus', 'wayland-0']:
            if node != case:
                with socket.socket(socket.AF_UNIX) as sock:
                    sock.bind(str(run / node))  # no listener or live session
        (root / 'proc/uptime').write_text('42 0\n')
        panel = Path('sys/class/drm/card1-DSI-1/dpms')
        bl = Path('sys/class/backlight/panel/bl_power')
        for path, value in [(panel, 'On'), (panel.with_name('status'), 'connected'), (bl, '0')]:
            (root / path).parent.mkdir(parents=True, exist_ok=True)
            (root / path).write_text(value + '\n')
        if case == 'check-off':
            (root / panel).write_text('Off\n')
            (root / bl).write_text('4\n')
        if case in ('wrong', 'second-card', 'two-connected'):
            other = root / 'sys/class/drm/card0-DSI-1'
            other.mkdir()
            (other / 'status').write_text('connected\n' if case == 'two-connected' else 'disconnected\n')
            (other / 'dpms').write_text('Off\n')
        if case == 'missing':
            (root / panel.with_name('status')).unlink()
        if case == 'two-lights':
            (root / 'sys/class/backlight/second').mkdir()
        # No inherited bus/display environment, real process lookup, or PATH fallback.
        yield root, dict(PATH=str(commands), CASE=case, PANEL=str(panel), BL_FILE=str(bl), DEST=':1.42')


def check(source, case, rc, final='Off 4 PASS', *, cycles=1, completed=None, lines=(),
          preflight=None, extra_stubs=''):
    with sandbox(case) as (root, env):
        (root / 'copy.sh').write_text(STUBS + extra_stubs + remap(source))
        if 'GetNameOwner' not in source:
            env['DEST'] = 'org.gnome.ScreenSaver'
        p = subprocess.run(['/bin/sh', 'copy.sh', str(cycles)], cwd=root, env=env,
                           capture_output=True, text=True, timeout=5)
        calls = (root / 'calls').read_text().splitlines() if (root / 'calls').exists() else []
        if preflight is not None:
            queries = (root / 'queries').read_text().splitlines() if (root / 'queries').exists() else []
            if (p.returncode != rc or p.stderr or calls or queries != preflight or
                    any(line not in p.stdout.splitlines() for line in lines) or
                    ('GET_ACTIVE=' in p.stdout) != (rc == 0) or 'FINAL_' in p.stdout):
                raise AssertionError((case, p.returncode, calls, queries, p.stdout, p.stderr))
            print(f'{case:14} rc={p.returncode:2} queries={len(queries)} calls=0')
            return
        expected = ['true', 'false'] * (cycles if completed is None else completed) + ['true']
        if case == 'restart':
            expected = ['true']
        dpms, power, verdict = final.split()
        want = [*lines, 'FINAL_DPMS=' + dpms, 'FINAL_BL_POWER=' + power,
                'SCREEN_TEARDOWN=' + verdict, 'DONE']
        if (p.returncode != rc or p.stderr or calls != expected or
                p.stdout.count('SCREEN_TEARDOWN=') != 1 or
                any(p.stdout.splitlines().count(line) != 1 for line in want)):
            raise AssertionError((case, p.returncode, calls, p.stdout, p.stderr))
        print(f'{case:14} rc={p.returncode:2} final={final} calls={len(calls)}', *lines)
        return p


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--legacy', action='store_true', help='另复现仓库旧 blob 的误报')
    if parser.parse_args().legacy:
        old = subprocess.check_output(['git', 'cat-file', 'blob', OLD], text=True,
                                      env=dict(PATH=os.defpath, GIT_NO_LAZY_FETCH='1',
                                               GIT_NO_REPLACE_OBJECTS='1'))
        print('旧版：预期误报', OLD)
        check(old, 'on-rc', 0, lines=['CYCLE_1_ON_RC=0 ON_DPMS=On'])
        check(old, 'only-dpms', 0, 'Off 0 PASS')
        check(old, 'only-bl', 0, 'On 4 PASS')
        check(old, 'wrong', 0, lines=['CYCLE_1_OFF_RC=0 OFF_DPMS=Off'])
    print('当前：隔离回归')
    src = PROBE.read_text()
    check(src, 'normal', 0, cycles=2, lines=[
        f'CYCLE_{i}_{phase}_RC=0 {phase}_DPMS={dpms} {phase}_BL_POWER={power}'
        for i in (1, 2) for phase, dpms, power in [('OFF', 'Off', 4), ('ON', 'On', 0)]])
    check(src, 'second-card', 0, lines=['DRM_CONNECTOR=card1-DSI-1', 'DPMS_BEFORE=On'])
    check(src, 'late', 0)
    check(src, 'late-wake', 0)
    check(src, 'restart', 3, 'Off 4 FAIL', lines=['FINAL_OFF_RC=3'])
    for case in ('check-on', 'check-off'):
        active = 'true' if case == 'check-off' else 'false'
        check(src, case, 0, cycles='--check-session', preflight=['owner', 'active'],
              lines=['GET_ACTIVE=(' + active + ',)', 'PHOC_PID=234'])
    for case, queries in [('root', 0), ('multi', 0), ('bus', 0), ('wayland-0', 0),
                          ('no-owner', 1), ('not-unique', 1), ('no-active', 2), ('bad-active', 2)]:
        check(src, case, 3, preflight=['owner', 'active'][:queries])
    for bad in ('', 0, -1, '2a', 1001):
        check(src, f'bad-{bad}', 2, cycles=bad, preflight=[])
    check(src, 'off-rc', 23, lines=['CYCLE_1_OFF_RC=23 OFF_DPMS=Off OFF_BL_POWER=4'])
    check(src, 'on-rc', 17, cycles=2, completed=1,
          lines=['CYCLE_1_ON_RC=17 ON_DPMS=On ON_BL_POWER=0'])
    check(src, 'bad-on-bl', 1, lines=['CYCLE_1_ON_RC=0 ON_DPMS=On ON_BL_POWER=4'])
    check(src, 'no-off-bl', 1, lines=['CYCLE_1_OFF_RC=0 OFF_DPMS=Off OFF_BL_POWER=na'])
    check(src, 'wrong', 1, lines=['CYCLE_1_OFF_RC=0 OFF_DPMS=On OFF_BL_POWER=4'])
    check(src, 'missing', 1, 'na 4 FAIL', completed=0)
    check(src, 'only-dpms', 1, 'Off 0 FAIL')
    check(src, 'only-bl', 1, 'On 4 FAIL')
    check(src, 'no-dpms', 1, 'na 4 FAIL')
    check(src, 'no-bl', 1, 'Off na FAIL')
    check(src, 'final-rc', 19, 'Off 4 FAIL', lines=['FINAL_OFF_RC=19'])
    check(src, 'two-errors', 17, 'Off 4 FAIL', lines=['FINAL_OFF_RC=19'])


if __name__ == '__main__':
    main()
