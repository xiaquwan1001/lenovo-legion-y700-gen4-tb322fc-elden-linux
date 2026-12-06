#!/usr/bin/env python3
"""D10.md 轮次读数下沉（第四十轮 lane b）：只搬不删，多重集回找。

规则：
- 表格行（`| ` 开头、且不是表头/分隔行）保留**最后 6 行**，更早的逐字搬进归档件，原处留一行指针。
- 指定前缀的早期 ★注（一轮一次性读数，2026-11-30 → 2026-12-03 段）逐条搬走，各留一行指针。
- 口径/规则型注（机器人评审常设项、常查清单、PITFALLS #817 口径、历史清账、已发/待投递）**不搬**。

用法：python3 checks/sink_d10.py            # 执行
      python3 checks/sink_d10.py --dry-run  # 只打印计划
"""
import hashlib
import os
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..', '..'))
D10 = os.environ.get('D10_PATH') or os.path.join(REPO, 'TASKS/dim/D10.md')
BASE = os.environ.get('BASE_PATH') or os.path.join(REPO, '.pi/plans/2026-12-07-第四十轮/baseline/D10.md')
SINK = os.environ.get('SINK_PATH') or os.path.join(REPO, 'TASKS/sessions/2026-12-07-D10轮次读数下沉.md')
SINK_REL = 'TASKS/sessions/2026-12-07-D10轮次读数下沉.md'
POINTER = '⟪已下沉：`%s`' % SINK_REL

# 早期一次性轮次读数注（前缀唯一匹配）
NOTE_PREFIXES = [
    '- **★2026-11-30 o 轮',
    '- **★2026-11-30 p 轮',
    '- **2026-12-01 只读巡检**',
    '- **★2026-12-02 q 轮',
    '- **★2026-12-03 b 轮三条',
    '- **★2026-12-03 b 轮（父代理派 lane',
    '- **★2026-12-03 机器人评审全扫',
]

KEEP_TABLE_ROWS = 6


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def is_table_row(line):
    return line.startswith('| ') and not line.startswith('| # ') \
        and not line.startswith('| 日期窗口') and not line.startswith('|-')


def main(argv):
    dry = '--dry-run' in argv
    lines = open(D10, encoding='utf-8').read().split('\n')
    base_sha = sha256(BASE)

    sec = next(i for i, l in enumerate(lines) if l.startswith('## 复扫轮次读数'))
    rows = [i for i, l in enumerate(lines) if i > sec and is_table_row(l)]
    sunk_rows = rows[:-KEEP_TABLE_ROWS] if len(rows) > KEEP_TABLE_ROWS else []
    sunk_notes = []
    for pre in NOTE_PREFIXES:
        hit = [i for i, l in enumerate(lines) if l.startswith(pre)]
        if len(hit) != 1:
            print('ABORT: 前缀命中 %d 次：%s' % (len(hit), pre), file=sys.stderr)
            return 1
        sunk_notes.append(hit[0])

    if not sunk_rows and not sunk_notes:
        print('无内容可搬')
        return 1

    print('table rows 共 %d，保留最后 %d，搬走 %d（行号 %d–%d）'
          % (len(rows), KEEP_TABLE_ROWS, len(sunk_rows),
             sunk_rows[0] + 1, sunk_rows[-1] + 1))
    print('notes 搬走 %d 条（行号 %s）'
          % (len(sunk_notes), ','.join(str(i + 1) for i in sunk_notes)))
    if dry:
        return 0

    remove = set(sunk_rows) | set(sunk_notes)
    out = []
    archive = []
    mode = None
    for i, l in enumerate(lines):
        if i in remove:
            if mode != 'table' and i in sunk_rows:
                mode = 'table'
                out.append('| %s（2026-11-26 → 2026-12-04 早期轮次读数逐字）⟫ | — | — |'
                           % POINTER)
                archive.append('## 早期轮次读数表行（逐字，%d 行）\n' % len(sunk_rows))
            if mode != 'note' and i in sunk_notes:
                mode = 'note'
                archive.append('\n## 早期一次性 ★注（逐字，%d 条）\n' % len(sunk_notes))
            archive.append(l)
            if i in sunk_notes:
                out.append('- %s（本条 ★注逐字）⟫' % POINTER)
            continue
        mode = None
        out.append(l)

    head = [
        '# D10 轮次读数下沉（2026-12-07，第四十轮 lane b）',
        '',
        '> **来源**：`TASKS/dim/D10.md`（= `TASKS/README.md` §4 维度 D10）的早期「复扫轮次读数」表行与早期一次性 ★注。',
        '> **搬走区间**（原文行号，1-indexed，搬走前现态）：表行第 %d–%d 行（%d 行）；★注第 %s 行（%d 条）。'
        % (sunk_rows[0] + 1, sunk_rows[-1] + 1, len(sunk_rows),
           '、'.join(str(i + 1) for i in sunk_notes), len(sunk_notes)),
        '> 搬走处已留一行指针 `⟪已下沉：…⟫`；`D10` 现台账保留最后 %d 行表行与全部口径/规则型注。'
        % KEEP_TABLE_ROWS,
        '>',
        '> **基线 sha256**：`%s`（= `.pi/plans/2026-12-07-第四十轮/baseline/D10.md`）。' % base_sha,
        '>',
        '> **逐字证明**：搬迁用 `python3 .pi/plans/2026-12-07-第四十轮/checks/sink_d10.py` 按行切片，无编辑/重排；',
        '> 搬完校验 = `.pi/plans/2026-12-07-第四十轮/checks/lines_kept.py`（「基线每一行都能在 新 D10.md ∪ 本件 里按出现次数找回」，丢一行即 rc=1）。',
        '>',
        '> **回滚命令**：`cp .pi/plans/2026-12-07-第四十轮/baseline/D10.md TASKS/dim/D10.md`（回滚后本件可删）。',
        '',
        '---',
        '',
    ]
    tmp = SINK + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        f.write('\n'.join(head) + '\n'.join(archive).rstrip('\n') + '\n')
    os.replace(tmp, SINK)
    tmp = D10 + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out))
    os.replace(tmp, D10)
    print('已写 %s（%d B）与 %s' % (SINK, os.path.getsize(SINK), D10))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
