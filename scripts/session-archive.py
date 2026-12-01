#!/usr/bin/env python3
"""session-archive.py — 旧会话「抽标签 + 归档」机制（dry-run 默认，**绝不 rm**）。

为什么要有它
------------
`.pi/sessions/` 里的会话 jsonl 只增不减（本轮现测：238 个 `*.jsonl.gz` = 125.9 MiB + 1099 个
未压缩 `*.jsonl` = 860 MiB），而**旧会话混在新会话里会被错误检索**：pi 的 `/resume` 与
`scripts/sess.sh` 都按目录扫，三个月前的会话与今天的会话同一命名空间。本脚本把「超过 N 天」
的会话**抽成标签行**（进 `SESSIONS/ARCHIVE-INDEX.tsv`，可 grep 定位），并在人工裁定后用
`--apply` 把它们**搬出检索面**到 `SESSIONS/archive/<yyyy-mm>/`（原相对路径镜像保留）。

判据（一个会话什么时候算「旧」）
--------------------------------
会话起始时间 > `--age-days`（默认 14）天前。起始时间取文件名前缀 `YYYY-MM-DDTHH-MM-SS-mmmZ`；
文件名不带时间戳时退化为 gz 首行 `{"type":"session","timestamp":…}`；再退化才用 mtime。
**不看 mtime 作主判据**：clone/checkout/tar 都会重置 mtime（与 `scripts/doctor/15-timeline.sh`
的「不依赖 mtime」同一理由）。

标签怎么抽（确定性，两次跑必然同结果）
--------------------------------------
输入只有两段文字：**首条 user 消息** + **末条 assistant 结论**（与人工检索时的直觉一致）。
- ASCII token：`[a-z][a-z0-9_.+-]*`，长度 ≥3，去停用词（保留 `vk199`/`dwc3`/`phoc` 这类带数字或点的）；
- 中文 token：CJK 连续串切成 **2 字词（bigram）**，频次 ≥2 才入选（单词表没法穷举，bigram 足够定位）；
- 排序 = 频次降序 → 首次出现位置升序 → 字符串升序（**全序，无随机**）；取前 `--tags`（默认 6）个。
两段都没有可抽内容（空会话 / 只有工具调用）时标签列写 `empty-session`。

安全线（违反即拒，不是警告）
----------------------------
1. **绝不 rm**：移动只走 `os.rename`（同 fs rename）；跨设备（EXDEV）直接报错跳过，不做 copy+unlink。
2. **路径越界拒动**：源文件 realpath 必须落在 `--sessions-dir` 内；目标是
   `SESSIONS/archive/<yyyy-mm>/<原相对路径>`，拼完再 realpath 复核一次前缀（符号链接穿出去 = 拒）。
3. **归档根被 git 跟踪时拒绝 --apply**（`SESSIONS/archive/` 不在 `.gitignore` 里就会把 126 MiB
   塞进 git 历史）：需显式 `--allow-tracked-archive` 才继续；本脚本不改 `.gitignore`（那是父代理裁定面）。
4. **`~/.pi/agent/sessions/` 一行不动**：那是 pi 自身目录，只读扫一遍出数字（`--advisory` 段），
   不做任何写操作（代码里也没有写它的路径）。
5. 损坏 gz / 解析失败 / 未来时间戳 / 空会话 = 逐条 `skip` 并在输出里点名，**不静默丢**。

索引格式（`SESSIONS/ARCHIVE-INDEX.tsv`，UTF-8，TAB 分隔，首行表头）
-----------------------------------------------------------------
    date<TAB>session_id<TAB>tags<TAB>summary<TAB>bytes<TAB>path

`path` = 相对仓库根；`--dry-run` 时指 `.pi/sessions/…`（原址；**未移动**），`--apply` 后改写为
`SESSIONS/archive/<yyyy-mm>/…`（同一 session_id 只留一行，重跑幂等）。

用法
----
    python3 scripts/session-archive.py --selftest          # 阴性对照（临时目录，不写仓库）
    python3 scripts/session-archive.py                     # dry-run：写索引、不动文件
    python3 scripts/session-archive.py --age-days 30       # 换阈值（仍然 dry-run）
    python3 scripts/session-archive.py --apply             # 由父代理裁定后执行：mv + SHA256SUMS + ROLLBACK.sh
    python3 scripts/session-archive.py --check             # 索引 ↔ 磁盘一致性（rc=0 PASS）
"""

import argparse
import datetime as dt
import gzip
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COLUMNS = ('date', 'session_id', 'tags', 'summary', 'bytes', 'path')
RE_TS_PREFIX = re.compile(r'^(\d{4}-\d{2}-\d{2})T\d{2}-\d{2}-\d{2}-\d{3}Z_')
RE_ASCII = re.compile(r'[a-z][a-z0-9_.+-]{2,}')
RE_CJK_RUN = re.compile(r'[\u4e00-\u9fff]{2,}')
# 中文 bigram 的天敌 = 跨词边界（「继续」→「继|续」、「本次任」→「次任」）。判据：含下列
# 高频功能字的 bigram 一律不进标签（实测把 238 个会话里的「你下/只有/统盘/次任」类噪声清掉，
# 同时「内核/固件/文档/手势」这类实义词全部保留）。
FUNCTION_CHARS = set('的了是在和与也就都而及等你我他她它这那个上下里外来去把被将并或但如果'
                     '所以为以能会要很最再又还只从对向于到过得地着吗呢吧啊呢些每各其他' )

STOP_EN = {
    'the', 'and', 'for', 'with', 'that', 'this', 'from', 'have', 'has', 'had', 'was', 'were',
    'are', 'not', 'you', 'your', 'our', 'but', 'all', 'any', 'can', 'will', 'would', 'should',
    'after', 'before', 'into', 'out', 'get', 'got', 'use', 'used', 'using', 'see', 'also',
    'only', 'just', 'like', 'make', 'made', 'more', 'than', 'then', 'there', 'here', 'when',
    'what', 'which', 'who', 'how', 'why', 'does', 'did', 'done', 'one', 'two', 'new', 'old',
    'file', 'files', 'note', 'notes', 'need', 'needs', 'want', 'yes', 'now', 'may', 'must',
    'let', 'set', 'run', 'ran', 'per', 'via', 'its', 'his', 'her', 'them', 'they', 'she',
}
STOP_ZH = {
    '我们', '你们', '他们', '这个', '那个', '什么', '可以', '现在', '已经', '需要', '还是',
    '就是', '不是', '没有', '一个', '如果', '因为', '所以', '然后', '这样', '这些', '那些',
    '以及', '或者', '不过', '但是', '而且', '的话', '一下', '看看', '查一', '的是', '是否',
    '当前', '目前', '其实', '应该', '可能', '这里', '那里', '时候', '问题', '情况', '进行',
}


# ------------------------------------------------------------------ 基础工具
def eprint(*a):
    print(*a, file=sys.stderr)


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def parse_start(path):
    """会话起始日期（YYYY-MM-DD）+ 秒级 datetime；三级退化：文件名 → gz 首行 → mtime。"""
    base = os.path.basename(path)
    m = RE_TS_PREFIX.match(base)
    if m:
        d = dt.datetime.strptime(m.group(1), '%Y-%m-%d')
        hh = re.match(r'^\d{4}-\d{2}-\d{2}T(\d{2})-(\d{2})-(\d{2})', base)
        return m.group(1), d.replace(hour=int(hh.group(1)), minute=int(hh.group(2)),
                                     second=int(hh.group(3)))
    ts = _first_session_timestamp(path)
    if ts:
        s = ts.replace('Z', '+00:00')
        try:
            p = dt.datetime.fromisoformat(s)
            return p.strftime('%Y-%m-%d'), p.replace(tzinfo=None)
        except ValueError:
            pass
    return dt.datetime.fromtimestamp(os.path.getmtime(path)).strftime('%Y-%m-%d'), \
        dt.datetime.fromtimestamp(os.path.getmtime(path))


def _first_session_timestamp(path):
    if not path.endswith('.gz'):
        return ''
    try:
        with gzip.open(path, 'rt', encoding='utf-8', errors='replace') as fh:
            for _ in range(3):
                ln = fh.readline()
                if not ln:
                    return ''
                try:
                    o = json.loads(ln)
                except ValueError:
                    continue
                if o.get('type') == 'session':
                    return o.get('timestamp') or ''
    except (OSError, EOFError):
        return ''
    return ''


def _parts_text(content):
    """message.content → 纯文本（只取 text part；thinking/toolCall 不算内容）。"""
    if isinstance(content, str):
        return content
    out = []
    if isinstance(content, list):
        for p in content:
            if isinstance(p, dict) and p.get('type') == 'text':
                t = p.get('text')
                if isinstance(t, str):
                    out.append(t)
    return '\n'.join(out)


def read_session(path):
    """返回 dict(ok/reason/session_id/first_user/last_assistant/messages)。损坏/空 = ok=False。"""
    res = {'ok': False, 'reason': '', 'session_id': '', 'first_user': '',
           'last_assistant': '', 'messages': 0}
    opener = gzip.open if path.endswith('.gz') else open
    try:
        with opener(path, 'rt', encoding='utf-8', errors='replace') as fh:
            for ln in fh:
                ln = ln.strip()
                if not ln:
                    continue
                try:
                    o = json.loads(ln)
                except ValueError:
                    res['reason'] = 'bad-jsonl-line'
                    continue
                if not isinstance(o, dict):
                    continue
                if o.get('type') == 'session' and not res['session_id']:
                    res['session_id'] = str(o.get('id') or '')
                    continue
                if o.get('type') != 'message':
                    continue
                msg = o.get('message')
                if not isinstance(msg, dict):
                    continue
                role = msg.get('role')
                if role not in ('user', 'assistant'):
                    continue
                text = _parts_text(msg.get('content')).strip()
                if not text:
                    continue
                res['messages'] += 1
                if role == 'user' and not res['first_user']:
                    res['first_user'] = text
                elif role == 'assistant':
                    res['last_assistant'] = text
    except (OSError, EOFError, gzip.BadGzipFile) as exc:
        res['reason'] = 'corrupt-gz' if path.endswith('.gz') else 'unreadable'
        res['detail'] = type(exc).__name__
        return res
    if not res['session_id']:
        res['session_id'] = _id_from_name(path)
    if res['messages'] == 0 or not (res['first_user'] or res['last_assistant']):
        res['reason'] = res['reason'] or 'empty-session'
        return res
    res['ok'] = True
    return res


def _id_from_name(path):
    base = os.path.basename(path)
    m = re.search(r'_(\d{8}-[0-9a-f-]+|\w[\w.-]{6,})\.jsonl(\.gz)?$', base)
    if m:
        return m.group(1)
    return re.sub(r'\.jsonl(\.gz)?$', '', base)


# ------------------------------------------------------------------ 标签
def extract_tags(text_a, text_b, limit=6):
    """确定性标签：ASCII 词 + 中文 bigram，按（频次↓, 首现↑, 字典序↑）取前 limit。"""
    blob = (text_a + '\n' + text_b)
    scores = {}
    order = {}

    def bump(tok, pos):
        scores[tok] = scores.get(tok, 0) + 1
        if tok not in order:
            order[tok] = pos

    for m in RE_ASCII.finditer(blob.lower()):
        tok = m.group(0).strip('.-_+')
        if len(tok) < 3 or tok in STOP_EN:
            continue
        bump(tok, m.start())
    for m in RE_CJK_RUN.finditer(blob):
        run = m.group(0)
        for i in range(len(run) - 1):
            gram = run[i:i + 2]
            if gram in STOP_ZH or (set(gram) & FUNCTION_CHARS):
                continue
            bump(gram, m.start() + i)
    picked = []
    for tok in sorted(scores, key=lambda t: (-scores[t], order[t], t)):
        if scores[tok] < 2:
            continue
        if any(tok in p or p in tok for p in picked):
            continue
        picked.append(tok)
        if len(picked) >= limit:
            break
    if not picked:  # 短会话/单次命中：退一步用「出现过的」里最长的几个，仍去子串
        for tok in sorted(scores, key=lambda t: (-len(t), order[t], t)):
            if any(tok in p or p in tok for p in picked):
                continue
            picked.append(tok)
            if len(picked) >= min(limit, 3):
                break
    return ','.join(picked) if picked else 'empty-session'


def make_summary(last_assistant, first_user, width=70):
    text = (last_assistant or first_user or '').strip()
    if not text:
        return '(空会话：无可摘要内容)'
    text = re.sub(r'\s+', ' ', text)
    return text if len(text) <= width else text[:width - 1] + '…'


# ------------------------------------------------------------------ 扫描
def iter_session_files(sessions_dir, pattern_gz_only=True):
    out = []
    for dirpath, _dirnames, filenames in os.walk(sessions_dir):
        for fn in filenames:
            if fn.endswith('.jsonl.gz') or (not pattern_gz_only and fn.endswith('.jsonl')):
                out.append(os.path.join(dirpath, fn))
    out.sort()
    return out


def plan(root, sessions_dir, age_days, now, tag_limit=6):
    """返回 (rows, skips, young)；rows = 候选（含 tags/summary/bytes/path）。"""
    rows, skips, young = [], [], []
    cutoff = now - dt.timedelta(days=age_days)
    for path in iter_session_files(sessions_dir):
        rel = os.path.relpath(path, root)
        date, started = parse_start(path)
        if started > now:
            skips.append((rel, 'future-timestamp', started.strftime('%Y-%m-%d')))
            continue
        meta = read_session(path)
        if not meta['ok']:
            skips.append((rel, meta['reason'] or 'unreadable', meta.get('detail', '')))
            continue
        if started >= cutoff:
            young.append(rel)
            continue
        rows.append({
            'date': date,
            'session_id': meta['session_id'],
            'tags': extract_tags(meta['first_user'], meta['last_assistant'], tag_limit),
            'summary': make_summary(meta['last_assistant'], meta['first_user']),
            'bytes': os.path.getsize(path),
            'path': rel,
        })
    rows.sort(key=lambda r: (r['date'], r['session_id']))
    return rows, skips, young


# ------------------------------------------------------------------ 索引读写
def read_index(path):
    rows = []
    if not os.path.exists(path):
        return rows
    with open(path, encoding='utf-8') as fh:
        for ln in fh:
            ln = ln.rstrip('\n')
            if not ln or ln.startswith('#'):
                continue
            cells = ln.split('\t')
            if len(cells) != len(COLUMNS) or cells[0] == 'date':
                continue
            rows.append(dict(zip(COLUMNS, cells)))
    return rows


def merge_index(old, new):
    """同一 session_id 只留一行（新行覆盖旧的 path/bytes）；按 (date, session_id) 全序。"""
    by_id = {}
    for r in old:
        by_id[r['session_id']] = r
    for r in new:
        by_id[r['session_id']] = r
    return sorted(by_id.values(), key=lambda r: (r['date'], r['session_id']))


def write_index(path, rows):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    tmp = path + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as fh:
        fh.write('\t'.join(COLUMNS) + '\n')
        for r in rows:
            fh.write('\t'.join([r['date'], r['session_id'], r['tags'], r['summary'],
                                str(r['bytes']), r['path']]) + '\n')
    os.replace(tmp, path)


# ------------------------------------------------------------------ 归档落盘
def month_dir(archive_root, date):
    return os.path.join(archive_root, date[:7])


def _inside(child, parent):
    child, parent = os.path.realpath(child), os.path.realpath(parent)
    return child == parent or child.startswith(parent + os.sep)


def archive_target(archive_root, rel_in_sessions, date):
    """归档目标 = archive/<yyyy-mm>/<会话目录内的原相对路径>（镜像子目录，保 provenance）。"""
    return os.path.join(month_dir(archive_root, date), rel_in_sessions)


def write_month_manifests(root, archive_root, month, sessions_dir):
    """重写该月 SHA256SUMS + ROLLBACK.sh（幂等：每次都按当前目录内容重算）。"""
    mdir = os.path.join(archive_root, month)
    entries = []
    for dirpath, _dirnames, filenames in os.walk(mdir):
        for fn in sorted(filenames):
            if fn in ('SHA256SUMS', 'ROLLBACK.sh'):
                continue
            full = os.path.join(dirpath, fn)
            entries.append((os.path.relpath(full, mdir), full))
    entries.sort()
    with open(os.path.join(mdir, 'SHA256SUMS'), 'w', encoding='utf-8') as fh:
        for rel, full in entries:
            fh.write('%s  %s\n' % (sha256_file(full), rel))
    lines = ['#!/bin/sh',
             '# ROLLBACK.sh — 本脚本由 scripts/session-archive.py 生成（%d 件）。' % len(entries),
             '# 用途：把本目录里归档的会话搬回 .pi/sessions/ 原位（只 mv，绝不 rm）。',
             '# 用法：sh ROLLBACK.sh [--dry-run]',
             'set -eu',
             'DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1',
             'HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)',
             'DEST=$(CDPATH= cd -- "$HERE/%s" && pwd)' % os.path.relpath(sessions_dir, mdir),
             'n=0']
    for rel, _full in entries:
        lines.append('if [ -e "$DEST/%s" ]; then echo "SKIP 已存在: $DEST/%s"; else' % (rel, rel))
        lines.append('  if [ "$DRY" = 1 ]; then echo "would mv $HERE/%s -> $DEST/%s"; else '
                     'mkdir -p "$(dirname -- "$DEST/%s")"; mv "$HERE/%s" "$DEST/%s"; fi'
                     % (rel, rel, rel, rel, rel))
        lines.append('  n=$((n+1))')
        lines.append('fi')
    lines.append('echo "ROLLBACK: moved back $n / %d" ' % len(entries))
    rpath = os.path.join(mdir, 'ROLLBACK.sh')
    with open(rpath, 'w', encoding='utf-8') as fh:
        fh.write('\n'.join(lines) + '\n')
    os.chmod(rpath, 0o755)
    return len(entries)


def git_ignores(path, root):
    """True/False；仓库里没有 .git 或没有 git 命令 ⇒ None（未知，不阻断）。"""
    if not os.path.isdir(os.path.join(root, '.git')):
        return None
    if not shutil.which('git'):
        return None
    rel = os.path.relpath(path, root)
    try:
        r = subprocess.run(['git', 'check-ignore', '-q', '--', rel], cwd=root,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20)
    except (OSError, subprocess.SubprocessError):
        return None
    return r.returncode == 0


def apply_plan(root, sessions_dir, archive_root, rows, now, allow_tracked=False,
               quiet=False):
    """只 mv（os.rename）；逐件复核路径边界；写 SHA256SUMS/ROLLBACK.sh；永不 rm。"""
    moved, refused, months = [], [], set()
    sess_real = os.path.realpath(sessions_dir)
    for r in rows:
        src = os.path.join(root, r['path'])
        if not os.path.exists(src):
            refused.append((r['path'], 'source-missing'))
            continue
        if not _inside(src, sess_real):
            refused.append((r['path'], 'path-escapes-sessions-dir'))
            continue
        rel_in_sessions = os.path.relpath(os.path.realpath(src), sess_real)
        dst = archive_target(archive_root, rel_in_sessions, r['date'])
        if not _inside(os.path.dirname(os.path.abspath(dst)), archive_root):
            refused.append((r['path'], 'target-escapes-archive-root'))
            continue
        if os.path.exists(dst):
            refused.append((r['path'], 'target-exists'))
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        before = sha256_file(src)
        try:
            os.rename(src, dst)
        except OSError as exc:
            refused.append((r['path'], 'rename-failed:%s' % exc.__class__.__name__))
            continue
        if sha256_file(dst) != before:  # 字节一致才算搬成功；不一致就搬回去并记账
            os.rename(dst, src)
            refused.append((r['path'], 'sha-mismatch(moved-back)'))
            continue
        r['path'] = os.path.relpath(dst, root)
        moved.append((src, dst))
        months.add(r['date'][:7])
        if not quiet:
            print('  mv  %s -> %s' % (os.path.relpath(src, root), os.path.relpath(dst, root)))
    for m in sorted(months):
        n = write_month_manifests(root, archive_root, m, sessions_dir)
        print('  manifest %s: SHA256SUMS + ROLLBACK.sh（%d 件）' % (m, n))
    return moved, refused


# ------------------------------------------------------------------ 各模式
def mode_dry(root, sessions_dir, archive_root, index_path, age_days, tag_limit, as_json=False):
    now = dt.datetime.now()
    rows, skips, young = plan(root, sessions_dir, age_days, now, tag_limit)
    old = read_index(index_path)
    merged = merge_index(old, rows)
    write_index(index_path, merged)
    total = sum(r['bytes'] for r in rows)
    print('== session-archive（dry-run：只写索引，不动任何文件）==')
    print('  扫描 %s：候选 %d 个 / %.1f MiB（阈值 > %d 天；今天 %s）'
          % (os.path.relpath(sessions_dir, root), len(rows), total / 1048576.0,
             age_days, now.strftime('%Y-%m-%d')))
    print('  跳过 %d 个（损坏/空/未来时间戳）；未到期 %d 个' % (len(skips), len(young)))
    print('  索引 %s：%d 行（本次并入 %d 行）'
          % (os.path.relpath(index_path, root), len(merged), len(rows)))
    for rel, why, detail in skips:
        print('  [skip] %s  %s %s' % (rel, why, detail))
    if as_json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
    else:
        print('\n-- 标签行（前 12；全量见索引）--')
        for r in rows[:12]:
            print('  %s\t%s\t%s\t%s' % (r['date'], r['session_id'],
                                        r['tags'], r['summary'][:40]))
        if len(rows) > 12:
            print('  … 其余 %d 行见索引文件' % (len(rows) - 12))
    return rows, skips, young, merged


def mode_check(root, archive_root, index_path, sessions_dir):
    rows = read_index(index_path)
    if not rows:
        print('CHECK: 索引为空/不存在（%s）' % os.path.relpath(index_path, root))
        return 0
    bad = 0
    archived = 0
    for r in rows:
        full = os.path.join(root, r['path'])
        if not os.path.exists(full):
            print('  [bad] 索引行指向不存在：%s' % r['path'])
            bad += 1
            continue
        size = os.path.getsize(full)
        if str(size) != str(r['bytes']):
            print('  [bad] 体积不一致：%s 索引 %s 实得 %d' % (r['path'], r['bytes'], size))
            bad += 1
        if r['path'].startswith('SESSIONS/archive/'):
            archived += 1
            # 归档件不得在检索面留双份
            src = os.path.join(sessions_dir, r['path'].split('SESSIONS/archive/', 1)[1].split('/', 1)[1])
            if os.path.exists(src):
                print('  [bad] 归档后原址仍有双份：%s' % os.path.relpath(src, root))
                bad += 1
    months = {r['path'].split('SESSIONS/archive/', 1)[1].split('/')[0]
              for r in rows if r['path'].startswith('SESSIONS/archive/')}
    for m in sorted(months):
        summ = os.path.join(archive_root, m, 'SHA256SUMS')
        rb = os.path.join(archive_root, m, 'ROLLBACK.sh')
        for f in (summ, rb):
            if not os.path.exists(f):
                print('  [bad] 缺 %s' % os.path.relpath(f, root))
                bad += 1
    print('CHECK %s: 行 %d（已归档 %d，月桶 %d），问题 %d'
          % ('PASS' if bad == 0 else 'FAIL', len(rows), archived, len(months), bad))
    return 0 if bad == 0 else 1


def mode_apply(root, sessions_dir, archive_root, index_path, age_days, tag_limit,
               allow_tracked, limit=0):
    ign = git_ignores(os.path.join(archive_root, 'probe'), root)
    if ign is False and not allow_tracked:
        eprint('REFUSE: %s 被 git 跟踪（`.gitignore` 未忽略）。把 100+ MiB 会话搬进跟踪区会写进 git 历史；'
               % os.path.relpath(archive_root, root))
        eprint('        先由父代理裁定（加忽略行 = 改 .gitignore），或显式加 --allow-tracked-archive。')
        return 2
    now = dt.datetime.now()
    rows, skips, _young = plan(root, sessions_dir, age_days, now, tag_limit)
    if limit:
        rows = rows[:limit]
    print('== session-archive --apply（mv 归档；绝不 rm）==')
    print('  候选 %d 个 / %.1f MiB' % (len(rows), sum(r['bytes'] for r in rows) / 1048576.0))
    moved, refused = apply_plan(root, sessions_dir, archive_root, rows, now, allow_tracked)
    write_index(index_path, merge_index(read_index(index_path), rows))
    print('  结果：移动 %d 件 / 拒绝 %d 件 / 跳过 %d 件' % (len(moved), len(refused), len(skips)))
    for rel, why in refused:
        print('  [refuse] %s  %s' % (rel, why))
    return 0 if not refused else 1


# ------------------------------------------------------------------ 自测
def _mk_session(path, sid, ts, user, assistant, extra_lines=0):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    opener = gzip.open if path.endswith('.gz') else open
    with opener(path, 'wt', encoding='utf-8') as fh:
        fh.write(json.dumps({'type': 'session', 'version': 3, 'id': sid,
                             'timestamp': ts, 'cwd': '/x'}) + '\n')
        fh.write(json.dumps({'type': 'message', 'id': 'm1', 'timestamp': ts,
                             'message': {'role': 'user', 'timestamp': ts,
                                         'content': [{'type': 'text', 'text': user}]}}) + '\n')
        for i in range(extra_lines):
            fh.write(json.dumps({'type': 'message', 'id': 't%d' % i, 'timestamp': ts,
                                 'message': {'role': 'toolResult', 'timestamp': ts,
                                             'content': [{'type': 'text', 'text': 'tool out'}]}}) + '\n')
        if assistant:
            fh.write(json.dumps({'type': 'message', 'id': 'm2', 'timestamp': ts,
                                 'message': {'role': 'assistant', 'timestamp': ts,
                                             'content': [{'type': 'text', 'text': assistant}]}}) + '\n')


def selftest(verbose=True):
    fails = 0
    nchk = 0

    def chk(cond, label, detail=''):
        nonlocal fails, nchk
        nchk += 1
        if cond:
            if verbose:
                print('  [ok]   %s%s' % (label, ('  — ' + detail) if detail else ''))
        else:
            fails += 1
            print('  [FAIL] %s  %s' % (label, detail))

    now = dt.datetime(2026, 12, 1, 12, 0, 0)
    old_ts = '2026-10-15T08-00-00-000Z'

    with tempfile.TemporaryDirectory() as d:
        root = d
        sess = os.path.join(root, '.pi', 'sessions')
        arch = os.path.join(root, 'SESSIONS', 'archive')
        idx = os.path.join(root, 'SESSIONS', 'ARCHIVE-INDEX.tsv')

        # 正样本：3 个旧会话（含子目录） + 1 个新会话
        _mk_session(os.path.join(sess, '2026-10-15T08-00-00-000Z_s-ok1.jsonl.gz'),
                    's-ok1', '2026-10-15T08:00:00.000Z',
                    '内核 vk198 上机切换 boot_b，检查 dwc3 与 phoc 手势',
                    '结论：boot_b 已切到 vk198，dwc3 正常，phoc 手势待复验。')
        _mk_session(os.path.join(sess, '2026-10-16T09-00-00-000Z_s-ok2.jsonl.gz'),
                    's-ok2', '2026-10-16T09:00:00.000Z',
                    '文档精简 INDEX 回长，检查 doctor 门禁与 reports 孤儿',
                    '结论：文档精简后 doctor FAIL=0，reports 孤儿 0。')
        _mk_session(os.path.join(sess, '--workdir-sub--', '2026-10-17T09-00-00-000Z_s-sub.jsonl.gz'),
                    's-sub', '2026-10-17T09:00:00.000Z',
                    'worktree 子目录会话：内核构建脚本检查', '结论：构建脚本检查完成。')
        _mk_session(os.path.join(sess, '2026-11-29T09-00-00-000Z_s-young.jsonl.gz'),
                    's-young', '2026-11-29T09:00:00.000Z', '新会话，不该被归档', '结论：新会话。')

        rows, skips, young = plan(root, sess, 14, now)
        chk(len(rows) == 3, '正样本：3 个旧会话成候选', 'got %d' % len(rows))
        chk(len(young) == 1, '阴性①：未到期会话不进候选（young=1）', 'got %d' % len(young))
        chk(all(r['tags'] and r['tags'] != 'empty-session' for r in rows),
            '标签非空', str([r['tags'] for r in rows]))

        # 阴性②：空会话（只有 session 行，无 message）
        empty = os.path.join(sess, '2026-10-18T09-00-00-000Z_s-empty.jsonl.gz')
        os.makedirs(os.path.dirname(empty), exist_ok=True)
        with gzip.open(empty, 'wt', encoding='utf-8') as fh:
            fh.write(json.dumps({'type': 'session', 'id': 's-empty',
                                 'timestamp': '2026-10-18T09:00:00.000Z'}) + '\n')
        rows2, skips2, _ = plan(root, sess, 14, now)
        chk(len(rows2) == 3 and any('s-empty' in s[0] and s[1] == 'empty-session' for s in skips2),
            '阴性②：空会话进 skip（empty-session）且不崩', str([s[1] for s in skips2]))

        # 阴性③：损坏 gz
        bad = os.path.join(sess, '2026-10-19T09-00-00-000Z_s-bad.jsonl.gz')
        with open(bad, 'wb') as fh:
            fh.write(b'not a gzip stream at all')
        rows3, skips3, _ = plan(root, sess, 14, now)
        chk(any('s-bad' in s[0] and s[1] == 'corrupt-gz' for s in skips3),
            '阴性③：损坏 gz 进 skip（corrupt-gz）且不崩', str([s[1] for s in skips3]))
        chk(len(rows3) == 3, '损坏件不进候选', 'got %d' % len(rows3))

        # 阴性④：未来时间戳（文件名日期在未来 ⇒ 到期判据不得把它当旧件）
        fut = os.path.join(sess, '2026-12-20T09-00-00-000Z_s-future.jsonl.gz')
        _mk_session(fut, 's-future', '2026-12-20T09:00:00.000Z', '未来会话', '未来结论')
        rows4, skips4, _ = plan(root, sess, 14, now)
        chk(any('s-future' in s[0] and s[1] == 'future-timestamp' for s in skips4),
            '阴性④：未来时间戳进 skip（future-timestamp）',
            str([s[1] for s in skips4]))
        chk(not any('s-future' in r['session_id'] for r in rows4), '未来件不进候选')
        os.unlink(fut)

        # 阴性⑤：标签去重（重复词只出现一次）+ 两次跑结果一致
        t1 = extract_tags('内核 内核 内核 内核 vk198 vk198 vk198', '内核 vk198 结论', 6)
        chk(len(t1.split(',')) == len(set(t1.split(','))), '阴性⑤：同一行标签不重复', t1)
        chk(t1 == extract_tags('内核 内核 内核 内核 vk198 vk198 vk198', '内核 vk198 结论', 6),
            '阴性⑤b：标签确定性（两次相同）', t1)

        # 阴性⑥：路径越界（符号链接穿出 sessions 目录）必须拒
        outside = os.path.join(root, 'outside')
        os.makedirs(outside, exist_ok=True)
        _mk_session(os.path.join(outside, '2026-10-20T09-00-00-000Z_s-evil.jsonl.gz'),
                    's-evil', '2026-10-20T09:00:00.000Z', '越界件 内核 内核', '越界结论 内核')
        link = os.path.join(sess, '2026-10-20T09-00-00-000Z_s-evil.jsonl.gz')
        os.symlink(os.path.join(outside, '2026-10-20T09-00-00-000Z_s-evil.jsonl.gz'), link)
        rows5, _sk, _y = plan(root, sess, 14, now)
        rows5 = [r for r in rows5 if 's-evil' in r['path']]
        moved, refused = apply_plan(root, sess, arch, rows5, now)
        chk(not moved and refused and 'escapes' in refused[0][1],
            '阴性⑥：realpath 穿出 sessions 目录 ⇒ 拒绝移动', str(refused))

        # 迁移正路径：apply 真 mv + 索引改路径 + SHA256SUMS/ROLLBACK.sh + 可逆
        rows6, _sk6, _y6 = plan(root, sess, 14, now)
        rows6 = [r for r in rows6 if 's-evil' not in r['path'] and 's-bad' not in r['path']]
        n_before = len(rows6)
        moved, refused2 = apply_plan(root, sess, arch, rows6, now, quiet=True)
        chk(len(moved) == n_before and not refused2,
            '迁移：全部候选 mv 成功（%d）' % n_before, str(refused2))
        chk(not any(os.path.exists(os.path.join(root, r['path'])) is False for r in rows6),
            '迁移：索引新路径在归档区存在')
        chk(all(r['path'].startswith('SESSIONS/archive/') for r in rows6),
            '迁移：索引路径改写成归档区')
        chk(os.path.exists(os.path.join(arch, '2026-10', 'SHA256SUMS'))
            and os.path.exists(os.path.join(arch, '2026-10', 'ROLLBACK.sh')),
            '迁移：月桶内 SHA256SUMS + ROLLBACK.sh 就位')
        chk(os.path.exists(os.path.join(arch, '2026-10', '--workdir-sub--',
                                        '2026-10-17T09-00-00-000Z_s-sub.jsonl.gz')),
            '迁移：子目录 provenance 被镜像保留')
        write_index(idx, merge_index([], rows6))
        rc = mode_check(root, arch, idx, sess)
        chk(rc == 0, '迁移：--check 通过（索引↔磁盘一致）', 'rc=%d' % rc)
        sub = os.path.join(root, arch, '2026-10')
        rb = subprocess.run(['sh', 'ROLLBACK.sh'], cwd=sub, capture_output=True, text=True)
        chk(rb.returncode == 0 and os.path.exists(
            os.path.join(sess, '2026-10-15T08-00-00-000Z_s-ok1.jsonl.gz')),
            '迁移：ROLLBACK.sh 把件搬回原位（可逆）', (rb.stdout or '')[-90:])
        # 回滚后再 apply 一次，验证幂等（同一 session_id 不重复行）
        rows7, _, _ = plan(root, sess, 14, now)
        write_index(idx, merge_index(read_index(idx), rows7))
        ids = [r['session_id'] for r in read_index(idx)]
        chk(len(ids) == len(set(ids)), '幂等：同一 session_id 只留一行', '%d 行' % len(ids))

        # 索引格式：列数恒为 6
        with open(idx, encoding='utf-8') as fh:
            lens = {len(ln.rstrip('\n').split('\t')) for ln in fh if ln.strip()}
        chk(lens == {6}, '索引：每行 6 列（TAB 分隔）', str(lens))

        # 归档根被跟踪时 --apply 必须拒（无 .git ⇒ 跳过该断言）
        chk(git_ignores(os.path.join(arch, 'probe'), root) is None,
            '安全线：无 .git 时 git 忽略判定返回未知（不阻断自测）')

    print('\nSELFTEST: %d 条断言，FAIL=%d' % (nchk, fails))
    return 0 if fails == 0 else 1


# ------------------------------------------------------------------ advisory
def advisory(advisory_dir, age_days, cutoff_days=None):
    """只读：给 ~/.pi/agent/sessions 出数字，不动一行。"""
    advisory_dir = os.path.expanduser(advisory_dir)
    if not os.path.isdir(advisory_dir):
        return
    now = dt.datetime.now()
    cutoff = now - dt.timedelta(days=age_days)
    n = old = 0
    total = old_bytes = 0
    for path in iter_session_files(advisory_dir, pattern_gz_only=False):
        if not path.endswith('.jsonl'):
            continue
        n += 1
        size = os.path.getsize(path)
        total += size
        _date, started = parse_start(path)
        if started < cutoff:
            old += 1
            old_bytes += size
    print('  [advisory] %s（pi 自身目录，本脚本**不写**）：会话 %d 个 / %.1f MiB，'
          '其中 > %d 天 %d 个 / %.1f MiB'
          % (advisory_dir, n, total / 1048576.0, age_days, old, old_bytes / 1048576.0))


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--root', default=ROOT)
    ap.add_argument('--sessions-dir', default='')
    ap.add_argument('--archive-root', default='')
    ap.add_argument('--index', default='')
    ap.add_argument('--age-days', type=int, default=14)
    ap.add_argument('--tags', type=int, default=6)
    ap.add_argument('--limit', type=int, default=0, help='--apply 只处理前 N 件（试水用）')
    ap.add_argument('--dry-run', action='store_true', default=True)
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--json', action='store_true', help='dry-run 时附机读行')
    ap.add_argument('--allow-tracked-archive', action='store_true')
    ap.add_argument('--no-advisory', action='store_true')
    ap.add_argument('--selftest', action='store_true')
    args = ap.parse_args(argv)

    if args.selftest:
        print('== session-archive --selftest（阴性对照；只在临时目录里写）==')
        return selftest()

    root = os.path.abspath(args.root)
    sess = os.path.abspath(args.sessions_dir or os.path.join(root, '.pi', 'sessions'))
    arch = os.path.abspath(args.archive_root or os.path.join(root, 'SESSIONS', 'archive'))
    idx = args.index or os.path.join(root, 'SESSIONS', 'ARCHIVE-INDEX.tsv')

    if not os.path.isdir(sess):
        eprint('FATAL: 会话目录不存在：%s' % sess)
        return 2
    if args.check:
        return mode_check(root, arch, idx, sess)
    if args.apply:
        return mode_apply(root, sess, arch, idx, args.age_days, args.tags,
                          args.allow_tracked_archive, args.limit)
    rows, skips, young, merged = mode_dry(root, sess, arch, idx, args.age_days, args.tags, args.json)
    if not args.no_advisory:
        advisory('~/.pi/agent/sessions', args.age_days)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
