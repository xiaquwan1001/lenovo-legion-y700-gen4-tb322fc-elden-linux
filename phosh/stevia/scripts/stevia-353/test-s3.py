#!/usr/bin/env python3
"""Synthetic S3TRACE accounting cases, never a Phoc run or a protocol replay."""
import argparse
from pathlib import Path
import runpy

check = runpy.run_path(str(Path(__file__).with_name('check-s3.py')))['check']

# Raw role 62 and surface 60 deliberately recur across C1/G2, C1/G3 and C2.
BASE = '''begin
im 1 47
role 1 52 1
wire 1 48
new 1 1 52 48 1
detach 1 0 0 0 0 0
destroy 1 0 0 0 0 0
im-end 1 47
im 1 58
role 1 62 1
wire 1 60
new 2 1 62 60 2
'''
SEND = '''add 1 2 0 1 0
arm 1 0 1 1 70
send 2 2 0 0 0 29
ack 1 62 29
'''
OTHER = '''role 2 62 0
wire 2 60
new 3 2 62 60 2
add 1 3 1 2 70
send 3 2 0 0 0 31
ack 2 62 31
'''
PAY = '''wire 1 60
commit 2 2 0 29 29 0
match 2 2 0 29 29 0
notify 1 2 1 0 70
cancel 1 0 0 0 70
clear 2 2 0 0 29 0
'''
DIE = '''destroy 2 2 0 29 0 0
im-end 1 58
'''
G3 = '''im 1 57
role 1 62 1
wire 1 60
new 3 1 62 60 2
add 1 3 1 2 70
send 3 2 0 0 0 39
ack 1 62 39
wire 1 60
map 3 2 1 39 39 0
commit 3 2 1 39 39 0
match 3 2 1 39 39 0
notify 1 3 2 1 70
clear 3 2 1 0 39 0
'''
EXPIRE = '''timeout 1 0 1 1 70
abort 1 0 1 0 0
'''
MAPPED = (PAY.replace('wire 1 60\n', 'wire 1 60\nmap 2 2 1 29 29 0\n')
          .replace(' 2 2 0 ', ' 2 2 1 ') + '''add 2 2 0 1 0
arm 2 0 1 1 71
send 2 2 1 0 29 32
ack 1 62 32
''')
CLOSE = '''detach 2 0 1 32 29 0
unmap 2 0 0 32 29 0
destroy 2 0 0 32 29 0
im-end 1 58
'''
PAY32 = '''wire 1 60
commit 2 2 1 32 32 0
match 2 2 1 32 32 0
notify 2 2 1 0 71
cancel 2 0 0 0 71
clear 2 2 1 0 32 0
'''
paid_die = DIE.replace('29 0 0', '0 29 0')
other_pay = PAY.replace('1 0 70\ncancel 1 0 0 0 70', '2 1 70')
CASES = {
    'newim': (SEND+DIE+G3+EXPIRE, ['owner=G2', 'C1/G2/L2:29:dead', 'C1/G3/L3 2->1',
                                  'final=aborted', 'wires_after_ack=0', 'ever_mapped=0',
                                  'G2=dead', 'window=ack-no-commit']),
    'mapped': (SEND+MAPPED+CLOSE+'timeout 2 0 1 1 71\nabort 2 0 1 0 0\n',
               ['owner=G2', 'C1/G2/L2:32:dead', 'adds=2 notifies=1', 'mapped_at_send=1', 'destroy_output=0']),
    'other': (SEND+OTHER+other_pay+paid_die+EXPIRE, ['owner=other', 'C2/G0/L3:31:live',
                                                      'C1/G2/L2 2->1', 'final=notified', 'G2=absent']),
    'paid': (SEND+PAY+paid_die, ['final=notified', 'wires_after_ack=1', 'timeouts=0']),
    'mapped-paid': (SEND+MAPPED+PAY32+CLOSE.replace('32 29 0', '0 32 0'),
                    ['adds=2 notifies=2 final=notified', 'last=32', 'mapped_at_send=1',
                     'timeouts=0', 'window=one-commit-paid']),
    'replace': (SEND+'send 2 2 0 29 0 33\nack 1 62 33\n'+DIE.replace('29', '33')+EXPIRE,
                ['owner=G2', 'C1/G2/L2:33:dead', 'adds=1 notifies=0']),
    'during-commit': (SEND+'wire 1 60\ncommit 2 2 0 29 29 0\nsend 2 2 0 29 29 33\n'
                      + 'destroy 2 2 0 33 29 0\nim-end 1 58\n'+EXPIRE,
                      ['owner=G2', 'adds=1 notifies=0', 'last=33 raw=29', 'window=unmatched']),
    'neither': (DIE.replace('29', '0'), ['final=never-added', 'timeouts=0']),
    'live': (SEND+EXPIRE+DIE, ['owner=G2', 'G2=live', 'C1/G2/L2:29:live']),
    'newer': (SEND+'send 2 2 0 29 0 33\n'+DIE.replace('29', '33')+EXPIRE,
              ['last=33 raw=29', 'window=unmatched']),
    'both': (SEND+OTHER+DIE+'timeout 1 0 2 2 70\nabort 1 0 2 0 0\n',
             ['owner=multiple', 'C1/G2/L2:29:dead,C2/G0/L3:31:live']),
    'no-current': (SEND+'wire 1 60\ncommit 2 2 0 29 0 0\n'+DIE+EXPIRE,
                   ['owner=G2', 'wires_after_ack=1', 'final=aborted', 'window=wire-not-paid']),
}


def sample(name):
    return BASE + CASES[name][0]


def encode(body):
    us = 0
    for n, event in enumerate(body.splitlines(), 1):
        us += 3000000 if event.startswith('timeout') else 10
        yield f'S3TRACE {n} {us} {event}'


def test():
    total = 0
    for name, (_, tokens) in CASES.items():
        result = check(encode(sample(name)))
        if not all(token in '\n'.join(result) for token in tokens):
            raise AssertionError((name, tokens, result))
        print('sim', name, *[row for row in result if ' owner=' in row], result[-1])

    def reject(label, lines, reason):
        nonlocal total
        try:
            check(lines)
        except ValueError as exc:
            if reason not in str(exc):
                raise AssertionError((label, reason, exc)) from exc
            total += 1
        else:
            raise AssertionError('accepted '+label)

    for name, old, new, reason in [
        ('newim', 'im-end 1 47\n', '', 'overlapping IM'),
        ('newim', 'new 3 1', 'new 2 1', 'identity'),
        ('newim', 'role 1 62 1', 'role 1 62 0', 'G2'),
        ('newim', 'ack 1 62 39', 'ack 1 62 29', 'unknown/old ack'),
        ('newim', 'notify 1 3', 'notify 1 2', 'dead layer'),
        ('newim', 'timeout 1 0 1 1', 'timeout 1 0 2 2', 'before count'),
        ('newim', 'abort 1 0 1 0 0\n', '', 'incomplete'),
        ('mapped', 'arm 2 0 1 1 71', 'arm 1 0 1 1 71', 'transaction/timer'),
        ('mapped', 'detach 2 0 1 32 29 0\n', '', 'output/map'),
        ('mapped', 'unmap 2 0 0 32', 'unmap 2 0 0 29', 'pending mismatch'),
        ('mapped', 'timeout 2 0 1 1 71', 'timeout 2 0 1 1 70', 'transaction/timer'),
        ('no-current', 'commit 2 2 0 29 0 0', 'commit 2 2 0 29 29 0', 'missing current match'),
        ('paid', 'commit 2 2 0 29 29 0\n', '', 'invalid current'),
        ('paid', 'wire 1 60\ncommit 2 2 0 29 29 0', 'commit 2 2 0 29 29 0\nwire 1 60', 'invalid current'),
        ('paid', 'im-end 1 58\n', '', 'missing G2 IM end'),
        ('paid', 'match 2 2 0 29 29', 'match 2 2 0 29 28', 'invalid current'),
        ('paid', 'cancel 1 0 0 0 70\n', '', 'expected cancel'),
        ('paid', 'clear 2 2 0 0 29 0\n', '', 'pending mismatch'),
        ('other', 'wire 1 60\ncommit', 'wire 2 60\ncommit', 'invalid current'),
        ('other', 'notify 1 2', 'notify 1 3', 'foreign/late'),
        ('other', 'add 1 3 1 2', 'add 1 3 1 1', 'after count'),
        ('replace', 'send 2 2 0 29 0 33', 'add 1 2 1 2 70', 'duplicate add'),
        ('replace', 'ack 1 62 33', 'ack 2 62 33', 'unknown/dead'),
    ]:
        body = sample(name)
        if old not in body:
            raise AssertionError(old)
        reject(name+':'+old, encode(body.replace(old, new, 1)), reason)
    # A late current after abort could decrement a fresh transaction. Never
    # transfer that debit to the newer owner, even when global counts fit.
    stale = BASE+SEND+EXPIRE+OTHER.replace('1 3 1 2 70', '2 3 0 1 0\narm 2 0 1 1 71')
    reject('late', encode(stale+PAY.replace('1 2 1 0 70', '2 2 1 0 71')), 'stale match')
    reject('refused', encode(BASE+SEND+EXPIRE+'refused 1 2 0 0 0\n'), 'refused')
    reject('empty', [], 'incomplete')
    rows = list(encode(sample('newim')))
    for i in range(len(rows)-1):
        reject('gap '+str(i), rows[:i]+rows[i+1:], 'sequence/time gap')
    print(f'synthetic={len(CASES)} rejected={total}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--emit', choices=CASES, help='print one synthetic stream instead of testing')
    args = parser.parse_args()
    if args.emit:
        print(*encode(sample(args.emit)), sep='\n')
    else:
        test()
