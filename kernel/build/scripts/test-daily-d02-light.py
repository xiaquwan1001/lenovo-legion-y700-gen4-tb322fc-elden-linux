"""H09 D02 brightness fixtures: run only against the private tmpfs tablet."""
from pathlib import Path
import csv

LAMP = 'aw99706-backlight'
# Expected H09 rc, ordinary returns, and exact writes (including rollback).
FULL = [512, 2048, 3072, 913]
EARLY = ('zero', 'range', 'max', 'actual', 'lamp')
CASES = {name: (65, 1, []) for name in EARLY} | {
    'same': (0, 1, [512, 2048, 3072, 2048]),
    'write': (23, 1, [512, 2048, 913]), 'stale': (65, 1, [512, 913]),
    'term': (143, 1, [512, 913]), 'hup': (129, 1, [512, 2048, 913]),
    'kill': (137, 1, [512, 2048, 913]), 'busy': (137, 0, [512, 2048]),
    'rollback': (24, 0, FULL), 'both': (23, 0, [512, 2048, 913]),
    'interrupted': (137, 0, FULL), 'driver': (1, 1, FULL),
    'boot': (65, 0, [512]), 'replace': (65, 0, [512]), 'foreign': (65, 0, [512]),
    'off': (65, 0, [512]), 'drift': (65, 0, []), 'final': (65, 0, FULL),
    'timeout': (124, 1, FULL), 'lost': (255, 0, FULL),
    'receipt': (1, 1, FULL), 'truncated': (1, 1, FULL), 'order': (1, 1, FULL),
    'time': (1, 1, FULL), 'clock': (1, 1, FULL), 'rc': (1, 1, FULL),
}


def setup(root, case):
    path = root / 'sys/class/backlight' / LAMP
    path.with_name('panel').rename(path)
    level = {'light-zero': 0, 'light-range': 4096, 'light-same': 2048}.get(case, 913)
    for name, value in [('brightness', level), ('actual_brightness', 914 if case == 'light-actual' else level),
                        ('max_brightness', 255 if case == 'light-max' else 4095)]:
        (path / name).write_text(f'{value}\n')
    if case == 'light-lamp':
        path.rename(path.with_name('other'))


# Keep printf to brightness, observe every store, model the driver's sysfs
# echo even on an I2C failure. The log moves with the tablet, not the bundle.
STUBS = r'''
sleep() {
    [ "$1" = 1 ] || return 96
    read -r clock rest <./proc/uptime
    echo "$((clock + 1)) 0" >./proc/uptime
}
observe() {
    echo "$1" >>"$bl/stores"
    echo "$1" >"$bl/actual_brightness"
    case "$FAULT:$1" in
        write:2048|both:2048) return 23 ;;
        rollback:913|both:913) return 24 ;;
        stale:512) echo 913 >"$bl/actual_brightness" ;;
        term:512) kill -TERM "$$" ;;
        hup:2048) kill -HUP "$$" ;;
        kill:2048|busy:2048|interrupted:913) kill -KILL "$$" ;;
        boot:512) echo changed >./proc/sys/kernel/random/boot_id ;;
        replace:512) mv "$bl/brightness" "$bl/old"; echo 512 >"$bl/brightness" ;;
        foreign:512) echo 779 >"$bl/brightness" ;;
        off:512) echo 4 >"$bl/bl_power" ;;
    esac
    return 0
}
'''


def instrument(body, root, action, case):
    lamp = root / 'sys/class/backlight' / LAMP
    if (action, case) in (('restore', 'light-final'), ('brightness', 'light-drift')):
        for name in ('brightness', 'actual_brightness'):
            (lamp / name).write_text('789\n')
    if action == 'capture' and case == 'light-clock':
        (root / 'proc/uptime').write_text('175 0\n')
    needle = '>"$bl/brightness"'
    assert body.count(needle) == 1
    return STUBS + body.replace(needle, needle + ' && observe "$1"')


def alter(tmp, case, receipt, rc, state):
    if case in ('light-kill', 'light-busy'):
        assert rc == -9 and (tmp / 'light.pending').read_text() == '512 2048\n'
        return '', 137
    if case == 'light-interrupted':
        assert rc == -9 and (tmp / 'light.returning').read_text() == '913\n'
        return '', 137
    if case == 'light-timeout':
        return receipt, 124
    if case == 'light-lost':
        state['mode'] = 'unknown'
        return '', 255
    if case == 'light-receipt':
        return receipt.replace(str(tmp), '/tmp/d02-dpms.1234567890'), rc
    if case == 'light-truncated':
        return receipt.split('\nEND')[0], rc
    if case == 'light-order':
        return receipt.replace('MID 2048 2048 2048', 'MID 512 512 512'), rc
    if case == 'light-time':
        return receipt.replace('On 0 174', 'On 0 173'), rc
    if case == 'light-rc':
        return receipt.replace('END 0 0', 'END 0 24'), rc
    return receipt, rc


def verify(key, env, args, events, must):
    case = key.removeprefix('light-')
    rc, reboot, writes = CASES.get(case, (0, 1, FULL))
    w = Path(env['W']) / 'round-1/candidate'
    e = Path(env['E']) / 'round-1/candidate'
    tmp = Path((w / 'remote').read_text().split()[1])
    root = tmp if case == 'lost' else Path('/tmp/tablet-D02-' + key)
    lamp = root / 'sys/class/backlight' / LAMP
    stores = list(root.glob('sys/class/backlight/*/stores'))
    must(len(stores) == int(bool(writes)) and
         (not writes or list(map(int, stores[0].read_text().splitlines())) == writes), 'light-stores')
    dpms = case in ('ok', 'same', 'clock', 'final', 'driver')
    actions = [a[1].split('guard.sh ')[1].split()[0] for a in args if a[0] == 'ssh' and 'guard.sh ' in a[1]]
    expected = ['inventory'] + ['render', 'brightness'] * (case not in EARLY)
    expected += ['touch', 'capture'] * dpms + ['restore'] * (case != 'lost')
    must(actions == expected, 'light-order')
    must(tmp.exists() == (not reboot), 'light-remote')
    if not reboot and case != 'lost':
        must('D02 cleanup unconfirmed; quarantine' in events, 'light-quarantine')
    if case in EARLY:
        must(not (w / 'started').exists(), 'inventory-stop')
        return
    level = 2048 if case == 'same' else 913
    if reboot:
        power = 'Off 4' if dpms else 'On 0'
        must((w / 'restore.log').read_text() ==
             f'restore=card1-DSI-1 {LAMP} {power} renderD129 {level} {level}\nremoved\n', 'light-restore')
        must(all((lamp / name).read_text() == f'{level}\n' for name in ('brightness', 'actual_brightness')),
             'original-value')
    if case in ('rollback', 'both', 'interrupted'):
        must((tmp / 'light.returning').exists() and not (tmp / 'light.restored').exists() and
             f'exit\t{rc}\trestore\t65' in events, 'no-repeat-failed-rollback')
    if case in ('rollback', 'both'):
        first = 23 if case == 'both' else 0
        must((w / 'brightness.log').read_text().endswith(f'END {first} 24\n'), 'light-double-error')
    if case == 'busy':
        must('exit\t137\trestore\t75' in events, 'light-busy')
    if case == 'kill':
        must(not (w / 'brightness.log').read_bytes(), 'no-receipt-after-kill')
        partial = (w / 'restore.err').read_text()
        must('LOW 512 512 512' in partial and 'END' not in partial and
             partial.endswith('last_request=512 2048\n'), 'preserve-partial-log')
    if case in ('write', 'hup', 'term', 'stale'):
        must((w / 'brightness.log').read_text().endswith(f'END {rc} 0\n'), 'first-error')
    must((e / 'brightness.tsv').exists() == dpms, 'no-false-verdict')
    if dpms:
        with (e / 'brightness.tsv').open() as f:
            rows = list(csv.DictReader(f, delimiter='\t'))
        must([r['stage'] for r in rows] == ['BASE', 'LOW', 'MID', 'HIGH', 'RESTORED'] and
             [int(r['brightness']) for r in rows] == [level, *writes] and
             all(r['brightness'] == r['actual_brightness'] == r['target'] and r['verdict'] == 'OFFLINE_ONLY'
                 for r in rows), 'three-levels')
        if case == 'driver':
            must('BACKLIGHT review after.log:6' in (w / 'verdict').read_text(), 'driver-error')
        if case == 'clock':
            must('discontinuity between brightness and DPMS' in (w / 'verdict').read_text(), 'light-gap')
    elif rc == 1:
        reason = {'time': 'light clock MID', 'order': 'light MID'}.get(case, 'light receipt')
        must(reason in (w / 'brightness.verdict').read_text(), 'light-reason')
