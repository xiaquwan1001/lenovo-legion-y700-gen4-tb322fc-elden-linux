#!/usr/bin/env python3
"""Check one complete inner Phoc S3TRACE stream; no devices or old protocol logs."""
import argparse
from collections import defaultdict
from dataclasses import dataclass, field
import sys


def need(ok, reason):
    if not ok:
        raise ValueError(reason)


@dataclass
class Layer:
    lid: int
    conn: int
    gen: int  # zero for non-OSK layers
    role: int
    surface: int
    output: int
    mapped: int = 0
    pending: int = 0
    removed: bool = False
    paid_before_removal: bool = False
    dead: bool = False
    sent: set = field(default_factory=set)
    ack: int = 0
    wires: int = 0
    last_commit: int = -1
    due: bool = False
    balance: str = 'never-added'
    last_send: int = 0
    mapped_send: int = 0
    ever_mapped: bool = False
    adds: int = 0
    notifies: int = 0

    @property
    def name(self):
        return f'C{self.conn}/G{self.gen}/L{self.lid}'


def check(lines, connection=None):
    seq = stamp = tx = timer = armed_at = 0
    layers, roles, surfaces, requests = {}, {}, {}, {}
    generation, im, osks = defaultdict(int), {}, {}
    owners, timeouts, report = set(), [], []
    expect = None
    clearing = set()

    def live(lid):
        need(lid in layers and not layers[lid].dead, 'unknown/dead layer')
        return layers[lid]

    for line in lines:
        if 'S3TRACE' not in line:
            continue
        parts = line.split()
        need(len(parts) >= 4 and parts[0] == 'S3TRACE', 'damaged trace')
        _, n, us, op, *args = parts
        need(all(x.isascii() and x.isdigit() for x in [n, us, *args]), 'bad number')
        need(int(n) == seq+1 and int(us) >= stamp, 'sequence/time gap')
        seq, stamp, a = int(n), int(us), list(map(int, args))
        prefix = f'#{seq} {op}'
        need((seq == 1) == (op == 'begin'), 'missing/duplicate begin')
        if expect:
            need(op == expect, 'expected '+expect)
            expect = None
        if op == 'begin':
            need(not a, 'bad begin')
        elif op == 'im':
            c, obj = a
            need(c and obj and c not in im, 'overlapping IM')
            generation[c] += 1
            im[c] = obj
            report.append(f'{prefix} C{c}/G{generation[c]} im={obj}')
        elif op == 'im-end':
            c, obj = a
            need(im.pop(c, None) == obj, 'wrong IM end')
            report.append(f'{prefix} C{c}/G{generation[c]} im={obj}')
        elif op == 'role':
            c, role, osk = a
            k = c, role
            need(c and role and osk in (0, 1) and k not in roles and k not in requests, 'role reuse')
            gen = generation[c] if osk and c in im else 0
            if osk:
                need(gen and (c, gen) not in osks, 'ambiguous OSK generation')
                osks[c, gen] = None
            requests[k] = gen
        elif op == 'new':
            lid, c, role, sid, out = a
            k = c, role
            need(lid == len(layers)+1 and sid and out and k in requests and
                 (c, sid) not in surfaces, 'invalid layer identity')
            gen = requests.pop(k)
            if gen:
                need(c in im and generation[c] == gen, 'stale generation')
                osks[c, gen] = lid
            l = layers[lid] = Layer(lid, c, gen, role, sid, out)
            roles[k] = surfaces[c, sid] = lid
            report.append(f'{prefix} {l.name} role={role} surface={sid} O{out}')
        elif op == 'wire':
            c, sid = a
            if (c, sid) in surfaces:
                l = live(surfaces[c, sid])
                l.wires += 1
                l.last_commit = -1
                report.append(f'{prefix} {l.name}')
        elif op == 'ack':
            c, role, serial = a
            l = live(roles.get((c, role)))
            need(serial in l.sent and serial > l.ack, 'unknown/old ack')
            l.ack, l.wires, l.last_commit = serial, 0, -1
            report.append(f'{prefix} {l.name} raw={serial}')
        elif op in ('add', 'arm', 'notify', 'cancel', 'timeout', 'abort', 'dispose', 'refused'):
            t, lid, before, after, clock = a
            need(before == len(owners), 'before count')
            if op == 'add' and not before:
                need(t == tx+1 and not timer, 'wrong transaction start')
                tx = t
                expect = 'arm'
            if op == 'arm':
                need(clock and not timer and before == 1, 'timer arm')
                timer, armed_at = clock, stamp
            need(t == tx and clock == timer, 'transaction/timer mismatch')
            who = '-'
            if op in ('add', 'notify'):
                l = live(lid)
                who = l.name
                if op == 'add':
                    need(not l.pending and lid not in owners, 'duplicate add')
                    owners.add(lid)
                    l.adds += 1
                    l.balance = 'waiting'
                else:
                    need(lid in owners and l.balance == 'matched', 'foreign/late notify')
                    owners.remove(lid)
                    clearing.add(lid)
                    l.notifies += 1
                    l.balance = 'notified'
                    l.paid_before_removal = not l.removed
                    if not owners:
                        expect = 'cancel'
            else:
                need(not lid, 'unexpected layer or refused notify')
                if op == 'cancel':
                    need(timer and not owners, 'timer cancel')
                    timer = 0
                elif op == 'timeout':
                    need(timer and owners, 'empty timeout')
                    need(all(layers[i].pending for i in owners), 'missing send')
                    timeouts.append((tx, owners.copy(), stamp-armed_at,
                                     {i for i in owners if layers[i].dead}))
                    who = ','.join(f'{layers[i].name}:{layers[i].pending}:' +
                                   ('dead' if layers[i].dead else 'live') for i in sorted(owners))
                    expect, timer = 'abort', 0
                elif op == 'abort':
                    need(not timer and owners and timeouts and timeouts[-1][0] == tx, 'unpaired abort')
                    for i in owners:
                        layers[i].balance = 'aborted'  # pending serial does NOT clear
                    owners.clear()
                else:
                    need(op == 'arm', 'incomplete transaction')
            need(after == len(owners), 'after count')
            report.append(f'{prefix} T{tx} {who} {before}->{after} timer={clock}')
        else:
            lid, out, mapped, pending, current, nxt = a
            l = live(lid)
            if l.due:
                # arrange() inside commit can supersede the serial before match.
                need(op in ('send', 'match'), 'missing current match')
            if op in ('detach', 'unmap'):
                l.removed = True
            if op == 'detach':
                need(l.output and not out, 'bad detach')
                l.output = 0
            if op in ('map', 'unmap'):
                need(l.mapped != int(op == 'map'), 'duplicate map state')
                l.mapped = int(op == 'map')
                l.ever_mapped |= bool(mapped)
            need(out == l.output and mapped == l.mapped, 'output/map mismatch')
            need(op == 'send' or not nxt, 'unexpected serial')
            if op == 'clear':
                need(lid in clearing, 'unpaired clear')
                clearing.remove(lid)
                l.pending = 0
            need(pending == l.pending, 'pending mismatch')
            if op == 'send':
                need(nxt and nxt not in l.sent and lid in owners and l.balance == 'waiting',
                     'send without current add')
                if l.due and nxt > l.last_commit:
                    l.due = False
                l.sent.add(nxt)
                l.pending = l.last_send = nxt
                l.mapped_send = mapped
                l.paid_before_removal = False
                l.removed = not out
            elif op == 'commit':
                l.last_commit = current if l.wires else -1
                l.due = bool(out and pending and current >= pending)
            elif op == 'match':
                need(l.due and out and pending and current >= pending and current == l.last_commit == l.ack
                     and l.wires and lid in owners, 'invalid current or stale match')
                l.due = False
                l.balance = 'matched'
                expect = 'notify'
            elif op == 'destroy':
                need(not mapped and lid not in clearing and (lid not in owners or pending), 'bad destroy')
                l.dead = True
                del roles[l.conn, l.role], surfaces[l.conn, l.surface]
            else:
                need(op in ('clear', 'map', 'unmap', 'detach'), 'unknown event')
            report.append(f'{prefix} {l.name} O{out} m={mapped} p={pending}->{l.pending} cur={current}')

    need(seq and not expect and not owners and not timer and not clearing and not requests
         and not any(l.due for l in layers.values()),
         'empty/incomplete stream')
    candidates = [c for c, g in osks if g == 2 and (connection is None or c == connection)]
    need(len(candidates) == 1, 'select exactly one connection with G2')
    c, = candidates
    need(all(osks.get((c, g)) for g in range(1, generation[c]+1)), 'missing OSK generation')
    l = layers[osks[c, 2]]
    need(l.dead and layers[osks[c, 1]].dead, 'missing G1/G2 destroy')
    need(c not in im or generation[c] > 2, 'missing G2 IM end')
    for t, ids, elapsed, dead in timeouts:
        owner = 'multiple' if len(ids) > 1 else 'G2' if l.lid in ids else 'other'
        when = ('dead' if l.lid in dead else 'live') if l.lid in ids else 'absent'
        report.append(f'T{t} timeout={len(ids)} owner={owner} G2={when} arm_us={elapsed}')
    # This classifies only the server's last configure. 'wire' cannot prove
    # that the client submitted no buffer or that the stimulus was correct.
    window = 'unmatched'
    if l.last_send and l.ack == l.last_send:
        if l.balance == 'notified' and l.wires == 1 and l.paid_before_removal:
            window = 'one-commit-paid'
        elif l.pending and not l.wires:
            window = 'ack-no-commit'
        elif l.pending:
            window = 'wire-not-paid'
    report.append(f'{l.name} adds={l.adds} notifies={l.notifies} final={l.balance} '
                  f'last={l.last_send} raw={l.ack} wires_after_ack={l.wires} '
                  f'mapped_at_send={l.mapped_send} ever_mapped={int(l.ever_mapped)} '
                  f'destroy_output={l.output} timeouts={len(timeouts)} window={window}')
    return report


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('log', help='one private phoc.log or - for stdin')
    p.add_argument('--connection', type=int, help='OSK connection if more than one G2')
    args = p.parse_args()
    try:
        with (sys.stdin if args.log == '-' else open(args.log, errors='replace')) as f:
            print(*check(f, args.connection), sep='\n')
    except (OSError, ValueError) as exc:
        sys.exit(f'S3 inconclusive: {exc}')
