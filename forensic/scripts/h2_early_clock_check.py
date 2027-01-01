#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check B11 clock controls and compare four journal endpoints."""
import hashlib
import json
import re
from uuid import UUID

import h2_early_unit_udevd as b6
from h2_early_samples import UNIT, project
from h2_early_unit import need

J = '__MONOTONIC_TIMESTAMP'
SEQ = '__SEQNUM'
DOMAIN = '__SEQNUM_ID'
ID = '[0-9a-f]{32}'
GUARD_US = 2  # Each microsecond field gets one full quantum. Not a scheduling margin.
JOURNAL_START = 'f77379a8490b408bbe5f6940505a777b'
JOB_START = '7d4958e842da4a758f6c1cdc7b36dcc5'
JOB_DONE = '39f53479d3a045ac8e11786248231fbf'


def sha(text):
    return hashlib.sha256(text.encode()).hexdigest()


def one(items, name):
    need(len(items) == 1, 'missing or repeated ' + name)
    return items[0]


def match(pattern, text):
    return one(re.findall('^' + pattern + '$', text, re.M), pattern)


def unique(items):
    data = dict(items)
    need(len(data) == len(items), 'duplicate JSON field')
    return data


def decode(raw):
    need(raw.endswith('\n'), 'truncated journal export')
    rows = [json.loads(line, object_pairs_hook=unique) for line in raw.splitlines()]
    need(all(isinstance(r, dict) and isinstance(r.get('MESSAGE'), str) for r in rows), 'invalid record')
    return rows


def number(s):
    need(isinstance(s, str) and re.fullmatch('[1-9][0-9]{0,19}', s) and int(s) < 1 << 64,
         'invalid positive timestamp or sequence')
    return int(s)


def classify(obs, rows, domain):
    """A selected continuous prefix, not a claim that a live journal is complete."""
    need(rows and re.fullmatch(ID, domain) and int(domain, 16), 'empty prefix or domain')
    boot = UUID(obs.boot).hex
    first = number(rows[0].get(SEQ))
    last = 0
    logged = False
    for i, row in enumerate(rows, first):
        need(row.get('_BOOT_ID') == boot and row.get(DOMAIN) == domain, 'other boot or domain')
        stamp = number(row.get(J))
        need(number(row.get(SEQ)) == i and last <= stamp, 'gap, replay or regression')
        last = stamp
        if row.get('UNIT') == UNIT:
            need(row.get('INVOCATION_ID') == obs.invocation, 'conflicting udevd invocation')
            logged |= row.get('MESSAGE_ID') == JOB_DONE
        if row.get('SYSLOG_IDENTIFIER') == 'systemd-udevd' and row.get('_TRANSPORT') == 'journal':
            need(row.get('_PID') == str(obs.pid) and row.get('_SYSTEMD_INVOCATION_ID') == obs.invocation,
                 'conflicting udevd process')
    if obs.kind != 'bracket':
        return 'readback-only'
    # A retained completion of the very same job is not a missing milestone,
    # even if its assignment to an earlier J would pass a numeric-only gate.
    return 'beyond' if not logged and obs.event_us > last + GUARD_US else 'not-established'


def clocks(head, obs):
    pid, ns = match(r'B11 journald=/proc/(\d+)/exe ns=time:\[(\d+)\]', head)
    for when in ('before', 'after'):
        need(match(rf'B11 {when} ns pid1=time:\[(\d+)\] self=time:\[(\d+)\] suspend_ok=(\d+) fail=(\d+)',
                   head) == (ns, ns, '0', '0'), 'namespace or suspend')
        a, b, c, res, sender = map(number, match(
            rf'B11 {when} mono_boot_mono_us=(\d+),(\d+),(\d+) res_ns=(\d+) pid=(\d+)', head))
        need(a <= b <= c and res <= 1000, 'clock resolution or BOOTTIME offset')
        if when == 'before':
            first = re.search(r'sample_us=\[([0-9]+),', head)
            need(first and c < number(first[1]), 'late initial clock check')
            before_us = c
        else:
            need(obs.post[1][1] < a, 'early final clock check')
    return pid, str(sender), before_us, a, c


def check(tty, head, rows, *, expected_boot, late):
    # Full controls only. No Started job, marker or sibling of the flush line
    # is required by classify() when it is handed a shorter prefix.
    need(match(r'B11 initial=(\S+)', tty) == expected_boot and 'reboot: Power down' in tty,
         'PL011 identity or shutdown')
    before, after = head.split('B6 complete public=absent\n')
    match(r'[0-9a-f]{64}  /run/b11\.jsonl', after)
    b6.check(tty, before + 'B6 complete public=absent\n', 0, late)  # caller already checked QEMU exit
    need(after.count(': OK\n') == 6 and head.count('B6 evidence=') == 1 and
         'B6 incomplete' not in head and 'B5 reject' not in head and 'B5 error' not in head, 'guest checks')
    obs = project(head, expected_boot=expected_boot)
    need(before.count(f'B6 /proc/{obs.pid}/exe=/usr/bin/udevadm ') == 2, 'process identity')
    need(obs.kind == ('readback' if late else 'bracket') and
         match(r'B6 evidence=\S+ event_us=(\d+) pre_end_us=(\d+)', head) ==
         (str(obs.event_us), str(obs.pre[1] if obs.pre else 0)), 'B6/B8 disagreement')
    pid, sender, before_us, after_begin, after_us = clocks(head, obs)

    def snapshot(label):
        boot, domain, seq, stamp, start, stop = match(
            rf'B11 {label} boot=({ID}) domain=({ID}) seq=(\d+) j_us=(\d+) begin_us=(\d+) read_us=(\d+)', head)
        need(boot == UUID(expected_boot).hex and number(start) <= number(stop) and
             number(stamp) <= number(stop), 'sd-journal time or boot')
        return domain, seq, stamp, number(start), number(stop)

    domain, seq, tail, start, _ = snapshot('tail')
    full = classify(obs, rows, domain)
    need((seq, tail) == (rows[-1][SEQ], rows[-1][J]), 'sd-journal tail differs from journalctl')
    origin, index, stamp, early_begin, early_end = snapshot('early')
    early = number(index) - number(rows[0][SEQ])
    need(origin == domain and 0 <= early < len(rows) and stamp == rows[early][J] and
         before_us < early_begin and early_end < after_begin, 'early snapshot differs from journalctl')

    def find(name, predicate):
        return one([i for i, r in enumerate(rows) if predicate(r)], name)

    begin = find('Journal started', lambda r: r.get('MESSAGE_ID') == JOURNAL_START)
    flush = find('flush statistics', lambda r: r['MESSAGE'].startswith('Time spent on flushing to /var/log/journal/'))
    need(begin < flush < len(rows) - 1, 'flush outside journal window')
    space = rows[flush + 1]
    need(space['MESSAGE'].startswith('System Journal (/var/log/journal/'), 'no following space report')
    journal_id = rows[begin].get('_SYSTEMD_INVOCATION_ID')
    need(re.fullmatch(ID, journal_id or '') and int(journal_id, 16), 'journald invocation')
    for r in (rows[begin], rows[flush], space):
        need((r.get('_TRANSPORT'), r.get('_PID'), r.get('SYSLOG_IDENTIFIER')) ==
             ('driver', pid, 'systemd-journald') and r.get('_SYSTEMD_INVOCATION_ID') == journal_id,
             'journald identity')

    def jobs(unit):
        i, k = [n for n, r in enumerate(rows) if r.get('UNIT') == unit]
        invocation = rows[i].get('INVOCATION_ID')
        need(re.fullmatch(ID, invocation or '') and int(invocation, 16), unit + ' invocation')
        for n, msg in ((i, JOB_START), (k, JOB_DONE)):
            r = rows[n]
            need((r.get('_TRANSPORT'), r.get('_PID'), r.get('MESSAGE_ID')) == ('journal', '1', msg) and
                 r.get('INVOCATION_ID') == invocation, unit)
        need(rows[k].get('JOB_RESULT') == 'done', unit + ' result')
        return i, k

    requesting, finished = jobs('systemd-journal-flush.service')
    need(requesting < flush < finished, 'flush statistics outside job')
    _, started = jobs(UNIT)
    probes = [r for r in rows if 'B11_BEGIN' in r]
    need(len(probes) == 3 and head.count('B11 send=') == 3, 'probe count')
    for i, r in enumerate(probes, 1):
        a, b = match(rf'B11 send={i} begin_us=(\d+) end_us=(\d+)', head)
        need((r.get('_TRANSPORT'), r.get('_PID'), r.get('B11_BEGIN'), r.get('MESSAGE')) ==
             ('journal', sender, a, f'B11 after observation {i}') and
             after_us <= number(a) <= number(b) < start and number(a) <= number(r[J]), 'probe')
        after_us = number(b)
    cuts = [classify(obs, rows[:n+1], domain) for n in (early, flush, started)] + [full]
    result = (f'B11 boot={obs.boot} invocation={obs.invocation} event={obs.event_us} post={obs.post[0][0]} '
              f'early={index}:{stamp} read={early_end} flush={rows[flush][SEQ]}:{rows[flush][J]} space={space[SEQ]}:{space[J]} '
              f'finished={rows[finished][J]} started={rows[started][SEQ]}:{rows[started][J]} '
              f'tail={seq}:{tail} cuts={",".join(cuts)}')
    return begin, result


def replay(text, *, expected_boot, late):
    tty, guest = text.split('B11 hvc\n')
    head, rest = guest.split('B11 window=')
    digest, raw = rest.split('\n', 1)
    raw, end = raw.split('B11 end\n')
    rc, _, summary = end.partition('\n')
    need(rc == 'B11 rc=0' and digest == sha(raw), 'window digest or exit')
    begin, result = check(tty, head, decode(raw), expected_boot=expected_boot, late=late)
    need(begin == 0 and summary == result + '\n', 'wrong window or summary')
    return result
