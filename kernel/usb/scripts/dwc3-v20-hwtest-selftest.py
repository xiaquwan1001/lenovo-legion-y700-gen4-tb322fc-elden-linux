#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline unit & integration self-tests for the dwc3 v20 WP3 hwtest toolchain.

Validates:
  1. Syntax & static lint: sh -n, bash -n, shellcheck on collector and host CLI.
  2. Collector sandbox test: runs dwc3-v20-hwtest-collector.sh against mocked
     sysfs/procfs/debugfs/tracefs and verifies watch.tsv, baseline.txt,
     kprobe-setup.log, progress.txt, progress.json, and UTS safety guard.
  3. Evaluator test matrix (10 scenarios):
     - Full PASS (4-cell + L2S + S2L + overlap -EBUSY + active undisturbed +
       no live handover + reattach takeover + display-only vblank WARNs + recovery)
     - Missing C2S short-edge host -> INCOMPLETE
     - Dual-partner overlap without -EBUSY -> C5a FAIL
     - Dual-partner overlap disturbing active GPIO29 -> C5b FAIL
     - Accidental live handover on owner unplug -> C5c FAIL
     - Non-display kernel Oops/WARNING -> C6 FAIL
     - Wrong kernel UTS (stale v19) -> V0 FAIL
     - Mid-window reboot (2 boot_ids) -> V0 FAIL
     - Host CLI `collect --from-dir` end-to-end integration test
     - Host CLI `boot` refuses missing SER= (PITFALLS #371)
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

SCRIPT_DIR = Path(__file__).resolve().parent
COLLECTOR_SH = SCRIPT_DIR / "dwc3-v20-hwtest-collector.sh"
HOST_SH = SCRIPT_DIR / "dwc3-v20-hwtest.sh"
EVAL_PY = SCRIPT_DIR / "dwc3-v20-hwtest-eval.py"

TEST_UTS = "7.4.0-dwc3v20-hwtest+"
TEST_BOOT_ID = "11111111-2222-3333-4444-555555555555"
PROD_BOOT_ID = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"

WATCH_HEADER = (
    "#ts\tuptime\tiso\tgpio29\tp0_data_role\tp0_power_role\tp0_orient\tp0_partner\t"
    "p1_data_role\tp1_power_role\tp1_orient\tp1_partner\tudc_state\tudc_fn\tudc_speed\t"
    "ctrl_role\tusb_devices\tusb_role_switches\tboot_id\n"
)


def assert_eq(actual, expected, msg=""):
    if actual != expected:
        raise AssertionError(f"{msg}: expected {expected!r}, got {actual!r}")


def make_row(
    ts: int,
    up: float,
    gpio: str,
    p0r: str,
    p0p: int,
    p1r: str,
    p1p: int,
    udc_state: str = "not attached",
    udc_speed: str = "UNKNOWN",
    ctrl_role: str = "device",
    usb_devs: str = "none",
    boot_id: str = TEST_BOOT_ID,
) -> str:
    sw = "a600000.usb-role-switch:w0/rdevice;usb-hs-mux-port0-role-switch:w0/rna;usb-hs-mux-port1-role-switch:w0/rna;"
    return (
        f"{ts}\t{up:.2f}\t2027-01-02T12:00:00+08:00\t{gpio}\t"
        f"{p0r}\tsource [sink]\tnormal\t{p0p}\t"
        f"{p1r}\tsource [sink]\tnormal\t{p1p}\t"
        f"{udc_state}\tg1\t{udc_speed}\t{ctrl_role}\t{usb_devs}\t{sw}\t{boot_id}\n"
    )


def write_synthetic_run(
    run_dir: Path,
    *,
    uts: str = TEST_UTS,
    include_c2s: bool = True,
    ebusy_ret: int = -16,
    disturb_overlap: bool = False,
    accidental_handover: bool = False,
    inject_oops: bool = False,
    second_boot_id: bool = False,
    with_recovery: bool = True,
) -> Path | None:
    run_dir.mkdir(parents=True, exist_ok=True)
    (run_dir / "baseline.txt").write_text(
        f"uts={uts}\n"
        f"expected_uts={TEST_UTS}\n"
        f"boot_id={TEST_BOOT_ID}\n"
        "mux_chip=muxchip0\n"
        "switch=a600000.usb-role-switch waiting_for_supplier=0 role=device\n"
        "switch=usb-hs-mux-port0-role-switch waiting_for_supplier=0 role=na\n"
        "switch=usb-hs-mux-port1-role-switch waiting_for_supplier=0 role=na\n"
        "symbol=usb_hs_mux_probe\n"
        "symbol=usb_hs_mux_set_role\n"
        "symbol=usb_role_switch_register_group\n",
        encoding="utf-8",
    )

    rows = [
        # 1. C1-L: Long-edge device
        make_row(1000, 30.0, "out low", "host [device]", 1, "host [device]", 0, "configured", "high-speed"),
        make_row(1002, 32.0, "out low", "host [device]", 1, "host [device]", 0, "configured", "high-speed"),
        # Clean detach
        make_row(1005, 35.0, "out low", "host [device]", 0, "host [device]", 0, "not attached", "UNKNOWN"),
        # 2. C1-S: Short-edge device (also completes SWAP-L2S!)
        make_row(1008, 38.0, "out high", "host [device]", 0, "host [device]", 1, "configured", "high-speed"),
        make_row(1010, 40.0, "out high", "host [device]", 0, "host [device]", 1, "configured", "high-speed"),
        # Clean detach
        make_row(1013, 43.0, "out high", "host [device]", 0, "host [device]", 0, "not attached", "UNKNOWN"),
        # 3. C2-L: Long-edge host (also completes SWAP-S2L!)
        make_row(1016, 46.0, "out low", "[host] device", 1, "host [device]", 0, "not attached", "UNKNOWN", "host", "2-1(0781:5583@5000)"),
        make_row(1018, 48.0, "out low", "[host] device", 1, "host [device]", 0, "not attached", "UNKNOWN", "host", "2-1(0781:5583@5000)"),
        # Clean detach
        make_row(1021, 51.0, "out low", "host [device]", 0, "host [device]", 0, "not attached", "UNKNOWN"),
    ]

    if include_c2s:
        rows.extend([
            # 4. C2-S: Short-edge host
            make_row(1024, 54.0, "out high", "host [device]", 0, "[host] device", 1, "not attached", "UNKNOWN", "host", "1-1(0781:5583@480)"),
            make_row(1026, 56.0, "out high", "host [device]", 0, "[host] device", 1, "not attached", "UNKNOWN", "host", "1-1(0781:5583@480)"),
            # Clean detach
            make_row(1029, 59.0, "out high", "host [device]", 0, "host [device]", 0, "not attached", "UNKNOWN"),
        ])

    # 5. Overlap scenario: port0 active device -> port1 plugs in (overlap) -> port0 unplugs (no live handover!) ->
    #    port1 unplugs -> port1 re-plugs and cleanly takes over!
    rows.extend([
        make_row(1032, 62.0, "out low", "host [device]", 1, "host [device]", 0, "configured", "high-speed"),
        # Overlap window (both partners=1)
        make_row(
            1035, 65.0,
            "out high" if disturb_overlap else "out low",
            "host [device]", 1, "host [device]", 1,
            "not attached" if disturb_overlap else "configured",
            "high-speed",
        ),
        make_row(
            1037, 67.0,
            "out high" if disturb_overlap else "out low",
            "host [device]", 1, "host [device]", 1,
            "not attached" if disturb_overlap else "configured",
            "high-speed",
        ),
        # Owner (port0) unplugs while blocked peer (port1) remains attached:
        make_row(
            1040, 70.0,
            "out high" if accidental_handover else "out low",
            "host [device]", 0, "host [device]", 1,
            "configured" if accidental_handover else "not attached",
            "high-speed" if accidental_handover else "UNKNOWN",
        ),
        make_row(
            1042, 72.0,
            "out high" if accidental_handover else "out low",
            "host [device]", 0, "host [device]", 1,
            "configured" if accidental_handover else "not attached",
            "high-speed" if accidental_handover else "UNKNOWN",
        ),
        # Blocked peer (port1) independently detaches:
        make_row(1045, 75.0, "out low", "host [device]", 0, "host [device]", 0, "not attached", "UNKNOWN"),
        # Peer (port1) reattaches and cleanly takes over:
        make_row(
            1048, 78.0, "out high", "host [device]", 0, "host [device]", 1,
            "configured", "high-speed",
            boot_id="99999999-9999-9999-9999-999999999999" if second_boot_id else TEST_BOOT_ID,
        ),
    ])

    (run_dir / "watch.tsv").write_text(WATCH_HEADER + "".join(rows), encoding="utf-8")

    (run_dir / "kprobe.log").write_text(
        "  kworker/u16:1-120   [001] .....    38.010000: usb_hs_mux_set_role: (usb_hs_mux_set_role+0x0/0x100) sw=0xffff role=2\n"
        "  kworker/u16:1-120   [001] .....    38.010020: mux_control_deselect: (mux_control_deselect+0x0/0x80) mux=0xffff\n"
        "  kworker/u16:1-120   [001] .....    38.010040: mux_control_select_delay: (mux_control_select_delay+0x0/0x90) mux=0xffff state=1\n"
        "  kworker/u16:1-120   [001] .....    38.010080: usb_hs_mux_set_role_ret: (usb_role_switch_set_role+0x40 <- usb_hs_mux_set_role) ret=0\n"
        "  kworker/u16:1-120   [001] .....    65.010000: usb_hs_mux_set_role: (usb_hs_mux_set_role+0x0/0x100) sw=0xfffe role=2\n"
        f"  kworker/u16:1-120   [001] .....    65.010020: usb_hs_mux_set_role_ret: (usb_role_switch_set_role+0x40 <- usb_hs_mux_set_role) ret={ebusy_ret}\n"
        "  kworker/u16:1-120   [001] .....    78.010000: usb_hs_mux_set_role: (usb_hs_mux_set_role+0x0/0x100) sw=0xfffe role=2\n"
        "  kworker/u16:1-120   [001] .....    78.010050: usb_hs_mux_set_role_ret: (usb_role_switch_set_role+0x40 <- usb_hs_mux_set_role) ret=0\n",
        encoding="utf-8",
    )

    dmesg_lines = [
        "[   10.100000] gpio-mux mux-controller: 2-way mux-controller registered",
        "[   35.010000] dwc3 a600000.usb: request ffff was not queued to ep3in",
        "[   45.900000] usb 2-1: new SuperSpeed USB device number 2 using xhci-hcd",
        "[   53.900000] usb 1-1: new high-speed USB device number 2 using xhci-hcd",
        # Expected headless display vblank WARNINGs must NOT fail C6
        "[   60.100000] WARNING: CPU: 2 PID: 42 at drivers/gpu/drm/drm_vblank.c:1329 drm_crtc_wait_one_vblank+0x120/0x150",
        "[   60.100010] Call trace:",
        "[   60.100020]  drm_crtc_wait_one_vblank+0x120/0x150",
    ]
    if inject_oops:
        dmesg_lines.append("[   68.500000] Internal error: Oops: 0000000096000004 [#1] PREEMPT SMP")
    (run_dir / "dmesg-full.txt").write_text("\n".join(dmesg_lines) + "\n", encoding="utf-8")
    (run_dir / "dmesg-filtered.log").write_text("\n".join(dmesg_lines[:4]) + "\n", encoding="utf-8")

    if with_recovery:
        rec = run_dir.parent / f"{run_dir.name}-recovery.txt"
        rec.write_text(
            "uts=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb\n"
            f"boot_id={PROD_BOOT_ID}\n"
            "Current slot: _b\n"
            "pstore_count=0\n",
            encoding="utf-8",
        )
        return rec
    return None


def test_shell_syntax_and_lint():
    subprocess.run(["sh", "-n", str(COLLECTOR_SH)], check=True)
    subprocess.run(["bash", "-n", str(HOST_SH)], check=True)
    if shutil.which("shellcheck"):
        subprocess.run(["shellcheck", "-s", "sh", str(COLLECTOR_SH)], check=True)
        subprocess.run(["shellcheck", "-x", "-s", "bash", str(HOST_SH)], check=True)
    print("PASS shell syntax & shellcheck")


def test_collector_sandbox():
    with tempfile.TemporaryDirectory(prefix="v20-col-test.") as tmp:
        root = Path(tmp)
        sysfs = root / "sys"
        proc = root / "proc"
        debugfs = root / "debug"
        tracefs = root / "trace"
        out_base = root / "out"

        # Populate mocked sysfs / procfs / debugfs / tracefs
        (proc / "sys/kernel/random").mkdir(parents=True)
        (proc / "sys/kernel/random/boot_id").write_text(TEST_BOOT_ID + "\n")
        (proc / "uptime").write_text("42.50 100.00\n")
        (proc / "cmdline").write_text("elden_root=LABEL=linux androidboot.slot_suffix=_b\n")
        (proc / "kallsyms").write_text("ffff800081393e38 T usb_role_switch_register_group\nffff800081394588 t usb_hs_mux_set_role\n")
        (proc / "modules").write_text("qcom_iris 12345 0 - Live 0x0\n")

        (debugfs).mkdir(parents=True)
        (debugfs / "gpio").write_text(" gpio29  : out low  func0 2mA pull down\n")

        (tracefs / "events/kprobes").mkdir(parents=True)
        (tracefs / "kprobe_events").write_text("")
        (tracefs / "tracing_on").write_text("0\n")
        (tracefs / "events/kprobes/enable").write_text("0\n")

        (sysfs / "fs/pstore").mkdir(parents=True)
        (sysfs / "class/mux/muxchip0").mkdir(parents=True)
        (sysfs / "class/typec/port0").mkdir(parents=True)
        (sysfs / "class/typec/port0-partner").mkdir(parents=True)
        (sysfs / "class/typec/port0/data_role").write_text("host [device]\n")
        (sysfs / "class/typec/port0/power_role").write_text("source [sink]\n")
        (sysfs / "class/typec/port0/orientation").write_text("normal\n")
        (sysfs / "class/typec/port1").mkdir(parents=True)
        (sysfs / "class/typec/port1/data_role").write_text("host [device]\n")
        (sysfs / "class/typec/port1/power_role").write_text("source [sink]\n")
        (sysfs / "class/typec/port1/orientation").write_text("none\n")
        (sysfs / "class/udc/a600000.usb").mkdir(parents=True)
        (sysfs / "class/udc/a600000.usb/state").write_text("configured\n")
        (sysfs / "class/udc/a600000.usb/function").write_text("g1\n")
        (sysfs / "class/udc/a600000.usb/current_speed").write_text("high-speed\n")
        for sw, role in [
            ("a600000.usb-role-switch", "device"),
            ("usb-hs-mux-port0-role-switch", ""),
            ("usb-hs-mux-port1-role-switch", ""),
        ]:
            d = sysfs / "class/usb_role" / sw
            d.mkdir(parents=True)
            (d / "waiting_for_supplier").write_text("0\n")
            if role:
                (d / "role").write_text(role + "\n")
        (sysfs / "bus/usb/devices/usb1").mkdir(parents=True)
        (sysfs / "bus/usb/devices/usb1/idVendor").write_text("1d6b\n")

        # 1) Test UTS guard refuses mismatching kernel cleanly with rc=0 and creates NO logs
        env_guard = os.environ.copy()
        env_guard.update(
            OUT_BASE=str(out_base / "guarded"),
            EXPECTED_UTS="7.4.0-nonexistent-uts",
            ALLOW_ANY_UTS="0",
            DRY_INHIBIT="1",
            NO_DMESG="1",
            SYSFS_ROOT=str(sysfs),
            PROC_ROOT=str(proc),
            DEBUGFS_ROOT=str(debugfs),
            TRACEFS_ROOT=str(tracefs),
        )
        subprocess.run(["sh", str(COLLECTOR_SH)], env=env_guard, check=True)
        assert_eq((out_base / "guarded").exists(), False, "UTS guard must not touch OUT_BASE on mismatch")

        # 2) Test full sandbox run with MAX_ITERS=3
        env = os.environ.copy()
        env.update(
            OUT_BASE=str(out_base),
            EXPECTED_UTS=TEST_UTS,
            ALLOW_ANY_UTS="1",
            POLL_INTERVAL="0.05",
            MAX_ITERS="3",
            DRY_INHIBIT="1",
            NO_DMESG="1",
            SYSFS_ROOT=str(sysfs),
            PROC_ROOT=str(proc),
            DEBUGFS_ROOT=str(debugfs),
            TRACEFS_ROOT=str(tracefs),
        )
        subprocess.run(["sh", str(COLLECTOR_SH)], env=env, check=True)

        run_dir = out_base / TEST_BOOT_ID
        assert_eq((out_base / "latest").is_symlink(), True, "latest symlink created")
        for fn in ("baseline.txt", "watch.tsv", "events.log", "kprobe-setup.log", "progress.txt", "progress.json"):
            assert_eq((run_dir / fn).is_file(), True, f"collector produced {fn}")

        watch_lines = [l for l in (run_dir / "watch.tsv").read_text().splitlines() if l and not l.startswith("#")]
        assert_eq(len(watch_lines), 3, "watch.tsv row count")
        assert_eq(len(watch_lines[0].split("\t")), 19, "watch.tsv column count")

        prog = json.loads((run_dir / "progress.json").read_text())
        assert_eq(prog["coverage"]["c1_long"], 1, "live C1-L detected")
        assert_eq(prog["live"]["gpio29"], "out low", "live gpio29 parsed")
        assert_eq(prog["live"]["usb_devices"], "none", "root hub usb1 excluded from peripheral list")

        kp_events = (tracefs / "kprobe_events").read_text()
        assert "r:kprobes/usb_hs_mux_set_role_ret usb_hs_mux_set_role ret=$retval:s32" in kp_events
        assert "p:kprobes/usb_hs_mux_set_role usb_hs_mux_set_role sw=%x0 role=%x1:u32" in kp_events

    print("PASS collector sandbox & UTS safety guard")


def run_eval_case(run_dir: Path, recovery: Path | None, expected_uts: str = TEST_UTS):
    out_json = run_dir / "verdict.json"
    out_rep = run_dir / "report.md"
    out_cov = run_dir / "cover.txt"
    cmd = [
        sys.executable,
        str(EVAL_PY),
        str(run_dir),
        "--expected-uts",
        expected_uts,
        "--json-out",
        str(out_json),
        "--report-out",
        str(out_rep),
        "--cover-out",
        str(out_cov),
    ]
    if recovery:
        cmd.extend(["--recovery", str(recovery)])
    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    return res.returncode, json.loads(out_json.read_text()), out_cov.read_text()


def test_evaluator_matrix():
    with tempfile.TemporaryDirectory(prefix="v20-eval-test.") as tmp:
        root = Path(tmp)

        # Case 1: Full PASS
        d = root / "full_pass"
        rec = write_synthetic_run(d)
        rc, v, cov = run_eval_case(d, rec)
        assert_eq(rc, 0, "full_pass rc")
        assert_eq(v["overall"], "PASS", "full_pass overall")
        assert_eq(v["required_passed"], v["required_total"], "full_pass count")
        assert "-EBUSY observed 1 time(s)" in cov
        assert "BLOCKED" not in cov

        # Case 2: Missing short-edge host -> INCOMPLETE (rc=2)
        d = root / "missing_c2s"
        rec = write_synthetic_run(d, include_c2s=False)
        rc, v, cov = run_eval_case(d, rec)
        assert_eq(rc, 2, "missing_c2s rc")
        assert_eq(v["overall"], "INCOMPLETE", "missing_c2s overall")
        assert_eq(v["checks"]["C2S_short_host"]["status"], "MISSING", "C2S missing")
        assert "BLOCKED" in cov

        # Case 3: Overlap returned 0 instead of -EBUSY -> C5a FAIL
        d = root / "no_ebusy"
        rec = write_synthetic_run(d, ebusy_ret=0)
        rc, v, _ = run_eval_case(d, rec)
        assert_eq(rc, 1, "no_ebusy rc")
        assert_eq(v["checks"]["C5a_overlap_ebusy"]["status"], "FAIL", "C5a fail")

        # Case 4: Overlap disturbed active GPIO29/UDC -> C5b FAIL
        d = root / "disturbed"
        rec = write_synthetic_run(d, disturb_overlap=True)
        rc, v, _ = run_eval_case(d, rec)
        assert_eq(rc, 1, "disturbed rc")
        assert_eq(v["checks"]["C5b_overlap_undisturbed"]["status"], "FAIL", "C5b fail")

        # Case 5: Accidental live handover on owner unplug -> C5c FAIL
        d = root / "live_handover"
        rec = write_synthetic_run(d, accidental_handover=True)
        rc, v, _ = run_eval_case(d, rec)
        assert_eq(rc, 1, "live_handover rc")
        assert_eq(v["checks"]["C5c_no_live_handover"]["status"], "FAIL", "C5c fail")

        # Case 6: Non-display kernel Oops -> C6 FAIL
        d = root / "oops"
        rec = write_synthetic_run(d, inject_oops=True)
        rc, v, _ = run_eval_case(d, rec)
        assert_eq(rc, 1, "oops rc")
        assert_eq(v["checks"]["C6_stability"]["status"], "FAIL", "C6 fail")

        # Case 7: Stale v19 kernel UTS -> V0 FAIL
        d = root / "stale_v19"
        rec = write_synthetic_run(d, uts="7.4.0-rc7-dwc3v19-hwtest-20261229+")
        rc, v, _ = run_eval_case(d, rec)
        assert_eq(rc, 1, "stale_v19 rc")
        assert_eq(v["checks"]["V0_identity"]["status"], "FAIL", "V0 rejects v19")

        # Case 8: Reboot mid-window (2 boot_ids) -> V0 FAIL
        d = root / "two_boots"
        rec = write_synthetic_run(d, second_boot_id=True)
        rc, v, _ = run_eval_case(d, rec)
        assert_eq(rc, 1, "two_boots rc")
        assert_eq(v["checks"]["V0_identity"]["status"], "FAIL", "V0 rejects 2 boot_ids")

        # Case 9: Host CLI `collect --from-dir` integration test
        d = root / "cli_collect_src"
        out_cli = root / "cli_collect_out"
        rec = write_synthetic_run(d)
        res = subprocess.run(
            [
                "bash", str(HOST_SH), "collect",
                "--from-dir", str(d),
                "--recovery", str(rec),
                "--expected-uts", TEST_UTS,
                "--out-dir", str(out_cli),
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            check=True,
        )
        assert "PASS" in res.stdout
        assert_eq((out_cli / "verdict.json").is_file(), True, "CLI collect emitted verdict.json")
        assert_eq((out_cli / "report.md").is_file(), True, "CLI collect emitted report.md")
        assert_eq((out_cli / "cover-letter-snippet.txt").is_file(), True, "CLI collect emitted cover-letter-snippet.txt")

        # Case 10: Host CLI `boot` refuses missing SER=
        env_no_ser = os.environ.copy()
        env_no_ser.pop("SER", None)
        res_boot = subprocess.run(
            ["bash", str(HOST_SH), "boot"],
            env=env_no_ser,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        assert_eq(res_boot.returncode != 0, True, "boot without SER must fail")
        assert "SER" in res_boot.stdout

    print("PASS evaluator matrix & host CLI integration (10/10 cases)")


def main() -> int:
    test_shell_syntax_and_lint()
    test_collector_sandbox()
    test_evaluator_matrix()
    print("ALL dwc3-v20-hwtest selftests PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
