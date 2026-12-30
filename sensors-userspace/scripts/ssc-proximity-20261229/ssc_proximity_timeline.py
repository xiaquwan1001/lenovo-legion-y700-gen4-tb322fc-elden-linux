#!/usr/bin/env python3
"""Offline discriminator for libssc proximity enable traces.

Input is one libssc G_MESSAGES_DEBUG=all log (ssccli / iio-sensor-proxy / probe)
and optionally a JSONL wire trace produced by a QRTR mock or a wire parser.
No device access, no network. The tool separates these stages:

  discovery -> enable control response -> 130 error -> first sample
            -> no-change / timeout -> missing evidence

Missing log lines are NEVER reported as firmware rejection. Only explicit
negative evidence (matched to the target sensor UID and after enable) is.

Source anchors (read-only local libssc 0.4.4 tree):
  src/libssc-sensor.c:208-236   enable mode -> msg 513 (continuous) / 514 (on-change)
  src/libssc-sensor.c:173-183   "Sensor enable request sent successfully" = QMI control send_finish ok
  src/libssc-sensor.c:459-500   open completes on msg 768 or 769/1025 measurement
  src/libssc-client.c:70-97     report signal emitted for every msg_id (incl. 130, no handler)
  src/libssc-sensor-proximity.c:139-152  emit only on change / reported_once
  src/libssc-sensor-proximity.c:273+     open_sync blocks until open completes
  src/libssc-cli.c:212-216      ssccli --timeout timer starts only AFTER open_sync returns
"""

import argparse
import json
import re
import sys
from pathlib import Path

ERROR_130_NAMES = {
    0: "NO_ERROR",
    1: "FAILED",
    2: "NOT_SUPPORTED",
    3: "INVALID_TYPE",
    4: "INVALID_STATE",
    5: "INVALID_VALUE",
    6: "NOT_AVAILABLE",
    7: "POLICY",
}
ENABLE_MSG_IDS = (513, 514)
SAMPLE_MSG_IDS = (769, 1025)

STAGE_ORDER = [
    "session",
    "discovery",
    "enable_control",
    "firmware_error_130",
    "config_ack",
    "first_sample",
    "no_change_or_timeout",
    "missing_evidence",
]

TS_RE = re.compile(r"(\d{2}:\d{2}:\d{2}(?:\.\d+)?):")


def _ts(line):
    m = TS_RE.search(line)
    return m.group(1) if m else None


def _uid(h, l):
    return (int(h), int(l))


def _decode_error_130(hexstr):
    """Decode sns_std_error_event { required sns_std_error error = 1; }."""
    raw = bytes.fromhex(hexstr.replace(" ", "").strip())
    i = 0

    def varint(buf, pos):
        shift = 0
        val = 0
        while pos < len(buf):
            b = buf[pos]
            pos += 1
            val |= (b & 0x7F) << shift
            if not (b & 0x80):
                return val, pos
            shift += 7
            if shift > 63:
                break
        return None, pos

    while i < len(raw):
        key, i = varint(raw, i)
        if key is None:
            break
        field, wire = key >> 3, key & 7
        if wire == 0:
            val, i = varint(raw, i)
            if field == 1 and val is not None:
                return val, ERROR_130_NAMES.get(val, "UNKNOWN_CODE_%d" % val)
        elif wire == 2:
            ln, i = varint(raw, i)
            if ln is None:
                break
            i += ln
        else:
            break
    return None, "UNPARSED"


def _add(events, idx, ts, kind, stage, uid=None, **detail):
    events.append(
        {
            "idx": idx,
            "ts": ts,
            "kind": kind,
            "stage": stage,
            "uid": list(uid) if uid else None,
            "detail": detail,
        }
    )


def parse_log_text(text):
    """Parse one libssc debug log into ordered normalized events.

    Multiple sessions in one file are split at 'libssc ... starting' lines.
    """
    sessions = []
    events = []
    session = 0
    cur_attr = None
    pending_130 = []  # events awaiting a payload line

    def flush():
        nonlocal events
        if events:
            sessions.append({"session": session if session > 0 else 1, "events": events})
        events = []

    for idx, line in enumerate(text.splitlines(), 1):
        s = line.rstrip("\n")
        ts = _ts(s)

        # libssc attribute dump lines: "DEBUG: 10:54:50.774:   stream-type: on-change"
        m = re.search(r"DEBUG: [\d:.]+:\s{2,}([a-z-]+):\s*(.+)$", s)
        if m and cur_attr is not None:
            key, val = m.group(1), m.group(2).strip()
            cur_attr["detail"].setdefault("attributes", {})[key] = val
            continue

        if "libssc " in s and " starting" in s:
            flush()
            session += 1
            cur_attr = None
            pending_130 = []
            _add(events, idx, ts, "session_start", "session", line=s.strip())
            continue

        # If this is not an attribute field line, close any attribute block.
        cur_attr = None

        if "QRTR node discovered for SSC service" in s or "initial lookup finished" in s:
            _add(events, idx, ts, "qrtr_node", "session")
            continue
        if "QMI device at 'qrtr://" in s and "ready" in s:
            _add(events, idx, ts, "qmi_device_ready", "session", line=s.strip())
            continue
        if "Checking sensor service availability" in s:
            _add(events, idx, ts, "service_check", "discovery")
            continue
        m = re.search(r"Polled 'registry' sensor for service availability", s)
        if m:
            _add(events, idx, ts, "registry_poll_sent", "discovery")
            continue
        if "'registry' sensor available, discovering sensor now" in s:
            _add(events, idx, ts, "registry_available", "discovery")
            continue
        m = re.search(r"Discovering sensor UID for data type '([^']+)'", s)
        if m:
            _add(events, idx, ts, "discovery_req", "discovery", data_type=m.group(1))
            continue
        m = re.search(r"Discovered '([^']+)' sensor \((\d+) (\d+)\)", s)
        if m:
            _add(
                events,
                idx,
                ts,
                "discovery_resp",
                "discovery",
                uid=_uid(m.group(2), m.group(3)),
                data_type=m.group(1),
            )
            continue
        if "Sensor discovery request sent" in s:
            _add(events, idx, ts, "discovery_req_sent", "discovery")
            continue
        if "Sensor attribute request sent successfully" in s:
            _add(events, idx, ts, "attr_req_sent", "discovery")
            continue
        m = re.search(r"Attributes populated for '([^']+)' sensor \((\d+) (\d+)\)", s)
        if m:
            _add(
                events,
                idx,
                ts,
                "attr_resp",
                "discovery",
                uid=_uid(m.group(2), m.group(3)),
                data_type=m.group(1),
                attributes={},
            )
            cur_attr = events[-1]
            pending_130 = []
            continue
        if "Sensor attribute request failed:" in s or "Sensor discovery request failed:" in s:
            _add(events, idx, ts, "discovery_error", "discovery", line=s.strip())
            continue

        m = re.search(r"Enabling sensor \((\d+) (\d+)\) in '([^']+)' mode", s)
        if m:
            _add(
                events,
                idx,
                ts,
                "enable_launch",
                "enable_control",
                uid=_uid(m.group(1), m.group(2)),
                mode=m.group(3),
            )
            pending_130 = []
            continue
        m = re.search(r"SSC_TEST override stream_type=(\d+) \(was (\d+)\)", s)
        if m:
            _add(
                events,
                idx,
                ts,
                "stream_type_override",
                "enable_control",
                now=int(m.group(1)),
                was=int(m.group(2)),
            )
            continue
        if "Sensor enable request sent successfully" in s:
            _add(events, idx, ts, "enable_sent", "enable_control")
            continue
        m = re.search(r"Sensor enable request failed: (.+)$", s)
        if m:
            _add(events, idx, ts, "enable_send_error", "enable_control", message=m.group(1).strip())
            continue

        m = re.search(r"Message (130) for sensor (\d+) (\d+)", s)
        if m:
            ev = _add(events, idx, ts, "error_130", "firmware_error_130", uid=_uid(m.group(2), m.group(3)))
            pending_130.append(events[-1])
            continue
        m = re.search(r"Message 130 payload \((\d+) bytes?\): ([0-9a-fA-F ]+)", s)
        if m:
            hexstr = m.group(2).strip()
            code, name = _decode_error_130(hexstr)
            target = pending_130[-1] if pending_130 else None
            if target is not None:
                target["detail"]["payload_hex"] = hexstr.replace(" ", "").lower()
                target["detail"]["length"] = int(m.group(1))
                target["detail"]["error_code"] = code
                target["detail"]["error_name"] = name
            else:
                _add(
                    events,
                    idx,
                    ts,
                    "error_130_payload_orphan",
                    "firmware_error_130",
                    payload_hex=hexstr.replace(" ", "").lower(),
                    error_code=code,
                    error_name=name,
                )
            continue

        m = re.search(r"Message 768 for sensor (\d+) (\d+)", s)
        if m:
            _add(events, idx, ts, "config_768", "config_ack", uid=_uid(m.group(1), m.group(2)))
            continue
        m = re.search(r"Configuration updated for '([^']+)' sensor", s)
        if m:
            _add(events, idx, ts, "config_updated", "config_ack", data_type=m.group(1))
            continue
        if re.search(r"(mode|sample-rate): ", s) and "DEBUG:" in s:
            _add(events, idx, ts, "config_field", "config_ack", line=s.strip())
            continue

        m = re.search(r"Message (769|1025) for sensor (\d+) (\d+)", s)
        if m:
            _add(
                events,
                idx,
                ts,
                "sample",
                "first_sample",
                uid=_uid(m.group(2), m.group(3)),
                msg_id=int(m.group(1)),
            )
            continue
        m = re.search(r"Proximity sensor measurement: (NEAR|FAR)", s)
        if m:
            _add(events, idx, ts, "proximity_value", "first_sample", near=(m.group(1) == "NEAR"))
            continue
        if "Measurement received for" in s and "assuming enabled" in s:
            _add(events, idx, ts, "measurement_assumed_enabled", "first_sample", line=s.strip())
            continue

        if "Cannot open sensor, unavailable" in s:
            _add(events, idx, ts, "open_precheck_unavailable", "enable_control", line=s.strip())
            continue
        if "Sensor sample rate is unavailable" in s:
            _add(events, idx, ts, "open_precheck_sample_rate", "enable_control", line=s.strip())
            continue
        m = re.search(r"Unable to open (.+?) sensor: (.+)$", s)
        if m:
            _add(events, idx, ts, "open_error", "enable_control", sensor=m.group(1), message=m.group(2).strip())
            continue
        m = re.search(r"Unable to initialize (.+?) sensor: (.+)$", s)
        if m:
            _add(events, idx, ts, "init_error", "discovery", sensor=m.group(1), message=m.group(2).strip())
            continue
        if "Disabling sensor (" in s:
            _add(events, idx, ts, "disable_launch", "session", line=s.strip())
            continue

        # End / wrapper markers from a hard-timeout runner.
        if "HARD_TIMEOUT" in s or "TIMEOUT" in s:
            _add(events, idx, ts, "marker_timeout", "no_change_or_timeout", line=s.strip())
            continue
        if "WINDOW_COMPLETE" in s:
            _add(events, idx, ts, "marker_window_complete", "no_change_or_timeout", line=s.strip())
            continue
        m = re.search(r"\brc=(\d+)", s)
        if m:
            _add(events, idx, ts, "marker_rc", "no_change_or_timeout", rc=int(m.group(1)), line=s.strip())
            continue

    flush()
    if not sessions and events:
        sessions = [{"session": 1, "events": events}]
    return sessions


def parse_wire_text(text):
    """Parse JSONL wire events in file order.

    Line schemas:
      {"dir":"req","tx":3,"msg_id":514,"uid_high":1,"uid_low":2}
      {"dir":"resp","tx":3,"qmi_result":0,"ssc_response":0}   # ssc_response optional/null
      {"dir":"ind","msg_id":130,"uid_high":1,"uid_low":2,"payload_hex":"0803"}
    """
    out = []
    for idx, line in enumerate(text.splitlines(), 1):
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        try:
            obj = json.loads(s)
        except json.JSONDecodeError as exc:
            raise ValueError("wire line %d: invalid JSON: %s" % (idx, exc))
        uid = None
        if "uid_high" in obj and "uid_low" in obj and obj["uid_high"] is not None:
            uid = _uid(obj["uid_high"], obj["uid_low"])
        obj["_idx"] = idx
        obj["_uid"] = uid
        out.append(obj)
    return out


def classify(session_events, wire, sensor_type):
    """Return a verdict dict for one session.

    wire: list of parsed wire events (may be empty). Wire is not session-aware;
    pass only the wire slice that belongs to this session (usually one session).
    """
    events = session_events

    def first(pred):
        for ev in events:
            if pred(ev):
                return ev
        return None

    def allof(pred):
        return [ev for ev in events if pred(ev)]

    # ---- target UID resolution -------------------------------------------
    disc_req = first(lambda e: e["kind"] == "discovery_req" and e["detail"].get("data_type") == sensor_type)
    disc_resp = first(
        lambda e: e["kind"] == "discovery_resp" and e["detail"].get("data_type") == sensor_type
    )
    attr_resp = first(
        lambda e: e["kind"] == "attr_resp" and e["detail"].get("data_type") == sensor_type
    )
    target_uid = None
    uid_source = None
    if disc_resp is not None:
        target_uid = tuple(disc_resp["uid"])
        uid_source = "discovery_resp"
    elif attr_resp is not None:
        target_uid = tuple(attr_resp["uid"])
        uid_source = "attr_resp"
    else:
        launches = allof(lambda e: e["kind"] == "enable_launch")
        uids = {tuple(e["uid"]) for e in launches if e.get("uid")}
        if len(uids) == 1:
            target_uid = next(iter(uids))
            uid_source = "enable_launch"

    def is_target(ev):
        if ev.get("uid") is None or target_uid is None:
            return False
        return tuple(ev["uid"]) == target_uid

    enable_launch = first(lambda e: e["kind"] == "enable_launch" and is_target(e))
    if enable_launch is None:
        enable_launch = first(lambda e: e["kind"] == "enable_launch")
    enable_sent = first(lambda e: e["kind"] == "enable_sent")
    enable_start_idx = (
        enable_launch["idx"] if enable_launch else (enable_sent["idx"] if enable_sent else None)
    )

    def after_enable(ev):
        return enable_start_idx is not None and ev["idx"] > enable_start_idx

    # ---- end markers -----------------------------------------------------
    rc_events = allof(lambda e: e["kind"] == "marker_rc")
    rc = rc_events[-1]["detail"]["rc"] if rc_events else None
    timed_out = any(e["kind"] == "marker_timeout" for e in events) or rc == 124
    window_complete = any(e["kind"] == "marker_window_complete" for e in events)
    sealed = rc is not None or any(
        e["kind"] in ("marker_timeout", "marker_window_complete") for e in events
    )

    # ---- attributes ------------------------------------------------------
    attrs = {}
    if attr_resp is not None:
        attrs = dict(attr_resp["detail"].get("attributes") or {})
    stream_type = attrs.get("stream-type")
    sample_rate = attrs.get("sample-rate")
    available = attrs.get("available")

    # ---- wire correlation ------------------------------------------------
    wire = wire or []
    wire_enable_req = None
    wire_enable_pos = None
    for pos, w in enumerate(wire):
        if w.get("dir") == "req" and w.get("msg_id") in ENABLE_MSG_IDS:
            if target_uid is None or w.get("_uid") in (None, target_uid):
                wire_enable_req = w
                wire_enable_pos = pos
                break

    wire_control = None
    if wire_enable_req is not None:
        for w in wire:
            if w.get("dir") == "resp" and w.get("tx") == wire_enable_req.get("tx"):
                wire_control = w
                break

    wire_after = wire[wire_enable_pos + 1 :] if wire_enable_pos is not None else []

    def wire_uid_ok(w):
        if target_uid is None:
            return w.get("_uid") is None
        return w.get("_uid") in (None, target_uid)

    wire_130 = [
        w
        for w in wire_after
        if w.get("dir") == "ind" and w.get("msg_id") == 130 and wire_uid_ok(w)
    ]
    wire_768 = [
        w
        for w in wire_after
        if w.get("dir") == "ind" and w.get("msg_id") == 768 and wire_uid_ok(w)
    ]
    wire_samples = [
        w
        for w in wire_after
        if w.get("dir") == "ind" and w.get("msg_id") in SAMPLE_MSG_IDS and wire_uid_ok(w)
    ]

    # ---- log events matched to target UID, after enable -----------------
    pre_enable_errors = allof(
        lambda e: e["kind"] in ("open_precheck_unavailable", "open_precheck_sample_rate")
    )
    init_errors = allof(lambda e: e["kind"] == "init_error" and e["detail"].get("sensor") == sensor_type)

    log_130 = [e for e in events if e["kind"] == "error_130" and is_target(e) and after_enable(e)]
    log_130_before = [e for e in events if e["kind"] == "error_130" and is_target(e) and not after_enable(e)]
    log_768_target = [
        e for e in events if e["kind"] == "config_768" and is_target(e) and after_enable(e)
    ]
    log_768_other = [
        e for e in events if e["kind"] == "config_768" and not is_target(e)
    ]
    log_samples = [e for e in events if e["kind"] == "sample" and is_target(e) and after_enable(e)]
    log_samples_other = [
        e for e in events if e["kind"] == "sample" and not is_target(e) and after_enable(e)
    ]
    prox_values = [e for e in events if e["kind"] == "proximity_value"]
    open_errors = [
        e
        for e in events
        if e["kind"] == "open_error"
        and (e["detail"].get("sensor") == sensor_type or e["detail"].get("sensor") is None)
    ]
    enable_send_errors = [e for e in events if e["kind"] == "enable_send_error"]
    discovery_errors = [e for e in events if e["kind"] == "discovery_error"]

    # ---- evidence buckets ------------------------------------------------
    explicit_rejection = []
    positive = []
    missing = []
    conflict = False
    error_130_info = None

    qmi_fail = wire_control is not None and wire_control.get("qmi_result") not in (0, None)
    ssc_response = wire_control.get("ssc_response") if wire_control is not None else None
    ssc_nonzero = wire_control is not None and ssc_response not in (None, 0)
    control_ok = wire_control is not None and wire_control.get("qmi_result") in (0, None) and not ssc_nonzero

    if wire_control is not None:
        explicit_rejection.append(
            {
                "kind": "wire_control_output",
                "tx": wire_control.get("tx"),
                "qmi_result": wire_control.get("qmi_result"),
                "ssc_response_0x11": ssc_response,
            }
            if qmi_fail or ssc_nonzero
            else {
                "kind": "wire_control_output_success",
                "tx": wire_control.get("tx"),
                "qmi_result": wire_control.get("qmi_result"),
                "ssc_response_0x11": ssc_response,
            }
        )
        if control_ok:
            positive.append(
                {
                    "kind": "enable_control_response_qmi_success",
                    "ssc_response_0x11": ssc_response,
                }
            )
    elif enable_sent is not None:
        positive.append({"kind": "enable_send_finish_ok_log_only", "note": "QMI control send_finish ok; SSC 0x11 not captured"})

    # 130 events (log and/or wire), matched to target UID, after enable
    if log_130:
        ev = log_130[0]
        error_130_info = {
            "source": "log",
            "payload_hex": ev["detail"].get("payload_hex"),
            "error_code": ev["detail"].get("error_code"),
            "error_name": ev["detail"].get("error_name"),
        }
    elif wire_130:
        w = wire_130[0]
        payload = w.get("payload_hex")
        code = name = None
        if payload:
            code, name = _decode_error_130(payload)
        error_130_info = {
            "source": "wire",
            "payload_hex": payload,
            "error_code": code,
            "error_name": name,
        }
    if error_130_info:
        explicit_rejection.append(
            {
                "kind": "firmware_error_130",
                "uid": list(target_uid) if target_uid else None,
                "payload_hex": error_130_info.get("payload_hex"),
                "error_code": error_130_info.get("error_code"),
                "error_name": error_130_info.get("error_name"),
                "after_enable": True,
            }
        )

    if qmi_fail:
        explicit_rejection.append(
            {"kind": "qmi_failure", "tx": wire_control.get("tx"), "qmi_result": wire_control.get("qmi_result")}
        )
    if ssc_nonzero:
        explicit_rejection.append(
            {"kind": "ssc_control_response_nonzero", "ssc_response_0x11": ssc_response}
        )
    if enable_send_errors:
        explicit_rejection.append(
            {"kind": "client_enable_send_error", "message": enable_send_errors[0]["detail"].get("message")}
        )
    if open_errors:
        explicit_rejection.append(
            {"kind": "client_open_error", "message": open_errors[0]["detail"].get("message")}
        )

    config_ack = bool(log_768_target or wire_768)
    samples_present = bool(log_samples or wire_samples or prox_values)
    if config_ack:
        positive.append(
            {
                "kind": "config_ack_768",
                "source": "log+wire" if (log_768_target and wire_768) else ("log" if log_768_target else "wire"),
                "uid": list(target_uid) if target_uid else None,
            }
        )
    if samples_present:
        sample_info = {}
        if log_samples:
            sample_info = {"source": "log", "msg_id": log_samples[0]["detail"].get("msg_id")}
        elif wire_samples:
            sample_info = {"source": "wire", "msg_id": wire_samples[0].get("msg_id")}
        if prox_values:
            sample_info["near"] = prox_values[0]["detail"].get("near")
        positive.append({"kind": "first_sample", **sample_info})

    # conflict: explicit firmware rejection AND positive enable/sample evidence
    firmware_negative = bool(log_130 or wire_130 or qmi_fail or ssc_nonzero)
    if firmware_negative and (samples_present or config_ack):
        conflict = True

    # missing evidence bookkeeping (never counted as rejection)
    if wire_enable_req is None:
        missing.append("no wire trace for enable request 513/514")
    if wire_control is None:
        missing.append("no wire control_output (QMI Result / SSC Response 0x11) captured")
    if not (log_130 or wire_130):
        missing.append("no msg 130 error event observed for target UID after enable")
    if not config_ack:
        missing.append("no msg 768 config ack observed for target UID")
    if not samples_present:
        missing.append("no msg 769/1025 sample observed for target UID")
    if not sealed:
        missing.append("log has no end marker (rc=... / HARD_TIMEOUT / WINDOW_COMPLETE): tail may be missing")

    # ---- verdict (explicit negative > positive > neutral timeout > missing)
    rejected = False
    accepted = False
    evidence_class = "inconclusive_missing_evidence"
    verdict = None
    stage = "session"

    def rejected_verdict(name, stage_name):
        return name, stage_name, True, False, "observed_rejection"

    if pre_enable_errors:
        kind = pre_enable_errors[0]["kind"]
        verdict, stage = kind, "enable_control"
        evidence_class = "observed_precondition_failure"
    elif init_errors:
        verdict, stage = "init_error", "discovery"
        evidence_class = "observed_client_error"
    elif discovery_errors:
        verdict, stage = "discovery_error", "discovery"
        evidence_class = "observed_client_error"
    elif disc_resp is None:
        if disc_req is not None or any(e["kind"] == "service_check" for e in events):
            if timed_out:
                verdict, stage = "discovery_incomplete_timeout", "discovery"
                evidence_class = "observed_no_completion"
            elif sealed:
                verdict, stage = "discovery_incomplete_sealed", "discovery"
                evidence_class = "observed_no_completion"
            else:
                verdict, stage = "discovery_incomplete_or_log_truncated", "discovery"
                evidence_class = "inconclusive_missing_evidence"
        else:
            verdict, stage = "insufficient_log_no_discovery", "session"
            evidence_class = "inconclusive_missing_evidence"
    elif enable_start_idx is None:
        if timed_out:
            verdict, stage = "enable_not_sent_timeout", "missing_evidence"
            evidence_class = "observed_no_completion"
        elif sealed:
            verdict, stage = "enable_not_sent_sealed", "missing_evidence"
            evidence_class = "observed_no_completion"
        else:
            verdict, stage = "incomplete_log_before_enable", "missing_evidence"
            evidence_class = "inconclusive_missing_evidence"
    else:
        # explicit negative firmware/protocol evidence (priority order)
        if qmi_fail:
            verdict, stage, rejected, _, evidence_class = rejected_verdict(
                "enable_qmi_failure", "enable_control"
            )
        elif ssc_nonzero:
            verdict, stage, rejected, _, evidence_class = rejected_verdict(
                "enable_ssc_status_nonzero", "enable_control"
            )
        elif enable_send_errors:
            verdict, stage = "client_enable_send_error", "enable_control"
            evidence_class = "observed_client_error"
        elif error_130_info:
            name = error_130_info.get("error_name") or "unknown"
            verdict = "firmware_rejected_130_" + str(name).lower()
            stage = "firmware_error_130"
            rejected = True
            evidence_class = "observed_firmware_rejection"
            if conflict:
                verdict = "conflicting_130_and_positive"
                evidence_class = "observed_conflict"
        elif samples_present:
            verdict = "first_sample_observed"
            stage = "first_sample"
            accepted = True
            evidence_class = "observed_success"
        elif config_ack:
            verdict = "config_ack_768_no_sample"
            stage = "config_ack"
            accepted = True  # open completes on 768; on-change needs physical change for samples
            evidence_class = "observed_success_no_change_in_window" if (timed_out or window_complete) else "observed_success"
        elif open_errors:
            verdict, stage = "client_open_error", "enable_control"
            evidence_class = "observed_client_error"
        elif control_ok:
            if timed_out:
                verdict, stage = "enable_control_ok_no_change_or_timeout", "no_change_or_timeout"
                evidence_class = "observed_no_change_in_window"
            elif window_complete or sealed:
                verdict, stage = "enable_control_ok_no_sample_in_window", "no_change_or_timeout"
                evidence_class = "observed_no_change_in_window"
            else:
                verdict, stage = "inconclusive_after_control_ok", "missing_evidence"
                evidence_class = "inconclusive_missing_evidence"
        else:
            if timed_out:
                verdict, stage = "no_observed_output_after_enable_timeout", "no_change_or_timeout"
                evidence_class = "observed_no_change_in_window"
            elif window_complete or sealed:
                verdict, stage = "no_observed_output_after_enable_sealed", "no_change_or_timeout"
                evidence_class = "observed_no_change_in_window"
            else:
                verdict, stage = "incomplete_log_after_enable", "missing_evidence"
                evidence_class = "inconclusive_missing_evidence"

    stages_seen = []
    for name in STAGE_ORDER:
        if any(e["stage"] == name for e in events) or name == stage:
            stages_seen.append(name)

    return {
        "sensor_type": sensor_type,
        "target_uid": list(target_uid) if target_uid else None,
        "uid_source": uid_source,
        "attributes": attrs,
        "stream_type": stream_type,
        "sample_rate": sample_rate,
        "available": available,
        "verdict": verdict,
        "terminal_stage": stage,
        "stages_seen": stages_seen,
        "evidence_class": evidence_class,
        "rejected": bool(rejected),
        "accepted": bool(accepted),
        "conflict": conflict,
        "error_130": error_130_info,
        "explicit_rejection_evidence": explicit_rejection,
        "positive_evidence": positive,
        "missing_evidence": missing,
        "counts": {
            "log_130_target_after_enable": len(log_130),
            "log_130_target_before_enable": len(log_130_before),
            "log_768_target_after_enable": len(log_768_target),
            "log_768_other_uid_ignored": len(log_768_other),
            "log_samples_target_after_enable": len(log_samples),
            "log_samples_other_uid_ignored": len(log_samples_other),
            "wire_130_target": len(wire_130),
            "wire_768_target": len(wire_768),
            "wire_samples_target": len(wire_samples),
        },
        "conflicts_and_ignored": {
            "other_uid_768": [e["uid"] for e in log_768_other][:5],
            "other_uid_samples": [e["uid"] for e in log_samples_other][:5],
        },
        "events": [
            {
                "idx": e["idx"],
                "ts": e["ts"],
                "kind": e["kind"],
                "stage": e["stage"],
                "uid": e["uid"],
                "detail": e["detail"],
            }
            for e in events
        ],
    }


def analyze(log_text, sensor_type="proximity", wire_text=None):
    sessions = parse_log_text(log_text)
    wire = parse_wire_text(wire_text) if wire_text else []
    results = []
    for s in sessions:
        res = classify(s["events"], wire, sensor_type)
        res["session"] = s["session"]
        results.append(res)
    return results


def main(argv=None):
    ap = argparse.ArgumentParser(description="Offline libssc proximity timeline discriminator")
    ap.add_argument("logfile", help="libssc G_MESSAGES_DEBUG=all log file (or '-' for stdin)")
    ap.add_argument("--wire", help="optional JSONL wire trace")
    ap.add_argument("--sensor-type", default="proximity", help="sensor data type (default: proximity)")
    ap.add_argument("--json", action="store_true", help="emit JSON")
    args = ap.parse_args(argv)

    try:
        log_text = sys.stdin.read() if args.logfile == "-" else Path(args.logfile).read_text(encoding="utf-8", errors="replace")
        wire_text = Path(args.wire).read_text(encoding="utf-8", errors="replace") if args.wire else None
    except OSError as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2

    results = analyze(log_text, args.sensor_type, wire_text)
    if not results:
        print("error: no libssc events parsed", file=sys.stderr)
        return 2
    if args.json:
        print(json.dumps(results if len(results) > 1 else results[0], indent=2, ensure_ascii=False))
    else:
        for r in results:
            print(
                "session=%s sensor=%s uid=%s stage=%s verdict=%s evidence=%s rejected=%s accepted=%s"
                % (
                    r["session"],
                    r["sensor_type"],
                    r["target_uid"],
                    r["terminal_stage"],
                    r["verdict"],
                    r["evidence_class"],
                    r["rejected"],
                    r["accepted"],
                )
            )
            if r["error_130"]:
                print("  130: %s" % json.dumps(r["error_130"], ensure_ascii=False))
            print("  missing: %d item(s)" % len(r["missing_evidence"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
