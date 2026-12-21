#!/usr/bin/env python3
"""lane-scope-check.py — lane 写者边界的唯一判据（真值表 = device/versions/lane-scope.tsv）。

立此件的由来（2026-12-08 仓库重整，device/reports/reorg-gates-20261208.md §1.2 ⑨）：
  「lane 只能写自己白名单内的文件」这条纪律（`.pi/CONCURRENCY.md` §1）此前被 10+ 个派发轮
  各写一份手写正则守着（`grep -rl 'status --porcelain' .pi/plans/*/gate.sh` = 6 个文件，
  `gates/*.sh` 另有副本），互相不一致、每份都随轮次归档而消失；`scripts/lane.sh` 至今 0 处越界检查。
  本件把判据实现一次，归属/禁区本身落 `device/versions/lane-scope.tsv`（改判据 = 改表，不改代码）。

判据（机械，无启发式）：
  1. 改动集合 = `git diff --name-only <base>` ∪ `git status --porcelain -uall` 的路径（重命名按
     「删旧 + 加新」两条算：两个路径都要有授权，故 diff/status 都带 `--no-renames`）。
  2. 逐条路径按表序取**第一条**命中的 `device/versions/lane-scope.tsv` 行：
       `--lane parent`   ⇒ 任意登记行都合法（总管是 main 的唯一写者）；
       `--lane <角色>`   ⇒ 本角色行，或（`--allow` 的派单 glob ∩ 非 ssot 行）合法；
       `ssot` 行 = 硬禁区：`--allow` 开不了，只有 `--lane parent` 能写。
  3. 表里**没有**任何行覆盖的路径 = 未登记 ⇒ 一律判红（fail-closed：先登记归属，或交给父会话）。
  4. 存在越界 ⇒ rc=1，逐条打印「越界路径 + 命中哪条禁令 + 该改的地方」；全绿 ⇒ rc=0；
     用法/环境错（无 git、base 不存在、表不可读）⇒ rc=2。

用法：
  device/scripts/lane-scope-check.py                                  # 当前 lane 无授权：任何改动都判红（自查用）
  device/scripts/lane-scope-check.py --lane impl-worker --allow 'reports/**,scripts/**'
  device/scripts/lane-scope-check.py --lane parent --base origin/main --json
  device/scripts/lane-scope-check.py --selftest                       # 3 正 2 负（含「白名单外文件」必红）
退出码：0 = 无越界；1 = 有越界；2 = 判据未核（不是绿）。
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

SCRIPT_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
DEFAULT_TSV = os.path.join(SCRIPT_ROOT, 'versions', 'lane-scope.tsv')

USAGE = """用法: lane-scope-check.py [--base <git-ref>] [--lane <lane>] [--allow <glob[,glob...]>]
                            [--json] [--tsv <file>] [--repo <dir>] [--selftest]
  --base   改动基线（默认 HEAD；`-` = 只看 git status）  --lane   调用者所属 lane（见 tsv lane 列）
  --allow  本次派单白名单（逗号分隔，可重复）            --json   机器可读输出
  --selftest 用临时 git 仓跑 3 正 2 负（含白名单外必红）"""


class Fatal(Exception):
    pass


def glob_to_regex(glob):
    """路径 glob：`**` 跨层，`*` 不跨 `/`，`?` 单字符，`[...]` 原样。"""
    out, i, n = [], 0, len(glob)
    while i < n:
        c = glob[i]
        if c == '*':
            if glob[i:i + 2] == '**':
                out.append('.*')
                i += 2
            else:
                out.append('[^/]*')
                i += 1
        elif c == '?':
            out.append('[^/]')
            i += 1
        elif c == '[':
            j = glob.find(']', i + 1)
            if j < 0:
                out.append(re.escape(c))
                i += 1
            else:
                out.append(glob[i:j + 1])
                i = j + 1
        else:
            out.append(re.escape(c))
            i += 1
    return re.compile('^' + ''.join(out) + '$')


class Row:
    __slots__ = ('lane', 'glob', 'note', 'regex', 'lineno')

    def __init__(self, lane, glob, note, lineno):
        self.lane, self.glob, self.note, self.lineno = lane, glob, note, lineno
        self.regex = glob_to_regex(glob)

    def matches(self, path):
        return self.regex.match(path) is not None


def load_table(tsv):
    if not os.path.isfile(tsv):
        raise Fatal('归属表缺失：%s（判据的真值；恢复它再跑）' % tsv)
    rows = []
    with open(tsv, 'r', encoding='utf-8') as fh:
        for lineno, line in enumerate(fh, 1):
            line = line.rstrip('\n')
            if not line.strip() or line.lstrip().startswith('#'):
                continue
            fields = line.split('\t')
            if len(fields) < 3:
                if fields[0] == 'lane' and fields[1] == 'path_glob':
                    continue
                raise Fatal('归属表第 %d 行不是 3 列（lane<TAB>path_glob<TAB>note）：%r' % (lineno, line))
            lane, glob, note = fields[0].strip(), fields[1].strip(), '\t'.join(fields[2:]).strip()
            if lane == 'lane' and glob == 'path_glob':
                continue
            if not lane or not glob:
                raise Fatal('归属表第 %d 行 lane/glob 为空：%r' % (lineno, line))
            rows.append(Row(lane, glob, note, lineno))
    if not rows:
        raise Fatal('归属表 %s 没有任何数据行' % tsv)
    return rows


def git(repo, *args):
    p = subprocess.run(['git', '-C', repo] + list(args), capture_output=True)
    if p.returncode != 0:
        raise Fatal('git %s 失败：%s' % (' '.join(args), p.stderr.decode('utf-8', 'replace').strip()[:300]))
    return p.stdout


def changed_paths(repo, base):
    """改动集合 = 相对 base 的 diff ∪ 工作区/暂存/未跟踪（重命名拆成删+加两条）。"""
    out = set()
    if base not in ('', '-'):
        raw = git(repo, 'diff', '--name-only', '-z', '--no-renames', base, '--')
        for token in raw.split(b'\0'):
            if token:
                out.add(token.decode('utf-8', 'surrogateescape'))
    raw = git(repo, 'status', '--porcelain', '-z', '-uall', '--no-renames')
    for token in raw.split(b'\0'):
        if not token:
            continue
        out.add(token[3:].decode('utf-8', 'surrogateescape'))
    return sorted(out)


def judge(path, rows, lane, allow):
    """→ (verdict, row, hint)。verdict ∈ 命中行 lane 名 / 'unregistered' / 'allow'。"""
    hit = None
    for row in rows:
        if row.matches(path):
            hit = row
            break
    if lane == 'parent':
        if hit is None:
            return 'unregistered', None, '父会话也在表外：把该路径登记进 device/versions/lane-scope.tsv 再写'
        return hit.lane, hit, None
    if hit is not None and hit.lane == lane:
        return hit.lane, hit, None
    if hit is not None and hit.lane == 'ssot':
        return 'ssot', hit, ('父会话专属硬禁区，派单白名单开不了：交给父会话写，'
                             '或把需求报到父会话改派（.pi/CONCURRENCY.md §1 第 2 条）')
    if hit is not None and any(a.match(path) for a in allow):
        return 'allow', hit, None
    if hit is not None:
        owner = '父会话主线' if hit.lane == 'parent' else 'lane %s' % hit.lane
        return hit.lane, hit, ('该路径属%s：交给它写，或由父会话在派单 --allow 里明确开出来'
                               '（跨路径需求回父会话协调，不得私自扩权）' % owner)
    if any(a.match(path) for a in allow):
        return 'unregistered', None, ('该路径未在归属表登记（--allow 只作旁证，不构成归属）：'
                                     '父会话先在 device/versions/lane-scope.tsv 登记 lane 与 glob')
    return 'unregistered', None, ('该路径不在本 lane 白名单、也不在任何登记区：'
                                 '若是产物请写本 lane 的登记区；否则交给父会话')


def run_check(repo, tsv, base, lane, allow_globs):
    rows = load_table(tsv)
    allow = [glob_to_regex(g) for g in allow_globs]
    paths = changed_paths(repo, base)
    violations = []
    for path in paths:
        verdict, row, hint = judge(path, rows, lane, allow)
        if hint is not None:
            violations.append({
                'path': path,
                'rule': verdict,
                'lane': row.lane if row else None,
                'glob': row.glob if row else None,
                'note': row.note if row else None,
                'hint': hint,
            })
    return {'base': base, 'lane': lane, 'allow': allow_globs, 'tsv': tsv,
            'changed': len(paths), 'violations': violations,
            'ok': not violations, 'paths': paths}


def print_report(result):
    print('lane-scope: base=%s lane=%s 改动 %d 条 / 派单白名单 %d 条'
          % (result['base'], result['lane'] or '-', result['changed'], len(result['allow'])))
    for v in result['violations']:
        if v['rule'] == 'unregistered':
            origin = '归属表外（无一 lane 登记）'
        elif v['rule'] == 'ssot':
            origin = '%s:%s（硬禁区）' % (v['lane'], v['glob'])
        else:
            origin = '%s:%s' % (v['lane'], v['glob'])
        print('越界  %s' % v['path'])
        print('      命中：%s' % origin)
        if v['note']:
            print('      该行理由：%s' % v['note'])
        print('      该改的地方：%s' % v['hint'])
    print('合计 改动 %d / 越界 %d' % (result['changed'], len(result['violations'])))


# ---------------------------------------------------------------- 自测（3 正 2 负）
T_FIXTURE = '\n'.join([
    '# 自测夹具：lane 三态（ssot 硬禁区 / parent 软归属 / 角色可写区）',
    'lane\tpath_glob\tnote',
    'ssot\tTASKS/**\t域层 SSOT，父会话专属',
    'parent\t.pi/plans/**\t计划目录，父会话默认、派单可开',
    'impl-worker\treports/**\t实现报告',
    'impl-worker\tscripts/**\t实现脚本',
    '',
])


def selftest():
    tmp = tempfile.mkdtemp(prefix='lane-scope-st.')
    repo = os.path.join(tmp, 'repo')
    tsv = os.path.join(tmp, 'scope.tsv')
    fails = 0

    def ok(msg):
        print('ok(S): %s' % msg)

    def no(msg):
        nonlocal fails
        fails += 1
        print('FAIL(S): %s' % msg)

    def write(rel, text):
        p = os.path.join(repo, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, 'w', encoding='utf-8') as fh:
            fh.write(text)

    def case(name, base, lane, allow, want_rc, want_rule=None):
        res = run_check(repo, tsv, base, lane, allow)
        rc = 0 if res['ok'] else 1
        rules = [v['rule'] for v in res['violations']]
        if rc != want_rc:
            no('%s 期望 rc=%d，现查 rc=%d（改动 %d / 越界 %s）'
               % (name, want_rc, rc, res['changed'], rules or '-'))
            return
        if want_rule is not None and want_rule not in rules:
            no('%s 期望判红理由 %r，现查 %r' % (name, want_rule, rules))
            return
        ok('%s rc=%d%s' % (name, rc, '' if want_rule is None else '，理由=%s' % want_rule))

    try:
        with open(tsv, 'w', encoding='utf-8') as fh:
            fh.write(T_FIXTURE)
        os.makedirs(repo)
        git(repo, 'init', '-q')
        git(repo, 'config', 'user.email', 'selftest@example.invalid')
        git(repo, 'config', 'user.name', 'lane-scope selftest')
        write('TASKS/README.md', 'ssot\n')
        write('reports/r.md', 'report\n')
        write('scripts/a.sh', '#!/bin/sh\n')
        write('.pi/plans/p.md', 'plan\n')
        git(repo, 'add', '-A')
        git(repo, 'commit', '-q', '-m', 'baseline')

        # --- 正样本 ①：干净工作区 ⇒ 绿（门不能恒红）
        case('P1 干净工作区', 'HEAD', 'impl-worker', [], 0)
        # --- 正样本 ②：改动落在本 lane 登记行 ⇒ 绿
        write('reports/r.md', 'report\nmore\n')
        case('P2 本 lane 登记行（reports/**）', 'HEAD', 'impl-worker', [], 0)
        # --- 正样本 ③：父会话写任意登记行（含别的 lane 段）⇒ 绿
        case('P3 --lane parent 写 impl-worker 段', 'HEAD', 'parent', [], 0)
        git(repo, 'checkout', '--', 'reports/r.md')

        # --- 负样本 ①：白名单外文件（新增、表里没有）⇒ 必红
        write('kernel/camera/dl-cam/dump.bin', 'blob\n')
        case('N1 白名单外文件（kernel/camera/dl-cam/dump.bin）', 'HEAD', 'impl-worker', ['kernel/camera/dl-cam/**'], 1, 'unregistered')
        os.remove(os.path.join(repo, 'dl-cam', 'dump.bin'))
        # --- 负样本 ②：ssot 硬禁区，即使 --allow 显式列出也必红
        write('TASKS/README.md', 'ssot\nlane 偷改\n')
        case('N2 ssot 硬禁区（--allow 也不能开）', 'HEAD', 'impl-worker', ['TASKS/**'], 1, 'ssot')
        # --- 负样本 ③（旁证）：同一脏工作区，父会话跑同一判据 ⇒ 绿（证明红不是因为判据恒红）
        case('N3 同状态 --lane parent 回绿', 'HEAD', 'parent', [], 0)
    except Fatal as exc:
        no('夹具运行失败：%s' % exc)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print('SELFTEST %s（3 正 3 负，含「白名单外文件」必红）' % ('OK' if not fails else 'FAIL %d 条' % fails))
    return 0 if not fails else 1


# ---------------------------------------------------------------- 主入口
def main(argv):
    base, lane, tsv, repo = 'HEAD', '', DEFAULT_TSV, SCRIPT_ROOT
    allow, want_json, want_selftest = [], False, False
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ('-h', '--help'):
            print(USAGE)
            return 0
        elif a == '--selftest':
            want_selftest = True
        elif a == '--json':
            want_json = True
        elif a in ('--base', '--lane', '--allow', '--tsv', '--repo'):
            if i + 1 >= len(argv):
                raise Fatal('%s 缺参数值' % a)
            v = argv[i + 1]
            i += 1
            if a == '--base':
                base = v
            elif a == '--lane':
                lane = v
            elif a == '--tsv':
                tsv = v
            elif a == '--repo':
                repo = v
            else:
                allow.extend([g.strip() for g in v.split(',') if g.strip()])
        else:
            raise Fatal('未知参数 %r' % a)
        i += 1

    if want_selftest:
        return selftest()
    if base not in ('', '-') and not base.startswith('-'):
        git(repo, 'rev-parse', '--verify', '--quiet', base + '^{commit}')

    result = run_check(repo, tsv, base, lane, allow)
    if want_json:
        print(json.dumps(result, ensure_ascii=False, indent=1, sort_keys=True))
    else:
        print_report(result)
    return 0 if result['ok'] else 1


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Fatal as exc:
        sys.stderr.write('lane-scope-check: %s\n' % exc)
        sys.exit(2)
