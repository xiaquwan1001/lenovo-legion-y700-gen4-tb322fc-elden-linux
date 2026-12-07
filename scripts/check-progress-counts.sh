#!/usr/bin/env bash
# check-progress-counts.sh — 从 TASKS/README.md §1/§2 的行内状态标记现算完成度
#
# 背景：TASKS §0 的 35/36、9/13 原先靠人手在注里推导（2026-11-02 那次复算写了 3.5 KB 推导过程），
# 数字一改就漂。本脚本把同一套口径机器化：**§1/§2 的行内标记 = 真值**，§0 只贴数字与公式。
#
# 口径（2026-11-02 定，INDEX/§0 同源）：
#   ✅ 完成 / 🟢 已结项（已规避·已出分·已随根因结项）/ 🎯 治本完成  ⇒ 计入「完成」
#   🟡 部分·进行中 / 🆕 取证已做未收口 / ⬜ 未开始                ⇒ 计入「未完成」
#   ❌ 取消 / ⛔ 搁置 ⇒ **不进分母**
#   合并行（如 `| ✅ G1-12…21 |`，状态写在第 1 列）按区间展开计 ID 数。
#
# 2026-12-08（需求期封账，`.pi/plans/2026-12-08-上游化范式迁移.md` §2）：G1/G2 已封账只读，
# 本脚本仍按行内标记现算，但 `--selftest` 断言的语义从「活动分母」改为「**封账快照**」。
#
# 用法：scripts/check-progress-counts.sh            # 人类可读
#       scripts/check-progress-counts.sh --tsv      # 机器可读（键<TAB>值）
#       scripts/check-progress-counts.sh --selftest  # 断言封账快照 36/38、10/13（漂了就 rc=1）
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
MODE=${1:-}
exec python3 - "$ROOT" "$MODE" <<'PY'
import re, sys
root, mode = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else '')
TASKS = root + '/TASKS/'

def load_doc(name):
    """§1 = TASKS/G1.md、§2/§3 = TASKS/G2.md（2026-11-26 拆分）；
    未迁移的树仍回退 TASKS/README.md，正则与口径完全不变。"""
    for p in (TASKS + name, TASKS + 'README.md'):
        try:
            return p, open(p, encoding='utf-8').read().split('\n')
        except OSError:
            continue
    return TASKS + name, []

def section(doc, lines, start, end=None):
    try:
        s = next(i for i, l in enumerate(lines) if l.startswith(start))
    except StopIteration:
        sys.exit('FAIL: %s 里找不到章节标题 %r（拆分后标题行必须逐字保留）' % (doc, start))
    if end is None:          # 章节在文件末尾（G1.md 只有 §1）
        return lines[s:]
    try:
        e = next(i for i, l in enumerate(lines) if l.startswith(end) and i > s)
    except StopIteration:
        sys.exit('FAIL: %s 里 %r 之后找不到 %r' % (doc, start, end))
    return lines[s:e]

EMOJI = ['✅', '🟢', '🎯', '🟡', '🆕', '⬜', '❌', '⛔']
COMPLETE = {'✅', '🟢', '🎯'}
OUT = {'❌', '⛔'}

def scan(sec, pat):
    """返回 {状态: ID 数}，忽略没有状态标记的行。"""
    tally, rows = {}, 0
    for ln in sec:
        if not re.match(pat, ln):
            continue
        cells = [c.strip() for c in ln.strip().strip('|').split('|')]
        first = cells[0]
        # 合并行：ID 区间写在第 1 列（G1-12…21），状态也在第 1 列
        m = re.search(r'([A-Z]+\d)-(\d+)\s*…\s*(\d+)', first)
        weight = int(m.group(3)) - int(m.group(2)) + 1 if m else 1
        st = next((e for e in EMOJI if e in (cells[2] if len(cells) > 2 else '')), None) \
             or next((e for e in EMOJI if e in first), None)
        if not st:
            continue
        rows += 1
        tally[st] = tally.get(st, 0) + weight
    return tally, rows

def ratio(tally, rows, label):
    total = sum(tally.values())
    out = sum(v for k, v in tally.items() if k in OUT)
    denom = total - out
    done = sum(v for k, v in tally.items() if k in COMPLETE)
    partial = denom - done
    return dict(label=label, total=total, cancelled=out, in_scope=denom,
                complete=done, partial=partial,
                detail=' '.join('%s%d' % (k, tally[k]) for k in EMOJI if k in tally))

d1, l1 = load_doc('G1.md')
d2, l2 = load_doc('G2.md')
g1 = ratio(*scan(section(d1, l1, '## 1. G1'), r'^\| ?\*{0,2}(G1-|[✅🟢🎯🟡🆕⬜❌⛔].*G1-)'), 'G1')
g2 = ratio(*scan(section(d2, l2, '## 2. G2', '## 3. '), r'^\| ?\*{0,2}C\d'), 'G2')

rows = [g1, g2]
if mode == '--tsv':
    for r in rows:
        for k, v in r.items():
            print('%s_%s\t%s' % (r['label'], k, v))
else:
    for r in rows:
        print('%-3s 完成 %2d / 在范围 %2d（ID 总数 %d，取消 %d；未完成 %d）  [%s]'
              % (r['label'], r['complete'], r['in_scope'], r['total'], r['cancelled'], r['partial'], r['detail']))

if mode == '--selftest':
    # 语义（2026-12-08 封账后）：断言的是**封账快照**（历史定格），不是「活动分母」。
    snap = (("G1", 36, 38), ("G2", 10, 13))
    bad = 0
    for r, (lb, c, d) in zip(rows, snap):
        if (r['complete'], r['in_scope']) != (c, d):
            print('[封账快照] FAIL: %s 现算 %d/%d ≠ 封账快照 %d/%d（G1.md/G2.md 只读封账，行内标记不应再变）'
                  % (lb, r['complete'], r['in_scope'], c, d), file=sys.stderr)
            bad += 1
    if not bad:
        print('[封账快照] G1 36/38、G2 10/13 未漂（需求期封账，2026-12-08 定格）')
    sys.exit(1 if bad else 0)
PY
