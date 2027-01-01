#!/usr/bin/env python3
"""evtest 1.36 text fixture and negative controls; never opens an input device."""
from argparse import Namespace
from decimal import Decimal
import hashlib
from pathlib import Path
import runpy
import tempfile

HERE = Path(__file__).resolve().parent
PATH = '/devices/platform/soc@0/ac0000.geniqup/a90000.spi/spi_master/spi3/spi3.0/input/input16'
NODE = f'event19 13:83 6:44 {PATH} novatek-nvt36xxx-spi novatek,nt36536-ts'
HEADER = '''Input driver version is 1.0.1
Input device ID: bus 0x1c vendor 0x0 product 0x0 version 0x0
Input device name: "NVTCapacitiveTouchScreen"
Supported events:
  Event type 0 (EV_SYN)
  Event type 1 (EV_KEY)
    Event code 330 (BTN_TOUCH)
  Event type 3 (EV_ABS)
'''
AXES = {0: ('X', 19040), 1: ('Y', 30400), 24: ('PRESSURE', 1), 47: ('MT_SLOT', 9),
        48: ('MT_TOUCH_MAJOR', 255), 53: ('MT_POSITION_X', 19040), 54: ('MT_POSITION_Y', 30400),
        57: ('MT_TRACKING_ID', 65535), 58: ('MT_PRESSURE', 1)}


def trace(case='ok'):
    output = HEADER
    for code, (axis, high) in AXES.items():
        output += f'    Event code {code} (ABS_{axis})\n      Value {int(code == 47)*2:6d}\n'
        output += f'      Min   {0:6d}\n      Max   {high:6d}\n'
    output += 'Properties:\n  Property type 1 (INPUT_PROP_DIRECT)\nTesting ... (interrupt to exit)\n'
    frame = 0

    def emit(*updates):
        nonlocal output, frame
        frame += 1
        prefix = f'Event: time 19000000{frame//10:02d}.{frame%10}00000, '
        for code, value in updates:
            desc = ('1 (EV_KEY), code 330 (BTN_TOUCH)' if code == 330 else
                    f'3 (EV_ABS), code {code} (ABS_{AXES[code][0]})')
            output += prefix + f'type {desc}, value {value}\n'
        output += prefix + '-------------- SYN_REPORT ------------\n'

    taps = [(1904, 3040), (17136, 3040), (17136, 27360), (1904, 27360), (9520, 15200)] * 2
    if case == 'extra':
        taps.append(taps[0])
    if case == 'miss':
        taps.pop()
    prev = (None, None)
    for n, (x, y) in enumerate(taps):
        delta = [(c, v) for c, v, old in zip((53, 54), (x, y), prev) if v != old]
        emit((57, 90 + n), *delta, (330, 1), (0, x), (1, y), (24, 1))
        if case == 'drift' and n == 0:
            emit((53, 9032))
        emit((57, -1), (330, 0), (24, 0))
        prev = x, y
    emit((57, 120), (53, 4200), (54, 4000), (330, 1))
    emit((47, 6), (57, 121), (53, 11000), (54, 6000))
    if case == 'alternate':
        emit((53, 12200))
        emit((47, 2), (54, 6900))
    elif case != 'static':
        emit((53, 12200), (47, 2), (54, 6900))
    emit((47, 2), (57, -1), (47, 6), (57, -1), (330, 0))
    emit((47, 2), (57, 122), (53, 2400), (54, 14300), (330, 1))
    for i in range(1, 6):
        emit((53, 2400 + (200 if case == 'short' else 1700) * i))
    emit((57, -1), (330, 0))
    return output


def check_cues(module, good):
    header, _, _ = good.partition('Event: time')
    read, check = module['live_header'], module['cue_intervals']
    read(header.encode())
    raw = good.encode()
    # Synthetic lower bounds, one per gesture plus the stop cue.
    stamps = [Decimal(1900000000) + Decimal(n) / 10 for n in (*range(1, 22, 2), 25, 32)]
    check(raw, stamps)
    negatives = [(read, (h.encode(),)) for h in (
        header[:-1], header + 'Event: time ', header + '\n', header.replace('BEFORE', 'AFTER'),
        header.replace('Max    19040', 'Max     1904'), header.replace('DIRECT', 'POINTER'),
        header.replace('event19', 'mouse0'), header.replace('Testing', 'Ready'), ' ' * 8193 + header)]
    for i, delta in ((0, '.000001'), (1, '-.1'), (10, '.2'), (11, '-.1'), (12, '-.1'), (12, '120')):
        variant = stamps.copy()
        variant[i] += Decimal(delta)
        negatives.append((check, (raw, variant)))
    negatives.extend([(check, (raw, stamps[:-1])), (check, (raw, stamps + stamps[-1:])),
                      (check, (raw.replace(b'END 124', b'END 0'), stamps)),
                      # First ABS precedes cue, but SYN and release both fall within the prompt.
                      (check, (raw.replace(b'1900000000.100000,', b'1900000000.099999,', 1), stamps))])
    for n, (fn, args) in enumerate(negatives, 1):
        try:
            fn(*args)
        except ValueError:
            continue
        raise AssertionError(f'live/cue negative {n}')
    print(f'live/cues: {n+2}/{n+2} (2 positive, {n} rejected), synthetic only')


def main():
    module = runpy.run_path(str(HERE / 'd02-touch.py'))
    boot = '01234567-0000-0000-0000-000000000001'
    remote = '/tmp/d02-dpms.0123456789'
    head = f'D02T1 {remote} 7.4-test {boot} card1-DSI-1\n'
    first = f'BEFORE 176 1900000000.000000000 {NODE}\n'
    last = f'AFTER 296 1900000120.000000000 {NODE}\nEND 124\n'
    good = first + trace() + last
    check_cues(module, good)
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        count = 0

        def test(name, payload=good, reject=True, **kwargs):
            nonlocal count
            raw = head + payload + 'SHA256 ' + hashlib.sha256(payload.encode()).hexdigest() + '\n'
            if name == 'bad-sum':
                raw = raw.replace('1904\n', '1903\n', 1)
            (root / 'touch.log').write_text(raw)
            (root / 'touch.rc').write_text('124\n' if name == 'ssh' else '0\n')
            opts = dict(root=root, uts='7.4-test', boot_id=boot, remote=remote, connector='card1-DSI-1',
                        after=Decimal(176), until=Decimal(296), pin=root / 'touch.sha256')
            (root / 'touch.sha256').write_text(hashlib.sha256(raw.encode()).hexdigest() + '\n')
            try:
                rows, event, *_ = module['receipt'](Namespace(**(opts | kwargs)))
            except ValueError:
                if not reject:
                    raise
            else:
                if reject or len(rows) != 12 or rows[10][3] != 2 or event != 'event19':
                    raise AssertionError(name)
            count += 1

        test('normal', reject=False)
        for name in ('extra', 'miss', 'drift', 'alternate', 'static', 'short'):
            test(name, first + trace(name) + last)
        for name, old, new in [
            ('virtual', PATH, '/devices/virtual/input/input16'), ('spi-bus', 'spi3.0', 'spi1.0'),
            ('event', 'event19', 'event2'), ('cookie', '6:44', '6:45'), ('bus', '0x1c', '0x3'),
            ('prop', 'INPUT_PROP_DIRECT', 'INPUT_PROP_POINTER'), ('range', 'Max    19040', 'Max     1904'),
            ('slot-count', 'Max        9', 'Max        1'), ('no-axis', 'ABS_MT_POSITION_X', 'ABS_X'),
            ('x-max', 'value 1904\n', 'value 19041\n'), ('y-min', 'value 3040\n', 'value -1\n'),
            ('slot-max', 'ABS_MT_SLOT), value 6', 'ABS_MT_SLOT), value 10'),
            ('id', 'value 121\n', 'value 120\n'), ('reuse', 'value 91\n', 'value 90\n'),
            ('release', 'value 90\n', 'value -1\n'), ('new-id', 'value -1\n', 'value 1\n'),
            ('legacy', 'code 53 (ABS_MT_POSITION_X)', 'code 0 (ABS_X)'),
            ('inactive', 'code 57 (ABS_MT_TRACKING_ID)', 'code 53 (ABS_MT_POSITION_X)'),
            ('key', '(BTN_TOUCH), value 1', '(BTN_TOUCH), value 0'),
            ('sync', 'SYN_REPORT', 'SYN_DROPPED'), ('unframed', '-------------- SYN_REPORT', 'sync'),
            ('time', '1900000000.100000,', '1900000150.100000,'),
            ('clock', '1900000000.200000,', '1900000000.010000,'),
            ('timeout', 'END 124', 'END 0'), ('duration', 'AFTER 296', 'AFTER 295'),
            ('wall', '1900000120.', '1900000122.'), ('cut', 'END 124\n', 'END 124')]:
            if old not in good:
                raise AssertionError(old)
            test(name, good.replace(old, new, 1))
        test('unfinished', good.rsplit('Event: time', 1)[0] + last)
        test('ssh')
        test('bad-sum')
        test('pin', pin=root / 'touch.rc')
        test('prior', after=Decimal('176.01'))
        test('next', until=Decimal('295.99'))
        test('boot', boot_id=boot[:-1] + '2')
        test('wrong-round', remote=remote[:-1] + 'a')
        test('uts', uts='7.5-test')
        test('screen', connector='card0-DSI-1')
        print(f'touch: {count}/{count} (1 positive, {count-1} rejected), synthetic only')


if __name__ == '__main__':
    main()
