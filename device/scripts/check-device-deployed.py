#!/usr/bin/env python3
"""check-device-deployed.py — 「设备部署 = 进度最新且功能最全」自动检测门（纯主机侧 + 一次只读 ssh）。

立此门的原因（2026-12-04 用户明确要求：设备上跑的必须是**进度最新且功能最全**的那一版）：
  vk 账本（`kernel/build/versions/vk-registry.tsv`）记录的是「造了什么」，不等于「设备上跑了什么」；
  同一台机器上既有过「内核 UTS 是新的、模块树没部署」的假绿，也有过「内核新了但功能件没上」
  （例：T82 的 SMR mask 越界 22 行，件上机后才是 0）。这层判断此前只靠人肉读
  `device-regression.sh` 与 `reports/*-device-*.md`，没有任何一条机器判据。
  本探针把「在机内核 ↔ vk 账本」与「功能矩阵」钉成一次 ssh 取全的 JSON 读数。

判据（每条 ↔ 探针段 ↔ 阈值；真机读数见 device/archive/20261219-reports-old/device-deployed-gate-20261204.md）：
  内核面
    uts              `uname -r` 非空
    modules-dir      `/lib/modules/$(uname -r)` 存在且 `.ko*` 数 > 0（UTS ↔ 模块树同名 = 零部署的前提）
    vermagic         采样一个模块的 `modinfo -F vermagic` 首词 == `uname -r`（模块树与内核同代）
    vk-current       在机 UTS 反查到 registry 的 vk 号 ≥ 期望 vk（缺省 = registry 最后一行；`--expect-vk` 覆盖）
  功能面（报告 device/archive/20261219-reports-old/t82-preserve-mask-device-20261204.md 与 vk197/vk199 行的判据）
    audio-speaker    `wpctl status` 的 Sinks 段有名字含 Speaker 的硬件 PCM
    audio-mic        `wpctl status` 的 Sources 段有名字含 Microphone 的硬件 PCM
    fastrpc-adsp     `/dev/fastrpc-adsp` 存在
    qrtr-svc-400     `qrtr-lookup | grep -cE '^ *400 '` ≥ 1（口径同 kernel/sensors/scripts/deploy-ssc-sensors.sh）
    video-nodes      `/dev/video*` 计数 == `/sys/class/video4linux/` 里 `video[0-9]+` 的计数（且 > 0）
                     ★不能直接数目录：class 里还挂着 32 个 `v4l-subdev*`（本来就没有 /dev 节点，
                     访问走 media controller）⇒ 数目录会恒判 19 vs 51 假红（2026-12-04 实测）
    smr-out-of-range `dmesg | grep -c 'SMR mask .* out of range'` == 0（T82 治本件的判据）
    drm-dsi-1        `/sys/class/drm/card0-DSI-1/status` == connected
    wifi-ipv4        无线网卡（wlan0 或 Debian trixie 可预测名 wlp*）有 IPv4（探针内置一次 15 s 重试；重试后仍无址但
                     uptime < 90 s ⇒ 诚实 SKIP 不判红，见 PITFALLS #837）
    bt-controller    `/sys/class/bluetooth` 有 hciN（Powered=no 只 WARN，不判 FAIL）

三态：
  PASS  rc=0   全部达标
  FAIL  rc=1   落后 N 个 vk 或缺功能，逐条列「缺什么」
  SKIP  rc=0   设备不可达 → 打印 `[warn] SKIP 设备不可达（不判 PASS）`，不判 PASS 也不判 FAIL

输出：
  人读 = `== … ==` + `  [ok]/[FAIL]/[warn]` 行（doctor 同款）；`--json` = 机器可读结果。
  落盘 = `device/out/device-deployed/<UTC>.json` + `latest.json`（仅真实默认目标时写；负例/自测目标不写，
  免得 `--host 127.0.0.1` 的离线自检把 latest.json 刷成 SKIP）。

用法：
  device/scripts/check-device-deployed.py                       # 一次 ssh，人读
  device/scripts/check-device-deployed.py --json                # 机器可读
  device/scripts/check-device-deployed.py --expect-vk vk200     # 显式指定期望 vk（缺省 = registry 最后一行）
  device/scripts/check-device-deployed.py --input FIXTURE.json --json   # 离线复算（桩数据，零设备）
环境变量：DEVICE_DEPLOYED_HOST / DEVICE_DEPLOYED_PORT 覆盖目标（缺省 root@192.168.7.1:22）。
"""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys

SELFDIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('DEVICE_DEPLOYED_ROOT') or os.path.abspath(os.path.join(SELFDIR, '..', '..'))
REGISTRY = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-registry.tsv')
OUT_DIR = os.path.join(ROOT, 'device', 'out', 'device-deployed')
DEFAULT_HOST = '192.168.7.1'
DEFAULT_USER = 'root'
DEFAULT_PORT = 22
PROBE_TIMEOUT = 150
GATE = 'check-device-deployed.py'
WIFI_GRACE_UPTIME = 90   # boot 早期 DHCP 宽限（秒）；超时仍无 IPv4 才判红（PITFALLS #837）

# 一次 ssh 取全（POSIX sh 片段；只读）。每段以 `@@NAME` 开头，缺 `@@DONE` = 没跑完 = 不可达。
PROBE = r'''export LC_ALL=C
U=$(uname -r 2>&1)
echo '@@UNAME'; echo "$U"
echo '@@MODDIR'; if [ -d "/lib/modules/$U" ]; then echo yes; else echo no; fi
echo '@@MODCOUNT'; find "/lib/modules/$U" -name '*.ko*' 2>/dev/null | wc -l
echo '@@VERMAGIC'; m=$(find "/lib/modules/$U" -name '*.ko*' 2>/dev/null | head -1); if [ -n "$m" ]; then modinfo -F vermagic "$m" 2>&1; fi
echo '@@WPCTL'; setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 HOME=/run/user/1001 wpctl status 2>&1
echo '@@FASTRPC'; if [ -e /dev/fastrpc-adsp ]; then echo present; else echo absent; fi
echo '@@QRTR'; qrtr-lookup 2>&1 | grep -cE '^ *400 '
echo '@@VIDEO_DEV'; ls -d /dev/video* 2>/dev/null | wc -l
echo '@@VIDEO_SYS'; ls /sys/class/video4linux 2>/dev/null | grep -c '^video[0-9]'
echo '@@SMR'; dmesg 2>/dev/null | grep -c 'SMR mask .* out of range'
echo '@@DRM'; for s in /sys/class/drm/*/status; do [ -e "$s" ] && echo "$(basename "$(dirname "$s")"):$(cat "$s")"; done
echo '@@UPTIME'; cut -d. -f1 /proc/uptime 2>/dev/null
echo '@@WIFI'; W=$(for i in wlan0 wlp1s0 wlp*; do [ -d "/sys/class/net/$i" ] || continue; ip -4 addr show "$i" 2>&1; break; done); echo "$W"
echo '@@WIFI_RETRY'; case "$W" in *'inet '*) : ;; *) sleep 15; for i in wlan0 wlp1s0 wlp*; do [ -d "/sys/class/net/$i" ] || continue; ip -4 addr show "$i" 2>&1; break; done ;; esac
echo '@@BT'; ls /sys/class/bluetooth 2>/dev/null; timeout -k 2 5 bluetoothctl show 2>&1 | grep -E '^(Controller|Powered|Name):'
echo '@@DONE'
'''


def parse_probe(text):
    """`@@NAME` 分段 → {NAME: [行]}（同 §43 口径）。"""
    sec = {}
    cur = None
    for line in (text or '').splitlines():
        if line.startswith('@@'):
            cur = line[2:].strip()
            sec[cur] = []
        elif cur is not None:
            sec[cur].append(line)
    return sec


def run_ssh(host, port, user):
    """返回 (sections 或 None, 失败原因)。"""
    cmd = ['ssh', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8']
    if port != 22:
        cmd += ['-p', str(port)]
    cmd += ['%s@%s' % (user, host), PROBE]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=PROBE_TIMEOUT)
    except Exception as e:                                   # noqa: BLE001 —— 离线/超时都只影响"能不能查"
        return None, '%s: %s' % (type(e).__name__, e)
    sec = parse_probe(r.stdout)
    if r.returncode != 0 or 'DONE' not in sec:
        why = (r.stderr or r.stdout or '').strip().splitlines()
        return None, 'rc=%d %s' % (r.returncode, why[-1] if why else '无输出')
    return sec, ''


# ---------------------------------------------------------------- vk 账本
def load_registry(path):
    """kernel/build/versions/vk-registry.tsv → [(vk, notes)]（跳过注释/空行；notes = 第 4 列起）。"""
    rows = []
    try:
        with open(path, 'r', encoding='utf-8', errors='replace') as f:
            for ln in f:
                ln = ln.rstrip('\n')
                if not ln.strip() or ln.lstrip().startswith('#'):
                    continue
                cols = ln.split('\t')
                if not cols[0].startswith('vk'):
                    continue
                rows.append((cols[0], '\t'.join(cols[3:])))
    except OSError:
        return []
    return rows


def vk_num(vk):
    m = re.match(r'^vk(\d+)', vk or '')
    return int(m.group(1)) if m else None


def resolve_candidates(uts, rows):
    """在机 UTS → 命中的 registry vk 列表（升序；空 = 反查不到）。

    匹配口径：UTS 全文出现在行内，或 UTS 的 `-g<12hex>` 提交后缀（含 backtick 引用形态）出现在行内。
    多个命中是真实形态：vk199/vk200 共用 UTS（同提交、不同件），内核面只能判到最高匹配。
    """
    if not uts:
        return []
    tokens = set(re.findall(r'-g([0-9a-f]{12})(?:-dirty)?$', uts))
    hits = [vk for vk, notes in rows if uts in notes or any(t in notes for t in tokens)]
    return sorted(hits, key=lambda v: vk_num(v) or -1)


# ---------------------------------------------------------------- 判定
def evaluate(sections, rows, expect_vk):
    """sections + registry → 结果 dict（PASS/FAIL）。SKIP 只在 run_ssh 失败时由外层给。"""
    lines_of = lambda name: sections.get(name, [])          # noqa: E731

    def one(name):
        v = lines_of(name)
        return v[-1].strip() if v else ''

    def as_int(name):
        v = one(name)
        return int(v) if re.fullmatch(r'\d+', v or '') else None

    checks = []
    warnings = []

    def add(cid, ok, detail):
        checks.append({'id': cid, 'ok': bool(ok), 'detail': detail})

    uts = one('UNAME')
    add('uts', bool(uts) and uts not in ('', 'unknown'), 'uname -r = %s' % (uts or '(空)'))

    moddir = one('MODDIR')
    modcount = as_int('MODCOUNT')
    add('modules-dir', moddir == 'yes' and (modcount or 0) > 0,
        '/lib/modules/%s 存在=%s，.ko* 数=%s' % (uts or '(空)', moddir or '?', modcount if modcount is not None else '?'))

    vermagic = one('VERMAGIC')
    vmg_uts = vermagic.split()[0] if vermagic.split() else ''
    add('vermagic', bool(uts) and vmg_uts == uts,
        '模块 vermagic 首词=%s vs uname -r=%s' % (vmg_uts or '(空)', uts or '(空)'))

    candidates = resolve_candidates(uts, rows)
    deployed_vk = candidates[-1] if candidates else None
    if len(candidates) > 1:
        warnings.append('在机 UTS 命中多个 vk 行（%s，共用同一提交）⇒ 内核面只判到最高匹配 %s；'
                        '两者差异只能由功能矩阵（如 smr-out-of-range）区分'
                        % (', '.join(candidates), deployed_vk))
    want_num = vk_num(expect_vk)
    got_num = vk_num(deployed_vk)
    if deployed_vk is None:
        add('vk-current', False,
            '在机 UTS %r 在 kernel/build/versions/vk-registry.tsv 里反查不到 vk 行（期望 %s）' % (uts, expect_vk))
    elif want_num is not None and got_num is not None and got_num < want_num:
        add('vk-current', False,
            '落后 %d 个 vk：在机 %s < 期望 %s（UTS %s）' % (want_num - got_num, deployed_vk, expect_vk, uts))
    else:
        add('vk-current', True, '在机 %s ≥ 期望 %s（UTS %s）' % (deployed_vk, expect_vk, uts))

    # 音频：wpctl status 的 Sinks / Sources 段
    sinks, sources, cur = [], [], None
    for ln in lines_of('WPCTL'):
        s = ln.strip()
        if re.search(r'(^|\W)Sinks:', s):
            cur = 'sink'
            continue
        if re.search(r'(^|\W)Sources:', s):
            cur = 'source'
            continue
        if re.match(r'^[├└]─ \w+:', s) or s in ('Audio', 'Video') or s.startswith('Video'):
            cur = None
            continue
        if cur == 'sink' and 'speaker' in s.lower():
            sinks.append(s)
        elif cur == 'source' and 'microphone' in s.lower():
            sources.append(s)
    add('audio-speaker', bool(sinks),
        'wpctl Sinks 含 Speaker：%s' % (sinks[0] if sinks else '无（PCM 未列 / pipewire 未起）'))
    add('audio-mic', bool(sources),
        'wpctl Sources 含 Microphone：%s' % (sources[0] if sources else '无（PCM 未列 / pipewire 未起）'))

    add('fastrpc-adsp', one('FASTRPC') == 'present',
        '/dev/fastrpc-adsp = %s' % (one('FASTRPC') or '?'))
    qrtr = as_int('QRTR')
    add('qrtr-svc-400', (qrtr or 0) >= 1, 'qrtr-lookup svc 400 计数 = %s' % (qrtr if qrtr is not None else '?'))
    vdev, vsys = as_int('VIDEO_DEV'), as_int('VIDEO_SYS')
    add('video-nodes', vdev is not None and vdev == vsys and vdev > 0,
        '/dev/video* = %s vs /sys/class/video4linux/video[0-9]* = %s' % (vdev, vsys))
    smr = as_int('SMR')
    add('smr-out-of-range', smr == 0,
        'dmesg "SMR mask .* out of range" 计数 = %s（应 0；见 device/archive/20261219-reports-old/t82-preserve-mask-device-20261204.md）'
        % (smr if smr is not None else '?'))
    drm = {}
    for ln in lines_of('DRM'):
        name, sep, state = ln.partition(':')
        if sep:
            drm[name.strip()] = state.strip()
    add('drm-dsi-1', drm.get('card0-DSI-1') == 'connected',
        'card0-DSI-1 = %s（connected 连接器：%s）'
        % (drm.get('card0-DSI-1', '缺失'), ', '.join(sorted(k for k, v in drm.items() if v == 'connected')) or '无'))

    # wifi-ipv4：判据是状态量，boot 早期（DHCP 未落）不许判红 —— 探针已内置一次 15 s 重试，
    # 重试后仍无址但 uptime < 90 s ⇒ 诚实 SKIP（PITFALLS #837；反例：uptime ≥ 90 s 仍无址就判红）。
    wifi = '\n'.join(lines_of('WIFI') + lines_of('WIFI_RETRY'))
    uptime = as_int('UPTIME')
    m4 = re.search(r'inet (\S+)', wifi)
    if m4:
        add('wifi-ipv4', True, 'wifi IPv4 = %s' % m4.group(1))
    elif uptime is not None and uptime < WIFI_GRACE_UPTIME:
        add('wifi-ipv4', True, 'boot 早期（uptime %d s < %d s）wifi 无 IPv4 ⇒ SKIP 不判红（PITFALLS #837）'
            % (uptime, WIFI_GRACE_UPTIME))
        warnings.append('wifi 无 IPv4 但 boot 仅 %d s（15 s 重试后仍无）⇒ 按 PITFALLS #837 判时序 SKIP；'
                        'uptime ≥ %d s 仍无址才是真缺陷' % (uptime, WIFI_GRACE_UPTIME))
    else:
        add('wifi-ipv4', False, 'wifi IPv4 = 无（uptime %s，已含 15 s 重试）'
            % (uptime if uptime is not None else '?'))

    bt = lines_of('BT')
    hci = [ln.strip() for ln in bt if re.fullmatch(r'hci\d+', ln.strip())]
    powered = any('Powered: yes' in ln for ln in bt)
    add('bt-controller', bool(hci), 'bt 控制器 = %s' % (', '.join(hci) or '无（/sys/class/bluetooth 空）'))
    if hci and not powered:
        warnings.append('bt 控制器 %s 存在但 Powered: no（蓝牙栈未上电；不判 FAIL）' % ', '.join(hci))

    missing = [c['detail'] for c in checks if not c['ok']]
    state = 'FAIL' if missing else 'PASS'
    behind = ''
    if deployed_vk is not None and want_num is not None and got_num is not None and got_num < want_num:
        behind = '落后 %d 个 vk（%s < %s）' % (want_num - got_num, deployed_vk, expect_vk)
    return {
        'schema': 1,
        'state': state,
        'expect_vk': expect_vk,
        'deployed_vk': deployed_vk,
        'uts': uts,
        'checks': checks,
        'missing': missing,
        'warnings': warnings,
        'behind': behind,
    }


def make_report(result, host, port, source):
    now = datetime.datetime.now(datetime.timezone.utc)
    result = dict(result)
    result.update({
        'ts_utc': now.strftime('%Y-%m-%dT%H:%M:%SZ'),
        'host': host,
        'port': port,
        'source': source,
    })
    return result


def render(result):
    lines = ['== 设备部署门（进度最新且功能最全） ==']
    for c in result.get('checks', []):
        tag = '[ok]  ' if c['ok'] else '[FAIL]'
        lines.append('  %s %s：%s' % (tag, c['id'], c['detail']))
    for w in result.get('warnings', []):
        lines.append('  [warn] %s' % w)
    if result.get('state') == 'PASS':
        lines.append('== 结论: PASS（在机 %s，期望 %s） ==' % (result.get('deployed_vk'), result.get('expect_vk')))
    else:
        lines.append('== 结论: FAIL — 缺 %d 项%s =='
                     % (len(result.get('missing', [])),
                        ('；' + result['behind']) if result.get('behind') else ''))
    return lines


def skip_message(why):
    return '[warn] SKIP 设备不可达（不判 PASS）：设备查询失败（%s）；不判 PASS 也不判 FAIL' % (why or '未知')


def write_report(result):
    """device/out/device-deployed/<UTC>.json + latest.json（原子替换）。"""
    try:
        os.makedirs(OUT_DIR, exist_ok=True)
        stamp = result['ts_utc'].replace('-', '').replace(':', '')
        payload = json.dumps(result, ensure_ascii=False, indent=2) + '\n'
        path = os.path.join(OUT_DIR, '%s.json' % stamp)
        for p in (path, os.path.join(OUT_DIR, 'latest.json')):
            tmp = p + '.tmp'
            with open(tmp, 'w', encoding='utf-8') as f:
                f.write(payload)
            os.replace(tmp, p)
        return path
    except OSError as e:
        print('[warn] 报告落盘失败（%s）：%s' % (e, OUT_DIR), file=sys.stderr)
        return None


def main(argv):
    ap = argparse.ArgumentParser(description='设备部署门：进度最新且功能最全')
    ap.add_argument('--host', default=os.environ.get('DEVICE_DEPLOYED_HOST', DEFAULT_HOST))
    ap.add_argument('--ssh-port', type=int, default=int(os.environ.get('DEVICE_DEPLOYED_PORT', DEFAULT_PORT)))
    ap.add_argument('--user', default=DEFAULT_USER)
    ap.add_argument('--expect-vk', default='', help='期望 vk 号（缺省 = registry 最后一行）')
    ap.add_argument('--json', action='store_true', help='机器可读输出')
    ap.add_argument('--input', default='', help='离线复算：桩数据 JSON（{sections, registry?, expect_vk?}）')
    ap.add_argument('--no-write', action='store_true', help='不落盘（自检/负例）')
    a = ap.parse_args(argv)

    if a.input:
        try:
            with open(a.input, 'r', encoding='utf-8') as f:
                stub = json.load(f)
            sections = stub.get('sections') or {}
            rows = [(r[0], r[1]) for r in stub['registry']] if stub.get('registry') else load_registry(REGISTRY)
            expect = a.expect_vk or stub.get('expect_vk') or (rows[-1][0] if rows else '?')
        except (OSError, ValueError, KeyError, IndexError) as e:
            print('[FAIL] --input 读取失败：%s' % e, file=sys.stderr)
            return 1
        result = make_report(evaluate(sections, rows, expect), a.host, a.ssh_port, 'fixture')
    else:
        rows = load_registry(REGISTRY)
        if not rows:
            print('[FAIL] 读不到 kernel/build/versions/vk-registry.tsv（缺 {REGISTRY}）'.format(REGISTRY=REGISTRY), file=sys.stderr)
            return 1
        expect = a.expect_vk or rows[-1][0]
        if not re.match(r'^vk\d+', expect):
            print('[FAIL] --expect-vk 不是 vkN 形态：%r' % expect, file=sys.stderr)
            return 1
        sections, why = run_ssh(a.host, a.ssh_port, a.user)
        if sections is None:
            result = make_report({'state': 'SKIP', 'reason': why, 'checks': [], 'missing': [],
                                  'warnings': [], 'expect_vk': expect, 'deployed_vk': None, 'uts': ''},
                                 a.host, a.ssh_port, 'ssh')
            if a.json:
                print(json.dumps(result, ensure_ascii=False))
            else:
                print(skip_message(why))
            return 0
        result = make_report(evaluate(sections, rows, expect), a.host, a.ssh_port, 'ssh')

    # 负例/自测目标（--host 覆盖、--input、--no-write）不写 latest.json：离线自检不能把真读数刷成 SKIP
    real_target = (not a.no_write and not a.input and a.host == DEFAULT_HOST and a.ssh_port == DEFAULT_PORT)
    if real_target:
        path = write_report(result)
        if path and not a.json:
            print('  [info] 报告：%s' % os.path.relpath(path, ROOT))

    if a.json:
        print(json.dumps(result, ensure_ascii=False))
    else:
        print('\n'.join(render(result)))
    return 0 if result['state'] in ('PASS', 'SKIP') else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
