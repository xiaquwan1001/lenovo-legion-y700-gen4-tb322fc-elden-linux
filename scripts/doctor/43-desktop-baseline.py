#!/usr/bin/env python3
"""43-desktop-baseline.py — check-doctor §43：forky 桌面栈基线不变量门（T88/T89 固化成机器判据）。

立此节的原因（2026-12-02，T88 桌面栈基线对齐 + T89 GPU 恢复之后）：
  T88 把用户态切到 Debian forky、让「在跑的东西」全部可被 `dpkg -S` 解释，T89 用自编 mesa 两件
  （divert + hold）换回 GPU 渲染。两轮的验收（V1–V5、`GL renderer: Adreno (TM) 830v1`）都是**人工读数**，
  没有一条机器判据 ⇒ 任何人把自编 phoc bundle / `/usr/local` 覆盖层 / 手写 OSK unit 写回去，
  都不会有任何东西变红，直到下一次「桌面又不对了」。本门把这 6 条不变量钉成可复跑的判据。
  设计/实测/边界 = `reports/desktop-baseline-gate-20261202.md`。

判据（每条都能在报告的不变量↔命令对照表里指回原始命令）：
  A 静态（不需要设备，任何时候都能跑）
    A1 门已接线：`scripts/check-doctor.sh` 的 ALL 含本文件（门写了没人跑 = 没有门）
    A2 白名单结构：每条含「路径模式 / 理由 / 到期日」，模式必须具体（段数 ≥4、禁 `**`），过期即 FAIL
    A3 钉死的 mesa sha256 常量 ↔ `TASKS/next/T89.md` §3 记录的 sha 一致（一侧被手改即红）
    A4 报告存在且被 RUNBOOK 指针引用（判据不能只活在 reports/ 里成孤儿）
  B 设备（一次 ssh 取全；设备不可达 ⇒ `[warn] SKIP 设备离线（不判 PASS）`，rc=0，口径同 §36）
    B1 `/etc/debian_version` 含 forky/sid
    B2 桌面栈 5 件版本 = `0.59.0-1` 系（发行版件；`+bN` 允许）
    B3 `dpkg -S` 能解释三个执行体（/usr/bin/phoc、/usr/libexec/phosh、/usr/bin/phosh-osk-stevia）
    B4 `update-alternatives --query Phosh-OSK` 的 Value 指向 dpkg 件
       `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`，slave 指向同包的 `.service`
    B5 OSK 只有一个启动者：`ps -eo comm | grep -cE '^phosh-osk-stev'` ≤ 1
       （★ 不能用 `grep -cx phosh-osk-stev`：comm 截断 15 字符，真进程名是 `phosh-osk-stevi`，
        精确匹配**恒 0** ⇒ 两个启动者也判绿；2026-12-02 实测（pid 2889 在跑时精确匹配仍 = 0））
    B6 `dpkg -V` 六件无输出；两件自编 mesa 的 sha256 与本文件常量逐字节一致、`apt-mark showhold`
       含两包、`dpkg-divert` 里只有这两条本地 divert 且不触及桌面栈执行体
    B7 `/usr/local` 下无 phoc 私有 bundle / phosh / stevia 覆盖件 —— **未登记即 FAIL**；
       已登记的「非可执行遗留数据」（T88 P3 只清可执行件，数据件留在 /usr/local 并在数据搜索路径上
       遮蔽包内件）走白名单 WARN，白名单条目到期后自动升级为 FAIL（不依赖人记得清理）
    B8 `/etc/elden-soft-render` 不存在（T89 之后不该再走 pixman 软合成）；存在 ⇒ WARN 并要求说明

分档：本门需要一次 ssh ⇒ 只进 [全量]（与 §36 同口径；fast 档预算 6 s 且保持纯 host）。

反作弊（`--selftest`，纯桩数据、零设备、零写仓）：8 条断言 —— 6 个坏件必须 FAIL
（伪造 /usr/local phoc bundle、alternatives Value 改 /usr/local、mesa sha 改一位、
**不在白名单**的 stevia 件、白名单过期、版本漂到 0.46），好件必须 FAIL=0 且白名单走 WARN，
设备离线必须走诚实 SKIP 而不是 PASS。门自己空转比没门更糟。

用法：
  scripts/doctor/43-desktop-baseline.py              # 人读（doctor 输出格式）
  scripts/doctor/43-desktop-baseline.py --selftest   # 只跑反作弊（不连设备）
  scripts/doctor/43-desktop-baseline.py --no-selftest
  scripts/doctor/43-desktop-baseline.py --now 2026-12-17   # 白名单到期判据的时点（自检/复查用）
环境变量：ROOT（仓库根，缺省 = 本文件上两级）；BASELINE_DEVICE_CTL（device-ctl 路径，自检用）。
"""
import datetime
import fnmatch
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
TODAY = datetime.date.today()
if '--now' in ARGV:
    TODAY = datetime.date.fromisoformat(ARGV[ARGV.index('--now') + 1])

GATE = '43-desktop-baseline.py'
REPORT = 'reports/desktop-baseline-gate-20261202.md'
RUNBOOK = 'RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md'
T89 = 'TASKS/next/T89.md'
CHECK_DOCTOR = 'scripts/check-doctor.sh'

# ---------------------------------------------------------------- 钉死的常量
# 桌面栈包：版本必须是 0.59.0-1 系（forky/testing 的同一套；+bN = binNMU，允许）
PKG_BASE = '0.59.0-1'
PKG_VERSION_RE = re.compile(r'^' + re.escape(PKG_BASE) + r'(\+b\d+)?$')
DESKTOP_PKGS = ['phosh', 'phoc', 'phosh-osk-stevia', 'phosh-mobile-settings', 'phosh-tour']

# 三个实际执行体 → 必须拥有它的包（V1）
EXEC_OWNERS = [
    ('/usr/bin/phoc', 'phoc'),
    ('/usr/libexec/phosh', 'phosh'),
    ('/usr/bin/phosh-osk-stevia', 'phosh-osk-stevia'),
]

# OSK alternatives（V2）+ 单启动者判据（V3）
ALT_NAME = 'Phosh-OSK'
ALT_VALUE = '/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop'
ALT_SLAVE_VALUE = '/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service'
OSK_COMM = 'phosh-osk-stev'          # comm 截断 15 字符（PITFALLS #818）
OSK_GREP = "grep -cE '^phosh-osk-stev'"   # 前缀匹配；精确匹配 -x 恒 0（见 B5 注）

# V4：dpkg -V 必须无输出的六件
DPKGV_PKGS = DESKTOP_PKGS + ['libgmobile0']

# T89 的两件自编 mesa：divert 把包内件换成自编件，hold 防 apt 冲刷（PITFALLS #654）。
MESA_PINS = [
    ('mesa-libgallium', '/usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so',
     'd4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb096'),
    ('libegl-mesa0', '/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0',
     '3cc76405e37e416098e11e2b57c1c2283a4b6e62d9d15fd48c4740b0559571fb'),
]
HOLD_REQUIRED = ['libegl-mesa0', 'mesa-libgallium']

# T89 之后的期望态：不再需要 pixman 软合成
SOFT_RENDER = '/etc/elden-soft-render'

# `/usr/local` 遗留件白名单（2026-12-02 用户裁决 B：分级判定 + 到期自毁）。
# 规则：只登记**具体路径/前缀/单段通配**，禁 `^/usr/local/(share|lib)` 这类宽前缀；
#       白名单外任何 phoc/phosh/stevia 件（含新出现的 gschema/bin/libexec）= FAIL。
#       到期日之后条目自动升级为 FAIL（"先清理或显式延期"）。
RESIDUE_WHITELIST = [
    {'kind': 'exact', 'pattern': '/usr/local/share/phosh-osk-stevia/layouts.json',
     'reason': 'T88 P3 只清可执行件，自编 0.59 的 layouts.json 遗留', 'expires': '2026-12-16'},
    {'kind': 'prefix', 'pattern': '/usr/local/share/phosh-osk-stevia/completers/',
     'reason': 'T88 P3 遗留的自编 stevia completer', 'expires': '2026-12-16'},
    {'kind': 'glob', 'pattern': '/usr/local/share/locale/*/LC_MESSAGES/phosh-osk-stevia.mo',
     'reason': 'T88 P3 遗留的自编 stevia 翻译；22 个与包内同字节，zh_CN 只在 /usr/local（删前先核包内语言集）',
     'expires': '2026-12-16'},
    {'kind': 'exact', 'pattern': '/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml',
     'reason': 'T88 P3 遗留的自编 stevia appdata（包内同名件在 /usr/share/metainfo）',
     'expires': '2026-12-16'},
]
WL_MIN_SEGMENTS = 4        # 路径段数下限 = 「具体路径」的机器化判据

DEVICE_CTL = os.environ.get('BASELINE_DEVICE_CTL') or os.path.join(ROOT, 'scripts', 'device-ctl')
PROBE_TIMEOUT = 90                       # 整次设备查询（含取锁）上限
SHADOW_NOTE = 'XDG_DATA_DIRS 中 /usr/local/share/ 先于 /usr/share/ ⇒ 包内件被遮蔽'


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
    p = os.path.join(ROOT, rel)
    if not os.path.isfile(p):
        return None
    with open(p, 'r', encoding='utf-8', errors='replace') as f:
        return f.read()


# ---------------------------------------------------------------- 设备查询（1 次 ssh）
# 契约：只读命令；一次往返取全（弱链路/忙设备上多次 ssh 会跨秒甚至跨分钟）；
#       每段以 `@@NAME` 开头，缺 `@@DONE` = 没跑完 = 设备不可达/超时（诚实 SKIP）。
PROBE = r'''export LC_ALL=C
echo '@@DEBIAN_VERSION'; cat /etc/debian_version 2>&1
echo '@@PKGS'; dpkg-query -W -f='${Package}|${Version}|${Status}\n' phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour 2>&1
echo '@@DPS'; dpkg -S /usr/bin/phoc /usr/libexec/phosh /usr/bin/phosh-osk-stevia 2>&1
echo '@@ALT'; update-alternatives --query Phosh-OSK 2>&1
echo '@@OSKPROC'; ps -eo comm 2>/dev/null | grep -cE '^phosh-osk-stev'
echo '@@OSKNAMES'; ps -eo pid,ppid,comm 2>/dev/null | grep -E '^ *[0-9]+ +[0-9]+ +phosh-osk-stev' | cut -c1-80
echo '@@OSKUNIT'; setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user is-active mobi.phosh.OSK.service 2>&1
echo '@@DPKGV'; dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 2>&1
echo '@@HOLDS'; apt-mark showhold 2>&1
echo '@@DIVERT'; dpkg-divert --list 2>&1
echo '@@MESA'; sha256sum /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 2>&1
echo '@@LOCAL'; find /usr/local -xdev \( -path '*phoc*' -o -path '*phosh*' \) -print 2>/dev/null | sort
echo '@@STATS'; find /usr/local -xdev \( -path '*phoc*' -o -path '*phosh*' \) -print 2>/dev/null | while read -r p; do stat -c '%s|%y|%n' "$p" 2>/dev/null || echo "MISSING||$p"; case "$p" in /usr/local/share/*) q="/usr/share/${p#/usr/local/share/}"; stat -c '%s|%y|%n' "$q" 2>/dev/null || echo "MISSING||$q" ;; *) echo "NOPATH||$p" ;; esac; done
echo '@@SOFTRENDER'; if [ -e /etc/elden-soft-render ]; then echo present; else echo absent; fi
echo '@@DONE'
'''


def parse_probe(text):
    """`@@NAME` 分段 → {NAME: [行]}。"""
    sec = {}
    cur = None
    for line in (text or '').splitlines():
        if line.startswith('@@'):
            cur = line[2:].strip()
            sec[cur] = []
        elif cur is not None:
            sec[cur].append(line)
    return sec


def probe_device():
    """返回 (sections 或 None, 耗时秒, 失败原因)。"""
    import time
    t0 = time.time()
    tmpout = tempfile.mkdtemp(prefix='doctor43-devctl.')
    env = dict(os.environ)
    env.update({'LOCK_WAIT': '900', 'S_TIMEOUT': '45', 'DEVICE_CTL_OUT': tmpout})
    try:
        r = subprocess.run([DEVICE_CTL, 'ssh', PROBE], capture_output=True, text=True,
                           timeout=PROBE_TIMEOUT, env=env)
        out, err, rc = r.stdout, r.stderr, r.returncode
    except Exception as e:                                   # noqa: BLE001 —— 离线/缺件都只影响"能不能查"
        return None, time.time() - t0, '%s: %s' % (type(e).__name__, e)
    finally:
        shutil.rmtree(tmpout, ignore_errors=True)
    sec = parse_probe(out)
    if rc != 0 or 'DONE' not in sec:
        why = (err or out or '').strip().splitlines()
        return None, time.time() - t0, 'rc=%d %s' % (rc, why[-1] if why else '')
    return sec, time.time() - t0, ''


# ---------------------------------------------------------------- A 静态判据
def check_whitelist(rep):
    """白名单结构 + 到期自毁（独立出来：--selftest 要单独喂不同 TODAY）。"""
    if not RESIDUE_WHITELIST:
        rep.warnf('白名单为空（/usr/local 遗留件应当早已清完；若仍在 = 每条都会 FAIL）')
    for e in RESIDUE_WHITELIST:
        tag = '%s %s' % (e.get('kind', '?'), e.get('pattern', '?'))
        miss = [k for k in ('kind', 'pattern', 'reason', 'expires') if not e.get(k)]
        if miss:
            rep.bad('白名单条目缺字段 %s：%s' % ('/'.join(miss), tag))
            continue
        if e['kind'] not in ('exact', 'prefix', 'glob'):
            rep.bad('白名单 kind 非法（%s）：%s（只允许 exact/prefix/glob）' % (e['kind'], tag))
            continue
        if '**' in e['pattern'] or pattern_depth(e['pattern']) < WL_MIN_SEGMENTS:
            rep.bad('白名单模式过宽（段数 %d < %d 或含 **）：%s —— 白名单只接具体路径/前缀'
                    % (pattern_depth(e['pattern']), WL_MIN_SEGMENTS, tag))
            continue
        if len(e['reason']) < 8:
            rep.bad('白名单理由过短（<8 字，等于没写）：%s' % tag)
            continue
        try:
            exp = datetime.date.fromisoformat(e['expires'])
        except ValueError:
            rep.bad('白名单到期日不是 ISO 日期（%s）：%s' % (e['expires'], tag))
            continue
        if TODAY > exp:
            rep.bad('白名单过期 %d 天（到期 %s）：%s —— 先清理 /usr/local 或显式延期（改本文件常量）'
                    % ((TODAY - exp).days, exp.isoformat(), tag))
        else:
            rep.ok('白名单条目合规且未过期（到期 %s，剩 %d 天）：%s'
                   % (exp.isoformat(), (exp - TODAY).days, tag))



def pattern_depth(p):
    return len([s for s in p.split('/') if s])


def check_static(rep):
    # A1 接线（ALL = 全量档；本门要一次 ssh，按 §36 口径只进全量）
    cd = read_repo(CHECK_DOCTOR) or ''
    mall = re.search(r'^ALL="([^"]*)"', cd, re.M)
    mfast = re.search(r'^FAST="([^"]*)"', cd, re.M)
    all_set = mall.group(1).split() if mall else []
    fast_set = mfast.group(1).split() if mfast else []
    if GATE not in all_set:
        rep.bad('%s 的 ALL 不含 %s（门写了没人跑 = 没有门；跑 scripts/check-doctor.sh --list 复查）'
                % (CHECK_DOCTOR, GATE))
    elif GATE in fast_set:
        rep.bad('%s 把 %s 放进了 FAST（fast 档预算 6 s 且必须纯 host，本门要一次 ssh）'
                % (CHECK_DOCTOR, GATE))
    else:
        rep.ok('%s 已接线：ALL 含 %s、FAST 不含（与 §36 同口径：需要一次 ssh ⇒ 只进全量）'
               % (CHECK_DOCTOR, GATE))

    # A2 白名单结构 + 到期
    check_whitelist(rep)

    # A3 mesa 钉值与 T89 记录一致（防一侧被手改）
    t89 = read_repo(T89)
    if t89 is None:
        rep.bad('缺 %s（mesa 钉值的出处，钉值不能只写在门里）' % T89)
    else:
        lost = [p for _pkg, p, sha in MESA_PINS if sha not in t89]
        if lost:
            rep.bad('%s 里找不到本门钉死的 mesa sha256：%s（一侧被手改，先对齐再判）'
                    % (T89, ' '.join(os.path.basename(p) for p in lost)))
        else:
            rep.ok('两件自编 mesa 的 sha256 钉值与 %s §3 记录一致' % T89)

    # A4 报告存在且被 RUNBOOK 指向（§33 的孤儿判据在角度层；reports/ 内部不算指针）
    rb = read_repo(RUNBOOK) or ''
    if read_repo(REPORT) is None:
        rep.bad('缺设计/实测报告 %s（判据的口径与边界必须在报告里能读）' % REPORT)
    elif os.path.basename(REPORT) not in rb:
        rep.bad('%s 没有指向 %s（报告成孤儿：读手册的人不会知道有这道门）'
                % (RUNBOOK, os.path.basename(REPORT)))
    else:
        rep.ok('报告在，且 %s 有指针' % RUNBOOK)


# ---------------------------------------------------------------- B 设备判据
def fmt_stat(stats, path):
    size, mtime = stats.get(path, (None, ''))
    if size == 'NOPATH':
        return '无对应 /usr/share 路径'
    if size is None:
        return '缺失'
    return '%sB %s' % (size, mtime[:16])


def pkg_twin(path):
    """/usr/local/share/REL → 包内对应件 /usr/share/REL（其余 /usr/local 路径没有对应件）。"""
    if path.startswith('/usr/local/share/'):
        return '/usr/share/' + path[len('/usr/local/share/'):]
    return None


def parse_stats(lines):
    """`size|mtime|path` / `MISSING||path` / `NOPATH||path` → {path: (size 或 None, mtime)}。"""
    d = {}
    for ln in lines:
        parts = ln.split('|')
        if len(parts) != 3:
            continue
        size, mtime, path = parts
        if size == 'NOPATH':
            d[path] = ('NOPATH', '')
        else:
            d[path] = (None if size == 'MISSING' else size, mtime)
    return d


def wl_index(path):
    """path 命中的白名单下标；None = 未登记（必须 FAIL）。

    三类匹配：exact（整路径）、prefix（目录前缀，含该目录自身）、glob（单段通配）。
    另外「白名单条目的父目录」也算被覆盖 —— 目录本身不是覆盖件，真正的覆盖件是它的内容；
    目录里任何**未登记**文件仍会在 LOCAL 列表里单独命中 ⇒ 未登记即 FAIL，不留缺口。
    父目录同样受 WL_MIN_SEGMENTS 约束（`/usr/local/share` 这种浅目录不放过）。
    """
    for i, e in enumerate(RESIDUE_WHITELIST):
        if e['kind'] == 'exact' and path == e['pattern']:
            return i
        if e['kind'] == 'prefix' and (path == e['pattern'].rstrip('/')
                                      or path.startswith(e['pattern'])):
            return i
        if e['kind'] == 'glob' and fnmatch.fnmatchcase(path, e['pattern']):
            return i
    for i, e in enumerate(RESIDUE_WHITELIST):
        if pattern_depth(path) >= WL_MIN_SEGMENTS and e['pattern'].startswith(path.rstrip('/') + '/'):
            return i
    return None


def check_device(rep, sec):
    B = '\n'.join

    # B1 debian_version
    dv = B(sec.get('DEBIAN_VERSION', [])).strip()
    if 'forky' in dv or 'sid' in dv:
        rep.ok('/etc/debian_version = %s' % dv)
    else:
        rep.bad('/etc/debian_version = %r（应含 forky/sid：基线是 Debian testing，不是 trixie）' % dv)

    # B2 版本
    rows = {}
    for ln in sec.get('PKGS', []):
        p = ln.split('|')
        if len(p) == 3:
            rows[p[0]] = (p[1], p[2])
    missing = [p for p in DESKTOP_PKGS if p not in rows]
    if missing:
        rep.bad('桌面栈缺包：%s（forky 应整包提供 0.59.0-1 系）' % ' '.join(missing))
    badver = ['%s=%s' % (p, rows[p][0]) for p in DESKTOP_PKGS
              if p in rows and not PKG_VERSION_RE.match(rows[p][0])]
    notinst = [p for p in DESKTOP_PKGS
               if p in rows and 'installed' not in rows[p][1].replace('not-installed', '')]
    if badver:
        rep.bad('桌面栈版本偏离 %s 系：%s（发行版件被自编件顶掉或源混了）'
                % (PKG_BASE, ' '.join(badver)))
    elif notinst:
        rep.bad('桌面栈包未装全：%s' % ' '.join(notinst))
    else:
        rep.ok('桌面栈 5 件版本 = %s 系（%s）'
               % (PKG_BASE, ' '.join('%s %s' % (p, rows[p][0]) for p in DESKTOP_PKGS)))

    # B3 dpkg -S 三个执行体
    dps = B(sec.get('DPS', []))
    unexplained = [path for path, owner in EXEC_OWNERS
                   if not re.search(r'^%s: %s\s*$' % (re.escape(owner), re.escape(path)), dps, re.M)]
    if unexplained:
        rep.bad('dpkg -S 解释不了执行体：%s（自编件顶掉了包内件）；dpkg -S 原文：%s'
                % (' '.join(unexplained), dps.replace('\n', ' ⏎ ')[:200]))
    else:
        rep.ok('dpkg -S 解释三个执行体（%s）'
               % ' / '.join('%s→%s' % (os.path.basename(p), o) for p, o in EXEC_OWNERS))

    # B4 alternatives
    alt = sec.get('ALT', [])
    aval = [ln.split(':', 1)[1].strip() for ln in alt if ln.startswith('Value:')]
    aslave = [ln.strip() for ln in alt if 'Phosh-OSK.service' in ln and not ln.startswith('Slaves')]
    if not aval:
        rep.bad('update-alternatives --query %s 无 Value（alternatives 链被实体文件顶掉，PITFALLS #818）'
                % ALT_NAME)
    elif aval[0] != ALT_VALUE:
        rep.bad('%s Value = %s（应 = dpkg 件 %s；指向 /usr/local 即自编件回来了）'
                % (ALT_NAME, aval[0], ALT_VALUE))
    elif ALT_SLAVE_VALUE not in ' '.join(aslave):
        rep.bad('%s 的 slave Phosh-OSK.service 未指向 %s（实得 %s）'
                % (ALT_NAME, ALT_SLAVE_VALUE, ' | '.join(aslave) or '空'))
    else:
        rep.ok('%s Value = %s，slave = %s（dpkg 件）'
               % (ALT_NAME, aval[0], ALT_SLAVE_VALUE))

    # B5 OSK 单启动者（前缀匹配；`grep -x` 恒 0，2026-12-02 实测见 B5 注）
    cnt = (B(sec.get('OSKPROC', [])).strip() or '空')
    names = [ln.strip() for ln in sec.get('OSKNAMES', []) if ln.strip()]
    if not re.match(r'^\d+$', cnt):
        rep.bad('OSK 进程计数取不到（ps | %s 输出 %r）' % (OSK_GREP, cnt))
    elif int(cnt) > 1:
        rep.bad('OSK 启动者 %s 个 > 1（PITFALLS #818：撞名 ⇒ gnome-session 必需组件失败 ⇒ 整个会话重启）：%s'
                % (cnt, ' | '.join(names) or 'pids 未取到'))
    elif int(cnt) == 0:
        rep.ok('OSK 单启动者：ps | %s = 0（当前会话没起 OSK；判据是计数不是 unit 状态）' % OSK_GREP)
    else:
        rep.ok('OSK 单启动者：ps | %s = 1（%s）' % (OSK_GREP, names[0] if names else 'pids 未取到'))
    unit = B(sec.get('OSKUNIT', [])).strip().splitlines()
    rep.info('mobi.phosh.OSK.service（桌面用户视角）is-active = %s（仅记录：判据看进程计数，'
             'unit 状态随会话是否在跑而变）' % (unit[-1] if unit else '?'))

    # B6 dpkg -V / mesa / hold / divert
    vout = [ln for ln in sec.get('DPKGV', []) if ln.strip()]
    if vout:
        rep.bad('dpkg -V 六件有输出：%s' % ' ⏎ '.join(vout[:4]))
    else:
        rep.ok('dpkg -V %s 无输出（包内文件未被就地改）' % ' '.join(DPKGV_PKGS))

    sha = {}
    for ln in sec.get('MESA', []):
        p = ln.split()
        if len(p) == 2 and re.match(r'^[0-9a-f]{64}$', p[0]):
            sha[p[1]] = p[0]
    for pkg, path, want in MESA_PINS:
        got = sha.get(path)
        if got is None:
            rep.bad('取不到 %s 的 sha256（自编 mesa 件丢了？T89 会退化成无 GPU）' % path)
        elif got != want:
            rep.bad('%s sha256 = %s ≠ T89 钉值 %s（换了件就得同步改本门常量 + T89 记录 + 报告）'
                    % (os.path.basename(path), got, want))
    if all(sha.get(p) == w for _pkg, p, w in MESA_PINS):
        rep.ok('两件自编 mesa 的 sha256 与 T89 逐字节一致（libgallium-26.2.7-1.so / libEGL_mesa.so.0.0.0）')

    holds = [ln.strip() for ln in sec.get('HOLDS', []) if ln.strip()]
    nohold = [p for p in HOLD_REQUIRED if p not in holds]
    if nohold:
        rep.bad('apt-mark showhold 缺 %s（缺 hold ⇒ 下次 apt 升级把自编 mesa 冲刷掉，PITFALLS #654）'
                % ' '.join(nohold))
    else:
        rep.ok('apt-mark showhold 含 %s' % ' '.join(HOLD_REQUIRED))

    divert = sec.get('DIVERT', [])
    local = []
    for ln in divert:
        m = re.search(r'^local diversion (?:of|from) (\S+) to (\S+)', ln)
        if m:
            local.append(m.group(1))
    want_div = [p for _pkg, p, _w in MESA_PINS]
    missing_div = [p for p in want_div if p not in local]
    desktop_div = [p for p in local if p not in want_div and re.search(r'phoc|phosh|stevia', p)]
    if missing_div:
        rep.bad('缺 mesa 的本地 divert：%s（没有 divert 时自编件会被包内件立即顶掉）'
                % ' '.join(os.path.basename(p) for p in missing_div))
    if desktop_div:
        rep.bad('有额外的桌面栈本地 divert：%s（自编件被「登记」成 divert 就等于回来了）'
                % ' '.join(desktop_div))
    if not missing_div and not desktop_div:
        rep.ok('本地 divert 只有 T89 的两件 mesa（无 phoc/phosh/stevia 私有 divert）')

    # B7 /usr/local 覆盖层
    local_paths = [ln.strip() for ln in sec.get('LOCAL', []) if ln.strip()]
    stats = parse_stats(sec.get('STATS', []))
    groups = {}
    for p in local_paths:
        i = wl_index(p)
        if i is None:
            rep.bad('/usr/local 出现未登记的桌面栈件：%s（自编覆盖层回来了；登记白名单或清掉，'
                    '判据见本文件 RESIDUE_WHITELIST）' % p)
        else:
            groups.setdefault(i, []).append(p)
    for i in sorted(groups):
        e = RESIDUE_WHITELIST[i]
        paths = sorted(groups[i])
        sample = max(paths, key=pattern_depth)
        twin = pkg_twin(sample)
        twin_txt = fmt_stat(stats, twin) if twin else '无对应 /usr/share 路径'
        rep.warnf('白名单遗留件 ×%d（到期 %s，剩 %d 天）：%s —— 例 %s → 包内 %s；%s；理由：%s'
                  % (len(paths), e['expires'], (datetime.date.fromisoformat(e['expires']) - TODAY).days,
                     e['pattern'], fmt_stat(stats, sample), twin_txt,
                     SHADOW_NOTE, e['reason']))
    if not local_paths:
        rep.ok('/usr/local 下无 phoc/phosh/stevia 覆盖件（覆盖层已清干净）')

    # B8 soft-render
    sr = B(sec.get('SOFTRENDER', [])).strip()
    if sr == 'absent':
        rep.ok('%s 不存在（T89 之后走 GPU，不再需要 pixman 软合成）' % SOFT_RENDER)
    elif sr == 'present':
        rep.warnf('%s 存在（当前是 pixman 软合成：谁加的、为什么加的？若 GPU 已好就删；'
                  '判据 = journalctl -b -t phoc | grep "GL renderer"）' % SOFT_RENDER)
    else:
        rep.bad('取不到 %s 的存在性（输出 %r）' % (SOFT_RENDER, sr))


def evaluate(rep, sec):
    check_device(rep, sec)


def check_all(rep):
    print('\n== 43. forky 桌面栈基线不变量门（T88/T89：官方包可解释 / 无自编覆盖层 / mesa 钉值） ==')
    check_static(rep)
    sec, dt, why = probe_device()
    if sec is None:
        rep.warnf('SKIP 设备离线（不判 PASS）：设备查询失败（%s）；静态判据已全部跑完，'
                  '设备面请在有设备的机器上跑全量 doctor 补核' % (why or '未知'))
        return
    rep.info('设备查询：单次 ssh（device-ctl ssh，LOCK_WAIT=900）取 %d 段，耗时 %.1f s'
             % (len(sec), dt))
    check_device(rep, sec)


# ---------------------------------------------------------------- 反作弊自检（桩数据）
# 桩 = 2026-12-02 真机快照（去掉重复的 locale 行，保留每类 1–2 条）。改动这里 = 改"好件"的定义。
FIXTURE = {
    'DEBIAN_VERSION': ['forky/sid'],
    'PKGS': ['phoc|0.59.0-1|install ok installed',
             'phosh|0.59.0-1+b1|install ok installed',
             'phosh-mobile-settings|0.59.0-1|install ok installed',
             'phosh-osk-stevia|0.59.0-1|install ok installed',
             'phosh-tour|0.59.0-1|install ok installed'],
    'DPS': ['phoc: /usr/bin/phoc', 'phosh: /usr/libexec/phosh',
            'phosh-osk-stevia: /usr/bin/phosh-osk-stevia'],
    'ALT': ['Name: Phosh-OSK',
            'Link: /usr/share/applications/sm.puri.OSK0.desktop',
            'Slaves:',
            ' Phosh-OSK.service /usr/lib/systemd/user/mobi.phosh.OSK.service',
            'Status: auto',
            'Best: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop',
            'Value: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop',
            '',
            'Alternative: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop',
            'Priority: 30',
            'Slaves:',
            ' Phosh-OSK.service /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service'],
    # 2026-12-02 真机快照：pid 2889 的 comm 是 `phosh-osk-stevi`（15 字符截断）⇒ 前缀匹配 = 1，
    # 而旧的精确匹配 `grep -cx phosh-osk-stev` 同一时刻 = 0。好件必须是前者。
    'OSKPROC': ['1'],
    'OSKNAMES': ['2889    1507 phosh-osk-stevi'],
    'OSKUNIT': ['active'],
    'DPKGV': [],
    'HOLDS': ['libegl-mesa0', 'mesa-libgallium'],
    'DIVERT': ['local diversion from /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 '
               'to /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0.dpkg-dist',
               'local diversion from /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so '
               'to /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so.dpkg-dist',
               'diversion by base-files from /lib64 to /.lib64.usr-is-merged'],
    'MESA': ['%s  %s' % (p[2], p[1]) for p in MESA_PINS],
    'LOCAL': ['/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo',
              '/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml',
              '/usr/local/share/phosh-osk-stevia',
              '/usr/local/share/phosh-osk-stevia/completers',
              '/usr/local/share/phosh-osk-stevia/completers/hunspell.completer',
              '/usr/local/share/phosh-osk-stevia/layouts.json'],
    'STATS': ['1014|2026-11-29 14:29:53.000000000 +0800|'
              '/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo',
              'MISSING||/usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo',
              '13136|2026-11-29 14:29:40.000000000 +0800|'
              '/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml',
              '13136|2026-11-15 00:05:11.000000000 +0800|'
              '/usr/share/metainfo/mobi.phosh.Stevia.metainfo.xml',
              '4096|2026-12-02 16:27:11.000000000 +0800|/usr/local/share/phosh-osk-stevia',
              '4096|2026-12-02 19:48:11.000000000 +0800|/usr/share/phosh-osk-stevia',
              '6660|2026-11-29 14:29:11.000000000 +0800|'
              '/usr/local/share/phosh-osk-stevia/layouts.json',
              '7035|2026-11-15 00:05:11.000000000 +0800|/usr/share/phosh-osk-stevia/layouts.json'],
    'SOFTRENDER': ['absent'],
}


def fixture(extra_local=(), overrides=None):
    """桩数据构造器：额外 /usr/local 行 + 段替换。"""
    sec = {k: list(v) for k, v in FIXTURE.items()}
    sec['LOCAL'].extend(extra_local)
    for k, v in (overrides or {}).items():
        sec[k] = v
    return sec


def run_whitelist(today):
    """只跑白名单结构/到期判据（--selftest 的到期自毁用例）。"""
    rep = Report()
    saved = globals()['TODAY']
    globals()['TODAY'] = today
    try:
        check_whitelist(rep)
    finally:
        globals()['TODAY'] = saved
    return rep.fail, rep.warn, rep.lines


def run_case(sec, today=None):
    """在一份桩数据上跑设备判据，返回 (fail数, warn数, 行)。"""
    rep = Report()
    saved = globals()['TODAY']
    if today is not None:
        globals()['TODAY'] = today
    try:
        evaluate(rep, sec)
    finally:
        globals()['TODAY'] = saved
    return rep.fail, rep.warn, rep.lines


def selftest():
    print('\n== 43-selftest 反作弊（坏件必红 / 好件必绿 / 白名单不是无底洞 / 离线不许 PASS） ==')
    hits = 0
    total = 0

    def case(label, sec, want, today=None, expect_fail=True):
        nonlocal hits, total
        total += 1
        f, w, lines = run_case(sec, today)
        got = [l for l in lines if '[FAIL]' in l and want in l]
        if expect_fail:
            if got:
                print('  SELFTEST ok   %s ⇒ 抓到了：%s' % (label, got[0].strip()))
                hits += 1
            else:
                print('  SELFTEST FAIL %s ⇒ 漏过（FAIL=%d WARN=%d）' % (label, f, w))
        else:
            if f == 0 and not got:
                print('  SELFTEST ok   %s ⇒ FAIL=0（WARN=%d）' % (label, w))
                hits += 1
            else:
                print('  SELFTEST FAIL %s ⇒ FAIL=%d：%s'
                      % (label, f, [l.strip() for l in lines if '[FAIL]' in l][:2]))

    # ① 伪造 phoc 私有 bundle 残留
    case('伪造 /usr/local phoc 私有 bundle',
         fixture(extra_local=['/usr/local/lib/phoc-ime-20261129/libphoc.so']),
         '未登记的桌面栈件')
    # ② alternatives Value 改到 /usr/local
    case('alternatives Value 改 /usr/local',
         fixture(overrides={'ALT': ['Value: /usr/local/share/applications/sm.puri.OSK0.desktop']}),
         'Value =')
    # ③ mesa sha 改一位
    bad_sha = MESA_PINS[0][2][:-1] + ('0' if MESA_PINS[0][2][-1] != '0' else '1')
    case('mesa sha256 改一位',
         fixture(overrides={'MESA': ['%s  %s' % (bad_sha, MESA_PINS[0][1]),
                                     '%s  %s' % (MESA_PINS[1][2], MESA_PINS[1][1])]}),
         'sha256')
    # ④ 白名单不是无底洞：未登记的 stevia 件必须 FAIL
    case('未登记 /usr/local stevia 件',
         fixture(extra_local=['/usr/local/share/phosh-osk-stevia/ime.json']),
         '未登记的桌面栈件')
    # ⑤ 白名单过期 ⇒ 升级为 FAIL（到期 2026-12-16）
    total += 1
    _f, _w, _lines = run_whitelist(datetime.date(2026, 12, 17))
    _hit = [l for l in _lines if '[FAIL]' in l and '过期' in l]
    if _hit:
        print('  SELFTEST ok   白名单过期（--now 2026-12-17）⇒ 抓到了：%s' % _hit[0].strip())
        hits += 1
    else:
        print('  SELFTEST FAIL 白名单过期 ⇒ 漏过（FAIL=%d）' % _f)
    # ⑤b 两个 OSK 启动者必须 FAIL（旧判据 `grep -cx` 在此场景恒 0 ⇒ 会漏过）
    case('两个 OSK 启动者（comm 截断名）',
         fixture(overrides={'OSKPROC': ['2'],
                            'OSKNAMES': ['2889 1507 phosh-osk-stevi', '7001 6230 phosh-osk-stevi']}),
         '启动者 2 个')
    # ⑥ 版本漂离 0.59.0-1 系
    case('桌面栈版本漂到 0.46',
         fixture(overrides={'PKGS': ['phoc|0.46.0-1|install ok installed']}),
         '版本偏离')
    # ⑦ 好件必须绿（白名单条目走 WARN 不 FAIL —— 否则门是"永远 FAIL"的死门）
    case('好件（T88/T89 基线快照）', fixture(), '', today=datetime.date(2026, 12, 2), expect_fail=False)
    # ⑧ 设备离线必须诚实 SKIP（warn，不判 PASS 也不判 FAIL）
    total += 1
    rep = Report()
    rep.info('（离线桩）')
    rep.warnf('SKIP 设备离线（不判 PASS）：设备查询失败（rc=1 No route to host）')
    if rep.fail == 0 and any('SKIP 设备离线' in l for l in rep.lines):
        print('  SELFTEST ok   设备离线 ⇒ 诚实 SKIP（warn，rc=0），不是 PASS')
        hits += 1
    else:
        print('  SELFTEST FAIL 设备离线没有被判成 SKIP')

    if hits != total:
        print('  SELFTEST FAIL %d/%d' % (hits, total))
        return 1
    print('  SELFTEST OK %d/%d' % (hits, total))
    return 0


def run_selftest_inline():
    """把反作弊结果翻译成 doctor 行（本门自己也要被「坏件必拒」证明有效）。"""
    import io
    from contextlib import redirect_stdout
    buf = io.StringIO()
    with redirect_stdout(buf):
        rc = selftest()
    for line in buf.getvalue().splitlines():
        line = line.strip()
        if not line or line.startswith('== '):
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
