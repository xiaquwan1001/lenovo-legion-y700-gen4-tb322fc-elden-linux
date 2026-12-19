#!/usr/bin/env python3
"""46-device-deployed.py — check-doctor §46：设备部署门（设备上跑的必须是**进度最新且功能最全**的那一版）。

立此节的原因（2026-12-04 用户明确要求「设备部署 = 进度最新且功能最全」）：
  vk 账本记录「造了什么」，不记录「设备上跑的是什么」；「内核 UTS 是新的但模块树没部署」
  与「内核新了但功能件没上」两种假绿此前都没有机器判据。判定本体在
  `scripts/check-device-deployed.py`（一次只读 ssh 取全 13 项 + 落 JSON 报告），本节只做：
    A 静态（不需要设备）
      A1 `scripts/check-doctor.sh` 的 ALL 含本节、FAST 不含（需要一次 ssh ⇒ 只进全量，口径同 §36/§43）
      A2 设计/实测报告 `archive/20261219-reports-old/device-deployed-gate-20261204.md` 存在（判据口径必须能读）
    B 设备（subprocess 调探针 `--json`）
      B1 探针判 PASS ⇒ 本节 PASS；判 FAIL ⇒ 本节 FAIL 并逐条列出缺项/落后 vk；
         设备不可达 ⇒ `[warn] SKIP 设备不可达（不判 PASS）`，rc=0（口径同 §36/§43）。
分档：本门需要一次 ssh ⇒ 只进 [全量]，**不进 FAST**。

反作弊（`--selftest`，桩数据经探针 `--input` 真跑判定，零设备、零写仓；12 条断言）：
  健康桩必须 PASS；**落后一版 vk / 缺 fastrpc / 缺音频 sink / SMR 越界非零 / video 计数不符 /
  vermagic 不一致 / 模块树缺失**必须 FAIL（每条都断言到具体判据 id）；**设备不可达必须诚实 SKIP
  而不是 PASS**。桩注入走临时 JSON 文件 + 探针 `--input`，不依赖真设备。

用法：
  scripts/doctor/46-device-deployed.py                 # 人读（doctor 输出格式）
  scripts/doctor/46-device-deployed.py --selftest      # 只跑反作弊（不连设备）
  scripts/doctor/46-device-deployed.py --no-selftest
  scripts/doctor/46-device-deployed.py --expect-vk vk200
环境变量：ROOT（仓库根，缺省 = 本文件上两级）；DEVICE_DEPLOYED_HOST/PORT（覆盖设备目标，自检用）。
"""
import json
import os
import re
import subprocess
import sys
import tempfile

SELFDIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('ROOT') or os.path.abspath(os.path.join(SELFDIR, '..', '..'))
ARGV = sys.argv[1:]
SELFTEST = '--selftest' in ARGV
NO_SELFTEST = '--no-selftest' in ARGV
EXPECT_VK = ''
if '--expect-vk' in ARGV:
    EXPECT_VK = ARGV[ARGV.index('--expect-vk') + 1]

GATE = '46-device-deployed.py'
PROBE = os.path.join(ROOT, 'scripts', 'check-device-deployed.py')
REPORT = 'archive/20261219-reports-old/device-deployed-gate-20261204.md'
CHECK_DOCTOR = 'scripts/check-doctor.sh'
PROBE_TIMEOUT = 180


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


# ---------------------------------------------------------------- 判定结果 → doctor 行
def classify(result):
    """探针结果 dict → (rc, [行])；rc 只由 [FAIL] 行决定（doctor 判定契约）。"""
    state = result.get('state')
    lines = []
    fail = 0
    if state == 'SKIP':
        lines.append('  [warn] SKIP 设备不可达（不判 PASS）：%s；不判 PASS 也不判 FAIL'
                     % (result.get('reason') or '探针报 SKIP'))
        return 0, lines
    for c in result.get('checks', []):
        if c.get('ok'):
            lines.append('  [ok]   %s：%s' % (c['id'], c['detail']))
        else:
            fail += 1
            lines.append('  [FAIL] %s：%s' % (c['id'], c['detail']))
    for w in result.get('warnings', []):
        lines.append('  [warn] %s' % w)
    if state == 'PASS':
        lines.append('  [info] 在机 vk = %s（期望 %s）；13 项判据全绿'
                     % (result.get('deployed_vk'), result.get('expect_vk')))
    else:
        lines.append('  [info] 结论 FAIL：缺 %d 项%s'
                     % (len(result.get('missing', [])),
                        ('；' + result['behind']) if result.get('behind') else ''))
    return (1 if fail else 0), lines


# ---------------------------------------------------------------- 探针调用
def probe_cmd(args):
    return [sys.executable or 'python3', PROBE] + args


def run_probe(args, timeout=PROBE_TIMEOUT):
    """返回 (result dict 或 None, 失败原因)。探针 rc=1（结论 FAIL）不算调用失败。"""
    try:
        r = subprocess.run(probe_cmd(args), capture_output=True, text=True, timeout=timeout)
    except Exception as e:                                   # noqa: BLE001
        return None, '%s: %s' % (type(e).__name__, e)
    out = (r.stdout or '').strip()
    try:
        return json.loads(out.splitlines()[-1] if out else ''), ''
    except (ValueError, IndexError):
        return None, 'rc=%d %s' % (r.returncode, (r.stderr or out or '无输出').strip().splitlines()[-1:])


def load_result():
    args = ['--json']
    if EXPECT_VK:
        args += ['--expect-vk', EXPECT_VK]
    return run_probe(args)


# ---------------------------------------------------------------- A 静态判据
def read_repo(rel):
    p = os.path.join(ROOT, rel)
    if not os.path.isfile(p):
        return None
    with open(p, 'r', encoding='utf-8', errors='replace') as f:
        return f.read()


def check_static(rep):
    cd = read_repo(CHECK_DOCTOR) or ''
    mall = re.search(r'^ALL="([^"]*)"', cd, re.M)
    mfast = re.search(r'^FAST="([^"]*)"', cd, re.M)
    all_set = mall.group(1).split() if mall else []
    fast_set = mfast.group(1).split() if mfast else []
    if GATE not in all_set:
        rep.bad('%s 的 ALL 不含 %s（门写了没人跑 = 没有门；跑 scripts/check-doctor.sh --list 复查）'
                % (CHECK_DOCTOR, GATE))
    elif GATE in fast_set:
        rep.bad('%s 把 %s 放进了 FAST（fast 档必须纯 host，本门要一次 ssh）' % (CHECK_DOCTOR, GATE))
    else:
        rep.ok('%s 已接线：ALL 含 %s、FAST 不含（需要一次 ssh ⇒ 只进全量，口径同 §36/§43）'
               % (CHECK_DOCTOR, GATE))
    if read_repo(REPORT) is None:
        rep.bad('缺设计/实测报告 %s（判据口径必须在报告里能读）' % REPORT)
    else:
        rep.ok('报告在：%s' % REPORT)


# ---------------------------------------------------------------- 反作弊自检（桩数据）
GOOD_UTS = '7.3.6-debug-vk189-suspend-ga6726a2def8f'
FIXTURE_SECTIONS = {
    'UNAME': [GOOD_UTS],
    'MODDIR': ['yes'],
    'MODCOUNT': ['1505'],
    'VERMAGIC': ['%s SMP preempt mod_unload aarch64' % GOOD_UTS],
    'WPCTL': ['Audio',
              ' ├─ Devices:',
              ' │      46. Built-in Audio [alsa]',
              ' ├─ Sinks:',
              ' │  *   46. 内置音频 Speaker playback  [vol: 0.40]',
              ' ├─ Sources:',
              ' │  *   47. Internal analog microphone  [vol: 1.00]',
              ' ├─ Filters:',
              ' └─ Streams:',
              'Video',
              ' ├─ Devices:',
              ' └─ Sinks:'],
    'FASTRPC': ['present'],
    'QRTR': ['1'],
    'VIDEO_DEV': ['17'],
    'VIDEO_SYS': ['17'],
    'SMR': ['0'],
    'DRM': ['card0-DSI-1:connected', 'card0-DP-1:disconnected', 'card1-DSI-1:disconnected'],
    'UPTIME': ['4000'],
    'WIFI': ['2: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP>',
             '    inet 192.168.7.1/24 brd 192.168.7.255 scope global wlan0'],
    'WIFI_RETRY': [],
    'BT': ['hci0', 'Controller 00:11:22:33:44:55 elden', 'Powered: yes'],
}
FIXTURE_REGISTRY = [
    ['vk198', 'replay-736 分支 baseline-736 = `563bea0f74a5`，DTB d3d766d2'],
    ['vk199', 'replay-736-chipid 分支 chipid-44050001 = `a6726a2def8f`，DTB 8d1468a4'],
]


def fixture(**overrides):
    sec = {k: list(v) for k, v in FIXTURE_SECTIONS.items()}
    sec.update(overrides)
    return sec


def write_fixture(dirpath, name, sections, expect_vk='vk199', registry=None):
    p = os.path.join(dirpath, name)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump({'sections': sections, 'expect_vk': expect_vk,
                   'registry': registry or FIXTURE_REGISTRY}, f)
    return p


def selftest():
    print('\n== 46-selftest 反作弊（坏件必红 / 好件必绿 / 离线不许 PASS） ==')
    hits = 0
    total = 0
    tmpdir = tempfile.mkdtemp(prefix='doctor46-selftest.')

    def case(label, sections, want_rc, want_line='', expect_vk='vk199', registry=None):
        nonlocal hits, total
        total += 1
        p = write_fixture(tmpdir, 'case%d.json' % total, sections, expect_vk, registry)
        result, why = run_probe(['--input', p, '--json'], timeout=60)
        if result is None:
            print('  SELFTEST FAIL %s ⇒ 探针调不起来：%s' % (label, why))
            return
        rc, lines = classify(result)
        blob = '\n'.join(lines)
        good = rc == want_rc and (want_line in blob if want_line else True)
        if good:
            print('  SELFTEST ok   %s ⇒ rc=%d%s' % (label, rc, ('，抓到「%s」' % want_line) if want_line else ''))
            hits += 1
        else:
            print('  SELFTEST FAIL %s ⇒ rc=%d（期望 %d）%s'
                  % (label, rc, want_rc, ('；漏过「%s」' % want_line) if want_line else ''))

    # ① 健康桩必须绿
    case('健康桩（vk199 + 13 项全绿）', fixture(), 0, '13 项判据全绿')
    # ② 落后一版：在机 vk198 < 期望 vk199
    case('落后一版（在机 vk198 < 期望 vk199）',
         fixture(UNAME=['7.3.6-debug-vk189-suspend-g563bea0f74a5'],
                 VERMAGIC=['7.3.6-debug-vk189-suspend-g563bea0f74a5 SMP preempt mod_unload aarch64']),
         1, '落后 1 个 vk')
    # ③ 缺 fastrpc
    case('缺 /dev/fastrpc-adsp', fixture(FASTRPC=['absent']), 1, 'fastrpc-adsp')
    # ④ 缺音频 sink
    case('缺音频 Speaker sink',
         fixture(WPCTL=['Audio', ' ├─ Sinks:', ' ├─ Sources:',
                        ' │  *   47. Internal analog microphone', ' ├─ Streams:']),
         1, 'audio-speaker')
    # ⑤ SMR 越界非零
    case('SMR mask 越界 22 行', fixture(SMR=['22']), 1, 'smr-out-of-range')
    # ⑥ video 计数不符
    case('video 计数不符（17 vs 16）', fixture(VIDEO_SYS=['16']), 1, 'video-nodes')
    # ⑦ vermagic 不一致
    case('vermagic 与 uname -r 不一致',
         fixture(VERMAGIC=['7.3.1-debug-vk189-suspend-g4da9a8b69fc8 SMP preempt aarch64']),
         1, 'vermagic')
    # ⑧ 模块树缺失
    case('模块树缺失（/lib/modules 不存在）', fixture(MODDIR=['no'], MODCOUNT=['0']), 1, 'modules-dir')
    # ⑨a boot 早期无 IPv4（uptime 21 s，15 s 重试后仍无）⇒ 时序 SKIP，不判红（PITFALLS #837）
    case('boot 早期无 IPv4（uptime 21 s）⇒ 时序 SKIP 不判红',
         fixture(UPTIME=['21'], WIFI=['2: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP>'], WIFI_RETRY=[]),
         0, 'PITFALLS #837')
    # ⑨b 反例：uptime 足够仍无 IPv4（15 s 重试后仍无）⇒ 必须判红到 wifi-ipv4
    case('uptime 200 s 仍无 IPv4 ⇒ 必须判红',
         fixture(UPTIME=['200'], WIFI=['2: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP>'], WIFI_RETRY=[]),
         1, 'wifi-ipv4')
    # ⑨c 反例边界：首探无址、15 s 重试后有址 ⇒ 判绿（重试真的生效）
    case('首探无址 + 15 s 重试后有址 ⇒ 判绿',
         fixture(UPTIME=['21'], WIFI=['2: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP>'],
                 WIFI_RETRY=['2: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP>',
                             '    inet 114.214.224.32/21 brd 114.214.231.255 scope global wlan0']),
         0, '13 项判据全绿')
    # ⑩ 设备不可达必须诚实 SKIP（走真 ssh 到 127.0.0.1:1，不是桩 JSON）
    total += 1
    result, why = run_probe(['--host', '127.0.0.1', '--ssh-port', '1', '--json'], timeout=60)
    if result is None:
        print('  SELFTEST FAIL 设备不可达 ⇒ 探针没有给出 JSON：%s' % why)
    else:
        rc, lines = classify(result)
        if rc == 0 and result.get('state') == 'SKIP' and any('SKIP 设备不可达' in l for l in lines):
            print('  SELFTEST ok   设备不可达 ⇒ 诚实 SKIP（rc=0），不是 PASS')
            hits += 1
        else:
            print('  SELFTEST FAIL 设备不可达 ⇒ state=%r rc=%d（必须是 SKIP/0）' % (result.get('state'), rc))

    import shutil
    shutil.rmtree(tmpdir, ignore_errors=True)
    if hits != total:
        print('  SELFTEST FAIL %d/%d' % (hits, total))
        return 1
    print('  SELFTEST OK %d/%d' % (hits, total))
    return 0


def run_selftest_inline():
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

print('\n== 46. 设备部署门（进度最新且功能最全：在机 vk ≥ 账本末行 + 功能矩阵） ==')
rep = Report()
check_static(rep)
if os.path.isfile(PROBE):
    result, why = load_result()
    if result is None:
        rep.bad('探针 %s 调用失败：%s' % (os.path.relpath(PROBE, ROOT), why))
    else:
        rc, lines = classify(result)
        for ln in lines:
            if '[FAIL]' in ln:
                rep.bad(ln.strip()[len('[FAIL]'):].strip())
            elif '[warn]' in ln:
                rep.warnf(ln.strip()[len('[warn]'):].strip())
            else:
                rep.lines.append(ln)
        rep.info('探针读数见 out/device-deployed/latest.json（真机跑过才有；自检/负例不落盘）')
else:
    rep.bad('缺探针 %s' % os.path.relpath(PROBE, ROOT))
rep.show()
if not NO_SELFTEST:
    print()
    run_selftest_inline()
sys.exit(0 if rep.fail == 0 else 1)
