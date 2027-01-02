#!/usr/bin/env python3
"""Offline contract tests. Never call observe(), start a service or run probe.c."""
from contextlib import redirect_stderr, redirect_stdout
from hashlib import sha256
from io import StringIO
import os
from pathlib import Path
import runpy
import sys
import tempfile
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
ART = HERE.parents[3] / 'reports/artifacts/atl-gtk-lifetime-20270102'
ORIGINAL = (ART / 'default.txt').read_bytes()
runner = runpy.run_path(str(HERE / 'run.py'))
gate = runpy.run_path(str(HERE / 'check.py'))
TAIL = b'probe_rc=0 stderr=0 bus_info=0 xkb_clipped=0 xkb_missing=0 servers_reaped=2 cleanup=1\n'
GTK = b'Gtk:ERROR:../private-marker/gtkwindow.c:87213:gtk_window_present: assertion failed: (opaque-value == 0xabcdef)\n'
GLIB = (b"(probe:73142): GLib-GObject-CRITICAL **: 11:22:33.888: g_object_unref: "
        b"assertion 'opaque-value' failed\n")
RAW = b'private-marker /home/fictional opaque-value 0xabcdef\x1b[31m\r\0\xff\n'
XKB = (b'The XKEYBOARD keymap compiler (xkbcomp) reports:\n'
       b'Errors from xkbcomp are not fatal to the X server\n')


def synthetic(arm):
    rows = [f'arm={arm} gtk=4.22.4 display=X11 bus=connected clock=us\n']
    now = 0
    for n, (event, delay) in enumerate(gate['expected'](arm == 'hide'), 1):
        now += delay + 1
        rows.append(f'{n:02} {now} {event}\n')
    return ''.join(rows).encode('ascii')


def python(source):
    return [sys.executable, '-ISB', '-c', 'import os, signal, time\n' + source]


class Offline(unittest.TestCase):
    def exercise(self, data, err=b'', *, arm='default', rc=0, hang=False, overrun=False,
                 bad_stop=False, stale=False, remove_error=False, setup_error=False, noisy_stop=False):
        # Two inert Python sleepers, no sockets. Names below are report keys only.
        children = []
        files = []

        def fixture(window, root, selected):
            env = dict(HOME=str(root), TMPDIR=str(root), LC_ALL='C.UTF-8')
            window.endpoints = root / 'lock', root / 'socket'
            if stale:
                window.endpoints[1].touch()
            sleeper = "os.write(1, b'+'); time.sleep(15)"
            bad = 'signal.signal(signal.SIGTERM, lambda *_: os._exit(17)); '
            outer_script = f'os.write(2, {XKB!r}); time.sleep(15)'
            with window.child('Xvfb', python(outer_script), env) as (outer, _, xlog):
                children.append(outer)
                window.ready(outer, lambda: xlog.data == XKB)
                script = (bad if bad_stop else '') + sleeper
                if noisy_stop:
                    script = (f'signal.signal(signal.SIGTERM, lambda *_: (os.write(2, {RAW!r}), '
                              'os._exit(0))); ' + sleeper)
                with window.child('dbus-daemon', python(script), env) as (inner, out, _):
                    children.append(inner)
                    window.ready(inner, lambda: out.data == b'+')
                    if setup_error:
                        raise OSError('private-marker')
                    script = f'os.write(1, {data!r}); os.write(2, {err!r})\n'
                    if overrun:
                        script += f'os.write(2, {RAW!r} * 5000); os.write(1, {RAW!r} * 5000)\n'
                    if hang:
                        script += 'time.sleep(15)\n'
                    script += f'os._exit({rc})'
                    window.run_probe(selected, python(script), env, timeout=0.5 if hang else 4)

        out, errlog = StringIO(), StringIO()
        with tempfile.TemporaryDirectory() as base:
            remove = runner['shutil'].rmtree

            def inspect(root):
                files.extend(path.name for path in root.iterdir())
                if remove_error:
                    raise OSError('private-marker')
                remove(root)

            with (patch.object(runner['shutil'], 'rmtree', inspect),
                  patch.object(os, 'killpg', wraps=os.killpg) as groups,
                  redirect_stdout(out), redirect_stderr(errlog)):
                result = runner['execute'](arm, fixture, base)
            # Also check groups on failed shutdown, not just on the happy path.
            self.assertEqual(groups.call_count, 2 if setup_error else 3)
            self.assertEqual([c.args for c in groups.call_args_list[-2:]],
                             [(child.pid, 0) for child in reversed(children)])
            self.assertEqual(len(list(Path(base).iterdir())), int(remove_error))
        self.assertEqual(files, ['socket'] if stale else [])
        self.assertEqual(len(children), 2)
        for child in children:
            self.assertIsNotNone(child.returncode)
            self.assertTrue(child.stdout.closed and child.stderr.closed)
            with self.assertRaises(ProcessLookupError):
                os.killpg(child.pid, 0)
        stdout, stderr = out.getvalue().encode('ascii'), errlog.getvalue()
        self.assertLess(len(stderr), 512)
        for key in ('private-marker', 'opaque-value', '0xabcdef', '87213', '73142', '11:22:',
                    'fictional', 'Traceback', base, '\r', '\0', '\x1b'):
            self.assertNotIn(key, out.getvalue() + stderr)
        if result:
            self.assertEqual(result, 1)
            self.assertNotIn(b'probe_rc=', stdout)
            self.assertEqual(len(stderr.splitlines()), 2)
            self.assertIn('\ncleanup probe=', stderr)
            with self.assertRaises(ValueError):
                gate['check'](stdout, arm)
        return result, stdout, stderr

    def test_original(self):
        self.assertEqual(sha256(ORIGINAL).hexdigest(),
                         '27134ca7cec84d13ca1d8b4491ba047d66368d17a967b58f0d3c338b3f3419d8')
        self.assertEqual((ORIGINAL.count(b'\n'), len(ORIGINAL)), (11, 1076))
        with self.assertRaisesRegex(ValueError, '^line 12: expected r2 realize'):
            gate['check'](ORIGINAL, 'default')
        self.assertEqual(runner['split_stream'](ORIGINAL, 'default'), (ORIGINAL, b''))

    def test_success_contract(self):
        for arm in ('default', 'hide'):
            events = synthetic(arm)
            self.assertEqual(self.exercise(events, arm=arm), (0, events + TAIL, ''))
            gate['check'](events + TAIL, arm)

    def test_nonzero_with_empty_stderr(self):
        events = synthetic('default')
        result, out, log = self.exercise(events, rc=7)
        self.assertEqual((result, out), (1, events))
        self.assertTrue(log.startswith('first=probe-exit; probe rc=7 timeout=0 stderr_bytes=0 '))
        self.assertIn('stderr_diag=none ', log)
        self.assertIn('cleanup probe=ok dbus-daemon=ok Xvfb=ok lock=ok socket=ok directory=ok', log)

    def test_nonzero_and_combined_cleanup_failure(self):
        result, out, log = self.exercise(ORIGINAL, b'**\n' + GTK + RAW, rc=23,
                                         bad_stop=True, stale=True, remove_error=True)
        self.assertEqual((result, out), (1, ORIGINAL))
        self.assertTrue(log.startswith('first=probe-exit; probe rc=23 timeout=0 '))
        self.assertIn('stderr_diag=Gtk:gtkwindow.c:gtk_window_present:assert+unknown:1 ', log)
        self.assertIn('cleanup probe=ok dbus-daemon=bad-exit Xvfb=ok lock=ok '
                      'socket=not-absent directory=remove-error', log)

    def test_rc_zero_with_stderr(self):
        events = synthetic('default')
        result, out, log = self.exercise(events, GLIB)
        self.assertEqual((result, out), (1, events))
        self.assertTrue(log.startswith('first=probe-stderr; probe rc=0 timeout=0 '))
        self.assertIn('stderr_diag=GLib-GObject:-:g_object_unref:precondition ', log)
        self.assertIn('cleanup probe=ok dbus-daemon=ok Xvfb=ok lock=ok socket=ok directory=ok', log)

    def test_timeout_keeps_partial_stream_and_stderr(self):
        result, out, log = self.exercise(ORIGINAL + b'11 20', GTK, hang=True, bad_stop=True)
        self.assertEqual((result, out), (1, ORIGINAL))
        self.assertTrue(log.startswith(f'first=probe-timeout; probe rc=-9 timeout=1 stderr_bytes={len(GTK)} '))
        self.assertIn('Gtk:gtkwindow.c:gtk_window_present:assert ', log)
        self.assertIn('stdout_extra=unknown ', log)
        self.assertIn('cleanup probe=ok dbus-daemon=bad-exit Xvfb=ok lock=ok socket=ok directory=ok', log)

    def test_cleanup_only(self):
        for kwargs, first in [({'bad_stop': True}, 'dbus-daemon'), ({'stale': True}, 'socket'),
                              ({'remove_error': True}, 'directory')]:
            with self.subTest(first=first):
                result, out, log = self.exercise(synthetic('default'), **kwargs)
                self.assertEqual(result, 1)
                self.assertTrue(log.startswith(f'first=cleanup:{first}; probe rc=0 timeout=0 stderr_bytes=0 '))

    def test_service_output_checked_even_after_probe_failure(self):
        for rc, first in [(0, 'cleanup:dbus-daemon'), (8, 'probe-exit')]:
            result, out, log = self.exercise(synthetic('default'), rc=rc, noisy_stop=True)
            self.assertEqual(result, 1)
            self.assertTrue(log.startswith(f'first={first}; probe rc={rc} '))
            self.assertIn('dbus-daemon=diagnostics Xvfb=ok', log)

    def test_incomplete_receipt_precedes_cleanup(self):
        result, out, log = self.exercise(ORIGINAL, bad_stop=True)
        self.assertEqual((result, out), (1, ORIGINAL))
        self.assertTrue(log.startswith('first=receipt rejected; probe rc=0 timeout=0 '))
        self.assertIn('dbus-daemon=bad-exit Xvfb=ok', log)

    def test_incomplete_receipt_precedes_missing_service_counts(self):
        # Unexpected output on SIGTERM leaves no bus_info count. The probe's
        # (earlier) incomplete stream must still be checked before reporting it.
        result, out, log = self.exercise(ORIGINAL, noisy_stop=True)
        self.assertEqual((result, out), (1, ORIGINAL))
        self.assertTrue(log.startswith('first=receipt rejected; probe rc=0 timeout=0 '), log)
        self.assertIn('dbus-daemon=diagnostics Xvfb=ok', log)

    def test_no_success_by_filtering_or_forging(self):
        events = synthetic('default')
        for extra in (b'Bail out! ' + GTK, RAW, TAIL, b'\n'):
            result, out, log = self.exercise(events + extra)
            self.assertEqual((result, out), (1, events))
            self.assertTrue(log.startswith('first=probe-stdout;'))
            wanted = 'Gtk:gtkwindow.c:gtk_window_present:assert' if extra.startswith(b'Bail') else 'unknown'
            self.assertIn('stdout_extra=' + wanted + ' ', log)
        for invalid in (ORIGINAL, events.replace(b'same=1', b'same=0', 1)):
            result, out, log = self.exercise(invalid)
            self.assertEqual((result, out), (1, invalid))
            self.assertTrue(log.startswith('first=receipt rejected;'))

    def test_unknown_and_oversize_both_pipes(self):
        result, out, log = self.exercise(ORIGINAL, RAW, overrun=True)
        self.assertEqual((result, out), (1, ORIGINAL))
        self.assertIn(f'stderr_bytes={len(RAW)*5001} stderr_diag=unknown ', log)
        self.assertIn(f'stdout_bytes={len(ORIGINAL)+len(RAW)*5000} stdout_extra=unknown clipped=1', log)
        stream = runner['Stream']()
        stream.add(b'x' * 100_000)
        self.assertEqual(len(stream.data), stream.LIMIT)
        with self.assertRaises(runner['Rejected']):
            stream.complete()

    def test_fixed_sites_only(self):
        classify = runner['diagnosis']
        self.assertEqual(classify(b'GLib:ERROR:gmain.c:12:g_main_loop_run: code should not be reached\n'),
                         'GLib:gmain.c:g_main_loop_run:unreachable')
        self.assertEqual(classify(GTK + GLIB), 'Gtk:gtkwindow.c:gtk_window_present:assert')
        for line in (GTK.replace(b'Gtk:', b'GLib:'), GTK.replace(b'gtkwindow', b'gtkwidget'),
                     GTK.replace(b'present', b'private_marker'), GTK.replace(b'opaque', b'x'*512),
                     GTK.replace(b'opaque', b'\x1b'), GLIB.replace(b'g_object_unref', b'g_private_marker'),
                     b'prefix ' + GTK, GTK[:-1] + b' suffix', RAW, b'\xff\x00'):
            self.assertEqual(classify(line), 'unknown')
        self.assertEqual(classify(GTK[:-1], clipped=True), 'unknown')

    def test_setup_exception_is_not_copied(self):
        result, out, log = self.exercise(b'', setup_error=True, bad_stop=True)
        self.assertEqual((result, out), (1, b''))
        self.assertTrue(log.startswith('first=runner error; probe not-started\n'))
        self.assertIn('probe=unverified dbus-daemon=bad-exit Xvfb=ok lock=ok socket=ok directory=ok', log)


if __name__ == '__main__':
    unittest.main()
