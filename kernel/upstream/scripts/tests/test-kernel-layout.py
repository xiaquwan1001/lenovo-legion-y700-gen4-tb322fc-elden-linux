#!/usr/bin/env python3
"""kernel 布局迁移的离线消费者夹具；只在临时目录写入，不改仓、不访问网络。

运行: python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
当前默认发现规则刻意保持旧布局。对 -next / 深层目录的断言记录这个缺口，
切换消费者时应连同正反例一起改，而不是把 UNSEEN 静默当成支持。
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


class DriftDiscovery(unittest.TestCase):
    def test_roots_depths_and_unseen_gaps(self):
        with tempfile.TemporaryDirectory(prefix="layout-drift-") as t:
            root = Path(t)
            touch(root / "other/drafts/dup/0001.patch")
            touch(root / "kernel/audio/drafts/dup/a.patch")
            touch(root / "kernel/audio/drafts/upstream/nested/BASELINE.tsv")
            (root / "kernel/audio/drafts/empty").mkdir()
            touch(root / "kernel/audio/drafts/x/deep/further/0001.patch")
            touch(root / "kernel/audio/display/drafts/legacy-baseline/BASELINE.tsv")
            touch(root / "kernel/daily-next/audio-haptics/drafts/new-layout/BASELINE.tsv")
            touch(root / "kernel/audio/display/drafts/legacy-baseline/0001.patch")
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
                "kernel/audio/drafts/dup",
                "kernel/audio/drafts/upstream/nested",
                "other/drafts/dup",
            ]))
            # -next 与 kernel/<topic>/<subtopic>/drafts 仍不可见；不能误报为已迁移消费者。
            self.assertFalse(any("-next/" in p or "deep" in p or "legacy-baseline" in p for p in got))
            env["SERIES_ROOTS"] = str(root / "other/drafts")
            only = subprocess.check_output(
                ["bash", "-ec", script, str(DRIFT), str(root)],
                text=True, env=env).splitlines()
            self.assertEqual(only, ["other/drafts/dup"])


class InitHooks(unittest.TestCase):
    def test_device_shallow_found_deep_next_not_found(self):
        with tempfile.TemporaryDirectory(prefix="layout-init-") as t:
            root = Path(t)
            hooks = [
                "device-only.sh",
                "shallow.sh",
                "deep-next.sh",
                "topics-next.sh",
            ]
            init = "".join(f"/usr/local/sbin/{h}\n" for h in hooks)
            touch(root / "distro/initramfs/init", init)
            touch(root / "distro/rootfs/debian/build-rootfs.sh", "initramfs/init\n")
            touch(root / "distro/initramfs/busybox-applets.txt",
                  "\n".join("sh mount umount switch_root mkdir cat sleep grep findfs".split()) + "\n")
            touch(root / "device/scripts/device-only.sh", "#!/bin/sh\n")
            touch(root / "kernel/usb/scripts/shallow.sh", "#!/bin/sh\n")
            touch(root / "kernel/daily-next/audio-haptics/scripts/deep-next.sh", "#!/bin/sh\n")
            touch(root / "kernel/reliability-next/board-power/scripts/topics-next.sh", "#!/bin/sh\n")
            copy = root / "distro/scripts/check-init.sh"
            copy.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(CHECK_INIT, copy)
            env = dict(os.environ, CHECK_INIT_DEEP="0")
            res = subprocess.run(["bash", str(copy)], text=True, capture_output=True, env=env)
            self.assertEqual(res.returncode, 0, res.stdout + res.stderr)
            self.assertIn("[ok]   /usr/local/sbin/device-only.sh  <- device/scripts/device-only.sh", res.stdout)
            self.assertIn("[ok]   /usr/local/sbin/shallow.sh  <- kernel/usb/scripts/shallow.sh", res.stdout)
            # 当前按 kernel/*/scripts 一级查找；迁入 -next 后会被判缺，切换前先补反例。
            self.assertIn("[warn] /usr/local/sbin/deep-next.sh 无对应 scripts 实现件", res.stdout)
            self.assertIn("[warn] /usr/local/sbin/topics-next.sh 无对应 scripts 实现件", res.stdout)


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

    def test_old_roots_dedup_and_unseen_layout(self):
        with tempfile.TemporaryDirectory(prefix="layout-rate-") as t:
            root = Path(t)
            visible = [
                "kernel/audio/drafts/s1/logs/sent-20261231T000000Z.txt",
                "other/drafts/s2/logs/sent-20261231T000001Z.txt",
                "kernel/usb/archive/topics/patches-upstream/s3/logs/sent-20261231T000002Z.txt",
                "device/out/mail-x/logs/sent-20261231T000003Z.txt",
                "device/out/mail-x/sent-20261231T000004Z.txt",
            ]
            for rel in visible:
                touch(root / rel, sent_log())
            touch(root / "kernel/audio/drafts/s1/logs/non-sent.txt", sent_log())
            touch(root / "kernel/daily-next/audio-haptics/drafts/new/logs/sent-20261231T000005Z.txt", sent_log())
            touch(root / "kernel/dwc3/usb/drafts/deep/logs/sent-20261231T000006Z.txt", sent_log())
            got = {str(p.relative_to(root.resolve())) for p in self.rate.discover_logs(root)}
            self.assertEqual(got, set(visible))
            self.assertFalse(any("-next/" in p or "dwc3/usb" in p for p in got))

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


if __name__ == "__main__":
    unittest.main(verbosity=2)
