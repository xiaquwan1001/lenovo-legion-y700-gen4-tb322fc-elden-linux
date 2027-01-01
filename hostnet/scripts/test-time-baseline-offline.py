#!/usr/bin/env python3
"""Offline run-branch regression. Run with python3 -I -B -S; no device or network.

Only feed reviewed, rewritten text to dash. Never source/execute the input files.
A digest change requires reviewing *all* commands and redirections again.
"""

from configparser import ConfigParser
from hashlib import sha256
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / 'distro/packaging/elden-userland'
BASE = ROOT / 'hostnet/scripts/elden-time-baseline.sh'
SYNC = ROOT / 'hostnet/scripts/time-sync.sh'
MIRROR = PACKAGE / 'files/usr/local/sbin/time-sync.sh'
BASE_UNIT = ROOT / 'distro/rootfs/debian/units-extra/elden-time-baseline.service'
SYNC_UNIT = PACKAGE / 'out/units/systemd/time-sync.service'
REVIEWED = {
    BASE: '9b914f6a31d851b636327bfca75819c510f747011497d5cca56cb84f9efa9b08',
    SYNC: 'ce2aa16a131d1b4ef8573b999b9fa8b3ece68e79b6ad9cea0b659c466ab956cc',
}


def check(condition, detail):
    if not condition:
        raise SystemExit(f'FAIL: {detail}')


def prepare(path, data):
    check(sha256(data).hexdigest() == REVIEWED[path],
          f'{path.name} changed; refusing replay until isolation is reviewed')
    lines = data.decode().splitlines()
    if path == BASE:
        # No arguments, MODE=run. Retain set -u and the LOG default, not --check.
        lines = lines[lines.index('set -u'):lines.index('MODE=run; ROOT=')] + lines[
            lines.index(': > "$LOG" 2>/dev/null || LOG=/dev/null'):]
    body = '\n'.join(line for line in lines if not line.lstrip().startswith('#'))
    check('set -u' in body and 'LOG=' in body, 'run slice')
    for absolute, private in [('/run', './run'), ('/dev/null', './sink'),
                              ('/usr/share/zoneinfo/Asia/Shanghai', './zone'),
                              ('/etc/localtime', './localtime')]:
        body = body.replace(absolute, private)
    check('exec 9>./run/time-sync.lock' in body and 'LOG=' in body and './run/' in body,
          'missing private lock/log')
    return body


def unit(path, script, expected):
    data = path.read_bytes()
    ini = ConfigParser(interpolation=None)
    ini.optionxform = str
    ini.read_string(data.decode())
    for key, value in {'Service.Type': 'simple', 'Install.WantedBy': 'multi-user.target',
                       'Service.ExecStart': '/usr/local/sbin/' + script.name,
                       'Service.TimeoutStartSec': None, **expected}.items():
        section, name = key.split('.')
        check(ini[section].get(name) == value, f'{path.name}: {key}')
    return sha256(data).hexdigest()[:12]


# Shell functions use dash builtins only. Files carry ticks (0.5 s each) and
# calls across subshells/pipelines. No command dispatch via "$@" or eval.
STUBS = r'''
record() { printf '%s\n' "$*" >>calls; }
unexpected() { record "UNEXPECTED $*"; exit 97; }
advance() {
    read -r ticks <clock
    printf '%s\n' "$((ticks + $1))" >clock
}
flock() {
    record "lock $*"
    printf '%s\n' fd9 >&9 || unexpected fd9
    [ "$scenario" != busy ]
}
systemctl() { record "service $*"; }
ln() { record "ln $*"; }
ps() { record "ps $*"; printf 'chronyd\n'; }
chronyd() { unexpected "bare chronyd $*"; }
ip() {
    record "ip $*"
    [ "$scenario" = offline ] || printf 'default\n'
}
grep() {
    case "$*" in
        '-q .') read -r row && [ -n "$row" ] ;;
        '-qx chronyd') read -r row && [ "$row" = chronyd ] ;;
        *) unexpected "grep $*" ;;
    esac
}
sleep() {
    record "sleep $*"
    case "$1" in 0.5) advance 1 ;; 3|5) advance "$((2 * $1))" ;; *) unexpected sleep ;; esac
}
date() {
    case "$*" in
        '+%s') read -r ticks <clock; record "epoch $((ticks / 2))"; printf '%s\n' "$((ticks / 2))" ;;
        '-u'|'-u +%FT%TZ') printf 'virtual\n' ;;
        '-u -s '*)
            record "set $3"
            if [ "$scenario" = bad-date ]; then record set_rc=1; return 1; fi
            record set_rc=0 ;;
        *) unexpected "date $*" ;;
    esac
}
timedatectl() {
    record "timedatectl $*"
    case "$*" in
        'set-ntp true') [ "$scenario" != recover ] ;;
        'show -p NTPSynchronized --value')
            read -r ticks <clock
            if [ "$scenario" = recover ] && [ "$ticks" -ge 6 ]; then printf 'yes\n'; else printf 'no\n'; fi ;;
        *) unexpected timedatectl ;;
    esac
}
timeout() {
    record "timeout $*"
    case "$*" in
        '20 chronyd -q pool ntp.aliyun.com iburst')
            read -r ticks <clock
            if [ "$scenario" = recover ] && [ "$ticks" -ge 50 ]; then advance 4; return 0; fi
            if [ "$scenario" = fast ]; then return 1; fi
            advance 40; return 124 ;;
        '5 getent hosts ntp.aliyun.com'|'5 getent hosts deb.debian.org')
            if [ "$scenario" = offline ]; then advance 10; return 124; fi
            if [ "$scenario" = slow ]; then advance 8; fi
            return 0 ;;
        '15 curl -fsSI http://mirrors.ustc.edu.cn/debian/')
            case "$scenario" in
                offline) record reply=timeout; advance 30; return 124 ;;
                portal*) record reply=302; printf 'HTTP/1.1 302 Found\r\nLocation: /login\r\n' ;;
                *) record reply=200; printf 'HTTP/1.1 200 OK\r\n' ;;
            esac
            case "$scenario" in
                portal-empty) : ;;
                bad-date) printf 'Date: invalid\r\n' ;;
                *) printf 'Date: Fri, 01 Jan 2027 00:00:00 GMT\r\n' ;;
            esac
            printf '\r\n' ;;
        *) unexpected "timeout $*" ;;
    esac
}
# Restricted equivalents for the exact header pipeline and fixture grammar.
tr() {
    [ "$*" = '-d \r' ] || unexpected tr
    cr=$(printf '\r')
    while IFS= read -r row; do printf '%s\n' "${row%"$cr"}"; done
}
sed() {
    [ "$*" = '-n s/^[Dd]ate: //p' ] || unexpected sed
    while IFS= read -r row; do
        case "$row" in [Dd]ate:\ *) printf '%s\n' "${row#*: }" ;; esac
    done
}
head() {
    [ "$*" = '-1' ] || unexpected head
    if IFS= read -r row; then printf '%s\n' "$row"; fi
}
'''

LOCK = ['lock -n 9']
SHOW = 'timedatectl show -p NTPSynchronized --value'
NTP = 'timeout 20 chronyd -q pool ntp.aliyun.com iburst'
DNS = 'timeout 5 getent hosts ntp.aliyun.com'
HTTP = 'timeout 15 curl -fsSI http://mirrors.ustc.edu.cn/debian/'
HEADER = 'Fri, 01 Jan 2027 00:00:00 GMT'


def baseline(case):
    if case == 'busy':
        return LOCK, 0, '立即让位 exit 0'
    events = LOCK + ['timedatectl set-ntp true']
    if case == 'recover':
        events += ['service enable --now chrony.service', SHOW, 'sleep 3', SHOW]
        return events, 3, 'NTPSynchronized=yes（等待约 3 s）'
    events += [SHOW, 'sleep 3'] * 60 + ['timeout 5 getent hosts deb.debian.org']
    if case == 'offline':
        return events, 185, '无 DNS（离线态）'
    return events, 180, 'DNS 可解析=在线/受限网'


def sync(case):
    if case == 'busy':
        return LOCK, 0, ''
    events = LOCK + ['ln -sf ./zone ./localtime']
    seconds = 0
    if case == 'offline':
        events += ['ip route show default', 'sleep 0.5'] * 180
        seconds = 90
    else:
        events += ['ip route show default']
    events += ['service stop chronyd', f'epoch {seconds}']
    # Expected failed shots, with explicit round-start timestamps (fast: count cap).
    starts = {'offline': [90], 'recover': [0], 'fast': range(0, 60, 5),
              'slow': [0, 29, 58, 87, 116]}.get(case, [0, 25, 50, 75, 100])
    for start in starts:
        events += [f'epoch {start}', NTP, DNS]
        if case != 'offline':
            events += ['sleep 5']
    if case == 'recover':
        events += ['epoch 25', NTP]
        seconds = 27
    else:
        seconds = {'offline': 130, 'fast': 60, 'slow': 145}.get(case, 125)
        if case not in ('offline', 'fast'):
            events += [f'epoch {seconds}']
        reply = {'portal': '302', 'portal-empty': '302', 'offline': 'timeout'}.get(case, '200')
        events += [HTTP, 'reply=' + reply]
        if case == 'bad-date':
            events += ['set invalid', 'set_rc=1']
        elif case not in ('offline', 'portal-empty'):
            events += ['set ' + HEADER, 'set_rc=0']
    events += ['service start chronyd', 'ps -eo comm']
    return events, seconds, f'tries={len(starts)} ntp_ok={int(case != "recover")}'


def replay(path, body, case):
    name = f'{path.stem}/{case}'
    events, seconds, marker = (baseline if path == BASE else sync)(case)
    with TemporaryDirectory(prefix='time-test-', dir='/tmp') as tmp:
        cwd = Path(tmp)
        (cwd / 'run').mkdir()
        (cwd / 'empty').mkdir()
        (cwd / 'zone').touch()
        (cwd / 'clock').write_text('0\n')
        # No inherited PATH, variables, stdin, descriptors or executable stubs.
        result = subprocess.run(['/bin/dash', '-c', STUBS + body], cwd=cwd,
                                env={'PATH': './empty', 'LC_ALL': 'C', 'scenario': case},
                                input=b'', capture_output=True, timeout=5, check=False)
        check(result.returncode == 0 and not result.stderr and not result.stdout,
              f'{name} rc={result.returncode} {result.stderr!r} {result.stdout!r}')
        check((cwd / 'run/time-sync.lock').read_text() == 'fd9\n', name + ' fd9')
        calls = (cwd / 'calls').read_text().splitlines()
        ticks = int((cwd / 'clock').read_text())
        log = cwd / 'run' / (path.stem + '.log')
        output = log.read_text() if log.exists() else ''
    for i, (actual, wanted) in enumerate(zip(calls, events)):
        check(actual == wanted, f'{name} call {i}: {actual!r} != {wanted!r}')
    check(len(calls) == len(events), f'{name} calls {len(calls)} != {len(events)}')
    check(ticks == seconds * 2, f'{name} ticks={ticks}')
    check(marker in output if marker else not output, f'{name} log: {output!r}')
    step = any(c.startswith('set ') for c in calls)
    check(('http-date step:' in output) == step, name + ' HTTP log')
    if path == SYNC:
        check(('no DNS for' in output) == (case == 'offline'), name + ' DNS log')
    reply = next((c for c in calls if c.startswith('reply=')), 'reply=-')
    set_result = next((c for c in calls if c.startswith('set_rc=')), 'set_rc=-')
    print(f'{name}: rc={result.returncode} virtual_s={ticks // 2} poll={calls.count(SHOW)} '
          f'route={calls.count("ip route show default")} ntp={calls.count(NTP)} '
          f'{reply} {set_result} step_log={int("http-date step:" in output)} | '
          f'{marker or "lock yield; no log"}')


def main():
    data = {path: path.read_bytes() for path in REVIEWED}
    check(data[SYNC] == MIRROR.read_bytes(), 'time-sync mirror mismatch')
    bodies = {path: prepare(path, raw) for path, raw in data.items()}
    base = unit(BASE_UNIT, BASE, {'Unit.After': 'network-online.target chrony.service',
                                'Unit.Wants': 'network-online.target',
                                'Unit.ConditionPathExists': '/usr/sbin/chronyd',
                                'Service.RuntimeMaxSec': '300'})
    sync_unit = unit(SYNC_UNIT, SYNC, {'Unit.After': 'NetworkManager.service',
                                      'Unit.Requires': 'local-fs.target', 'Service.Restart': 'no',
                                      'Service.RuntimeMaxSec': None})
    print(f'Offline fixtures only. baseline={REVIEWED[BASE][:12]} sync=mirror={REVIEWED[SYNC][:12]} '
          f'units={base}/{sync_unit} simple runtime=300/unset')
    count = 0
    for path, body in bodies.items():
        cases = ['portal', 'dns-http', 'offline', 'busy', 'recover']
        if path == SYNC:
            cases += ['portal-empty', 'bad-date', 'fast', 'slow']
        for case in cases:
            replay(path, body, case)
            count += 1
    print(f'PASS {count} isolated replays (branch checks, not boot or time accuracy)')


if __name__ == '__main__':
    main()
