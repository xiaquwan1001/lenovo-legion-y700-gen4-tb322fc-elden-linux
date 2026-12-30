#!/usr/bin/env python3
"""Offline A-B-B-A analyzer for ssc-udp-relay power-attribution snapshots.

Reads JSONL produced by collect-readonly.py (or synthetic fixtures) and:
  * validates sampling and state controls (screen, charging, thermal,
    consumers, other sensor clients, arm process match);
  * computes per-block power proxies in explicit units from raw counter
    values, counting missing samples rather than imputing;
  * computes ABBA contrasts (mean(A) - mean(B)), pairwise differences and a
    drift indicator;
  * never contacts a device, never changes state, and never claims a power
    saving: output carries "saving_claim_allowed": false.

Exit codes: 0 = valid ABBA comparison, 2 = comparison rejected (see failures),
3 = unreadable/invalid input.
"""
import argparse
import json
import math
import sys

CHARGE_FACTORS = {
    "uAh": 1.0,
    "mAh": 1000.0,
    "uC": 1.0 / 3600.0,
}

METRICS = (
    "charge_derived_current_uA",
    "charge_derived_power_uW",
    "sample_current_uA",
    "sample_power_uW",
    "ssccli_cpu_ms_per_s",
    "ssccli_ctx_per_s",
    "relay_cpu_ms_per_s",
    "udp_out_per_s",
    "udp_in_per_s",
)


class InputError(Exception):
    pass


def num(value):
    if isinstance(value, bool) or value is None:
        return None
    if isinstance(value, (int, float)):
        return float(value)
    if isinstance(value, str):
        try:
            return float(value.strip())
        except ValueError:
            return None
    return None


def as_int(value):
    v = num(value)
    if v is None:
        return None
    if math.isnan(v) or math.isinf(v):
        return None
    return int(round(v))


def mean(values):
    vals = [v for v in values if v is not None]
    if not vals:
        return None
    return sum(vals) / len(vals)


def load_session(path):
    records = []
    try:
        with open(path, "r", encoding="utf-8") as fh:
            for lineno, line in enumerate(fh, 1):
                line = line.strip()
                if not line:
                    continue
                try:
                    records.append(json.loads(line))
                except json.JSONDecodeError as exc:
                    raise InputError("%s:%d: invalid JSON: %s" % (path, lineno, exc))
    except OSError as exc:
        raise InputError("%s: %s" % (path, exc))
    meta = None
    ticks = []
    for rec in records:
        if not isinstance(rec, dict):
            raise InputError("record is not an object")
        kind = rec.get("type")
        if kind == "meta":
            meta = rec
        elif kind == "tick":
            ticks.append(rec)
        elif kind == "end":
            continue
    if meta is None:
        raise InputError("missing meta record")
    if not ticks:
        raise InputError("no tick records")
    return meta, ticks


def group_blocks(ticks):
    blocks = []
    for tick in ticks:
        arm = tick.get("arm")
        if not isinstance(arm, str) or not arm:
            raise InputError("tick without arm label")
        block_label = tick.get("block") or ""
        if not blocks or blocks[-1]["arm"] != arm or blocks[-1]["block"] != block_label:
            blocks.append({"arm": arm, "block": block_label, "ticks": []})
        blocks[-1]["ticks"].append(tick)
    return blocks


def pick_supplies(tick):
    supplies = tick.get("power_supply")
    if not isinstance(supplies, dict):
        return None, None, []
    battery_key = None
    for key, entry in supplies.items():
        if not isinstance(entry, dict):
            continue
        typ = (entry.get("type") or "").strip().lower()
        if typ == "battery" or "batt" in key.lower():
            battery_key = key
            break
    usb = []
    for key, entry in supplies.items():
        if not isinstance(entry, dict):
            continue
        typ = (entry.get("type") or "").strip().lower()
        if typ == "usb" or "usb" in key.lower():
            usb.append((key, entry))
    battery = supplies.get(battery_key) if battery_key else None
    return battery_key, battery, usb


def parse_arm_spec(spec):
    out = {}
    if not spec:
        return out
    for item in spec.split(","):
        item = item.strip()
        if not item:
            continue
        if "=" not in item:
            raise InputError("bad --arm spec item: %r" % item)
        name, rhs = item.split("=", 1)
        rhs = rhs.strip()
        ge = rhs.endswith("+")
        if ge:
            rhs = rhs[:-1]
        try:
            out[name.strip()] = (int(rhs), ge)
        except ValueError:
            raise InputError("bad --arm spec count: %r" % item)
    return out


def proc_counts(tick):
    procs = tick.get("procs") or {}
    counts = dict(procs.get("counts") or {})
    counts["ssccli"] = len(procs.get("ssccli") or [])
    counts["relay"] = len(procs.get("relay") or [])
    iio = 0
    sensord = 0
    other = []
    for entry in procs.get("sensor_clients") or []:
        watch = entry.get("watch")
        if watch == "iio-sensor-proxy":
            iio += 1
        elif watch in ("waydroid-sensord", "waydroid-sensord-udp"):
            sensord += 1
        else:
            other.append(watch)
    counts["iio-sensor-proxy"] = iio
    counts["waydroid-sensord"] = sensord
    counts["other_sensor_clients"] = len(other)
    counts["_client_multiset"] = sorted(
        [e.get("watch") or e.get("comm") for e in (procs.get("sensor_clients") or [])]
    )
    return counts


def sum_pid_delta(entries_first, entries_last, fields):
    by_pid_first = {e["pid"]: e for e in entries_first if "pid" in e}
    by_pid_last = {e["pid"]: e for e in entries_last if "pid" in e}
    common = sorted(set(by_pid_first) & set(by_pid_last))
    out = {}
    for field in fields:
        delta = 0
        ok = False
        for pid in common:
            a = num(by_pid_first[pid].get(field))
            b = num(by_pid_last[pid].get(field))
            if a is None or b is None:
                continue
            delta += b - a
            ok = True
        out[field] = delta if ok else None
    out["_common_pids"] = common
    return out


def analyze_block(block, opts):
    arm = block["arm"]
    ticks = block["ticks"]
    failures = []
    names = lambda code, detail: None
    if len(ticks) < 2:
        failures.append({"code": "block_too_short", "detail": "%s block has %d tick(s)" % (arm, len(ticks))})
    ts = [float(t.get("ts", 0)) for t in ticks]
    duration = ts[-1] - ts[0] if len(ts) >= 2 else 0.0
    max_gap = max((ts[i + 1] - ts[i] for i in range(len(ts) - 1)), default=0.0)
    if max_gap > opts.max_gap_s:
        failures.append({"code": "tick_gap", "detail": "%s max tick gap %.2fs > %.2fs" % (arm, max_gap, opts.max_gap_s)})

    # ---- supply extraction -------------------------------------------------
    bat_keys = set()
    charges = []
    currents = []
    voltages = []
    statuses = set()
    usb_states = set()
    usb_missing_ticks = 0
    for tick in ticks:
        bat_key, battery, usbs = pick_supplies(tick)
        bat_keys.add(bat_key)
        if battery is None:
            charges.append(None)
            currents.append(None)
            voltages.append(None)
            statuses.add(None)
            continue
        charges.append(num(battery.get("charge_counter")))
        currents.append(num(battery.get("current_now")))
        voltages.append(num(battery.get("voltage_now")))
        statuses.add(battery.get("status"))
        if not usbs:
            usb_missing_ticks += 1
        usb_sig = []
        for key, entry in sorted(usbs):
            usb_sig.append((
                key,
                entry.get("status"),
                as_int(entry.get("online")),
                as_int(entry.get("input_current_limit")),
            ))
        usb_states.add(tuple(usb_sig))

    if len(bat_keys) != 1 or None in bat_keys:
        failures.append({"code": "battery_supply_missing", "detail": "%s battery keys=%r" % (arm, sorted(map(str, bat_keys)))})
    if usb_missing_ticks:
        failures.append({"code": "usb_state_missing", "detail": "%s ticks without USB supply: %d" % (arm, usb_missing_ticks)})

    # charge-derived current
    charge_pts = [(ts[i], charges[i]) for i in range(len(ticks)) if charges[i] is not None]
    charge_delta = None
    charge_current = None
    charge_span = None
    if len(charge_pts) >= 2:
        t0, c0 = charge_pts[0]
        t1, c1 = charge_pts[-1]
        charge_span = t1 - t0
        if charge_span > 0:
            charge_delta = c1 - c0
            charge_current = charge_delta * opts.charge_factor * 3600.0 / charge_span
    else:
        failures.append({"code": "charge_counter_missing", "detail": "%s valid charge_counter samples=%d" % (arm, len(charge_pts))})
    if charge_current is None and not any(f["code"] == "charge_counter_missing" for f in failures):
        failures.append({"code": "charge_counter_missing", "detail": "%s charge span invalid" % arm})

    cur_valid = [c for c in currents if c is not None]
    current_missing = len(ticks) - len(cur_valid)
    current_missing_frac = current_missing / float(len(ticks)) if ticks else 1.0
    if current_missing_frac > opts.max_current_missing_frac + 1e-9:
        failures.append({
            "code": "current_missing_high",
            "detail": "%s missing current_now %d/%d (%.2f > %.2f)" % (
                arm, current_missing, len(ticks), current_missing_frac, opts.max_current_missing_frac),
        })
    sample_current = mean(cur_valid)
    voltage_valid = [v for v in voltages if v is not None]
    sample_voltage = mean(voltage_valid)
    power_samples = []
    for tick in ticks:
        _, battery, _ = pick_supplies(tick)
        if battery is None:
            continue
        v = num(battery.get("voltage_now"))
        c = num(battery.get("current_now"))
        if v is not None and c is not None:
            power_samples.append(v * c / 1e6)  # uV * uA / 1e6 = uW
    sample_power = mean(power_samples)
    charge_power = None
    if charge_current is not None and sample_voltage is not None:
        charge_power = sample_voltage * charge_current / 1e6

    # ---- charging state ----------------------------------------------------
    if len(statuses) != 1:
        failures.append({"code": "charging_state_changed", "detail": "%s battery statuses=%r" % (arm, sorted(map(str, statuses)))})
    if len(usb_states) > 1:
        failures.append({"code": "charging_state_changed", "detail": "%s USB state changed within block" % arm})
    if not opts.allow_charging:
        for status in statuses:
            if status and status.strip().lower() in ("charging", "full"):
                failures.append({"code": "charging_detected", "detail": "%s battery status=%s" % (arm, status)})
        for state in usb_states:
            for item in state:
                if item[2] == 1:
                    failures.append({"code": "usb_online", "detail": "%s USB supply %s online=1" % (arm, item[0])})

    # ---- screen ------------------------------------------------------------
    screen_bad = []
    screen_missing = 0
    for tick in ticks:
        screen = tick.get("screen") or {}
        dpms = screen.get("dpms")
        bl = as_int(screen.get("bl_power"))
        fb = as_int(screen.get("fb_blank"))
        if dpms is None or bl is None:
            screen_missing += 1
            continue
        if opts.require_screen_off:
            if str(dpms).strip().lower() != opts.screen_dpms.lower() or bl != opts.screen_bl_power:
                screen_bad.append("dpms=%r bl_power=%r" % (dpms, bl))
            elif fb is not None and fb != opts.screen_fb_blank:
                screen_bad.append("fb_blank=%r" % (fb,))
    if opts.require_screen_off:
        if screen_missing:
            failures.append({"code": "screen_missing", "detail": "%s ticks with missing screen state: %d" % (arm, screen_missing)})
        if screen_bad:
            failures.append({"code": "screen_state", "detail": "%s screen not off: %s" % (arm, "; ".join(screen_bad[:3]))})

    # ---- thermal -----------------------------------------------------------
    zone_values = {}
    for tick in ticks:
        thermal = tick.get("thermal") or {}
        for key, value in thermal.items():
            v = num(value)
            if v is None:
                continue
            zone_values.setdefault(key, []).append(v)
    zone_means = {key: mean(vals) for key, vals in zone_values.items()}
    if not zone_means:
        failures.append({"code": "thermal_missing", "detail": "%s no thermal_zone values" % arm})

    # ---- processes / clients ----------------------------------------------
    counts_per_tick = [proc_counts(t) for t in ticks]
    arm_proc_bad = []
    for idx, counts in enumerate(counts_per_tick):
        for name, (expected, ge) in opts.arm_spec.get(arm, {}).items():
            actual = counts.get(name, 0)
            ok = actual >= expected if ge else actual == expected
            if not ok:
                arm_proc_bad.append("tick%d %s=%d expected %s%d" % (idx, name, actual, ">=" if ge else "", expected))
    if arm_proc_bad:
        failures.append({"code": "arm_process_mismatch", "detail": "%s: %s" % (arm, "; ".join(arm_proc_bad[:4]))})

    ssccli_pid_sets = [tuple(sorted(e["pid"] for e in (t.get("procs") or {}).get("ssccli") or [])) for t in ticks]
    if len(set(ssccli_pid_sets)) > 1:
        failures.append({"code": "ssccli_pid_churn", "detail": "%s ssccli pid set changed: %r" % (arm, sorted(set(ssccli_pid_sets)))})

    first_procs = ticks[0].get("procs") or {}
    last_procs = ticks[-1].get("procs") or {}
    ssccli_delta = sum_pid_delta(first_procs.get("ssccli") or [], last_procs.get("ssccli") or [],
                                 ("utime", "stime", "vol_ctx"))
    relay_delta = sum_pid_delta(first_procs.get("relay") or [], last_procs.get("relay") or [],
                                ("utime", "stime", "vol_ctx"))
    clk_tck = float(opts.clk_tck)

    def cpu_rate_ms(delta):
        if delta is None or duration <= 0:
            return None
        return delta / clk_tck / duration * 1000.0

    ssccli_cpu_ticks = None
    if ssccli_delta.get("utime") is not None and ssccli_delta.get("stime") is not None:
        ssccli_cpu_ticks = ssccli_delta["utime"] + ssccli_delta["stime"]
    relay_cpu_ticks = None
    if relay_delta.get("utime") is not None and relay_delta.get("stime") is not None:
        relay_cpu_ticks = relay_delta["utime"] + relay_delta["stime"]
    ssccli_ctx_delta = ssccli_delta.get("vol_ctx")
    relay_ctx_delta = relay_delta.get("vol_ctx")

    # UDP counters and listeners
    udp_out_vals = [num((t.get("udp_counters") or {}).get("OutDatagrams")) for t in ticks]
    udp_in_vals = [num((t.get("udp_counters") or {}).get("InDatagrams")) for t in ticks]
    udp_out_rate = None
    udp_in_rate = None
    if duration > 0 and None not in udp_out_vals:
        udp_out_rate = (udp_out_vals[-1] - udp_out_vals[0]) / duration
    if duration > 0 and None not in udp_in_vals:
        udp_in_rate = (udp_in_vals[-1] - udp_in_vals[0]) / duration

    consumer_sigs = []
    for tick in ticks:
        bound = (tick.get("udp_52012") or {}).get("bound_pids") or []
        consumer_sigs.append(tuple(sorted((e.get("comm") or "?") for e in bound)))

    # sampling validity: relay arm must show active streams
    is_relay_arm = opts.arm_spec.get(arm, {}).get("ssccli", (0, False))[0] > 0
    if is_relay_arm:
        if ssccli_cpu_ticks is None or ssccli_cpu_ticks < opts.min_ssccli_cpu_ticks:
            failures.append({"code": "sampling_invalid", "detail": "%s ssccli CPU delta ticks=%r < %d" % (
                arm, ssccli_cpu_ticks, opts.min_ssccli_cpu_ticks)})
        if opts.min_ssccli_ctx > 0 and (ssccli_ctx_delta is None or ssccli_ctx_delta < opts.min_ssccli_ctx):
            failures.append({"code": "sampling_invalid", "detail": "%s ssccli voluntary_ctxt_switches delta=%r < %d" % (
                arm, ssccli_ctx_delta, opts.min_ssccli_ctx)})
        if opts.min_udp_out_datagrams > 0:
            if None in udp_out_vals:
                failures.append({"code": "sampling_invalid", "detail": "%s UDP OutDatagrams missing" % arm})
            elif udp_out_vals[-1] - udp_out_vals[0] < opts.min_udp_out_datagrams:
                failures.append({"code": "sampling_invalid", "detail": "%s UDP OutDatagrams delta=%d < %d" % (
                    arm, int(udp_out_vals[-1] - udp_out_vals[0]), opts.min_udp_out_datagrams)})

    wake_vals = [num(t.get("wakeup_count")) for t in ticks]
    wake_delta = None
    if None not in wake_vals:
        wake_delta = wake_vals[-1] - wake_vals[0]

    ws_first = ticks[0].get("wakeup_sources")
    ws_last = ticks[-1].get("wakeup_sources")
    ws_deltas = None
    if isinstance(ws_first, list) and isinstance(ws_last, list):
        first_map = {r.get("name"): r for r in ws_first if isinstance(r, dict)}
        last_map = {r.get("name"): r for r in ws_last if isinstance(r, dict)}
        ws_deltas = []
        for name in sorted(set(first_map) & set(last_map)):
            dw = (last_map[name].get("wakeup_count") or 0) - (first_map[name].get("wakeup_count") or 0)
            da = (last_map[name].get("active_count") or 0) - (first_map[name].get("active_count") or 0)
            if dw or da:
                ws_deltas.append({"name": name, "wakeup_delta": dw, "active_delta": da})
        ws_deltas.sort(key=lambda r: (-r["wakeup_delta"], r["name"]))
        ws_deltas = ws_deltas[:10]

    # other-client signatures (must be constant across the whole run, checked later)
    other_sig = []
    for counts in counts_per_tick:
        other_sig.append((
            counts["iio-sensor-proxy"],
            counts["waydroid-sensord"],
            tuple(counts["_client_multiset"]),
        ))

    arm_mean_by_zone = {k: mean(vals) for k, vals in zone_values.items()}

    metrics = {
        "charge_derived_current_uA": charge_current,
        "charge_derived_power_uW": charge_power,
        "sample_current_uA": sample_current,
        "sample_power_uW": sample_power,
        "ssccli_cpu_ms_per_s": cpu_rate_ms(ssccli_cpu_ticks),
        "ssccli_ctx_per_s": (ssccli_ctx_delta / duration) if (ssccli_ctx_delta is not None and duration > 0) else None,
        "relay_cpu_ms_per_s": cpu_rate_ms(relay_cpu_ticks),
        "udp_out_per_s": udp_out_rate,
        "udp_in_per_s": udp_in_rate,
    }

    summary = {
        "arm": arm,
        "ticks": len(ticks),
        "duration_s": duration,
        "max_gap_s": max_gap,
        "start_ts": ts[0],
        "end_ts": ts[-1],
        "battery_status": sorted(map(str, statuses)),
        "usb_states": [list(map(repr, st)) for st in usb_states],
        "screen_first": ticks[0].get("screen"),
        "screen_bad_count": len(screen_bad),
        "screen_missing_count": screen_missing,
        "charge_delta_raw": charge_delta,
        "charge_span_s": charge_span,
        "charge_unit_scale_to_uAh": opts.charge_factor,
        "current_valid": len(cur_valid),
        "current_missing": current_missing,
        "current_missing_frac": current_missing_frac,
        "voltage_mean_uV": sample_voltage,
        "voltage_valid": len(voltage_valid),
        "power_sample_count": len(power_samples),
        "metrics": metrics,
        "ssccli_pids": sorted(ssccli_pid_sets[0]) if ssccli_pid_sets else [],
        "ssccli_cpu_delta_ticks": ssccli_cpu_ticks,
        "ssccli_ctx_delta": ssccli_ctx_delta,
        "relay_cpu_delta_ticks": relay_cpu_ticks,
        "relay_ctx_delta": relay_ctx_delta,
        "udp_out_delta": (udp_out_vals[-1] - udp_out_vals[0]) if None not in udp_out_vals else None,
        "udp_in_delta": (udp_in_vals[-1] - udp_in_vals[0]) if None not in udp_in_vals else None,
        "consumer_signatures": sorted(set(consumer_sigs)),
        "consumer_set_constant": len(set(consumer_sigs)) == 1,
        "consumers": sorted(set(consumer_sigs[0])) if consumer_sigs else [],
        "other_client_signatures": sorted(set(other_sig)),
        "other_clients_constant": len(set(other_sig)) == 1,
        "thermal_zone_means_millic": {k: v for k, v in sorted(arm_mean_by_zone.items())},
        "wakeup_count_delta": wake_delta,
        "wakeup_sources_top": ws_deltas,
        "errors_first_tick": (ticks[0].get("errors") or []),
        "errors_ticks_nonempty": sum(1 for t in ticks if t.get("errors")),
    }
    return {
        "arm": arm,
        "failures": failures,
        "summary": summary,
        "other_sig": other_sig,
        "consumer_sig": consumer_sigs,
        "zone_means": arm_mean_by_zone,
        "counts_last": counts_per_tick[-1],
    }


def contrast_for(block_rows, metric):
    a_vals = [row["summary"]["metrics"].get(metric) for row in block_rows if row["arm"] == "A"]
    b_vals = [row["summary"]["metrics"].get(metric) for row in block_rows if row["arm"] == "B"]
    if not a_vals or not b_vals or any(v is None for v in a_vals + b_vals):
        return None
    a_mean = sum(a_vals) / len(a_vals)
    b_mean = sum(b_vals) / len(b_vals)
    contrast = a_mean - b_mean
    pairwise = []
    for pair in range(len(a_vals)):
        if pair < len(b_vals):
            pairwise.append(a_vals[pair] - b_vals[pair])
    drift = None
    if len(a_vals) >= 2 and len(b_vals) >= 2:
        drift = (a_vals[-1] - a_vals[0]) - (b_vals[-1] - b_vals[0])
    nonzero = [p for p in pairwise if p is not None]
    consistent = True
    for value in nonzero:
        if value != 0 and (value > 0) != (nonzero[0] > 0):
            consistent = False
    if len(nonzero) == 2 and (nonzero[0] == 0) != (nonzero[1] == 0):
        consistent = False
    return {
        "a_blocks": a_vals,
        "b_blocks": b_vals,
        "a_mean": a_mean,
        "b_mean": b_mean,
        "contrast_a_minus_b": contrast,
        "pairwise_differences": pairwise,
        "drift_indicator": drift,
        "pairwise_sign_consistent": consistent,
    }


def analyze(meta, ticks, opts):
    blocks = group_blocks(ticks)
    failures = []
    arm_seq = [b["arm"] for b in blocks]
    block_seq = ["%s%s" % (b["arm"], ("/" + b["block"]) if b["block"] else "") for b in blocks]
    expected = [s.strip() for s in opts.expect_sequence.split(",") if s.strip()]
    if len(blocks) == 0 or len(blocks) % len(expected) != 0:
        failures.append({"code": "sequence", "detail": "arm blocks=%r expected repeats of %r" % (arm_seq, expected)})
    else:
        for i in range(0, len(blocks), len(expected)):
            chunk = arm_seq[i:i + len(expected)]
            if chunk != expected:
                failures.append({"code": "sequence", "detail": "arm blocks=%r expected repeats of %r" % (arm_seq, expected)})
                break

    rows = []
    for block in blocks:
        row = analyze_block(block, opts)
        rows.append(row)
        failures.extend(row["failures"])

    # cross-block checks only when each expected arm appears
    a_rows = [r for r in rows if r["arm"] == "A"]
    b_rows = [r for r in rows if r["arm"] == "B"]
    warnings = []

    # screen/charging/sampling expected across equal arms handled per block.
    # Consumers and other clients must be identical across all blocks.
    all_consumer_sigs = []
    for row in rows:
        sig = set(row["consumer_sig"])
        if len(sig) > 1:
            failures.append({"code": "consumer_changed",
                             "detail": "%s consumer listener set changed within block: %r" % (row["arm"], sorted(sig))})
        all_consumer_sigs.extend(sorted(sig))
    if len(set(all_consumer_sigs)) > 1:
        failures.append({"code": "consumer_changed",
                         "detail": "UDP 52012 listener comm sets across blocks: %r" % sorted(set(all_consumer_sigs))})
    if all_consumer_sigs and all(s == () for s in all_consumer_sigs):
        warnings.append({"code": "consumers_absent",
                         "detail": "no process bound to UDP 52012 during any tick; consumer presence unconfirmed"})

    all_other = []
    for row in rows:
        all_other.extend(sorted(set(row["other_sig"])))
    if len(set(all_other)) > 1:
        failures.append({"code": "other_client_changed",
                         "detail": "iio-sensor-proxy/sensord counts changed across blocks: %r" % sorted(set(all_other))})

    # thermal homogeneity across blocks
    all_zones = set()
    for row in rows:
        all_zones.update(row["zone_means"].keys())
    common_zones = []
    for zone in sorted(all_zones):
        vals = [row["zone_means"].get(zone) for row in rows]
        if all(v is not None for v in vals):
            common_zones.append(zone)
            spread = max(vals) - min(vals)
            if spread > opts.max_thermal_delta_millic:
                failures.append({"code": "thermal_delta",
                                 "detail": "zone %s spread %.0f mC > %.0f mC" % (zone, spread, opts.max_thermal_delta_millic)})
    if not common_zones:
        failures.append({"code": "thermal_missing", "detail": "no thermal zone measured in all blocks"})

    # per-quadruple ABBA contrasts
    quad_size = len(expected)
    quadruples = []
    if len(rows) >= quad_size and len(rows) % quad_size == 0:
        for i in range(0, len(rows), quad_size):
            chunk = rows[i:i + quad_size]
            contrasts = {}
            for metric in METRICS:
                contrasts[metric] = contrast_for(chunk, metric)
            quadruples.append({"index": i // quad_size, "arms": [r["arm"] for r in chunk],
                               "contrasts": contrasts})

    overall = {}
    for metric in METRICS:
        overall[metric] = contrast_for(rows, metric)

    valid = len(failures) == 0
    return {
        "tool": "relay-power-20261229/analyze-abba.py",
        "mode": "offline-read-only",
        "session_label": meta.get("label"),
        "arm_label": meta.get("arm_label"),
        "clk_tck": opts.clk_tck,
        "charge_unit": opts.charge_unit,
        "charge_unit_scale_to_uAh": opts.charge_factor,
        "expect_sequence": expected,
        "arm_blocks": arm_seq,
        "block_labels": block_seq,
        "verdict": "valid" if valid else "invalid",
        "failures": failures,
        "warnings": warnings,
        "saving_claim_allowed": False,
        "service_state_changed_by_tools": False,
        "blocks": [r["summary"] for r in rows],
        "quadruples": quadruples,
        "overall_contrast": overall,
        "units": {
            "charge_derived_current_uA": "uA, = delta(charge_counter)*scale*3600/span; sign follows raw charge_counter",
            "sample_current_uA": "uA, mean of raw current_now samples (non-null only)",
            "charge_derived_power_uW": "uW, = mean_voltage_uV * charge_derived_current_uA / 1e6",
            "sample_power_uW": "uW, mean of voltage_now_uV * current_now_uA / 1e6 over paired samples",
            "ssccli_cpu_ms_per_s": "ms CPU per wall second across persistent ssccli PIDs",
            "udp_out_per_s": "host-wide UDP OutDatagrams per second from /proc/net/snmp",
        },
        "sign_convention_note": (
            "Raw kernel sign convention (current_now/charge_counter) is preserved; "
            "verify sign from the first on-device read-only snapshot before interpreting "
            "the direction of a contrast."
        ),
    }


def build_opts(args):
    class Opts:
        pass
    opts = Opts()
    opts.expect_sequence = args.expect_sequence
    opts.require_screen_off = not args.no_require_screen_off
    opts.screen_dpms = args.screen_dpms
    opts.screen_bl_power = args.screen_bl_power
    opts.screen_fb_blank = args.screen_fb_blank
    opts.max_thermal_delta_millic = args.max_thermal_delta_millic
    opts.max_current_missing_frac = args.max_current_missing_frac
    opts.charge_unit = args.charge_unit
    opts.charge_factor = CHARGE_FACTORS[args.charge_unit]
    opts.clk_tck = args.clk_tck
    opts.allow_charging = args.allow_charging
    opts.max_gap_s = args.max_gap_s
    opts.min_ssccli_cpu_ticks = args.min_ssccli_cpu_ticks
    opts.min_ssccli_ctx = args.min_ssccli_ctx
    opts.min_udp_out_datagrams = args.min_udp_out_datagrams
    opts.arm_spec = {
        "A": parse_arm_spec(args.arm_a),
        "B": parse_arm_spec(args.arm_b),
    }
    return opts


def print_human(report, out):
    out.write("verdict: %s\n" % report["verdict"])
    out.write("arm_blocks: %s\n" % ",".join(report["arm_blocks"]))
    for row in report["blocks"]:
        m = row["metrics"]
        out.write("block arm=%s ticks=%d dur=%.2fs charge_current=%s uA sample_current=%s uA "
                  "charge_power=%s uW sample_power=%s uW ssccli_cpu=%s ms/s ssccli_ctx=%s /s "
                  "udp_out=%s /s consumers=%r\n" % (
                      row["arm"], row["ticks"], row["duration_s"],
                      fmt(m["charge_derived_current_uA"]), fmt(m["sample_current_uA"]),
                      fmt(m["charge_derived_power_uW"]), fmt(m["sample_power_uW"]),
                      fmt(m["ssccli_cpu_ms_per_s"]), fmt(m["ssccli_ctx_per_s"]),
                      fmt(m["udp_out_per_s"]), row["consumers"]))
    for q in report["quadruples"]:
        out.write("quadruple %d (%s):\n" % (q["index"], ",".join(q["arms"])))
        for metric in ("charge_derived_current_uA", "charge_derived_power_uW",
                       "sample_current_uA", "sample_power_uW",
                       "ssccli_cpu_ms_per_s", "ssccli_ctx_per_s"):
            c = q["contrasts"].get(metric)
            if c is None:
                out.write("  %s: contrast=NA\n" % metric)
            else:
                out.write("  %s: A-B=%s (A=%s B=%s pairwise=%s drift=%s)\n" % (
                    metric, fmt(c["contrast_a_minus_b"]), fmt(c["a_mean"]), fmt(c["b_mean"]),
                    [round(p, 4) for p in c["pairwise_differences"]], fmt(c["drift_indicator"])))
    for f in report["failures"]:
        out.write("FAILURE %s: %s\n" % (f["code"], f["detail"]))
    for w in report["warnings"]:
        out.write("WARNING %s: %s\n" % (w["code"], w["detail"]))
    out.write("saving_claim_allowed: false\n")


def fmt(value):
    if value is None:
        return "NA"
    return ("%.4f" % value).rstrip("0").rstrip(".")


def main():
    ap = argparse.ArgumentParser(description="Offline ABBA analyzer for relay power snapshots")
    ap.add_argument("session", help="JSONL from collect-readonly.py or synthetic fixture")
    ap.add_argument("--out", default="-", help="JSON report path or - for stdout")
    ap.add_argument("--json-only", action="store_true", help="suppress human summary on stdout")
    ap.add_argument("--expect-sequence", default="A,B,B,A")
    ap.add_argument("--no-require-screen-off", action="store_true")
    ap.add_argument("--screen-dpms", default="Off")
    ap.add_argument("--screen-bl-power", type=int, default=4)
    ap.add_argument("--screen-fb-blank", type=int, default=4)
    ap.add_argument("--max-thermal-delta-millic", type=float, default=3000.0)
    ap.add_argument("--max-current-missing-frac", type=float, default=0.5)
    ap.add_argument("--charge-unit", choices=sorted(CHARGE_FACTORS), default="uAh")
    ap.add_argument("--clk-tck", type=int, default=100)
    ap.add_argument("--allow-charging", action="store_true")
    ap.add_argument("--max-gap-s", type=float, default=10.0)
    ap.add_argument("--min-ssccli-cpu-ticks", type=int, default=1)
    ap.add_argument("--min-ssccli-ctx", type=int, default=1)
    ap.add_argument("--min-udp-out-datagrams", type=int, default=1)
    ap.add_argument("--arm-a", default="relay=1,ssccli=5")
    ap.add_argument("--arm-b", default="relay=0,ssccli=0")
    args = ap.parse_args()

    try:
        meta, ticks = load_session(args.session)
        opts = build_opts(args)
        report = analyze(meta, ticks, opts)
    except InputError as exc:
        sys.stderr.write("input error: %s\n" % exc)
        return 3

    text = json.dumps(report, indent=2, sort_keys=True) + "\n"
    if args.out == "-":
        if args.json_only:
            sys.stdout.write(text)
        else:
            print_human(report, sys.stdout)
        sys.stdout.flush()
    else:
        with open(args.out, "w", encoding="utf-8") as fh:
            fh.write(text)
        if not args.json_only:
            print_human(report, sys.stdout)
    return 0 if report["verdict"] == "valid" else 2


if __name__ == "__main__":
    sys.exit(main())
