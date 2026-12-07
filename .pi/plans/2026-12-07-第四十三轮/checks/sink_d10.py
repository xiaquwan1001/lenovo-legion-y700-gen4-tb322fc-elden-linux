#!/usr/bin/env python3
"""D10.md 轮次读数下沉第 8 刀（第四十三轮 lane a）：只搬不删，多重集回找。

规则：
- 「## 复扫轮次读数」段内表格行（`| ` 开头、非表头/分隔行/已有指针行）保留**最后 4 行**，
  更早的逐字搬进归档件，原处就地替换为一行指针（表行形态 `| ⟪已下沉…⟫ | — | — |`）。
- 其它段落、口径/规则型 ★注一律不动。

用法：python3 sink_d10.py            # 执行
      python3 sink_d10.py --dry-run  # 只打印计划
"""
import hashlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
D10 = os.path.join(REPO, 'TASKS/dim/D10.md')
BASE = os.path.join(REPO, '.pi/plans/2026-12-07-第四十三轮/baseline/D10.md')
SINK = os.path.join(REPO, 'TASKS/sessions/2026-12-07-D10轮次读数下沉-b.md')
SINK_REL = 'TASKS/sessions/2026-12-07-D10轮次读数下沉-b.md'
POINTER_ROW = '| ⟪已下沉（第 8 刀）：`%s`（2026-12-04 c/d/e/f 轮 + 12-05 r36 读数逐字）⟫ | — | — |' % SINK_REL

KEEP_TABLE_ROWS = 4


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def is_table_row(line):
    return line.startswith('| ') and not line.startswith('| # ') \
        and not line.startswith('| 日期窗口') and not line.startswith('|-') \
        and '⟪已下沉' not in line


def main(argv):
    dry = '--dry-run' in argv
    lines = open(D10, encoding='utf-8').read().split('\n')
    base = open(BASE, encoding='utf-8').read().split('\n')
    if lines != base:
        print('REFUSE: 现 D10.md 与 baseline 不一致（先核实用户/其它轮是否有改动）', file=sys.stderr)
        return 2

    sec = next(i for i, l in enumerate(lines) if l.startswith('## 复扫轮次读数'))
    rows = [i for i, l in enumerate(lines) if i > sec and is_table_row(l)]
    sunk_idx = rows[:-KEEP_TABLE_ROWS] if len(rows) > KEEP_TABLE_ROWS else []
    if not sunk_idx:
        print('NO-OP: 少于 %d 行可保留，无可搬' % (KEEP_TABLE_ROWS + 1))
        return 0

    print('keep rows =', rows[-KEEP_TABLE_ROWS:])
    print('sink rows =', sunk_idx)
    sunk_lines = [lines[i] for i in sunk_idx]
    if dry:
        return 0

    header = [
        '# D10 轮次读数下沉（第 8 刀，2026-12-07 第四十三轮 lane a）',
        '',
        '> **来源**：`TASKS/dim/D10.md`「## 复扫轮次读数」表行的早期 5 行（2026-12-04 c/d/e/f 轮 + 2026-12-05 r36）。',
        '> **搬走规则**：表行保留最后 %d 行（r40–r43），更早的逐字搬入本件；原处就地替换为一行指针。' % KEEP_TABLE_ROWS,
        '> **基线 sha256**：`%s`（= `.pi/plans/2026-12-07-第四十三轮/baseline/D10.md`）。' % sha256(BASE),
        '> **逐字证明**：`python3 .pi/plans/2026-12-07-第四十三轮/checks/sink_d10.py` 按行切片，无编辑/重排；',
        '> 校验 = `python3 .pi/plans/2026-12-07-第四十三轮/checks/lines_kept.py <baseline> TASKS/dim/D10.md 本件`（丢一行即 rc=1）。',
        '> **回滚**：`cp .pi/plans/2026-12-07-第四十三轮/baseline/D10.md TASKS/dim/D10.md`（回滚后本件可删）。',
        '',
        '---',
        '## 早期轮次读数表行（逐字，%d 行）' % len(sunk_lines),
        '',
        '| 日期窗口（UTC） | 判定词 | 全账 |',
        '|---|---|---|',
    ]
    with open(SINK, 'w', encoding='utf-8') as f:
        f.write('\n'.join(header + sunk_lines) + '\n')

    # 就地替换：第一个被搬行换指针，其余删除（倒序处理）
    drop = sorted(sunk_idx, reverse=True)
    first = drop[-1]
    for i in drop:
        del lines[i]
    lines.insert(first, POINTER_ROW)

    with open(D10, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines))
    print('WROTE %s (%d rows)' % (SINK_REL, len(sunk_lines)))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
