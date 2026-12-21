#!/usr/bin/env python3
"""mail-ledger-check.py — 通信台账阈值表的唯一判据（真值表 = kernel/upstream/versions/mail-ledger-thresholds.tsv）。

立此件的由来（2026-12-08 仓库重整，device/reports/reorg-gates-20261208.md §1.2 ⑧）：
  「bot-review 未核 N / 未投递 M 读数必须达到某轮阈值」这条判据，此前被第三十七 / 第三十九 /
  第二十九轮三份 gate 各硬编码一遍（未核 ≤13 / 未投递 ≥17、未核 0 / 未投递 24、已修系列 ≥3）。
  轮次一归档，阈值就随计划进 archive ⇒ 口径散落、无人能一条命令复核。本件让代码只做
  「从报告抽读数 → 按 op 比对」，阈值本身落在表里（改阈值 = 改表，不改代码）。

读数口径（机械，无启发式）：
  * `未核 N` / `未投递 M` / `系列 N`：只认**紧贴**指标名的数字（中间最多 `[* \\t]{0,4}`，
    因此 `未核 0`、`**未核 0**` 算；markdown 表格里「| **未核** | **1** |」这种分列读数不算 ——
    列顺序不可机械判定，硬认会把「改前基线」当成本轮读数）。
  * 同一指标抽到多个读数时**全部**参与比对，任一违约即红（fail-closed：报告同时引用基线与改后
    读数时宁可误红，不许挑对自己有利的那个凑绿）。
  * `系列 N` 另认 send-targets 汇总的「N Y」写法（第二十九轮的原读数 = `device/out/send-targets.tsv` 的
    `Y` 行数，报告正文汇总为「13 行：9 Y + 4 复核无改动的 N」）。
  * `rc=N` 取报告里**最后一处**（当前读数在结论段，前文的 rc 多为历史对照/探针）；因此表里
    rc 行只允许 `eq`。
  * 某 scope 一行读数都抽不到 ⇒ 「缺读数」判红（缺读数 ≠ 达标）。

用法：
  kernel/upstream/scripts/mail-ledger-check.py --report device/reports/t111-close-r39-20261207.md --scope r39
  kernel/upstream/scripts/mail-ledger-check.py --report <报告>                  # 表里所有 scope 都核
  kernel/upstream/scripts/mail-ledger-check.py --selftest                       # 7 正 8 负（含「缺读数必红」）
退出码：0 = 全部达标；1 = 违约或缺读数；2 = 用法/表/报告不可读（判据未核，不是绿）。
"""
import argparse
import json
import os
import re
import sys
import tempfile

SCRIPT_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
DEFAULT_TSV = os.path.join(SCRIPT_ROOT, 'kernel', 'upstream', 'versions', 'mail-ledger-thresholds.tsv')

HEADER = ['scope', 'metric', 'op', 'limit', 'evidence']
METRICS = ('未核', '未投递', '系列', 'rc')
OPS = ('le', 'ge', 'eq')

# 紧贴指标名的读数形态（见头注释「读数口径」）
ATTACHED = {
    '未核': [r'未核[*\s]{0,4}(\d{1,4})'],
    '未投递': [r'未投递[*\s]{0,4}(\d{1,4})'],
    '系列': [r'系列[*\s]{0,4}(\d{1,4})', r'(\d{1,4})\s*Y(?![A-Za-z])'],
}


class Fatal(Exception):
    """判据未核（表坏 / 报告不可读 / 用法错）⇒ rc=2，不是绿。"""


def load_table(path):
    """读阈值表 → [{scope,metric,op,limit,evidence,line}]。任何结构问题一律 Fatal。"""
    try:
        with open(path, encoding='utf-8') as fh:
            lines = list(fh)
    except OSError as e:
        raise Fatal('读不到阈值表 %s：%s' % (path, e))

    rows, header_seen = [], False
    for ln, raw in enumerate(lines, 1):
        s = raw.rstrip('\n')
        if not s.strip() or s.lstrip().startswith('#'):
            continue
        cols = s.split('\t')
        if not header_seen:
            if cols != HEADER:
                raise Fatal('%s:%d 表头应为「%s」，现查「%s」'
                            % (path, ln, '\t'.join(HEADER), '\t'.join(cols)))
            header_seen = True
            continue
        if len(cols) != 5:
            raise Fatal('%s:%d 列数 %d（期望 5：scope/metric/op/limit/evidence）'
                        % (path, ln, len(cols)))
        scope, metric, op, limit, evidence = [c.strip() for c in cols]
        if not scope:
            raise Fatal('%s:%d scope 为空' % (path, ln))
        if not evidence:
            raise Fatal('%s:%d evidence 为空（阈值必须带可复现出处，否则就是拍脑袋）' % (path, ln))
        if metric not in METRICS:
            raise Fatal('%s:%d 未知 metric「%s」（可取值 %s）'
                        % (path, ln, metric, '/'.join(METRICS)))
        if op not in OPS:
            raise Fatal('%s:%d 未知 op「%s」（可取值 %s）' % (path, ln, op, '/'.join(OPS)))
        if metric == 'rc' and op != 'eq':
            raise Fatal('%s:%d rc 只能用 eq（读数取最后一处，只有一个值）' % (path, ln))
        try:
            limit_n = int(limit)
        except ValueError:
            raise Fatal('%s:%d limit「%s」不是整数' % (path, ln, limit))
        rows.append({'scope': scope, 'metric': metric, 'op': op,
                     'limit': limit_n, 'evidence': evidence, 'line': ln})
    if not header_seen:
        raise Fatal('%s 没有表头行' % path)
    if not rows:
        raise Fatal('%s 只有表头、没有数据行' % path)
    return rows


def readings(text, metric):
    """按头注释口径抽读数；rc 取最后一处，其余取全部附着读数。"""
    if metric == 'rc':
        found = re.findall(r'rc=(\d{1,3})', text)
        return [int(found[-1])] if found else []
    vals = []
    for pat in ATTACHED[metric]:
        vals.extend(int(m.group(1)) for m in re.finditer(pat, text))
    return vals


def holds(op, value, limit):
    if op == 'le':
        return value <= limit
    if op == 'ge':
        return value >= limit
    return value == limit


def evaluate(rows, text):
    """逐行比对 → 追加 readings/bad/status（ok | violation | missing）。"""
    out = []
    for r in rows:
        res = dict(r)
        vals = readings(text, r['metric'])
        bad = [v for v in vals if not holds(r['op'], v, r['limit'])]
        res['readings'] = vals
        res['bad'] = bad
        res['status'] = 'missing' if not vals else ('violation' if bad else 'ok')
        out.append(res)
    return out


def check(report_path, tsv_path, scopes):
    rows = load_table(tsv_path)
    if scopes:
        known = {r['scope'] for r in rows}
        unknown = [s for s in scopes if s not in known]
        if unknown:
            raise Fatal('未知 scope：%s（表里只有 %s）'
                        % (','.join(unknown), ','.join(sorted(known))))
        rows = [r for r in rows if r['scope'] in scopes]
    try:
        with open(report_path, encoding='utf-8', errors='replace') as fh:
            text = fh.read()
    except OSError as e:
        raise Fatal('读不到报告 %s：%s' % (report_path, e))
    return rows, evaluate(rows, text)


def render(results):
    """人读输出行 + rc。"""
    lines = []
    n_ok = n_viol = n_missing = 0
    for r in results:
        head = '%s %s %s %d' % (r['scope'], r['metric'], r['op'], r['limit'])
        joined = ','.join(str(v) for v in r['readings'])
        if r['status'] == 'ok':
            n_ok += 1
            lines.append('  [ok]   %s ← 读数 %s' % (head, joined))
        elif r['status'] == 'violation':
            n_viol += 1
            lines.append('  [FAIL] %s ← 读数 %s（违约 %s；阈值出处 mail-ledger-thresholds.tsv:%d）'
                         % (head, joined, ','.join(str(v) for v in r['bad']), r['line']))
        else:
            n_missing += 1
            lines.append('  [FAIL] %s ← 缺读数（报告里没有「%s N」形态的读数；缺读数 ≠ 达标）'
                         % (head, r['metric']))
    rc = 1 if (n_viol or n_missing) else 0
    lines.append('rc=%d（%d 行：%d ok / %d 违约 / %d 缺读数）'
                 % (rc, len(results), n_ok, n_viol, n_missing))
    return lines, rc


FIXTURE_TABLE = '\n'.join([
    'scope\tmetric\top\tlimit\tevidence',
    'r37\t未核\tle\t13\tfix:1',
    'r37\t未投递\tge\t17\tfix:2',
    'r39\t未核\tle\t0\tfix:3',
    'r39\t未投递\tge\t24\tfix:4',
    'r39\trc\teq\t0\tfix:5',
    'r29\t系列\tge\t3\tfix:6',
]) + '\n'


def selftest():
    """夹具自测：读数抽取 + op 比对 + 表的 5 类坏法 + 2 类用法错。不读仓库里的表与报告。"""
    tmpd = tempfile.mkdtemp(prefix='mail-ledger-selftest.')
    tally = {'ok': 0, 'fail': 0}

    def chk(name, got, want):
        if got == want:
            tally['ok'] += 1
            print('ok(S): %s（%s）' % (name, got))
        else:
            tally['fail'] += 1
            print('FAIL(S): %s 期望 %s，现查 %s' % (name, want, got))

    def write(name, text):
        path = os.path.join(tmpd, name)
        with open(path, 'w', encoding='utf-8') as fh:
            fh.write(text)
        return path

    table = write('table.tsv', FIXTURE_TABLE)
    seq = iter(range(1000))

    def statuses(report_text):
        path = write('report-%d.md' % next(seq), report_text)
        _, res = check(path, table, [])
        return [r['status'] for r in res]

    # ---- 正样本 ----
    chk('正① 全部达标（未核 0 / 未投递 24 / rc=0 / 已修系列 4 个）',
        sorted(set(statuses('小结：未核 0，未投递 24（自述没投过，不计入未核）；联网 rc=0；已修系列 4 个。\n'))),
        ['ok'])
    # r37 的上限（13/17）与 r39 的上限（0/24）互斥，边界样本必须按 scope 分开跑
    _, res_border = check(write('r-border.md', '未核 13，未投递 17（…）；已修系列 3 个\n'),
                          table, ['r37', 'r29'])
    chk('正② 边界等号算达标（r37 未核 13 / 未投递 17、r29 系列 3）',
        sorted(set(r['status'] for r in res_border)), ['ok'])
    chk('正③ 系列认 send-targets 的「N Y」汇总写法（9 Y ⇒ ≥3 达标）',
        readings('`send-targets.tsv`（13 行：9 Y + 4 复核无改动的 N）\n', '系列'), [9])
    chk('正④ 加粗读数（**未核 0**）与破折号读数（未核 21−8−1=12）都能抽到',
        (readings('**未核 0**\n', '未核'), readings('未核 21−8−1=12\n', '未核')), ([0], [21]))
    chk('正⑤ markdown 表格的分列读数不算（| **未核** | **1** | ⇒ 抽不到）',
        readings('| 状态 | 未核 | 未投递 |\n|---|---|---|\n| 改前 | 20 | 10 |\n| **改后** | **13** | **17** |\n', '未核'),
        [])
    chk('正⑥ rc 取最后一处（前文 rc=2 是历史探针，结论 rc=0 达标）',
        statuses('先行探针 rc=2（改前）；结论 rc=0\n未核 0，未投递 24；已修系列 3 个\n')[-2], 'ok')
    chk('正⑦ --scope 过滤只核点名的那几行',
        [len(check(write('r-scope.md', '未核 0，未投递 24；rc=0；已修系列 3 个\n'), table, ['r39'])[1])],
        [3])

    # ---- 负样本 ----
    st = statuses('未核 21，未投递 10；rc=3；已修系列 1 个\n')
    chk('负① 四处读数全违约 ⇒ 6 行全红', st.count('violation'), 6)
    chk('负② 缺读数判红（不是绿）', sorted(set(statuses('本轮无 bot-review 读数。\n'))), ['missing'])
    chk('负③ 多读 fail-closed（基线未核 21 与改后 13 同现 ⇒ 仍红，不挑有利的）',
        statuses('基线未核 21，改后未核 13；未投递 24；rc=0；已修系列 3 个\n')[0], 'violation')
    chk('负④ rc 取自末处 ⇒ 结论 rc=3 判红', statuses('未核 0，未投递 24；已修系列 3 个\n末尾 rc=3\n')[-2],
        'violation')

    # ---- 表坏（5 类） ----
    bad_tables = [
        ('表① 表头列名不对', 'scope\tmetric\top\tlimit\tevidence\nr1\t未核\tlt\t3\tf:1\n', None),
        ('表② 未知 op', 'scope\tmetric\top\tlimit\tevidence\nr1\t未核\tlt\t3\tf:1\n', 'op'),
        ('表③ rc 配 ge', 'scope\tmetric\top\tlimit\tevidence\nr1\trc\tge\t0\tf:1\n', 'eq'),
        ('表④ 缺 evidence', 'scope\tmetric\top\tlimit\tevidence\nr1\t未核\tle\t3\t\n', 'evidence'),
        ('表⑤ limit 非整数', 'scope\tmetric\top\tlimit\tevidence\nr1\t未核\tle\t三\tf:1\n', '整数'),
    ]
    bad_tables[0] = ('表① 表头少一列', 'scope\tmetric\top\tlimit\nr1\t未核\tle\t3\n', '表头')
    for i, (name, body, needle) in enumerate(bad_tables):
        path = write('bad-%d.tsv' % i, body)
        try:
            load_table(path)
            chk(name + ' ⇒ 表坏', 'no-error', 'Fatal')
        except Fatal as e:
            chk(name, 'Fatal' if (needle is None or needle in str(e)) else str(e), 'Fatal')

    # ---- 用法错（2 类） ----
    ok_report = write('ok-report.md', '未核 0，未投递 24；rc=0；已修系列 3 个\n')
    chk('用法① 未知 scope ⇒ Fatal（防打字错静默只核 0 行）', _fatal(ok_report, table, ['r99']), 'Fatal')
    chk('用法② 报告不存在 ⇒ Fatal', _fatal('/nonexistent/mail-ledger-report.md', table, []), 'Fatal')

    total = tally['ok'] + tally['fail']
    print('== mail-ledger-check selftest %d/%d PASS ==' % (tally['ok'], total))
    return 0 if tally['fail'] == 0 else 1


def _fatal(report_path, table, scopes):
    try:
        check(report_path, table, scopes)
    except Fatal:
        return 'Fatal'
    return 'no-error'


def main(argv):
    ap = argparse.ArgumentParser(
        prog='mail-ledger-check.py',
        description='按 kernel/upstream/versions/mail-ledger-thresholds.tsv 核报告里的 未核/未投递/系列/rc 读数。')
    ap.add_argument('--report', metavar='FILE', help='被核的报告')
    ap.add_argument('--scope', action='append', default=[], metavar='S',
                    help='只核这些 scope（可重复）')
    ap.add_argument('--tsv', default=DEFAULT_TSV, metavar='FILE',
                    help='阈值表（默认 kernel/upstream/versions/mail-ledger-thresholds.tsv）')
    ap.add_argument('--json', action='store_true', help='机器可读输出')
    ap.add_argument('--selftest', action='store_true', help='夹具自测（不读仓库里的表与报告）')
    args = ap.parse_args(argv)

    if args.selftest:
        return selftest()
    if not args.report:
        ap.error('缺 --report FILE（或用 --selftest）')

    try:
        rows, results = check(args.report, args.tsv, args.scope)
    except Fatal as e:
        sys.stderr.write('mail-ledger-check: 判据未核（rc=2）：%s\n' % e)
        return 2

    lines, rc = render(results)
    if args.json:
        print(json.dumps({'ok': rc == 0, 'rc': rc, 'report': args.report, 'tsv': args.tsv,
                          'rows': [{k: r[k] for k in ('scope', 'metric', 'op', 'limit',
                                                      'readings', 'bad', 'status')}
                                   for r in results]},
                         ensure_ascii=False, indent=1))
        return rc
    print('mail-ledger: %s → %s（%d 行）' % (args.tsv, args.report, len(rows)))
    for line in lines:
        print(line)
    return rc


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Fatal as exc:                    # 兜底：任何未捕获的判据未核都当 rc=2
        sys.stderr.write('mail-ledger-check: 判据未核（rc=2）：%s\n' % exc)
        sys.exit(2)
