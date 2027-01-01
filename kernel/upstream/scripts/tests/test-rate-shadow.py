#!/usr/bin/env python3
"""Offline rate-policy comparison. All candidate ledgers are read only."""
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import timedelta
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'send'))
import rate
import rate_shadow as shadow

CONFIG = json.loads(shadow.CONFIG.read_text())
NOW = rate.parse_utc(CONFIG['start_utc'])
LIST = 'linux-kernel@vger.kernel.org'
USB = 'linux-usb@vger.kernel.org'


def event(hours=0, kind='series', family='old', addresses=('a@example.org', LIST)):
    return dict(at=NOW - timedelta(hours=hours), kind=kind, family=family,
                msgid_first='<old@example.org>', addresses=addresses)


def check(rows, kind='series', family='new', addresses=('b@example.org', LIST), review=None):
    return shadow.reasons(rows, NOW, kind, family, addresses, CONFIG['aliases'], review)


class Shadow(unittest.TestCase):
    def test_daily(self):
        self.assertEqual(check([event()]), [])  # common domain + broadcast
        self.assertEqual(check([event(addresses=['B@example.org'])]), ['person-day'])
        self.assertEqual(check([event(NOW.hour + 1, addresses=['B@example.org'])]), [])  # previous UTC day
        self.assertEqual(check([event(addresses=['krzk+dt@kernel.org'])],
                               addresses=['krzk@kernel.org']), ['person-day'])
        self.assertEqual(check([event(), event()]), ['broadcast-day', 'global-day'])
        self.assertEqual(check([event(), event()], addresses=['x@other.org']), ['global-day'])
        self.assertEqual(check([event(addresses=[USB])], addresses=[USB]), ['target-day'])

    def test_rolling_seven_days(self):
        self.assertEqual(check([event(40, addresses=[USB]), event(167, addresses=[USB])],
                               addresses=[USB]), ['target-week'])
        self.assertEqual(check([event(40, addresses=[USB]), event(168, addresses=[USB])],
                               addresses=[USB]), ['target-week'])
        self.assertEqual(check([event(40, addresses=[USB]), event(169, addresses=[USB])],
                               addresses=[USB]), [])
        self.assertEqual(check([event(40), event(100)]), [])
        self.assertIn('family-48h', check([event(47)], family='old', review='<old@example.org>'))
        self.assertEqual(check([event(48)], family='old', review='<old@example.org>'), [])
        self.assertEqual(check([event(48)], family='old', review='<other@example.org>'), ['unreviewed-week'])
        self.assertEqual(check([event(167)], family='old'), ['unreviewed-week'])
        self.assertEqual(check([event(168)], family='old'), [])

    def test_replies_and_pings(self):
        self.assertEqual(check([event(kind='reply')] * 2, 'reply'), [])
        self.assertEqual(check([event(kind='reply')] * 3, 'reply'), ['reply-day'])
        self.assertEqual(check([event(kind='reply')] * 3), [])
        self.assertEqual(check([event(169), event(1, 'reply')], 'ping', 'old'), [])
        self.assertEqual(check([event(169), event(1, 'ping')], 'ping', 'old'), ['ping-week'])
        self.assertEqual(check([event(166)], 'ping', 'old'), ['ping-week'])
        self.assertEqual(check([event(169), event(2, 'ping')], family='old'), ['unreviewed-week'])
        self.assertEqual(check([event(169), event(2, 'ping')], family='old', review='<old@example.org>'), [])
        self.assertEqual(check([], 'ping', 'old'), ['unknown-parent'])
        self.assertEqual(check([event(1, 'ping')] * 3, 'reply'), [])
        r = dict(utc='2027-01-02T00:00:00Z', series='reply-demo', source='manual')
        self.assertEqual(shadow.event(r, CONFIG)['kind'], 'unknown')
        r.update(series='uninformative', source='schedule:reply')
        self.assertEqual(shadow.event(r, CONFIG)['kind'], 'reply')

    def test_window(self):
        args = SimpleNamespace(date=NOW.date().isoformat(), shadow_kind='series',
                               shadow_family=None, series='new')
        self.assertIn('shadow_reasons=[]', shadow.observe([], NOW, args, [LIST], True))
        self.assertIsNone(shadow.observe([], NOW - timedelta(seconds=1), args, [LIST], False))
        self.assertIsNone(shadow.observe([], NOW + shadow.WEEK, args, [LIST], False))
        self.assertEqual(rate.parse_utc(CONFIG['end_utc']), NOW + shadow.WEEK)

    def test_replay(self):
        rows = rate.read_ledger(rate.REPO_DEFAULT / rate.LEDGER)
        data = shadow.replay(rows, rate.parse_utc('2027-01-01T07:26:00Z'), CONFIG)
        self.assertEqual(data['counts'], {'series': 6, 'reply': 2})
        self.assertEqual([data[x] for x in ('messages', 'pairs', 'old_shared', 'independent')],
                         [20, 15, 15, 5])
        self.assertEqual(data['same_day_clear'], 5)
        self.assertFalse(any(e['old_blocked'] or e['shadow_reasons'] for e in data['events']))
        config = {**CONFIG, 'events': {}}
        for utc, meta in CONFIG['events'].items():
            if 'review_of' in meta:
                meta = {k: v for k, v in meta.items() if k != 'review_of'}
            config['events'][utc] = meta
        no_review = shadow.replay(rows, rate.parse_utc('2027-01-01T07:26:00Z'), config)
        self.assertEqual(sum('unreviewed-week' in e['shadow_reasons'] for e in no_review['events']), 3)
        two = shadow.replay(rows, rate.parse_utc('2026-12-25T06:00:00Z'), CONFIG)['events'][-2:]
        self.assertEqual([(r['old_kind'], r['kind'], r['shadow_reasons']) for r in two],
                         [('series', 'ping', [])] * 2)

    def test_cli_never_changes_production_verdict(self):
        with tempfile.TemporaryDirectory() as tmp:
            # Exercise the actual CLI both inside the shadow window and with a
            # broken sidecar, even after the real observation period is over.
            root = Path(tmp)
            src = root / 'scripts/send'
            src.mkdir(parents=True)
            for mod in (rate, shadow):
                shutil.copy(mod.__file__, src)
            cfg = root / 'versions/send-shadow.json'
            cfg.parent.mkdir()
            stamp = rate.datetime.now(rate.timezone.utc)
            def utc(days):
                return (stamp + timedelta(days=days)).strftime('%Y-%m-%dT%H:%M:%SZ')
            ledger = root / 'ledger.tsv'
            now = rate.datetime.now(rate.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
            row = f'{now}\told\texample.org\ta@example.org\t1\t-\tmanual\n'
            ledger.write_text(row)
            for addr, code in [('b@example.org', 1), ('b@other.org', 0)]:
                cmd = [sys.executable, src / 'rate.py', '--check', '--series', 'new', '--json',
                       '--to', addr, '--ledger', str(ledger)]
                before = subprocess.run(cmd, capture_output=True)
                active = json.dumps(dict(CONFIG, start_utc=utc(-1), end_utc=utc(6)))
                for payload, expected in ((active, b'shadow_reasons=[]'), ('{', b'unavailable')):
                    cfg.write_text(payload)
                    after = subprocess.run(cmd + ['--shadow-kind', 'series'], capture_output=True)
                    self.assertIn(expected, after.stderr)
                    self.assertEqual((before.returncode, after.returncode), (code, code))
                    self.assertEqual(json.loads(before.stdout), json.loads(after.stdout))
                    self.assertEqual(ledger.read_text(), row)


if __name__ == '__main__':
    unittest.main()
