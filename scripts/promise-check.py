#!/usr/bin/env python3
"""promise-check.py — 外发「口头支票」台账判据（真值 = versions/promise-ledger.tsv；doctor §66）。

为什么存在（2026-12-16 用户定）：
  回信里说「in the next revision / in v8 / will be posted」属于对外口头支票；若该修订因频率门
  排期未到而尚未投递，对方看不到代码、也无法评审（Krzysztof 2026-12-16 原话：
  "Really, where? I see no such code." / "I cannot even check"）。本判据专门查这一类
  「已许诺、但排期未到而未投递」的欠账：
    1) 台账里每条 open 支票必须在到期前已投递（state=done + 实发证据）；
    2) 若仍 open 且排期在未来：必须有用户裁决入口（escalation=human:Hxx / pending:Bxx）
       或用户已裁记录（escalation=user:<date>:<text>）；否则 FAIL —— 必须上报用户裁决是否提前排期；
    3) 排期当天或逾期仍未投递 ⇒ FAIL；
    4) 疑似支票扫描：最近 N 天的外发文本里出现强承诺句式但未登记台账 ⇒ WARN（提醒登记）。
  另查台账自洽：证据路径/行号存在、artifact 存在；open 但 artifact 里已有实发痕迹（SENT.md
  含 Result: 250 / 已发送 / MID）⇒ FAIL（台账过期，应改 state=done）。

台账列（TAB，9 列）：
  id  promised_at  to  evidence  artifact  scheduled  state  sent_evidence  escalation
  * promised_at / scheduled = YYYY-MM-DD（scheduled 对 open 必填）
  * evidence = 路径[:行号]（逗号可多件）；sent_evidence 对 done/void 必填
  * state = open / done / void
  * escalation = none | human:H<nn> | pending:<id> | user:<YYYY-MM-DD>:<裁决文本>

用法：
  scripts/promise-check.py                       # 按今天（UTC）检查真台账
  scripts/promise-check.py --today 2026-12-16    # 回放/自检
  scripts/promise-check.py --selftest            # 离线夹具（正/负/坏表/扫描）
退出码：0 = 无 FAIL（可有 warn）；1 = 有 FAIL；2 = 用法错或台账结构坏。
"""
import argparse
import json
import os
import re
import sys
import tempfile
from datetime import date, datetime, timezone

ROOT_DEFAULT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HEADER = ['id', 'promised_at', 'to', 'evidence', 'artifact', 'scheduled',
          'state', 'sent_evidence', 'escalation']
STATES = ('open', 'done', 'void')
SENT_TRACE_RE = re.compile(r'Result:\s*250|已发送|Message-ID|<[^>]+@[^>]+>|\bMID\b')
PROMISE_PATTERNS = [
    (re.compile(r'not posted yet|not yet posted', re.I), 'not posted yet'),
    (re.compile(r'in the next revision', re.I), 'in the next revision'),
    (re.compile(r'in the next version', re.I), 'in the next version'),
    (re.compile(r'next (?:version|revision) will be', re.I), 'next revision will be'),
    (re.compile(r'will be (?:posted|sent)', re.I), 'will be posted/sent'),
]


def verdict_fail(msg):
    return ('FAIL', msg)


def verdict_warn(msg):
    return ('warn', msg)


def verdict_ok(msg):
    return ('ok', msg)


def parse_date(s):
    if not isinstance(s, str) or not re.fullmatch(r'\d{4}-\d{2}-\d{2}', s):
        return None
    try:
        return date.fromisoformat(s)
    except ValueError:
        return None


def today_utc():
    return datetime.now(timezone.utc).date()


def split_specs(s):
    return [x.strip() for x in (s or '').split(',') if x.strip() and x.strip() != '-']


def check_spec(root, spec, require_line=False):
    """校验 path[:line] 存在（且行号合法）。→ (ok, relpath, line, msg)."""
    m = re.match(r'^(.*?)(?::(\d+))?$', spec)
    rel, ln = m.group(1), m.group(2)
    p = os.path.join(root, rel)
    if not os.path.exists(p):
        return False, rel, None, '证据路径不存在：%s' % rel
    if ln:
        try:
            n = int(ln)
            lines = open(p, encoding='utf-8', errors='replace').read().splitlines()
        except OSError as e:
            return False, rel, None, '证据不可读：%s（%s）' % (rel, e)
        if n < 1 or n > len(lines) or not lines[n - 1].strip():
            return False, rel, n, '证据行号越界或为空：%s:%s（该文件 %d 行）' % (rel, ln, len(lines))
    elif require_line:
        return False, rel, None, '证据必须是 path:line（可核到行）：%s' % spec
    return True, rel, int(ln) if ln else None, ''


def load_ledger(path):
    rows, errs = [], []
    try:
        raw = open(path, encoding='utf-8').read().splitlines()
    except OSError as e:
        raise ValueError('读不到台账 %s：%s' % (path, e))
    data = [l for l in raw if l.strip() and not l.lstrip().startswith('#')]
    if not data:
        raise ValueError('%s 没有表头行' % path)
    hdr = data[0].split('\t')
    if hdr != HEADER:
        raise ValueError('%s:1 表头应为「%s」，现查「%s」'
                         % (path, '\\t'.join(HEADER), '\\t'.join(hdr)))
    seen = set()
    for i, line in enumerate(data[1:], 2):
        cols = line.split('\t')
        if len(cols) != len(HEADER):
            raise ValueError('%s:%d 列数 %d（期望 %d）' % (path, i, len(cols), len(HEADER)))
        row = dict(zip(HEADER, [c.strip() for c in cols]))
        rid = row['id']
        if not re.fullmatch(r'P\d{2,}', rid):
            raise ValueError('%s:%d id「%s」应形如 P01' % (path, i, rid))
        if rid in seen:
            raise ValueError('%s:%d id 重复：%s' % (path, i, rid))
        seen.add(rid)
        if row['state'] not in STATES:
            raise ValueError('%s:%d state「%s」不在 open/done/void' % (path, i, row['state']))
        if parse_date(row['promised_at']) is None:
            raise ValueError('%s:%d promised_at 不是 YYYY-MM-DD：%s' % (path, i, row['promised_at']))
        if row['state'] == 'open' and parse_date(row['scheduled']) is None:
            raise ValueError('%s:%d open 行必须有 scheduled=YYYY-MM-DD' % (path, i))
        if row['scheduled'] != '-' and parse_date(row['scheduled']) is None:
            raise ValueError('%s:%d scheduled 非日期也非 -：%s' % (path, i, row['scheduled']))
        row['_line'] = i
        rows.append(row)
    return rows


def human_has_active(root, hid):
    """TASKS/HUMAN.md 的在办段（§A/B/C，止于 §D 或已完成）里是否有 `| **Hxx**` 行。"""
    p = os.path.join(root, 'TASKS', 'HUMAN.md')
    try:
        lines = open(p, encoding='utf-8', errors='replace').read().splitlines()
    except OSError:
        return False
    active = True
    pat = re.compile(r'^\|\s*\*\*%s\*\*\s*\|' % re.escape(hid))
    for l in lines:
        if re.match(r'^##\s+D\.', l) or l.startswith('## 已完成'):
            active = False
        if active and pat.match(l):
            return True
    return False


def pending_state(root, pid):
    p = os.path.join(root, '.pi', 'pending', 'ledger.jsonl')
    try:
        for line in open(p, encoding='utf-8', errors='replace'):
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            try:
                it = json.loads(line)
            except json.JSONDecodeError:
                continue
            if it.get('id') == pid:
                return it.get('state')
    except OSError:
        return None
    return None


def artifact_has_sent(root, artifact):
    p = os.path.join(root, artifact, 'SENT.md')
    if not os.path.isfile(p):
        return False
    try:
        txt = open(p, encoding='utf-8', errors='replace').read()
    except OSError:
        return False
    return bool(SENT_TRACE_RE.search(txt))


def check_row(root, row, today):
    """→ list of (verdict, msg)."""
    out = []
    rid = row['id']
    ev = split_specs(row['evidence'])
    if not ev:
        out.append(verdict_fail('%s evidence 为空（口头支票必须有可核原文）' % rid))
    for spec in ev:
        ok, _, _, msg = check_spec(root, spec, require_line=True)
        if not ok:
            out.append(verdict_fail('%s %s' % (rid, msg)))
    artifact = row['artifact']
    if not artifact or artifact == '-' or not os.path.exists(os.path.join(root, artifact)):
        out.append(verdict_fail('%s artifact 不存在：%s' % (rid, artifact)))

    if row['state'] == 'done':
        specs = split_specs(row['sent_evidence'])
        if not specs:
            out.append(verdict_fail('%s state=done 缺 sent_evidence' % rid))
        else:
            for spec in specs:
                ok, rel, ln, msg = check_spec(root, spec, require_line=True)
                if not ok:
                    out.append(verdict_fail('%s %s' % (rid, msg)))
                    continue
                lines = open(os.path.join(root, rel), encoding='utf-8', errors='replace').read().splitlines()
                if not SENT_TRACE_RE.search(lines[ln - 1]):
                    out.append(verdict_fail('%s sent_evidence 行无实发痕迹（Result: 250 / 已发送 / MID）：%s:%d'
                                            % (rid, rel, ln)))
        if not any(v == 'FAIL' for v, _ in out):
            out.append(verdict_ok('%s 已投递（证据可核）' % rid))
        return out

    if row['state'] == 'void':
        specs = split_specs(row['sent_evidence'])
        if not specs:
            out.append(verdict_fail('%s state=void 必须给 sent_evidence（撤回/作废证据 path:line）' % rid))
        else:
            for spec in specs:
                ok, _, _, msg = check_spec(root, spec, require_line=True)
                if not ok:
                    out.append(verdict_fail('%s %s' % (rid, msg)))
        if not any(v == 'FAIL' for v, _ in out):
            out.append(verdict_ok('%s 已作废（证据可核）' % rid))
        return out

    # state == 'open'
    if split_specs(row['sent_evidence']):
        out.append(verdict_fail('%s state=open 却填了 sent_evidence（应改 state=done）' % rid))
    if artifact != '-' and artifact_has_sent(root, artifact):
        out.append(verdict_fail('%s artifact 已有实发痕迹（%s/SENT.md）但台账仍 open ⇒ 改 state=done 并填 sent_evidence'
                                % (rid, artifact)))
    sched = parse_date(row['scheduled'])
    if sched is None:
        out.append(verdict_fail('%s open 行缺 scheduled' % rid))
        return out
    delta = (sched - today).days
    if delta < 0:
        out.append(verdict_fail('%s 排期 %s 已逾期 %d 天仍未投递（口头支票欠账）'
                                % (rid, row['scheduled'], -delta)))
        return out
    if delta == 0:
        out.append(verdict_fail('%s 排期今日（%s）仍未投递 ⇒ 今天发或上报用户改期'
                                % (rid, row['scheduled'])))
        return out

    esc = row['escalation']
    if esc == 'none' or not esc:
        out.append(verdict_fail('%s 口头支票未投递且排期未到（%s，还有 %d 天）：须上报用户裁决是否提前排期 '
                                '⇒ escalation 填 human:Hxx / pending:Bxx（待裁）或 user:<date>:<裁决>'
                                % (rid, row['scheduled'], delta)))
    elif esc.startswith('human:'):
        hid = esc.split(':', 1)[1]
        if human_has_active(root, hid):
            out.append(verdict_warn('%s 已上报用户待裁（HUMAN %s）；排期 %s（还有 %d 天）'
                                    % (rid, hid, row['scheduled'], delta)))
        else:
            out.append(verdict_fail('%s escalation=%s 指向的 %s 不在 TASKS/HUMAN.md 在办段' % (rid, esc, hid)))
    elif esc.startswith('pending:'):
        pid = esc.split(':', 1)[1]
        st = pending_state(root, pid)
        if st in ('open', 'blocked'):
            out.append(verdict_warn('%s 已上报用户待裁（pending %s）；排期 %s（还有 %d 天）'
                                    % (rid, pid, row['scheduled'], delta)))
        else:
            out.append(verdict_fail('%s escalation=%s 指向的 pending 条目不存在或已结（state=%s）'
                                    % (rid, esc, st)))
    elif esc.startswith('user:'):
        rest = esc.split(':', 2)
        if len(rest) < 3 or parse_date(rest[1]) is None or not rest[2].strip():
            out.append(verdict_fail('%s escalation 应为 user:<YYYY-MM-DD>:<裁决文本>，现查 %s' % (rid, esc)))
        else:
            out.append(verdict_ok('%s 用户已裁（%s，%s）；排期 %s（还有 %d 天）'
                                  % (rid, rest[1], rest[2], row['scheduled'], delta)))
    else:
        out.append(verdict_fail('%s escalation 格式不认识：%s' % (rid, esc)))
    return out


def scan_candidates(root, rows, today, scan_days):
    """最近 scan_days 天的外发文本强承诺句式，未被任何台账行 evidence 覆盖 ⇒ warn。"""
    out = []
    covered = set()
    for r in rows:
        for spec in split_specs(r['evidence']):
            m = re.match(r'^(.*?)(?::\d+)?$', spec)
            if m:
                covered.add(os.path.normpath(m.group(1)))
    outdir = os.path.join(root, 'out')
    if not os.path.isdir(outdir):
        return out
    cutoff = today.toordinal() - scan_days
    hits = 0
    for base, dirs, files in os.walk(outdir):
        relbase = os.path.relpath(base, root).replace(os.sep, '/')
        if not (relbase == 'out' or re.match(r'out/mail[^/]*', relbase)):
            continue
        for fn in sorted(files):
            if not fn.endswith(('.txt', '.md')):
                continue
            rel = os.path.relpath(os.path.join(base, fn), root).replace(os.sep, '/')
            if '/lore-archive/' in rel or '/incoming' in rel or fn.endswith('.eml'):
                continue
            p = os.path.join(base, fn)
            try:
                st = os.stat(p)
            except OSError:
                continue
            if date.fromtimestamp(st.st_mtime).toordinal() < cutoff:
                continue
            try:
                lines = open(p, encoding='utf-8', errors='replace').read().splitlines()
            except OSError:
                continue
            for ln, line in enumerate(lines, 1):
                if line.lstrip().startswith('>'):
                    continue
                for pat, label in PROMISE_PATTERNS:
                    if pat.search(line):
                        if os.path.normpath(rel) in covered:
                            break
                        hits += 1
                        if hits <= 10:
                            out.append(verdict_warn('疑似口头支票未登记台账：%s:%d（%s）%s'
                                                    % (rel, ln, label, line.strip()[:90])))
                        break
    if hits == 0:
        out.append(verdict_ok('疑似口头支票扫描：最近 %d 天外发文本 0 条未登记' % scan_days))
    elif hits > 10:
        out.append(verdict_warn('疑似口头支票扫描另有 %d 条未列出（登记 versions/promise-ledger.tsv 或忽略）'
                                % (hits - 10)))
    return out


def run_check(root, ledger, today, scan_days=7):
    """→ (rc, lines)."""
    try:
        rows = load_ledger(ledger)
    except ValueError as e:
        return 2, ['  [FAIL] %s' % e]
    lines = []
    fails = warns = oks = 0
    for row in rows:
        for v, msg in check_row(root, row, today):
            if v == 'FAIL':
                fails += 1
            elif v == 'warn':
                warns += 1
            else:
                oks += 1
            lines.append('  [%s] %s' % ('FAIL' if v == 'FAIL' else v, msg))
    if scan_days > 0:
        for v, msg in scan_candidates(root, rows, today, scan_days):
            if v == 'FAIL':
                fails += 1
            elif v == 'warn':
                warns += 1
            else:
                oks += 1
            lines.append('  [%s] %s' % ('FAIL' if v == 'FAIL' else v, msg))
    lines.append('  [%s] 台账 %d 行：ok=%d warn=%d fail=%d（today=%s）'
                 % ('FAIL' if fails else 'ok', len(rows), oks, warns, fails, today.isoformat()))
    return (1 if fails else 0), lines


def selftest():
    results = []

    def t(name, ok, note=''):
        results.append((name, bool(ok), note))

    today = date(2026, 12, 16)

    def make_root(tmp, ledger_rows, human='', pending=''):
        root = os.path.join(tmp, 'root')
        os.makedirs(os.path.join(root, 'out'), exist_ok=True)
        os.makedirs(os.path.join(root, 'art'), exist_ok=True)
        os.makedirs(os.path.join(root, 'versions'), exist_ok=True)
        os.makedirs(os.path.join(root, 'TASKS'), exist_ok=True)
        os.makedirs(os.path.join(root, '.pi', 'pending'), exist_ok=True)
        open(os.path.join(root, 'out', 'mail.txt'), 'w').write('promise line\n')
        open(os.path.join(root, 'out', 'sent.txt'), 'w').write('x\nResult: 250\n')
        open(os.path.join(root, 'out', 'void.txt'), 'w').write('withdrawn\n')
        open(os.path.join(root, 'TASKS', 'HUMAN.md'), 'w').write(human or '## A\n| **H58** | x |\n## D.\n')
        open(os.path.join(root, '.pi', 'pending', 'ledger.jsonl'), 'w').write(pending or '')
        lp = os.path.join(root, 'versions', 'promise-ledger.tsv')
        with open(lp, 'w') as fh:
            fh.write('\t'.join(HEADER) + '\n')
            for r in ledger_rows:
                fh.write('\t'.join(r) + '\n')
        return root, lp

    def row(**kw):
        base = dict(id='P01', promised_at='2026-12-15', to='x@y',
                    evidence='out/mail.txt:1', artifact='art', scheduled='2026-12-18',
                    state='open', sent_evidence='-', escalation='none')
        base.update(kw)
        return [base[k] for k in HEADER]

    with tempfile.TemporaryDirectory() as tmp:
        # 1 done 绿
        r, lp = make_root(tmp, [row(state='done', sent_evidence='out/sent.txt:2')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('done+证据绿', rc == 0, 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 2 open 未来无 escalation 必红
        r, lp = make_root(tmp, [row()])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('open未来未上报必红', rc == 1 and any('须上报用户裁决是否提前排期' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 3 open 未来 + human:H58 上报 ⇒ warn 绿
        r, lp = make_root(tmp, [row(escalation='human:H58')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('human上报待裁=warn绿', rc == 0 and any('[warn]' in l and '已上报用户待裁' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 4 逾期必红
        r, lp = make_root(tmp, [row(scheduled='2026-12-14', escalation='human:H58')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('逾期必红', rc == 1 and any('逾期' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 5 当日到期必红
        r, lp = make_root(tmp, [row(scheduled='2026-12-16', escalation='human:H58')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('当日到期必红', rc == 1 and any('排期今日' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 6 escalation 指向不存在的 H 必红
        r, lp = make_root(tmp, [row(escalation='human:H99')], human='## A\n| **H58** | x |\n## D.\n')
        rc, out = run_check(r, lp, today, scan_days=0)
        t('escalation 悬空必红', rc == 1 and any('不在 TASKS/HUMAN.md 在办段' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 7 done 但 sent_evidence 无实发痕迹必红
        r, lp = make_root(tmp, [row(state='done', sent_evidence='out/mail.txt:1')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('done无实发痕迹必红', rc == 1 and any('无实发痕迹' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 8 台账坏 schema ⇒ rc=2
        r, lp = make_root(tmp, [row()], human='')
        with open(lp, 'a') as fh:
            fh.write('P02\tonly\tthree\n')
        rc, out = run_check(r, lp, today, scan_days=0)
        t('坏表必 rc=2', rc == 2, 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 9 用户已裁 user:date:text 绿
        r, lp = make_root(tmp, [row(escalation='user:2026-12-16:维持12-18')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('user 裁决绿', rc == 0 and any('用户已裁' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 10 artifact 不存在必红
        r, lp = make_root(tmp, [row(artifact='no-such-dir', escalation='human:H58')])
        rc, out = run_check(r, lp, today, scan_days=0)
        t('artifact 缺失必红', rc == 1 and any('artifact 不存在' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 11 open 但 artifact 已实发 ⇒ 必红
        r, lp = make_root(tmp, [row(escalation='human:H58')])
        open(os.path.join(r, 'art', 'SENT.md'), 'w').write('Result: 250\n')
        rc, out = run_check(r, lp, today, scan_days=0)
        t('open 但已有实发痕迹必红', rc == 1 and any('台账仍 open' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 12 疑似口头支票扫描：未登记 ⇒ warn
        r, lp = make_root(tmp, [row(state='done', sent_evidence='out/sent.txt:2')])
        os.makedirs(os.path.join(r, 'out', 'mail-r999'), exist_ok=True)
        open(os.path.join(r, 'out', 'mail-r999', 'reply.txt'), 'w').write(
            'This is in the next revision; it is not posted yet.\n')
        rc, out = run_check(r, lp, today, scan_days=7)
        t('扫描未登记口头支票⇒warn', rc == 0 and any('疑似口头支票未登记台账' in l for l in out), 'rc=%d' % rc)
    with tempfile.TemporaryDirectory() as tmp:
        # 13 扫描命中但已登记 ⇒ 不 warn
        r, lp = make_root(tmp, [row(state='done', evidence='out/mail.txt:1,out/mail-r999/reply.txt:1',
                                    sent_evidence='out/sent.txt:2')])
        os.makedirs(os.path.join(r, 'out', 'mail-r999'), exist_ok=True)
        open(os.path.join(r, 'out', 'mail-r999', 'reply.txt'), 'w').write(
            'In v8, which is not posted yet.\n')
        rc, out = run_check(r, lp, today, scan_days=7)
        t('扫描已登记不误报', not any('疑似口头支票未登记台账' in l for l in out), 'rc=%d' % rc)

    fails = 0
    for name, ok, note in results:
        print('[%s] %s%s' % ('PASS' if ok else 'FAIL', name, (' — ' + note) if note else ''))
        fails += 0 if ok else 1
    print('selftest: %d/%d PASS' % (len(results) - fails, len(results)))
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser(prog='promise-check.py', description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--root', default=ROOT_DEFAULT)
    ap.add_argument('--ledger', default=None)
    ap.add_argument('--today', default=None)
    ap.add_argument('--scan-days', type=int, default=7)
    ap.add_argument('--selftest', action='store_true')
    ap.add_argument('--brief', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        sys.exit(selftest())
    today = today_utc() if not a.today else parse_date(a.today)
    if today is None:
        print('promise-check: --today 须为 YYYY-MM-DD', file=sys.stderr)
        sys.exit(2)
    root = os.path.abspath(a.root)
    ledger = a.ledger or os.path.join(root, 'versions', 'promise-ledger.tsv')
    rc, lines = run_check(root, ledger, today, a.scan_days)
    if a.brief:
        fails = sum(1 for l in lines if l.startswith('  [FAIL]'))
        warns = sum(1 for l in lines if l.startswith('  [warn]'))
        print('promise-check: today=%s fail=%d warn=%d ledger=%s' % (today, fails, warns, ledger))
    else:
        print('\n'.join(lines))
    sys.exit(rc)


if __name__ == '__main__':
    main()
