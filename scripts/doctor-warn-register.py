#!/usr/bin/env python3
"""doctor-warn-register.py — check-doctor 的 **WARN 登记台账**处理器（2026-12-12 立）。

为什么有它（用户指令「拆门禁耦合，扁平化管理；几个 warn 也要拆」）
------------------------------------------------------------------
到 2026-12-12，全量 `check-doctor` 的 20 条 WARN 里 13 条是「已登记豁免」、5 条是「诚实未核/SKIP」、
2 条是状态性 —— 但**每个门的写法都不一样**：有的在门里写死白名单（§62 的 `WL`）、有的靠门内注释
（§42 的「设计上默认 SKIP」）、有的靠人记住到期日（§43 台账）。于是：
  · 豁免逻辑散在 10+ 个门里 ⇒ 要改一条口径得读 10 个文件（耦合）；
  · 人肉豁免没有到期机制 ⇒ 事故后补的白名单永远留在那里（腐烂）；
  · 新出现的真 WARN 和旧豁免长得一样 ⇒ 读者无法分辨（判别力下降）。

本表把这三件事收成**一处台账 + 一处调度器代码**：
  · `versions/doctor-warn-register.tsv` = 唯一登记面（section / pattern / class / reason / reexpire / owner）；
  · 本脚本 = 唯一匹配实现（读台账，把命中且**未过期**的 `[warn]` 行改写成 `[ok]` 计数行）；
  · 过期 ⇒ 自动退回 `[warn]` 并点名到期日（不静默、不腐烂）；
  · 台账格式坏（列数 / class 非法 / 日期非法 / reason 空 / section 不在 ALL）⇒ `[FAIL]`（台账坏了就是判据失效）。

用法（被 `scripts/check-doctor.sh` 调用，也可单跑复核）
  doctor-warn-register.py --section 62-tree-lease.sh < 段输出            # 降级 → stdout
  doctor-warn-register.py --validate --known "<check-doctor 的 ALL 串>"   # 台账自校验
  doctor-warn-register.py --selftest                                     # 三态反作弊（临时夹具，不碰真表）

台账列（TAB 分隔，6 列，`#` 开头为注释）
  section   子门文件名（如 `62-tree-lease.sh`）；`*` = 任意段（只用于墙钟一类跨段项）
  pattern   匹配子串（warn 行包含它即命中；必须是**稳定**片段，不要写易变的数字/路径）
  class     exempt（已审查豁免）| pending（等外部条件）| skip（预算/树不在机的诚实跳过）
            | state（设备/环境现态）| perf（墙钟抖动）
  reexpire  到期日 YYYY-MM-DD（**必填**；到期后该行自动退回 warn）
  owner     复核责任面（`父会话` / `r90-laneG1` / 门名 …）
  reason    人读理由 + 复核查法（不得为空）

退出码：0 正常；2 参数/台账格式错。
"""
import argparse
import datetime
import os
import re
import sys
import tempfile

CLASSES = {'exempt', 'pending', 'skip', 'state', 'perf'}
COLS = ['section', 'pattern', 'class', 'reexpire', 'owner', 'reason']
DATE_RE = re.compile(r'^\d{4}-\d{2}-\d{2}$')


def today_iso():
    ov = os.environ.get('WARNREG_TODAY')
    if ov:
        return ov
    return datetime.date.today().isoformat()


def parse_register(text):
    """→ (rows, errors)。rows = list[dict]；errors = list[str]（格式坏就直接 FAIL）。"""
    rows, errors = [], []
    for i, ln in enumerate(text.split('\n'), 1):
        if not ln.strip() or ln.lstrip().startswith('#'):
            continue
        parts = ln.split('\t')
        if len(parts) < 6:
            errors.append('第 %d 行列数 %d < 6（%s）' % (i, len(parts), ln[:80]))
            continue
        rec = dict(zip(COLS, [p.strip() for p in parts[:5]] + ['\t'.join(parts[5:]).strip()]))
        if rec['class'] not in CLASSES:
            errors.append('第 %d 行 class=%r 非法（允许 %s）' % (i, rec['class'], '/'.join(sorted(CLASSES))))
        if not DATE_RE.match(rec['reexpire']):
            errors.append('第 %d 行 reexpire=%r 不是 YYYY-MM-DD' % (i, rec['reexpire']))
        if not rec['reason']:
            errors.append('第 %d 行 reason 为空（豁免必须写理由）' % i)
        if not rec['pattern']:
            errors.append('第 %d 行 pattern 为空' % i)
        rec['_line'] = i
        rows.append(rec)
    return rows, errors


def downgrade(text, rows, section, today, hits_file=None):
    """把命中且未过期的 `[warn]` 行改写成 `[ok]` 计数行；返回 (out_text, stats)。"""
    out, hit, expired = [], [], []
    for ln in text.split('\n'):
        if ln.startswith('  [warn] '):
            for r in rows:
                if r['section'] not in ('*', section):
                    continue
                if r['pattern'] not in ln:
                    continue
                if r['reexpire'] < today:
                    if ln.rstrip() not in out:
                        out.append(ln + ' —— **登记已过期（%s，到期 %s）须复核**：`versions/doctor-warn-register.tsv` 第 %d 行'
                                   % (r['class'], r['reexpire'], r['_line']))
                        expired.append(r)
                    break
                out.append('  [ok]   ' + ln[len('  [warn] '):] +
                           ' —— 已登记豁免（class=%s，到期 %s，%s；台账第 %d 行）'
                           % (r['class'], r['reexpire'], r['owner'], r['_line']))
                hit.append(r)
                if hits_file:
                    with open(hits_file, 'a', encoding='utf-8') as fh:
                        fh.write('%d\n' % r['_line'])
                break
            else:
                out.append(ln)
        else:
            out.append(ln)
    return '\n'.join(out), {'hit': hit, 'expired': expired}


def selftest():
    """三态反作弊：未登记 ⇒ 仍 warn；已登记未过期 ⇒ ok；已登记已过期 ⇒ 退回 warn 并点名。"""
    fails = []

    def want(cond, msg):
        if not cond:
            fails.append(msg)

    reg = ('# 测试台账\n'
           '99-fake.sh\t已登记未过期\tstate\t2099-12-31\tst\t理由A\n'
           '99-fake.sh\t已登记已过期\texempt\t2000-01-01\tst\t理由B\n')
    rows, errs = parse_register(reg)
    want(not errs, 'fixture 应无格式错：%s' % errs)
    text = ('== 99. 假门 ==\n'
            '  [warn] 已登记未过期 某条\n'
            '  [warn] 已登记已过期 某条\n'
            '  [warn] 没登记的新问题\n'
            '  [ok]   正常行\n')
    out, st = downgrade(text, rows, '99-fake.sh', '2026-12-12')
    lines = out.split('\n')
    want(lines[1].startswith('  [ok]   '), '未过期已登记行应降为 [ok]：%r' % lines[1])
    want('已登记豁免' in lines[1] and '2099-12-31' in lines[1], '降级行应带 class/到期：%r' % lines[1])
    want(lines[2].startswith('  [warn] ') and '登记已过期' in lines[2], '过期行应退回 warn 并点名：%r' % lines[2])
    want(lines[3].startswith('  [warn] '), '未登记行必须保持 warn：%r' % lines[3])
    want(len(st['hit']) == 1 and len(st['expired']) == 1, 'stats 计数应 hit=1 expired=1：%r' % st)
    # 坏台账三连
    for bad, why in [('a\tb\n', '列数不足'),
                     ('x.sh\tp\tbogus\t2099-01-01\tst\tr\n', 'class 非法'),
                     ('x.sh\tp\texempt\tnot-a-date\tst\tr\n', '日期非法'),
                     ('x.sh\tp\texempt\t2099-01-01\tst\t\n', 'reason 空')]:
        _r, _e = parse_register(bad)
        want(bool(_e), '%s 必须报格式错' % why)
    # 全局段 `*` 只对墙钟类；且不得跨 section 误吃
    rows2, _ = parse_register('*\t墙钟\tperf\t2099-01-01\tst\tr\n')
    out2, _ = downgrade('  [warn] 子门墙钟 1.0s > 预算\n', rows2, '62-tree-lease.sh', '2026-12-12')
    want(out2.startswith('  [ok]'), '`*` 段应能命中任意子门：%r' % out2[:40])
    if fails:
        print('SELFTEST FAIL:')
        for f in fails:
            print('  - ' + f)
        return 1
    print('SELFTEST OK（5 条断言：降级 / 过期退回 / 未登记保持 / 坏台账四连 / `*` 段）')
    return 0


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument('--register', default='versions/doctor-warn-register.tsv')
    ap.add_argument('--section')
    ap.add_argument('--validate', action='store_true')
    ap.add_argument('--known', default='')
    ap.add_argument('--selftest', action='store_true')
    ap.add_argument('--stdin-file')
    ap.add_argument('--summary', action='store_true')
    ap.add_argument('--hits')
    ap.add_argument('--require-full', action='store_true')
    a = ap.parse_args()

    if a.selftest:
        return selftest()

    if not os.path.isfile(a.register):
        if a.validate:
            print('  [FAIL] 缺 WARN 台账 %s（登记面缺失 ⇒ 豁免无处可查）' % a.register)
            return 2
        # 无台账：原样透传（不阻断门）
        sys.stdout.write(sys.stdin.read())
        return 0

    text = open(a.register, encoding='utf-8', errors='replace').read()
    rows, errors = parse_register(text)
    today = today_iso()

    if a.validate:
        known = set(a.known.split())
        if errors:
            for e in errors:
                print('  [FAIL] WARN 台账格式坏（%s）：%s' % (a.register, e))
            return 2
        if known:
            for r in rows:
                if r['section'] != '*' and r['section'] not in known:
                    print('  [FAIL] WARN 台账第 %d 行的 section=%s 不在子门清单（僵尸行：节已删/改名 ⇒ 该行永远匹配不到）'
                          % (r['_line'], r['section']))
                    return 2
        exp = [r for r in rows if r['reexpire'] < today]
        if exp:
            print('  [warn] WARN 台账有 %d 行已过期（运行时会自动退回 warn）：%s'
                  % (len(exp), ', '.join('第%d行(%s)' % (r['_line'], r['reexpire']) for r in exp)))
        print('  [ok]   WARN 台账格式合规（%d 行登记；class 分布 %s）'
              % (len(rows), '/'.join('%s=%d' % (c, sum(1 for r in rows if r['class'] == c))
                                     for c in sorted(CLASSES))))
        return 0

    if a.summary:
        # 反假绿：台账 16 行必须**真的命中**本轮 warn 行；大量未触发 = 台账腐化（状态早已消失却仍登记）。
        hits = set()
        if a.hits and os.path.isfile(a.hits):
            for x in open(a.hits, encoding='utf-8', errors='replace'):
                if x.strip():
                    try:
                        hits.add(int(x))
                    except ValueError:
                        pass
        reg_lines = [r['_line'] for r in rows if r['section'] != '*']   # `*` 段是条件性（墙钟只在超预算时出现），不计未触发
        miss = [i for i in reg_lines if i not in hits]
        if not reg_lines:
            print('  [ok]   WARN 台账本轮无登记行（warn 应全绿）')
        elif not a.require_full:
            # 局部运行（--domain/--only/--fast）：没跑到的门当然不会命中 ⇒ 不作腐化判据
            print('  [ok]   WARN 台账本轮命中 %d 行（局部运行，未触发行不作腐化判据）'
                  % len(hits & set(reg_lines)))
        elif len(miss) > len(reg_lines) / 2:
            print('  [warn] WARN 台账腐化：%d/%d 行本轮未触发（第 %s 行）—— 状态可能早已消失，复核后删行'
                  % (len(miss), len(reg_lines), ','.join(map(str, miss))))
        else:
            msg = '  [ok]   WARN 台账本轮命中 %d/%d 行' % (len(hits & set(reg_lines)), len(reg_lines))
            if miss:
                msg += '；未触发 = 第 %s 行（状态可能已消失，复核后删）' % ','.join(map(str, miss))
            print(msg)
        return 0

    if not a.section:
        print('用法错：需要 --section <子门文件名>（或 --validate / --selftest）', file=sys.stderr)
        return 2
    src = open(a.stdin_file, encoding='utf-8', errors='replace').read() if a.stdin_file else sys.stdin.read()
    out, _st = downgrade(src, rows, a.section, today, hits_file=os.environ.get('WARNREG_HITS'))
    sys.stdout.write(out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
