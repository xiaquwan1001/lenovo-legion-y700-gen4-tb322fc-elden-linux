"""Frozen H09 text audit + in-memory D02 contract drills. No launch mode."""
from hashlib import sha256
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
RUN = 'elden-20261231T090126Z'
A = ROOT / 'kernel/build/reports/artifacts' / ('daily-' + RUN)
O = ROOT / 'device/out' / ('daily-' + RUN)
PLAN = ROOT / 'kernel/build/scripts/daily-acceptance.py'
LEDGER = A / 'accepted.tsv'
LAUNCH = A / 'H09/launch.sh.txt'
WINDOW = O / 'H09/window.sh'
PINS = {
    PLAN: 'fc44b4b85c1184398c660fb386d8e1246af541599fdcd21d4f9f6fff99251786',
    ROOT / 'kernel/build/drafts/vk214-daily-acceptance.md': '4413938e3f44277df956bab0dbfe6641bcbe588e4a42a1346bc41ed93b6242d9',
    LEDGER: '5269dc2f8f4f2c2a213969feb67bc3c96e620deb88a7d16fe62e66e24e5b0162',
    LAUNCH: '2eeeb58304cbcac46f1ac2b1492f5d8e50316c18f4816271c4fdf177f03cd728',
}


def digest(data):
    return sha256(data).hexdigest()


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def anchors(files):
    for path, pin in PINS.items():
        require(digest(files[path]) == pin, str(path.relative_to(ROOT)))
    ledger = dict(line.split('\t') for line in files[LEDGER].decode().splitlines())
    for card in ('H09', 'D01'):
        require(digest(files[A / card / 'result.md']) == ledger[card], card)
    launch = files[LAUNCH].decode().splitlines()
    require('[[ $TASK == D00 || $TASK == D01 ]]' in launch and
            any(r'PROBE_TIMEOUT\t200\n' in line for line in launch), 'outer gate')
    require(files.get(WINDOW), 'window missing')
    sha = digest(files[WINDOW])
    require(f'[[ $(sha "$O/H09/window.sh") = {sha} ]]' in launch and
            f'`{sha}`' in files[A / 'H09/result.md'].decode(), 'window drift')
    return len(ledger)


def budget(output):
    rows = [s.split('\t') for s in output.splitlines() if s.startswith('D02\t')]
    require(len(rows) == 1 and len(rows[0]) == 5 and rows[0][1:4] == ['真机', '60min', 'D01'], 'ready')
    return int(rows[0][2].removesuffix('min')) * 60


# Synthetic payload and labels only. No review, shell body, device or session data.
PAYLOAD = b'<inert D02 test vector>'
PROD = dict(uts='production', slot='b', root='root-A', boot='boot-A', grub='cfg-A')
# Planning envelope in seconds, NOT measurements or a DPMS result parser.
RENDER, CYCLES, TOUCH, OTHER = 2 * 70, 20 * 12, 300, 90
LOAD = RENDER + CYCLES + TOUCH + OTHER
ACTIONS = ('baseline.run', 'baseline.restore', 'candidate.run', 'candidate.restore')


def handoff():
    calls = {}
    for name in ACTIONS:
        phase, action = name.split('.')
        sub = 'D02/round-1/' + phase
        calls[name] = dict(PHASE=phase, ROUND='1', ACTION=action, TAB='fixture', IMG='image-A',
                           UTS='production' if phase == 'baseline' else 'candidate',
                           BOOT_ID='p1' if phase == 'baseline' else 'c1', E='e/' + sub, W='w/' + sub,
                           payload=PAYLOAD)
    return calls


def simulate(total, calls, *, timeout=900, start=1800, duration=LOAD, baseline=0, health=0,
             quick=0, probe=0, restore=0, cleanup=90, guard=True, post=PROD, returned='p2',
             new_failed=False, screen=True, tail=360, return_ssh=90):
    """Model one round, not a runner. start includes baseline, boot, samples and quick."""
    work = total * 85 // 100
    require(0 < timeout <= total, 'timeout range')
    trace = []

    def invoke(name, spent, limit, rc):
        trace.append(name)
        call = calls.get(name, {})
        phase, action = name.split('.')
        uts, bid = ('production', 'p1') if phase == 'baseline' else ('candidate', 'c1')
        if (digest(call.get('payload', b'')) != digest(PAYLOAD) or
                (call.get('ACTION'), call.get('PHASE'), call.get('ROUND')) != (action, phase, '1') or
                (call.get('UTS'), call.get('BOOT_ID')) != (uts, bid) or
                (call.get('TAB'), call.get('IMG')) != ('fixture', 'image-A') or
                any(call.get(k) != f'{k.lower()}/D02/round-1/{phase}' for k in ('E', 'W'))):
            return 65
        return 124 if spent >= limit else rc  # conservatively reject at deadline

    # No candidate after a failed baseline. A normal baseline restore is work,
    # whereas cleanup after a failed run belongs to the recovery path.
    primary = invoke('baseline.run', 30, timeout, baseline)
    clean = invoke('baseline.restore', 30, 120, 0)
    if primary or clean:
        return primary or clean, clean if primary else 0, trace + ['no-boot']
    trace.append('health-gate')  # proposed evidence gate, NOT a D02 health action
    spent = 0
    recovery = 0
    if health:
        primary = health
    else:
        trace.append('quick')
        limit = min(timeout, work - start)
        primary = quick or invoke('candidate.run', duration, limit, probe)
        spent = 0 if quick else min(duration, max(0, limit))
    if not guard:
        return primary, 65, trace  # no cleanup/reboot against an unknown target
    if not health:  # clean armed before quick, even when run was never entered
        recovery = invoke('candidate.restore', cleanup, 120, restore)
        spent += min(cleanup, 120)
    if return_ssh >= 180:  # included in tail; no verified post or screen
        return primary, recovery or 124, trace + ['return-timeout']
    trace.append('post')
    if post != PROD or returned in ('', 'd00', 'p1', 'c1') or new_failed or not screen:
        recovery = recovery or 65
    if start + spent + tail >= total:
        recovery = recovery or 124
    return primary, recovery, trace


def drills(files, ready, total):
    count = 0

    def reject(reason, fn, arg):
        nonlocal count
        try:
            fn(arg)
        except ValueError as exc:
            require(str(exc) == reason, 'wrong rejection: ' + reason)
            count += 1
            return
        raise ValueError('unexpected acceptance: ' + reason)

    reject('window missing', anchors, {k: v for k, v in files.items() if k != WINDOW})
    reject('window drift', anchors, {**files, WINDOW: files[WINDOW] + b' '})
    reject('D01', anchors, {**files, A / 'D01/result.md': b''})
    reject('H09', anchors, {**files, A / 'H09/result.md': b''})
    reject(str(LEDGER.relative_to(ROOT)), anchors, {**files, LEDGER: files[LEDGER].split(b'D01\t')[0]})
    reject(str(LAUNCH.relative_to(ROOT)), anchors, {**files, LAUNCH: b''})
    for bad in ('', ready + ready, ready.replace('D02\t真机\t60min\tD01', 'D02\t真机\t60min\tD00')):
        reject('ready', budget, bad)

    for limit in (0, total + 1):
        reject('timeout range', lambda t: simulate(total, handoff(), timeout=t), limit)

    normal = ['baseline.run', 'baseline.restore', 'health-gate', 'quick',
              'candidate.run', 'candidate.restore', 'post']

    def check(name, pair, trace=normal, change=None, **kw):
        nonlocal count
        calls = handoff()
        if change:
            calls['candidate.run'].update(change)
        p, r, seen = simulate(total, calls, **kw)
        require((p, r) == pair and seen == trace, name)
        print(f'model {name}: primary={p} restore={r} exit={p or r}')
        count += 1

    check('handoff', (0, 0))
    check('wrong-phase-dir', (65, 0), change={'W': 'w/D02/round-1/baseline'})
    check('old-boot', (65, 0), change={'BOOT_ID': 'p1'})
    check('probe-missing', (65, 0), change={'payload': b''})
    check('probe-drift', (65, 0), change={'payload': b'changed'})
    check('baseline-failed', (70, 0), normal[:2] + ['no-boot'], baseline=70)
    check('health-missing', (74, 0), normal[:3] + ['post'], health=74)
    check('quick-failed', (71, 0), normal[:4] + normal[5:], quick=71)
    check('legacy-200s', (124, 0), timeout=200)
    check('wall-cut', (124, 0), start=2400)
    check('unknown-target', (72, 65), normal[:5], guard=False, probe=72)
    check('double-error', (73, 78), probe=73, restore=78)
    check('restore-only', (0, 78), restore=78)
    check('cleanup-timeout', (0, 124), cleanup=121)
    check('return-ssh-timeout', (0, 124), normal[:-1] + ['return-timeout'], return_ssh=181)
    check('return-late', (0, 124), tail=1000)
    check('post-drift', (0, 65), post={**PROD, 'grub': 'changed'})
    check('no-fresh-return', (0, 65), returned='p1')
    check('new-failed', (0, 65), new_failed=True)
    check('no-off-readback', (0, 65), screen=False)
    return count


def main():
    require(len(sys.argv) == 1, 'no arguments supported')
    files = {}
    for path in (*PINS, WINDOW, A / 'H09/result.md', A / 'D01/result.md'):
        require(path.resolve() == path and path.is_file(), str(path.relative_to(ROOT)))
        files[path] = path.read_bytes()
    n = anchors(files)
    ready = subprocess.run([sys.executable, '-I', '-B', str(PLAN), 'ready', '--run', RUN],
                           stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10, check=True).stdout
    total = budget(ready)
    print(f'offline: ledger={n} ready={len(ready.splitlines())} D02<-D01 {total}s; outer=D00,D01 only')
    print(f'model load={LOAD}s work={total * 85 // 100}s reserve={total * 15 // 100}s')
    count = drills(files, ready, total)
    print(f'{count} checks matched; simulation only; D02 launch NOT supported')


if __name__ == '__main__':
    try:
        main()
    except (OSError, subprocess.SubprocessError, ValueError, KeyError) as exc:
        sys.exit('offline audit stopped: ' + (str(exc) if isinstance(exc, ValueError) else type(exc).__name__))
