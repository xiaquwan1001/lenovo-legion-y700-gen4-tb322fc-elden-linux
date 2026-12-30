#!/usr/bin/env python3
"""Offline mail-schedule-run regression. No real sender, git send-email or account."""
import os
from datetime import datetime, timezone
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class Schedule(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.env = dict(HOME=tmp.name, PATH=os.defpath, GIT_CONFIG_NOSYSTEM='1')
        self.day = datetime.now(timezone.utc).date().isoformat()
        subprocess.run(['git', 'init', '-q'], cwd=tmp.name, env=self.env, check=True)
        scripts = self.root / 'kernel/upstream/scripts'
        (scripts / 'send').mkdir(parents=True)
        for file in ('mail-schedule-run.sh', 'mail-draft-check.py', 'send/rate.py'):
            shutil.copy(Path(__file__).resolve().parent / file, scripts / file)
        self.script = scripts / 'mail-schedule-run.sh'
        versions = scripts.parent / 'versions'
        versions.mkdir()
        self.ledger = versions / 'send-log.tsv'
        self.ledger.touch()
        self.schedule = versions / 'send-schedule.tsv'
        self.schedule.write_text(
            f'{self.day}\tseries\tfixture\t-\tfixture\t-\t-\n'
            f'{self.day}\treply\treply-demo\t-\treply-demo\t-\tfixture\n')
        # Only the stand-ins exist under the temporary git root and HOME.
        (scripts / 'send-gate.sh').write_text(r'''set -eu
[[ " $* " == *' --cross-gate '* ]] || exit 2
if [[ $1 == check ]]; then [[ ! -e fail-check ]]; exit; fi
[[ $1 == send ]] || exit 2
if [[ " $* " == *' --dry-run '* ]]; then echo preview >>calls; exit; fi
[[ " $* " == *' --yes '* ]] || exit 2
echo series >>calls
[[ ! -e fail-send ]] || exit 1
[[ ! -e no-record ]] || exit 0
printf '%s\tfixture\texample.org\ta@example.org\t2\t<x@example.org>\tfixture-sent-123.txt\n' "$(date -u +%FT%TZ)" >>"$SEND_LOG_LEDGER"
''')
        (scripts / 'send/approval.sh').write_text('''if [[ $1 == --fingerprint ]]; then
  if [[ -e extra-patch ]]; then echo changed; else echo fp; fi
  exit
fi
[[ $1 == --status ]] || exit 2
if [[ $3 == fixture ]]; then
  printf 'status: approved\\nfingerprint: fp\\nsend_conf: fixture/SEND.conf (sha256 xyz, SERIES_NAME fixture)\\n'
  exit
fi
printf 'status: approved\\nartifacts: reply-demo/reply.txt\\n'
[[ ! -e stale ]]
''')
        draft = self.root / 'reply-demo/reply.txt'
        draft.parent.mkdir()
        draft.write_text('Subject: Re: fixture\nTo: A <a@example.org>\nCc: one@example.org,\n two@example.org\n'
                         'In-Reply-To: <m@example.org>\nReferences: <m@example.org>\n\nTests only.\n')
        sender = self.root / '.local/bin/send-mail-ustc.py'
        sender.parent.mkdir(parents=True)
        sender.write_text('''import sys
from pathlib import Path
with open('calls', 'a') as f:
    print('reply' if '--send' in sys.argv else 'preview-reply', file=f)
if not Path('missing-mid').exists():
    print('Message-ID: <reply@example.org>')
''')

    def run_schedule(self, *args, ok=True, **env):
        result = subprocess.run(['bash', self.script, *args], env={**self.env, **env},
                                cwd=self.root, capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, ok, result.stdout + result.stderr)
        calls = self.root / 'calls'
        return calls.read_text().splitlines() if calls.exists() else []

    def test_preview_and_date_override(self):
        self.assertEqual(self.run_schedule('--dry-run', MAIL_SCHEDULE_DATE='2000-01-01'), [])
        self.assertEqual(self.run_schedule(MAIL_SCHEDULE_DATE=self.day, ok=False), [])
        self.assertEqual(self.run_schedule('--dryrun', ok=False), [])
        self.assertEqual(self.run_schedule('--dry-run'), ['preview', 'preview-reply'])
        self.assertEqual(self.ledger.read_text(), '')

    def test_missing_tree_and_failed_check(self):
        (self.root / 'fail-check').touch()
        self.assertEqual(self.run_schedule(ok=False), [])
        self.assertEqual(self.run_schedule('--dry-run', ok=False), [])
        (self.root / 'fail-check').unlink()
        self.schedule.write_text(self.schedule.read_text().replace('fixture\t-\t-', 'fixture\tmissing\t-'))
        self.assertEqual(self.run_schedule(ok=False), [])

    def test_changed_patch_set(self):
        (self.root / 'extra-patch').touch()
        self.assertEqual(self.run_schedule(ok=False), [])

    def test_missing_dependency_column(self):
        self.schedule.write_text(f'{self.day}\treply\treply-demo\t-\treply-demo\n')
        self.assertEqual(self.run_schedule(ok=False), [])

    def test_failed_send(self):
        (self.root / 'fail-send').touch()
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.assertEqual(self.run_schedule(ok=False), ['series'])

    def test_no_series_ledger(self):
        (self.root / 'no-record').touch()
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.assertEqual(self.run_schedule(ok=False), ['series'])

    def test_approval_rc_and_idempotence(self):
        (self.root / 'stale').touch()
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        (self.root / 'stale').unlink()
        self.assertEqual(self.run_schedule(), ['series', 'reply'])
        self.assertEqual(self.run_schedule(), ['series', 'reply'])
        rows = self.ledger.read_text().splitlines()
        self.assertEqual(len(rows), 2)
        self.assertEqual(rows[1].split('\t')[3:6], ['a@example.org,one@example.org,two@example.org',
                                                   '1', '<reply@example.org>'])

    def test_reply_rate_limit(self):
        self.ledger.write_text(''.join(f'{self.day}T00:00:0{i}Z\treply-old-{i}\texample.org\t'
                                       f'two@example.org\t1\t-\tmanual\n' for i in range(3)))
        self.assertEqual(self.run_schedule(ok=False), ['series'])

    def test_ambiguous_reply_not_retried(self):
        (self.root / 'missing-mid').touch()
        self.assertEqual(self.run_schedule(ok=False), ['series', 'reply'])
        self.assertEqual(self.run_schedule(ok=False), ['series', 'reply'])
        self.assertEqual(len(self.ledger.read_text().splitlines()), 1)

    def test_prior_day_does_not_unlock_reply(self):
        self.ledger.write_text('2000-01-01T00:00:00Z\tfixture\texample.org\ta@example.org\t2\t'
                               '<x@example.org>\tfixture-sent-123.txt\n')
        self.assertEqual(self.run_schedule(ok=False), [])


if __name__ == '__main__':
    unittest.main()
