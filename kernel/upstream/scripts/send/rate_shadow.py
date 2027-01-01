#!/usr/bin/env python3
"""Read-only counterfactual. Never record, override, or return a send verdict."""
import argparse
import json
from collections import Counter
from datetime import datetime, timedelta, timezone
from itertools import combinations
from pathlib import Path

if __package__:
    from . import rate
else:
    import rate

CONFIG = Path(__file__).resolve().parents[2] / 'versions/send-shadow.json'
WEEK = timedelta(days=7)


def event(row, config):
    """Only annotated rows may turn a manual event into a known ping/review."""
    meta = config['events'].get(row['utc'], {})
    if meta and (row['series'] != meta['series'] or not meta['evidence']):
        raise ValueError('shadow annotation mismatch: ' + row['utc'])
    # Preserve provenance for older rows. Do not treat a directory name as
    # evidence that an unclassified manual message really was a technical reply.
    source = row['source']
    name = Path(source).name
    default = 'series' if name.startswith('sent-') or '-sent-' in name else 'unknown'
    if source in ('schedule:reply', 'manual-reply'):
        default = 'reply'
    kind = meta.get('kind', default)
    if kind not in ('series', 'reply', 'ping', 'unknown'):
        raise ValueError(kind)
    return dict(row, kind=kind, family=meta.get('family', rate.series_family(row['series'])),
                review_of=meta.get('review_of'), at=rate.parse_utc(row['utc']))


def recipients(addrs, aliases):
    addrs = {a.lower() for a in addrs}
    people = {aliases.get(a, a) for a in addrs if not rate.is_list_addr(a)}
    return people, rate.pace_keys(addrs), addrs & rate.BROADCAST_LISTS


def reasons(history, at, kind, family, addrs, aliases, review_of=None, prior=()):
    """History contains only earlier events. UTC day and rolling window differ."""
    if kind not in ('reply', 'series', 'ping') or not addrs:
        return ['unknown-event']
    recent = [r for r in history if at - WEEK <= r['at'] <= at]
    today = [r for r in recent if r['at'].date() == at.date()]
    if kind == 'reply':
        counts = Counter(a for r in today if r['kind'] in ('reply', 'unknown')
                         for a in set(map(str.lower, r['addresses'])))
        return ['reply-day'] if any(counts[a.lower()] >= 3 for a in addrs) else []
    if not family:
        return ['unknown-family']
    same = [r for r in (*prior, *history) if r['family'] == family and r['at'] <= at
            and r['kind'] in ('series', 'ping', 'unknown')]
    if kind == 'ping':
        if not any(r['kind'] == 'series' for r in same):
            return ['unknown-parent']
        return ['ping-week'] if any(at - r['at'] < WEEK for r in same) else []
    hits = set()
    last = max((r for r in same if r['kind'] != 'ping'), key=lambda r: r['at'], default=None)
    if last:
        if at - last['at'] < timedelta(hours=48):
            hits.add('family-48h')
        # A ping is not a new version, but don't immediately follow it with an
        # unsolicited resend. A review must refer to the latest actual series.
        reviewed = (last['kind'] == 'series' and review_of and review_of != '-'
                    and review_of == last['msgid_first'])
        if not reviewed and any(at - r['at'] < WEEK for r in same):
            hits.add('unreviewed-week')
    people, targets, broadcast = recipients(addrs, aliases)
    daily = [r for r in today if r['kind'] in ('series', 'unknown')]
    if len(daily) >= 2:
        hits.add('global-day')
    seen = Counter()
    for r in daily:
        p, t, b = recipients(r['addresses'], aliases)
        if p & people:
            hits.add('person-day')
        if t & targets:
            hits.add('target-day')
        seen.update(b)
    if any(seen[a] >= 2 for a in broadcast):
        hits.add('broadcast-day')
    used = Counter(a for r in recent if r['kind'] in ('series', 'unknown')
                   for a in rate.pace_keys(r['addresses']))
    if any(used[a] >= 2 for a in targets):
        hits.add('target-week')
    return sorted(hits)


def history_until(rows, config, at):
    events = [event(r, config) for r in rows if rate.parse_utc(r['utc']) <= at]
    return sorted(events, key=lambda r: r['at'])


def family_history(config):
    # Old series not in send-log: use only for family clocks, never as
    # invented ledger rows, daily counts or replayed deliveries.
    return [dict(family=k, kind='series', at=rate.parse_utc(v['utc']),
                 msgid_first=v['mid'], addresses=[]) for k, v in config['prior_series'].items()]


def observe(rows, at, args, addrs, blocked):
    config = json.loads(CONFIG.read_text())
    if not rate.parse_utc(config['start_utc']) <= at < rate.parse_utc(config['end_utc']):
        return None
    if args.date != at.date().isoformat():
        return 'date-preview: not comparable'
    history = history_until(rows, config, at)
    family = args.shadow_family
    if not family and args.shadow_kind == 'series':
        family = rate.series_family(args.series or '')
    review = config.get('candidate_reviews', {}).get(args.series, {})
    hits = reasons(history, at, args.shadow_kind, family, addrs, config['aliases'],
                   review_of=review.get('review_of') if review.get('evidence') else None,
                   prior=family_history(config))
    return f"old_blocked={bool(blocked)} kind={args.shadow_kind} shadow_reasons={hits}"


def replay(rows, at, config):
    events = history_until(rows, config, at)
    prior = family_history(config)
    window = [r for r in events if r['at'] > at - WEEK]
    series = [r for r in window if r['kind'] == 'series']
    pairs = list(combinations(series, 2))
    aliases = config['aliases']
    independent = 0
    same_day_clear = 0
    for a, b in pairs:
        pa, ta, _ = recipients(a['addresses'], aliases)
        pb, tb, _ = recipients(b['addresses'], aliases)
        if not (pa & pb or ta & tb or a['family'] == b['family']):
            independent += 1
        # Controlled pair experiment: no unrelated history, same UTC day.
        # Not a projection of capacity under the full rolling window.
        if not reasons([a], a['at'], 'series', b['family'], b['addresses'], aliases):
            same_day_clear += 1
    report = []
    for i, r in enumerate(events):
        now, name, addrs = r['at'], r['series'], r['addresses']
        if now <= at - WEEK:
            continue
        # Keep *actual* preceding traffic, even when either policy would have
        # declined it. A different outcome never edits the historical event.
        past, day = events[:i], r['utc'][:10]
        old_kind = rate.event_kind(name)
        if old_kind == 'reply':
            blocked = rate.check_replies(past, addrs, day, 3)[1]
        else:
            blocked = (rate.check(past, rate.keys_for(addrs, name), day, 1)[1] or
                       rate.check_pace(past, addrs, name, now, 7, 2, 2)[0])
        hits = reasons(past, now, r['kind'], r['family'], addrs, aliases, r['review_of'], prior)
        report.append(dict(utc=r['utc'], series=name, old_kind=old_kind, old_blocked=bool(blocked),
                           kind=r['kind'], shadow_reasons=hits))
    return dict(as_of=at.isoformat(), counts=dict(Counter(r['kind'] for r in window)),
                messages=sum(int(r['n_msg']) for r in window), pairs=len(pairs),
                old_shared=sum(bool(rate.effective_keys(a) & rate.effective_keys(b)) for a, b in pairs),
                independent=independent, same_day_clear=same_day_clear, events=report)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--as-of', type=rate.parse_utc, default=datetime.now(timezone.utc))
    parser.add_argument('--ledger', type=Path, default=rate.REPO_DEFAULT / rate.LEDGER)
    args = parser.parse_args()
    if not args.ledger.is_file():
        parser.error('ledger not found')
    print(json.dumps(replay(rate.read_ledger(args.ledger), args.as_of, json.loads(CONFIG.read_text())), indent=2))
