#!/usr/bin/env python3
"""Offline, read-only analysis of stock Phoc 0.59.0-1 server-side evidence.

Consumes the host matrix (steps.tsv + phoc.log), the archived client serial
table (cross-check only), and archived device journal snippets (sparse
negative controls). Never talks to a device, never copies raw logs; emitted
TSV/JSON only carries normalised fields and redacted identifiers.

Server-authoritative signals come from phoc's own log lines:
  phoc-layout-transaction-DEBUG/WARNING/CRITICAL, phoc-layer-surface-DEBUG
plus the server's WAYLAND_DEBUG trace of requests/events.
Object ids in WAYLAND_DEBUG are per-connection namespaces and carry no client
identity; the tool never attributes a commit to a client from an object id
alone. Transaction/serial evidence is attributed from server-side serials and
the Layersurface pointer; commit receipts are reported as candidates with an
explicit ambiguity flag.
"""
import argparse
import csv
import hashlib
import json
import re
import sys
from pathlib import Path

DEFAULT_MATRIX = Path('kernel/cache/build/stevia-353-20261229/matrix')
DEFAULT_SERIALS = Path('phosh/stevia/reports/artifacts/stevia-353-host-20261229/serials.tsv')
DEFAULT_DEVICE_DATA = Path('device/out/t-20261226-e5bb4c/data')
DEFAULT_PHOC_BIN = Path('kernel/cache/build/stevia-353-20261229/root/usr/bin/phoc')
DEFAULT_PHOC_DEB = Path('kernel/cache/build/stevia-353-20261229/deb/phoc_0.59.0-1_arm64.deb')

TRACE_RE = re.compile(r'^\[(\d\d):(\d\d):(\d\d)\.(\d{6})\] (.*)$')
PHOC_RE = re.compile(
    r'^\(phoc:(\d+)\): ([a-z0-9-]+)-(DEBUG|WARNING|CRITICAL|MESSAGE|ERROR)( \*\*)?: '
    r'(\d\d):(\d\d):(\d\d)\.(\d{3}): (.*)$')
PHOC_SIMPLE_RE = re.compile(
    r'^\(phoc:(\d+)\): ([a-z0-9-]+)-(DEBUG|WARNING|CRITICAL|MESSAGE|ERROR): '
    r'(\d\d):(\d\d):(\d\d)\.(\d{3}): (.*)$')
CONFIG_RE = re.compile(r'^ -> zwlr_layer_surface_v1#(\d+)\.configure\((\d+), (\d+), (\d+)\)$')
ACK_REQ_RE = re.compile(r'^zwlr_layer_surface_v1#(\d+)\.ack_configure\((\d+)\)$')
COMMIT_REQ_RE = re.compile(r'^wl_surface#(\d+)\.commit\(\)$')

START_RE = re.compile(r'^Starting new layout transaction$')
PENDING_RE = re.compile(
    r'^Layersurface (0x[0-9a-f]+): current pending serial: (\d+), new pending serial (\d+)$')
ACKED_RE = re.compile(r"^layer-surface ack'ed serial (\d+)$")
FINISH_RE = re.compile(r'^Layout transaction finished after (\d+)ms$')
TIMEOUT_RE = re.compile(r'^Timeout \((\d+)ms\) expired with (\d+) configures pending$')
ASSERT_RE = re.compile(
    r"^phoc_layout_transaction_notify_layer_configured: assertion 'self->pending_layer_configures > 0' failed$")
ADDING_RE = re.compile(r'^Layout transaction, adding (\d+)th pending configure$')


def ts_us(h, m, s, frac):
    return ((int(h) * 60 + int(m)) * 60 + int(s)) * 1000000 + int(frac)


def trace_us(t):
    """HH:MM:SS.ffffff -> microseconds."""
    h, m, rest = t.split(':')
    s, us = rest.split('.')
    return ts_us(h, m, s, us)


def fmt_ts(us):
    if us is None:
        return '-'
    us = int(us)
    h, rem = divmod(us, 3600 * 1000000)
    m, rem = divmod(rem, 60 * 1000000)
    s, frac = divmod(rem, 1000000)
    return f'{h:02d}:{m:02d}:{s:02d}.{frac:06d}'


def parse_steps(d):
    """Validate steps.tsv and return (tags, phoc offsets).

    The same contract as the host analysis: start at offset 0, monotonic
    byte offsets on line boundaries, unique step tags, last step is stop.
    """
    path = d / 'steps.tsv'
    if not path.exists():
        raise ValueError(f'{d}: missing steps.tsv')
    rows = [line.split() for line in path.read_text().splitlines() if line.strip()]
    if len(rows) < 3:
        raise ValueError(f'{d}: steps.tsv too short')
    if rows[0][0] != 'start' or rows[0][1] != '0' or rows[-1][0] != 'stop':
        raise ValueError(f'{d}: steps.tsv needs start 0 ... stop')
    phoc = (d / 'phoc.log').read_bytes()
    last = 0
    seen = set()
    out = []
    for row in rows:
        if len(row) != 3:
            raise ValueError(f'{d}: malformed steps row {row}')
        tag, osk_off, phoc_off = row[0], int(row[1]), int(row[2])
        if tag in seen:
            raise ValueError(f'{d}: duplicate step {tag}')
        seen.add(tag)
        if phoc_off < last or phoc_off > len(phoc):
            raise ValueError(f'{d}: bad phoc boundary for {tag}: {phoc_off}')
        if phoc_off and phoc[phoc_off - 1] != 10:
            raise ValueError(f'{d}: phoc boundary not at line start for {tag}: {phoc_off}')
        if osk_off < 0:
            raise ValueError(f'{d}: negative osk boundary for {tag}')
        last = phoc_off
        out.append((tag, osk_off, phoc_off))
    return out


def split_steps(steps, phoc_len):
    """Byte ranges [(tag, start, end)] for each step; teardown after stop."""
    ranges = []
    for i, (tag, _, poff) in enumerate(steps):
        end = steps[i + 1][2] if i + 1 < len(steps) else phoc_len
        ranges.append(('teardown' if tag == 'stop' else tag, poff, end))
    return ranges


def step_for(off, ranges):
    for tag, a, b in ranges:
        if a <= off < b:
            return tag
    if ranges and off < ranges[0][1]:
        return 'pre-start'
    return 'unclassified'


def read_events(d):
    """Parse phoc.log bytes into ordered structured events plus coverage."""
    steps = parse_steps(d)
    data = (d / 'phoc.log').read_bytes()
    ranges = split_steps(steps, len(data))
    cov = {'phoc_log': True, 'layout_debug': False, 'layer_debug': False,
           'wayland_trace': False, 'phoc_default_log': False, 'phoc_pids': set()}
    events = []
    off = 0
    for idx, raw in enumerate(data.splitlines(keepends=True)):
        line = raw.decode('utf-8', 'replace').rstrip('\n')
        ev = None
        m = TRACE_RE.match(line)
        if m:
            t = ts_us(m.group(1), m.group(2), m.group(3), m.group(4))
            body = m.group(5)
            cov['wayland_trace'] = True
            cm = CONFIG_RE.match(body)
            if cm:
                ev = {'kind': 'configure', 'obj': int(cm.group(1)), 'serial': int(cm.group(2)),
                      'w': int(cm.group(3)), 'h': int(cm.group(4))}
            elif (am := ACK_REQ_RE.match(body)):
                ev = {'kind': 'ack_request', 'obj': int(am.group(1)), 'serial': int(am.group(2))}
            elif (km := COMMIT_REQ_RE.match(body)):
                ev = {'kind': 'commit_request', 'obj': int(km.group(1))}
            if ev is not None:
                ev.update(src='trace', ts_us=t, idx=idx, off=off)
        else:
            pm = PHOC_RE.match(line)
            if pm:
                pid = int(pm.group(1))
                domain, level = pm.group(2), pm.group(3)
                sm = PHOC_SIMPLE_RE.match(line)
                if sm:
                    hh, mm, ss, ms, msg = sm.group(4), sm.group(5), sm.group(6), sm.group(7), sm.group(8)
                else:
                    hh, mm, ss, ms, msg = (pm.group(5), pm.group(6), pm.group(7),
                                           pm.group(8), pm.group(9))
                cov['phoc_pids'].add(pid)
                cov['phoc_default_log'] = True
                if domain == 'phoc-layout-transaction' and level == 'DEBUG':
                    cov['layout_debug'] = True
                if domain == 'phoc-layer-surface' and level == 'DEBUG':
                    cov['layer_debug'] = True
                t = ts_us(hh, mm, ss, f'{ms}000')
                t_ms = t // 1000
                ev = None
                if domain == 'phoc-layout-transaction':
                    if START_RE.match(msg):
                        ev = {'kind': 'tx_start'}
                    elif (tm := TIMEOUT_RE.match(msg)):
                        ev = {'kind': 'timeout', 'timeout_ms': int(tm.group(1)),
                              'pending': int(tm.group(2))}
                    elif (fm := FINISH_RE.match(msg)):
                        ev = {'kind': 'tx_finish', 'ms': int(fm.group(1))}
                    elif ASSERT_RE.match(msg):
                        ev = {'kind': 'assertion'}
                    elif (am2 := ADDING_RE.match(msg)):
                        ev = {'kind': 'pending_add', 'nth': int(am2.group(1))}
                    elif msg == 'Would apply layout transaction':
                        ev = {'kind': 'apply'}
                    elif msg == 'Creating layout transaction singleton':
                        ev = {'kind': 'tx_init'}
                elif domain == 'phoc-layer-surface':
                    if (pm2 := ACKED_RE.match(msg)):
                        ev = {'kind': 'acked', 'serial': int(pm2.group(1))}
                    elif (pm3 := PENDING_RE.match(msg)):
                        ev = {'kind': 'pending', 'ptr': pm3.group(1),
                              'old': int(pm3.group(2)), 'new': int(pm3.group(3))}
                if ev is not None:
                    ev.update(src='phoc', pid=pid, ts_us=t, ts_ms=t_ms,
                              idx=idx, off=off, level=level, domain=domain)
        if ev is not None:
            ev['step'] = step_for(off, ranges)
            if ev['step'] not in ('pre-start', 'teardown'):
                events.append(ev)
        off += len(raw)
    cov['phoc_pids'] = sorted(cov['phoc_pids'])
    return events, cov, steps


def build_run(d):
    events, cov, steps = read_events(d)
    configs = {}
    raw_ack = {}
    commits = []
    for e in events:
        k = e['kind']
        if k == 'configure':
            configs.setdefault(e['serial'], e)
        elif k == 'ack_request':
            if e['serial'] not in configs or configs[e['serial']]['obj'] != e['obj']:
                raise ValueError('ack without matching configure role and serial')
            raw_ack.setdefault(e['serial'], e['ts_us'])
        elif k == 'commit_request':
            commits.append(e)

    if len(cov['phoc_pids']) > 1:
        raise ValueError('split by compositor process before comparing serials')
    # Per-phoc-pid transaction reconstruction in log order.
    txs = []
    current = {}
    serial_tx = {}
    last_tx = {}
    ptr_labels = {}

    def label(ptr):
        if ptr not in ptr_labels:
            ptr_labels[ptr] = f'ls{len(ptr_labels) + 1}'
        return ptr_labels[ptr]

    def same_ms_commits(us):
        lo = (us // 1000) * 1000
        return [c for c in commits if lo <= c['ts_us'] < lo + 1000]

    def close_current(pid, outcome=None):
        tx = current.pop(pid, None)
        if tx is not None and outcome:
            tx['outcome_hint'] = outcome
        return tx

    for e in events:
        if e['src'] != 'phoc':
            continue
        pid = e['pid']
        k = e['kind']
        if k == 'tx_start':
            close_current(pid)
            tx = {'run': d.name, 'pid': pid, 'ls': None, 'start_ts': e['ts_us'],
                  'start_step': e['step'], 'steps': {e['step']}, 'serials': [],
                  'pending_changes': [], 'timeout': None, 'finish': None,
                  'acks': [], 'assertions': [], 'apply': 0, 'missing_start': False}
            txs.append(tx)
            current[pid] = tx
            last_tx[pid] = tx
        elif k in ('pending', 'pending_add'):
            if k == 'pending_add':
                continue
            tx = current.get(pid)
            if tx is None:
                tx = {'run': d.name, 'pid': pid, 'ls': label(e['ptr']),
                      'start_ts': e['ts_us'], 'start_step': e['step'],
                      'steps': {e['step']}, 'serials': [], 'pending_changes': [],
                      'timeout': None, 'finish': None, 'acks': [], 'assertions': [],
                      'apply': 0, 'missing_start': True}
                txs.append(tx)
                current[pid] = tx
                last_tx[pid] = tx
            if tx['ls'] is None:
                tx['ls'] = label(e['ptr'])
            elif tx['ls'] != label(e['ptr']):
                raise ValueError('multiple pending layers: isolated fixture required')
            tx['steps'].add(e['step'])
            rec = {'serial': e['new'], 'old': e['old'], 'pending_ts': e['ts_us'],
                   'step': e['step']}
            tx['serials'].append(rec)
            tx['pending_changes'].append(rec)
            serial_tx.setdefault(e['new'], tx)
        elif k == 'acked':
            serial = e['serial']
            tx = serial_tx.get(serial)
            if tx is None:
                tx = current.get(pid) or last_tx.get(pid)
            if tx is None:
                tx = {'run': d.name, 'pid': pid, 'ls': None, 'start_ts': e['ts_us'],
                      'start_step': e['step'], 'steps': {e['step']}, 'serials': [],
                      'pending_changes': [], 'timeout': None, 'finish': None,
                      'acks': [], 'assertions': [], 'apply': 0, 'missing_start': True}
                txs.append(tx)
                last_tx[pid] = tx
            tx['steps'].add(e['step'])
            cand = same_ms_commits(e['ts_us'])
            objs = sorted({c['obj'] for c in cand})
            tx['acks'].append({'serial': serial, 'ts': e['ts_us'], 'ts_ms': e['ts_ms'],
                               'step': e['step'], 'cand': cand, 'cand_objs': objs,
                               'unique_commit': bool(len(cand) == 1 and len(objs) == 1)})
        elif k == 'timeout':
            tx = current.get(pid) or last_tx.get(pid)
            if tx is not None:
                tx['timeout'] = {'ms': e['timeout_ms'], 'pending': e['pending'],
                                 'ts': e['ts_us'], 'ts_ms': e['ts_ms'], 'step': e['step']}
                tx['steps'].add(e['step'])
        elif k == 'tx_finish':
            tx = current.get(pid)
            if tx is not None:
                tx['finish'] = {'ms': e['ms'], 'ts': e['ts_us'], 'step': e['step']}
                tx['steps'].add(e['step'])
                close_current(pid)
        elif k == 'assertion':
            tx = current.get(pid) or last_tx.get(pid)
            if tx is not None:
                tx['assertions'].append({'ts': e['ts_us'], 'ts_ms': e['ts_ms'],
                                         'step': e['step']})
                tx['steps'].add(e['step'])
        elif k == 'apply':
            tx = current.get(pid) or last_tx.get(pid)
            if tx is not None:
                tx['apply'] += 1


    # Finalise per-transaction and per-serial evidence.
    for i, tx in enumerate(txs, 1):
        tx['tx_id'] = f'{d.name}#{i}'
        timeout = tx['timeout']
        tx['timeout_ts'] = timeout['ts'] if timeout else None
        acked_by_serial = {a['serial']: a for a in tx['acks']}
        for rec in tx['serials']:
            s = rec['serial']
            cfg = configs.get(s)
            rec['size'] = f"{cfg['w']}x{cfg['h']}" if cfg else 'unknown'
            rec['configure_ts'] = cfg['ts_us'] if cfg else None
            rec['configure_obj'] = cfg['obj'] if cfg else None
            if cov['wayland_trace']:
                rec['raw_ack_ts'] = raw_ack.get(s)
            else:
                rec['raw_ack_ts'] = None
            ack = acked_by_serial.get(s)
            if ack:
                rec['commit_ts'] = ack['ts']
                rec['commit_objs'] = ack['cand_objs']
                rec['commit_unique'] = ack['unique_commit']
                rec['server_commit_confirmed'] = True
            else:
                rec['commit_ts'] = None
                rec['commit_objs'] = []
                rec['commit_unique'] = False
                rec['server_commit_confirmed'] = False
            rec['raw_ack_after_timeout'] = bool(
                timeout and rec['raw_ack_ts'] is not None and rec['raw_ack_ts'] > timeout['ts'])
            rec['late_commit_after_timeout'] = bool(
                timeout and rec['commit_ts'] is not None and rec['commit_ts'] > timeout['ts'])
            rec['raw_ack_before_timeout'] = bool(
                timeout and rec['raw_ack_ts'] is not None and rec['raw_ack_ts'] <= timeout['ts'])
        if tx['finish'] is not None and tx['timeout'] is None:
            tx['outcome'] = 'normal'
        elif tx['timeout'] is not None and tx['assertions']:
            tx['outcome'] = 'timeout_assert'
        elif tx['timeout'] is not None:
            tx['outcome'] = 'timeout_only'
        elif tx['assertions']:
            tx['outcome'] = 'assert'
        elif tx['finish'] is not None:
            tx['outcome'] = 'normal'
        else:
            tx['outcome'] = 'incomplete'
        tx['late_commit_after_timeout'] = any(r.get('late_commit_after_timeout') for r in tx['serials'])
        tx['raw_ack_after_timeout'] = any(r.get('raw_ack_after_timeout') for r in tx['serials'])
        tx['raw_ack_before_timeout'] = any(r.get('raw_ack_before_timeout') for r in tx['serials'])
    return {'run': d.name, 'dir': str(d), 'events': events, 'cov': cov,
            'steps': steps, 'txs': txs, 'configs': configs, 'raw_ack': raw_ack,
            'commits': commits}


def check_capabilities(phoc_bin, phoc_deb):
    out = {'phoc_bin': str(phoc_bin), 'phoc_deb': str(phoc_deb)}
    if phoc_bin and Path(phoc_bin).exists():
        data = Path(phoc_bin).read_bytes()
        out['phoc_bin_sha256'] = hashlib.sha256(data).hexdigest()
        out['phoc_bin_size'] = len(data)
        tokens = [b'phoc-layer-surface', b'phoc-layout-transaction',
                  b"layer-surface ack'ed serial %d",
                  b'self->pending_layer_configures > 0',
                  b'Timeout (%dms) expired with %u configures pending',
                  b'G_MESSAGES_DEBUG', b'WAYLAND_DEBUG']
        out['tokens'] = {t.decode(): (t in data) for t in tokens}
    if phoc_deb and Path(phoc_deb).exists():
        out['phoc_deb_sha256'] = hashlib.sha256(Path(phoc_deb).read_bytes()).hexdigest()
    return out


def parse_device_journal(path, seq_path=None):
    """Sparse negative control from an archived device journal snippet."""
    if not path.exists():
        return {'journal': str(path), 'present': False}
    lines = path.read_text(errors='replace').splitlines()
    phoc = 0
    timeouts = assertions = 0
    layout_debug = layer_debug = 0
    client_configured_osk = 0
    phoc_pids = set()
    first_ts = last_ts = None
    ts_re = re.compile(r'^\S+ \d+ (\d\d):(\d\d):(\d\d)\.(\d{6}) ')
    for line in lines:
        m = ts_re.match(line)
        if m:
            t = ts_us(m.group(1), m.group(2), m.group(3), m.group(4))
            first_ts = t if first_ts is None else first_ts
            last_ts = t
        pm = re.search(r'phoc\[(\d+)\]:', line)
        if pm:
            phoc += 1
            phoc_pids.add(pm.group(1))
        if 'Configured osk' in line and 'phosh-osk-stevi' in line:
            client_configured_osk += 1
        if not pm:
            continue
        timeouts += int('Timeout (3000ms) expired with' in line)
        assertions += int('phoc_layout_transaction_notify_layer_configured: assertion' in line)
        layout_debug += int('phoc-layout-transaction-DEBUG' in line)
        layer_debug += int('phoc-layer-surface-DEBUG' in line)
    phoc_default_log = phoc > 0
    wayland_trace = any(re.search(r'phoc\[\d+\]:.*(?:wl_surface|zwlr_layer_surface_v1)#', line)
                        for line in lines)
    cov = {'phoc_default_log': phoc_default_log, 'layout_debug': layout_debug > 0,
           'layer_debug': layer_debug > 0, 'wayland_trace': wayland_trace}
    res = {
        'journal': str(path), 'present': True, 'lines': len(lines),
        'first_ts': fmt_ts(first_ts), 'last_ts': fmt_ts(last_ts),
        'phoc_lines': phoc, 'phoc_pids': sorted(phoc_pids),
        'phoc_default_log': phoc_default_log,
        'layout_debug_lines': layout_debug, 'layer_debug_lines': layer_debug,
        'wayland_trace': wayland_trace,
        'timeouts': {'value': timeouts, 'status': 'observed' if phoc_default_log else 'unknown'},
        'assertions': {'value': assertions, 'status': 'observed' if phoc_default_log else 'unknown'},
        'pending_serial': {'value': None, 'status': 'unknown (phoc-layer-surface DEBUG absent)'},
        'ack_receipt': {'value': None, 'status': 'unknown (WAYLAND_DEBUG=server absent)'},
        'commit_receipt': {'value': None, 'status': 'unknown (WAYLAND_DEBUG=server absent)'},
        'transaction_finish_ms': {'value': None, 'status': 'unknown (phoc-layout-transaction DEBUG absent)'},
        'client_configured_osk_lines': {'value': client_configured_osk,
                                        'status': 'observed (stevia client-side only, not server evidence)'},
    }
    if seq_path and Path(seq_path).exists():
        txt = Path(seq_path).read_text(errors='replace')
        counts = dict(re.findall(r'^(phoc_timeouts|phoc_assertions)=(\d+)$', txt, re.M))
        res['seq_log_reported'] = {k: int(v) for k, v in counts.items()}
    return res


def cross_check(analyses, serials_tsv):
    with open(serials_tsv) as fp:
        rows = list(csv.DictReader(fp, delimiter='\t'))
    results = []
    for r in rows:
        run = r['run']
        a = analyses.get(run)
        serial = int(r['serial'])
        row = {'run': run, 'step': r['step'], 'serial': serial, 'client_size': r['size'],
               'client_ack': r['ack'], 'client_commit': r['commit'], 'client_end': r['end']}
        if a is None:
            row.update(result='unknown', note='run not in matrix')
            results.append(row)
            continue
        cov = a['cov']
        tx = None
        rec = None
        for t in a['txs']:
            for x in t['serials']:
                if x['serial'] == serial:
                    tx, rec = t, x
        if rec is None:
            row.update(result='mismatch', note='serial not found in server pending-serial log')
            results.append(row)
            continue
        notes = []
        # configure size cross-check (serial-scoped, server sent the configure)
        row['server_size'] = rec['size']
        size_ok = (rec['size'] == r['size']) if rec['size'] != 'unknown' else None
        row['size_match'] = 'yes' if size_ok else ('unknown' if size_ok is None else 'no')
        # raw ack receipt
        if cov['wayland_trace']:
            cack = trace_us(r['ack']) if r['ack'] != '-' else None
            sack = rec['raw_ack_ts']
            if cack is None and sack is None:
                ack_ok = None
                notes.append('no-ack-both')
            elif cack is not None and sack is not None:
                ack_ok = -2000 <= (sack - cack) <= 250000
                if not ack_ok:
                    notes.append(f'ack-delta={(sack - cack) / 1000:.1f}ms')
            else:
                ack_ok = False
                notes.append('ack-presence-mismatch')
            row['server_ack'] = fmt_ts(sack)
            row['ack_match'] = 'yes' if ack_ok else ('unknown' if ack_ok is None else 'no')
        else:
            row['server_ack'] = 'unknown'
            row['ack_match'] = 'unknown'
            notes.append('no-server-trace')
        # Only Phoc's serial-specific debug line confirms current. Even matching
        # wl_surface object numbers in the same millisecond are only candidates.
        if cov['wayland_trace']:
            row['server_commit'] = fmt_ts(rec['commit_ts'])
            row['commit_candidates'] = ','.join(f'wl_surface#{o}' for o in rec['commit_objs']) or '-'
            if rec['server_commit_confirmed']:
                row['commit_match'] = 'yes' if r['commit'] != '-' else 'no'
                notes.append('Phoc current; not an attributed wire timestamp')
            else:
                row['commit_match'] = 'unknown'
                notes.append('no serial-specific current; not proof of missing wire commit')
            # transaction outcome
            row['server_outcome'] = tx['outcome'] if tx else 'unknown'
            row['server_timeout'] = 'yes' if tx and tx['timeout'] else 'no'
            row['server_assertion'] = 'yes' if tx and tx['assertions'] else 'no'
            row['late_commit_after_timeout'] = 'yes' if rec.get('late_commit_after_timeout') else 'no'
            row['raw_ack_after_timeout'] = 'yes' if rec.get('raw_ack_after_timeout') else 'no'
            end = r['end']
            if end == 'timeout':
                ok = bool(tx and tx['timeout'])
            elif end == 'assert':
                ok = bool(tx and tx['assertions'])
            elif end.isdigit():
                ok = bool(tx and tx['finish'] and tx['finish']['ms'] == int(end))
            else:
                ok = None
            row['outcome_match'] = 'yes' if ok else ('n/a' if ok is None else 'no')
            if ok is False:
                notes.append(f'outcome client={end} server={tx["outcome"] if tx else "?"}')
        else:
            row['server_commit'] = 'unknown'
            row['commit_match'] = 'unknown'
            row['server_outcome'] = 'unknown'
            row['outcome_match'] = 'unknown'
        row['kind'] = ('positive' if r['ack'] != '-' and r['commit'] != '-'
                       else 'negative-no-commit' if r['ack'] != '-' else 'negative-no-ack')
        if row.get('late_commit_after_timeout') == 'yes':
            row['kind'] = 'late-commit'
        vals = [row.get(k) for k in ('ack_match', 'commit_match', 'outcome_match', 'size_match')]
        if 'no' in vals:
            row['result'] = 'mismatch'
        elif all(v in ('yes', 'n/a') for v in vals):
            row['result'] = 'ok'
        else:
            row['result'] = 'partial-unknown'
        row['note'] = '; '.join(notes)
        results.append(row)
    return results


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--matrix', default=str(DEFAULT_MATRIX))
    ap.add_argument('--serials', default=str(DEFAULT_SERIALS))
    ap.add_argument('--device-data', default=str(DEFAULT_DEVICE_DATA))
    ap.add_argument('--out', required=True)
    ap.add_argument('--phoc-bin', default=str(DEFAULT_PHOC_BIN))
    ap.add_argument('--phoc-deb', default=str(DEFAULT_PHOC_DEB))
    args = ap.parse_args()
    matrix = Path(args.matrix)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    analyses = {}
    for d in sorted(p for p in matrix.iterdir() if p.is_dir()):
        if not (d / 'steps.tsv').exists() or not (d / 'phoc.log').exists():
            continue
        try:
            analyses[d.name] = build_run(d)
        except Exception as exc:
            print(f'!! {d.name}: {exc}', file=sys.stderr)
            analyses[d.name] = {'run': d.name, 'error': str(exc), 'cov': {}, 'txs': [],
                                'steps': [], 'events': [], 'commits': []}

    # Write transactions and serial evidence (redacted fields only).
    tx_cols = ['run', 'tx_id', 'ls', 'start_step', 'steps', 'start_ts', 'configures',
               'raw_acks', 'server_commits', 'commit_attr', 'timeout_ts', 'timeout_pending',
               'finish_ms', 'assertion_ts', 'outcome', 'raw_ack_before_timeout',
               'late_commit_after_timeout', 'raw_ack_after_timeout', 'missing_start', 'teardown']
    ser_cols = ['run', 'tx_id', 'step', 'ls', 'serial', 'size', 'configure_ts',
                'raw_ack_ts', 'raw_ack_before_timeout', 'raw_ack_after_timeout',
                'server_commit_ts', 'commit_candidates', 'commit_attr',
                'late_commit_after_timeout', 'timeout_ts', 'finish_ms', 'assertion', 'outcome']
    with open(out / 'transactions.tsv', 'w', newline='') as ftx, \
            open(out / 'serial-evidence.tsv', 'w', newline='') as fser:
        wtx = csv.DictWriter(ftx, fieldnames=tx_cols, delimiter='\t', lineterminator='\n', extrasaction='ignore')
        wser = csv.DictWriter(fser, fieldnames=ser_cols, delimiter='\t', lineterminator='\n', extrasaction='ignore')
        wtx.writeheader()
        wser.writeheader()
        for name, a in analyses.items():
            if a.get('error'):
                continue
            for tx in a['txs']:
                cfg_s = ','.join(f"{r['serial']}@{r['size']}" for r in tx['serials']) or '-'
                raw_s = ','.join(f"{r['serial']}@{fmt_ts(r['raw_ack_ts'])}" for r in tx['serials']
                                 if r['raw_ack_ts'] is not None) or '-'
                ack_s = ','.join(f"{x['serial']}@{fmt_ts(x['ts'])}" for x in tx['acks']) or '-'
                objs = sorted({o for x in tx['acks'] for o in x['cand_objs']})
                if not tx['acks']:
                    attr = 'no-server-confirmed-commit'
                elif all(x['unique_commit'] for x in tx['acks']) and len(objs) <= 1:
                    attr = 'unique-commit-object-in-ms (not client-attributed)'
                else:
                    attr = 'ambiguous-object-ids (server trace has no client id)'
                steps_s = ','.join(sorted(s for s in tx['steps'] if s != 'teardown'))
                wtx.writerow({
                    'run': name, 'tx_id': tx['tx_id'], 'ls': tx['ls'] or '-',
                    'start_step': tx['start_step'], 'steps': steps_s or '-',
                    'start_ts': fmt_ts(tx['start_ts']), 'configures': cfg_s,
                    'raw_acks': raw_s, 'server_commits': ack_s, 'commit_attr': attr,
                    'timeout_ts': fmt_ts(tx['timeout_ts']) if tx['timeout'] else '-',
                    'timeout_pending': tx['timeout']['pending'] if tx['timeout'] else '-',
                    'finish_ms': tx['finish']['ms'] if tx['finish'] else '-',
                    'assertion_ts': fmt_ts(tx['assertions'][0]['ts']) if tx['assertions'] else '-',
                    'outcome': tx['outcome'],
                    'raw_ack_before_timeout': 'yes' if tx['raw_ack_before_timeout'] else 'no',
                    'late_commit_after_timeout': 'yes' if tx['late_commit_after_timeout'] else 'no',
                    'raw_ack_after_timeout': 'yes' if tx['raw_ack_after_timeout'] else 'no',
                    'missing_start': 'yes' if tx.get('missing_start') else 'no',
                    'teardown': 'yes' if 'teardown' in tx['steps'] else 'no'})
                for r in tx['serials']:
                    cand = ','.join(f'wl_surface#{o}' for o in r['commit_objs']) or '-'
                    if not r['server_commit_confirmed']:
                        attr_s = 'not-observed (absence not proof)'
                    elif r['commit_unique']:
                        attr_s = 'unique-commit-object-in-ms (not client-attributed)'
                    else:
                        attr_s = 'ambiguous-object-ids'
                    wser.writerow({
                        'run': name, 'tx_id': tx['tx_id'], 'step': r['step'], 'ls': tx['ls'] or '-',
                        'serial': r['serial'], 'size': r['size'],
                        'configure_ts': fmt_ts(r['configure_ts']),
                        'raw_ack_ts': fmt_ts(r['raw_ack_ts']) if r['raw_ack_ts'] is not None
                                      else ('unknown' if not a['cov'].get('wayland_trace') else '-'),
                        'raw_ack_before_timeout': 'yes' if r.get('raw_ack_before_timeout') else 'no',
                        'raw_ack_after_timeout': 'yes' if r.get('raw_ack_after_timeout') else 'no',
                        'server_commit_ts': fmt_ts(r['commit_ts']) if r['commit_ts'] is not None else '-',
                        'commit_candidates': cand, 'commit_attr': attr_s,
                        'late_commit_after_timeout': 'yes' if r.get('late_commit_after_timeout') else 'no',
                        'timeout_ts': fmt_ts(tx['timeout_ts']) if tx['timeout'] else '-',
                        'finish_ms': tx['finish']['ms'] if tx['finish'] else '-',
                        'assertion': 'yes' if tx['assertions'] else 'no',
                        'outcome': tx['outcome']})

    # Controls from archived client serials.tsv.
    controls = cross_check(analyses, args.serials)
    with open(out / 'controls.tsv', 'w', newline='') as f:
        cols = ['run', 'step', 'serial', 'kind', 'result', 'client_size', 'server_size',
                'size_match', 'client_ack', 'server_ack', 'ack_match', 'client_commit',
                'server_commit', 'commit_candidates', 'commit_match', 'server_outcome',
                'server_timeout', 'server_assertion', 'late_commit_after_timeout',
                'raw_ack_after_timeout', 'outcome_match', 'note']
        w = csv.DictWriter(f, fieldnames=cols, delimiter='\t', lineterminator='\n', extrasaction='ignore')
        w.writeheader()
        for row in controls:
            w.writerow(row)

    # Device sparse negative controls.
    dev = Path(args.device_data)
    device = {}
    for tag in ('e0-insvc', 'e3-trace11'):
        d = dev / tag
        device[tag] = parse_device_journal(d / 'journal.txt', d / 'seq.log')
    (out / 'device-negative-controls.json').write_text(
        json.dumps(device, indent=2, ensure_ascii=False) + '\n')

    # Summary.
    summary = {'phoc_capabilities': check_capabilities(args.phoc_bin, args.phoc_deb),
               'runs': {}, 'controls': {}, 'device': device}
    for name, a in analyses.items():
        if a.get('error'):
            summary['runs'][name] = {'error': a['error']}
            continue
        txs = a['txs']
        action_txs = [t for t in txs if 'teardown' not in t['steps']]
        ser = [r for t in action_txs for r in t['serials']]
        summary['runs'][name] = {
            'cov': {k: v for k, v in a['cov'].items()},
            'transactions': len(action_txs),
            'teardown_transactions': len(txs) - len(action_txs),
            'outcomes': {}, 'timeouts': sum(1 for t in action_txs if t['timeout']),
            'assertions': sum(1 for t in action_txs if t['assertions']),
            'normal_finish_ms': [t['finish']['ms'] for t in action_txs
                                 if t['outcome'] == 'normal' and t['finish']],
            'late_commit_after_timeout_serials': [r['serial'] for r in ser
                                                  if r.get('late_commit_after_timeout')],
            'raw_ack_after_timeout_serials': [r['serial'] for r in ser
                                              if r.get('raw_ack_after_timeout')],
            'server_confirmed_commit_serials': [r['serial'] for r in ser
                                                if r.get('server_commit_confirmed')],
        }
        for t in action_txs:
            summary['runs'][name]['outcomes'][t['outcome']] = \
                summary['runs'][name]['outcomes'].get(t['outcome'], 0) + 1
    kinds = {}
    results = {}
    for r in controls:
        kinds[r.get('kind')] = kinds.get(r.get('kind'), 0) + 1
        results[r.get('result')] = results.get(r.get('result'), 0) + 1
    summary['controls'] = {'total': len(controls), 'kinds': kinds, 'results': results,
                           'mismatches': [r for r in controls if r.get('result') == 'mismatch']}
    (out / 'summary.json').write_text(json.dumps(summary, indent=2, ensure_ascii=False) + '\n')

    # Concise stdout.
    print(f'runs={len(analyses)} controls={len(controls)} results={results}')
    for name in ('A-rot', 'C-rot', 'C-nresume', 'A-nresume', 'A-cross', 'C-cross'):
        s = summary['runs'].get(name)
        if s and 'error' not in s:
            print(f"{name}: tx={s['transactions']} outcomes={s['outcomes']} "
                  f"timeouts={s['timeouts']} assertions={s['assertions']} "
                  f"late={s['late_commit_after_timeout_serials']}")
    return int(not controls or any(a.get('error') for a in analyses.values()) or
               any(r.get('result') in ('mismatch', 'unknown') for r in controls))


if __name__ == '__main__':
    sys.exit(main())
