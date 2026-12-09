#!/usr/bin/env python3
"""doc-sink-verify.py — 文档下沉「多重集回找」的唯一真值件。

判据：基线文件的**每一行**都必须在「下沉后的现文件 ∪ 各归档件」里按**出现次数**找回；
缺一行（或次数不够）即 rc=1，打印前 10 条。这是「只搬不删」的机械证明——顺序/位置无关，
只比多重集。此前同一判据在 4 份 `.pi/plans/*/checks/lines_kept.py` 里各写一份
（3 份同 md5、1 份口径不同）、另有 2 份一次性搬运器 `sink_d10.py`；
2026-12-08 仓库重整批次 3 lane P2 收成这一件，plan-local 副本改薄壳，门 = `scripts/doctor/58-doc-sink.sh`。

用法：
  python3 scripts/doc-sink-verify.py --baseline FILE --current FILE --sink FILE [--sink FILE ...]
  python3 scripts/doc-sink-verify.py --baseline-rev REV:PATH --current FILE --sink FILE ...
  python3 scripts/doc-sink-verify.py <baseline> <current> <sink>...   # 旧位置参（plan-local 薄壳转发用）

  --negctl    另跑阴性控制：在 (current ∪ sink) 的临时副本上删掉一条「必须找回」的行 ⇒ 必须 rc=1
  --selftest  全离线自检（tempfile 夹具；正例/删行/多重集计数/无假红/rev 取基线/薄壳路径/IO）

退出码：0 = 全部行按多重集找回（且 --negctl 时阴性控制已判红）；1 = 有行丢失或阴性控制失效；
        2 = 用法/IO 错误（文件不存在、rev 取不到、解码失败）。

口径（与 4 份旧副本逐字段对齐，故 4 个旧门的读数不变）：
  * 按 `\\n` 切行（不是 `splitlines()`）— 旧 r40/r41/r43 的口径；
  * 只读：本件不写仓内任何文件；--negctl/--selftest 的写盘目标只在 `tempfile.mkdtemp()` 下；
  * 取基线走 `git show <rev>:<path>`（cwd 固定为本仓根），不发网络请求。
"""
import collections
import contextlib
import io
import os
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
USAGE = ('用法：doc-sink-verify.py --baseline FILE|--baseline-rev REV:PATH '
         '--current FILE --sink FILE [...] [--negctl] | --selftest')


def counter_of_lines(text):
    return collections.Counter(text.split('\n'))


def read_text(path):
    """读 UTF-8 文本；坏件抛 OSError/UnicodeDecodeError 由调用方转 rc=2。"""
    with open(path, encoding='utf-8') as f:
        return f.read()


GIT_ENV_SCRUB = ('GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_OBJECT_DIRECTORY',
                 'GIT_ALTERNATE_OBJECT_DIRECTORIES', 'GIT_COMMON_DIR')


def _git_env(**extra):
    """干净 git 环境：剥掉调用方可能继承的 GIT_DIR/GIT_WORK_TREE/GIT_INDEX_FILE 等。

    2026-12-09 实测：在 `GIT_DIR=<仓库绝对路径>` 下跑 `--selftest`，第 8 例（临时仓 `git show`）
    会必红（9/10，rc=1）——临时仓的 `git init/commit/show` 全都指向了外层仓。pre-commit 钩子在
    doc 类提交上因此误报 `[FAIL] S1 真值件 --selftest`。
    """
    env = dict(os.environ)
    for k in GIT_ENV_SCRUB:
        env.pop(k, None)
    env.update(extra)
    return env


def git_show_text(spec, cwd=None):
    """`git show <REV>:<PATH>` 的全文；取不到一律抛 OSError（不许当成 0 行）。"""
    rev, sep, path = spec.partition(':')
    if not sep or not rev or not path:
        raise ValueError('--baseline-rev 需 REV:PATH（现查 %r）' % spec)
    r = subprocess.run(['git', 'show', '%s:%s' % (rev, path)],
                       cwd=cwd or REPO, capture_output=True, text=True, env=_git_env())
    if r.returncode != 0:
        last = (r.stderr or '').strip().splitlines()[-1:] or ['rc!=0']
        raise OSError('git show %s 失败：%s' % (spec, last[0]))
    return r.stdout


def load_baseline(argv_baseline, argv_rev):
    """返回 (来源标签, Counter)。--baseline-rev 走本仓根下的 git show。"""
    if argv_rev:
        return 'git %s' % argv_rev, counter_of_lines(git_show_text(argv_rev))
    return argv_baseline, counter_of_lines(read_text(argv_baseline))


def union_of(paths):
    got = collections.Counter()
    for p in paths:
        got.update(counter_of_lines(read_text(p)))
    return got


def missing_of(base, got):
    """按基线出现顺序列出次数不足的行：[(line, need, got_n), ...]。"""
    return [(line, n, got[line]) for line, n in base.items() if got[line] < n]


def report(base, got, missing, source, paths):
    print('baseline lines=%d distinct=%d | union distinct=%d | missing=%d'
          % (sum(base.values()), len(base), len(got), len(missing)))
    for line, need, got_n in missing[:10]:
        print('  MISSING need=%d got=%d: %r' % (need, got_n, line[:160]))
    print('  baseline: %s' % source)
    print('  union: %d 件（current + sinks）' % len(paths))
    return 1 if missing else 0


def negative_control(base, got, current, sinks, tmpdir):
    """在临时副本上删一条「恰好用满」的行，断言同一判据必红。

    返回 (rc, 说明)。rc=0 表示阴性控制按预期判红（判据有判别力）。
    """
    target = next((line for line, n in base.items()
                   if n >= 1 and got[line] == n), None)
    if target is None:
        return 1, '找不到 union==need 的行（夹具无判别力，无法构造阴性控制）'
    paths = [current] + list(sinks)
    for idx, p in enumerate(paths):
        lines = read_text(p).split('\n')
        if target not in lines:
            continue
        lines.remove(target)
        copy = os.path.join(tmpdir, 'neg-%d-%s' % (idx, os.path.basename(p)))
        with open(copy, 'w', encoding='utf-8') as f:
            f.write('\n'.join(lines))
        paths[idx] = copy
        break
    else:  # pragma: no cover - got 计数保证至少一处命中
        return 1, 'union 计数与文件内容不一致（实现 bug）'
    neg_got = union_of(paths)
    neg_missing = missing_of(base, neg_got)
    if not neg_missing:
        return 1, '删掉 1 行 %r 后仍 missing=0（阴性控制失效）' % target[:80]
    return 0, ('ok（删 1 行 %r ⇒ missing=%d、rc=1）'
               % (target[:80], len(neg_missing)))


def parse_args(argv):
    """返回 (opts, err)。位置参 = 旧 CLI：<baseline> <current> <sink>..."""
    opts = {'baseline': None, 'baseline_rev': None, 'current': None,
            'sinks': [], 'negctl': False}
    positional = []
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ('--baseline', '--baseline-rev', '--current', '--sink'):
            if i + 1 >= len(argv):
                return None, '%s 缺参数' % a
            v = argv[i + 1]
            if a == '--sink':
                opts['sinks'].append(v)
            else:
                opts[a[2:].replace('-', '_')] = v
            i += 2
            continue
        if a == '--negctl':
            opts['negctl'] = True
            i += 1
            continue
        if a.startswith('-'):
            return None, '未知选项 %s' % a
        positional.append(a)
        i += 1
    if positional:
        if opts['baseline'] or opts['baseline_rev'] or opts['current'] or opts['sinks']:
            return None, '位置参（旧 CLI）不能与 --baseline/--current/--sink 混用'
        if len(positional) < 3:
            return None, '旧 CLI 需 <baseline> <current> <sink>...（现给 %d 个）' % len(positional)
        opts['baseline'] = positional[0]
        opts['current'] = positional[1]
        opts['sinks'] = positional[2:]
    if not (opts['baseline'] or opts['baseline_rev']):
        return None, '缺基线：--baseline FILE 或 --baseline-rev REV:PATH'
    if opts['baseline'] and opts['baseline_rev']:
        return None, '--baseline 与 --baseline-rev 只能二选一'
    if not opts['current']:
        return None, '缺 --current FILE（下沉后的现文件）'
    if not opts['sinks']:
        return None, '缺 --sink FILE（至少一个归档件；「只搬不删」必须留档）'
    return opts, None


def run(opts):
    tmpdir = None
    try:
        source, base = load_baseline(opts['baseline'], opts['baseline_rev'])
        paths = [opts['current']] + opts['sinks']
        got = union_of(paths)
    except (OSError, UnicodeDecodeError, ValueError) as e:
        print('ERROR: %s' % e, file=sys.stderr)
        return 2
    rc = report(base, got, missing_of(base, got), source, paths)
    if opts['negctl']:
        tmpdir = tempfile.mkdtemp(prefix='doc-sink-negctl.')
        try:
            nrc, note = negative_control(base, got, opts['current'], opts['sinks'], tmpdir)
        finally:
            _rmtree(tmpdir)
        print('negctl: %s' % note)
        rc = rc or nrc
    return rc


def _rmtree(path):
    for root, dirs, files in os.walk(path, topdown=False):
        for name in files:
            os.unlink(os.path.join(root, name))
        for name in dirs:
            os.rmdir(os.path.join(root, name))
    os.rmdir(path)


def _call(argv):
    """在内存里跑一次 CLI，返回 (rc, stdout+stderr)。"""
    buf = io.StringIO()
    err = io.StringIO()
    with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(err):
        rc = main(argv)
    return rc, buf.getvalue() + err.getvalue()


def selftest():
    """全离线夹具；每条都断言 rc/输出，正例与阴性控制成对（防恒绿/恒红）。"""
    tmp = tempfile.mkdtemp(prefix='doc-sink-selftest.')
    cases = []

    def put(name, text):
        p = os.path.join(tmp, name)
        with open(p, 'w', encoding='utf-8') as f:
            f.write(text)
        return p

    base_txt = 'a\nb\nc\nc\nd\n'          # c 出现 2 次（多重集计数用）
    cur_txt = 'a\n\n指针行\n'              # b/c/d 搬走，留指针
    sink_txt = 'b\nc\nc\nd\n'             # 与 cur 合起来刚好凑齐
    base = put('base.md', base_txt)
    cur = put('cur.md', cur_txt)
    sink = put('sink.md', sink_txt)
    sink2 = put('sink2.md', 'd\n')        # 冗余副本（不应造成假红）

    try:
        # 1 正例：rc=0 且 missing=0
        rc, out = _call(['--baseline', base, '--current', cur, '--sink', sink])
        cases.append(('1 正例（基线 5 行全找回）rc=0 且 missing=0',
                      rc == 0 and 'missing=0' in out, 'rc=%s' % rc))

        # 2 阴性控制：删归档件一行 ⇒ rc=1 且点名 MISSING
        rc, out = _call(['--baseline', base, '--current', cur,
                         '--sink', put('sink-cut.md', 'b\nc\nc\n')])
        cases.append(('2 删归档件 1 行 ⇒ rc=1 且印 MISSING',
                      rc == 1 and 'MISSING need=1 got=0' in out, 'rc=%s' % rc))

        # 3 多重集：c 需 2 次，只给 1 次 ⇒ rc=1 且 need=2 got=1
        rc, out = _call(['--baseline', base, '--current', cur,
                         '--sink', put('sink-one-c.md', 'b\nc\nd\n')])
        cases.append(('3 次数不足（c 需 2 得 1）⇒ rc=1 且 need=2 got=1',
                      rc == 1 and 'need=2 got=1' in out, 'rc=%s' % rc))

        # 4 无假红：多给一份副本（union 有富余）仍 rc=0
        rc, out = _call(['--baseline', base, '--current', cur,
                         '--sink', sink, '--sink', sink2])
        cases.append(('4 union 有富余（多给一份 d）仍 rc=0',
                      rc == 0 and 'missing=0' in out, 'rc=%s' % rc))

        # 5 顺序无关：归档件行序打乱仍 rc=0（比多重集不比序列）
        rc, out = _call(['--baseline', base, '--current', cur,
                         '--sink', put('sink-shuffle.md', 'd\nc\nb\nc\n')])
        cases.append(('5 行序打乱仍 rc=0（多重集语义）',
                      rc == 0 and 'missing=0' in out, 'rc=%s' % rc))

        # 6 --negctl：正例上阴性控制必须判红
        rc, out = _call(['--baseline', base, '--current', cur, '--sink', sink, '--negctl'])
        cases.append(('6 --negctl 正例 rc=0 且印 negctl: ok',
                      rc == 0 and 'negctl: ok' in out, 'rc=%s out=%r' % (rc, out[-80:])))

        # 7 旧位置参（plan-local 薄壳走的路）rc 与 flag 形态一致
        rc_flag, out_flag = _call(['--baseline', base, '--current', cur, '--sink', sink])
        rc_pos, out_pos = _call([base, cur, sink])
        cases.append(('7 旧位置参 <baseline> <current> <sink> 与 flag 形态一致',
                      rc_pos == rc_flag == 0 and out_pos.split('\n')[0] == out_flag.split('\n')[0],
                      'rc_pos=%s' % rc_pos))

        # 8 --baseline-rev：临时 git 仓取基线，与文件形态同判（rc=0）
        if _git_available():
            rev_ok = _rev_case(tmp, base_txt, cur, sink)
            cases.append(('8 --baseline-rev（临时仓 git show）与文件形态同判 rc=0',
                          rev_ok, 'rev 用例未通过'))
        else:
            cases.append(('8 --baseline-rev 跳过（宿主无 git）', True, 'SKIP'))

        # 8b 继承 GIT_DIR=<本仓绝对路径> 时第 8 例必须仍绿（pre-commit 钩子就是这么跑的）
        if _git_available():
            _old = os.environ.get('GIT_DIR')
            os.environ['GIT_DIR'] = REPO
            try:
                rev_ok_env = _rev_case(tmp, base_txt, cur, sink)
            finally:
                if _old is None:
                    os.environ.pop('GIT_DIR', None)
                else:
                    os.environ['GIT_DIR'] = _old
            cases.append(('8b 继承 GIT_DIR=<repo> 时 --baseline-rev 仍 rc=0',
                          rev_ok_env, 'rev 用例在 GIT_DIR 下未通过'))
        else:
            cases.append(('8b GIT_DIR 用例跳过（宿主无 git）', True, 'SKIP'))

        # 9 IO：基线不存在 ⇒ rc=2（不静默当成 0 行）
        rc, out = _call(['--baseline', os.path.join(tmp, 'nope.md'),
                         '--current', cur, '--sink', sink])
        cases.append(('9 基线缺失 ⇒ rc=2（不许静默变绿）', rc == 2, 'rc=%s' % rc))

        # 10 缺 --sink ⇒ rc=2（「只搬不删」必须有归档件）
        rc, out = _call(['--baseline', base, '--current', cur])
        cases.append(('10 缺 --sink ⇒ rc=2', rc == 2, 'rc=%s' % rc))
    finally:
        _rmtree(tmp)

    n_ok = sum(1 for _, good, _ in cases if good)
    for name, good, detail in cases:
        print('  %s %s%s' % ('ok  ' if good else 'FAIL', name,
                             '' if good else '（%s）' % detail))
    print('== doc-sink-verify selftest %d/%d PASS ==' % (n_ok, len(cases)))
    return 0 if n_ok == len(cases) else 1


def _git_available():
    try:
        return subprocess.run(['git', '--version'], capture_output=True).returncode == 0
    except OSError:
        return False


def _rev_case(tmp, base_txt, cur, sink):
    """在 tmp 里建一次性仓，用 --baseline-rev HEAD:base.md 取基线。

    先证 rc=0，再把归档件删一行 ⇒ 必须 rc=1（rev 路径不是恒绿）。
    """
    repo = tempfile.mkdtemp(prefix='revrepo-', dir=tmp)   # 每次独立，避免 8 与 8b 复用同一仓
    with open(os.path.join(repo, 'base.md'), 'w', encoding='utf-8') as f:
        f.write(base_txt)
    env = _git_env(GIT_AUTHOR_NAME='selftest', GIT_AUTHOR_EMAIL='s@e',
                   GIT_COMMITTER_NAME='selftest', GIT_COMMITTER_EMAIL='s@e')
    cmds = [['git', 'init', '-q'], ['git', 'add', 'base.md'],
            ['git', 'commit', '-qm', 'fixture']]
    for c in cmds:
        if subprocess.run(c, cwd=repo, capture_output=True, env=env).returncode != 0:
            return False
    base = counter_of_lines(git_show_text('HEAD:base.md', cwd=repo))
    good = not missing_of(base, union_of([cur, sink]))
    cut = os.path.join(tmp, 'rev-sink-cut.md')
    with open(cut, 'w', encoding='utf-8') as f:
        f.write('b\nc\nc\n')
    return good and bool(missing_of(base, union_of([cur, cut])))


def main(argv):
    if '-h' in argv or '--help' in argv:
        print(USAGE)
        return 0
    if '--selftest' in argv:
        return selftest()
    opts, err = parse_args(argv)
    if err:
        print('ERROR: %s\n%s' % (err, USAGE), file=sys.stderr)
        return 2
    return run(opts)


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
