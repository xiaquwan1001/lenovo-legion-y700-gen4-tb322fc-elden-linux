#!/usr/bin/env python3
"""zst-archive-20261129.py — lane F 一次性减重执行器（zstd -19 归档 + 全件反向验证 + 删原件）。

用法
  python3 scripts/zst-archive-20261129.py --dest backup/out-history-20261129-zst \
      --file out/boot-elden-vk184.img [--file ...]
  python3 scripts/zst-archive-20261129.py --dest <dir> --check

流程（每件）：
  1. odirect sha256 原件（scripts/odirect-sha.py，O_DIRECT 不可用退 buffered+WARN）
  2. zstd -19 -q 原件 → <dest>/<base>.zst
  3. zstd -t 校验 zst；再解压到临时目录，sha256 对比原件 —— **全部件逐一验证，非抽样**
  4. 全部件验证通过后，才统一删原件（任何一件验证失败 ⇒ 整批不删、退出码 1）
  5. 写/并 MANIFEST.tsv（base\\torig_size\\tzst_size\\torig_sha256\\tzst_sha256）、
     ROLLBACK.sh（zstd -d 逐件复原）、README.md

--check：MANIFEST 里每行在 dest 有 zst 且 sha 一致、原路径无残留。
不碰 .git / .pi/sessions；幂等（已归档件跳过）。
"""
import argparse, hashlib, os, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ODIRECT = os.path.join(ROOT, 'scripts', 'odirect-sha.py')


def odirect_sha(path):
    try:
        r = subprocess.run([sys.executable, ODIRECT, '--tsv', path],
                           capture_output=True, text=True, timeout=3600, check=True)
        cols = r.stdout.splitlines()[0].split('\t')
        if len(cols) >= 3 and len(cols[2]) == 64:
            return cols[2]
        raise ValueError(r.stdout[:80])
    except Exception as e:
        sys.stderr.write('WARN odirect-sha(%s): %s → buffered\n' % (path, e))
        h = hashlib.sha256()
        with open(path, 'rb') as f:
            for b in iter(lambda: f.read(1 << 20), b''):
                h.update(b)
        return h.hexdigest()


def sha_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--dest', required=True)
    ap.add_argument('--file', action='append', default=[])
    ap.add_argument('--check', action='store_true')
    a = ap.parse_args()
    dest = os.path.join(ROOT, a.dest)
    os.makedirs(dest, exist_ok=True)
    man = os.path.join(dest, 'MANIFEST.tsv')

    if a.check:
        bad = 0
        if not os.path.exists(man):
            print('check: 无 MANIFEST.tsv → PASS（空归档）')
            return 0
        for line in open(man):
            if line.startswith('#') or not line.strip():
                continue
            base, osz, zsz, osha, zsha = line.rstrip('\n').split('\t')
            zp = os.path.join(dest, os.path.basename(base) + '.zst')
            op = os.path.join(ROOT, base)
            if not os.path.exists(zp):
                print('FAIL zst 缺失:', zp); bad += 1; continue
            if sha_file(zp) != zsha:
                print('FAIL zst sha 不符:', zp); bad += 1
            if os.path.exists(op):
                print('FAIL 原件残留:', op); bad += 1
        print('check: %s → %s' % (a.dest, 'FAIL=%d' % bad if bad else 'PASS'))
        return 1 if bad else 0

    rows = []
    for f in a.file:
        src = os.path.join(ROOT, f)
        base = os.path.relpath(src, ROOT)
        zp = os.path.join(dest, os.path.basename(src) + '.zst')
        if not os.path.exists(src):
            if os.path.exists(zp):
                print('skip（已归档）:', base); continue
            print('FAIL 原件不存在:', base); return 1
        osha = odirect_sha(src)
        subprocess.run(['zstd', '-19', '-q', '-f', src, '-o', zp], check=True)
        # 反向验证：zstd -t + 解压到临时目录逐字节比对 sha
        subprocess.run(['zstd', '-t', zp], check=True)
        with tempfile.TemporaryDirectory(dir=dest) as td:
            out = os.path.join(td, os.path.basename(src))
            subprocess.run(['zstd', '-q', '-d', zp, '-o', out], check=True)
            if sha_file(out) != osha:
                print('FAIL 解压 sha 不符（原件保留，不删）:', base)
                os.unlink(zp)
                return 1
        rows.append((base, os.path.getsize(src), os.path.getsize(zp), osha, sha_file(zp)))
        print('ok zst:', base, rows[-1][1], '→', rows[-1][2])

    if not rows:
        print('无新归档件')
    else:
        with open(man, 'a') as m:
            if os.path.getsize(man) == 0:
                m.write('# basename\torig_size\tzst_size\torig_sha256\tzst_sha256\n')
            for r in rows:
                m.write('\t'.join(str(x) for x in r) + '\n')
        files = [l.split('\t')[0] for l in open(man)
                 if l.strip() and not l.startswith('#')]
        with open(os.path.join(dest, 'ROLLBACK.sh'), 'w') as rb:
            rb.write('#!/bin/bash\n# 复原 %s —— 在仓库根执行\nset -e\ncd "$(dirname "$0")/../../.."\n'
                     % a.dest)
            for b in files:
                rb.write('zstd -q -d %s/%s.zst -o %s\n' % (a.dest, os.path.basename(b), b))
        os.chmod(os.path.join(dest, 'ROLLBACK.sh'), 0o755)
        with open(os.path.join(dest, 'README.md'), 'w') as rd:
            rd.write('# %s\n\n2026-11-29 lane F 减重归档（zstd -19）。原件已删，sha 见 MANIFEST.tsv，\n'
                     '复原：`bash %s/ROLLBACK.sh`（仓库根）。\n\n件数：%d\n'
                     % (a.dest, a.dest, len(files)))
    # 全部验证通过后才删原件
    for f in a.file:
        src = os.path.join(ROOT, f)
        if os.path.exists(src) and os.path.exists(os.path.join(dest, os.path.basename(f) + '.zst')):
            os.unlink(src)
            print('deleted:', f)
    return 0


if __name__ == '__main__':
    sys.exit(main())
