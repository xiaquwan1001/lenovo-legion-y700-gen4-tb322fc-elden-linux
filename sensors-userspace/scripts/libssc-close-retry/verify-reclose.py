#!/usr/bin/env python3
"""Verify the Y700 libssc repeat-close device A/B logs, not firmware semantics.

python3 verify-reclose.py ARTIFACTS/device > cycles.tsv   # needs original *.log
Every disable reply is decoded from the raw QMI trace: real firmware here, no
mock server. Expected GLib criticals (base arms) and strict-mode SIGTRAP are
rejected if missing; unexpected warnings, late Controls or nonzero replies fail.
"""
from hashlib import sha256
from pathlib import Path
import re
import sys

TYPES = {'accelerometer': 'accel', 'light': 'ambient_light',
         'magnetometer': 'mag', 'compass': 'rotv'}
ARMS = ('main-base', 'main-clear', 'svc-base', 'svc-clear')
BASE = ('main-base', 'svc-base')
SENSORS = tuple(TYPES)
STRICT_SENSORS = ('accelerometer', 'light')
ROUNDS = (1, 2, 3)
CASES = {}
for r in ROUNDS:
    for s in SENSORS:
        for a in ARMS:
            CASES[f'{r}-{a}-{s}'] = (r, a, s, False)
    for s in STRICT_SENSORS:
        for a in ARMS:
            CASES[f'{r}-strict-{a}-{s}'] = (r, a, s, True)
ENABLE = {'light': 514, 'accelerometer': 513, 'magnetometer': 513, 'compass': 513}
MARKER = re.compile(r'^(START |TARGET |BEGIN cycle=|OPEN us=|LIVE |CLOSE n=|RETURN |DRAIN |END |EVENT )', re.M)


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def one(pattern, text):
    matches = re.findall(pattern, text, re.M)
    require(len(matches) == 1, f'{pattern}: {matches[:2]}')
    return matches[0]


def tlv(block, label, tag):
    length, hexdata = one(r'type += "' + label + r'" \(0x' + tag + r'\)\n<<<<<< +length += (\d+)\n'
                          r'<<<<<< +value += ([0-9A-F:]+)$', block)
    data = bytes.fromhex(hexdata.replace(':', ''))
    require(len(data) == int(length), label)
    return data


def number(b):
    return int.from_bytes(b, 'little')


def controls(text, expected, uid):
    blocks = [b.split('\n\n', 1)[0] for b in text.split('<<<<<< QMI:\n')[1:]]
    blocks = [b for b in blocks if '"Control" (0x0020)' in b]
    require(len(blocks) == 2 * len(expected), f'Control count {len(blocks)} != {2*len(expected)}')
    out = []
    for i, msg in enumerate(expected):
        request, reply = blocks[2*i:2*i+2]
        require('"none"' in request and '"response"' in reply, 'Control order')
        tx = one(r'transaction = (\d+)', request)
        require(tx == one(r'transaction = (\d+)', reply), 'transaction')
        data = tlv(request, 'Data', '01')
        require(number(data[:2]) == len(data)-2 and data[2:5] == b'\x0a\x12\x09'
                and data[13] == 0x11 and data[22] == 0x15, 'request layout')
        require(number(data[23:27]) == msg, f'expected message {msg}')
        if msg != 512:
            require((number(data[14:22]), number(data[5:13])) == uid, 'SUID mismatch')
        client = tlv(reply, 'Client ID', '10')
        result, response = tlv(reply, 'Result', '02'), tlv(reply, 'Response', '11')
        require(len(client) == 8 and result == bytes(4) and response == bytes(4),
                f'tx={tx} msg={msg} result={result.hex()} response={response.hex()}')
        out.append((int(tx), number(client), msg, number(result), number(response)))
    return out


def chunks(text):
    idx = [m.start() for m in MARKER.finditer(text)]
    require(idx and text[idx[0]:].startswith('START '), 'START marker')
    return [text[idx[i]:idx[i+1] if i+1 < len(idx) else len(text)] for i in range(len(idx))]


def first_line(chunk):
    return chunk.split('\n', 1)[0]


def parse_run(name, meta, text, rc):
    rnd, arm, sensor, strict = meta
    base = arm in BASE
    require('Message 130' not in text and not re.search(r'^EVENT ', text, re.M), 'event')
    glib = one(r'^START sensor=' + sensor + r' lib=/tmp/ssc-reclose\.\w+/' + re.escape(arm) +
               r'/libssc\.so\.2 glib=(\d+\.\d+\.\d+)$', text)
    uid = tuple(map(int, one(f'^TARGET type={TYPES[sensor]} h=([0-9]+) l=([0-9]+)$', text)))
    critical = re.findall(r'^.*GLib-GObject-CRITICAL.*has no handler with id.*$', text, re.M)
    warnings = re.findall(r'^.*(?:WARNING|CRITICAL).*$', text, re.M)
    parts = chunks(text)
    lines = [first_line(c) for c in parts]
    require(lines[0].startswith('START sensor='), 'start order')
    require(lines[1].startswith('TARGET type='), 'target order')
    begins = [i for i, l in enumerate(lines) if l.startswith('BEGIN cycle=')]
    opens = [i for i, l in enumerate(lines) if l.startswith('OPEN us=')]
    lives = [i for i, l in enumerate(lines) if l.startswith('LIVE ')]
    closes1 = [i for i, l in enumerate(lines) if l.startswith('CLOSE n=1 us=')]
    rets = [i for i, l in enumerate(lines) if l.startswith('RETURN ')]
    closes2 = [i for i, l in enumerate(lines) if l.startswith('CLOSE n=2 us=')]
    drains = [i for i, l in enumerate(lines) if l.startswith('DRAIN us=')]
    ends = [i for i, l in enumerate(lines) if l.startswith('END us=')]

    pre = text[:text.index(lines[2])]
    seen = controls(pre, [512, 512, 1], uid)
    require(begins and begins[0] == 2, f'begin {begins}')
    row = dict(case=name, round=rnd, strict=int(strict), arm=arm, sensor=sensor, glib=glib,
               rc=rc, critical=len(critical))

    if strict and base:
        require(rc == 134, f'strict base rc {rc}')
        require(len(begins) == 1 and len(opens) == 1 and len(lives) == 1
                and len(closes1) == 1 and len(rets) == 1 and len(closes2) == 1
                and not drains and not ends, 'strict base marker counts')
        require(begins[0] < opens[0] < lives[0] < closes1[0] < rets[0] < closes2[0] == len(lines) - 1,
                'strict base marker order')
        live1 = re.fullmatch(r'LIVE raw=([1-9][0-9]*) public=([1-9][0-9]*)', lines[lives[0]])
        require(live1, f'LIVE count {lines[lives[0]]}')
        require(re.fullmatch(r'RETURN us=\d+ ok=1 error=none', lines[rets[0]]), 'RETURN ok')
        en1 = controls(parts[begins[0]], [ENABLE[sensor]], uid)
        d1 = controls(parts[closes1[0]], [10], uid)
        seen.extend(en1 + d1)
        require(len(critical) == 1 and len(warnings) == 1,
                f'strict base critical {len(critical)}/{len(warnings)}')
        require(re.search(r'GLib-GObject-CRITICAL.*has no handler with id', parts[closes2[0]]),
                'critical placement')
        require(controls(parts[closes2[0]], [], uid) == [], 'no second disable')
        for i, l in enumerate(lines):
            if i in (0, 1, begins[0], closes1[0]) or i == closes2[0]:
                continue
            require('"Control" (0x0020)' not in parts[i], f'unexpected Control in {l[:30]}')
        row.update(live1_raw=int(live1.group(1)), live1_public=int(live1.group(2)),
                   live2_raw='-', live2_public='-', enable_msg=en1[0][2], close1=d1[0],
                   close2=None, close3=None, strict_trap=1)
        return row, seen, uid

    require(len(begins) == 2 and len(opens) == 2 and len(lives) == 2 and len(closes1) == 2,
            'cycle markers')
    require(len(rets) == 3 and len(closes2) == 1 and len(drains) == 2 and len(ends) == 2,
            'close markers')
    require(begins[0] < opens[0] < lives[0] < closes1[0] < rets[0] < closes2[0] < rets[1]
            < drains[0] < ends[0] < begins[1] < opens[1] < lives[1] < closes1[1] < rets[2]
            < drains[1] < ends[1], 'marker order')
    live1 = re.fullmatch(r'LIVE raw=([1-9][0-9]*) public=([1-9][0-9]*)', lines[lives[0]])
    live2 = re.fullmatch(r'LIVE raw=([1-9][0-9]*) public=([1-9][0-9]*)', lines[lives[1]])
    require(live1 and live2, f'LIVE counts {lines[lives[0]]} / {lines[lives[1]]}')
    require(all(re.fullmatch(r'RETURN us=\d+ ok=1 error=none', lines[i]) for i in rets), 'RETURN ok')
    row.update(live1_raw=int(live1.group(1)), live1_public=int(live1.group(2)),
               live2_raw=int(live2.group(1)), live2_public=int(live2.group(2)))
    en1 = controls(parts[begins[0]], [ENABLE[sensor]], uid)
    d1 = controls(parts[closes1[0]], [10], uid)
    seen.extend(en1 + d1)
    row.update(enable_msg=en1[0][2], close1=d1[0], close2=None, close3=None, strict_trap=0)

    if strict:
        require(rc == 0, f'strict clear rc {rc}')
    else:
        require(rc == 0, f'default rc {rc}')
    d2 = controls(parts[closes2[0]], [10], uid)
    seen.extend(d2)
    row.update(close2=d2[0])
    if base:
        require(len(critical) == 1 and len(warnings) == 1, f'base crit/warn {len(critical)}/{len(warnings)}')
        require(re.search(r'GLib-GObject-CRITICAL.*has no handler with id', parts[closes2[0]]),
                'critical placement between CLOSE n=2 and disable')
    else:
        require(not critical and not warnings, f'unexpected warning/critical {warnings[:1]}')
    en2 = controls(parts[begins[1]], [ENABLE[sensor]], uid)
    d3 = controls(parts[closes1[1]], [10], uid)
    seen.extend(en2 + d3)
    row.update(close3=d3[0])
    require(all(re.fullmatch(r'END us=\d+ raw=0 public=0 events=0', lines[i]) for i in ends), 'end line')
    allowed = {begins[0], closes1[0], closes2[0], begins[1], closes1[1]}
    for i, l in enumerate(lines):
        if i in allowed or i in (0, 1):
            continue
        require('"Control" (0x0020)' not in parts[i], f'unexpected Control in {l[:30]}')
    return row, seen, uid


def main(directory):
    directory = Path(directory)
    hashes = {f: h for h, f in (s.split() for s in (directory/'traces.sha256').read_text().splitlines())}
    require(set(hashes) == {n+'.log' for n in CASES}, 'trace manifest')
    run = (directory/'run.txt').read_text()
    require(run.endswith('run_rc=0\n'), 'run tail')
    require('TABLET_CASES_PASS=72\n' in run, 'tablet pass count')
    found = dict((n, int(rc)) for n, rc in re.findall(r'^CASE (\S+) rc=(\d+)$', run, re.M))
    require(set(found) == set(CASES) and len(found) == 72, 'run CASE set')
    require((directory/'pre.txt').read_bytes() == (directory/'post.txt').read_bytes(), 'state changed')
    require((directory/'cleanup.txt').read_text().strip() == 'TMP_CLEAN=1', 'tmpfs')
    require('screen_off=1\n' in (directory/'restore'/'screen-teardown.txt').read_text(), 'screen')
    identity = (directory/'identity.txt').read_text()
    for path in ['reclose', 'tablet.sh', 'main-base/libssc.so.2', 'main-clear/libssc.so.2',
                 'svc-base/libssc.so.2', 'svc-clear/libssc.so.2']:
        require(f'{path}: OK' in run and f'{path}: OK' in identity, f'sums {path}')
    info = (directory.parent/'build-info.txt').read_text()
    sums_sha = one(r'^bundle sums file sha256: ([0-9a-f]{64})$', info)
    require(sums_sha + '  sums' in identity, 'identity sums hash')

    rows, total_controls, msg_counts = [], 0, {}
    for name in sorted(CASES):
        meta = CASES[name]
        raw = (directory/(name+'.log')).read_bytes()
        require(sha256(raw).hexdigest() == hashes[name+'.log'], name)
        row, seen, uid = parse_run(name, meta, raw.decode(), found[name])
        txs = [x[0] for x in seen]
        require(len(set(txs)) == len(txs), f'{name}: duplicate tx')
        require(len({x[1] for x in seen}) == 1, f'{name}: client id changed')
        for tx, client, msg, result, response in seen:
            require(result == 0 and response == 0,
                    f'{name}: nonzero firmware reply tx={tx} msg={msg} {result}/{response}')
            msg_counts[msg] = msg_counts.get(msg, 0) + 1
        total_controls += len(seen)
        rows.append(row)
    require(msg_counts.get(512) == 144 and msg_counts.get(1) == 72, f'discovery {msg_counts}')
    require(msg_counts.get(513, 0) + msg_counts.get(514, 0) == 132, f'enable {msg_counts}')
    require(msg_counts.get(10) == 192, f'disable {msg_counts}')
    require(total_controls == 540, f'total controls {total_controls}')

    def fmt(c):
        return '-' if c is None else f'tx={c[0]} msg={c[2]} res={c[3]} resp={c[4]}'

    columns = ['case', 'round', 'strict', 'arm', 'sensor', 'glib', 'rc', 'critical', 'enable_msg',
               'close1', 'close2', 'close3', 'live1_raw', 'live1_public', 'live2_raw', 'live2_public',
               'strict_trap']
    print(*columns, sep='\t')
    for row in rows:
        out = dict(row)
        for k in ('close1', 'close2', 'close3'):
            out[k] = fmt(out.get(k))
        print(*(out.get(k, '-') for k in columns), sep='\t')
    print(f'# total_control_pairs={total_controls} msg_counts={dict(sorted(msg_counts.items()))}',
          file=sys.stderr)


if __name__ == '__main__':
    main(Path(sys.argv[1]))
