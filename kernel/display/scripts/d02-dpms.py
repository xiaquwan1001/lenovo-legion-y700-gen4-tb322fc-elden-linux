#!/usr/bin/env python3
"""Offline D02 brightness and DPMS evidence check only. Never runs the probe or signs off D02."""
import argparse
import csv
from decimal import Decimal
from pathlib import Path
import re
import runpy
import sys

ROUNDS = 20
UINT = r'(?:0|[1-9][0-9]*)'
TIME = r'[0-9]+(?:\.[0-9]+)?'
BOOT = r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'
# Literal, case-sensitive grep -c patterns used in g1-22-dpms-test.sh.
COUNTERS = {'VBLANK': 'vblank timeout', 'PPM': 'PPM init failed',
            'DPU_WAIT': 'wait for commit done returned -110'}
# A new mention needs review even if the message doesn't say "error".
WATCH = {'PLL': r'pll', 'PIXEL': r'pixel|pix[ _-]*(?:clk|clock|rate|src|div)|pclk|dot[ _-]?clock',
         'VBLANK': r'v[ _-]?blank|wait for commit done returned -110', 'PPM': COUNTERS['PPM']}

GPU = r'gpu|adreno|a8[0-9x]+|gmu|gen8|\bmsm\b|hfi'
FAULT = r'reset|hang|lockup|recover|fault|time[ _-]*out|timed[ _-]*out|watchdog|error|failed|did not'
GPU_WATCH = (fr'(?:{GPU}).*(?:{FAULT})|(?:{FAULT}).*(?:{GPU})|'
             r'hangcheck|perfcounter flush timed out|message .* timed out waiting for response')


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def lines(path):
    try:
        data = path.read_bytes().decode('utf-8')
    except OSError as exc:
        raise ValueError(f'{path.name}: {exc.strerror}') from exc
    require(data.endswith('\n') and '\x00' not in data and '\r' not in data,
            f'{path.name}: empty, incomplete or non-LF text')
    return data[:-1].split('\n')


def probe(path, connector, backlight, rows, expected_uts, expected_boot):
    stream = iter(enumerate(lines(path), 1))

    def take(pattern):
        number, line = next(stream, ('EOF', ''))
        match = re.fullmatch(pattern, line)
        require(match, f"probe.log:{number} expected {pattern.split('(')[0].rstrip('=')}")
        return match.groups()

    def field(key, pattern):
        return take(f'{key}=({pattern})')[0]

    def counts(prefix):
        return {key: int(field(prefix + '_' + key, UINT)) for key in COUNTERS}

    require(re.fullmatch(r'card[0-9]+-DSI-[0-9]+', connector), 'invalid connector')
    require(re.fullmatch(r'[A-Za-z0-9_][A-Za-z0-9_.:-]*', backlight) and backlight != 'na',
            'invalid backlight')
    uts = field('UNAME', r'\S+')
    boot = field('BOOT_ID', BOOT)
    require(int(boot.replace('-', ''), 16), 'empty boot identity')
    require(uts == expected_uts and boot == expected_boot, 'wrong window identity')
    start = Decimal(field('UPTIME_BEFORE', TIME))
    take('CONN=' + connector.split('-', 1)[1])
    take('DRM_CONNECTOR=' + connector)
    take('BACKLIGHT=' + re.escape(backlight))
    take('DPMS_BEFORE=On')
    take('BL_POWER_BEFORE=0')
    field('PHOC_PID', r'[1-9][0-9]*')
    take('WAYLAND_DISPLAY=wayland-0')
    base = counts('BASE')
    for i in range(1, ROUNDS + 1):
        pair = []
        for phase in ('OFF', 'ON'):
            pair.extend(take(fr'CYCLE_{i}_{phase}_RC=({UINT}) {phase}_DPMS=(\S+) '
                             fr'{phase}_BL_POWER=(\S+)'))
        rows.append((i, connector, backlight, *pair))
        for key, value, wanted in zip(('OFF_RC', 'OFF_DPMS', 'OFF_BL_POWER', 'ON_RC',
                                       'ON_DPMS', 'ON_BL_POWER'), pair,
                                      ('0', 'Off', '4', '0', 'On', '0')):
            require(value == wanted, f'CYCLE_{i}_{key}={value} expected {wanted}')
    after = counts('AFTER')
    for key in COUNTERS:
        require(base[key] == after[key], f'{key} {base[key]}->{after[key]}')
    take('FINAL_OFF_RC=0')
    take('FINAL_DPMS=Off')
    take('FINAL_BL_POWER=4')
    take('SCREEN_TEARDOWN=PASS')
    end = Decimal(field('UPTIME_AFTER', TIME))
    take('DONE')
    require(next(stream, None) is None, 'extra data after DONE')
    require(end - start >= ROUNDS * (5 + 3), 'short uptime interval')
    return boot, start, end, base


def snapshot(path, phase):
    header, *body = lines(path)
    match = re.fullmatch(fr'{phase} boot_id=({BOOT}) uptime=({TIME}) rc=0', header)
    require(match and body, f'{path.name}: insufficient snapshot evidence')
    uptime = Decimal(match[2])
    record = re.compile(fr'\[ *({TIME})\] +\S.*')
    for index, line in enumerate(body):
        # The real D01 rings include isolated blank lines. Retain them in the
        # exact prefix and line numbers, but never accept arbitrary continuations.
        if line == '' and 0 < index < len(body) - 1 and body[index - 1] and body[index + 1]:
            continue
        i = index + 2
        stamp = record.fullmatch(line)
        require(stamp, f'{path.name}:{i} invalid record')
        if phase == 'BEFORE':
            # /proc/uptime is truncated to centiseconds, unlike printk timestamps.
            require(Decimal(stamp[1]) < uptime + Decimal('0.01'), f'{path.name}:{i} future record')
    return match[1], uptime, body


def brightness(args):
    """Read the guard's small, inline SSH receipt, independently of DPMS."""
    root = args.bundle.parent
    remote, gpu, original, cookie = args.brightness
    require(re.fullmatch(r'/tmp/d02-dpms\.[a-zA-Z0-9]{10}', remote) and
            re.fullmatch(r'renderD[0-9]+', gpu) and re.fullmatch(r'card[0-9]+-DSI-[0-9]+', args.connector)
            and args.backlight == 'aw99706-backlight' and re.fullmatch(r'[0-9]+:[0-9]+', cookie)
            and re.fullmatch(r'[1-9][0-9]{0,3}', original) and int(original) <= 4095, 'light inventory')
    require(lines(root / 'brightness.rc') == ['0'], 'brightness.rc')
    rows = lines(root / 'brightness.log')
    window = ' '.join((remote, args.uts, args.boot_id, args.connector, args.backlight, gpu, original, cookie))
    require(len(rows) == 7 and rows[0] == 'D02B1 ' + window and rows[-1] == 'END 0 0', 'light receipt')
    boot, when, _ = snapshot(args.render_after, 'AFTER')
    require(boot == args.boot_id, 'light boot')
    values = [('BASE', original), ('LOW', '512'), ('MID', '2048'), ('HIGH', '3072'), ('RESTORED', original)]
    result = ['stage\ttarget\tbrightness\tactual_brightness\tmax_brightness\tdpms\tbl_power\tuptime\tverdict']
    for line, (stage, value) in zip(rows[1:-1], values, strict=True):
        expected = f'{stage} {value} {value} {value} 4095 On 0 '
        require(line.startswith(expected) and re.fullmatch(TIME, line[len(expected):]), f'light {stage}')
        stamp = Decimal(line[len(expected):])
        require(stamp >= when + (0 if stage == 'BASE' else 1), f'light clock {stage}')
        when = stamp
        result.append(line.replace(' ', '\t') + '\tOFFLINE_ONLY')
    return when, '\n'.join(result) + '\n'


def touch(args, light_end, until=None):
    module = runpy.run_path(str(Path(__file__).with_name('d02-touch.py')))
    pin = args.bundle.parent / 'touch.sha256'
    evidence = module['receipt'](argparse.Namespace(
        root=args.bundle.parent, remote=args.brightness[0], connector=args.connector,
        uts=args.uts, boot_id=args.boot_id, after=light_end, until=until, pin=pin))
    if args.touch_only:
        with pin.open('x', encoding='ascii') as out:
            print(evidence[-1], file=out)
        module['report'](args.out, evidence)


def difference(root, probe_boot, start, end, base, render_after=None, light_end=None):
    boot, t0, before = snapshot(root / 'before.log', 'BEFORE')
    other, t1, after = snapshot(root / 'after.log', 'AFTER')
    require(probe_boot == boot == other and t0 <= start and end <= t1, 'boot or coverage mismatch')
    require(after[:len(before)] == before, 'kernel prefix lost or changed')
    for key, literal in COUNTERS.items():
        n = sum(literal in line for line in before)
        require(n == base[key], f'BASE_{key}={base[key]} independent={n}')
    # Probe AFTER_* precedes teardown. Check the outer tail including teardown.
    watch = WATCH
    if render_after:
        prior_boot, prior_end, prior = snapshot(render_after, 'AFTER')
        require(prior_boot == boot and prior_end <= t0 and before[:len(prior)] == prior,
                'discontinuity between render and DPMS')
        require(light_end is None or light_end <= t0, 'discontinuity between brightness and DPMS')
        # Include messages from the transfer and review gap, not just the cycles.
        before = prior
        watch = {**WATCH, 'GPU': GPU_WATCH,
                 'TOUCH': fr'(?:nvt36|novatek|a90000[.]spi|spi[0-9]+[.]0).*(?:{FAULT})',
                 'BACKLIGHT': fr'(?:aw99706|backlight).*(?:{FAULT})|(?:{FAULT}).*(?:aw99706|backlight)'}
    tail = after[len(before):]
    hits = {}
    for key, pattern in watch.items():
        rx = re.compile(pattern, re.I)
        hits[key] = [i for i, line in enumerate(tail, len(before) + 2) if rx.search(line)]
    print('new_mentions', *(f'{k}={len(v)}' for k, v in hits.items()))
    for key, numbers in hits.items():
        if numbers:
            raise ValueError(f'{key} review after.log:{numbers[0]}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('bundle', type=Path, help='probe.log, probe.rc, before.log, after.log')
    parser.add_argument('--uts', required=True, help='expected kernel release from the window')
    parser.add_argument('--boot-id', required=True, help='expected boot ID from the window')
    parser.add_argument('--connector', required=True, help='expected full cardN-DSI-M')
    parser.add_argument('--backlight', required=True, help='expected backlight basename')
    parser.add_argument('--render-after', type=Path, help='require contiguous evidence from prior load')
    parser.add_argument('--brightness', nargs=4, metavar=('REMOTE', 'GPU', 'ORIGINAL', 'COOKIE'),
                        help='also verify brightness.log and brightness.rc next to BUNDLE')
    parser.add_argument('--brightness-only', action='store_true', help='check before allowing touch')
    parser.add_argument('--touch', action='store_true', help='require touch receipt after brightness')
    parser.add_argument('--touch-only', action='store_true', help='check before allowing DPMS')
    parser.add_argument('--out', type=Path, help='new TSV, default BUNDLE/dpms.tsv for cycle checks')
    args = parser.parse_args()
    if args.brightness and not args.render_after:
        parser.error('brightness needs --render-after')
    if (args.touch_only and not args.touch) or (args.touch and (not args.brightness or args.brightness_only)):
        parser.error('touch needs --brightness and --touch')
    if args.touch_only:
        if not args.out:
            parser.error('--touch-only needs --out')
        try:
            touch(args, brightness(args)[0])
        except (ValueError, OSError) as exc:
            print('REJECT', exc, file=sys.stderr)
            return 1
        return 0
    if args.brightness_only:
        if not args.brightness or not args.out:
            parser.error('--brightness-only needs --brightness and --out')
        try:
            _, report = brightness(args)
            with args.out.open('x', encoding='utf-8') as out:
                out.write(report)
        except (ValueError, OSError) as exc:
            print('REJECT', exc, file=sys.stderr)
            return 1
        print('OFFLINE_ONLY brightness=3/3 restored=1')
        return 0
    root = args.bundle
    rows, rc, reason = [], 'unknown', ''
    try:
        codes = lines(root / 'probe.rc')
        require(len(codes) == 1 and re.fullmatch(UINT, codes[0]) and int(codes[0]) <= 255,
                'invalid probe.rc')
        rc = codes[0]
        evidence = probe(root / 'probe.log', args.connector, args.backlight, rows,
                         args.uts, args.boot_id)
        require(rc == '0', f'probe.rc={rc}')
        last = brightness(args)[0] if args.brightness else None
        difference(root, *evidence, args.render_after, last)
        if args.touch:
            touch(args, last, snapshot(root / 'before.log', 'BEFORE')[1])
    except (ValueError, OSError) as exc:
        reason = str(exc)
    verdict = 'REJECT' if reason else 'OFFLINE_ONLY'
    try:
        with (args.out or root / 'dpms.tsv').open('x', encoding='utf-8', newline='') as out:
            writer = csv.writer(out, delimiter='\t', lineterminator='\n')
            writer.writerow('cycle connector backlight off_rc off_dpms off_bl_power on_rc '
                            'on_dpms on_bl_power probe_rc bundle_verdict'.split())
            for row in rows:
                writer.writerow((*row, rc, verdict))
    except OSError as exc:
        print('TSV write failed:', exc.strerror, file=sys.stderr)
        return 2
    print(f'{verdict} parsed_pairs={len(rows)}/{ROUNDS} probe_rc={rc}', reason,
          file=sys.stderr if reason else sys.stdout)
    return int(bool(reason))


if __name__ == '__main__':
    sys.exit(main())
