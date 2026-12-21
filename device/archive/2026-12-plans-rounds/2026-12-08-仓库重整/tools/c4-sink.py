#!/usr/bin/env python3
"""c4-sink.py — LANE T 一次性搬运器：已封账 T##/D## 正文逐字下沉。

判据与写面 = `.pi/plans/2026-12-08-仓库重整/lanes/LANE-T.md`（PLAN.md §5 C4 行）。

为什么不手抄：40 件正文合计 ~1.6 k 行，逐字要求由 `scripts/doc-sink-verify.py` 的
**多重集回找**判（基线的每一行都必须在「现文件 ∪ sink」里按出现次数找回）。
本脚本只做切分与落盘，判据不在这里重写。

变换（逐件，源文本一律取 `git show <baseline-rev>:<path>`，不用工作区现状）：
  保留  = H1（第 1 行）+ H1 与封账横幅之间的空行 + 紧随其后的 `>` 横幅块；
  下沉  = 其余全部行（含空行），逐字追加到 sink 的 `## <path>` 小节；
  原位  = 保留 + 空行 + 1 行指针（≤6 行）。

用法：
  python3 .pi/plans/2026-12-08-仓库重整/tools/c4-sink.py --dry-run   # 只打印计划
  python3 .pi/plans/2026-12-08-仓库重整/tools/c4-sink.py             # 执行
  python3 .pi/plans/2026-12-08-仓库重整/tools/c4-sink.py --check     # 只校验现状（搬完后复核用）
退出码：0 = 正常；1 = 断言失败（H1/横幅/正文行数为空/工作区与基线不一致）；2 = 用法或 IO 错。
"""
import argparse
import glob
import os
import subprocess
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..', '..'))
DEFAULT_REV = 'd39465c4c6'
DEFAULT_SINK = 'TASKS/sessions/2026-12-08-已封账T-D文下沉.md'
DEFAULT_MANIFEST = '.pi/plans/2026-12-08-仓库重整/c4-manifest.tsv'
POINTER = ('> 正文逐字下沉：`%s#%s`（2026-12-08）')
BANNER_MARK = ('已封账', '🔒')


def git_show(rev, path):
    r = subprocess.run(['git', 'show', '%s:%s' % (rev, path)], cwd=REPO,
                       capture_output=True, text=True)
    if r.returncode != 0:
        raise OSError('git show %s:%s 失败：%s'
                      % (rev, path, (r.stderr or '').strip().splitlines()[-1:]))
    return r.stdout


def slug(path):
    """GitHub 风格标题锚点：小写、去掉 `[a-z0-9 _-]` 以外的字符、空格转 `-`。"""
    out = []
    for ch in path.lower():
        if ch.isalnum() or ch in ' -_':
            out.append(ch)
    return ''.join(out).replace(' ', '-')


def split_doc(text, path):
    """返回 (kept_lines, body_lines, orig_lines)；断言 H1 与封账横幅命中。

    kept  = [H1] + [H1/横幅之间的空行] + [横幅块]；body = 其后的全部行。
    条纹定义「横幅块」= 紧跟 H1（可隔空行）的**第一段连续 `> ` 行**；块外仍以 `>` 开头的行
    属于正文（实证：`TASKS/next/T103.md` 的 `> 裁决 = …` 在横幅块的空行之后，属正文）。
    """
    lines = text.split('\n')
    if lines and lines[-1] == '':
        lines.pop()                       # 去掉末尾换行造成的空元素；行数另按 \n 计
    orig_lines = text.count('\n')
    if not lines or not lines[0].startswith('# '):
        raise AssertionError('%s：第 1 行不是 H1（%r）' % (path, lines[:1]))

    j = next((i for i in range(1, len(lines)) if lines[i].startswith('>')), None)
    if j is None:
        raise AssertionError('%s：H1 之后找不到 `>` 封账横幅' % path)
    k = j
    while k < len(lines) and lines[k].startswith('>'):
        k += 1
    banner = lines[j:k]
    if not any(m in ln for ln in banner for m in BANNER_MARK):
        raise AssertionError('%s：横幅块未命中「已封账/🔒」：%r' % (path, banner))

    kept = lines[:1] + lines[1:j] + banner
    body = lines[k:]
    if not body:
        raise AssertionError('%s：下沉行数=0（正文为空，无可搬）' % path)
    return kept, body, orig_lines


def targets():
    """现查 40 件：TASKS/next/T*.md 与 TASKS/dim/D*.md 里正文带「已封账」的。"""
    paths = sorted(glob.glob(os.path.join(REPO, 'TASKS/next/T*.md'))
                   + glob.glob(os.path.join(REPO, 'TASKS/dim/D*.md')))
    out = []
    for p in paths:
        rel = os.path.relpath(p, REPO)
        if '已封账' in git_show(DEFAULT_REV, rel):
            out.append(rel)
    return sorted(out)


def build_plan(paths, rev, sink_rel):
    plan = []
    for rel in paths:
        base = git_show(rev, rel)
        with open(os.path.join(REPO, rel), encoding='utf-8') as f:
            cur = f.read()
        if cur != base:
            raise AssertionError('%s：工作区与基线 %s 不一致（先确认没有别的手改）'
                                 % (rel, rev))
        kept, body, orig_lines = split_doc(base, rel)
        pointer = POINTER % (sink_rel, slug(rel))
        if pointer in cur:
            raise AssertionError('%s：已含 sink 指针（重复搬运）' % rel)
        new = kept + ['', pointer]
        if len(new) > 6:
            raise AssertionError('%s：原位 %d 行 > 6' % (rel, len(new)))
        plan.append({'path': rel, 'kept': kept, 'body': body, 'new': new,
                     'orig_lines': orig_lines, 'anchor': slug(rel)})
    return plan


SINK_HEAD = """# 已封账 T##/D## 正文下沉（2026-12-08，LANE T）

> 由来：`.pi/plans/2026-12-08-仓库重整/PLAN.md` §5 · C4（lane 说明 = `lanes/LANE-T.md`）。
> 搬家口径：**逐字搬、不删内容、不改语义**；原位只留 H1 + 🔒 封账横幅 + 1 行指针。
> 基线 commit = `{rev}`（每件原文 = `git show {rev}:<path>`；多重集回找口径 = `scripts/doc-sink-verify.py`）。
> 回滚 = 按 `c4-manifest.tsv` 的 `path` 从 `git show {rev}:<path>` 取回原位（本文件不参与回滚）。
> **本文件是沿革，不回写**；活面 = `TASKS/NEXT.md` 与 `TASKS/next/README.md`/`TASKS/dim/README.md` 的状态表（本批不动）。

"""


def render_sink(plan, rev):
    parts = [SINK_HEAD.format(rev=rev)]
    for item in plan:
        parts.append('## %s\n\n' % item['path'])
        parts.append('\n'.join(item['body']).rstrip('\n') + '\n\n')
    return ''.join(parts)


def write_manifest(plan, sink_rel, rev, path):
    rows = ['path\tsink\tbaseline_rev\torig_lines']
    for item in plan:
        rows.append('%s\t%s\t%s\t%d' % (item['path'], sink_rel, rev, item['orig_lines']))
    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(rows) + '\n')


def main(argv):
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument('--dry-run', action='store_true', help='只打印计划，不写盘')
    ap.add_argument('--check', action='store_true', help='只校验现状（搬完后复核）')
    ap.add_argument('--baseline-rev', default=DEFAULT_REV)
    ap.add_argument('--sink', default=DEFAULT_SINK)
    ap.add_argument('--manifest', default=DEFAULT_MANIFEST)
    args = ap.parse_args(argv)

    try:
        paths = targets()
    except OSError as e:
        print('ERROR: %s' % e, file=sys.stderr)
        return 2
    print('目标件数 = %d（TASKS/next/T*.md %d + TASKS/dim/D*.md %d）'
          % (len(paths), sum(1 for p in paths if p.startswith('TASKS/next/')),
             sum(1 for p in paths if p.startswith('TASKS/dim/'))))

    if args.check:
        bad = 0
        for rel in paths:
            with open(os.path.join(REPO, rel), encoding='utf-8') as f:
                cur = f.read()
            if args.sink not in cur or slug(rel) not in cur:
                print('  [FAIL] %s：缺 sink 指针' % rel); bad += 1
            n = cur.count('\n')
            if n > 6:
                print('  [FAIL] %s：%d 行 > 6' % (rel, n)); bad += 1
        print('== check：%d 件，FAIL=%d ==' % (len(paths), bad))
        return 0 if bad == 0 else 1

    try:
        plan = build_plan(paths, args.baseline_rev, args.sink)
    except (AssertionError, OSError) as e:
        print('ERROR: %s' % e, file=sys.stderr)
        return 1

    total_body = sum(len(i['body']) for i in plan)
    if args.dry_run:
        for item in plan:
            print('  %s：保留 %d 行（H1+空白+横幅）→ 原位 %d 行；下沉 %d 行；anchor=#%s'
                  % (item['path'], len(item['kept']), len(item['new']),
                     len(item['body']), item['anchor']))
        print('== dry-run：%d 件，下沉 %d 行，sink=%s，manifest=%s（未写盘）=='
              % (len(plan), total_body, args.sink, args.manifest))
        return 0

    sink_text = render_sink(plan, args.baseline_rev)
    # 先落 sink（判据「只搬不删」的前提），再切原位
    with open(os.path.join(REPO, args.sink), 'w', encoding='utf-8') as f:
        f.write(sink_text)
    for item in plan:
        with open(os.path.join(REPO, item['path']), 'w', encoding='utf-8') as f:
            f.write('\n'.join(item['new']) + '\n')
    write_manifest(plan, args.sink, args.baseline_rev,
                   os.path.join(REPO, args.manifest))
    print('== 已写：sink %d 行（%d 件 / 下沉 %d 行）、manifest %d 行、原位 40 件 ≤6 行 =='
          % (sink_text.count('\n'), len(plan), total_body, len(plan) + 1))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
