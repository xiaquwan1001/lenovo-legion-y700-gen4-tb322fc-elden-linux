#!/usr/bin/env python3
"""Offline B8 corpus and in-memory mutations. Stable stdout for the review diff."""

from collections import Counter
from dataclasses import asdict
from hashlib import sha256
import json
from pathlib import Path

from h2_early_samples import Reject, project


ART = Path(__file__).resolve().parents[1] / 'reports' / 'artifacts'
MANIFEST = ART / 'h2-c1-early-samples-20270101' / 'rounds.txt'
LOGS = ART / 'h2-c1-early-udevd-20270101'


def check(ok, label):
    if not ok:
        raise AssertionError(label)


def corpus():
    logs, boots, invocations = {}, {}, set()
    counts = Counter()
    for line in MANIFEST.read_text().splitlines():
        if line.startswith('#'):
            continue
        name, boot, digest, expected = line.split()
        raw = (LOGS / name).read_bytes()
        check(sha256(raw).hexdigest() == digest, f'{name}: digest')
        check(name not in logs and boot not in boots.values(), f'{name}: duplicate')
        logs[name], boots[name] = raw.decode(), boot
        try:
            result = project(logs[name], expected_boot=boot)
        except Reject as exc:
            kind, data = 'reject', {'reason': str(exc)}
            check(str(exc).startswith('rows='), f'{name}: unexpected rejection: {exc}')
        else:
            kind, data = result.kind, asdict(result)
            check(result.invocation not in invocations, f'{name}: reused invocation')
            invocations.add(result.invocation)
            if kind == 'readback':
                try:
                    result.bracket_fields()
                except Reject:
                    pass
                else:
                    raise AssertionError('readback exported a bracket')
        check(kind == expected, f'{name}: {kind} != {expected}')
        print(name, kind, json.dumps(data))
        counts[kind] += 1
    check(counts == {'bracket': 4, 'readback': 2, 'reject': 3}, counts)
    return logs, boots


def mutations(logs, boots):
    raw, boot = logs['run1.txt'], boots['run1.txt']
    original = project(raw, expected_boot=boot)
    check(original.bracket_fields() == (
        bytes.fromhex('ce024a9c39964afd984cd7c89b5fb82e'), 10528947, 11638989, 11649058,
        11662702, 11900301, 12168528, 11915192, 12181541, 123), 'B7 field order')
    print('run1 field-order=invocation,exec,pre_begin,pre_end,event,post0,post1,end0,end1,pid OK')
    summary = [s for s in raw.splitlines() if s.startswith(('B6 evidence=', 'B6 complete', 'qemu_rc='))]
    check(len(summary) == 3, 'fixture summaries')
    outcomes = Counter()

    def case(label, text, reason=None, *, expected=boot, pre=original.pre):
        # All negative mutations keep the original success markers intact.
        check(all(s in text for s in summary), label + ': lost summary')
        check(text != raw or expected != boot, label + ': no mutation')
        try:
            result = project(text, expected_boot=expected)
        except Reject as exc:
            check(reason and str(exc).startswith(reason), f'{label}: {exc}')
            kind = 'reject'
            print(label, kind, str(exc))
        else:
            check(not reason and result.pre == pre and result.post == original.post,
                  f'{label}: unexpected projection {result}')
            kind = result.kind
            print(label, kind, 'pre=' + str(pre))
        outcomes[kind] += 1

    def samples(s, state):
        return [l for l in s.splitlines(keepends=True) if 'sample_us=' in l and state in l]

    pre = samples(raw, 'activating/start')
    p, q = samples(raw, 'active/running')
    case('external-wrong-round', raw, 'wrong or duplicate boot', expected=boots['run2.txt'])
    case('zero-expectation', raw, 'invalid expected boot', expected='00000000-0000-0000-0000-000000000000')
    case('wrong-guest', raw.replace(boot, boots['run2.txt']), 'wrong or duplicate boot')
    case('double-round', raw + raw, 'wrong or duplicate boot')
    case('mixed-rounds', raw + logs['late.txt'], 'wrong or duplicate boot')
    case('foreign-pre-in-order', raw.replace(pre[1], samples(logs['run2.txt'], 'activating/start')[1]),
         'invocation changed')
    case('not-private', raw.replace('/run/systemd/private', '/run/dbus/system_bus_socket'), 'bad peer')
    case('not-pid1', raw.replace('peer_pid=1', 'peer_pid=2'), 'bad peer')
    case('not-root', raw.replace('peer_uid=0', 'peer_uid=1'), 'bad peer')
    peer = next(l for l in raw.splitlines(keepends=True) if 'peer_pid=' in l)
    case('peer-missing', raw.replace(peer, ''), 'bad sample or framing')
    case('duplicate-peer', raw + peer, 'missing, duplicated or unordered header')
    case('wrong-unit', raw.replace('GetUnit systemd-udevd.service', 'GetUnit other.service'), 'bad sample')
    case('no-samples', ''.join(l for l in raw.splitlines(keepends=True) if 'sample_us=' not in l), 'rows=0')
    case('drop-pre', raw.replace(''.join(pre), ''), pre=None)
    case('drop-last-pre', raw.replace(pre[-1], ''), pre=(11378483, 11388242))
    case('one-post', raw.replace(q, ''), 'rows=22 omitted=0 first_id=0 crossing=0 post=1')
    case('repeat-post', raw.replace(q, p), 'sample replay')
    case('repeat-early-pre', raw.replace(pre[1], pre[0]), 'sample replay')
    case('reverse-pre', raw.replace(pre[0] + pre[1], pre[1] + pre[0]), 'sample replay')
    case('overlap-post', raw.replace('12168528', '11915192'), 'sample replay')
    case('inverted-post', raw.replace('12181541', '12168527'), 'sample replay')
    case('malformed-early-row', raw.replace('sample_us=', 'sample_us=!', 1), 'bad sample')
    case('restarted-idle', raw.replace('NRestarts=0', 'NRestarts=1', 1), 'nonzero NRestarts')
    case('restarted-post', raw.replace(q, q.replace('NRestarts=0', 'NRestarts=1')), 'nonzero NRestarts')
    case('changed-id', raw.replace(original.invocation, 'a' * 32, 1), 'invocation changed')
    case('zero-ids', raw.replace(original.invocation, '0' * 32), 'invalid idle sample')
    case('pid-drift-pre', raw.replace('MainPID=123', 'MainPID=122', 1), 'PID or exec changed')
    case('exec-drift-post', raw.replace(q, q.replace('10528947', '10528948')), 'PID or exec changed')
    case('exec-before-idle', raw.replace('10528947', '10335203'), 'invalid PID or exec time')
    case('event-drift', raw.replace(p, p.replace('11662702', '11662703')), 'invalid or changed event')
    case('event-in-future', raw.replace(p, p.replace('11662702', '11915193')), 'invalid or changed event')
    # An active sample enclosing the event is not post 1. Supply two fresh reads or reject.
    crossing = p.replace('11900301,11915192', '11662000,11663000')
    case('crossing-not-post', raw.replace(p, crossing), 'rows=23 omitted=0 first_id=0 crossing=1 post=1')
    case('crossing-plus-two-post', raw.replace(p, crossing + p))
    case('crossing-event-drift', raw.replace(p, crossing.replace('11662702', '11662703') + p),
         'invalid or changed event')
    # A final activating Get can also finish on/after the event with a stale zero.
    case('touching-pre-end', raw.replace('11649058]', '11662702]'), pre=(11378483, 11388242))
    case('only-crossing-pre', raw.replace(''.join(pre[:-1]), '').replace('11649058]', '11663000]'), pre=None)
    claim = 'B7 claim boot=' + boot.replace('-', '') + ' fs=' + 'b' * 32 + '\n'
    wrong = claim.replace(boot.replace('-', ''), 'a' * 32)
    case('wrong-claim', raw.replace('B5 address=', wrong + 'B5 address='), 'wrong or duplicate claim')
    print('success-markers-retained', sum(outcomes.values()), dict(outcomes))

    review = logs['review-first-id.txt']
    review_boot = boots['review-first-id.txt']
    torn, *stable = samples(review, 'activating/start')
    without_pre = review.replace(''.join(stable), '').replace('B6 discard first-id-assignment\n', '')
    check(project(without_pre, expected_boot=review_boot).kind == 'readback', 'used first ID as pre')
    bad_tail = torn.replace('2b543cb7894042f7bb1f0ae8aa50741f', 'a' * 32)
    try:
        project(review.replace(torn, bad_tail), expected_boot=review_boot)
    except Reject as exc:
        check(str(exc) == 'invocation changed', str(exc))
    else:
        raise AssertionError('lost binding to first nonzero ID')
    print('review first-id-only=readback changed-tail=reject')

    stripped = '\n'.join(s for s in raw.splitlines() if s not in summary)
    check(project(stripped, expected_boot=boot) == original, 'depends on summary')
    writer = stripped.replace('B5 address=', claim + 'B5 address=')
    check(project(writer, expected_boot=boot) == original, 'writer claim')
    print('without-summary=unchanged synthetic-matching-claim=unchanged')

    # A consistent wholesale substitution is not an internal contradiction.
    # Check against the original frozen digest, not a digest from the replacement.
    swapped = logs['run2.txt'].replace(boots['run2.txt'], boot)
    check(project(swapped, expected_boot=boot).invocation != original.invocation, 'substitution')
    check(sha256(swapped.encode()).digest() != sha256(raw.encode()).digest(), 'same archived bytes')
    print('wholesale-substitution internally-consistent=yes frozen-digest=reject')

    # A second independent call with identical input cannot tell it is a replay.
    # Model an external single-use plan in memory only, not persistent storage.
    check(project(raw, expected_boot=boot) == original, 'non-deterministic replay')
    plan = {'round1': boot}
    check(project(raw, expected_boot=plan.pop('round1')) == original, 'first use')
    check(plan.pop('round1', None) is None, 'external plan reused')
    print('whole-log-replay stateless=indistinguishable external-single-use-plan=no-second-expectation')


if __name__ == '__main__':
    mutations(*corpus())
