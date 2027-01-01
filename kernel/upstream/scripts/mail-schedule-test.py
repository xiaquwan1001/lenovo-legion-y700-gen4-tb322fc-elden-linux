#!/usr/bin/env python3
"""Offline mail-schedule-run regression. No real sender, git send-email or account."""
import json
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
        self.src = Path(__file__).resolve().parent
        (scripts.parent / 'cpg').symlink_to(self.src.parent / 'cpg')
        for file in ('mail-schedule-run.sh', 'mail-draft-check.py', 'mail-sub-check.py',
                     'send/rate.py', 'send/rate_shadow.py'):
            shutil.copy(Path(__file__).resolve().parent / file, scripts / file)
        self.script = scripts / 'mail-schedule-run.sh'
        versions = scripts.parent / 'versions'
        versions.mkdir()
        shutil.copy(self.src.parent / 'versions/send-shadow.json', versions)
        self.ledger = versions / 'send-log.tsv'
        self.ledger.touch()
        self.env['SEND_LOG_LEDGER'] = str(self.ledger)
        self.blacklist = versions / 'mail-rcpt-blacklist.tsv'
        self.blacklist.touch()
        (versions / 'mail-subscriptions.tsv').touch()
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
        # Only the series approval is stubbed. The reply goes through the real
        # approval code in the throwaway git root, with its own empty ledgers.
        self.env['REAL_APP'] = str(self.src / 'send/approval.sh')
        (scripts / 'send/approval.sh').write_text(r'''if [[ $3 != fixture ]]; then
  exec bash "$REAL_APP" "$@"
fi
if [[ $1 == --fingerprint ]]; then
  if [[ -e extra-patch ]]; then echo changed; else echo fp; fi
  exit
fi
[[ $1 == --status ]] || exit 2
printf 'status: approved\nfingerprint: fp\nsend_conf: fixture/SEND.conf (sha256 xyz, SERIES_NAME fixture)\n'
''')
        self.draft = self.root / 'reply-demo/reply.txt'
        self.draft.parent.mkdir()
        self.conf = self.draft.with_name('SEND.conf')
        self.conf.write_text('SERIES_NAME="reply-demo"\nTO="a@example.org"\n'
                             'CC="one@example.org, two@example.org"\nPATCH_GLOB="reply.txt"\n')
        self.text = ('Subject: Re: [PATCH v2 3/6] demo: read ID\nTo: A <a@example.org>\n'
                     'Cc: one@example.org,\n two@example.org\n'
                     'In-Reply-To: <20261205005118.884885-4@x.org>\n'
                     'References: <20261205005118.884885-1@x.org>\n <20261205005118.884885-4@x.org>\n\n'
                     '> +\tret = read_id();\n\n'
                     'At demo.c:126 the I2C error is lost. Can we keep -EIO?\n\n'
                     'Assisted-by: test fixture (LLM) for drafting\n')
        self.draft.write_text(self.text)
        (self.root / 'parent').write_text('Subject: [PATCH v2 3/6] demo: read ID\n'
                                          'References: <20261205005118.884885-1@x.org>\n'
                                          'Message-ID: <20261205005118.884885-4@x.org>\n\n'
                                          'diff --git a/demo.c b/demo.c\n+\tret = read_id();\n')
        (self.root / 'dedup').write_text('state=all all-time synonyms: a,b,c issue MR')
        self.channel = {'repo': 'kernel-mail', 'archived': False, 'reply_scope': 'discussion',
                        'thread': '<20261205005118.884885-4@x.org>'}
        (self.root / 'channel').write_text(json.dumps(self.channel))
        (self.root / 'flood').write_text('{"repo":"kernel-mail","prs_24h":0,"comments_24h":0}')
        self.receipt = self.root / 'device/out/mail-schedule/reply-demo.reply.json'
        self.receipt.parent.mkdir(parents=True)
        self.assertEqual(self.check(self.text, save=True), json.loads(self.receipt.read_text()))
        self.approve()
        sender = self.root / '.local/bin/send-mail-ustc.py'
        sender.parent.mkdir(parents=True)
        sender.write_text('''import sys
from pathlib import Path
with open('calls', 'a') as f:
    print('reply' if '--send' in sys.argv else 'preview-reply', file=f)
if not Path('missing-mid').exists():
    print('Message-ID: <reply@example.org>')
if Path('two-mids').exists():
    print('Message-ID: <extra@example.org>')
''')

    def check(self, text, *extra, ok=True, review=False, thread=True, save=False):
        self.draft.write_bytes(text.encode())
        cmd = [self.src.parent / 'cpg/bin/upstream-gate', 'check', '--draft', self.draft,
               '--channel', 'kernel-mail', '--repo', 'kernel-mail', '--kind', 'reply',
               '--dedup-evidence', 'dedup', '--channel-evidence', 'channel', '--flood-evidence', 'flood',
               '--placement', 'demo.c', '--motivation', 'report I2C errors', '--reuse', 'error path',
               '--strict', '--json']
        cmd += ['--receipt-file', self.receipt] if save else ['--no-receipt']
        if thread:
            cmd += ['--thread', 'parent']
        if review:
            cmd += ['--reviewed-by', 'fixture']
        result = subprocess.run([*cmd, *extra], cwd=self.root, env=self.env, text=True, capture_output=True)
        data = json.loads(result.stdout)
        self.assertEqual(result.returncode, 0 if ok else 1,
                         [r for r in data['results'] if r['level'] != 'PASS'])
        return data

    def gate(self, action, *args, name='reply-demo', ok=True):
        p = subprocess.run(['bash', self.src / 'send-gate.sh', action, '--series', name, *args],
                           env=self.env, cwd=self.root, text=True, capture_output=True)
        self.assertEqual(p.returncode == 0, ok, p.stdout + p.stderr)
        return p.stdout

    def approve(self):
        request = self.gate('request')
        self.fp = request.split('展示版指纹：')[1].splitlines()[0]
        self.assertIn('pending', self.gate('status', ok=False))
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp,
                  '--note', 'offline test fixture')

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
        self.draft.write_text(self.text + 'changed\n')
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.draft.write_text(self.text)
        self.assertEqual(self.run_schedule(), ['series', 'reply'])
        self.assertEqual(self.run_schedule(), ['series', 'reply'])
        rows = self.ledger.read_text().splitlines()
        self.assertEqual(len(rows), 2)
        self.assertEqual(rows[1].split('\t')[6], 'schedule:reply')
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

    def test_same_version_and_distinct_requests(self):
        original = self.gate('status')
        self.gate('request')
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp,
                  '--note', 'should not replace the original')
        self.assertEqual(original, self.gate('status'))
        doc = self.root / original.split('request_doc: ')[1].splitlines()[0]
        snapshot = doc.read_text()
        self.assertIn('同版只确认一次', snapshot)
        self.assertNotIn('git diff', snapshot)
        self.assertIn('\n'.join('    ' + line for line in self.text.splitlines()), snapshot)
        self.assertIn('Assisted-by: test fixture', snapshot)
        self.assertIn('reply-demo.reply.json', snapshot)
        self.assertNotIn('PREFLIGHT_OK', snapshot)
        self.assertIn('two@example.org', snapshot)
        other = self.root / 'reply-other'
        shutil.copytree(self.draft.parent, other)
        (other / 'SEND.conf').write_text(self.conf.read_text().replace('reply-demo', other.name))
        shutil.copy(self.receipt, self.receipt.with_name(other.name + '.reply.json'))
        self.gate('request', name=other.name)
        self.assertEqual(doc.read_text(), snapshot)
        self.check(self.text + 'changed body\n', save=True)
        self.gate('status', ok=False)
        self.gate('request')
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp,
                  '--note', 'old source', ok=False)
        self.draft.write_text(self.text)
        self.assertIn('series: reply-demo\n', snapshot)
        self.assertNotIn(str(doc.relative_to(self.root)), self.gate('status', name=other.name, ok=False))
        self.conf.write_text(self.conf.read_text().replace('one@', 'new@'))
        self.check(self.text.replace('one@', 'new@'), save=True)
        self.gate('status', ok=False)
        self.gate('request')
        self.gate('approve', '--by', 'fixture', ok=False)
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp,
                  '--note', 'old source', ok=False)
        self.assertEqual(self.run_schedule(ok=False), ['series'])

    def test_discussion_is_not_a_patch_escape(self):
        for bad in ['diff --git a/x b/x', '--- a/file\n+++ b/file', ' @@ -1 +1 @@',
                    'GIT binary patch', '+\treturn ret;', 'return -EIO;', '> + invented',
                    'Subject: [PATCH] replacement']:
            with self.subTest(bad=bad):
                result = self.check(self.text + bad + '\n', ok=False)
                self.assertIn('U10', [r['id'] for r in result['results'] if r['level'] == 'FAIL'])
        for header in ['From: sender@example.org', 'Message-Id: <duplicate@example.org>',
                       'Attach: file.patch', 'Content-Type: multipart/mixed; boundary=abc',
                       'Content-Disposition: attachment', 'Content-Type: text/x-patch',
                       'Content-Transfer-Encoding: base64', 'Content-Type: text/plain; name=x.patch',
                       'To: x@example.org', 'Bcc: hidden@x.org', 'bogus']:
            with self.subTest(header=header):
                self.check(header + '\n' + self.text, ok=False)
        self.check(self.text, '--dco', ok=False)
        self.check(self.text + 'Signed-off-by: Test <test@example.org>\n', review=True, ok=False)
        self.check(self.text, '--kind', 'patch', ok=False)
        self.check(self.text, '--patch', 'parent', ok=False)
        self.check(self.text, '--series', '.', ok=False)
        self.check(self.text, thread=False, ok=False)
        self.check(self.text.replace('884885-4', '884885-5'), ok=False)
        self.check(self.text.replace('884885-1', '884885-3'), ok=False)
        self.check(self.text.replace('Re: ', ''), ok=False)
        self.check(self.text.split('\n\n', 1)[1], ok=False)
        self.check(self.text.split('Assisted-by:')[0], ok=False)
        self.check(self.text.replace('\n', '\r\n'))

    def test_patch_still_needs_dco(self):
        patches = self.root / 'unsigned'
        patches.mkdir()
        (patches / '0000-cover-letter.patch').write_text('Subject: [PATCH 0/1] demo\n\nOverview.\n')
        patch = patches / '0001-recover-file.patch'
        patch.write_text('Subject: [PATCH 1/1] demo\n\nFix.\n\n---\ndiff --git a/x b/x\n')
        (self.root / 'green.py').write_text('print("VERDICT: GREEN")\n')
        (self.root / 'config').write_text(json.dumps({'profiles': {'y700-kernel': {
            'backends': {'msg_style': 'green.py', 'clean_check': 'green.py'}}}}))
        cmd = [self.src.parent / 'cpg/bin/upstream-gate', 'check', '--profile', 'y700-kernel',
               '--series', patches, '--channel', 'kernel-mail', '--kind', 'patch',
               '--config', 'config', '--no-receipt', '--json']
        p = subprocess.run(cmd, env=self.env, cwd=self.root, capture_output=True, text=True)
        self.assertEqual(p.returncode, 1, p.stdout + p.stderr)
        errors = [r for r in json.loads(p.stdout)['results'] if r['level'] == 'FAIL']
        self.assertEqual([r['id'] for r in errors], ['U10'])
        self.assertIn(patch.name, errors[0]['msg'])
        self.assertNotIn('0000-cover-letter', errors[0]['msg'])

    def test_sha_in_body_not_thread(self):
        for token in ['deadbeef', '20261205005118', 'deadbeef https://example.org']:
            r = self.check(self.text + token + '\n', ok=False)
            self.assertIn('U21', [x['id'] for x in r['results'] if x['level'] == 'FAIL'])

    def test_receipt_required_even_when_approved(self):
        good = json.loads(self.receipt.read_text())
        self.receipt.unlink()
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        for delta in [{'ttl_until': '2000-01-01T00:00:00Z'}, {'kind': 'patch'}, {'rc': 1},
                      {'draft_sha256': ''}, {'results': []}, {'strict': False}, {'schema': ''},
                      {'generated_at': '2000-01-01T00:00:00Z'}, {'ttl_until': '2099-01-01T00:00:00Z'},
                      {'kernel_discussion': False}, {'draft_sha256': '0' * 64},
                      {'reply_scope': None}, {'reply_scope': 'reporter-only'},
                      {'results': [r for r in good['results'] if r['id'] != 'U15']}]:
            self.receipt.write_text(json.dumps({**good, **delta}))
            self.assertEqual(self.run_schedule(ok=False), ['series'])
        warning = self.check(self.text, '--topic-count', '2', save=True, ok=False)
        self.assertIn('U11', [r['id'] for r in warning['results'] if r['level'] == 'WARN'])
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.receipt.write_text(json.dumps(good))
        self.blacklist.write_text('a@example.org\tfixture\n')
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.blacklist.write_text('')
        self.assertEqual(self.run_schedule(), ['series', 'reply'])

    def test_one_confirmation_no_review_attestation(self):
        machine = json.loads(self.receipt.read_text())
        self.assertEqual(machine['reply_scope'], 'discussion')
        self.assertTrue(all(r['level'] == 'PASS' for r in machine['results']))
        self.assertEqual([r['id'] for r in machine['results'] if '不证明审阅或授权' in r['msg']], ['U15'])
        ledger = self.ledger.with_name('send-approvals.tsv')
        ledger.unlink()
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.gate('request')
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp, ok=False)
        self.gate('approve', '--by', 'fixture', '--note', 'source', ok=False)
        self.assertIn('pending', self.gate('status', ok=False))
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp, '--note', 'source')
        self.assertEqual(self.run_schedule(), ['series', 'reply'])

    def test_confirmation_survives_expiry_and_rate_window(self):
        self.ledger.with_name('send-approvals.tsv').unlink()
        self.gate('request')
        self.receipt.unlink()
        self.ledger.write_text(''.join(f'{self.day}T00:00:0{i}Z\treply-old-{i}\texample.org\t'
                                       f'two@example.org\t1\t-\tmanual\n' for i in range(3)))
        self.gate('approve', '--by', 'fixture', '--confirmed-fingerprint', self.fp, '--note', 'source')
        approved = self.gate('status')
        self.gate('request')
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.check(self.text, save=True)
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        rows = self.ledger.read_text().splitlines(keepends=True)
        self.ledger.write_text(''.join(line.replace(self.day, '2000-01-01') if 'reply-old' in line else line
                                       for line in rows))
        self.assertEqual(self.run_schedule(), ['series', 'reply'])
        self.assertEqual(self.gate('status'), approved)

    def test_scope_is_not_a_reviewer_name(self):
        for delta in [{'reply_scope': 'reporter-only'}, {'reply_scope': 'unknown'},
                      {'reply_scope': None}, {'thread': '<other@x.org>'}]:
            with self.subTest(delta=delta):
                (self.root / 'channel').write_text(json.dumps({**self.channel, **delta}))
                result = self.check(self.text, review=True, ok=False, save=True)
                self.assertIn('U15', [r['id'] for r in result['results'] if r['level'] == 'FAIL'])
                self.assertEqual(self.run_schedule(ok=False), ['series'])
        (self.root / 'channel').write_text(json.dumps(self.channel))
        for opts in [('--channel', 'github'), ('--repo', 'other')]:
            result = self.check(self.text, *opts, ok=False)
            self.assertIn('U15', [r['id'] for r in result['results'] if r['level'] == 'WARN'])

    def test_preflight_before_request(self):
        ledger = self.ledger.with_name('send-approvals.tsv')
        ledger.unlink()
        self.receipt.unlink()
        self.gate('request', ok=False)
        (self.root / 'channel').write_text(json.dumps({**self.channel, 'reply_scope': 'reporter-only'}))
        self.check(self.text, save=True, review=True, ok=False)
        self.gate('request', ok=False)
        (self.root / 'channel').write_text(json.dumps(self.channel))
        self.check(self.text, save=True)
        self.draft.write_text(self.text + 'Changed.\n')
        self.gate('request', ok=False)
        self.draft.write_text(self.text)
        self.blacklist.write_text('ONE@example.org\tfixture\n')
        self.gate('request', ok=False)
        self.blacklist.write_text('')
        self.conf.write_text(self.conf.read_text().replace('one@example.org', 'missing@vger.kernel.org'))
        self.check(self.text.replace('one@example.org', 'missing@vger.kernel.org'), save=True)
        self.gate('request', ok=False)
        self.assertFalse(ledger.exists())
        self.assertFalse((self.root / 'calls').exists())

    def test_wrong_name_or_envelope(self):
        self.schedule.write_text(f'{self.day}\treply\treply-demo\t-\treply-other\t-\t-\n')
        self.assertEqual(self.run_schedule(ok=False), [])
        self.schedule.write_text(self.schedule.read_text().replace('reply-other', 'reply-demo'))
        self.conf.write_text(self.conf.read_text().replace('one@', 'different@'))
        self.gate('request', ok=False)
        self.assertEqual(self.run_schedule(ok=False), [])

    def test_reply_config_is_data(self):
        valid = self.conf.read_text()
        self.conf.write_text(valid + 'touch executed\n')
        self.gate('request', ok=False)
        self.gate('status', ok=False)
        self.assertEqual(self.run_schedule(ok=False), ['series'])
        self.assertFalse((self.root / 'executed').exists())
        self.conf.write_text(valid.replace('one@example.org', 'a@example.org'))
        self.draft.write_text(self.text.replace('one@example.org', 'a@example.org'))
        self.gate('request', ok=False)
        self.conf.write_text(valid)
        self.draft.write_text(self.text)
        self.gate('send', '--dry-run', ok=False)
        self.gate('request', '--override-reason', 'not a bypass', ok=False)

    def test_wrong_ledger_does_not_unlock_reply(self):
        ledger = self.ledger.with_name('send-approvals.tsv')
        other = self.root / 'copy.tsv'
        shutil.copy(ledger, other)
        ledger.unlink()
        self.assertEqual(self.run_schedule(SEND_APPROVAL_LEDGER=str(other), ok=False), ['series'])

    def test_ambiguous_mid_requires_reconciliation(self):
        (self.root / 'two-mids').touch()
        self.assertEqual(self.run_schedule(ok=False), ['series', 'reply'])
        self.assertEqual(self.run_schedule(ok=False), ['series', 'reply'])
        self.assertTrue(self.receipt.with_name('reply-demo.inflight').exists())
        self.assertEqual(len(self.ledger.read_text().splitlines()), 1)

    def test_prior_day_does_not_unlock_reply(self):
        self.ledger.write_text('2000-01-01T00:00:00Z\tfixture\texample.org\ta@example.org\t2\t'
                               '<x@example.org>\tfixture-sent-123.txt\n')
        self.assertEqual(self.run_schedule(ok=False), [])


if __name__ == '__main__':
    unittest.main()
