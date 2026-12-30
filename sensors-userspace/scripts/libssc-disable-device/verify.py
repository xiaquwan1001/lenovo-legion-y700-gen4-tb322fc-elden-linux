#!/usr/bin/env python3
"""Replay the Y700 all-zero Control trace experiment, not a firmware specification.

python3 verify.py ARTIFACTS/device > cycles.tsv   # needs original *.log files
Reject missing, additional, mispaired or unexpected replies instead of treating
an absent TLV, a later report or a locally substituted value as a firmware zero.
"""
from hashlib import sha256
from pathlib import Path
import re
import sys


TYPES = {'accelerometer': 'accel', 'light': 'ambient_light', 'magnetometer': 'mag', 'compass': 'rotv'}
ARMS = ('base', 'fixed')
CASES = {f'{r}-{a}-{k}' for r in range(1, 4) for a in ARMS for k in (*TYPES, 'cycles', 'hold', 'short')}
CASES.update({'local-accelerometer', 'local-light'})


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
    require(len(blocks) == 2 * len(expected), 'Control count')
    for i, msg in enumerate(expected):
        request, reply = blocks[2*i:2*i+2]
        require('"none"' in request and '"response"' in reply, 'Control order')
        tx = one(r'transaction = (\d+)', request)
        require(tx == one(r'transaction = (\d+)', reply), 'transaction')
        data = tlv(request, 'Data', '01')
        # LE16 length, protobuf SUID (two fixed64 fields), fixed32 message ID.
        require(number(data[:2]) == len(data)-2 and data[2:5] == b'\x0a\x12\x09'
                and data[13] == 0x11 and data[22] == 0x15, 'request layout')
        require(number(data[23:27]) == msg, f'expected message {msg}')
        if msg != 512:
            require((number(data[14:22]), number(data[5:13])) == uid, 'SUID mismatch')
        client = tlv(reply, 'Client ID', '10')
        result, response = tlv(reply, 'Result', '02'), tlv(reply, 'Response', '11')
        require(len(client) == 8 and result == bytes(4) and response == bytes(4),
                f'tx={tx} msg={msg} result={result.hex()} response={response.hex()}')
        yield (tx, number(client), msg, number(result), number(response))


def parse(name, text):
    local = name.startswith('local-')
    kind = name.split('-')[-1]
    sensor = kind if kind in TYPES else 'accelerometer'
    mode = 'cycles' if local or kind == 'cycles' else 'hold' if kind == 'hold' else 'once'
    lib = r'\./ssc-local' if local else r'/tmp/ssc-ab\.\w+/' + name.split('-')[1] + r'/libssc\.so\.2'
    one(f'^START sensor={sensor} mode={mode} lib={lib}$', text)
    require(not re.search(r'CRITICAL|WARNING|Message 130 for sensor|^EVENT', text, re.M), 'unexpected event')
    uid = tuple(map(int, one(f'^TARGET type={TYPES[sensor]} h=([0-9]+) l=([0-9]+)$', text)))
    sample = f'Message 1025 for sensor {uid[0]} {uid[1]}\n'
    pre, *cycles = text.split('BEGIN cycle=')
    require(len(cycles) == (3 if mode == 'cycles' else 1), 'cycle count')
    seen = list(controls(pre, [512, 512, 1], uid))
    client = seen[0][1]
    for i, part in enumerate(cycles, 1):
        require(part.startswith(f'{i} us='), 'cycle index')
        live, closing = part.split('\nCLOSE us=')
        wait, post = closing.split('\nRETURN us=')
        enable, = controls(live, [514 if sensor == 'light' else 513], uid)
        disable, = controls(wait, [10], uid)
        seen.extend((enable, disable))
        require('"Control" (0x0020)' not in post, 'unexpected late Control')
        opened = int(one(r'^OPEN us=(\d+)$', live))
        n, last = map(int, one(r'^LIVE samples=(\d+) last=(\d+) errors=0$', live))
        close = int(wait.splitlines()[0])
        ret = int(post.split()[0])
        end, flight, after = map(int, one(r'^END us=(\d+) inflight=(\d+) post=(\d+) errors=0$', post))
        require(0 < last <= close and opened < close < ret and end-ret >= 500000, 'timing')
        require(live.count(sample) == n > 0 and wait.count(sample) == flight and post.count(sample) == after == 0,
                'measurement count')
        require(wait.rfind(sample) < wait.index('received generic response'), 'measurement after reply')
        sub = [1, 7, 1][i-1] if local else '-'
        if local:
            require(wait.count('LOCAL ') == 1 and f'LOCAL raw=0 substitute={sub}\n' in wait, 'local substitute')
            status = f'0 domain=ssc-client code=2 error=SSC disable request failed: response {sub}'
        else:
            require('LOCAL ' not in part, 'instrumentation in normal arm')
            status = '1 domain=- code=0 error=none'
        require(post.splitlines()[0] == f'{ret} ok={status}', 'close result')
        yield dict(case=name, cycle=i, type=TYPES[sensor], client=client, open_tx=enable[0], enable=enable[2],
                   close_tx=disable[0], disable=disable[2], result=disable[3], response=disable[4], local=sub,
                   ok=int(status[0]), live=n, inflight=flight, post=after, close_us=ret-close,
                   observed_us=end-ret, opened=opened, last=last, returned=ret, uid=uid)
    require(len({x[0] for x in seen}) == len(seen) and all(x[1] == client for x in seen), 'client/tx')


def main(directory):
    hashes = {file: digest for digest, file in (s.split() for s in (directory/'traces.sha256').read_text().splitlines())}
    require(set(hashes) == {name+'.log' for name in CASES}, 'trace manifest')
    run = (directory/'run.txt').read_text()
    require(run.endswith('run_rc=0\n') and sorted(re.findall(r'^CASE (\S+) rc=0$', run, re.M)) == sorted(CASES),
            'incomplete run')
    require((directory/'pre.txt').read_bytes() == (directory/'post.txt').read_bytes(), 'state changed')
    require((directory/'cleanup.txt').read_text().strip() == 'TMP_CLEAN=1', 'tmpfs')
    require('screen_off=1\n' in (directory/'restore/screen-teardown.txt').read_text(), 'screen')
    rows = []
    for name in sorted(CASES):
        raw = (directory/(name+'.log')).read_bytes()
        require(sha256(raw).hexdigest() == hashes[name+'.log'], name)
        text = raw.decode()
        lines = re.findall(r'^(?:START|TARGET|BEGIN|OPEN|LIVE|CLOSE|LOCAL|RETURN|END) .*$', text, re.M)
        require('CASE '+name+' rc=0\n'+'\n'.join(lines)+'\n' in run, f'{name}: run vs raw')
        try:
            rows.extend(parse(name, text))
        except ValueError as e:
            raise ValueError(f'{name}: {e}') from e
    by_case = {row['case']: row for row in rows}
    for row in rows:
        gap = '-'
        if row['case'].endswith('-hold'):
            r, arm, _ = row['case'].split('-')
            other = 'base' if arm == 'fixed' else 'fixed'
            peer = by_case[f'{r}-{other}-short']
            require(row['uid'] == peer['uid'] and row['client'] != peer['client'], 'client isolation')
            require(row['opened'] < peer['opened'] < peer['returned'] < row['last'], 'overlap')
            gap = row['last'] - peer['returned']
        row['peer_gap_us'] = gap
    columns = [k for k in rows[0] if k not in ('uid', 'opened', 'last', 'returned')]
    print(*columns, sep='\t')
    for row in rows:
        print(*(row[k] for k in columns), sep='\t')


if __name__ == '__main__':
    main(Path(sys.argv[1]))
