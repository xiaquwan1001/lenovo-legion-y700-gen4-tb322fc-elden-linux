#!/usr/bin/env python3
"""pitfalls-index.py — 由 `PITFALLS/sessions/*.md` 的条目定义重建 `PITFALLS/README.md` 索引表。

2026-12-09 立（手工维护面审计 `~/.pi/agent/reports/manual-upkeep-2026-12-09/y700.md` F7）：
45 天里索引表被手改 349 次，每加一条都要「跨 419 文件 grep 求最大号 + 往 513 行表里插对位置」。
本脚本只认磁盘上的定义：条目行按定义重算（连续序号 + 标题 + 链接），**人工列原样搬回**。

用法：
  scripts/pitfalls-index.py --check    # 只比对（0 写风险）：漂移/缺失/多余/悬空链接 ⇒ rc=1，打印前 10 条
  scripts/pitfalls-index.py --stdout   # 把生成的索引表打到标准输出（不落盘）
  scripts/pitfalls-index.py --write    # 重建 README 的索引表（表外文字一字不动）

定义识别（历史体例多，按优先级取，同一号只留优先级最高的一条）：
  1. 标题里有 `#NNN`        —— `## #323 …`、`# #753 …`、`# PITFALLS #394 — …`（反引号里的 `#NNN`
                                是**引用**；`（#343）` 这类括注也当引用，doctor §8d 同口径）
  2. 标题以 `NNN ·` 开头    —— `# 157 · UEFI：…`、`# #552 · …`
  3. `## 中文序号、标题`    —— 早期体例：号取自**文件名前缀**（`10-桌面Phosh.md` ⇒ #10）
  4. `NNN. **标题**`        —— 早期专题聚合文件（`06-脚本工具.md` 一类）里的内嵌条目

行的语义（沿用现场表头 `| # | 主题 | 正文 |`）：
  列1 = 连续序号（重排后即行号）；列2 = 标题（1/2 类带 `**#NNN**`，3/4 类不带）；
  列3 = `[NNN](sessions/<文件>)`。标题里的 `|` 转义成 `\\|`，整行宽度按 §8c 的 800 B 门上界截断。

人工列白名单（**原样搬回，不丢信息、不重新生成**）：
  - 行尾 `<!-- … created=/last=/archived= … -->` 注释（都是人手记的日期）；
  - 链接指向 `sessions/` 之外的索引行（`../reports/…`，正文在专题报告而不是 sessions）；
  - 磁盘上已无定义、但带上述任一标记的孤儿行（整行逐字保留在原位置，生成器不重算）。

退出码：0 = 一致 / 已写；1 = 漂移（--check）；2 = 环境错（sessions 目录缺失等）。
"""
import argparse
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SESSIONS = os.path.join(ROOT, 'PITFALLS', 'sessions')
README = os.path.join(ROOT, 'PITFALLS', 'README.md')

MAXROW = 800          # §8c 索引行宽度门（s07-08-docs.py）
MAXDIFF = 10          # --check 打印的差异条数
HEADER = ['| # | 主题 | 正文 |', '| --- | --- | --- |']

CN_DIGIT = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5,
            '六': 6, '七': 7, '八': 8, '九': 9}
CN_RE = re.compile(r'^#{1,4}\s*§?([一二三四五六七八九十]+)[、\s]')
SEQ_RE = re.compile(r'^#{1,4}\s*§?\s*(\d{1,3})\s*(?:·|—|–|-|：|:)\s*(.*)$')
TAIL_RE = re.compile(r'(<!--.*?-->\s*)$')
LINK_RE = re.compile(r'\[([^\]]*)\]\(([^)]*)\)')
PAREN_REF_RE = re.compile(r'（#[^）]*）|\(#[^)]*\)')
# 标题里的号必须是**标题开头那个**（`## #323 …`、`# #753 …`、`# PITFALLS #394 — …`）；
# 标题中段出现的 `#NNN` 是引用（`# 「六、脚本/工具」抽出：#574（原 …）`），不是定义。
HASH_RE = re.compile(r'^#{1,4}\s+(?:PITFALLS\s+)?#(\d{1,3})\b')


def cn2int(s):
    """一..九十九 ⇒ 1..99（早期体例的章节/条目号）。"""
    if s == '十':
        return 10
    if '十' in s:
        hi, _, lo = s.partition('十')
        return (CN_DIGIT.get(hi, 1) if hi else 1) * 10 + (CN_DIGIT.get(lo, 0) if lo else 0)
    return CN_DIGIT.get(s, 0)


def clean_title(t):
    """去掉体例噪音：行尾 `**`、开头的分隔符、行尾带年份的括号注记、多余空白。"""
    t = t.strip()
    t = re.sub(r'^\**\s*', '', t)
    t = re.sub(r'\*\*$', '', t)
    t = re.sub(r'^[·—–\-：:\s]+', '', t)
    t = re.sub(r'（(?:[^（）]*?)20\d\d-\d\d-\d\d[^（）]*）\s*$', '', t)
    t = re.sub(r'\s+', ' ', t)
    return t.strip()


def blank(s, pattern):
    """把噪音按**等长**空白替换：这样在遮蔽副本上取到的偏移可直接用于原文取标题。"""
    return re.sub(pattern, lambda m: '_' * len(m.group(0)), s)


def strip_code(s):
    """行内反引号里的 `#NNN` 是**引用**不是定义（doctor §8d 的两条去噪规则之一）。"""
    return blank(s, r'`[^`]*`')


def parse_definitions():
    """返回 {号: {'rank','file','title','kind'}}，rank 小者优先（1 最高）。"""
    if not os.path.isdir(SESSIONS):
        sys.stderr.write('pitfalls-index: 缺 %s\n' % os.path.relpath(SESSIONS, ROOT))
        sys.exit(2)
    found = {}

    def offer(num, rank, path, title, kind):
        if not num or not title:
            return
        cur = found.get(num)
        if cur is None or rank < cur['rank']:
            found[num] = {'rank': rank, 'file': path, 'title': title, 'kind': kind}

    for path in sorted(glob.glob(os.path.join(SESSIONS, '*.md'))):
        base = os.path.basename(path)
        if base == 'README.md':
            continue
        m = re.match(r'^(\d+)-', base)
        prefix = int(m.group(1)) if m else 0
        rel = 'sessions/' + base
        txt = open(path, encoding='utf-8', errors='replace').read()
        headings = [ln for ln in txt.split('\n') if ln.startswith('#')]
        for i, ln in enumerate(headings):
            s = strip_code(ln)
            m = HASH_RE.match(blank(s, PAREN_REF_RE.pattern))
            if m:
                offer(int(m.group(1)), 1, rel, clean_title(ln[m.end():]), 'hash')
                continue
            m = SEQ_RE.match(s)
            if m:
                offer(int(m.group(1)), 2, rel, clean_title(ln[m.start(2):]), 'dot')
                continue
            if i:                      # 3 类只认文件首个标题（其余是正文小节目录）
                continue
            m = CN_RE.match(s)
            if m and prefix and cn2int(m.group(1)) == prefix:
                offer(prefix, 3, rel, clean_title(ln[m.end():]), 'cn')
    return found


def escape_pipes(s):
    return s.replace('|', '\\|')


def render_row(serial, num, d, tail=''):
    title = escape_pipes(d['title'])
    marker = '**#%d** ' % num if d['kind'] in ('hash', 'dot') else ''
    label = '%02d' % num if d['kind'] == 'cn' else str(num)
    head = '| %s | %s' % (('%02d' % serial) if d['kind'] == 'cn' else serial, marker)
    link = '[%s](%s)' % (label, d['file'])
    t = ' '.join(x for x in (tail,) if x)
    budget = MAXROW - len((head + ' | ' + link + ' |' + (' ' + t if t else '')).encode())
    tb = title.encode()
    if len(tb) > budget:
        cut = tb[:max(budget - 3, 0)]
        while cut and (cut[-1] & 0xC0) == 0x80:      # 不切断 UTF-8 序列
            cut = cut[:-1]
        title = cut.decode('utf-8', 'replace') + '…'
    row = head + title + ' | ' + link + ' |'
    if t:
        row += ' ' + t
    return row


def row_key(line):
    """索引行的条目号：`**#NNN**` 优先，否则链接标签的数字；拿不到 ⇒ None（表头等）。"""
    m = re.search(r'\*\*#(\d{1,3})', line)
    if m:
        return int(m.group(1))
    links = LINK_RE.findall(line)
    if links and links[-1][0].isdigit():
        return int(links[-1][0])
    return None


def is_manual(line):
    """人工列白名单：带尾注（created=/last=/archived=）或链接指向 sessions/ 之外。"""
    if re.search(r'<!--.*?-->', line):
        return True
    links = LINK_RE.findall(line)
    return bool(links) and not links[-1][1].startswith('sessions/')


def scan_readme(text):
    """返回 (表头之前 + 表头两行 的原文, [(kind, line)])。

    表里可能夹着手写的 `>` 说明行与空行（README 第 132–135 行就是），所以不按「连续表格行」切：
    逐行判 —— 表格行进行列表，空行丢掉（手写残留），其余行原样留在原位（`static`）。
    """
    lines = text.split('\n')
    try:
        start = lines.index(HEADER[0])
    except ValueError:
        return text, []
    head = lines[:start + 2]
    items = []
    for ln in lines[start + 2:]:
        if ln.startswith('|') and ln.strip() != HEADER[1]:
            items.append(('row', ln))
        elif ln.strip() == '':
            continue
        else:
            items.append(('static', ln))
    return '\n'.join(head) + '\n', items


def build_table():
    """返回 (表格项, 统计, 丢弃行)。

    顺序 = 现场行的相对顺序（人工行不重算，`static` 行原地不动），磁盘上新出现的号按号升序追加在末尾。
    """
    defs = parse_definitions()
    text = open(README, encoding='utf-8', errors='replace').read() if os.path.isfile(README) else ''
    _, items = scan_readme(text)
    rows = [ln for kind, ln in items if kind == 'row']
    stats = {'new': 0, 'manual': 0, 'unmanaged': 0}
    plan, seen, dropped = [], set(), []
    for kind, ln in items:
        if kind == 'static':
            plan.append(('static', ln))
            continue
        num = row_key(ln)
        if num is None:
            plan.append(('keep', ln))    # 无号行（链接标签写成文件名等）：原样保留
            stats['unmanaged'] += 1
            continue
        if num in defs:
            plan.append(('gen', num))
            seen.add(num)
            continue
        # 磁盘上找不到定义（`NNN. **` 内嵌体例、改号残迹、正文在专题报告……）：整行保留，
        # 只在 --check 里计一类「未受管」，绝不在重建时删掉别人的行。
        plan.append(('keep', ln))
        stats['manual' if is_manual(ln) else 'unmanaged'] += 1
        seen.add(num)
    for num in sorted(set(defs) - seen):
        plan.append(('gen', num))
        stats['new'] += 1
    old_by_num = {}
    for ln in rows:
        num = row_key(ln)
        if num is not None:
            old_by_num.setdefault(num, ln)
    out, serial = [], 0
    for kind, val in plan:
        if kind == 'static':
            out.append((kind, val))
            continue
        serial += 1
        if kind == 'keep':
            # 人工行内容逐字保留，只重写首列序号（序号 = 行号，避免删号后留下空洞）
            out.append((kind, re.sub(r'^\| \d+ \|', '| %d |' % serial, val, count=1)))
            continue
        tail = ''
        old = old_by_num.get(val, '')
        if is_manual(old):
            m = TAIL_RE.search(old)
            tail = m.group(1).strip() if m else ''
        out.append((kind, render_row(serial, val, defs[val], tail)))
    return out, stats, dropped


def classify(old, new):
    """单行差异归类：序号 / 标题 / 链接。"""
    def parts(ln):
        cells = ln.split(' | ')
        return (cells[0], ' | '.join(cells[1:-1]), cells[-1])
    o, n = parts(old), parts(new)
    tags = []
    if o[0] != n[0]:
        tags.append('序号')
    if o[1] != n[1]:
        tags.append('标题')
    if o[2] != n[2]:
        tags.append('链接')
    return '+'.join(tags) or '格式'


def diff_report(items):
    text = open(README, encoding='utf-8', errors='replace').read()
    _, cur_items = scan_readme(text)
    cur_rows = [ln for kind, ln in cur_items if kind == 'row']
    gen = {row_key(ln): ln for kind, ln in items if kind != 'static'}
    cur = {row_key(ln): ln for ln in cur_rows}
    diffs = []
    for num in sorted(set(gen) | set(cur), key=lambda n: (n is None, n if n is not None else 0)):
        g, c = gen.get(num), cur.get(num)
        if g == c:
            continue
        if g is None:
            diffs.append(('多余', num, c, ''))
        elif c is None:
            diffs.append(('缺失', num, '', g))
        else:
            diffs.append((classify(c, g), num, c, g))
    for _, ln in items:
        for _, path in LINK_RE.findall(ln):
            if path.startswith('sessions/') and \
                    not os.path.isfile(os.path.join(ROOT, 'PITFALLS', path)):
                diffs.append(('悬空链接', row_key(ln), path, ''))
    return diffs


def main():
    ap = argparse.ArgumentParser(description='重建 PITFALLS/README.md 索引表')
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument('--check', action='store_true', help='只比对，不一致 rc=1')
    g.add_argument('--stdout', action='store_true', help='打印索引表，不落盘')
    g.add_argument('--write', action='store_true', help='重建 README 索引表')
    a = ap.parse_args()

    out, stats, dropped = build_table()
    if a.stdout:
        print('\n'.join(ln for _, ln in out))
        return 0
    if a.write:
        before, _ = scan_readme(open(README, encoding='utf-8', errors='replace').read())
        body = '\n'.join(ln for _, ln in out)
        open(README, 'w', encoding='utf-8').write(before + body + '\n')
        print('pitfalls-index: 已重建 %d 行（新增 %d / 人工列保留 %d / 未受管行保留 %d）'
              % (sum(1 for k, _ in out if k != 'static'), stats['new'],
                 stats['manual'], stats['unmanaged']))
        return 0

    diffs = diff_report(out)
    if not diffs:
        print('pitfalls-index: OK（%d 行与 PITFALLS/sessions/ 一致）' % len(out))
        return 0
    kinds = {}
    for k, _, _, _ in diffs:
        kinds[k] = kinds.get(k, 0) + 1
    print('pitfalls-index: 索引表与磁盘不一致 —— %d 条差异（%d 行）%s；前 %d 条：'
          % (len(diffs), len(out),
             '（' + ' / '.join('%s %d' % kv for kv in sorted(kinds.items())) + '）',
             min(MAXDIFF, len(diffs))))
    for k, num, cur, new in diffs[:MAXDIFF]:
        print('  [%s] #%s' % (k, num))
        if cur:
            print('        现: %s' % cur[:150])
        if new:
            print('        新: %s' % new[:150])
    return 1


if __name__ == '__main__':
    sys.exit(main())
