"""Single-round H09 + private Phoc integration fixture. Never an operator approval."""
import hashlib
import os
from pathlib import Path
import re
import runpy
import subprocess as sp
import time

if (not __debug__ or not Path('/mock/dev-lease').is_file() or Path('/run').exists() or
        Path('/dev/input').exists() or Path('/in/suite').read_text().strip() != 'seat'):
    raise SystemExit('requires test-daily-d02.sh seat')

SEAT = Path('/tmp/d02-control')
AUDIT = Path('/tmp/retired-seat')  # private test harness, never a source of receipts
TIMING = Path('/tmp/close-result')
BROKER = runpy.run_path('/test/d02-seat.py')
# H09 exit, ordinary returns, number of actual GTK cues, consumer published, keyboard enabled
CASES = {'ok': (0, 1, 12, True, True), 'bad-head': (17, 1, 0, False, False),
         'early': (17, 1, 1, False, False), 'lost': (255, 0, 1, False, False),
         'reject': (1, 1, 12, False, False), 'pin': (65, 1, 12, True, False),
         'ahead': (65, 1, 12, True, False), 'orphan': (255, 0, 12, False, False),
         'cancel': (255, 1, 12, True, True), 'sticky': (255, 0, 12, True, True),
         'blind': (17, 0, 0, False, False), 'late': (17, 0, 0, False, False),
         'hung': (17, 0, 0, False, False), 'expired': (255, 0, 12, True, True),
         'preexpired': (17, 0, 0, False, False), 'ok-error': (75, 0, 12, True, True),
         'resume-touch-ok': (255, 0, 12, False, False), 'resume-touch-close': (255, 0, 12, False, False)}
EXIT_FAULTS = {'exit-error', 'exit-signal', 'exit-delay', 'exit-mismatch'}
REJECT = {'foreign', 'wrong-exit'}
CASES.update(dict.fromkeys(EXIT_FAULTS | REJECT, (17, 0, 0, False, False)))
BAD_HEADER = {'bad-head', 'blind', 'late', 'hung', 'preexpired'} | EXIT_FAULTS | REJECT
COMPLETED = {'ok', 'ok-error'}
SEND_NS = 3_500_000_000
REPLY_NS = 4_000_000_000


def scenario():
    name = os.environ['D02_SEAT_CASE']
    rc, reboot, *_ = CASES[name]
    # Reuse the two-process recovery runner. The extra return belongs to
    # recover, not the original H09 window (which must still be 255/1).
    key = name if name == 'ok' or name.startswith('resume-') else 'seat-' + name
    return key, rc, 1, reboot


def wait(predicate, timeout, proc=None):
    end = time.monotonic() + timeout
    while not predicate():
        if time.monotonic() >= end or (proc and proc.poll() is not None):
            raise RuntimeError('missing seat event')
        time.sleep(.025)


def post(path, data):
    part = path.with_suffix('.part')
    with part.open('x') as out:
        out.write(data + '\n')
    path.hardlink_to(part)
    part.unlink()


def actions(folder):
    return [line.split()[2] for line in (folder / 'ui').read_text().splitlines()]


def handoff(case, argv, state, reply):
    """Separate H09 processes. Only the capture-side supervisor owns the GTK pipe."""
    op, tmp, boot, pin = argv
    folder = SEAT / Path(tmp).name
    args = [tmp, os.environ['UTS'], boot, 'card1-DSI-1']
    identity = ' '.join(args)
    if op == 'surface':
        folder.mkdir(mode=0o700)
        assert state['lit'] and not state.get('touched')
        with (folder / 'diag').open('xb') as log:
            # Model a device-local controller, with no inherited H09 lock or SSH pipes.
            ids = [str(os.geteuid()), str(os.getegid())]
            fault = case.removeprefix('seat-')
            if fault == 'ok-error':
                fault = 'exit-error'
            script = ['/test/test-d02-seat-exit.py', fault] if fault in EXIT_FAULTS else ['/test/d02-seat.py']
            child = sp.Popen(['python3', '-IB', *script, *ids, *args], cwd=folder,
                             stdin=sp.DEVNULL, stdout=log, stderr=sp.STDOUT, start_new_session=True,
                             env=dict(PATH='/usr/bin'))
        wait((folder / 'ready').exists, 8, child)
        tag, binding = (folder / 'ready').read_text().rstrip().split(' ', 1)
        assert re.fullmatch('[0-9a-f]{32}', tag) and binding == identity
        state['tag'] = tag
        return
    prefix = f"{state['tag']} {identity}"
    assert (folder / 'ready').read_text() == prefix + '\n'
    final = folder / 'final'
    exited = folder / 'exited'

    def published():
        return exited.exists() and not (folder / 'exited.part').exists()

    start = None
    if op == 'keyboard':
        assert (Path(os.environ['E']) / 'touch.tsv').read_text().count('OFFLINE_ONLY') == 12
        assert actions(folder)[-1] == 'rest' and not final.exists()
        if case == 'seat-pin':
            pin = '0' * 64
        state['pin'] = pin
        post(folder / 'verified', prefix + ' ' + pin)
        if case in ('seat-cancel', 'seat-sticky', 'seat-expired'):
            wait(lambda: 'shown' in actions(folder), 8)
            if case == 'seat-sticky':
                Path('/tmp/fault').write_text('sticky')
            reply(code=255)  # no keyboard completion; restore must independently close it
        end = time.monotonic() + 148
        wait(final.exists, 148)
        if final.read_text() != prefix + ' ok\n':
            reply(code=65)
        # A valid final may precede a crash. Do not wait another full window.
        deadline = min(end, time.monotonic() + 3.5)
        while not published() and time.monotonic() < deadline:
            time.sleep(.025)
        if not published() or time.monotonic() >= end:
            reply(code=75)
    else:
        assert op == 'close'
        # Same local monotonic clock as the controller. Never restart the
        # four-second read budget after publishing or after the last poll.
        start = time.monotonic_ns()
        if case in ('seat-expired', 'seat-preexpired'):
            time.sleep(3.65)  # cancellation arrives after the controller's deadline
        before = final.exists()
        post(folder / 'close', f'{prefix} {start}')
        sent = time.monotonic_ns() - start
        while not published() and time.monotonic_ns() - start < REPLY_NS:
            time.sleep(.025)
        valid = final.exists() and final.read_text() in (prefix + ' ok\n', prefix + ' stopped\n')
        if case in ('seat-late', 'seat-hung'):
            assert valid
            time.sleep(4.1 if case == 'seat-late' else 8)  # preempted after a correct read
        elapsed = time.monotonic_ns() - start
        post(TIMING, f'{sent} {elapsed} {int(valid)} {int(before)}')
        # An independently stopped controller may already have published final
        # and exited. It cannot reject a stale request on our behalf.
        if not valid or not published() or sent >= SEND_NS or time.monotonic_ns() - start >= REPLY_NS:
            reply(code=75)
        # Never let the generic operator stub supply this failure for us.
        assert case != 'resume-touch-close', 'missing observer failure'
        if case == 'seat-wrong-exit':
            exited.write_text(f'{prefix} 0\n')  # right round, wrong status
        if case == 'seat-foreign':
            (folder / 'other').touch()
    try:
        snapshot = BROKER['retire'](folder, prefix, pin=state.get('pin'), close=start)
    except (ValueError, OSError) as exc:
        Path('/tmp/cleanup-error').write_text(str(exc))
        reply(code=75)
    # The evidence reader sees a separate copy, never the live directory.
    AUDIT.mkdir(mode=0o700)
    for name, data in snapshot.items():
        (AUDIT / name).write_bytes(data)
    if start and time.monotonic_ns() - start >= REPLY_NS:
        reply(code=75)


def reader(tmp, case, env):
    # Retain the POSIX capture, directory lock, original fd 1 and actual guard.
    # Only the SPI identity, query result, uptime and device are simulated.
    # The happy path really waits 120 s; never pass a 2 s control as a capture.
    env.update({k: os.environ[k] for k in ('LD_LIBRARY_PATH', 'UMOCKDEV_DIR')})
    env['HOME'] = '/tmp'
    path = tmp / 'd02-touch-capture.sh'
    stub, body = path.read_text().split('#!/bin/sh\n', 1)
    replacement = r'''
timeout() {
    [ "$*" = "-k 5 120 evtest $here/dev/input/event19" ] && [ ! -e proc/ran ] || exit 90
    echo 1 >proc/ran
    case "$FAULT" in
        seat-bad-head|seat-blind|seat-late|seat-hung|seat-preexpired|seat-exit-*|seat-foreign|seat-wrong-exit) cat proc/events; sleep 1; return 17 ;;
        seat-early|seat-lost) duration=2 ;;
        *) duration=120 ;;
    esac
    rc=0
    command timeout -k 5 "$duration" env LD_PRELOAD=/test/preload.so /test/evtest /dev/input/event19 || rc=$?
    [ "$rc" = 124 ] || exit 93
    [ "$duration" = 120 ] || return 17
    echo '296 0' >proc/uptime
    return 124
}
'''
    if case.removeprefix('seat-') in BAD_HEADER:
        events = tmp / 'proc/events'
        events.write_text(events.read_text().split('Event: time')[0].replace('INPUT_PROP_DIRECT', 'INPUT_PROP_POINTER'))
    path.write_text(stub[:stub.index('date()')] + stub[stub.index('evtest()'):stub.index('timeout()')] + replacement + body)


def verify(key, env, calls, events, must):
    case = key.removeprefix('seat-')
    rc, reboot, _, published, _ = CASES[case]
    w = Path(env['W']) / 'round-1/candidate'
    e = Path(env['E']) / 'round-1/candidate'
    ops = [a[0] for t, a in calls if t == 'operator']
    offline = case in ('lost', 'orphan')
    must(ops == ['surface'] + ['keyboard'] * published + ['close'] * (not offline), 'seat-handoff')
    must(not any(' capture ' in a[-1] for _, a in calls), 'seat-no-blank')
    must((e / 'touch.tsv').exists() == published and not (e / 'dpms.tsv').exists(), 'seat-verdict')
    must((w / 'surface.pending').exists() == (not reboot), 'seat-cleanup')
    touch_rc = 255 if offline else 17 if case in BAD_HEADER | {'early'} else 0
    must((w / 'touch.rc').read_text() == f'{touch_rc}\n', 'seat-transport')
    if case == 'orphan':
        root = Path((w / 'remote').read_text().split()[1])
        must((root / 'touch.done').read_bytes() == b'0\n' and not (w / 'touch.log').stat().st_size,
             'seat-completed-reader-without-reply')
    if reboot:
        must(' On 0 renderD129 913 913\nremoved\n' in (w / 'restore.log').read_text(), 'seat-power')
    post_rc = 1 if offline else 124 if case == 'hung' else 0 if reboot else 75
    # Report what H09 recorded even on a failed assertion, not the test oracle.
    result = re.findall(r'\texit\t(\d+)\trestore\t(\d+)\t', events)
    must(result == [(str(rc), str(post_rc))], 'seat-first-error')
    pending = (w / 'surface.pending').exists()
    print(f'seat verdict {case} exit/restore={result} pending={int(pending)}', flush=True)
    if not offline:
        must(('surface-closed idle-restored' in (w / 'operator.log').read_text()) == bool(reboot), 'seat-close')
        must(('D02 cleanup unconfirmed; quarantine' in events) == (not reboot), 'seat-quarantine')
        must((w / 'restore.log').exists() == bool(reboot), 'seat-no-early-cleanup')
    if case == 'reject':
        must('REJECT' in (w / 'touch.verdict').read_text(), 'seat-actual-reject')
    if published:
        pin = hashlib.sha256((w / 'touch.log').read_bytes()).hexdigest()
        must([a[-1] for t, a in calls if t == 'operator' and a[0] == 'keyboard'] == [pin], 'seat-pin')


def window(t):
    """Run inside the headless session. Only the synthetic fixture gets a pointer and an input fd."""
    name, _, _, _ = scenario()
    case = name.removeprefix('seat-')
    _, _, count, published, enabled = CASES[case]
    testbed = t['UMockdev'].Testbed.new()
    dev = t['FIX']['DEV']
    assert testbed.add_from_file('device') and testbed.load_ioctl(dev, 'ioctl')
    fd = testbed.get_dev_fd(dev)
    assert fd >= 0
    rows = iter(Path('events').read_text().splitlines())
    source = Path('phoc').stat().st_size
    start = time.monotonic()
    with sp.Popen(['python3', '-IB', '/in/mock.py'], cwd='/work',
                  env=dict(os.environ, UMOCKDEV_DIR=testbed.get_root_dir())) as mock:
        try:
            wait(lambda: list(SEAT.glob('d02-dpms.*/ready')), 30, mock)
            folder, = SEAT.glob('d02-dpms.*')
            ready = time.monotonic()
            for n, target in enumerate(t['TARGETS'][:count]):
                wait(lambda: len(actions(folder)) >= n + 2, 15, mock)
                assert actions(folder)[n + 1] == 'cue-' + target
                if case == 'ahead' and n == 0:
                    t['replay'](fd, rows, 'TL')
                    t['replay'](fd, rows, 'TR')  # right order, wrong prompt
                elif (case, n) not in (('reject', 11), ('ahead', 1)):
                    t['replay'](fd, rows, target)
            if count == 12:
                wait(lambda: 'rest' in actions(folder), 15, mock)
                print(f'prompts until rest={time.monotonic()-ready:.2f}s', flush=True)
            if case in COMPLETED:
                wait(lambda: 'shown' in actions(folder), 42, mock)
                time.sleep(2)
                t['click'](297, 850, 2)
                wait(lambda: 'echo' in actions(folder), 6, mock)
                t['click'](290, 192)
            assert mock.wait(timeout=50) == 0
            expect_final = case not in ('sticky', 'blind', 'expired', 'resume-touch-close')
            expect_exit = expect_final and case not in EXIT_FAULTS | {'ok-error'}
            retired = bool(CASES[case][1]) or case == 'resume-touch-ok'
            assert AUDIT.exists() == retired and folder.exists() != retired
            if retired:
                assert not list(SEAT.iterdir())
                folder = AUDIT
            if expect_exit:
                wait((folder / 'exited').exists, 80 if case == 'orphan' else 4)
            assert (folder / 'exited').exists() == expect_exit
            if case in REJECT:
                reason = Path('/tmp/cleanup-error').read_text()
                assert reason == ('control leftovers' if case == 'foreign' else 'controller result'), reason
                assert (folder / 'other').exists() == (case == 'foreign')
                print('retire rejected:', reason, flush=True)
            print(f'controller final={int((folder / "final").exists())} exited={int((folder / "exited").exists())} '
                  f'retired={int(AUDIT.exists())}', flush=True)
            if case not in ('ok', 'lost', 'orphan'):
                request = (folder / 'close').read_text().split()
                assert request[:-1] == (folder / 'ready').read_text().split()
                result = TIMING
                if case == 'hung':
                    assert not result.exists() and time.monotonic_ns() - int(request[-1]) >= 5_000_000_000
                    print('close hung operator timed out; no reply', flush=True)
                else:
                    sent, elapsed, valid, before = map(int, result.read_text().split())
                    assert valid == int(expect_final) and 0 <= sent <= elapsed < 5_000_000_000
                    assert (sent >= SEND_NS) == (case in ('expired', 'preexpired'))
                    assert (elapsed < REPLY_NS) == (retired or case == 'preexpired' or case in REJECT)
                    if case in ('cancel', 'expired', 'resume-touch-ok', 'resume-touch-close'):
                        assert not before, 'UI already stopped before cancellation'
                    if case == 'preexpired':
                        assert before and valid, 'need a correct receipt before late cancellation'
                    print(f'close {case} sent={sent/1e9:.3f}s elapsed={elapsed/1e9:.3f}s '
                          f'valid={valid} preexisting={before}', flush=True)
            actual = actions(folder)
            print(f'{name} elapsed={time.monotonic()-start:.2f}s', *actual, flush=True)
            assert actual[:1+count] == ['ready'] + ['cue-' + x for x in t['TARGETS'][:count]]
            assert sum(x.startswith('cue-') for x in actual) == count and ('entry' in actual) == enabled
            assert (folder / 'verified').exists() == published
            bus = [v for v in Path('session').read_text().splitlines()
                   if v in ('hold', 'release') or v.startswith('readback ')]
            assert bus == (['readback idle', 'hold', 'readback held'] + ['readback held'] * enabled +
                           ['release'] + ['readback released'] * (case not in ('sticky', 'expired'))), bus
            print('observer:', ','.join(bus), flush=True)
            assert (folder / 'final').exists() == expect_final
            if expect_final:
                assert (folder / 'final').read_text().endswith(' ok\n' if case in COMPLETED else ' stopped\n')
            if case not in COMPLETED:
                assert actual[-1] == 'stop-eof' and ('release-failed' in actual) == (case == 'sticky'), actual
            trace = Path('phoc').read_bytes()[source:].decode()
            assert len(re.findall(r'zwp_text_input_v3#\d+[.]enable\(', trace)) == int(enabled)
            if enabled:
                role, serial = t['check_layout'](trace)
                print(f'{name} {role} serial={serial} current=1 destroy=1', flush=True)
            if case in COMPLETED:
                t['protocol'](trace)
                assert actual[-6:] == ['entry', 'shown', 'echo', 'cleared', 'empty-hidden', 'closed']
            else:
                assert 'closed' not in actual and 'empty-hidden' not in actual
            diag = (folder / 'diag').read_text()
            assert not any(x in diag for x in ('Gtk-WARNING', 'CRITICAL'))
            if case in ('blind', 'resume-touch-close'):
                assert 'unconfirmed: observer reply' in diag, diag
            if case == 'expired':
                assert 'unconfirmed: close time' in diag, diag
            reason = {**dict.fromkeys(BAD_HEADER, 'evtest properties'), 'expired': 'keyboard cancelled',
                      'early': 'reader failed', 'lost': 'reader failed',
                      'orphan': 'child or deadline', 'ahead': 'outside cue', 'pin': 'wrong consumer pin',
                      'resume-touch-ok': 'cancelled', 'resume-touch-close': 'cancelled',
                      'cancel': 'keyboard cancelled', 'sticky': 'keyboard cancelled', 'reject': 'cancelled'}
            if case in EXIT_FAULTS or case == 'ok-error':
                err = {'exit-signal': 'controller exit -9', 'exit-delay': 'close deadline',
                       'exit-mismatch': 'controller verdict'}.get(case, 'controller exit 77')
                assert 'after final:' in diag and 'unconfirmed: ' + err in diag, diag
            if case not in COMPLETED:
                assert 'stop: ' + reason[case] + '\n' in diag, diag
            if case == 'orphan':
                assert 190 <= time.monotonic() - ready < 200 and not (folder / 'close').exists()
            print(f'seat {case} hold=1 release=1 final={int((folder / "final").exists())} '
                  f'consumed={int(published)} enabled={int(enabled)}', flush=True)
        except Exception:
            # A short-lived sandbox otherwise drops the UI's actual stop reason.
            for ui in [*SEAT.glob('d02-dpms.*/ui'), *AUDIT.glob('ui')]:
                result = TIMING
                print('failed seat', name, *actions(ui.parent), 'final=', (ui.parent / 'final').exists(),
                      'close(sent_ns elapsed_ns valid preexisting)=', result.read_text().strip() if result.exists() else '-', flush=True)
            raise
        finally:
            for diag in [*SEAT.glob('d02-dpms.*/diag'), *AUDIT.glob('diag')]:
                print(diag.read_text()[-1000:], flush=True)
            if mock.poll() is None:
                mock.terminate()
