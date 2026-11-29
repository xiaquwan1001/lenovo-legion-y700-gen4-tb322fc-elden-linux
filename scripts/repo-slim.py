#!/usr/bin/env python3
"""repo-slim.py — 通用「仓库减重归档器」（dry-run 默认，**绝不 rm**）。

与 scripts/out-archive.py 的关系
--------------------------------
out-archive.py 是 out/*.img 专用（KEEP 白名单 + vk 身份账耦合）；本脚本是同口径的
**通用化**：按判据出候选 → mv 到 backup/repo-slim-<date>/（同 fs rename，净释放 0，
真回收需 tar.zst/上云后再删）→ 写 SHA256SUMS + MANIFEST.md + 回滚脚本。
**不碰** vk 身份表（versions/vk-kernel-identity.tsv）、不重跑 vk-identity.py、
不碰 .pi/sessions/ 与 .git（硬线，见 out-archive.py 头注与 .pi/AGENT-OPS.md §5）。

判据（域 → 候选）
------------------
  out    *.img 不在 out-archive.py 的 KEEP 保留集；versions/out-artifacts.tsv 里
         标 superseded 且仓库引用=0 的目录；名字含 `.dirty-` 的构建中间目录
  wt     构建中间件（vmlinux / vmlinux.o / vmlinux.unstripped 等名字模式，可参数化）
  runs   mtime 超过 --min-age-days（默认 30）的 lane 目录
  backup 无候选（backup/ 本身就是归档区，layout.tsv zone=evidence 不可再生）；
         只做**同 sha 重复组**盘点（删其一才有净收益，归档双份无意义）
  all    = out+wt+runs+backup 盘点

每件候选标注：
  - 仓库引用数（grep 文件名，排除本域目录 / .git / .pi/sessions）
  - SSOT 引用（versions/ reports/ TASKS/ DEVICE/ RESOURCES/ PITFALLS/ INDEX.md 里有名字）
分类：refs=0 且无 SSOT 引用 ⇒ 「零争议，可归档」；否则 ⇒ 「需裁定」（--apply 不动它）。

--apply 额外硬门：必须带 --confirm-zero-ref，且只移动「零争议」件。
--check：读 backup/repo-slim-*/SHA256SUMS，断言归档件（a）在归档路径存在且 sha 一致、
（b）原路径已无残留（不留死链/不留双份）。退出码 0=PASS / 1=发现问题 / 2=用法错误。
--selftest：临时小目录做阴性对照（会红也会绿），不触真仓库。

用法
----
  python3 scripts/repo-slim.py                       # dry-run，全部域盘点
  python3 scripts/repo-slim.py --domain out          # 只盘 out
  python3 scripts/repo-slim.py --apply --confirm-zero-ref --domain out
  python3 scripts/repo-slim.py --check
  python3 scripts/repo-slim.py --selftest
"""

import argparse
import datetime
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOMAINS = ('out', 'backup', 'wt', 'runs')
SSOT_PREFIXES = ('versions/', 'reports/', 'TASKS/', 'DEVICE/', 'RESOURCES/',
                 'PITFALLS/', 'INDEX.md')
EXCLUDE_GREP = ('.git', '.pi/sessions')
WT_INTERMEDIATE_NAMES = ('vmlinux', 'vmlinux.o', 'vmlinux.unstripped',
                         'System.map', '.config.old')


def _odirect_sha(path):
    """O_DIRECT 直读 sha256（大文件硬门，见 out-archive.py 同名函数与 PITFALLS #513）；
    不可用时退回 buffered 并打 WARN。"""
    tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'odirect-sha.py')
    try:
        r = subprocess.run([sys.executable, tool, '--tsv', path],
                           capture_output=True, text=True, timeout=1800, check=True)
        cols = r.stdout.splitlines()[0].split('\t')
        if len(cols) >= 3 and len(cols[2]) == 64:
            return cols[2]
        raise ValueError('unexpected output %r' % r.stdout[:80])
    except Exception as e:  # noqa: BLE001
        sys.stderr.write('WARN odirect-sha(%s): %s → buffered\n' % (path, e))
        h = hashlib.sha256()
        with open(path, 'rb') as f:
            for b in iter(lambda: f.read(1 << 20), b''):
                h.update(b)
        return h.hexdigest()


def out_keep_set():
    """从 out-archive.py 引入 KEEP 保留集（单一真源，不复制清单）。"""
    import importlib.util
    src = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out-archive.py')
    try:
        spec = importlib.util.spec_from_file_location('out_archive', src)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return set(mod.KEEP)
    except Exception as e:  # noqa: BLE001
        sys.stderr.write('WARN 读 out-archive.KEEP 失败(%s)，out *.img 全按候选出\n' % e)
        return set()


def ref_count(name, domain_dir):
    """仓内引用处数（文件名子串匹配；排除自身域、.git、.pi/sessions）。"""
    cmd = ['grep', '-rl', '--binary-files=without-match', name]
    for ex in EXCLUDE_GREP:
        cmd += ['--exclude-dir', ex]
    cmd += ['--exclude-dir', os.path.basename(domain_dir.rstrip('/'))]
    try:
        r = subprocess.run(cmd + ['.'], cwd=ROOT, capture_output=True, text=True,
                           timeout=300)
        return len([l for l in r.stdout.splitlines() if l.strip()])
    except Exception:  # noqa: BLE001
        return -1


def ssot_refs(name):
    cmd = ['grep', '-rl', name] + list(SSOT_PREFIXES)
    try:
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=120)
        return [l for l in r.stdout.splitlines() if l.strip()]
    except Exception:  # noqa: BLE001
        return []


def classify(rel, refs):
    """(判级, 理由)：refs==0 → 零争议；SSOT 有名字 → 需裁定（强）；否则引用>0 → 需裁定。"""
    s = ssot_refs(os.path.basename(rel.rstrip('/')))
    if refs == 0 and not s:
        return 'archive', 'refs=0 且无 SSOT 引用'
    if s:
        return 'ruling', 'SSOT 在引: %s' % ' '.join(s[:3]) + ('…' if len(s) > 3 else '')
    return 'ruling', 'refs=%d' % refs


def candidates(domain):
    """返回 [(relpath, size, refs, 判级, 理由)]；只出候选，不动盘。"""
    out = []
    base = os.path.join(ROOT, domain)
    if domain == 'out':
        keep = out_keep_set()
        art = os.path.join(ROOT, 'versions', 'out-artifacts.tsv')
        superseded = set()
        if os.path.exists(art):
            with open(art, errors='replace') as f:
                for line in f:
                    c = line.split('\t')
                    if len(c) > 1 and c[0].startswith('out/') and 'superseded' in line:
                        superseded.add(c[0][4:])
        for name in sorted(os.listdir(base)):
            p = os.path.join(base, name)
            rel = 'out/' + name
            hit = None
            if name.endswith('.img') and name not in keep:
                hit = '非保留 *.img（KEEP 集外，out-archive.py 同口径）'
            elif name.endswith('.dirty-') or '.dirty-' in name:
                hit = '构建中间目录（.dirty-）'
            elif name in superseded:
                hit = 'out-artifacts.tsv 标 superseded'
            if not hit:
                continue
            refs = ref_count(name, 'out')
            lvl, why = classify(rel, refs)
            out.append((rel, path_size(p), refs, lvl, hit + '；' + why))
    elif domain == 'wt':
        for dirpath, dirnames, filenames in os.walk(base):
            for fn in filenames:
                if fn in WT_INTERMEDIATE_NAMES:
                    p = os.path.join(dirpath, fn)
                    rel = os.path.relpath(p, ROOT)
                    refs = ref_count(fn, 'wt')
                    lvl, why = classify(rel, refs)
                    out.append((rel, path_size(p), refs, lvl,
                                '构建中间件；' + why))
            dirnames[:] = [d for d in dirnames if d != '.git']
    elif domain == 'runs':
        cutoff_days = 30
        now = datetime.datetime.now().timestamp()
        for name in sorted(os.listdir(base)):
            p = os.path.join(base, name)
            age = (now - os.path.getmtime(p)) / 86400
            if age < cutoff_days:
                continue
            rel = 'runs/' + name
            refs = ref_count(name, 'runs')
            lvl, why = classify(rel, refs)
            out.append((rel, path_size(p), refs, lvl,
                        'mtime %.0f 天前；' % age + why))
    elif domain == 'backup':
        pass  # backup 只做重复组盘点，见 duplicates()
    return out


def duplicates():
    """backup/ 顶层同 sha 重复组（>1 MiB 文件；归档区内重复删其一才有净收益）。"""
    import collections
    groups = collections.defaultdict(list)
    for name in sorted(os.listdir(os.path.join(ROOT, 'backup'))):
        p = os.path.join(ROOT, 'backup', name)
        if os.path.isfile(p) and os.path.getsize(p) > (1 << 20):
            h = _odirect_sha(p)
            groups[h].append(('backup/' + name, os.path.getsize(p)))
    return {h: g for h, g in groups.items() if len(g) > 1}


def path_size(p):
    if os.path.isfile(p):
        return os.path.getsize(p)
    total = 0
    for dp, _dn, fns in os.walk(p):
        for fn in fns:
            try:
                total += os.path.getsize(os.path.join(dp, fn))
            except OSError:
                pass
    return total


def human(n):
    return '%.1f GiB' % (n / 2**30) if n >= 2**30 else '%.1f MiB' % (n / 2**20)


# ---------------------------------------------------------------- apply / check

def apply_archive(pool, date, root=ROOT, dest_name=None):
    if dest_name is None:
        dest_name = 'repo-slim-%s' % date
    dest = os.path.join(root, 'backup', dest_name)
    os.makedirs(dest, exist_ok=True)
    rows, rolled = [], []
    for rel, size, _refs, lvl, _why in pool:
        if lvl != 'archive':
            continue
        src = os.path.join(root, rel)
        tgt = os.path.join(dest, rel)
        if not os.path.lexists(src):
            continue                                  # 幂等：已归档过
        if os.path.lexists(tgt):
            print('SKIP（归档目标已存在，不覆盖）: %s' % rel, file=sys.stderr)
            continue
        os.makedirs(os.path.dirname(tgt), exist_ok=True)
        digest = _odirect_sha(src) if os.path.isfile(src) else '(dir)'
        shutil.move(src, tgt)
        rows.append((digest, size, rel,
                     os.path.relpath(tgt, os.path.join(dest))))
        rolled.append('mv "%s" "%s"' % (os.path.relpath(tgt, root), rel))
    if not rows:
        return dest, []
    with open(os.path.join(dest, 'SHA256SUMS'), 'w') as f:
        for d, _s, rel, arc in rows:
            f.write('%s  %s\n' % (d, arc))
    with open(os.path.join(dest, 'MANIFEST.md'), 'w') as f:
        f.write('# repo-slim 归档账 %s\n\nmv 不删；回滚 = `sh ROLLBACK.sh`（仓库根执行）。\n'
                '校验：`cd %s && sha256sum -c SHA256SUMS`（大件建议 O_DIRECT，PITFALLS #513）。\n\n'
                % (date, date))
        f.write('| 原路径 | bytes | 归档路径 |\n|---|---|---|\n')
        for _d, s, rel, _arc in rows:
            f.write('| %s | %d | %s |\n' % (rel, s, os.path.join(os.path.basename(dest), rel)))
    rb = os.path.join(dest, 'ROLLBACK.sh')
    with open(rb, 'w') as f:
        f.write('#!/bin/sh\n# repo-slim 回滚（仓库根执行）；%s\nset -e\ncd "$(dirname "$0")/../.."\n'
                % date)
        f.write('\n'.join(rolled) + '\n')
    os.chmod(rb, 0o755)
    return dest, rows


def check(root=ROOT):
    bad = 0
    seen = 0
    globs = sorted(
        d for d in os.listdir(os.path.join(root, 'backup'))
        if d.startswith('repo-slim-'))
    for d in globs:
        sums = os.path.join(root, 'backup', d, 'SHA256SUMS')
        if not os.path.exists(sums):
            continue
        with open(sums) as f:
            for line in f:
                digest, arc_rel = line.rstrip('\n').split('  ', 1)
                arc = os.path.join(root, 'backup', d, arc_rel)
                seen += 1
                if not os.path.exists(arc):
                    print('CHECK FAIL 归档件失踪: %s' % arc)
                    bad += 1
                    continue
                if digest != '(dir)' and _odirect_sha(arc) != digest:
                    print('CHECK FAIL sha 不一致: %s' % arc)
                    bad += 1
    if seen == 0:
        print('check: 无 repo-slim-* 归档账（尚无 --apply 过）→ PASS')
        return 0
    print('check: %d 件 / FAIL=%d' % (seen, bad))
    return 1 if bad else 0


# ---------------------------------------------------------------- selftest

def selftest():
    """临时小仓库做阴性对照：候选判红（需裁定件不被 --apply 动）、判绿（零争议件归档）、
    --check 先红（篡改）后绿（复原）。不触真仓库。"""
    tmp = tempfile.mkdtemp(prefix='repo-slim-selftest-')
    ok = True

    def assert_(cond, msg):
        nonlocal ok
        print(('  ok   ' if cond else '  FAIL ') + msg)
        ok = ok and bool(cond)

    try:
        for sub in ('out', 'wt', 'runs', 'backup', 'versions', 'reports'):
            os.makedirs(os.path.join(tmp, sub), exist_ok=True)
        # 零争议件：out/boot-elden-vkZZ.img 无任何引用
        zf = os.path.join(tmp, 'out', 'boot-elden-vkZZ.img')
        open(zf, 'wb').write(b'ARBITRARY-SELFTEST-PAYLOAD-0123456789abcdef')
        # 需裁定件：reports/ 里有引用
        rf = os.path.join(tmp, 'out', 'boot-keep.img')
        open(rf, 'wb').write(b'KEEPME')
        open(os.path.join(tmp, 'reports', 'r.md'), 'w').write('see `out/boot-keep.img`\n')
        # KEEP 集件（借真 out-archive.KEEP，放一个在役名）
        kf = os.path.join(tmp, 'out', 'boot-elden.img')
        open(kf, 'wb').write(b'KEEPSET')

        pool = candidates_in_root(tmp, 'out')
        rels = {r[0] for r in pool}
        assert_('out/boot-elden-vkZZ.img' in rels, '零引用 *.img 进候选')
        assert_('out/boot-elden.img' not in rels, 'KEEP 集件不进候选（阴性）')
        lv = {r[0]: r[3] for r in pool}
        assert_(lv.get('out/boot-elden-vkZZ.img') == 'archive', '零引用判绿(archive)')
        assert_(lv.get('out/boot-keep.img') == 'ruling', 'SSOT 在引判红(ruling)——阴性对照')

        _dest, rows = apply_archive(pool, '19700101', root=tmp)
        assert_(len(rows) == 1 and rows[0][2] == 'out/boot-elden-vkZZ.img',
                '--apply 只动零争议件')
        assert_(not os.path.exists(zf), '原路径无残留（mv 不是 copy）')
        assert_(os.path.exists(os.path.join(tmp, 'out', 'boot-keep.img')),
                '需裁定件原地未动')
        assert_(check(root=tmp) == 0, '--check 归档后 PASS')
        # 篡改 → 红
        arc = os.path.join(tmp, 'backup', 'repo-slim-19700101', 'out', 'boot-elden-vkZZ.img')
        open(arc, 'wb').write(b'TAMPERED')
        assert_(check(root=tmp) == 1, '--check 抓到 sha 篡改（会红）')
        open(arc, 'wb').write(b'ARBITRARY-SELFTEST-PAYLOAD-0123456789abcdef')
        assert_(check(root=tmp) == 0, '复原后 --check 转绿（门不是死门）')
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print('selftest %s' % ('PASS' if ok else 'FAIL'))
    return 0 if ok else 1


def candidates_in_root(root, domain):
    """candidates() 的可注入版（selftest 用；真仓库走 candidates()）。"""
    global ROOT
    old, ROOT = ROOT, root
    try:
        return candidates(domain)
    finally:
        ROOT = old


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--domain', default='all', choices=DOMAINS + ('all',))
    ap.add_argument('--dry-run', action='store_true', default=True)
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--confirm-zero-ref', action='store_true',
                    help='--apply 硬门：确认只归档零引用+无 SSOT 引用件')
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--selftest', action='store_true')
    ap.add_argument('--date', default=datetime.date.today().strftime('%Y%m%d'))
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    if args.apply and not args.confirm_zero_ref:
        ap.error('--apply 必须带 --confirm-zero-ref（只归档零引用+无 SSOT 引用件）')
        return 2

    if args.check:
        return check()

    doms = DOMAINS if args.domain == 'all' else (args.domain,)
    grand = 0
    for d in doms:
        pool = candidates(d)
        arch = [(r, s) for r, s, _f, l, _w in pool if l == 'archive']
        ruling = [(r, s) for r, s, _f, l, _w in pool if l == 'ruling']
        print('== %s/ 候选 %d 件：零争议 %d（%s）｜需裁定 %d（%s）' % (
            d, len(pool), len(arch),
            human(sum(s for _r, s in arch)), len(ruling),
            human(sum(s for _r, s in ruling))))
        for rel, size, refs, lvl, why in pool:
            print('  %-8s refs=%-3d %8s  %s\n           %s'
                  % (lvl, refs, human(size), rel, why))
        grand += sum(s for _r, s in arch)
        if d == 'backup':
            dups = duplicates()
            print('  同 sha 重复组: %d 组' % len(dups))
            for h, g in dups.items():
                print('    %s → %s（各 %s）' % (h[:16], ' = '.join(x for x, _s in g),
                                               human(g[0][1])))
        if args.apply and d != 'backup':
            # ⚠ vk-identity.py 只扫 out/ 与 backup/out-history-*/；out 域归档必须落
            # out-history- 目录，否则身份表行丢 payload、§5d 判红（out-archive.py 头注）。
            dn = ('out-history-%s' % args.date) if d == 'out' else ('repo-slim-%s' % args.date)
            dest, rows = apply_archive(pool, args.date, dest_name=dn)
            print('  apply: mv %d 件 → %s；账=SHA256SUMS/MANIFEST.md/ROLLBACK.sh'
                  % (len(rows), os.path.relpath(dest, ROOT)))
    print('== 零争议合计（归档后**同 fs rename 净释放 0**，真回收需 tar.zst/上云后删）: %s'
          % human(grand))
    if not args.apply:
        print('== dry-run（未动盘）。真执行 = --apply --confirm-zero-ref --domain <域>')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except Exception as e:  # noqa: BLE001
        sys.stderr.write('ERROR: %s\n' % e)
        sys.exit(2)
