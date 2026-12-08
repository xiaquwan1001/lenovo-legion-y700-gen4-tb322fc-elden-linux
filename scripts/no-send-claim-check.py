#!/usr/bin/env python3
"""no-send-claim-check.py — 「自称零外发 ⇒ 正文不得有实发痕迹」的唯一判据。

立此件的由来（2026-12-08 仓库重整，reports/reorg-gates-20261208.md §1.2 ⑩）：
  `.pi/AGENT-OPS.md` §7 外发闸的**事后**判据（事前是 `42-send-preflight.sh`）。此前 10+ 个派发轮
  各写一份同样的 grep（`grep -rl '零外发' .pi/plans/*/gate.sh .pi/plans/*/gates/_common.sh`），
  `scripts/` 内**没有**对应实现；轮次一归档，判据就消失。本件实现一次，门 = `scripts/doctor/60-no-send-claim.sh`。

判据（机械，无启发式）：
  * 声明：文件某行含 `零外发` 或 `未外发`。
  * 痕迹（实发证据族，取 spec 四条 + 前几轮 gate 里同族的 `已 push`/`已评论`）：
      `Result: 250`（SMTP 接收回执）/ `已发送` / `已 push` / `已评论` /
      `SEND.sh --send` / `gh issue comment --` / `git send-email`
  * 有声明且出现**未被否定**的痕迹 ⇒ rc=1，逐条打印「文件:行 + 命中词 + 该行原文」。
  * 否定消解：命令名常被引用于否定句（第二十九轮报告原文「**零外发**：未跑 `SEND.sh --send/--yes`」），
    故命中前 16 字符内出现 `未跑`/`未调用`/`未执行`/`未使用`/`未推`/`未回`/`没有`/`不外发` 之一
    时**不算**痕迹（提到命令名 ≠ 真发过）。`Result: 250` / `已发送` 这类「已发生」断言天然不会被
    否定词命中，因此这条消解只对命令名有效，不构成凑绿通道。
  * 无声明 ⇒ 不适用，rc=0（判据只管「自称零外发」的自述）。
  * 否定消解的**后缀**形态（2026-12-08 第六十三轮实测假红）：中文里否定词常跟在命令名后面
    （「`git send-email` 未跑」「`SEND.sh --send` 没调用」），原先只看命中前 16 字符 ⇒ 这类句子被误判。
    现按「命令名后 24 字符内出现 未/没/无 + 跑|调|执行|用|推|发|回」同样消解。
  * **生成件不适用**（同轮第二条假红）：`reports/README.md`、`scripts/README.md`、`HISTORY/days/*.md`
    这类由生成器产出的索引会同时包含「零外发」与历史条目里的「已发送」——它不是任何一轮的
    「本轮无外发」声明。这类路径默认跳过（`--include-generated` 可强制检查）。

用法：
  scripts/no-send-claim-check.py --file reports/d10-monitor-r47-20261207.md
  scripts/no-send-claim-check.py --file a.md --file b.md        # 可多次；任一违约即 rc=1
  scripts/no-send-claim-check.py --selftest                     # 5 正 5 负
退出码：0 = 无矛盾；1 = 声明与痕迹并存（或文件读不到）；2 = 用法错。
"""
import argparse
import os
import re
import sys
import tempfile

CLAIMS = ('零外发', '未外发')
TRACES = ('Result: 250', '已发送', '已 push', '已评论',
          'SEND.sh --send', 'gh issue comment --', 'git send-email')
NEGATIONS = ('未跑', '未调用', '未执行', '未使用', '未推', '未回', '没有', '不外发')
NEG_WINDOW = 16          # 命中前多少个字符内出现否定词才算「被否定」
NEG_AFTER_RE = re.compile(r'[^\n]{0,24}(?:未|没|没有|无)\s*(?:跑|调|调用|执行|使用|推|发|回)')
# 生成器产出的索引/日文件：不是「本轮无外发」的自述，判据不适用
GENERATED = ('reports/README.md', 'scripts/README.md', 'INDEX.md')
GENERATED_PREFIX = ('HISTORY/days/',)
# 长期台账/清单：一行一条目的历史表，「某日零外发」与同行/别行的「Result: 250」属于**不同条目**，
# 不是同一件事的自述（2026-12-08 第六十三轮实测假红：TASKS/HUMAN.md 的 H1 行）
# `TASKS/UPSTREAM.md`（2026-12-08 批次 4 lane E，用户授权）= 逐行台账（每行自带日期/轮次），
# 文档级「零外发」在它身上不可判（行 93/165 是各轮真历史条目，行 159 是同日另一条投递）；
# 既有先例 = HUMAN/README/NEXT。文档级真假仍逐条由人核（同轮已把 UPSTREAM l.158 的假「零外发」标作废）。
LEDGER_DOCS = ('TASKS/HUMAN.md', 'TASKS/README.md', 'TASKS/NEXT.md', 'TASKS/UPSTREAM.md')

EXCERPT = 96             # 证据行截断长度（doctor 输出要能一行读完）


class Fatal(Exception):
    """用法/环境错 ⇒ rc=2。"""


def scan(text):
    """→ (claims, traces)：claims = [(行号, 行原文)]，traces = [(行号, 命中词, 行原文)]。"""
    claims, traces = [], []
    for ln, line in enumerate(text.splitlines(), 1):
        if any(c in line for c in CLAIMS):
            claims.append((ln, line))
        for tok in TRACES:
            start = 0
            while True:
                i = line.find(tok, start)
                if i < 0:
                    break
                start = i + len(tok)
                if any(n in line[max(0, i - NEG_WINDOW):i] for n in NEGATIONS):
                    continue
                if NEG_AFTER_RE.search(line[i + len(tok):]):
                    continue
                traces.append((ln, tok, line))
    return claims, traces


def excerpt(line):
    s = ' '.join(line.split())
    return s if len(s) <= EXCERPT else s[:EXCERPT] + '…'


def is_generated(path):
    """→ True = 判据不适用（生成件索引 / 长期台账）。"""
    norm = path.replace(os.sep, '/')
    if any(norm.endswith(d) for d in LEDGER_DOCS):
        return True
    return (norm in GENERATED or os.path.basename(norm) in [g.split('/')[-1] for g in GENERATED]
            or any('/' + p in norm or norm.startswith(p) for p in GENERATED_PREFIX))


def check_file(path, include_generated=False):
    """→ (rc, 输出行)。文件读不到 ⇒ Fatal（判据未核 ≠ 绿）。"""
    if not include_generated and is_generated(path):
        return 0, ['  [ok]   %s 是生成件/长期台账（索引、日文件、HUMAN 表）⇒ 判据不适用' % path]
    try:
        with open(path, encoding='utf-8', errors='replace') as fh:
            text = fh.read()
    except OSError as e:
        raise Fatal('读不到 %s：%s' % (path, e))
    claims, traces = scan(text)
    if not claims:
        return 0, ['  [ok]   %s 无「零外发/未外发」声明（判据不适用）' % path]
    lines = ['  [ok]   %s 声明「%s」%d 处（第 %s 行）'
             % (path, '/'.join(CLAIMS), len(claims), ','.join(str(ln) for ln, _ in claims))]
    if not traces:
        lines.append('  [ok]   %s 正文无实发痕迹（%d 类痕迹 0 命中）' % (path, len(TRACES)))
        return 0, lines
    for ln, tok, raw in traces:
        lines.append('  [FAIL] %s:%d 实发痕迹「%s」：%s' % (path, ln, tok, excerpt(raw)))
    lines.append('  [FAIL] %s 自称「%s」但正文有 %d 处实发痕迹 ⇒ 自述与证据矛盾'
                 % (path, '/'.join(CLAIMS), len(traces)))
    return 1, lines


def selftest():
    """夹具自测：5 正 5 负，含「否定句引用命令名不算痕迹」与「无声明不适用」。"""
    tmpd = tempfile.mkdtemp(prefix='no-send-claim-selftest.')
    tally = {'ok': 0, 'fail': 0}

    def chk(name, got, want):
        if got == want:
            tally['ok'] += 1
            print('ok(S): %s（%s）' % (name, got))
        else:
            tally['fail'] += 1
            print('FAIL(S): %s 期望 %s，现查 %s' % (name, want, got))

    def run(name, text):
        path = os.path.join(tmpd, name)
        with open(path, 'w', encoding='utf-8') as fh:
            fh.write(text)
        return check_file(path)[0]

    # ---- 正样本（应判绿） ----
    chk('正① 声明零外发 + 正文干净', run('c1.md', '# 报告\n\n**零外发**：未联网、未发信。\n'), 0)
    chk('正② 声明零外发 + 否定句引用 `SEND.sh --send`（第二十九轮原文）',
        run('c2.md', '**零外发**：未跑 `SEND.sh --send/--yes`、未调 `send-approval.sh`。\n'), 0)
    chk('正③ 无声明但正文有实发痕迹（判据不适用）',
        run('c3.md', '回帖 `gh issue comment --` 已执行；`Result: 250`。\n'), 0)
    chk('正④ `未外发` 声明 + 只提邮件主题（无痕迹词）', run('c4.md', '本窗口未外发任何补丁。\n'), 0)
    chk('正⑤ 声明 + `git send-email` 只在否定句里（未使用 … git send-email）',
        run('c5.md', '零外发：未使用 git send-email，未执行 gh issue comment --。\n'), 0)

    # ---- 负样本（应判红） ----
    chk('负① 声明 + `Result: 250`', run('d1.md', '零外发。\n\n收件回执 `Result: 250`。\n'), 1)
    chk('负② 声明 + `已发送`', run('d2.md', '未外发。\n第三节：已发送 3 封。\n'), 1)
    chk('负③ 声明 + `SEND.sh --send`（无否定词）',
        run('d3.md', '零外发。\nbash SEND.sh --send patches/upstream/x\n'), 1)
    chk('负④ 声明 + `gh issue comment --`', run('d4.md', '零外发。\ngh issue comment --body ok\n'), 1)
    chk('负⑤ 声明 + `git send-email`（无否定词）', run('d5.md', '本报告零外发。\n用 git send-email 投了两封。\n'), 1)

    # ---- 2026-12-08 新增：后缀否定 + 生成件 ----
    chk('正⑥ 声明 + 命令名后置否定（`git send-email` 未跑）',
        run('c6.md', '状态：零外发（`git send-email` 未跑；`send-approval.sh --request` 未调用）。\n'), 0)
    chk('负⑥ 声明 + 命令名后**无**否定（git send-email 跑过）',
        run('d6.md', '零外发。\ngit send-email 跑过三封。\n'), 1)
    gen = os.path.join(tmpd, 'reports', 'README.md')
    os.makedirs(os.path.dirname(gen), exist_ok=True)
    with open(gen, 'w', encoding='utf-8') as fh:
        fh.write('# 索引\n\n- 某轮「零外发」\n- 另一份：**已发送** 3 封\n')
    chk('正⑦ 生成件索引（声明与历史痕迹并存）⇒ 不适用', check_file(gen)[0], 0)
    led = os.path.join(tmpd, 'TASKS', 'HUMAN.md')
    os.makedirs(os.path.dirname(led), exist_ok=True)
    with open(led, 'w', encoding='utf-8') as fh:
        fh.write('| H1 | 放行投递 ~~⇒ 已发~~ | ... 本日零外发 ... `Result: 250` |\n')
    chk('正⑧ 长期台账（同行含「本日零外发」与历史 `Result: 250`）⇒ 不适用', check_file(led)[0], 0)
    chk('负⑦ 同一生成件加 --include-generated ⇒ 仍判红（证明跳过不是瞎绿）',
        check_file(gen, include_generated=True)[0], 1)

    # ---- 用法/环境 ----
    try:
        check_file('/nonexistent/no-send-claim.md')
        chk('环境① 文件不存在 ⇒ Fatal', 'no-error', 'Fatal')
    except Fatal:
        chk('环境① 文件不存在 ⇒ Fatal', 'Fatal', 'Fatal')

    total = tally['ok'] + tally['fail']
    print('== no-send-claim-check selftest %d/%d PASS ==' % (tally['ok'], total))
    return 0 if tally['fail'] == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(
        prog='no-send-claim-check.py',
        description='文件自称「零外发/未外发」时，正文不得出现实发痕迹。')
    ap.add_argument('--file', action='append', default=[], metavar='FILE',
                    help='被检文件（可重复；任一违约即 rc=1）')
    ap.add_argument('--selftest', action='store_true', help='夹具自测（7 正 6 负）')
    ap.add_argument('--include-generated', action='store_true',
                    help='不跳过生成件（默认跳过 reports/README.md 等索引）')
    args = ap.parse_args(argv)

    if args.selftest:
        return selftest()
    if not args.file:
        ap.error('缺 --file FILE（可多次；或用 --selftest）')

    rc_all = 0
    n_claims = 0
    for path in args.file:
        try:
            rc, lines = check_file(path, include_generated=args.include_generated)
        except Fatal as e:
            sys.stderr.write('no-send-claim-check: 判据未核（rc=2）：%s\n' % e)
            return 2
        if rc:
            rc_all = 1
        if any('声明「' in ln for ln in lines):
            n_claims += 1
        for ln in lines:
            print(ln)
    print('rc=%d（%d 文件：%d 件带声明）' % (rc_all, len(args.file), n_claims))
    return rc_all


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Fatal as exc:
        sys.stderr.write('no-send-claim-check: 判据未核（rc=2）：%s\n' % exc)
        sys.exit(2)
