#!/usr/bin/env python3
"""kernel 布局迁移的离线消费者夹具；只在临时目录写入，不改仓、不访问网络。

运行: python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
本分支把默认发现规则切到含 -next/深层目录的候选集；旧规则下新增正例与负例
必须变红，作为切换前后的离线对照。
"""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[4]
DRIFT = ROOT / "kernel/upstream/scripts/upstream-blob-drift.sh"
CHECK_INIT = ROOT / "distro/scripts/check-init.sh"
RATE = ROOT / "kernel/upstream/scripts/send/rate.py"


def touch(path, text=""):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def drift_discovery(root, series_roots=None):
    defs = subprocess.check_output(
        ["awk", r'/^\[ "\$#" -gt 0 /{exit} 1', str(DRIFT)], text=True)
    script = defs + r'''
FIX=$1
ROOT=$FIX
collect_series
for s in "${SERIES_LIST[@]}"; do series_label "$s"; done
'''
    env = {k: v for k, v in os.environ.items() if k != "SERIES_ROOTS"}
    env["LC_ALL"] = "C"
    if series_roots is not None:
        env["SERIES_ROOTS"] = series_roots
    return subprocess.check_output(
        ["bash", "-ec", script, str(DRIFT), str(root)],
        text=True, env=env).splitlines()


class DriftDiscovery(unittest.TestCase):
    def test_roots_depths_and_layout_exclusions(self):
        with tempfile.TemporaryDirectory(prefix="layout-drift-") as t:
            root = Path(t)
            # 旧正例：顶层、kernel/<主题> 深度 1/2。
            touch(root / "other/drafts/dup/0001.patch")
            touch(root / "kernel/audio/drafts/dup/a.patch")
            touch(root / "kernel/audio/drafts/upstream/nested/BASELINE.tsv")
            # 旧负例：空壳与系列根下深度 3。
            (root / "kernel/audio/drafts/empty").mkdir(parents=True)
            touch(root / "kernel/audio/drafts/x/deep/further/0001.patch")
            # 新正例：kernel/<主题>/<子主题>/drafts 与 -next 叶。
            touch(root / "kernel/audio/display/drafts/legacy-baseline/BASELINE.tsv")
            touch(root / "kernel/audio/display/drafts/legacy-baseline/0001.patch")
            touch(root / "kernel/daily-next/audio-haptics/drafts/new-layout/BASELINE.tsv")
            touch(root / "kernel/reliability-next/pstore/drafts/pstore-b1/0001.patch")
            touch(root / "kernel/dwc3/usb/drafts/dwc3-v19/BASELINE.tsv")
            # 新负例：深层根下深度 3、归档假 drafts、跨主题同名各保留独立标签。
            touch(root / "kernel/dwc3/usb/drafts/dwc3-v19/nested/deeper/0001.patch")
            touch(root / "kernel/audio/archive/drafts/archived/0001.patch")
            touch(root / "kernel/dts/drafts/dispcc-reset-v2-20261113/a.patch")
            touch(root / "kernel/display/drafts/dispcc-reset-v2-20261113/a.patch")
            defs = subprocess.check_output(
                ["awk", r'/^\[ "\$#" -gt 0 /{exit} 1', str(DRIFT)], text=True)
            script = defs + r'''
FIX=$1
ROOT=$FIX
collect_series
for s in "${SERIES_LIST[@]}"; do series_label "$s"; done
'''
            env = {k: v for k, v in os.environ.items() if k != "SERIES_ROOTS"}
            env["LC_ALL"] = "C"
            got = subprocess.check_output(
                ["bash", "-ec", script, str(DRIFT), str(root)],
                text=True, env=env).splitlines()
            self.assertEqual(sorted(got), sorted([
                "other/drafts/dup",
                "kernel/audio/drafts/dup",
                "kernel/audio/drafts/upstream/nested",
                "kernel/audio/display/drafts/legacy-baseline",
                "kernel/daily-next/audio-haptics/drafts/new-layout",
                "kernel/reliability-next/pstore/drafts/pstore-b1",
                "kernel/dwc3/usb/drafts/dwc3-v19",
                "kernel/dts/drafts/dispcc-reset-v2-20261113",
                "kernel/display/drafts/dispcc-reset-v2-20261113",
            ]))
            self.assertEqual(len(got), len(set(got)))
            self.assertFalse(any("empty" in p for p in got))
            self.assertFalse(any("further" in p or "deeper" in p for p in got))
            self.assertFalse(any("archive" in p for p in got))
            self.assertEqual(
                set(p for p in got if p.endswith("dispcc-reset-v2-20261113")),
                {"kernel/dts/drafts/dispcc-reset-v2-20261113",
                 "kernel/display/drafts/dispcc-reset-v2-20261113"})
            env["SERIES_ROOTS"] = str(root / "other/drafts")
            only = subprocess.check_output(
                ["bash", "-ec", script, str(DRIFT), str(root)],
                text=True, env=env).splitlines()
            self.assertEqual(only, ["other/drafts/dup"])

    def test_colon_duplicate_and_symlink_roots_with_archive_boundary(self):
        with tempfile.TemporaryDirectory(prefix="layout-roots-") as t:
            root = Path(t)
            touch(root / "kernel/a/drafts/s1/0001.patch")
            touch(root / "kernel/a/b/drafts/s2/0001.patch")
            touch(root / "other/drafts/s3/0001.patch")
            touch(root / "archive/drafts/top-arch/0001.patch")
            touch(root / "kernel/audio/archive/drafts/deep-arch/0001.patch")
            got = drift_discovery(root)
            self.assertEqual(sorted(got), [
                "kernel/a/b/drafts/s2",
                "kernel/a/drafts/s1",
                "other/drafts/s3",
            ])
            self.assertFalse(any("archive" in p for p in got))
            r1 = str(root / "kernel/a/drafts")
            r2 = str(root / "kernel/a/b/drafts")
            only = drift_discovery(root, r2)
            self.assertEqual(only, ["kernel/a/b/drafts/s2"])
            dup = drift_discovery(root, f"{r1}:{r2}:{r1}:{r1}/:")
            self.assertEqual(sorted(dup), [
                "kernel/a/b/drafts/s2",
                "kernel/a/drafts/s1",
            ])
            self.assertEqual(len(dup), len(set(dup)))
            link = root / "link-drafts"
            link.symlink_to(root / "kernel/a/drafts", target_is_directory=True)
            self.assertEqual(drift_discovery(root, str(link)),
                             ["kernel/a/drafts/s1"])


class InitHooks(unittest.TestCase):
    def test_device_priority_deep_next_and_missing(self):
        with tempfile.TemporaryDirectory(prefix="layout-init-") as t:
            root = Path(t)
            hooks = [
                "device-only.sh",
                "shallow.sh",
                "deep-next.sh",
                "topics-next.sh",
                "dual.sh",
                "archived.sh",
                "missing.sh",
            ]
            init = "".join(f"/usr/local/sbin/{h}\n" for h in hooks)
            touch(root / "distro/initramfs/init", init)
            touch(root / "distro/rootfs/debian/build-rootfs.sh", "initramfs/init\n")
            touch(root / "distro/initramfs/busybox-applets.txt",
                  "\n".join("sh mount umount switch_root mkdir cat sleep grep findfs".split()) + "\n")
            touch(root / "device/scripts/device-only.sh", "#!/bin/sh\n")
            touch(root / "kernel/usb/scripts/device-only.sh", "#!/bin/sh\n")
            touch(root / "kernel/usb/scripts/shallow.sh", "#!/bin/sh\n")
            touch(root / "kernel/daily-next/audio-haptics/scripts/deep-next.sh", "#!/bin/sh\n")
            touch(root / "kernel/reliability-next/board-power/scripts/topics-next.sh", "#!/bin/sh\n")
            # 同名件同时存在于浅层与深层：两处都列出（只有 device 侧才短路 kernel）。
            touch(root / "kernel/usb/scripts/dual.sh", "#!/bin/sh\n")
            touch(root / "kernel/daily-next/audio-haptics/scripts/dual.sh", "#!/bin/sh\n")
            touch(root / "kernel/audio/archive/scripts/archived.sh", "#!/bin/sh\n")
            copy = root / "distro/scripts/check-init.sh"
            copy.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(CHECK_INIT, copy)
            env = dict(os.environ, CHECK_INIT_DEEP="0")
            res = subprocess.run(["bash", str(copy)], text=True, capture_output=True, env=env)
            self.assertEqual(res.returncode, 0, res.stdout + res.stderr)
            self.assertIn("[ok]   /usr/local/sbin/device-only.sh  <- device/scripts/device-only.sh", res.stdout)
            self.assertNotIn("kernel/usb/scripts/device-only.sh", res.stdout)
            self.assertIn("[ok]   /usr/local/sbin/shallow.sh  <- kernel/usb/scripts/shallow.sh", res.stdout)
            self.assertIn("[ok]   /usr/local/sbin/deep-next.sh  <- kernel/daily-next/audio-haptics/scripts/deep-next.sh", res.stdout)
            self.assertIn("[ok]   /usr/local/sbin/topics-next.sh  <- kernel/reliability-next/board-power/scripts/topics-next.sh", res.stdout)
            self.assertIn("[ok]   /usr/local/sbin/dual.sh  <- kernel/usb/scripts/dual.sh kernel/daily-next/audio-haptics/scripts/dual.sh", res.stdout)
            self.assertIn("[warn] /usr/local/sbin/archived.sh 无对应 scripts 实现件", res.stdout)
            self.assertIn("[warn] /usr/local/sbin/missing.sh 无对应 scripts 实现件", res.stdout)


def load_rate():
    spec = importlib.util.spec_from_file_location("kernel_layout_rate", RATE)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def sent_log(date=True):
    lines = ["RCPT TO:<linux-usb@vger.kernel.org>"]
    if date:
        lines.append("Date: Wed, 31 Dec 2026 00:00:00 +0000")
    lines += ["Result: 250 OK", "Message-ID: <one@example.org>",
              "RCPT TO:<linux-usb@vger.kernel.org>", "Result: 250 OK",
              "Message-ID: <two@example.org>"]
    return "\n".join(lines) + "\n"


class RateDiscovery(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rate = load_rate()

    def test_old_next_deep_roots_dedup_and_exclusions(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            visible = [
                "kernel/audio/drafts/s1/logs/sent-20261231T000000Z.txt",
                "other/drafts/s2/logs/sent-20261231T000001Z.txt",
                "kernel/usb/archive/topics/patches-upstream/s3/logs/sent-20261231T000002Z.txt",
                "device/out/mail-x/logs/sent-20261231T000003Z.txt",
                "device/out/mail-x/sent-20261231T000004Z.txt",
                "kernel/daily-next/audio-haptics/drafts/new-layout/logs/sent-20261231T000005Z.txt",
                "kernel/dwc3/usb/drafts/deep/logs/sent-20261231T000006Z.txt",
                "kernel/audio/display/drafts/upstream/s4/logs/sent-20261231T000007Z.txt",
                "device/reports/artifacts/send-gate/logs/demo-series-sent-20261231T000008Z.txt",
                "kernel/audio/reports/artifacts/send-gate/logs/aw88461-v2-sent-20261231T000009Z.txt",
            ]
            for rel in visible:
                touch(root / rel, sent_log())
            negatives = [
                "kernel/audio/drafts/s1/logs/non-sent.txt",
                "kernel/audio/drafts/a/b/c/logs/sent-20261231T000010Z.txt",
                "kernel/audio/archive/drafts/archived/logs/sent-20261231T000011Z.txt",
            ]
            for rel in negatives:
                touch(root / rel, sent_log())
            # 同一份日志被旧模式与新模式同时命中时只保留一次。
            alias = root / "kernel/audio/drafts/alias/logs/sent-alias.txt"
            alias.parent.mkdir(parents=True, exist_ok=True)
            alias.symlink_to(root / visible[5])
            got = {str(p.relative_to(root.resolve())) for p in self.rate.discover_logs(root)}
            self.assertEqual(got, {str((root / rel).resolve().relative_to(root.resolve()))
                                   for rel in visible})
            self.assertTrue(all(rel in got for rel in visible))
            self.assertFalse(any("non-sent" in p for p in got))
            self.assertFalse(any("/a/b/c/" in p for p in got))
            self.assertFalse(any("archive/drafts" in p for p in got))
            self.assertEqual(len(self.rate.discover_logs(root)), len(visible))

    def test_events_and_backfill_read_only(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            rel = "kernel/audio/drafts/s1/logs/sent-20261231T000000Z.txt"
            log = root / rel
            touch(log, sent_log())
            ev = self.rate.events_from_log(log)
            self.assertIsNotNone(ev)
            self.assertEqual((ev["series"], ev["n_msg"]), ("s1", "2"))
            self.assertEqual(ev["msgid_first"], "<one@example.org>")
            self.assertEqual(set(ev["keys"]), {"linux-usb@vger.kernel.org", "family:s1"})
            touch(root / "kernel/audio/drafts/s2/logs/sent-20261231T000001Z.txt", sent_log())
            touch(root / "kernel/audio/drafts/s3/logs/sent-20261231T000002Z.txt",
                  sent_log().replace("Result: 250", "Result: 550"))
            touch(root / "kernel/audio/drafts/s4/logs/sent-20261231T000003Z.txt",
                  sent_log(date=False))
            ledger = root / "kernel/upstream/versions/send-log.tsv"
            before = root
            added, skipped, path = self.rate.backfill(before, write=False)
            self.assertEqual(path, ledger)
            self.assertFalse(ledger.exists())
            # 两个同 Message-ID 事件但 series 不同各计一次；无时间戳但日期头齐全的正常解析。
            self.assertEqual({e["series"] for e in added}, {"s1", "s2", "s4"})
            self.assertEqual({l.name for l, _ in skipped},
                             {"sent-20261231T000002Z.txt"})
            # 已有同事件 ID 时只读回填不新增；按仓库根给定 ledger 不写。
            existing = [{k: v for k, v in ev.items() if not k.startswith("_")}]
            self.rate.write_ledger(ledger, existing)
            self.rate.backfill(before, write=False)
            self.assertTrue(ledger.exists())
            rows = self.rate.read_ledger(ledger)
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]["series"], "s1")

    def test_multievent_path_move_and_gate_prefix(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            gate_rel = "device/reports/artifacts/send-gate/logs/demo-series-sent-20261231T000008Z.txt"
            touch(root / gate_rel, sent_log())
            gate_log = (root / gate_rel).resolve()
            self.assertIn(gate_log, self.rate.discover_logs(root))
            gate_ev = self.rate.events_from_log(gate_log)
            self.assertIsNotNone(gate_ev)
            self.assertEqual((gate_ev["series"], gate_ev["n_msg"]), ("demo-series", "2"))

            old_rel = "kernel/audio/drafts/multi-s/logs/sent-20261231T000000Z.txt"
            new_rel = "kernel/daily-next/audio-haptics/drafts/multi-s/logs/sent-20261231T000000Z.txt"
            touch(root / old_rel, sent_log())
            old_ev = self.rate.events_from_log(root / old_rel)
            ledger = root / "kernel/upstream/versions/send-log.tsv"
            self.rate.write_ledger(
                ledger, [{k: v for k, v in old_ev.items() if not k.startswith("_")}])
            (root / new_rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(root / old_rel), str(root / new_rel))
            added, _, _ = self.rate.backfill(root, write=False)
            series_added = {e["series"] for e in added}
            self.assertNotIn("multi-s", series_added)
            self.assertIn("demo-series", series_added)

    def test_non250_and_gate_like_name_boundary(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            for i, body in enumerate([
                sent_log().replace("Result: 250", "Result: 550"),
                sent_log().replace("Result: 250", "Result: 2500"),
            ]):
                log = root / f"kernel/audio/drafts/bad{i}/logs/sent-20261231T00001{i}Z.txt"
                touch(log, body)
                self.assertIsNone(self.rate.events_from_log(log))

    def test_flat_mail_series_no_date_and_read_ledger_read_only(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            flat = root / "device/out/mail-20260101/sent-20260101T000000Z.txt"
            touch(flat, sent_log(date=False))
            ev = self.rate.events_from_log(flat)
            self.assertIsNotNone(ev)
            self.assertEqual(ev["series"], "mail-20260101")
            self.assertEqual(ev["utc"], "2026-01-01T00:00:00Z")
            bad = root / "kernel/audio/drafts/s/logs/sent-nodate.txt"
            touch(bad, sent_log(date=False))
            self.assertIsNone(self.rate.events_from_log(bad))
            ledger = root / "kernel/upstream/versions/send-log.tsv"
            self.assertEqual(self.rate.read_ledger(ledger), [])
            self.assertFalse(ledger.exists())

    def test_hardlink_alias_and_kernel_deep_gate_prefix(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            target = root / "kernel/audio/reports/artifacts/send-gate/logs/deep-sent-20261231T000000Z.txt"
            touch(target, sent_log())
            alias = root / "kernel/audio/drafts/alias/logs/sent-20261231T000000Z.txt"
            alias.parent.mkdir(parents=True, exist_ok=True)
            os.link(target, alias)
            deep = root / "kernel/daily-next/audio-haptics/reports/artifacts/send-gate/logs/new-deep-sent-20261231T000001Z.txt"
            touch(deep, sent_log())
            got = self.rate.discover_logs(root)
            self.assertEqual(len(got), 2)
            deep_ev = self.rate.events_from_log(deep)
            self.assertIsNotNone(deep_ev)
            self.assertEqual(deep_ev["series"], "new-deep")


if __name__ == "__main__":
    unittest.main(verbosity=2)
