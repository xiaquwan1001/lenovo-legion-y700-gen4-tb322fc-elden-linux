#!/usr/bin/env python3
"""44-payload-kconfig.py — check-doctor §44：payload 拷进树的 `.c` 必须有人编译它（T101 固化成机器判据）。

立此节的原因（2026-12-03，T101「LTS 7.2.15 起机后整机无 card0」）：
  LTS 7.2.15 重放的 payload 把 `drivers/gpu/drm/panel/panel-novatek-nt36536.c` 拷进了树，
  但同目录 `Kconfig`/`Makefile` 没登记、`debian/config/arm64/config.elden` 也没开 ⇒
  **这个驱动从未被编译**。故障形态是静默的三层：文件不进编译图 ⇒ **不会报任何编译错误**；
  运行期面板 bridge 恒 `-ENODEV` ⇒ `drivers/gpu/drm/msm/dsi/dsi.c: dsi_dev_probe()` 走它自己
  「DSI 端口没接就不算失败」的分支（`return 0` 且不调 `component_add`）⇒ DPU 主控
  `master has incomplete components` ⇒ 整机没有 `card0`。**花了两轮上机才定位**（第一轮怀疑 PHY/DP，
  是错的）。本门把这条判据钉成 host-only、零 ssh、~0.15 s 的机器检查，任何 payload 重放之后都跑得到。
  检测器本体 = `scripts/payload-kconfig-coverage.py`；事故全链与修法 = `TASKS/next/T101.md`
  （「T101 定因」一节）；本门的口径与假红边界 = `archive/20261219-reports-old/t101-payload-kconfig-gate-20261203.md`。

判据（A 全静态，不需要设备）：
  A1 检测器在且自测过：`scripts/payload-kconfig-coverage.py` 存在且 `--selftest` rc=0
     （被委托件自己的反作弊 = 6 条：抓到未登记 .c / 已登记不报 / 注释行不算登记 / baseline 缺理由必拒 …）
  A2 真实树判据（主判据）：对 `build/replay-20261129/pristine-7.2.15` 跑
     `--check <tree> --base v7.2.15-base` ⇒ rc=0 为绿；**rc=1 逐条 FAIL 并列出文件名**；
     树不在机 ⇒ `[warn] SKIP 树不在机（不判 PASS）`，rc=0（诚实口径同 §36/§43）；
     rc=2（用法/base ref 坏）⇒ FAIL —— 取不到判据不等于无事。
     ★只查「相对 base 新增」的 .c：整树扫描会在上游 `#include` 型 .c（amd dml 那类）上假红，
       所以 `--base` 是本门的口径而不是可选项（缺 base ref 直接 FAIL，不许悄悄降级成整树扫描）。
  A3 门已接线：`scripts/check-doctor.sh` 的 ALL 含本文件（门写了没人跑 = 没有门），与 §43 A1 同口径。
  A4 版本身份钉点（判别力证明）：事故的负面对照提交 `cc189448e`（payload 拷入面板驱动、尚未登记）
     若仍在树里 ⇒ 跑 `--at cc189448e` **必须 rc=1 且输出含 `panel-novatek-nt36536.c`**。
     它变绿 = 检测器被改弱（或 base ref 漂了），比事故本身更糟 ⇒ FAIL；提交已不在树里 ⇒ `[warn] SKIP`
     （不判 FAIL：历史重写不是回归）。
  A5 报告在且被指向：`archive/20261219-reports-old/t101-payload-kconfig-gate-20261203.md` 存在，且 `TASKS/next/T101.md`
     里有含该文件名的指针行（判据不能只活在 reports/ 里成孤儿；§33 的语料含 TASKS 顶层，但本篇
     走的是任务正文指针，两头的查全各有其门）。

分档：需要 `git diff`/`git show` 扫 payload 树 ⇒ **只进 [全量]**（与 §43 同档次；实测单跑 ~0.15 s，
但它的成本随 payload 提交数增长，且读的是 `build/`（gitignored、可再生）里的树 —— 放 FAST 会让
「无树」的机器每天 fast 档多一条恒 SKIP 行，也会让 pre-commit 依赖一棵不在版本控制下的树。
FAST 总墙钟预算 6 s（现基线 3.7–3.8 s），实测读数写在本门 A3 的输出与上述报告里）。

反作弊（`--selftest`，`/tmp` 假 git 仓 + `check-doctor.sh` 副本，零写仓、不碰 build/）：15 条断言 ——
  ①基线干净 rc=0；②③新增未登记 .c ⇒ rc=1 且逐条点名；④**相对 base 就已存在**的未登记件不许被
  `--base` 抓到（口径边界：只查 payload 带入件）；⑤补上 Makefile 登记 ⇒ rc=0（红→绿两态都实测，
  证明不是恒红死门）；⑥树缺失：检测器 rc=2 而本门必须翻译成 SKIP(warn) 而不是 PASS；
  ⑦检测器桩件不存在 ⇒ FAIL 不静默（`python3 <不存在的件>` 退 **2**，与契约值 2 撞车 ⇒ 必须前置拦住）；⑧A2 rc=1 ⇒ 逐条 FAIL 且列出文件名；⑨A2 rc=0 ⇒ ok；
  ⑩A2 rc=2 ⇒ FAIL（取不到判据 ≠ 无事）；⑪A4 钉点被抓到 ⇒ ok；⑫A4 钉点变绿 ⇒ FAIL（检测器被改弱）；
  ⑬A4 提交不在 ⇒ warn SKIP；⑭A3 副本 ALL 不含本门 ⇒ FAIL；⑮A3 副本 FAST 含本门 ⇒ FAIL。
  门自己空转比没门更糟。

用法：
  scripts/doctor/44-payload-kconfig.py              # 人读（doctor 输出格式）
  scripts/doctor/44-payload-kconfig.py --selftest   # 只跑反作弊（不扫真树）
  scripts/doctor/44-payload-kconfig.py --no-selftest
环境变量：ROOT（仓库根，缺省 = 本文件上两级）；TREE（被检的 payload 树，自检用）。
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

ARGV = sys.argv[1:]
SELFDIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('ROOT') or os.path.abspath(os.path.join(SELFDIR, '..', '..'))
if '--root' in ARGV:
    ROOT = os.path.abspath(ARGV[ARGV.index('--root') + 1])
SELFTEST = '--selftest' in ARGV
NO_SELFTEST = '--no-selftest' in ARGV

GATE = '44-payload-kconfig.py'
DETECTOR = 'scripts/payload-kconfig-coverage.py'
CHECK_DOCTOR = 'scripts/check-doctor.sh'
REPORT = 'archive/20261219-reports-old/t101-payload-kconfig-gate-20261203.md'
TASK_DOC = 'TASKS/next/T101.md'

# 被检的 payload 树与钉死的 git 坐标（换 LTS 重放世代时改这两行，别改判据）
TREE_REL = 'build/replay-20261129/pristine-7.2.15'
BASE_REF = 'v7.2.15-base'
# 事故负面对照：这枚提交「拷进了 panel-novatek-nt36536.c 但没登记」⇒ 检测器必须抓到它
PIN_REF = 'cc189448e'
PIN_FILE = 'panel-novatek-nt36536.c'
GIT_TIMEOUT = 30       # 单次 git 只读查询上限（树在本地盘，正常 <1 s）


# ---------------------------------------------------------------- 输出/判定外壳
class Report:
    def __init__(self):
        self.lines = []
        self.fail = 0
        self.warn = 0

    def ok(self, msg):
        self.lines.append('  [ok]   %s' % msg)

    def bad(self, msg):
        self.fail += 1
        self.lines.append('  [FAIL] %s' % msg)

    def warnf(self, msg):
        self.warn += 1
        self.lines.append('  [warn] %s' % msg)

    def info(self, msg):
        self.lines.append('  [info] %s' % msg)

    def show(self):
        print('\n'.join(self.lines))


def read_repo(rel):
    """读仓内文件；带路径分隔符的相对路径按**当前 ROOT** 解析（自检会把 ROOT 换到 /tmp 造副本）。"""
    p = rel if os.path.isabs(rel) else os.path.join(ROOT, rel)
    if not os.path.isfile(p):
        return None
    with open(p, 'r', encoding='utf-8', errors='replace') as f:
        return f.read()


# ---------------------------------------------------------------- 被委托件调用
def detector_argv(*args):
    return [sys.executable, os.path.join(ROOT, DETECTOR)] + list(args)


def run_argv(argv, cwd=None):
    """跑一条命令 → (rc, 合并输出)。命令本身跑不起来 ⇒ rc=127 + 原因（不抛异常）。"""
    try:
        r = subprocess.run(argv, cwd=cwd, capture_output=True, text=True, timeout=GIT_TIMEOUT * 4)
        return r.returncode, (r.stdout or '') + (r.stderr or '')
    except Exception as e:                                    # noqa: BLE001 —— 缺 python/超时只影响"能不能查"
        return 127, '%s: %s' % (type(e).__name__, e)


def git_query(tree, *args):
    """树内只读 git 查询 → (rc, 首行)。rc!=0 = 对象/ref 不存在。"""
    try:
        r = subprocess.run(['git', '-C', tree] + list(args), capture_output=True, text=True,
                           timeout=GIT_TIMEOUT)
        return r.returncode, (r.stdout or '').strip().splitlines()[:1]
    except Exception:                                         # noqa: BLE001
        return 1, []


def ref_exists(tree, ref):
    return git_query(tree, 'rev-parse', '--verify', '--quiet', ref + '^{commit}')[0] == 0


def missing_lines(out):
    """检测器输出里的 `[FAIL] <relpath>` → [relpath]（FAIL 行格式由被委托件固定）。"""
    hits = []
    for ln in out.splitlines():
        m = re.match(r'\s*\[FAIL\]\s+(\S+\.c)\b', ln)
        if m:
            hits.append(m.group(1))
    return hits


# ---------------------------------------------------------------- A 静态判据
def check_detector(rep, detector=DETECTOR):
    """A1 检测器在且自测过。返回 True 才值得继续跑 A2/A4（否则两条都是空判）。"""
    path = os.path.join(ROOT, detector)
    if not os.path.isfile(path):
        rep.bad('缺检测器 %s（本门的判据本体，没有它整节都是空判）' % detector)
        return False
    rc, out = run_argv([sys.executable, path, '--selftest'])
    if rc != 0:
        tail = [l.strip() for l in out.splitlines() if 'FAIL' in l][:3]
        rep.bad('%s --selftest rc=%d（反作弊没全过，后面的真实树判据不可信）：%s'
                % (detector, rc, ' / '.join(tail) or out.strip()[:120]))
        return False
    n = len([l for l in out.splitlines() if l.strip().startswith('ok')])
    rep.ok('%s --selftest rc=0（反作弊 %d 条全过）' % (detector, n))
    return True


def detector_path_argv(detector):
    """被委托件的调用形式：仓内默认件走 ROOT 解析，自检桩直接用传入路径。

    先查文件在不在：`python3 <不存在的件>` 的退出码是 **2**，与被委托件的「用法/树坏」契约值撞上
    ⇒ 会被错翻成「base ref 坏」（2026-12-03 自检实测过）。调不起来必须走自己那条 FAIL。
    """
    path = detector if os.path.sep in detector else os.path.join(ROOT, detector)
    if not os.path.isfile(path):
        return None
    return [sys.executable, path]


def check_tree(rep, tree, base, detector=DETECTOR):
    """A2 主判据：真实 payload 树。返回 rc（None = 未出判定）供自检复用。"""
    if not os.path.isdir(tree):
        rep.warnf('SKIP 树不在机（不判 PASS）：%s —— payload 重放产物在 `build/`（gitignored、可再生），'
                  '本机没有这棵树时本判据未核；请在有树的机器上跑全量 doctor 补核'
                  % os.path.relpath(tree, ROOT))
        return None
    if not base:
        rep.bad('A2 缺 --base ref（%s）：只查「相对 base 新增」的 .c 是本门的口径 —— '
                '整树扫描会在上游 `#include` 型 .c（amd dml 那类）上假红，不许降级成整树扫描'
                % BASE_REF)
        return None
    argv = detector_path_argv(detector)
    if argv is None:
        rep.bad('检测器 %s 不可用（文件不存在）：本门跑不起来 ⇒ 不能当无事'
                % (detector if os.path.sep in detector else os.path.join(ROOT, detector)))
        return None
    rc, out = run_argv(argv + ['--check', tree, '--base', base])
    if rc == 0:
        rep.ok('%s（%s..HEAD 新增件）每个 .c 都有同目录 Makefile 的 .o 登记 ⇒ rc=0'
               % (os.path.relpath(tree, ROOT), base))
    elif rc == 1:
        hits = missing_lines(out)
        for rel in hits:
            rep.bad('%s 被 payload 拷进树却没人编译它：%s 里找不到同名 .o 登记'
                    '（补 Kconfig/Makefile 登记 + config.elden，或进 baseline 并写理由）'
                    % (rel, os.path.dirname(rel) + '/Makefile'))
        if not hits:
            rep.bad('检测器对 %s 判 rc=1 但输出里没有 `[FAIL] <路径>.c` 行（输出格式变了 = 本门抓不到东西）：%s'
                    % (os.path.relpath(tree, ROOT), out.strip()[:160]))
        rep.bad('共 %d 个 .c 永远不会被编译（T101 形态：编译期零报错、运行期 -ENODEV 静默断链）'
                % len(hits))
    elif rc == 2:
        rep.bad('检测器 rc=2（用法/树或 base ref 不可用）：取不到判据 ≠ 无事 —— %s'
                % (out.strip().splitlines()[-1] if out.strip() else '无输出'))
    else:
        rep.bad('检测器异常退出 rc=%d（不是 0/1/2 的契约值）：%s' % (rc, out.strip()[:160]))
    return rc


def check_wired(rep, gate=GATE, cd_rel=CHECK_DOCTOR):
    """A3 接线：ALL 含本文件；FAST 不含（需要扫 git 树，见头注「分档」）。

    `cd_rel` 只给自检桩用（/tmp 里的副本），真路径走仓库根的 scripts/check-doctor.sh。
    """
    cd = read_repo(cd_rel) or ''
    mall = re.search(r'^ALL="([^"]*)"', cd, re.M)
    mfast = re.search(r'^FAST="([^"]*)"', cd, re.M)
    all_set = mall.group(1).split() if mall else []
    fast_set = mfast.group(1).split() if mfast else []
    if not all_set:
        rep.bad('%s 里抓不到 ALL=（接线判据不能「抓不到就跳过」）' % CHECK_DOCTOR)
    elif gate not in all_set:
        rep.bad('%s 的 ALL 不含 %s（门写了没人跑 = 没有门；跑 scripts/check-doctor.sh --list 复查）'
                % (CHECK_DOCTOR, gate))
    elif gate in fast_set:
        rep.bad('%s 把 %s 放进了 FAST（本门要 git 扫 build/ 下的 payload 树，与 §43 同档次只进全量；'
                '移档请连同本文件头注「分档」一起改）' % (CHECK_DOCTOR, gate))
    else:
        rep.ok('%s 已接线：ALL 含 %s、FAST 不含（需要扫 payload 树 ⇒ 只进全量，口径同 §43）'
               % (CHECK_DOCTOR, gate))


# 2026-12-08 仓库重整 C4：T## 已封账正文下沉后，A5 的发现路径多一跳 —— T101.md 只留
# `> 正文逐字下沉：`<file>#<anchor>`` 指针，报告名在 sink 里。判据本体不变（读者必须能从任务
# 文件找到那张报告），只是允许经指针追一层；指针坏了（目标不存在/不含报告名）仍判 FAIL。
POINTER_RE = re.compile(r'正文逐字下沉：`([^`#]+)')


def check_doc_pointer(rep):
    """A5 报告在 + T101 正文（或它指向的下沉件）有指针（判据不能只活在 reports/ 里）。"""
    rb = read_repo(TASK_DOC) or ''
    name = os.path.basename(REPORT)
    if read_repo(REPORT) is None:
        rep.bad('缺口径报告 %s（检测器的假红边界与两态实测读数必须在报告里能读）' % REPORT)
    elif name in rb:
        rep.ok('报告在，且 %s 有指针' % TASK_DOC)
    else:
        m = POINTER_RE.search(rb)
        sink = read_repo(m.group(1)) if m else None
        if m and sink is not None and name in sink:
            rep.ok('报告在，且 %s 经下沉指针 `%s` 有指针' % (TASK_DOC, m.group(1)))
        else:
            rep.bad('%s 没有指向 %s（报告成孤儿：读任务的人不会知道有这道门）'
                    % (TASK_DOC, name))


def check_pin(rep, tree, base, pin=PIN_REF, want=PIN_FILE):
    """A4 版本身份钉点：事故那枚提交必须仍被抓到（证明门有判别力）。"""
    if not os.path.isdir(tree):
        rep.warnf('SKIP 钉点未核（树不在机，不判 PASS）：%s' % os.path.relpath(tree, ROOT))
        return
    if not ref_exists(tree, pin):
        rep.warnf('SKIP 钉点提交 %s 已不在 %s（历史重写/换世代 ⇒ 无法复现负面对照，不判 FAIL 也不判 PASS）'
                  % (pin, os.path.relpath(tree, ROOT)))
        return
    if not ref_exists(tree, base):
        rep.bad('钉点 %s 在树里但 base ref %s 取不到 ⇒ A2/A4 都无法判定（base 漂了 = 门失效）'
                % (pin, base))
        return
    rc, out = run_argv(detector_path_argv(DETECTOR) + ['--check', tree, '--base', base, '--at', pin])
    if rc == 1 and any(want in l for l in out.splitlines()):
        rep.ok('钉点复跑：--base %s --at %s ⇒ rc=1 且点名 %s（检测器判别力在）' % (base, pin, want))
    elif rc == 0:
        rep.bad('钉点变绿：--base %s --at %s 本该 rc=1 并点名 %s，现在 rc=0 —— '
                '要么检测器被改弱，要么 base ref 漂到钉点之后；两种都是门失效' % (base, pin, want))
    else:
        rep.bad('钉点复跑 rc=%d（期望 rc=1 + 输出含 %s）：%s'
                % (rc, want, out.strip()[:160]))


def check_all(rep):
    print('\n== 44. payload .c 编译登记门（T101：拷进树 ≠ 被编译；无登记 ⇒ 静默 -ENODEV） ==')
    tree = os.environ.get('TREE') or os.path.join(ROOT, TREE_REL)
    check_wired(rep)
    if not check_detector(rep):
        return
    check_tree(rep, tree, BASE_REF)
    check_pin(rep, tree, BASE_REF)
    check_doc_pointer(rep)


# ---------------------------------------------------------------- 反作弊自检（/tmp 假 git 仓）
def sh(cwd, *argv):
    r = subprocess.run(list(argv), cwd=cwd, capture_output=True, text=True, timeout=GIT_TIMEOUT)
    if r.returncode != 0:
        raise SystemExit('自检夹具命令失败 %s: %s' % (argv[0], (r.stderr or r.stdout).strip()[:200]))
    return r.stdout


def build_repo(dirpath):
    """假 payload 仓：c1=基线（含一个未登记 legacy.c，用于边界用例）；c2=payload 拷入 forgotten.c。

    `git` 的身份只在临时 HOME 里现造（不依赖调用者的全局 gitconfig，CI/干净机器上也能跑）。
    """
    env_home = os.path.join(dirpath, 'home')
    os.makedirs(env_home)
    os.environ['HOME'] = env_home
    repo = os.path.join(dirpath, 'tree')
    os.makedirs(os.path.join(repo, 'drivers', 'demo'))
    os.makedirs(os.path.join(repo, 'drivers', 'legacy'))
    sh(repo, 'git', 'init', '-q', '.').strip()
    sh(repo, 'git', 'config', 'user.email', 'selftest@invalid')
    sh(repo, 'git', 'config', 'user.name', 'selftest')
    # 基线目录 Makefile 登记 good.c；legacy.c 从基线起就未登记（A2 的 --base 口径不该抓它）
    with open(os.path.join(repo, 'drivers', 'demo', 'good.c'), 'w') as f:
        f.write('int good(void) { return 0; }\n')
    with open(os.path.join(repo, 'drivers', 'demo', 'Makefile'), 'w') as f:
        f.write('obj-$(CONFIG_DEMO) += good.o\n')
    with open(os.path.join(repo, 'drivers', 'legacy', 'legacy.c'), 'w') as f:
        f.write('int legacy(void) { return 0; }\n')
    with open(os.path.join(repo, 'drivers', 'legacy', 'Makefile'), 'w') as f:
        f.write('# 基线里就没登记（边界用例：--base 只查新增件）\n')
    sh(repo, 'git', 'add', '-A')
    sh(repo, 'git', 'commit', '-q', '-m', 'base: upstream-ish tree')
    sh(repo, 'git', 'tag', 'selftest-base')
    # payload：拷进一个未登记的 .c（T101 形态）
    with open(os.path.join(repo, 'drivers', 'demo', 'forgotten.c'), 'w') as f:
        f.write('int forgotten(void) { return 0; }\n')
    sh(repo, 'git', 'add', '-A')
    sh(repo, 'git', 'commit', '-q', '-m', 'payload: copy in drivers/demo/forgotten.c (no Makefile entry)')
    return repo


def register_fixture(repo):
    """「红→绿」那一半：补上 Makefile 登记（= T101 的实际修法）。"""
    p = os.path.join(repo, 'drivers', 'demo', 'Makefile')
    with open(p, 'a') as f:
        f.write('obj-$(CONFIG_FORGOTTEN) += forgotten.o\n')
    sh(repo, 'git', 'add', '-A')
    sh(repo, 'git', 'commit', '-q', '-m', 'fix: register forgotten.o (T101 修法)')


def selftest():
    print('\n== 44-selftest 反作弊（红/绿两态都实测 / 边界口径 / 树缺失不许当 PASS） ==')
    hits = 0
    total = 0
    tmp = tempfile.mkdtemp(prefix='doctor44-selftest.')
    saved_home = os.environ.get('HOME')
    try:
        repo = build_repo(tmp)

        def run(*args):
            return run_argv(detector_argv(*args), cwd=repo)

        def ck(label, cond, detail=''):
            nonlocal hits, total
            total += 1
            if cond:
                print('  SELFTEST ok   %s%s' % (label, ('：%s' % detail) if detail else ''))
                hits += 1
            else:
                print('  SELFTEST FAIL %s%s' % (label, (' ⇒ %s' % detail) if detail else ''))

        # ① 基线本身干净（新件都登记）⇒ rc=0
        rc, out = run('--check', repo, '--base', 'selftest-base', '--at', 'selftest-base')
        ck('好件（相对 base 无未登记新增）⇒ 检测器 rc=0', rc == 0, 'rc=%d' % rc)
        # ② payload 拷进未登记的 .c ⇒ rc=1 且点名
        rc, out = run('--check', repo, '--base', 'selftest-base')
        ck('新增未登记 .c ⇒ rc=1', rc == 1, 'rc=%d' % rc)
        ck('且逐条点名 forgotten.c', 'forgotten.c' in out and missing_lines(out) == ['drivers/demo/forgotten.c'],
           ' / '.join(missing_lines(out)) or out.strip()[:80])
        # ③ 口径边界：基线里就未登记的 legacy.c 不该被 --base 抓到（否则整树扫描式假红）
        ck('基线旧件 legacy.c 不在判据范围（只查新增）',
           'legacy.c' not in missing_lines(out) and '1 个 .c' in out,
           ' / '.join(missing_lines(out)) or out.strip()[:80])
        # ④ 补上 Makefile 登记 ⇒ 必须回绿（红→绿两态都实测）
        register_fixture(repo)
        rc, out = run('--check', repo, '--base', 'selftest-base')
        ck('补登记后 ⇒ rc=0（修法有效，不是恒红的死门）', rc == 0, 'rc=%d %s' % (rc, out.strip()[:80]))
    finally:
        if saved_home is not None:
            os.environ['HOME'] = saved_home

    # ⑯ A5 发现路径：正文指针 / 下沉指针 / 断链三态（2026-12-08 C4 后新增）
    global ROOT
    saved_root = ROOT
    a5 = os.path.join(tmp, 'a5')
    os.makedirs(os.path.join(a5, 'reports'), exist_ok=True)
    os.makedirs(os.path.join(a5, 'TASKS', 'next'), exist_ok=True)
    os.makedirs(os.path.join(a5, 'TASKS', 'sessions'), exist_ok=True)
    with open(os.path.join(a5, REPORT), 'w') as f:
        f.write('gate report\n')
    sink_rel = 'TASKS/sessions/sink.md'
    try:
        ROOT = a5
        with open(os.path.join(a5, TASK_DOC), 'w') as f:
            f.write('> 正文逐字下沉：`%s#x`（2026-12-08）\n' % sink_rel)
        with open(os.path.join(a5, sink_rel), 'w') as f:
            f.write('body 见 %s\n' % os.path.basename(REPORT))
        r = Report(); check_doc_pointer(r)
        ck('A5 经下沉指针找到报告 ⇒ ok（C4 后多一跳）', r.fail == 0, 'FAIL=%d' % r.fail)
        with open(os.path.join(a5, sink_rel), 'w') as f:
            f.write('body 没提报告名\n')
        r = Report(); check_doc_pointer(r)
        ck('A5 指针目标不含报告名 ⇒ FAIL（断链不放过）', r.fail == 1, 'FAIL=%d' % r.fail)
        with open(os.path.join(a5, TASK_DOC), 'w') as f:
            f.write('正文，无指针\n')
        r = Report(); check_doc_pointer(r)
        ck('A5 正文既无指针也无下沉 ⇒ FAIL', r.fail == 1, 'FAIL=%d' % r.fail)
    finally:
        ROOT = saved_root

    # ⑤ 树缺失：检测器 rc=2，而本门必须翻译成 SKIP(warn) —— 不许 PASS、也不许 FAIL
    rc2, _ = run_argv(detector_argv('--check', os.path.join(tmp, 'absent'), '--base', BASE_REF))
    rep = Report()
    check_tree(rep, os.path.join(tmp, 'absent'), BASE_REF)
    ck('树缺失：检测器 rc=2（契约值）', rc2 == 2, 'rc=%d' % rc2)
    ck('树缺失：本门 ⇒ 诚实 SKIP（warn、FAIL=0，不是 PASS）',
       rep.fail == 0 and rep.warn == 1 and any('SKIP 树不在机' in l for l in rep.lines),
       'FAIL=%d WARN=%d' % (rep.fail, rep.warn))

    # ⑥⑦⑧ A2 的三种 rc 翻译：1⇒逐条 FAIL 且点名 / 0⇒ok / 2⇒FAIL（取不到判据 ≠ 无事）
    rep = Report()
    check_tree(rep, repo, 'selftest-base',
               detector=os.path.join(tmp, 'absent-detector.py'))   # 桩件本身不存在 ⇒ 跑不起来
    ck('检测器跑不起来（桩件不存在）⇒ FAIL 而非静默', rep.fail == 1 and any('不可用' in l for l in rep.lines),
       'FAIL=%d %s' % (rep.fail, [l.strip() for l in rep.lines if '[FAIL]' in l][:1]))

    fake1 = os.path.join(tmp, 'always1.py')
    with open(fake1, 'w') as f:
        f.write('import sys\n'
                'print("== fake")\n'
                'print("  [FAIL] drivers/demo/forgotten.c  ← Makefile 里找不到同名 .o")\n'
                'sys.exit(1)\n')
    rep = Report()
    check_tree(rep, repo, 'selftest-base', detector=fake1)
    ck('A2 rc=1 ⇒ 本门逐条 FAIL 并列出文件名',
       rep.fail >= 1 and any('forgotten.c' in l for l in rep.lines if '[FAIL]' in l),
       'FAIL=%d' % rep.fail)

    fake0 = os.path.join(tmp, 'always0.py')
    with open(fake0, 'w') as f:
        f.write('import sys\nprint("结论：OK")\nsys.exit(0)\n')
    rep = Report()
    check_tree(rep, repo, 'selftest-base', detector=fake0)
    ck('A2 rc=0 ⇒ 本门判 ok（FAIL=0/WARN=0）', rep.fail == 0 and rep.warn == 0,
       'FAIL=%d WARN=%d' % (rep.fail, rep.warn))

    fake2 = os.path.join(tmp, 'always2.py')
    with open(fake2, 'w') as f:
        f.write('import sys\nprint("git diff 失败：bad revision", file=sys.stderr)\nsys.exit(2)\n')
    rep = Report()
    check_tree(rep, repo, 'selftest-base', detector=fake2)
    ck('A2 rc=2（base ref 坏）⇒ FAIL（不许当无事）', rep.fail == 1, 'FAIL=%d' % rep.fail)

    # ⑨⑩⑪ A4 钉点三态（在**未修**的快照 `payload-bad` 上跑，不依赖被检件的钉死常量）：
    #   红且点名 ⇒ ok（判别力在）；绿 ⇒ FAIL（检测器被改弱/base 漂了）；提交不在 ⇒ warn SKIP
    sh(repo, 'git', 'tag', 'payload-bad', 'HEAD~1')
    rep = Report()
    check_pin(rep, repo, 'selftest-base', pin='payload-bad', want='forgotten.c')
    ck('A4 钉点被抓到 ⇒ ok（判别力在）', rep.fail == 0 and any('判别力在' in l for l in rep.lines),
       'FAIL=%d %s' % (rep.fail, [l.strip() for l in rep.lines if '[FAIL]' in l][:1]))
    rep = Report()
    check_pin(rep, repo, 'selftest-base', pin='HEAD', want='nothing.c')
    ck('A4 钉点变绿（本该抓到却没抓到）⇒ FAIL', rep.fail == 1,
       'FAIL=%d %s' % (rep.fail, [l.strip() for l in rep.lines if '[FAIL]' in l][:1]))
    rep = Report()
    check_pin(rep, repo, 'selftest-base', pin='deadbeefdeadbeefdeadbeefdeadbeefdeadbeef')
    ck('A4 钉点提交不在树里 ⇒ WARN SKIP（不判 FAIL/PASS）',
       rep.fail == 0 and rep.warn == 1, 'FAIL=%d WARN=%d' % (rep.fail, rep.warn))

    # ⑭⑮ A3 接线判据的两个负向对照（从真 check-doctor.sh 造只含 ALL/FAST 两行的片段到 /tmp，不碰仓）：
    #    ALL 不含本门 ⇒ FAIL；FAST 含本门 ⇒ FAIL（移档必须连同头注一起改）
    cd_txt = read_repo(CHECK_DOCTOR) or ''
    m = re.search(r'^ALL="([^"]*)"', cd_txt, re.M)
    if not m:                                       # 真件结构变了：本用例不能本身绿着过去
        ck('A3 接线用例：抓不到 ALL=', False, CHECK_DOCTOR)
    else:
        for name, all_val, fast_extra, want_sub in (
                ('cd-no44', ' '.join(x for x in m.group(1).split() if x != GATE), '', '没有门'),
                ('cd-in-fast', m.group(1) + ' ' + GATE, ' ' + GATE, 'FAST')):
            frag = os.path.join(tmp, name + '.sh')
            with open(frag, 'w', encoding='utf-8') as f:
                f.write('ALL="%s"\nFAST="s07-08-docs.py%s"\n' % (all_val, fast_extra))
            rep = Report()
            check_wired(rep, cd_rel=frag)
            ck('A3 副本 %s ⇒ FAIL（%s）' % (name, '门写了没人跑' if name == 'cd-no44' else '扫树件不许进 pre-commit 档'),
               rep.fail == 1 and any(want_sub in l for l in rep.lines),
               'FAIL=%d %s' % (rep.fail, [l.strip() for l in rep.lines if '[FAIL]' in l][:1]))

    shutil.rmtree(tmp, ignore_errors=True)
    if hits != total:
        print('  SELFTEST FAIL %d/%d' % (hits, total))
        return 1
    print('  SELFTEST OK %d/%d' % (hits, total))
    return 0


def run_selftest_inline():
    """把反作弊结果翻译成 doctor 行（本门自己也要被「坏件必拒」证明有效）。

    只留 SELFTEST 的**判定行**：`ck()` 把失败详情放在同一行的 `⇒ 输出尾巴` 里，
    所以通过行也可能含裸换行（上一版把夹具的「扫描：…」统计行当成 [warn] 冒出来，
    健健的门每次往全量 doctor 吐一条无意义 WARN）⇒ 内联输出先压成单行。
    """
    import io
    from contextlib import redirect_stdout
    buf = io.StringIO()
    with redirect_stdout(buf):
        rc = selftest()
    for line in buf.getvalue().splitlines():
        line = ' '.join(line.split())
        if not line or line.startswith('== ') or line.startswith('扫描：'):
            continue
        if line.startswith('SELFTEST FAIL'):
            bad('反作弊自检：%s' % line[len('SELFTEST FAIL'):].strip())
        elif line.startswith('SELFTEST ok'):
            ok('反作弊自检：%s' % line[len('SELFTEST ok'):].strip())
        elif line.startswith('SELFTEST OK'):
            ok('反作弊自检通过（%s）' % line[len('SELFTEST OK'):].strip())
        else:
            warnf('反作弊自检：%s' % line)
    return rc


def bad(msg):
    print('  [FAIL] %s' % msg)


def ok(msg):
    print('  [ok]   %s' % msg)


def warnf(msg):
    print('  [warn] %s' % msg)


if SELFTEST:
    sys.exit(selftest())

rep = Report()
check_all(rep)
rep.show()
if not NO_SELFTEST:
    print()
    run_selftest_inline()
sys.exit(0 if rep.fail == 0 else 1)
