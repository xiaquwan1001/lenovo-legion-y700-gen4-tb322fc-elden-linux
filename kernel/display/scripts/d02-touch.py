#!/usr/bin/env python3
"""Offline validation of a D02 touch receipt; no device access or physical sign-off."""
from decimal import Decimal
import hashlib
from pathlib import Path
import re

# vk218 nvt36xxx, input_mt_init_slots(DIRECT | DROP_UNUSED), elden DT.
AXES = {0: ('ABS_X', 19040), 1: ('ABS_Y', 30400), 24: ('ABS_PRESSURE', 1),
        47: ('ABS_MT_SLOT', 9), 48: ('ABS_MT_TOUCH_MAJOR', 255),
        53: ('ABS_MT_POSITION_X', 19040), 54: ('ABS_MT_POSITION_Y', 30400),
        57: ('ABS_MT_TRACKING_ID', 65535), 58: ('ABS_MT_PRESSURE', 1)}
SYNC = '-------------- SYN_REPORT ------------'
EVENT = re.compile(r'Event: time (\d{1,12}\.\d{6}), (.+)')
ABS = re.compile(r'type 3 \(EV_ABS\), code (\d{1,2}) \((\w+)\), value (-?\d{1,5})')
KEY = re.compile(r'type 1 \(EV_KEY\), code 330 \(BTN_TOUCH\), value ([01])')
NODE = (r'(event\d+) 13:\d+ \d+:\d+ /devices/platform/soc@0/ac0000\.geniqup/a90000\.spi/'
        r'spi_master/spi(\d+)/spi\2\.0/input/input\d+ novatek-nvt36xxx-spi novatek,nt36536-ts')
TARGETS = ('TL', 'TR', 'BR', 'BL', 'C') * 2 + ('DUAL', 'SWIPE')


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def read_header(stream):
    def take():
        return next(stream, '').strip()

    require(re.fullmatch(r'Input driver version is \d+\.\d+\.\d+', take()), 'evtest version')
    for line in ('Input device ID: bus 0x1c vendor 0x0 product 0x0 version 0x0',
                 'Input device name: "NVTCapacitiveTouchScreen"', 'Supported events:',
                 'Event type 0 (EV_SYN)', 'Event type 1 (EV_KEY)', 'Event code 330 (BTN_TOUCH)',
                 'Event type 3 (EV_ABS)'):
        require(take() == line, 'evtest device')
    for code, (name, limit) in AXES.items():
        require(take() == f'Event code {code} ({name})', 'axis ' + name)
        value = re.fullmatch(r'Value +(-?\d{1,5})', take())
        require(value and (-1 if code == 57 else 0) <= int(value[1]) <= limit and
                re.fullmatch('Min +0', take()) and re.fullmatch(f'Max +{limit}', take()), 'range ' + name)
        if code == 47:
            slot = int(value[1])  # input core suppresses unchanged slot selectors
    for line in ('Properties:', 'Property type 1 (INPUT_PROP_DIRECT)', 'Testing ... (interrupt to exit)'):
        require(take() == line, 'evtest properties')
    return slot


def gestures(stream, begin, end, cues=None):
    """Type B deltas. Commit slot state only at SYN_REPORT; yield all-up delimited gestures."""
    slot = read_header(stream)
    active, positions, ids = {}, {}, set()
    frames = []
    pressed = dirty = False
    previous = begin
    index = 0
    changed = set()
    for line in stream:
        event = EVENT.fullmatch(line)
        require(event, 'bad evtest record')
        when, info = Decimal(event[1]), event[2]
        require(previous <= when <= end, 'event clock')
        if cues is not None:
            require(index + 1 < len(cues) and cues[index] <= when < cues[index + 1], 'outside cue')
        previous = when
        if info == SYNC:
            require(dirty and pressed == bool(active), 'incomplete frame or BTN_TOUCH mismatch')
            require(all(None not in positions[s] for s in active), 'unknown slot coordinate')
            points = {(s, tid): tuple(positions[s]) for s, tid in active.items()}
            if points:
                frames.append((when, points))
            else:
                require(frames, 'empty gesture')
                yield frames, when
                index += 1
                frames = []
            dirty = False
            changed.clear()
            continue
        dirty = True
        key = KEY.fullmatch(info)
        if key:
            require(pressed != bool(int(key[1])) and 'btn' not in changed, 'BTN_TOUCH transition')
            pressed = not pressed
            changed.add('btn')
            continue
        match = ABS.fullmatch(info)
        require(match, 'unknown event or lost sync')
        code, name, value = int(match[1]), match[2], int(match[3])
        require(code in AXES and name == AXES[code][0] and
                (-1 if code == 57 else 0) <= value <= AXES[code][1], 'axis value')
        if code == 47:
            slot = value
        elif code == 57:
            require(slot not in changed, 'multiple slot transitions in frame')
            changed.add(slot)
            if value == -1:
                require(slot in active, 'orphan release')
                del active[slot]
            else:
                require(slot not in active and value not in ids, 'tracking ID reuse')
                active[slot] = value
                ids.add(value)
                # Unchanged axes may be suppressed even on a new contact. Only
                # carry coordinates actually observed on THIS slot since open.
                positions.setdefault(slot, [None, None])
        elif code >= 48:
            require(slot in active, 'inactive slot')
            if code in (53, 54):
                positions[slot][code - 53] = value
    require(not dirty and not frames and not active and not pressed, 'unfinished gesture')


def distance(a, b):
    return max(abs(a[0] - b[0]) / 19040, abs(a[1] - b[1]) / 30400)


def region(point):
    x, y = point[0] / 19040, point[1] / 30400
    if .4 <= x <= .6 and .4 <= y <= .6:
        return 'C'
    if (x <= .2 or x >= .8) and (y <= .2 or y >= .8):
        return ('T' if y <= .2 else 'B') + ('L' if x <= .2 else 'R')
    return '-'


def measure(target, frames, release):
    keys = sorted(set().union(*(p.keys() for _, p in frames)))
    require(len(keys) == (2 if target == 'DUAL' else 1), target + ' contacts')
    overlap = [(t, p) for t, p in frames if len(p) == len(keys)]
    require(overlap and release > frames[0][0], target + ' overlap')
    start, first = overlap[0]
    _, last = overlap[-1]
    if target == 'DUAL':
        moving = sum(all(a[k] != b[k] for k in keys) and t1 > t0
                     for (t0, a), (t1, b) in zip(overlap, overlap[1:]))
        require(moving and all(distance(first[k], last[k]) >= .05 for k in keys), 'dual movement')
    elif target == 'SWIPE':
        points = [p[keys[0]] for _, p in overlap]
        require(len(set(points)) >= 4 and overlap[-1][0] > start and distance(points[0], points[-1]) >= .30
                and all(distance(a, b) <= .15 for a, b in zip(points, points[1:])), 'swipe trajectory')
    else:
        origin = first[keys[0]]
        require(region(origin) == target and all(distance(origin, p[keys[0]]) <= .05 for _, p in frames),
                target + ' tap')

    def coords(p):
        return ';'.join('%d,%d' % p[k] for k in keys)

    return [target, ','.join(f'{s}:{i}' for s, i in keys), len(frames), len(overlap),
            coords(first), coords(last), int((release - frames[0][0]) * 1000000)]


def sample(line, label):
    tag, uptime, wall, node = line.split(' ', 3)
    require(tag == label and re.fullmatch(r'\d{1,12}(?:\.\d{1,2})?', uptime) and
            re.fullmatch(r'\d{1,12}\.\d{9}', wall) and re.fullmatch(NODE, node), label + ' node or clock')
    return Decimal(uptime), Decimal(wall), node


def live_header(prefix):
    """Only the complete, quiet BEFORE + evtest header, not a readiness substring."""
    require(prefix.endswith(b'\n') and b'\r' not in prefix and len(prefix) <= 8192, 'live prefix')
    stream = iter(prefix.decode('ascii').split('\n')[:-1])
    sample(next(stream, ''), 'BEFORE')
    read_header(stream)
    require(next(stream, None) is None, 'input before first cue')


def cue_intervals(data, times):
    """Cross-check the same evtest stream against actual UI cue times before enabling text input."""
    first, *events, last, status = data.decode('ascii').splitlines()
    _, start, _ = sample(first, 'BEFORE')
    _, end, _ = sample(last, 'AFTER')
    require(status == 'END 124' and len(times) == len(TARGETS) + 1 and
            start <= times[0] and times[-1] < end, 'cue envelope')
    for target, (frames, release) in zip(TARGETS, gestures(iter(events), start, end, times), strict=True):
        measure(target, frames, release)


def receipt(args):
    root = args.root
    require((root / 'touch.rc').read_bytes() == b'0\n', 'touch SSH status')
    path = root / 'touch.log'
    require(0 < path.stat().st_size <= 8 * 1024**2 + 1024, 'touch size')
    raw = path.read_bytes()
    head, sep, body = raw.partition(b'\n')
    require(b'SHA256 ' in body, 'missing digest')
    data, tail = body.rsplit(b'SHA256 ', 1)
    require(sep and tail == hashlib.sha256(data).hexdigest().encode() + b'\n', 'touch digest')
    require(re.fullmatch(r'/tmp/d02-dpms\.[A-Za-z0-9]{10}', args.remote) and
            re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', args.boot_id) and
            int(args.boot_id.replace('-', ''), 16) and re.fullmatch(r'[0-9][a-zA-Z0-9._+-]+', args.uts)
            and re.fullmatch(r'card\d+-DSI-\d+', args.connector) and
            head.decode('ascii') == f'D02T1 {args.remote} {args.uts} {args.boot_id} {args.connector}', 'window')
    require(data.endswith(b'\nEND 124\n') and b'\r' not in data and b'\0' not in data, 'capture end')
    before, *events, after, _ = data.decode('ascii').split('\n')[:-1]

    t0, start, node = sample(before, 'BEFORE')
    t1, end, other = sample(after, 'AFTER')
    require(node == other, 'source changed')
    require(120 <= t1 - t0 <= 130 and 120 <= end - start <= 130 and abs(t1 - t0 - end + start) < 1,
            'touch duration')
    require(args.after.is_finite() and 0 <= args.after <= t0, 'touch before brightness restoration')
    if args.until is not None:
        require(args.until.is_finite() and t1 <= args.until, 'touch after DPMS start')
    rows = [measure(target, frames, release) for target, (frames, release) in
            zip(TARGETS, gestures(iter(events), start, end), strict=True)]
    digest = hashlib.sha256(raw).hexdigest()
    if args.until is not None and args.pin is not None:
        require(args.pin.read_bytes() == (digest + '\n').encode(), 'changed touch evidence')
    return rows, node.split()[0], t0, t1, digest


def report(out_path, evidence):
    rows, event, t0, t1, sha = evidence
    with out_path.open('x', encoding='ascii') as out:
        print('n\tevent\ttarget\tslot:id\tframes\tshared\tstart_xy\tend_xy\tusec\tverdict', file=out)
        for n, row in enumerate(rows, 1):
            print(n, event, *row, 'OFFLINE_ONLY', sep='\t', file=out)
    print(f'OFFLINE_ONLY taps=10 dual=1 swipe=1 before={t0} after={t1} sha256={sha}')
    print('UNVERIFIED physical operator, keyboard open/input/close, brightness direction, banding/flicker/half-panel')
