#!/usr/bin/env python3
"""45-user-display-leak.py — check-doctor §45：本项目工具链的 GUI 客户端不得连在用户图形会话上。

立此节的原因（2026-12-04，T105 P1 / ATL 真实 APK 验证，PITFALLS #833）：
  lane C 的**侦察探针**（`/tmp/atl-recon/probe.sh`、`probe2.sh`，不是交付夹具）裸跑
  `timeout -k 5 40 ~/.local/atl-20261204/bin/android-translation-layer <apk>`，脚本里只写了
  `LD_LIBRARY_PATH`/`ANDROID_DATA`/`ANDROID_APP_DATA_DIR`，**没有** `vscreen`、**没有** `unset WAYLAND_DISPLAY`。
  pi 会话本身跑在用户图形会话里 ⇒ 每条 bash 工具调用都自带 `WAYLAND_DISPLAY=wayland-0` /
  `DISPLAY=:0` ⇒ GTK4 的 ATL 把窗口直接建到**用户真实桌面**并抢焦点（日志 `hasFocus: true`）。
  当时的纪律只写在派单文字里（「严禁在 `:0` 建可见窗口」），「只是探一下」被理解成不受约束
  ⇒ 纪律必须变成会红的检查。本节 = 全局规则 16（唯一入口 `vscreen`）的机检化。
  事故全链 = `PITFALLS/sessions/833-子代理探针继承WAYLAND_DISPLAY弹到用户桌面.md`；
  判据表 / 三态实测 / 标定读数 / 盲区 = `archive/20261219-reports-old/gate-user-display-leak-20261204.md`。

★ 一处**实测推翻任务书**的口径修正（数字与复现命令在报告 §3）：
  任务书把「`/proc/<pid>/cwd` 在仓库内」当作可信度最高的 provenance。本机实测：pi 自身的
  node 会话、它起的每一条 `bash`/`timeout`/`python3`、以及 limbus-auto / lobcorp-remake-rs 的
  harness 都满足「cwd 在仓库内 + WAYLAND_DISPLAY=wayland-0 + DISPLAY=:0」（现查 30+ 个活进程），
  因为 shell 本身就继承用户会话的 env。把它当判决 provenance ⇒ `check-doctor --fast` 恒红 ⇒
  门在第一轮就被关掉（比没门更糟）。因此本门：
    · **判决 provenance = ②/②b/③/④**（见 A1）；
    · **cwd 在仓库内只作报表证据**（打印在 `cwd=` 字段，不参与判决）；
    · 用户自己的桌面客户端（无②②b③④）与宿主会话自身（mutter/gnome-shell/Xwayland/宿主 sway）
      一律排除并计数。

判据（两层，每层都能给出「会绿 / 会红 / 不可判」三态）：
  A 运行时检测（默认档；只读 /proc，实测 <0.05 s ⇒ 进 FAST）
    A1 会红：本用户进程 env 里 `WAYLAND_DISPLAY=wayland-0` **或** `DISPLAY=:0`（宿主桌面 socket；
       `vscreen` 每 profile 用独立 `XDG_RUNTIME_DIR`（/tmp/vscreen/<p>/run，其下独立 wayland-N）
       + 独立 Xwayland `:N` ⇒ 两个值都对不上），**且**满足任一判决 provenance：
         ② env `ANDROID_DATA` / `ANDROID_APP_DATA_DIR` / `ANDROID_ROOT` 落在仓库或 `~/.local/atl-*`
            （#833 现场探针显式写了前两条；这三条是 ATL harness 的形状，用户桌面进程不会有）
         ②b `HOME` / `XDG_RUNTIME_DIR` 被**显式改到**项目/虚拟屏运行态（≠ 真实家目录、≠ /run/user/<uid>）
            —— 等真实家目录 = 用户自己会话的形状 ⇒ 不算，否则全桌面的 GUI 都被判决
         ③ exe 在 `~/.local/atl-*` 或项目树内；或 argv0/argv 含项目产物路径
            （`<…>/y700-elden/out|build/…`、`~/.local/atl-*/…`、`out|build/…/android-translation-layer`）
            —— argv 这条同时覆盖「脚本类客户端」：`/bin/sh` 的 exe 认不出身份，只有 cmdline 认得出
         ④ argv 里出现本项目会建窗的二进制名（`android-translation-layer` / `wine` / `weston` …）
       报表证据（不判决）：`cwd=` 是否在仓库内 —— 复核时用来判断这条命中大概是谁起的。
       排除（计数，不静默丢）：宿主会话自身（comm ∈ SESSION_COMMS 或 `Xwayland*`）、祖先进程
       （门自己与被 `bash -c` 调用的父 shell）、自身/祖先 cmdline 里出现本门文件名
       （`--selftest` 的父 `bash -c` 字面量含本门路径，否则门把自己的反例当现场泄漏）。
       判定：有命中 ⇒ 逐条 FAIL（pid / exe / cwd / 两条 env 值 / provenance）；
             无命中且 scanned>0 ⇒ ok；scanned=0 ⇒ `[warn] SKIP 不可判`（**不判 PASS**）。
    A2 反向观测（只 WARN 不 FAIL）：**已经在 vscreen 里**（`VSCREEN_PROFILE` 已设）却仍带
       `WAYLAND_DISPLAY=wayland-0` ⇒ 合成器把自己 socket 的名字 export 给了子进程，
       `vscreen exec` 里 `unset` 过也会被继承回来 ⇒ 这类进程仍可能走 wayland 那条路打到用户会话。
       现状拦不住 ⇒ 先立观测（等 lane C 的 `scripts/atl-run.sh` 收口后再升 FAIL，见报告 §5）。
  B 静态扫描（默认档，只读仓内文本，实测 ~0.7 s）
    B1 语料：`scripts/**/*.sh`、`scripts/**/*.py`、`.pi/skills/**/SKILL.md`、`.pi/plans/**/*.md`
       （派单文字与探针脚本是裸跑命令最容易写出来的两处 —— #833 的教训正是「文字纪律不算约束」）。
       语料为空 ⇒ SKIP 且**不判 PASS**。
    B2 会红：出现「建窗命令行」而**同一行 ±3 行内没有** `vscreen` / `env -u WAYLAND_DISPLAY` /
       `unset WAYLAND_DISPLAY` / `xvfb-run`，且文件级没有隔离/非宿主声明。建窗命令行 = 三种 token：
         atl —— 路径形如 `<前缀>/bin/android-translation-layer`（变量、字面量、项目产物路径都算；
                就是 #833 的形状）
         hostbin —— 处在**命令位**的桌面二进制：行首 / `;` `&` `|` `(` / 反引号 / shell 关键字之后，
                允许可选 `VAR=值` 前缀与可选路径前缀。★ `phoc`/`phosh`/`foot` **不在**判决集合里
                （标定：本仓 65 个脚本含 `phoc`、12 个含 `foot`，全是「设备侧进程名 / 上游仓名 /
                 包名 / 取值」形状，没有一条是宿主建窗 ⇒ 放进去 = 上百条噪音 = 门被关掉）
         apk —— **带路径**的 `*.apk`（裸词 `.apk` 不算，见 B4）
       非命令行（`#`/`//`/`*`/`<!--`/markdown 引用块与表格行）不判定；hostbin 命中但整行含中文散文
       标点（`。；！？」（）`、`phoc!829` 那类上游引用形状）⇒ 计入「散文行」统计，不判红。
    B3 抑制（全部计入统计，不静默放过；顺序 = 行内注记 → ±3 行隔离 → 文件级非宿主 → 文件级隔离）：
         · `# display-leak-ok: <理由>` ⇒ SKIP 并逐条打印（无「理由」= 不放行，仍红）
         · ±3 行内有隔离手段 ⇒ 计入「已隔离」
         · 文件级出现远程/构建/设备侧/进程探测标志（ssh/adb/device-ctl/dpkg/zipfile/aapt2/meson/
           pidof/`phoc.ini`/`DSI-1`… 或头 6 KB、路径自报设备件 `在设备上`/`设备侧`/`TB322FC`…）
           ⇒ 计入「非宿主图形会话」（设备侧 `WAYLAND_DISPLAY=wayland-0` 是平板自己的会话，
             与用户 `:0` 无关：`scripts/gtk4-row-probe.sh`、`scripts/waydroid-*-start.sh` 就是这类）
         · 文件级出现 `vscreen` / `env -u WAYLAND_DISPLAY` ⇒ 计入「文件级隔离声明」
           （`scripts/atl-run.sh` 正是这类：真正跑 ATL 的内层自带隔离断言，
            `android-translation-layer` 只以变量赋值/文件头形状出现）
    B4 允许清单（ALLOW 常量，逐条带理由）+ 恒不判定的形态：
         裸词 `.apk`（`f.endswith('.apk')`、`*.apk-new`）、URL 里的 `Mobian/phosh`、
         报告文件名里的 `phoc`、`--target foot` 之类取值 ⇒ 靠「命令位前缀」+「apk 必须带路径」+
         「散文行不算命令行」三条收住。标定读数（同一套正则；报告 §3 附复现命令）：
           真树 564 个文件 ⇒ **红 0**；把本门与夹具目录移出允许清单、并在同一棵 /tmp 副本树里
           放进 `atl-run.sh`/`osk-flows.sh`/`gtk4-row-probe.sh`/`gesture-apk-flows.sh`/
           `net-selfheal.sh`/`android-assets-extract-*.py`/`greetd-initial-session.sh`/
           `start-desktop.sh`/`scale.sh`/`wd-ctl.sh` 等曾被误报的件 ⇒ 仍 **红 1**
           （只有造出来的 `run_app "$ROOT/out/apk/tiny.apk"`）；
           夹具 `fixture-bare.sh` ⇒ 红，`fixture-wrapped.sh` ⇒ 绿。
         允许清单为空 = 反假绿红线 ⇒ FAIL（判据被改坏到一条都不命中时门不能静默变绿）。
  C 接线与文档（防「门写了没人跑」与「判据只活在脚本里」）
    C1 `scripts/check-doctor.sh` 的 ALL 含本文件；C2 FAST 含本文件（缺 ⇒ WARN 并说明）
    C3 允许清单每条必须有理由，且清单非空
    C4 修复指针 `~/bin/vscreen` 在机（不在 ⇒ WARN：换机口径）
    C5 报告在（缺 ⇒ FAIL）；C6 #833 正文在（缺 ⇒ WARN：指针会悬空）

三态退出码（口径同 §43/§44 与技能 acceptance-gate-design 第 3/3b 条）：
  0 = 各层都绿（可带 SKIP/WARN 行）｜1 = 有 FAIL｜2 = 用法错误（`--runtime` + `--static` 同给）
      或判据正则自身编译不过（正则失配 = B 层恒绿，直接以 rc=2 响）
  「不可判」不占退出码：A 层 /proc 读不到、B 层语料为空 ⇒ `[warn] SKIP <原因>`，rc=0 但打印计数。

反作弊（`--selftest`，只读真仓 + /tmp 副本，**零写仓**；夹具进程一律 `setsid` + 记 pid + `kill`，
且 cwd 恒在 /tmp：在仓库子树里造正例夹具 = 让每次 doctor 的 A 层自己被自己判红）：17 条断言 ——
  ①B1 真树语料非空且**红 0**（真树不绿 = 判据已坏，先修判据或登记注记）；
  ②B1 语料缺失 ⇒ SKIP 且「无命中」不判 PASS；③B2 裸跑 atl ⇒ 红并点名文件行号；
  ④B2 同一条命令套 `vscreen exec` + `env -u` ⇒ 放行；⑤`# display-leak-ok: 理由` ⇒ 放行且计入 SKIP；
  ⑥注记缺理由 ⇒ 仍红且不进 SKIP；⑦设备侧件（`grim` + `ssh` 同文件）⇒ 不误报；
  ⑧带路径的 `.apk` ⇒ 抓到；⑨裸词 `.apk` ⇒ 不误报；⑩中文散文行里的 `` `grim` `` ⇒ 不误报；
  ⑪C1 接线副本：ALL 去掉本门 ⇒ FAIL；⑫A1 正例（`WAYLAND_DISPLAY=wayland-0` + argv 含
  ATL 前缀/`android-translation-layer`）⇒ 红；⑬A1 阴性控制（同 env、argv 无项目形状、
  HOME=真实家目录）⇒ 不命中（provenance 不是装饰）；⑭A1 `DISPLAY=:0` 而无 `WAYLAND_DISPLAY`
  ⇒ 仍命中（不只认 wayland 一条）；⑮A2 反向观测（`VSCREEN_PROFILE` + `wayland-0`）⇒ WARN 不 FAIL；
  ⑯A1 scanned=0 ⇒ SKIP 而非 PASS（`A1_SKIP_SCAN=1` 强制走「读不到」分支）；
  ⑰夹具进程零残留（自检末尾现查，残留 ⇒ SELFTEST FAIL）。

用法：
  scripts/doctor/45-user-display-leak.py               # A+B+C 默认档（人读，doctor 输出格式）
  scripts/doctor/45-user-display-leak.py --runtime     # 只跑 A（A1+A2）
  scripts/doctor/45-user-display-leak.py --static      # 只跑 B
  scripts/doctor/45-user-display-leak.py --selftest    # 只跑反作弊（红/绿两态都实测）
  scripts/doctor/45-user-display-leak.py --no-selftest # 只跑判据
  scripts/doctor/45-user-display-leak.py --root DIR    # 指定仓库根
  scripts/doctor/45-user-display-leak.py --dump-red    # 报表：B 层所有 token 命中（含被抑制的）
环境变量：ROOT（仓库根，缺省 = 本文件上两级）；ATL_HOME_GLOB（自检把 ATL 前缀指到 /tmp）；
A1_SKIP_SCAN=1（**演示/自检用**：强制把所有进程的 environ 当读不到 ⇒ 实测 A1 的「不可判」态，
判据本身不变；正常跑绝不要设）。
"""
import glob
import os
import re
import signal
import subprocess
import sys
import tempfile
import time

ARGV = sys.argv[1:]
SELFDIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('ROOT') or os.path.abspath(os.path.join(SELFDIR, '..', '..'))
if '--root' in ARGV:
    ROOT = os.path.abspath(ARGV[ARGV.index('--root') + 1])
RUNTIME = '--runtime' in ARGV
STATIC = '--static' in ARGV
SELFTEST = '--selftest' in ARGV
NO_SELFTEST = '--no-selftest' in ARGV
DUMP_RED = '--dump-red' in ARGV
if RUNTIME and STATIC:
    print('  [FAIL] --runtime 与 --static 互斥（默认跑 A+B+C）')
    sys.exit(2)
BOTH = not RUNTIME and not STATIC

GATE = '45-user-display-leak.py'
CHECK_DOCTOR = 'scripts/check-doctor.sh'
REPORT = 'archive/20261219-reports-old/gate-user-display-leak-20261204.md'
PITFALL_DOC = 'PITFALLS/sessions/833-子代理探针继承WAYLAND_DISPLAY弹到用户桌面.md'
VSCREEN = os.path.expanduser('~/bin/vscreen')

# ---------------------------------------------------------------- A 层常量
# 宿主（用户）图形会话的 socket 值 —— #833 现场读数。
USER_WAYLAND = {'wayland-0'}
USER_X11 = {':0'}

# 宿主会话自身/合成器：它们**本该**拥有 :0 ⇒ 排除（计数，不静默丢）。
SESSION_COMMS = {
    'mutter', 'mutter-x11-frag', 'gnome-shell', 'gnome-session', 'gnome-session-b',
    'Xorg', 'Xvfb', 'sway', 'swaybg', 'weston', 'cage', 'kscreen',
    'phoc', 'phosh', 'gjs', 'greetd', 'greetd-wl', 'gdm-session-worker',
    'systemd', 'pipewire', 'wireplumber', 'xdg-desktop-por', 'portal',
}

ATL_HOME_GLOB = os.environ.get('ATL_HOME_GLOB') or os.path.expanduser('~/.local/atl-*')
REAL_HOME = os.path.realpath(os.path.expanduser('~'))
REAL_RUNTIME = '/run/user/%s' % os.getuid()
# 可信度②：ATL harness 必设的变量（#833 现场探针写了前两条），用户桌面进程不会有
ATL_ENV_VARS = ('ANDROID_DATA', 'ANDROID_APP_DATA_DIR', 'ANDROID_ROOT')
# 可信度③：项目产物 / ATL 前缀路径形状
PROJ_PATH_RE = re.compile(r'''(?:^|[\s"'=:(])
    (?:/home/[^/\s"']+/\.local/atl-[\w.-]+
      |/[\w./-]*\b(?:y700-elden)/(?:out|build)/
      |\b(?:out|build)/[\w./-]*android-translation-layer)''', re.X)

# 本项目会建窗的二进制（A 层④与 B 层 hostbin 共用一份拼写）
WINDOW_BINS = [
    'android-translation-layer',            # #833 主角（GTK4）
    'weston', 'cage', 'Xvfb', 'Xephyr',
    'wine', 'wine64', 'winetricks', 'wlfreerdp',
    'gnome-control-center', 'gtk4-demo', 'gtk4-demo-icons', 'gtk3-widget-factory', 'gtk-launch',
    'grim', 'slurp', 'wayland-info', 'xdpyinfo', 'wlr-randr', 'wtype', 'ydotool',
]
# ★ `phoc` / `phosh` / `foot` 不在判决 token 里（理由见模块头 B2 的标定说明）。

# 命令位前缀。分两段写：第二段是「可选路径前缀」，两段各自括号自平衡
# （本文件曾因单段字面量括号不平衡连续编译失败三次 ⇒ 拼接后立刻 re.compile 自检）。
_CMD_PRE_HEAD = (r'(?:^|[;&|(]|\$\(\s*|`|'
                 r'\b(?:if|while|for|do|then|else|elif|time|nohup|setsid|command|exec|env|timeout|'
                 r'stdbuf|nice|taskset|ssh|sshpass|bash|sh|dash|zsh)\b)\s*'
                 r'(?:[\w.+-]+=[^\s|;&)]*\s+)*')
_CMD_PRE_PATH = r'(?:[\w.+-]*/|[\w.+-]*\$[\w.+-]*/)?'
_CMD_PRE = _CMD_PRE_HEAD + _CMD_PRE_PATH

_RE_WINDOW_BIN = None          # 文件末尾统一编译；失败 ⇒ rc=2
_RE_ATL_BIN = None
_RE_APK_ARG = None
_RE_BIN_ANY = None

# 隔离手段（行级与文件级同一条，口径唯一）
_RE_ISOLATE = re.compile(r'(?:^|[/\s-])vscreen\b|env\s+-u\s+WAYLAND_DISPLAY|'
                         r'unset\s+WAYLAND_DISPLAY|xvfb-run')
_RE_OK_ANNOT = re.compile(r'display-leak-ok:\s*(\S.*)$')
_RE_OK_NEEDLE = re.compile(r'display-leak-ok:')
# 非宿主图形会话（设备侧 / 构建 / 解析 / 进程名探测类）：文件级抑制
_RE_REMOTE = re.compile(
    r'\b(?:ssh|scp|sftp|sshpass|adb|fastboot|device-ctl|dev-ctl|debugfs|ZipFile|zipfile|'
    r'aapt2|apksigner|keytool|dpkg|apt|podman|docker|chroot|meson|ninja|rsync|tar|losetup|'
    r'cc|clang|gcc|pidof|pgrep|pkill|systemctl|gdbus|gsettings|pulseaudio|amixer)\b'
    r'|\$\{?SSH\b|"\$\{SSH\[@\]\}"|\$\{?DC\}?\b|\$\{?TAB\b|device-window-collect|\$AU\s|'
    r'system_a\.img|phoc\.ini|phosh-osk|DSI-1', re.I)
_RE_DEVICE_DOC = re.compile(r'在设备上|设备侧|设备上|on the device|on-device|TB322FC|'
                            r'Run on the device|RUN ON DEVICE', re.I)
_RE_COMMENT_LINE = re.compile(r'^\s*(?:#|//|\*|<!--|>|\|)')
# 散文行（上游引用 `` `phoc!829` ``、中文标点）里的窗口二进制名不是命令行
_RE_PROSE = re.compile(r'[\u4e00-\u9fff]{2}|[。；！？」』（）…—]')

# B 层语料（任务书指定的四类）
B_GLOBS = ('scripts/*.sh', 'scripts/**/*.sh', 'scripts/**/*.py',
           '.pi/skills/**/SKILL.md', '.pi/plans/**/*.md')

# B 层允许清单：每条 = (路径或目录前缀, 理由)。命中 = 整文件不判定（计入统计）。
# 只收「判据语料会扫到自己」的件（技能 criterion-self-proof 的元风险：检查器自己的语料
# 里有被扫的字符串 ⇒ 把假名字扫成真条目）。其余误报一律走 B3 抑制，不走允许清单。
ALLOW = [
    ('scripts/doctor/45-user-display-leak.py',
     '本门自身：判据常量与反例字面量必然含裸跑形状（元风险：检查器扫到自己 = 恒红死门）'),
    ('scripts/tests/fixtures/display-leak/',
     '本门夹具：一红一绿是**造出来**的反例（README 里也写了命令），只该被 --selftest/复核读到'),
    ('scripts/doctor/22-desktop-chain.py',
     '§22 只做 PKGS/链件的静态对账（不 exec 任何 GUI 件），phoc/phosh 只在包名清单与桩数据里'),
    ('scripts/doctor/43-desktop-baseline.py',
     '§43 的设备侧桩数据里有 phosh-osk-stevia 绝对路径字符串（只读判据，不在宿主建窗）'),
]


# ---------------------------------------------------------------- 输出外壳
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
    p = rel if os.path.isabs(rel) else os.path.join(ROOT, rel)
    if not os.path.isfile(p):
        return None
    with open(p, 'r', encoding='utf-8', errors='replace') as f:
        return f.read()


# ================================================================ A 运行时检测
def _all_pids():
    try:
        return [p for p in os.listdir('/proc') if p.isdigit()]
    except OSError:
        return []


def proc_env(pid):
    try:
        with open('/proc/%s/environ' % pid, 'rb') as f:
            blob = f.read()
    except OSError:
        return None
    out = {}
    for item in blob.split(b'\0'):
        if not item or b'=' not in item:
            continue
        k, _, v = item.partition(b'=')
        out[k.decode('utf-8', 'replace')] = v.decode('utf-8', 'replace')
    return out


def proc_link(pid, field):
    try:
        return os.path.realpath(os.readlink('/proc/%s/%s' % (pid, field)))
    except OSError:
        return None


def proc_comm(pid):
    try:
        with open('/proc/%s/comm' % pid, 'r', encoding='utf-8', errors='replace') as f:
            return f.read().strip()
    except OSError:
        return ''


def proc_cmdline(pid):
    try:
        with open('/proc/%s/cmdline' % pid, 'rb') as f:
            return [a.decode('utf-8', 'replace') for a in f.read().split(b'\0') if a]
    except OSError:
        return []


def ancestry(pid, limit=20):
    out, cur = [], str(pid)
    for _ in range(limit):
        try:
            with open('/proc/%s/stat' % cur, 'rb') as f:
                ppid = int(f.read().rsplit(b')', 1)[1].split()[1])
        except (OSError, IndexError, ValueError):
            break
        if ppid <= 1 or str(ppid) in out:
            break
        out.append(str(ppid))
        cur = str(ppid)
    return out


def atl_dirs():
    return [os.path.realpath(p) for p in glob.glob(ATL_HOME_GLOB)]


def under_any(path, dirs):
    return bool(path) and any(path == d or path.startswith(d + os.sep) for d in dirs)


def repo_dirs():
    """本仓 + 同层其它 git 工作树（兄弟项目 harness 也属「本项目工具链」）。"""
    out = [ROOT]
    parent = os.path.dirname(ROOT)
    if os.path.isdir(parent):
        for name in sorted(os.listdir(parent)):
            p = os.path.join(parent, name)
            if os.path.abspath(p) == ROOT or not os.path.isdir(p):
                continue
            if os.path.exists(os.path.join(p, '.git')):
                out.append(p)
    return out


def provenance(env, exe, cmdline, dirs):
    """判决 provenance ②/②b/③/④（cwd **不在此**：见模块头 ★）。返回理由列表。"""
    why = []
    for var in ATL_ENV_VARS:
        val = env.get(var, '')
        if val and under_any(os.path.realpath(val), dirs):
            why.append('②%s=%s（ATL harness 变量指向项目路径）' % (var, val))
    for var in ('HOME', 'XDG_RUNTIME_DIR'):
        val = env.get(var, '')
        if not val:
            continue
        real = os.path.realpath(val)
        if real in (REAL_HOME, REAL_RUNTIME):
            continue                     # 用户自己会话的形状 ⇒ 不算项目痕迹
        if under_any(real, dirs) or real.startswith('/tmp/vscreen'):
            why.append('②b%s=%s（被显式改到项目/虚拟屏运行态）' % (var, val))
    if under_any(exe, atl_dirs()):
        why.append('③exe 在 ATL 前缀(%s)' % exe)
    argv0 = cmdline[0] if cmdline else ''
    if argv0 and PROJ_PATH_RE.search(argv0):
        why.append('③argv0 含项目产物/ATL 前缀路径(%s)' % argv0)
    # ④ argv0 **就是**本项目会建窗的二进制（含 `<任何目录>/bin/android-translation-layer`
    #    这类前缀变量拼出来的形状）。★ 只看 argv0：argv0 是 shell 而参数里提到 `grim` 的
    #    探测命令（`bash -c 'grim ...'`）不算 GUI 客户端 ⇒ 否则每条远程截图命令都变红。
    base = os.path.basename(argv0)
    for b in WINDOW_BINS:
        if base == b or (base in ('sh', 'bash', 'dash', 'zsh', 'env', 'timeout')
                         and argv0.endswith('/bin/' + b)):
            why.append('④argv0 是本项目建窗二进制(%s)' % argv0)
            break
    return why


def gate_names():
    """本门的文件名：cmdline 里出现任一个 ⇒ 判为「反例/自检现场」，不当泄漏。"""
    return {GATE, os.path.basename(__file__)}


def scan_runtime(rep, dirs=None, pid_list=None):
    """A1（判决）+ A2（反向观测）。返回 (hits, a2hits)。

    墙钟**恒为全机扫描**：`pid_list` 只是自检的「判决过滤面」（先全扫一遍再只保留池内命中），
    否则自检会把 A 层报成 0.000s 的假读数（判据没跑却像跑过）。
    """
    dirs = dirs if dirs is not None else repo_dirs() + atl_dirs()
    keep = set(str(p) for p in pid_list) if pid_list is not None else None
    t0 = time.time()
    me = str(os.getpid())
    my_anc = set(ancestry(me))
    names = gate_names()
    scanned = blocked = sess_skipped = 0
    hits, a2 = [], []
    for pid in _all_pids():
        if pid == me:
            continue
        env = None if os.environ.get('A1_SKIP_SCAN') == '1' else proc_env(pid)
        if env is None:
            blocked += 1
            continue
        scanned += 1
        wl = env.get('WAYLAND_DISPLAY', '')
        xx = env.get('DISPLAY', '')
        comm = proc_comm(pid)
        joined = ' '.join(proc_cmdline(pid))
        if env.get('VSCREEN_PROFILE'):
            # A2 反向观测：在 vscreen 里却仍带宿主 wayland 变量（门自身的反例现场仍排除）
            if wl in USER_WAYLAND and comm not in SESSION_COMMS \
                    and not any(n in joined for n in names):
                a2.append((pid, comm, wl, xx, env.get('VSCREEN_PROFILE')))
            continue
        if wl not in USER_WAYLAND and xx not in USER_X11:
            continue
        if comm in SESSION_COMMS or comm.startswith('Xwayland') or pid in my_anc:
            sess_skipped += 1
            continue
        if any(n in joined for n in names):
            sess_skipped += 1            # 反例/自检现场（父 bash -c 字面量含本门路径）
            continue
        cwd = proc_link(pid, 'cwd')
        exe = proc_link(pid, 'exe')
        why = provenance(env, exe, proc_cmdline(pid), dirs)
        if not why:
            sess_skipped += 1
            continue
        if keep is not None and pid not in keep:
            continue                     # 自检：判决照常跑，只过滤输出
        hits.append((pid, exe, cwd, {'WAYLAND_DISPLAY': wl, 'DISPLAY': xx}, why))
    if keep is not None:
        a2 = [x for x in a2 if str(x[0]) in keep]
    secs = time.time() - t0

    if scanned == 0:
        rep.warnf('A1 SKIP 不可判：/proc 读不到任何本用户进程的 environ（blocked=%d）'
                  '⇒ 不判 PASS（空转 ≠ 通过）' % blocked)
    elif hits:
        for pid, exe, cwd, envs, why in hits:
            rep.bad('A1 泄漏：pid=%s exe=%s cwd=%s env{%s} provenance=%s'
                    ' ⇒ 本项目工具链的 GUI 客户端连在用户会话上；改跑 '
                    '`vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY <cmd>`'
                    % (pid, exe or '?', cwd or '?',
                       ' '.join('%s=%s' % (k, v) for k, v in envs.items() if v),
                       '; '.join(why)))
    else:
        rep.ok('A1 无泄漏：%d 个可读进程（排除：宿主会话/无判决 provenance=%d、非本用户=%d），'
               '墙钟 %.3fs（判据：WAYLAND_DISPLAY∈%s 或 DISPLAY∈%s + provenance②②b③④；'
               'cwd 在仓库内只作报表证据，理由见本节头 ★ 与 %s §3）'
               % (scanned, sess_skipped, blocked, secs,
                  sorted(USER_WAYLAND), sorted(USER_X11), REPORT))
    if a2:
        for pid, comm, wl, xx, prof in a2[:8]:
            rep.warnf('A2 观测：pid=%s(%s) 在 vscreen profile=%s 里但仍带 WAYLAND_DISPLAY=%s'
                      '（DISPLAY=%s）⇒ 隔离口径未收净，现只 WARN；收口计划见 %s §5'
                      % (pid, comm, prof, wl, xx or '-', REPORT))
    else:
        rep.ok('A2 无反向观测命中：无「已在 vscreen 里却仍带 WAYLAND_DISPLAY=wayland-0」的进程')
    return hits, a2


# ================================================================ B 静态扫描
def b_corpus(root):
    files = set()
    for pat in B_GLOBS:
        for p in glob.glob(os.path.join(root, pat), recursive=True):
            if os.path.isfile(p):
                files.add(os.path.relpath(p, root))
    allowed = []
    for prefix, _why in ALLOW:
        for rel in sorted(files):
            if rel == prefix or rel.startswith(prefix.rstrip('/') + '/'):
                allowed.append(rel)
    return sorted(files - set(allowed)), sorted(set(allowed))


def scan_static(rep, root=None, quiet=False, dump=False):
    """B1–B4。返回 (reds, annots, stats, dumped)。"""
    root = root or ROOT
    reds, annots, dumped = [], [], []
    stats = {'files': 0, 'allowed': 0, 'isolate_near': 0, 'remote': 0,
             'isolate_file': 0, 'prose': 0, 'annot': 0}
    files, allowed = b_corpus(root)
    stats['allowed'] = len(allowed)
    if not files:
        if not quiet:
            rep.warnf('B1 SKIP 不可判：语料为空（root=%s，模式 %s）⇒ 一条都没扫到 ≠ 全都干净'
                      % (root, ', '.join(B_GLOBS)))
        return reds, annots, stats, dumped
    stats['files'] = len(files)
    for rel in files:
        try:
            with open(os.path.join(root, rel), 'r', encoding='utf-8', errors='replace') as f:
                lines = f.read().splitlines()
        except OSError:
            continue
        whole = '\n'.join(lines)
        file_remote = bool(_RE_REMOTE.search(whole)) or bool(_RE_DEVICE_DOC.search(whole[:6000])) \
            or bool(_RE_DEVICE_DOC.search(rel))
        file_isolate = any(_RE_ISOLATE.search(l) for l in lines)
        for i, line in enumerate(lines):
            if _RE_COMMENT_LINE.match(line):
                continue
            token = None
            for rx, kind in ((_RE_ATL_BIN, 'atl'), (_RE_WINDOW_BIN, 'hostbin'),
                             (_RE_APK_ARG, 'apk')):
                m = rx.search(line)
                if m:
                    token = (kind, m.group(0).strip()[:60])
                    break
            if not token:
                if dump and _RE_BIN_ANY.search(line):
                    dumped.append((rel, i + 1, 'token-any', line.strip()[:90]))
                continue
            ann = _RE_OK_ANNOT.search(line)
            if ann and ann.group(1).strip():
                # 注记**必须落在命中行本身**（不用 ±3 行窗口：否则「下一行放一条空注记」
                # 就能把上一行的红静默放掉 —— 豁免要写在被豁免那一行上，才能逐条审阅）
                annots.append((rel, i + 1, token[0], ann.group(1).strip()[:60]))
                continue
            if ann:
                # 写了 `display-leak-ok:` 却没理由 ⇒ 本身成一条红（无理由的豁免 = 没有豁免）
                reds.append((rel, i + 1, 'annot', 'display-leak-ok 缺理由', line.strip()[:110]))
                continue
            win = lines[max(0, i - 3):i + 4]
            if any(_RE_ISOLATE.search(w) for w in win):
                stats['isolate_near'] += 1
                if dump:
                    dumped.append((rel, i + 1, 'suppressed:±3行已隔离', line.strip()[:90]))
                continue
            if file_remote or any(_RE_REMOTE.search(w) for w in win):
                stats['remote'] += 1
                if dump:
                    dumped.append((rel, i + 1, 'suppressed:非宿主会话(设备/构建/探测)',
                                   line.strip()[:90]))
                continue
            if file_isolate:
                stats['isolate_file'] += 1
                if dump:
                    dumped.append((rel, i + 1, 'suppressed:文件级隔离声明', line.strip()[:90]))
                continue
            if token[0] == 'hostbin' and _RE_PROSE.search(line):
                stats['prose'] += 1
                if dump:
                    dumped.append((rel, i + 1, 'suppressed:散文行(非命令行)', line.strip()[:90]))
                continue
            reds.append((rel, i + 1, token[0], token[1], line.strip()[:110]))
    stats['annot'] = len(annots)
    if quiet:
        return reds, annots, stats, dumped
    for rel, ln, kind, why in annots:
        rep.info('B3 SKIP（行内注记，计入统计）：%s:%d [%s] display-leak-ok: %s'
                 % (rel, ln, kind, why))
    for rel, ln, kind, tok, snippet in reds:
        if kind == 'annot':
            rep.bad('B3 注记缺理由：%s:%d 写了 `display-leak-ok:` 但没有理由（在行尾补 `<理由>`）'
                    % (rel, ln))
            continue
        rep.bad('B2 裸跑建窗命令：%s:%d [%s=%s] 同行 ±3 行无 vscreen/env -u/unset/xvfb-run ⇒ %s'
                '（隔离：`vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY …`，'
                '或在**该行尾**加 `# display-leak-ok: <理由>`）' % (rel, ln, kind, tok, snippet))
    if reds:
        rep.info('B 统计：语料 %d 文件 / 允许清单 %d / ±3行已隔离 %d / 非宿主会话 %d / '
                 '文件级隔离 %d / 散文行 %d / 行内注记 %d / 红 %d'
                 % (stats['files'], stats['allowed'], stats['isolate_near'], stats['remote'],
                    stats['isolate_file'], stats['prose'], len(annots), len(reds)))
    else:
        rep.ok('B1–B2 无裸跑建窗命令：语料 %d 文件（允许清单 %d、±3行已隔离 %d、非宿主会话 %d、'
               '文件级隔离 %d、散文行 %d、行内注记 %d）'
               % (stats['files'], stats['allowed'], stats['isolate_near'], stats['remote'],
                  stats['isolate_file'], stats['prose'], len(annots)))
    return reds, annots, stats, dumped


# ================================================================ C 接线与文档
def check_wiring(rep, doctor_text=None):
    doc = doctor_text if doctor_text is not None else read_repo(CHECK_DOCTOR)
    if doc is None:
        rep.bad('C1 %s 缺失（无法确认本门有没有接线）' % CHECK_DOCTOR)
    else:
        all_line = next((l for l in doc.splitlines() if l.startswith('ALL=')), '')
        fast_line = next((l for l in doc.splitlines() if l.startswith('FAST=')), '')
        if GATE not in all_line:
            rep.bad('C1 %s 的 ALL 不含 %s（门写了没人跑 = 没有门；`check-doctor.sh --list` 复查）'
                    % (CHECK_DOCTOR, GATE))
        else:
            rep.ok('C1 已接全量档（ALL 含 %s）' % GATE)
        if GATE not in fast_line:
            rep.warnf('C2 %s 的 FAST 不含 %s（不接 fast = 提交前档不守这条）'
                      % (CHECK_DOCTOR, GATE))
        else:
            rep.ok('C2 已接 fast 档（FAST 含 %s；墙钟读数见 %s）' % (GATE, REPORT))
    bad_allow = [rel for rel, why in ALLOW if not why.strip()]
    if bad_allow:
        rep.bad('C3 允许清单条目缺理由：%s（无理由的豁免 = 没有豁免）' % ', '.join(bad_allow))
    if not ALLOW:
        rep.bad('C3 允许清单为空（判据被改坏到一条都不命中时门会静默变绿 ⇒ 反假绿红线）')
    else:
        rep.ok('C3 允许清单 %d 条，逐条有理由' % len(ALLOW))
    if not os.path.isfile(VSCREEN):
        rep.warnf('C4 唯一入口 %s 不在机（修复指针指向它；换机口径，不判 FAIL）' % VSCREEN)
    else:
        rep.ok('C4 唯一入口在机：%s' % VSCREEN)
    if not os.path.isfile(os.path.join(ROOT, REPORT)):
        rep.bad('C5 报告缺失：%s（三态实测/标定/盲区只活在脚本里 = 复核方无从查）' % REPORT)
    else:
        rep.ok('C5 报告在：%s' % REPORT)
    if not os.path.isfile(os.path.join(ROOT, PITFALL_DOC)):
        rep.warnf('C6 事故正文缺失：%s（索引重编后指针会悬空）' % PITFALL_DOC)


# ================================================================ 反作弊
FIX_BARE = '''#!/bin/bash
# 阴性控制：裸跑 ATL（#833 的形状）。必须判**红**。
ATL_PREFIX=${ATL_PREFIX:-$HOME/.local/atl-20261204}
timeout -k 5 40 "$ATL_PREFIX/bin/android-translation-layer" "$1"
'''
FIX_WRAPPED = '''#!/bin/bash
# 阳性控制：同一条命令套 vscreen + env -u。必须判**绿**。
ATL_PREFIX=${ATL_PREFIX:-$HOME/.local/atl-20261204}
timeout -k 5 40 vscreen exec lob-remake -- \\
    env -u WAYLAND_DISPLAY -u DISPLAY \\
    "$ATL_PREFIX/bin/android-translation-layer" "$1"
'''
FIX_DEV = '''#!/bin/bash
# 设备侧件（在设备上跑）：grim 打在平板自己的 wayland 会话上，与用户 :0 无关。
SSH="ssh -o BatchMode=yes root@192.168.7.1"
timeout 60 $SSH 'grim /tmp/f.png'
'''
FIX_APK_PATH = '#!/bin/bash\nrun_app "$ROOT/out/apk/tiny.apk"\n'
FIX_APK_WORD = ("#!/bin/bash\nfor f in d/*; do\n"
                "  if [ \"${f##*.}\" = apk ]; then echo x; fi\ndone\n"
                "targets = [x for x in fs if x.endswith('.apk')]\n")
FIX_PROSE = '本文只讨论上游证据：截图用 `grim`，不用生成图。\n'


def spawn_fixture(pseudo_atl=False, extra_env=None, cwd=None):
    """造夹具进程：`setsid env -i <env> sh …`，argv 里带（或不带）项目形状路径。

    为什么不 exec 真二进制：自检要在 ATL 不在机时也能跑；`/bin/sh` 的 exe 恒为 dash/sleep ⇒
    判决只能来自「③argv 里的 ATL 前缀路径 + ④argv 里的二进制名」，正是这两条 provenance 的
    判别力测试。cwd 恒在 /tmp（本门不用 cwd 判决，见模块头 ★）。
    """
    env = {'HOME': REAL_HOME}
    env.update(extra_env or {})
    argv = ['setsid', 'env', '-i'] + ['%s=%s' % (k, v) for k, v in env.items()]
    if pseudo_atl:
        base = os.path.dirname(ATL_HOME_GLOB.rstrip('/*')) or '/tmp'
        fake = os.path.join(base, 'atl-selftest', 'bin', 'android-translation-layer')
        # `exec -a <伪 ATL 路径> sleep 40`：argv[0] 就是那条路径（#833 现场 argv0 = ATL 绝对路径），
        # comm 仍是 sleep ⇒ 判别力落在 argv0，而不是 exe。
        argv += ['bash', '-c', 'exec -a "%s" sleep 40' % fake]
    else:
        script = os.path.join(cwd or tempfile.gettempdir(), 'fixture-gui-client.sh')
        with open(script, 'w', encoding='utf-8') as f:
            f.write('#!/bin/sh\nsleep 40\n')
        os.chmod(script, 0o755)
        argv += ['sh', script]
    proc = subprocess.Popen(argv, cwd=cwd or tempfile.gettempdir(),
                            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL)
    _FIXTURE_PROCS.append(proc)
    return proc


def descendants(root_pid):
    kids = {int(root_pid)}
    for _ in range(4):
        for pid in _all_pids():
            try:
                with open('/proc/%s/stat' % pid, 'rb') as f:
                    ppid = int(f.read().rsplit(b')', 1)[1].split()[1])
            except (OSError, IndexError, ValueError):
                continue
            if ppid in kids:
                kids.add(int(pid))
    return sorted(kids)


def cleanup(pids):
    """按**记录的 pid** 收（禁 pkill -f/pgrep -f）。

    竞态：`Popen.poll()` 只在被 `waitpid` 收割后才移除 `<defunct>`。若此时 `/proc/<pid>`
    还在，裸 `os.kill` 会对僵尸**成功返回**（信号无效果）⇒ 必须 `Popen.wait()` 收尸，
    否则「已杀死的僵尸」会被当成残留，自检永远不绿。
    """
    live, zombies = [], []
    for pid in {int(x) for x in pids}:
        (live if os.path.exists('/proc/%d' % pid) else zombies).append(pid)
    for pid in sorted(live, reverse=True):
        for sig in (signal.SIGTERM, signal.SIGKILL):
            try:
                os.kill(pid, sig)
            except OSError:
                break
            time.sleep(0.1)
            if not os.path.exists('/proc/%d' % pid):
                break
    # 收尸：让已死的子进程从进程表里消失（否则残留判定把僵尸算成活口）
    for proc in _FIXTURE_PROCS:
        try:
            proc.wait(timeout=2)
        except Exception:
            pass


_FIXTURE_PROCS = []


def wait_sleep(root_pid, timeout=6.0):
    """等夹具真正 exec 成 sleep（environ/argv 到位）。返回 pid 或 None。"""
    deadline = time.time() + timeout
    while time.time() < deadline:
        for pid in descendants(root_pid):
            if proc_comm(pid).startswith('sleep') and proc_env(pid) is not None:
                return pid
        time.sleep(0.15)
    return None


def selftest():
    print('\n== 45-selftest 反作弊（B 层红/绿两态 + A 层正/负例/不可判 + 接线副本；夹具零残留） ==')
    hits = total = 0
    tmp = tempfile.mkdtemp(prefix='doctor45-selftest.')
    spawned = []

    def case(label, ok_, detail=''):
        nonlocal hits, total
        total += 1
        if ok_:
            hits += 1
            print('  SELFTEST ok   %s%s' % (label, ('：%s' % detail) if detail else ''))
        else:
            print('  SELFTEST FAIL %s%s' % (label, (' ⇒ %s' % detail) if detail else ''))

    def reds_in(tree, name):
        r, _a, _s, _d = scan_static(Report(), root=tree, quiet=True)
        return [x for x in r if x[0].endswith(name)]

    try:
        # ---- ① 真树：语料非空（**不重跑真树判定**：那是默认档的活，重跑等于让 --selftest
        #         再付一次 ~0.9 s 墙钟；真树必须绿这条由默认档 + check-doctor 的 FAIL 计数守）----
        _rep0 = Report()
        _r0, _a0, stats0, _d0 = scan_static(_rep0, quiet=True)
        case('①B1 真树语料非空（空语料 = 恒绿死门）', stats0['files'] > 0,
             '语料 %d 文件 / 允许清单 %d' % (stats0['files'], stats0['allowed']))
        # ---- ② 语料缺失 ⇒ SKIP，不判 PASS ----
        empty = tempfile.mkdtemp(prefix='doctor45-empty.')
        try:
            rep2 = Report()
            scan_static(rep2, root=empty)
            case('②B1 语料缺失 ⇒ SKIP 而非 PASS',
                 any(l.startswith('  [warn] B1 SKIP') for l in rep2.lines) and
                 not any(l.startswith('  [ok]   B1') for l in rep2.lines), '')
        finally:
            os.rmdir(empty)
        # ---- ③–⑩ B 层红/绿两态（/tmp 副本，零写仓） ----
        sd = os.path.join(tmp, 'scripts')
        os.makedirs(sd)
        cases = {'bare.sh': FIX_BARE, 'wrapped.sh': FIX_WRAPPED,
                 # 注记缺理由：注记写在**命中行行尾**（关键字后什么都没有）⇒ 自身成一条红
                 'annot.sh': 'timeout -k 5 40 "$ATL_PREFIX/bin/android-translation-layer" "$1"'
                             '  # display-leak-ok:\n',
                 'ok-annot.sh': 'timeout -k 5 40 "$ATL_PREFIX/bin/android-translation-layer" "$1"'
                                '  # display-leak-ok: 只 --help 不建窗（自检反例）\n',
                 'device-side.sh': FIX_DEV, 'apk-path.sh': FIX_APK_PATH,
                 'apk-word.sh': FIX_APK_WORD, 'prose.md': FIX_PROSE}
        for name, text in cases.items():
            with open(os.path.join(sd, name), 'w', encoding='utf-8') as f:
                f.write(text)
        g = reds_in(tmp, 'bare.sh')
        case('③B2 裸跑 ATL ⇒ 红并点名', bool(g),
             '%s:%d' % (g[0][0], g[0][1]) if g else '漏过（判据恒绿）')
        case('④B2 同一条命令 vscreen+env -u ⇒ 放行', not reds_in(tmp, 'wrapped.sh'), '')
        ga = reds_in(tmp, 'ok-annot.sh')
        _r, ann_a, _s, _d = scan_static(Report(), root=tmp, quiet=True)
        case('⑤B3 `# display-leak-ok: 理由` ⇒ 放行且计入 SKIP 统计',
             (not ga) and any(x[0].endswith('ok-annot.sh') for x in ann_a),
             '注记 %d 条' % len(ann_a))
        case('⑥B3 注记缺理由 ⇒ 不放行且自身成红',
             # 断言要区分 `annot.sh` 与 `ok-annot.sh`（两者共享后缀，直接 endswith 会串）
             bool([x for x in reds_in(tmp, 'annot.sh') if '/annot.sh' in '/' + x[0]
                   and not x[0].endswith('ok-annot.sh')]) and
             not any(x[0].endswith('annot.sh') and not x[0].endswith('ok-annot.sh')
                     for x in ann_a), '')
        case('⑦B3 设备侧件（grim + ssh）⇒ 不误报', not reds_in(tmp, 'device-side.sh'), '')
        case('⑧B2 带路径的 *.apk ⇒ 红', bool(reds_in(tmp, 'apk-path.sh')), '')
        case('⑨B4 裸词 .apk（endswith/比较）⇒ 不误报', not reds_in(tmp, 'apk-word.sh'), '')
        case('⑩B2 散文行里的 `grim` ⇒ 不误报', not reds_in(tmp, 'prose.md'), '')
        # ---- ⑪ C1 接线反例：ALL 去掉本门 ⇒ 必须 FAIL ----
        doc = read_repo(CHECK_DOCTOR) or ''
        rep3 = Report()
        check_wiring(rep3, doctor_text='\n'.join(
            l for l in doc.splitlines() if not l.startswith('ALL=')
        ) + '\nALL="04-retired.sh"\nFAST=""\n')
        case('⑪C1 ALL 去掉本门 ⇒ FAIL（门写了没人跑必被抓）',
             any(l.startswith('  [FAIL] C1') for l in rep3.lines), '')
        # ---- ⑫–⑮ A 层：真进程正/负例（ATL 前缀指到 /tmp 副本，不碰 ~/.local） ----
        global ATL_HOME_GLOB
        saved_glob = ATL_HOME_GLOB
        ATL_HOME_GLOB = os.path.join(tmp, 'atl-selftest')
        try:
            p = spawn_fixture(pseudo_atl=True,
                              extra_env={'WAYLAND_DISPLAY': 'wayland-0'}, cwd=tmp)
            spawned.append(p.pid)
            ready = wait_sleep(p.pid)
            pool = [str(x) for x in descendants(p.pid)]
            rep4 = Report()
            h, _a2 = scan_runtime(rep4, pid_list=pool)
            case('⑫A1 正例（WAYLAND_DISPLAY=wayland-0 + argv0=<ATL 前缀>/bin/android-translation-layer）⇒ 红',
                 bool(h) and rep4.fail > 0,
                 ('pid=%s provenance=%s' % (h[0][0], h[0][4][:1])) if h
                 else '漏过（ready=%s pool=%s）' % (ready, pool))
            cleanup(descendants(p.pid))

            p2 = spawn_fixture(pseudo_atl=False,
                               extra_env={'WAYLAND_DISPLAY': 'wayland-0'}, cwd=tmp)
            spawned.append(p2.pid)
            wait_sleep(p2.pid)
            rep5 = Report()
            h2, _a22 = scan_runtime(rep5, pid_list=[str(x) for x in descendants(p2.pid)])
            case('⑬A1 阴性控制（同 env，argv 无项目形状、HOME=真实家目录）⇒ 不命中',
                 not h2 and rep5.fail == 0,
                 ('被误判 pid=%s %s' % (h2[0][0], h2[0][4])) if h2 else 'provenance 判别力在')
            cleanup(descendants(p2.pid))

            p3 = spawn_fixture(pseudo_atl=True, extra_env={'DISPLAY': ':0'}, cwd=tmp)
            spawned.append(p3.pid)
            wait_sleep(p3.pid)
            rep6 = Report()
            h3, _a23 = scan_runtime(rep6, pid_list=[str(x) for x in descendants(p3.pid)])
            case('⑭A1 DISPLAY=:0（无 WAYLAND_DISPLAY）⇒ 仍命中',
                 bool(h3), ('pid=%s env=%s' % (h3[0][0], h3[0][3])) if h3
                 else '漏过：只认 wayland 一条')
            cleanup(descendants(p3.pid))

            p4 = spawn_fixture(pseudo_atl=True,
                               extra_env={'WAYLAND_DISPLAY': 'wayland-0',
                                          'VSCREEN_PROFILE': 'lob-remake'}, cwd=tmp)
            spawned.append(p4.pid)
            wait_sleep(p4.pid)
            rep7 = Report()
            h4, a4 = scan_runtime(rep7, pid_list=[str(x) for x in descendants(p4.pid)])
            case('⑮A2 反向观测（VSCREEN_PROFILE + wayland-0）⇒ WARN 不 FAIL',
                 (not h4) and bool(a4) and rep7.fail == 0,
                 'a2=%d fail=%d' % (len(a4), rep7.fail))
            cleanup(descendants(p4.pid))
        finally:
            ATL_HOME_GLOB = saved_glob
        # ---- ⑯ A1 不可判（/proc 读不到 ⇒ SKIP，不许当 PASS） ----
        os.environ['A1_SKIP_SCAN'] = '1'
        try:
            rep8 = Report()
            h8, a8 = scan_runtime(rep8)
        finally:
            os.environ.pop('A1_SKIP_SCAN', None)
        case('⑯A1 scanned=0 ⇒ SKIP 而非 PASS',
             any(l.startswith('  [warn] A1 SKIP') for l in rep8.lines) and
             not any(l.startswith('  [ok]   A1') for l in rep8.lines) and not h8,
             'fail=%d warn=%d' % (rep8.fail, rep8.warn))
        # ---- ⑰ 夹具进程零残留 ----
        left = []
        for base in spawned:
            left += [x for x in descendants(base) if os.path.exists('/proc/%d' % x)]
        for proc in _FIXTURE_PROCS:      # 收尸后再量一次（僵尸不算残留）
            try:
                proc.wait(timeout=2)
            except Exception:
                pass
        left = [x for x in left if os.path.exists('/proc/%d' % x)]
        case('⑰夹具进程零残留（禁 pkill -f：按记录 pid + kill）', not left,
             '残留 %s' % left if left else 'spawned=%d' % len(spawned))
    finally:
        for base in spawned:
            try:
                cleanup(descendants(base))
            except Exception:
                pass
        try:
            os.rmdir(tmp)
        except OSError:
            pass

    if hits != total:
        print('  SELFTEST FAIL %d/%d' % (hits, total))
        return 1
    print('  SELFTEST OK %d/%d' % (hits, total))
    return 0


def run_selftest_inline():
    """把反作弊结果翻译成 doctor 行（SELFTEST FAIL ⇒ 本门 FAIL：空转的门比没门更糟）。"""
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
            print('  [FAIL] 反作弊自检：%s' % line[len('SELFTEST FAIL'):].strip())
        elif line.startswith('SELFTEST ok'):
            print('  [ok]   反作弊自检：%s' % line[len('SELFTEST ok'):].strip())
        elif line.startswith('SELFTEST OK'):
            print('  [ok]   反作弊自检通过（%s）' % line[len('SELFTEST OK'):].strip())
        else:
            print('  [warn] 反作弊自检：%s' % line)
    return rc


# ================================================================ 判据正则编译（失配 = rc=2）
try:
    re.compile(_CMD_PRE)
    _RE_WINDOW_BIN = re.compile(_CMD_PRE + '(?:' +
                                '|'.join(re.escape(b) for b in WINDOW_BINS) + r')\b')
    _RE_ATL_BIN = re.compile(r'(?:\$\{?[A-Za-z_]\w*\}?|"[^"$]*"|[\w./-]*\b(?:out|build)/[\w./-]*)'
                             r'/bin/android-translation-layer\b')
    _RE_APK_ARG = re.compile(r'(?:[^\s"\'|;&()$]*[/\\]|["\'/])[\w.+-]+\.apk\b')
    _RE_BIN_ANY = re.compile(r'(?:^|[\s/`\'"(|&;])(' +
                             '|'.join(re.escape(b) for b in WINDOW_BINS) + r')\b')
except re.error as _e:
    print('  [FAIL] 判据正则编译失败（B 层会恒绿 ⇒ 不许继续跑）：%s' % _e)
    sys.exit(2)

if SELFTEST:
    sys.exit(selftest())

rep = Report()
t_start = time.time()
if RUNTIME or BOTH:
    scan_runtime(rep)
if STATIC or BOTH:
    _r, _a, _s, dumped = scan_static(rep, dump=DUMP_RED)
    if DUMP_RED:
        for rel, ln, tag, sn in dumped:
            rep.info('B-dump %s:%d [%s] %s' % (rel, ln, tag, sn))
if BOTH:
    check_wiring(rep)
rep.info('墙钟 %.3fs（A 只读 /proc，B 只读 %d 个模式的文本；预算与实测见 %s）'
         % (time.time() - t_start, len(B_GLOBS), REPORT))
rep.show()

rc = 0 if rep.fail == 0 else 1
if BOTH and not NO_SELFTEST:
    print()
    rc = max(rc, run_selftest_inline())
sys.exit(rc)
