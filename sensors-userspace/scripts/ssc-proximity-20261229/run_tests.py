#!/usr/bin/env python3
"""Offline regression tests for the proximity timeline discriminator.

Runs on host only. Asserts each fixture's verdict, stage, rejected/accepted
flags and evidence class, plus static safety checks on the prepared
device-side hard-timeout script. Never touches a device.
"""

import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from ssc_proximity_timeline import analyze  # noqa: E402

SAMPLES = HERE / "samples"

# (log file, wire file, sensor_type, expected verdict, expected stage,
#  rejected, accepted, expected evidence_class)
CASES = [
    (
        "01_accel_onchange_130_empirical_excerpt.log",
        None,
        "accel",
        "firmware_rejected_130_invalid_type",
        "firmware_error_130",
        True,
        False,
        "observed_firmware_rejection",
    ),
    (
        "02_proximity_sim_control_ok_nochange_timeout.log",
        "02_proximity_sim_control_ok_nochange_timeout.wire.jsonl",
        "proximity",
        "enable_control_ok_no_change_or_timeout",
        "no_change_or_timeout",
        False,
        False,
        "observed_no_change_in_window",
    ),
    (
        "03_proximity_sim_768_only.log",
        "03_proximity_sim_768_only.wire.jsonl",
        "proximity",
        "config_ack_768_no_sample",
        "config_ack",
        False,
        True,
        "observed_success_no_change_in_window",
    ),
    (
        "04_proximity_sim_first_sample.log",
        "04_proximity_sim_first_sample.wire.jsonl",
        "proximity",
        "first_sample_observed",
        "first_sample",
        False,
        True,
        "observed_success",
    ),
    (
        "05_proximity_sim_130_not_supported.log",
        "05_proximity_sim_130_not_supported.wire.jsonl",
        "proximity",
        "firmware_rejected_130_not_supported",
        "firmware_error_130",
        True,
        False,
        "observed_firmware_rejection",
    ),
    (
        "06_proximity_sim_truncated_missing.log",
        None,
        "proximity",
        "incomplete_log_after_enable",
        "missing_evidence",
        False,
        False,
        "inconclusive_missing_evidence",
    ),
    (
        "07_proximity_sim_ssc_status_nonzero.log",
        "07_proximity_sim_ssc_status_nonzero.wire.jsonl",
        "proximity",
        "enable_ssc_status_nonzero",
        "enable_control",
        True,
        False,
        "observed_rejection",
    ),
    (
        "08_proximity_sim_discovery_timeout.log",
        None,
        "proximity",
        "discovery_incomplete_timeout",
        "discovery",
        False,
        False,
        "observed_no_completion",
    ),
    (
        "09_proximity_sim_unavailable.log",
        None,
        "proximity",
        "open_precheck_unavailable",
        "enable_control",
        False,
        False,
        "observed_precondition_failure",
    ),
]

FORBIDDEN_IN_GUEST = [
    r"ClaimProximity",
    r"busctl",
    r"device-ctl",
    r"/home/",
    r"xuqianhui",
    r"systemctl\s+(stop|restart|disable|enable)",
    r"ssc-udp-relay",
]
REQUIRED_IN_GUEST = [
    r"timeout -k",
    r"LD_LIBRARY_PATH",
    r"G_MESSAGES_DEBUG=all",
    r"--sensor proximity",
    r"rc=124",
]


def main():
    failures = []
    lines = []

    for log_name, wire_name, stype, exp_verdict, exp_stage, exp_rej, exp_acc, exp_cls in CASES:
        log_text = (SAMPLES / log_name).read_text(encoding="utf-8")
        wire_text = (SAMPLES / wire_name).read_text(encoding="utf-8") if wire_name else None
        # fixture provenance header must label simulation vs empirical
        header = log_text.splitlines()[0]
        if "simulated=true" not in header and "simulated=false" not in header:
            failures.append("%s: missing simulated=false/true fixture header" % log_name)
        results = analyze(log_text, stype, wire_text)
        if len(results) != 1:
            failures.append("%s: expected 1 session, got %d" % (log_name, len(results)))
            continue
        r = results[0]
        got = (r["verdict"], r["terminal_stage"], r["rejected"], r["accepted"], r["evidence_class"])
        exp = (exp_verdict, exp_stage, exp_rej, exp_acc, exp_cls)
        ok = got == exp
        lines.append(
            "%s %s: verdict=%s stage=%s rejected=%s accepted=%s evidence=%s"
            % ("PASS" if ok else "FAIL", log_name, *got)
        )
        if not ok:
            failures.append("%s: expected %s got %s" % (log_name, exp, got))
        # cross-check UID isolation and 130 info where applicable
        if log_name.startswith("01_"):
            if (r["error_130"] or {}).get("error_code") != 3:
                failures.append("01: expected 130 error_code 3 (INVALID_TYPE)")
            if r["attributes"].get("stream-type") != "continuous":
                failures.append("01: expected attributes stream-type continuous")
        if log_name.startswith("05_"):
            if (r["error_130"] or {}).get("payload_hex") != "0802":
                failures.append("05: expected payload_hex 0802")
            if (r["error_130"] or {}).get("error_code") != 2:
                failures.append("05: expected error_code 2 (NOT_SUPPORTED)")
        if log_name.startswith("08_"):
            if r["counts"]["log_768_other_uid_ignored"] < 1:
                failures.append("08: registry 768 must be classified as other-UID ignored")
        # missing evidence must always be enumerated; absence never => rejected
        if r["rejected"] and r["evidence_class"].startswith("inconclusive"):
            failures.append("%s: inconclusive evidence marked rejected" % log_name)
        if len(r["missing_evidence"]) == 0:
            failures.append("%s: missing_evidence list unexpectedly empty" % log_name)

    # CLI JSON smoke test on samples 05 (rejected) and 06 (missing, not rejected)
    cli = HERE / "ssc_proximity_timeline.py"
    for log_name, wire_name, exp_rej in [
        ("05_proximity_sim_130_not_supported.log", "05_proximity_sim_130_not_supported.wire.jsonl", True),
        ("06_proximity_sim_truncated_missing.log", None, False),
    ]:
        cmd = [sys.executable, "-B", str(cli), str(SAMPLES / log_name), "--json"]
        if wire_name:
            cmd += ["--wire", str(SAMPLES / wire_name)]
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        if p.returncode != 0:
            failures.append("CLI failed for %s rc=%d stderr=%s" % (log_name, p.returncode, p.stderr.strip()))
            continue
        import json
        try:
            obj = json.loads(p.stdout)
        except json.JSONDecodeError as exc:
            failures.append("CLI JSON invalid for %s: %s" % (log_name, exc))
            continue
        if obj.get("rejected") is not exp_rej:
            failures.append("CLI %s rejected=%r expected %r" % (log_name, obj.get("rejected"), exp_rej))
        lines.append("PASS CLI JSON %s: rejected=%s verdict=%s" % (log_name, obj.get("rejected"), obj.get("verdict")))

    # Static safety checks on the prepared device-side script (NOT executed here)
    guest = HERE / "guest-hardtimeout-probe.sh"
    if not guest.exists():
        failures.append("guest-hardtimeout-probe.sh missing")
    else:
        gtext = guest.read_text(encoding="utf-8")
        for pat in FORBIDDEN_IN_GUEST:
            if re.search(pat, gtext):
                failures.append("guest script contains forbidden pattern: %s" % pat)
        for pat in REQUIRED_IN_GUEST:
            if not re.search(pat, gtext):
                failures.append("guest script missing required pattern: %s" % pat)
        p = subprocess.run(["sh", "-n", str(guest)], capture_output=True, text=True, timeout=10)
        if p.returncode != 0:
            failures.append("guest script sh -n failed: %s" % p.stderr.strip())
        lines.append("PASS static safety + sh -n checks on guest-hardtimeout-probe.sh")

    # Discriminator source must not hardcode user/home/serial
    dtext = (HERE / "ssc_proximity_timeline.py").read_text(encoding="utf-8")
    for pat in (r"/home/", r"xuqianhui"):
        if re.search(pat, dtext):
            failures.append("discriminator contains hardcoded path/user: %s" % pat)

    print("\n".join(lines))
    if failures:
        print("\nFAILURES (%d):" % len(failures))
        for f in failures:
            print(" - " + f)
        return 1
    print("\nSUMMARY: PASS %d fixtures + CLI smoke + static checks" % len(CASES))
    return 0


if __name__ == "__main__":
    sys.exit(main())
