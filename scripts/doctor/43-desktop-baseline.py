#!/usr/bin/env python3
"""43-desktop-baseline.py — check-doctor §43：forky 桌面栈基线不变量门（T88/T89 固化成机器判据）。

立此节的原因（2026-12-02，T88 桌面栈基线对齐 + T89 GPU 恢复之后）：
  T88 把用户态切到 Debian forky、让「在跑的东西」全部可被 `dpkg -S` 解释，T89 用自编 mesa 两件
  （divert + hold）换回 GPU 渲染。两轮的验收（V1–V5、`GL renderer: Adreno (TM) 830v1`）都是**人工读数**，
  没有一条机器判据 ⇒ 任何人把自编 phoc bundle / `/usr/local` 覆盖层 / 手写 OSK unit 写回去，
  都不会有任何东西变红，直到下一次「桌面又不对了」。本门把这 6 条不变量钉成可复跑的判据。
  设计/实测/边界 = `archive/20261219-reports-old/desktop-baseline-gate-20261202.md`。

判据（每条都能在报告的不变量↔命令对照表里指回原始命令）：
  A 静态（不需要设备，任何时候都能跑）
    A1 门已接线：`scripts/check-doctor.sh` 的 ALL 含本文件（门写了没人跑 = 没有门）
    A2 白名单结构：每条含「路径模式 / 理由 / 到期日」，模式必须具体（段数 ≥4、禁 `**`），过期即 FAIL
    A3 钉死的 mesa sha256 常量 ↔ `TASKS/next/T89.md` §3 记录的 sha 一致（一侧被手改即红）
    A4 报告存在且被 RUNBOOK 指针引用（判据不能只活在 reports/ 里成孤儿）
  B 设备（一次 ssh 取全；设备不可达 ⇒ `[warn] SKIP 设备离线（不判 PASS）`，rc=0，口径同 §36）
    B1 `/etc/debian_version` 含 forky/sid
    B2 桌面栈 5 件版本 = `0.59.0-1` 系（发行版件；`+bN` 允许；**例外** = 已注册的自编 phosh 件 `+bN+eldenM`）
    B3 `dpkg -S` 能解释三个执行体（/usr/bin/phoc、/usr/libexec/phosh、/usr/bin/phosh-osk-stevia）
    B4 `update-alternatives --query Phosh-OSK` 的 Value 指向 dpkg 件
       `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`，slave 指向同包的 `.service`
    B5 OSK 只有一个启动者：`ps -eo comm | grep -cE '^phosh-osk-stev'` ≤ 1
       （★ 不能用 `grep -cx phosh-osk-stev`：comm 截断 15 字符，真进程名是 `phosh-osk-stevi`，
        精确匹配**恒 0** ⇒ 两个启动者也判绿；2026-12-02 实测（pid 2889 在跑时精确匹配仍 = 0））
    B6 `dpkg -V` 六件无输出；两件自编 mesa 的 sha256 与本文件常量逐字节一致、`apt-mark showhold`
       含两包；**每条本地 divert 的目标路径必须在 `versions/local-bins.tsv` 登记**
       （未登记 ⇒ FAIL；已登记且未过期 ⇒ 只 WARN 并写明到期日；已过到期日 ⇒ FAIL；台账文件缺失 ⇒ FAIL）。
       本地 divert 的判定 = `local diversion` 行，或 divert 名（`--package` 值）不是已安装 dpkg 包的行
       —— 后者正是 `scripts/phoc-install.sh` / phoc 草案的形态，旧的「只准两条 mesa」口径对它完全失明（T92）
    B7 `/usr/local` 下无 phoc 私有 bundle / phosh / stevia 覆盖件 —— **未登记即 FAIL**；
       已登记的遗留件（2026-12-02 清理后只剩 zh_CN 一个 `.mo`：包内 22 个语言里没有 zh_CN，
       删了中文 UI 就回退）走白名单 WARN，白名单条目到期后自动升级为 FAIL（不依赖人记得清理）
    B8 `/etc/elden-soft-render` 不存在（T89 之后不该再走 pixman 软合成）；存在 ⇒ WARN 并要求说明

分档：本门需要一次 ssh ⇒ 只进 [全量]（与 §36 同口径；fast 档预算 6 s 且保持纯 host）。

反作弊（`--selftest`，纯桩数据、零设备、零写仓；台账用例写 /tmp 临时文件）：13 条断言 —— 坏件必须 FAIL
（伪造 /usr/local phoc bundle、alternatives Value 改 /usr/local、mesa sha 改一位、
**不在白名单**的 stevia 件、白名单过期、两个 OSK 启动者、版本漂到 0.46、
**本地 divert 未登记**、**台账条目已过期**、**台账文件缺失**），好件必须 FAIL=0 且白名单/
已登记的本地 divert 走 WARN，**已登记未过期只许 WARN 不许 FAIL**，设备离线必须走诚实 SKIP 而不是 PASS。
门自己空转比没门更糟。

用法：
  scripts/doctor/43-desktop-baseline.py              # 人读（doctor 输出格式）
  scripts/doctor/43-desktop-baseline.py --selftest   # 只跑反作弊（不连设备）
  scripts/doctor/43-desktop-baseline.py --no-selftest
  scripts/doctor/43-desktop-baseline.py --now YYYY-MM-DD     # 白名单到期判据的时点（自检/复查用）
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
REPORT = 'archive/20261219-reports-old/desktop-baseline-gate-20261202.md'
RUNBOOK = 'RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md'
T89 = 'TASKS/next/T89.md'
CHECK_DOCTOR = 'scripts/check-doctor.sh'

# ---------------------------------------------------------------- 钉死的常量
# 桌面栈包：版本必须是 0.59.0-1 系（forky/testing 的同一套；+bN = binNMU，允许）
PKG_BASE = '0.59.0-1'
PKG_VERSION_RE = re.compile(r'^' + re.escape(PKG_BASE) + r'(\+b\d+)?$')
# 自编件注册（2026-12-09 第七十一轮）：phosh/phosh-common 换成我方 ABI21 重编件（reclaim 0001/0002 +
# report-scale，`NEEDED libgnome-desktop-3.so.21`），版本号特意高于发行版二进制 = `+b1+elden1`。
# 2026-12-10 第七十三轮：T115 二阶（Alt+Tab 在运行窗口间步进：`phosh_overview_cycle_activity()` +
# `cycle_application_view_{next,prev}`）重打进 deb，revision 递增为 `+b1+elden6`
# 2026-12-11 第七十六轮：T120（展开态 `drag_mode=NONE` 降级分支删除 ⇒ 抽屉可拖）打进 `+b1+elden7`
# 2026-12-11 第七十七轮：`+b1+elden8` = 两枚 UX 补丁（概览卡片拖过 1/4 就收尾；docked 只在 dock 带键盘时撤屏幕键盘）
# ⇒ **r79 复核后作废，在役件降回 `+b1+elden7`**（T120 件）：两枚补丁都判「立项本身有问题」——
# 改上游 docked 语义包 / 手势补丁对触摸也生效，判据 = `reports/h41-review-r79-20261211.md`、`PITFALLS #906`。
# （`elden2` = 一阶、`elden3/4/5` = 本轮中间构建，都**不**再登记：同一注册一次只认设备上实际装的那一版，
# 两版同时认会让「装回旧件却不自知」溜过门）。证据 = reports/t115-mru-r72-20261210.md。
# **只认这里登记的确切版本**：其它 `+elden*` 版本或来源不明的版本仍判 FAIL —— 本门原判据的目的
# （发行版件被自编件顶掉而不自知）不变。证据/回退：reports/phosh-abi21-rebuild-r71-20261209.md、
# reports/phosh-reclaim-reinstall-r71-20261209.md。到期复核 = 2027-03-31。
ELDEN_PKG_PINS = {
    'phosh': '0.59.0-1+b1+elden7',
    'phosh-common': '0.59.0-1+b1+elden7',
}
ELDEN_PIN_DUE = '2027-03-31'
# 自编 phosh 必须 hold：缺 hold ⇒ apt 升级把 reclaim 补丁件冲掉（就是 r71 自动旋转失效的成因）
HOLD_REQUIRED_ELDEN = ['phosh', 'phosh-common']


def _version_ok(pkg, ver):
    return bool(PKG_VERSION_RE.match(ver)) or ELDEN_PKG_PINS.get(pkg) == ver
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

# T89（2026-12-02）的两件自编 mesa 已于 2026-12-11 撤销：内核 a830 chip id 跟回 7.3.6 基线的
# `0x44050000`，发行版 Mesa（26.2.x 只认 …0000）直接可用 ⇒ 判据翻转：**mesa 必须是发行版原件**
# （无就地改、无本地 divert、无 hold）。自编件回来 = FAIL，因为它会挡住发行版安全更新。
# 账 = reports/divergence-convergence-20261211.md §3/§4。
MESA_DISTRO_PKGS = ['mesa-libgallium', 'libegl-mesa0']
MESA_DISTRO_PATHS = ['libgallium', 'libEGL_mesa']

# 本地件台账（T92 待办 1）：每条本地 divert 的目标路径都要登记「路径 / divert 名 / 来源报告 / 到期复核日」。
# 为什么需要：B6 原判据是「本地 divert 只有 mesa 两条」，而 phoc 上机必然再加一条 divert ⇒
# 那版判据要么恒红、要么（若放成「不许 phoc divert」）被绕过。改成「登记制」后，谁装了什么、账在哪篇报告、
# 哪天必须复核，都写在台账里；到期未复核自动升级为 FAIL（与 B7 白名单同一套自毁口径）。
LOCAL_BINS_TSV_REL = 'versions/local-bins.tsv'
LOCAL_BINS_TSV = ''        # --selftest 指向 /tmp 临时台账；空 = <ROOT>/versions/local-bins.tsv

# dpkg-divert --list 的两种行形态（LC_ALL=C，2026-12-03 设备实测原文）：
#   `local diversion of A to B`                              ← 无 --package 的本地 divert（= 我方）
#   `diversion of A to B by <pkg>`                            ← 具名 divert，包名在**行尾**
# 发版包自带的分支（usr-merge / luit / vim / dictionaries）也走后者，所以探针按「行尾包名是不是
# 已安装包」给每行打 PKG/UNOWNED 标，只有 UNOWNED 才算我方安装（例 `by elden-phoc-059-override`）。
DIVERT_LOCAL_RE = re.compile(r'^local diversion (?:of|from) (\S+) to (\S+)')
DIVERT_BY_RE = re.compile(r'^diversion (?:of|from) (\S+) to (\S+) by (\S+)$')
DIVERT_TAGS = ('PKG', 'UNOWNED', 'RAW')

# T89 之后的期望态：不再需要 pixman 软合成
SOFT_RENDER = '/etc/elden-soft-render'

# `/usr/local` 遗留件白名单（2026-12-02 用户裁决 B：分级判定 + 到期自毁）。
# 规则：只登记**具体路径/前缀/单段通配**，禁 `^/usr/local/(share|lib)` 这类宽前缀；
#       白名单外任何 phoc/phosh/stevia 件（含新出现的 gschema/bin/libexec）= FAIL。
#       到期日之后条目自动升级为 FAIL（"先清理或显式延期"）。
# 2026-12-02 22:0x 清理（T91）：layouts.json / completers/ / metainfo / 22 个与包内同字节的 .mo 已删
# （备份 /root/pre-forky/t91-20261202-220223/）。**只剩 zh_CN 一条**：`phosh-osk-stevia-common` 的
# 22 个语言里没有 zh_CN（`dpkg -L phosh-osk-stevia-common | grep zh_CN` = 0），删了中文 UI 就回退；
# 等 T49 的 11 条译文进上游/Debian 包后删这一条并清空白名单。
RESIDUE_WHITELIST = [
    {'kind': 'exact', 'pattern': '/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo',
     'reason': '包内无 zh_CN 翻译（phosh-osk-stevia-common 只有 22 个语言）；删前必须先有上游/Debian 的 zh_CN',
     'expires': '2027-03-31'},
    # 2026-12-13 r92（PITFALLS #914）：交叉编出来的 phosh 二进制把插件目录定为
    # /usr/local/lib/aarch64-linux-gnu/phosh/plugins，而 deb 把插件装到 /usr/lib/phosh/plugins
    # ⇒ 插件型快捷设置（截图/深色/热点…）全静默不生效。这里是一个 **指向包内真件的 symlink**，
    # 不是自编覆盖层；正解 = 重编 phosh 让 prefix 与安装目录一致（T132 后续），之后删这两条。
    {'kind': 'exact', 'pattern': '/usr/local/lib/aarch64-linux-gnu/phosh',
     'reason': '仅为容纳 PITFALLS #914 的两级目录（内层是包内 plugins 的 symlink，无自编件）',
     'expires': '2027-03-31'},
    {'kind': 'exact', 'pattern': '/usr/local/lib/aarch64-linux-gnu/phosh/plugins',
     'reason': '指向 /usr/lib/phosh/plugins 的 symlink：修 phosh 构建 prefix 不一致（PITFALLS #914）；不是自编件',
     'expires': '2027-03-31'},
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
echo '@@DIVERT'; dpkg-divert --list 2>&1 | while IFS= read -r d; do case "$d" in 'local diversion '*) echo "RAW|$d" ;; *' by '*) n=${d##* by }; case "$(dpkg-query -W -f='${Status}' "$n" 2>/dev/null)" in *'ok installed'*) echo "PKG|$d" ;; *) echo "UNOWNED|$d" ;; esac ;; *) echo "RAW|$d" ;; esac; done
echo '@@MESAV'; dpkg -V mesa-libgallium libegl-mesa0 2>&1
echo '@@MESAF'; ls -1 /usr/lib/aarch64-linux-gnu/libgallium-*.so 2>&1
echo '@@LOCAL'; find /usr/local -xdev \( -path '*phoc*' -o -path '*phosh*' \) -print 2>/dev/null | sort
echo '@@STATS'; find /usr/local -xdev \( -path '*phoc*' -o -path '*phosh*' \) -print 2>/dev/null | while read -r p; do stat -c '%s|%y|%n' "$p" 2>/dev/null || echo "MISSING||$p"; case "$p" in /usr/local/share/*) q="/usr/share/${p#/usr/local/share/}"; stat -c '%s|%y|%n' "$q" 2>/dev/null || echo "MISSING||$q" ;; *) echo "NOPATH||$p" ;; esac; done
echo '@@SOFTRENDER'; if [ -e /etc/elden-soft-render ]; then echo present; else echo absent; fi
echo '@@ROUTE'; if [ -f /etc/denial/session.conf ]; then echo denial; else echo phosh; fi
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


def local_bins_tsv():
    return LOCAL_BINS_TSV or os.path.join(ROOT, LOCAL_BINS_TSV_REL)


def load_local_bins(rep):
    """versions/local-bins.tsv → {path: (divert, source, reexpire)}；缺失/结构坏 ⇒ None（已判 FAIL）。

    诚实口径：台账缺失不是 SKIP 也不是 PASS —— 没有台账时「已登记」无从谈起，所以直接 FAIL。
    """
    p = local_bins_tsv()
    if not os.path.isfile(p):
        rep.bad('缺本地件台账 %s（本地 divert 未登记即 FAIL：台账缺失不能当无事）—— 按表头 '
                'path/divert/source/reexpire 建表并逐条登记' % LOCAL_BINS_TSV_REL)
        return None
    rows = {}
    header_seen = False
    with open(p, 'r', encoding='utf-8', errors='replace') as f:
        for no, ln in enumerate(f, 1):
            ln = ln.rstrip('\n')
            if not ln.strip() or ln.lstrip().startswith('#'):
                continue
            cols = [c.strip() for c in ln.split('\t')]
            if not header_seen:
                header_seen = True
                if cols[:1] == ['path'] and len(cols) == 4:
                    continue
                rep.bad('%s 首行不是 4 列表头（path/divert/source/reexpire）：%r'
                        % (LOCAL_BINS_TSV_REL, ln[:80]))
                return None
            if len(cols) != 4:
                rep.bad('%s:%d 不是 4 列（path/divert/source/reexpire）：%r'
                        % (LOCAL_BINS_TSV_REL, no, ln[:80]))
                continue
            path, div, src, exp = cols
            if not path.startswith('/'):
                rep.bad('%s:%d 的 path 不是绝对路径：%r' % (LOCAL_BINS_TSV_REL, no, path))
                continue
            if read_repo(src) is None:
                rep.bad('%s:%d 的来源报告不存在：%r（登记必须指向仓内真实报告，%s）'
                        % (LOCAL_BINS_TSV_REL, no, src, path))
                continue
            try:
                expd = datetime.date.fromisoformat(exp)
            except ValueError:
                rep.bad('%s:%d 的到期日不是 YYYY-MM-DD：%r（%s）'
                        % (LOCAL_BINS_TSV_REL, no, exp, path))
                continue
            if path in rows:
                rep.bad('%s:%d 重复登记 %s' % (LOCAL_BINS_TSV_REL, no, path))
                continue
            rows[path] = (div, src, expd)
    if not header_seen:
        rep.bad('%s 没有任何表头/条目（空白账本不能证明「已登记」）' % LOCAL_BINS_TSV_REL)
        return None
    return rows


def parse_diverts(lines):
    """@@DIVERT 段 → [(from_path, to_path, divert 名, 原行)]，只含「本地 divert」。

    是本地 = `local diversion …`（无 `--package`），或 `diversion of A to B by <name>` 而 `<name>` 不是
    已安装包（探针已用 dpkg-query 打过 UNOWNED 标；`PKG|` 行是发版包自带，usr-merge/luit/dictionaries 等，
    不归我们管）。不带标记的裸行（旧桩数据/旧探针输出）按文本形态判，照旧只认 `local diversion`。
    """
    ours = []
    for ln in lines:
        tag, sep, rest = ln.partition('|')
        raw = rest if (sep and tag in DIVERT_TAGS) else ln
        if not raw.strip() or (tag == 'PKG' and sep):
            continue
        m = DIVERT_LOCAL_RE.match(raw)
        if m:
            ours.append((m.group(1), m.group(2), 'local', raw))
            continue
        m = DIVERT_BY_RE.match(raw)
        if m:
            ours.append((m.group(1), m.group(2), m.group(3), raw))
    return ours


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

    # A3 mesa 判据的出处可读（2026-12-11 起不再有钉值，判据 = 「必须是发行版原件」）
    t89 = read_repo(T89)
    if t89 is None:
        rep.bad('缺 %s（mesa 判据的由来，规则不能只写在门里）' % T89)
    elif '撤销' not in t89:
        rep.bad('%s 未记录 2026-12-11 的自编 mesa 撤销（一侧被手改，先对齐再判）' % T89)
    else:
        rep.ok('mesa 判据（发行版原件）与 %s 的撤销记录一致' % T89)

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
              if p in rows and not _version_ok(p, rows[p][0])]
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

    # mesa：必须是发行版原件（2026-12-11 起，T89 的自编件已撤销）
    mout = [ln for ln in sec.get('MESAV', []) if ln.strip()]
    if mout:
        rep.bad('mesa 包内文件被就地改（dpkg -V 有输出，自编件回来了）：%s' % ' ⏎ '.join(mout[:3]))
    else:
        rep.ok('dpkg -V %s 无输出（发行版原件）' % ' '.join(MESA_DISTRO_PKGS))
    mgal = [ln.strip() for ln in sec.get('MESAF', []) if ln.strip().startswith('/usr/lib')]
    if mgal:
        rep.ok('libgallium 在盘：%s' % os.path.basename(mgal[0]))
    else:
        rep.bad('取不到 libgallium-*.so（Mesa 被卸了？会话会退化成无 GPU）')

    holds = [ln.strip() for ln in sec.get('HOLDS', []) if ln.strip()]
    bad_hold = [p for p in MESA_DISTRO_PKGS if p in holds]
    if bad_hold:
        rep.bad('apt-mark showhold 仍 hold 着 %s（T89 自编 mesa 已撤销；hold 会挡住发行版安全更新）'
                % ' '.join(bad_hold))
    else:
        rep.ok('mesa 两包未被 hold（吃发行版安全更新）')

    nohold_elden = [p for p in HOLD_REQUIRED_ELDEN if p not in holds]
    if nohold_elden:
        rep.bad('自编 phosh 未 hold：%s（缺 hold ⇒ 下次 apt 升级把 reclaim 补丁件冲掉，'
                '正是 2026-12-09 自动旋转失效的成因；复核到期 %s）'
                % (' '.join(nohold_elden), ELDEN_PIN_DUE))
    else:
        rep.ok('apt-mark showhold 含自编件 %s（复核到期 %s）'
               % (' '.join(HOLD_REQUIRED_ELDEN), ELDEN_PIN_DUE))

    divert = sec.get('DIVERT', [])
    ours = parse_diverts(divert)
    divert_paths = [from_path for from_path, _to, _name, _raw in ours]
    bad_div = [p for p in divert_paths if any(k in p for k in MESA_DISTRO_PATHS)]
    if bad_div:
        rep.bad('仍有 mesa 本地 divert：%s（T89 自编件已撤销，divert 在位 = 自编件回来了）'
                % ' '.join(os.path.basename(p) for p in bad_div))
    else:
        rep.ok('无 mesa 本地 divert（发行版原件）')

    # 本地 divert 登记制（T92 待办 1）：登记者 WARN + 到期日，未登记/过期/台账缺失 = FAIL
    ledger = load_local_bins(rep)
    if ledger is not None:
        unreg, expired, fine = [], [], []
        for path, _to, name, raw in ours:
            row = ledger.get(path)
            if row is None:
                unreg.append((path, name, raw))
            elif TODAY > row[2]:
                expired.append((path, name, row[1], row[2]))
            else:
                fine.append((path, name, row[0], row[1], row[2]))
        for path, name, raw in unreg:
            rep.bad('本地 divert 未在 %s 登记：%s（divert 名 %s；dpkg-divert 原文：%s）—— '
                    '未登记即 FAIL：先按 path/divert/source/reexpire 登记再上机'
                    % (LOCAL_BINS_TSV_REL, path, name, raw))
        for path, _name, src, exp in expired:
            rep.bad('本地 divert 台账条目已过期 %d 天（到期 %s）：%s ← %s —— 重新复核并改到期日，'
                    '或撤 divert 回发行版件'
                    % ((TODAY - exp).days, exp.isoformat(), path, src))
        for path, dev_name, led_name, src, exp in fine:
            rep.warnf('本地 divert 已登记且未过期（到期 %s，剩 %d 天，divert 名 %s）：%s ← %s'
                      % (exp.isoformat(), (exp - TODAY).days, dev_name, path, src))
            if led_name != dev_name:
                rep.warnf('台账 divert 名列与设备不符：%s（台账 %r / 设备 %r）—— 只改台账那一列即可'
                          % (path, led_name, dev_name))
        if not ours:
            rep.ok('设备无本地 divert（%s 现有 %d 条登记，本轮无待判条目）'
                   % (LOCAL_BINS_TSV_REL, len(ledger)))
        elif not unreg and not expired:
            rep.info('本地 divert 共 %d 条，全部已登记且未过期（地图 %s）'
                     % (len(ours), LOCAL_BINS_TSV_REL))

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
        # 只有在包内**确有**同名件时才谈「遮蔽」；zh_CN 这类包内根本没有的语言不算遮蔽（是缺失补丁）
        note = SHADOW_NOTE if (twin and fmt_stat(stats, twin) != '缺失') else '包内无同名件 ⇒ 不构成遮蔽（是包缺这条数据）'
        rep.warnf('白名单遗留件 ×%d（到期 %s，剩 %d 天）：%s —— 例 %s → 包内 %s；%s；理由：%s'
                  % (len(paths), e['expires'], (datetime.date.fromisoformat(e['expires']) - TODAY).days,
                     e['pattern'], fmt_stat(stats, sample), twin_txt,
                     note, e['reason']))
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
    route = '\n'.join(sec.get('ROUTE', [])).strip()
    if route == 'denial':
        rep.warnf('SKIP 设备当前为 Denial 路线（/etc/denial/session.conf 在）：本门是 phosh/forky 基线，不适用；'
                  'Denial 验收见 archive/20261219-denial-line/denial-mobile-elden-20261218.md（静态判据仍已跑完）')
        return
    check_device(rep, sec)


# ---------------------------------------------------------------- 反作弊自检（桩数据）
# 桩 = 2026-12-11 真机快照（r71 起 phosh 换我方 ABI21 件；r79 起降回 `+b1+elden7`）并 hold
#      ⇒ "好件"的定义随之更新）。去掉重复的 locale 行，保留每类 1–2 条。改动这里 = 改"好件"的定义。
FIXTURE = {
    'DEBIAN_VERSION': ['forky/sid'],
    'PKGS': ['phoc|0.59.0-1|install ok installed',
             'phosh|0.59.0-1+b1+elden7|install ok installed',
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
    # 2026-12-11：自编 mesa 已撤销 ⇒ 好件里不许再出现 mesa 包的 hold
    'HOLDS': ['iio-sensor-proxy', 'libssc2', 'libssc-bin', 'phosh', 'phosh-common'],
    # 探针自 2026-12-03 起给每行打标：RAW|（`local diversion …`，即我方无 --package 的）、
    # UNOWNED|（具名但行尾包名不是已安装包 ⇒ 我方具名安装）、PKG|（发版包自己的 divert，不归我们管）。
    # 好件 = 只有一条 base-files 发行版 divert（2026-12-11 起 mesa 不再有本地 divert）
    'DIVERT': ['PKG|diversion of /lib64 to /.lib64.usr-is-merged by base-files'],
    'MESAV': [],
    'MESAF': ['/usr/lib/aarch64-linux-gnu/libgallium-26.2.8-2.so'],
    # 2026-12-02 22:0x 清理后的真机态：只剩 zh_CN 一个 .mo（包内无该语言 ⇒ 无遮蔽）
    'LOCAL': ['/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo'],
    'STATS': ['1014|2026-11-29 14:29:53.000000000 +0800|'
              '/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo',
              'MISSING||/usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo'],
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


def run_case(sec, today=None, ledger=None):
    """在一份桩数据上跑设备判据，返回 (fail数, warn数, 行)。"""
    rep = Report()
    saved = globals()['TODAY']
    saved_ledger = globals()['LOCAL_BINS_TSV']
    if today is not None:
        globals()['TODAY'] = today
    if ledger is not None:
        globals()['LOCAL_BINS_TSV'] = ledger
    try:
        evaluate(rep, sec)
    finally:
        globals()['TODAY'] = saved
        globals()['LOCAL_BINS_TSV'] = saved_ledger
    return rep.fail, rep.warn, rep.lines


def selftest_ledger(dirpath, name, rows):
    """--selftest 用的临时台账（写 tmpdir，不碰仓内 versions/local-bins.tsv）。"""
    p = os.path.join(dirpath, name)
    with open(p, 'w', encoding='utf-8') as f:
        f.write('path\tdivert\tsource\treexpire\n')
        for r in rows:
            f.write('\t'.join(r) + '\n')
    return p


def selftest():
    print('\n== 43-selftest 反作弊（坏件必红 / 好件必绿 / 白名单与本地件台账都不是无底洞 / 离线不许 PASS） ==')
    hits = 0
    total = 0
    tmpdir = tempfile.mkdtemp(prefix='doctor43-selftest.')
    # 临时台账（不碰仓内 versions/local-bins.tsv）：source 列用 A4 已在用的真报告，证「来源报告必须存在」
    phoc_divert = ('UNOWNED|diversion of /usr/bin/phoc to /usr/bin/phoc.dpkg-dist '
                   'by elden-phoc-059-override')
    good_ledger = selftest_ledger(tmpdir, 'good.tsv', [])
    phoc_ok_ledger = selftest_ledger(tmpdir, 'phoc-ok.tsv',
                                     [('/usr/bin/phoc', 'elden-phoc-059-override',
                                       REPORT, '2027-03-31')])
    phoc_expired_ledger = selftest_ledger(tmpdir, 'phoc-expired.tsv',
                                          [('/usr/bin/phoc', 'elden-phoc-059-override',
                                            REPORT, '2026-01-01')])
    saved_ledger = globals()['LOCAL_BINS_TSV']
    globals()['LOCAL_BINS_TSV'] = good_ledger

    def case(label, sec, want, today=None, expect_fail=True, ledger=None, kind='[FAIL]'):
        nonlocal hits, total
        total += 1
        f, w, lines = run_case(sec, today, ledger)
        got = [l for l in lines if kind in l and want in l]
        if expect_fail:
            if got:
                print('  SELFTEST ok   %s ⇒ 抓到了：%s' % (label, got[0].strip()))
                hits += 1
            else:
                print('  SELFTEST FAIL %s ⇒ 漏过（FAIL=%d WARN=%d）' % (label, f, w))
        else:
            if f == 0 and (bool(got) if want else True):
                print('  SELFTEST ok   %s ⇒ FAIL=0（WARN=%d）%s'
                      % (label, w, ('：' + got[0].strip()) if got else ''))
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
    # ③ 自编 mesa 回来（三条路各来一发，2026-12-11 判据翻转后的阴性对照）
    case('mesa 包内文件被就地改（dpkg -V 有输出）',
         fixture(overrides={'MESAV': ['??5??????   /usr/lib/aarch64-linux-gnu/libgallium-26.2.8-2.so']}),
         '自编件回来了')
    case('mesa 被 hold（挡住发行版安全更新）',
         fixture(overrides={'HOLDS': FIXTURE['HOLDS'] + ['mesa-libgallium']}),
         '仍 hold 着')
    case('mesa 本地 divert 回来',
         fixture(overrides={'DIVERT': FIXTURE['DIVERT'] + [
             'RAW|local diversion of /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 '
             'to /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0.dpkg-dist']}),
         '仍有 mesa 本地 divert')
    # ④ 白名单不是无底洞：未登记的 stevia 件必须 FAIL
    case('未登记 /usr/local stevia 件',
         fixture(extra_local=['/usr/local/share/phosh-osk-stevia/ime.json']),
         '未登记的桌面栈件')
    # ⑤ 白名单过期 ⇒ 升级为 FAIL（到期 2027-03-31）
    total += 1
    _f, _w, _lines = run_whitelist(datetime.date(2027, 4, 1))
    _hit = [l for l in _lines if '[FAIL]' in l and '过期' in l]
    if _hit:
        print('  SELFTEST ok   白名单过期（--now 2027-04-01）⇒ 抓到了：%s' % _hit[0].strip())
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
    # ⑥b 自编 phosh：注册版本必须绿（否则装了我们自己的件就永远红 = 死门）
    _pkgs_elden = ['phoc|0.59.0-1|install ok installed',
                   'phosh|0.59.0-1+b1+elden7|install ok installed',
                   'phosh-mobile-settings|0.59.0-1|install ok installed',
                   'phosh-osk-stevia|0.59.0-1|install ok installed',
                   'phosh-tour|0.59.0-1|install ok installed']
    case('自编 phosh 已注册（+b1+elden7）⇒ 不许红',
         fixture(overrides={'PKGS': _pkgs_elden,
                            'HOLDS': FIXTURE['HOLDS'] + HOLD_REQUIRED_ELDEN}),
         '', expect_fail=False)
    # ⑥c 未注册的 elden 版本（换了件没登记）⇒ 必须红
    case('自编 phosh 未注册版本（+elden9）',
         fixture(overrides={'PKGS': [p.replace('+elden7', '+elden9') for p in _pkgs_elden],
                            'HOLDS': FIXTURE['HOLDS'] + HOLD_REQUIRED_ELDEN}),
         '版本偏离')
    # ⑥d 注册版本但在 hold 面掉了 ⇒ 必须红
    case('自编 phosh 掉了 hold',
         fixture(overrides={'PKGS': _pkgs_elden,
                            'HOLDS': [h for h in FIXTURE['HOLDS'] if h not in HOLD_REQUIRED_ELDEN]}),
         '未 hold')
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

    # ⑨ T92：本地 divert（phoc 形态，具名 --package 且名字不是已安装包）未登记 ⇒ 必须 FAIL
    case('未登记的本地 divert（/usr/bin/phoc，elden-phoc-059-override）',
         fixture(overrides={'DIVERT': FIXTURE['DIVERT'] + [phoc_divert]}),
         '未在 versions/local-bins.tsv 登记')
    # ⑩ 已登记且未过期 ⇒ 只许 WARN（否则 "装了 phoc 就永远红" = 死门，人会去把门删了）
    case('已登记未过期的本地 divert ⇒ WARN',
         fixture(overrides={'DIVERT': FIXTURE['DIVERT'] + [phoc_divert]}),
         '已登记且未过期', expect_fail=False, ledger=phoc_ok_ledger, kind='[warn]')
    # ⑪ 台账条目已过到期日 ⇒ 升级为 FAIL（不依赖人记得复核）
    case('台账条目已过期 ⇒ FAIL',
         fixture(overrides={'DIVERT': FIXTURE['DIVERT'] + [phoc_divert]}),
         '台账条目已过期', ledger=phoc_expired_ledger)
    # ⑫ 台账文件缺失 ⇒ FAIL（诚实：没有台账就无法判「已登记」，不许 SKIP/PASS）
    case('台账文件缺失 ⇒ FAIL', fixture(), '缺本地件台账',
         ledger=os.path.join(tmpdir, 'absent.tsv'))

    globals()['LOCAL_BINS_TSV'] = saved_ledger
    shutil.rmtree(tmpdir, ignore_errors=True)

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
