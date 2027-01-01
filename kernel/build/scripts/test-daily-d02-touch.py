"""H09 bwrap only: real proc parsing, symlinks, marker, lock, capture and receipt.
The input device, sysfs, evtest stream and timestamps are synthetic.
"""
import csv
import os
from pathlib import Path
import runpy

HERE = Path('/in/dpms')
fixture = runpy.run_path(str(HERE / 'test-d02-touch.py'))
# H09 exit and ordinary returns. Input faults confirmed idle can be cleaned up;
# an unknown boot, absent completion, locked directory or lost identity cannot.
EARLY = ('virtual', 'two', 'handlers', 'rdev', 'driver', 'dt', 'bus', 'down', 'class')
CASES = {name: (65, 1) for name in EARLY} | {
    'put': (11, 1), 'drift': (65, 1), 'timeout': (124, 0), 'busy': (124, 0),
    'lost': (255, 0), 'boot': (65, 0), 'replace': (65, 1), 'held': (65, 1),
    'early': (17, 1), 'both': (17, 0), 'zero': (65, 1), 'short-clock': (1, 1),
    'miss': (1, 1), 'alternate': (1, 1), 'short': (1, 1), 'dropped': (1, 1),
    'truncated': (1, 1), 'digest': (1, 1), 'receipt': (1, 1), 'consumer': (65, 1),
    'prior': (1, 1), 'overlap': (1, 1), 'gap': (1, 1), 'late': (1, 1),
}

STUBS = r'''
stat() {
    if [ "$2" = '%Hr:%Lr' ]; then echo 13:83; else command stat "$@"; fi
}
date() {
    [ "$1" = +%s.%N ] || exit 92
    if [ -e proc/ran ]; then echo 1900000120.000000000; else echo 1900000000.000000000; fi
}
evtest() {
    [ "$*" = "--query $here/dev/input/event19 EV_KEY BTN_TOUCH" ] || exit 91
    case "$FAULT" in
        touch-down) return 10 ;;
        touch-held) if [ -e proc/ran ]; then return 10; fi ;;
    esac
    return 0
}
timeout() {
    [ "$*" = "-k 5 120 evtest $here/dev/input/event19" ] && [ ! -e proc/ran ] || exit 90
    echo 1 >proc/ran
    cat proc/events
    echo '296 0' >proc/uptime
    case "$FAULT" in
        touch-early|touch-both) return 17 ;;
        touch-zero) return 0 ;;
        touch-short-clock) echo '186 0' >proc/uptime ;;
        touch-boot) echo changed >proc/sys/kernel/random/boot_id ;;
        touch-replace) mv "$dev" "$dev.old"; touch "$dev" ;;
    esac
    return 124
}
'''


def setup(tmp, name):
    assert Path.cwd().parent == Path('/work') and Path('/mock/dev-lease').exists()
    case = name.removeprefix('touch-')
    path = fixture['PATH']
    proc = tmp / 'proc/bus/input'
    proc.mkdir(parents=True)
    block = ('I: Bus=001c Vendor=0000 Product=0000 Version=0000\n'
             'N: Name="NVTCapacitiveTouchScreen"\nP: Phys=\n'
             f'S: Sysfs={path}\nU: Uniq=\nH: Handlers=mouse0 event19 \nB: PROP=2\n\n')
    fake = block.replace('001c', '0006').replace(path, '/devices/virtual/input/input1').replace('event19', 'event1')
    if case == 'virtual':
        block = block.replace(path, '/devices/virtual/input/input16')
    if case == 'two':
        block *= 2
    if case == 'handlers':
        block = block.replace('mouse0', 'event2')
    (proc / 'devices').write_text(fake + block)
    sys = tmp / 'sys'
    source = sys / path.lstrip('/')
    parent = source.parents[1]
    event = source / 'event19'
    event.mkdir(parents=True)
    (source / 'id').mkdir()
    (source / 'id/bustype').write_text('0003\n' if case == 'bus' else '001c\n')
    (source / 'properties').write_text('2\n')
    (source / 'name').write_text('NVTCapacitiveTouchScreen\n')
    (event / 'dev').write_text('13:81\n' if case == 'rdev' else '13:83\n')
    (event / 'device').symlink_to(parent if case == 'class' else source)
    (sys / 'class/input').mkdir()
    (sys / 'class/input/event19').symlink_to(event)
    (tmp / 'dev/input').mkdir()
    (tmp / 'dev/input/event19').touch()
    driver = sys / 'bus/spi/drivers' / ('other' if case == 'driver' else 'novatek-nvt36xxx-spi')
    driver.mkdir(parents=True)
    (parent / 'driver').symlink_to(driver)
    (parent / 'subsystem').symlink_to(sys / 'bus/spi')
    dt = sys / 'firmware/devicetree/base/soc@0/geniqup@ac0000/spi@a90000/touchscreen@0'
    dt.mkdir(parents=True)
    (dt / 'compatible').write_bytes(b'other\0' if case == 'dt' else b'novatek,nt36536-ts\0')
    (parent / 'of_node').symlink_to(dt)
    events = fixture['trace'](case)
    if case == 'dropped':
        events = events.replace('SYN_REPORT', 'SYN_DROPPED', 1)
    (tmp / 'proc/events').write_text(events)
    if case == 'prior':
        (tmp / 'proc/uptime').write_text('175 0\n')
    script = tmp / 'd02-touch-capture.sh'
    body = script.read_text().replace('/dev/input/', str(tmp / 'dev/input') + '/').replace('/sys', str(sys))
    body = body.replace('/proc/bus/', './proc/bus/').replace('/proc/uptime', './proc/uptime')
    # /proc/self/fd/8 and the directory flock stay real inside bwrap.
    script.write_text(STUBS + body.replace('[ -c "$dev" ]', '[ -f "$dev" ]'))


def alter(name, receipt):
    if name == 'touch-truncated':
        return receipt.rsplit('SHA256 ', 1)[0]
    if name == 'touch-digest':
        return receipt.replace('value 1904\n', 'value 1903\n', 1)
    if name == 'touch-receipt':
        return receipt.replace('card1-DSI-1', 'card2-DSI-1')
    if name == 'touch-consumer':
        (Path(os.environ['O']) / 'D02/d02-touch.py').write_text('raise SystemExit(0)')
    return receipt


def verify(key, env, args, events, must):
    case = key.removeprefix('touch-')
    rc, reboot = CASES.get(case, (0, 1))
    w = Path(env['W']) / 'round-1/candidate'
    e = Path(env['E']) / 'round-1/candidate'
    tmp = Path((w / 'remote').read_text().split()[1])
    root = tmp if case == 'lost' else Path('/tmp/tablet-D02-' + key)
    actions = [a[1].split('guard.sh ')[1].split()[0] for a in args if a[0] == 'ssh' and 'guard.sh ' in a[1]]
    ran = case not in (*EARLY, 'drift', 'put', 'timeout', 'busy', 'lost')
    dpms = case in ('ok', 'overlap', 'gap', 'late')
    expected = ['inventory'] + ['render', 'brightness'] * (case != 'put') + ['touch'] * (case not in ('drift', 'put'))
    expected += ['capture'] * dpms + ['restore'] * (case != 'lost')
    must(actions == expected, 'touch-order')
    must((root / 'proc/ran').exists() == ran, 'touch-reader')
    must(tmp.exists() == (not reboot), 'touch-cleanup')
    if not reboot and case != 'lost':
        post = 75 if case in ('busy', 'both') else 65
        must('D02 cleanup unconfirmed; quarantine' in events and
             f'exit\t{rc}\trestore\t{post}' in events, 'touch-quarantine')
    if case in ('early', 'both'):
        must('SYN_REPORT' in (w / 'touch.log').read_text() and (w / 'touch.rc').read_text() == '17\n',
             'touch-partial-diagnostics')
    if case == 'consumer':
        must(not (w / 'touch.verdict').exists(), 'do-not-run-substitute')
    must((e / 'touch.tsv').exists() == dpms, 'touch-no-false-results')
    if dpms:
        with (e / 'touch.tsv').open() as f:
            rows = list(csv.DictReader(f, delimiter='\t'))
        must([r['target'] for r in rows] == ['TL', 'TR', 'BR', 'BL', 'C'] * 2 + ['DUAL', 'SWIPE'] and
             all(r['event'] == 'event19' and r['verdict'] == 'OFFLINE_ONLY' for r in rows) and
             rows[10]['slot:id'] == '2:120,6:121' and rows[10]['shared'] == '2', 'touch-sequence')
        must('UNVERIFIED physical operator, keyboard' in (w / 'touch.verdict').read_text(), 'no-observer')
    if case in ('overlap', 'gap', 'late'):
        reason = {'overlap': 'touch after DPMS start', 'gap': 'TOUCH review', 'late': 'changed touch evidence'}[case]
        must(reason in (w / 'verdict').read_text(), 'touch-final-review')
    if rc == 1 and not dpms:
        must((w / 'touch.rc').read_text() == '0\n' and 'REJECT' in (w / 'touch.verdict').read_text(),
             'independent-touch-rejection')
