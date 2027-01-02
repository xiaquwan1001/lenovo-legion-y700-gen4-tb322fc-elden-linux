#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Authoritative offline scorer and report generator for dwc3 v20 WP3 hardware tests.

Reads harvested device logs (baseline.txt, watch.tsv, kprobe.log, dmesg-filtered.log,
dmesg-full.txt, optional recovery.txt) and evaluates every v20 WP3 acceptance gate:
  - V0:  v20 kernel identity, single boot_id, v20 driver/mux/role-switch path active
  - C1L: Long-edge (port0) device role (gpio29=out low, UDC configured)
  - C1S: Short-edge (port1) device role (gpio29=out high, UDC configured)
  - C2L: Long-edge (port0) host role (gpio29=out low, xHCI/USB device enumerated)
  - C2S: Short-edge (port1) host role (gpio29=out high, xHCI/USB device enumerated)
  - C3:  GPIO29 tracks active port without steady-state contradiction
  - C4L2S / C4S2L: Bidirectional clean sequential swaps (port -> detach -> other port)
  - C5a: Dual-partner overlap triggers usb_hs_mux_set_role() -> -EBUSY (-16)
  - C5b: Active owner session stays undisturbed during dual-partner overlap
  - C5c: No automatic live handover when owner detaches; waiting peer takes over only
         after independent detach and reattach
  - C6:  Zero panic/Oops/BUG, zero non-display WARNINGs, zero usb-hs-mux/dwc3 errors
  - C7:  Production slot recovery (when recovery.txt is supplied)
"""

from __future__ import annotations

import argparse
from collections import Counter
import json
from pathlib import Path
import re
import sys
from typing import Any


REINIT_PROBES = {
    "dwc3_gadget_exit",
    "dwc3_gadget_init",
    "dwc3_host_exit",
    "dwc3_host_init",
    "dwc3_set_prtcap",
    "dwc3_core_soft_reset",
}

EBUSY_RET_RE = re.compile(
    r"usb_hs_mux_set_role_ret:.*?\bret=(-16|0xfffffff0|0xfffffffffffffff0|4294967280)\b"
)
RET_VAL_RE = re.compile(r"\bret=(-?\d+|0x[0-9a-fA-F]+)\b")
KPROBE_LINE_RE = re.compile(
    r"^\s*\S+\s+\[\d+\]\s+\S+\s+(\d+\.\d+):\s+(\w+):\s*(.*)$"
)
DMESG_UP_RE = re.compile(r"^\[\s*(\d+\.\d+)\]\s*(.*)$")
CUR_ROLE_RE = re.compile(r"\[(\w+)\]")


def read_lines(path: Path) -> list[str]:
    if not path.is_file():
        return []
    return path.read_text(encoding="utf-8", errors="replace").splitlines()


def cur_role(raw: str) -> str:
    m = CUR_ROLE_RE.search(raw or "")
    return m.group(1) if m else "unknown"


def parse_ret(text: str) -> int | None:
    m = RET_VAL_RE.search(text)
    if not m:
        return None
    tok = m.group(1)
    if tok.startswith("0x") or tok.startswith("0X"):
        v = int(tok, 16)
        if v >= 0x80000000 and len(tok) <= 10:
            v -= 0x100000000
        elif v >= (1 << 63):
            v -= 1 << 64
        return v
    return int(tok)


def parse_baseline(lines: list[str]) -> dict[str, Any]:
    info: dict[str, Any] = {
        "uts": "",
        "expected_uts": "",
        "boot_id": "",
        "mux_chips": [],
        "switches": {},
        "symbols": set(),
    }
    for ln in lines:
        if ln.startswith("uts="):
            info["uts"] = ln.split("=", 1)[1].strip()
        elif ln.startswith("expected_uts="):
            info["expected_uts"] = ln.split("=", 1)[1].strip()
        elif ln.startswith("boot_id="):
            info["boot_id"] = ln.split("=", 1)[1].strip()
        elif ln.startswith("mux_chip="):
            info["mux_chips"].append(ln.split("=", 1)[1].strip())
        elif ln.startswith("switch="):
            m = re.match(r"switch=(\S+)\s+waiting_for_supplier=(\S+)\s+role=(\S+)", ln)
            if m:
                info["switches"][m.group(1)] = {
                    "waiting_for_supplier": m.group(2),
                    "role": m.group(3),
                }
        elif ln.startswith("symbol="):
            info["symbols"].add(ln.split("=", 1)[1].strip())
    return info


def parse_watch(lines: list[str]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for ln in lines:
        if not ln.strip() or ln.startswith("#"):
            continue
        f = ln.split("\t")
        if len(f) < 19:
            continue
        try:
            ts = int(f[0])
            up = float(f[1])
        except ValueError:
            continue
        rows.append(
            {
                "ts": ts,
                "uptime": up,
                "iso": f[2],
                "gpio": f[3].strip(),
                "p0_role_raw": f[4].strip(),
                "p0_role": cur_role(f[4]),
                "p0_power": f[5].strip(),
                "p0_orient": f[6].strip(),
                "p0_partner": f[7].strip() == "1",
                "p1_role_raw": f[8].strip(),
                "p1_role": cur_role(f[8]),
                "p1_power": f[9].strip(),
                "p1_orient": f[10].strip(),
                "p1_partner": f[11].strip() == "1",
                "udc_state": f[12].strip(),
                "udc_fn": f[13].strip(),
                "udc_speed": f[14].strip(),
                "ctrl_role": f[15].strip(),
                "usb_devices": f[16].strip(),
                "switches": f[17].strip(),
                "boot_id": f[18].strip(),
            }
        )
    return rows


def parse_kprobes(lines: list[str]) -> list[dict[str, Any]]:
    events: list[dict[str, Any]] = []
    for ln in lines:
        m = KPROBE_LINE_RE.match(ln)
        if not m:
            continue
        up = float(m.group(1))
        name = m.group(2)
        rest = m.group(3)
        ev: dict[str, Any] = {"uptime": up, "name": name, "rest": rest}
        if name.endswith("_ret"):
            ev["ret"] = parse_ret(rest)
        events.append(ev)
    return events


def parse_dmesg(full_lines: list[str], filt_lines: list[str]) -> dict[str, Any]:
    src = full_lines if full_lines else filt_lines
    usb_enums: list[tuple[float, str]] = []
    panics: list[str] = []
    vblank_warns = 0
    other_warns: list[str] = []
    usb_errors: list[str] = []
    ep3in_benign = 0

    for i, ln in enumerate(src):
        m = DMESG_UP_RE.match(ln)
        up = float(m.group(1)) if m else -1.0
        body = m.group(2) if m else ln

        if re.search(r"new (SuperSpeed|high-speed|full-speed|low-speed).*USB device", body):
            usb_enums.append((up, body.strip()))

        if re.search(r"\b(Kernel panic|Unable to handle|lockdep)\b|\b(Oops|BUG|Internal error|KASAN):", body):
            panics.append(ln.strip())

        if "WARNING:" in body:
            window = " ".join(src[i : min(len(src), i + 4)])
            if re.search(r"drm_crtc_wait_one_vblank|drm_vblank\.c|clk_core_", window):
                vblank_warns += 1
            else:
                other_warns.append(ln.strip())

        if re.search(r"request .* was not queued to ep3in", body):
            ep3in_benign += 1
        elif re.search(r"\b(usb-hs-mux|dwc3)\b.*\b(error|failed|timeout|probe failed)\b", body, re.IGNORECASE):
            if "deferred" not in body.lower():
                usb_errors.append(ln.strip())

    return {
        "source_lines": len(src),
        "usb_enums": usb_enums,
        "panics": panics,
        "vblank_warns": vblank_warns,
        "other_warns": other_warns,
        "usb_errors": usb_errors,
        "ep3in_benign": ep3in_benign,
    }


def parse_recovery(lines: list[str]) -> dict[str, Any]:
    info: dict[str, Any] = {
        "present": bool(lines),
        "uts": "",
        "boot_id": "",
        "slot": "",
        "pstore_count": None,
    }
    for ln in lines:
        if ln.startswith("uts="):
            info["uts"] = ln.split("=", 1)[1].strip()
        elif ln.startswith("boot_id="):
            info["boot_id"] = ln.split("=", 1)[1].strip()
        elif "Current slot:" in ln or "Active slot:" in ln:
            info["slot"] = ln.split(":", 1)[1].strip()
        elif "androidboot.slot_suffix=" in ln and not info["slot"]:
            m = re.search(r"androidboot\.slot_suffix=(\S+)", ln)
            if m:
                info["slot"] = m.group(1)
        elif ln.startswith("pstore_count=") or ln.startswith("pstore="):
            val = ln.split("=", 1)[1].strip()
            if val.isdigit():
                info["pstore_count"] = int(val)
    return info


def host_corroborated(row: dict[str, Any], usb_enums: list[tuple[float, str]]) -> bool:
    if row["usb_devices"] not in ("", "none", "na"):
        return True
    up = row["uptime"]
    return any(abs(eup - up) <= 8.0 for eup, _ in usb_enums if eup >= 0)


def active_single_port(row: dict[str, Any], usb_enums: list[tuple[float, str]]) -> tuple[str | None, str | None]:
    """Return (port, role) if row represents a confirmed active single-port session."""
    if row["p0_partner"] and not row["p1_partner"]:
        if row["p0_role"] == "device" and row["gpio"] == "out low" and row["udc_state"] == "configured":
            return ("port0", "device")
        if row["p0_role"] == "host" and row["gpio"] == "out low" and host_corroborated(row, usb_enums):
            return ("port0", "host")
    elif row["p1_partner"] and not row["p0_partner"]:
        if row["p1_role"] == "device" and row["gpio"] == "out high" and row["udc_state"] == "configured":
            return ("port1", "device")
        if row["p1_role"] == "host" and row["gpio"] == "out high" and host_corroborated(row, usb_enums):
            return ("port1", "host")
    return (None, None)


def evaluate(
    log_dir: Path,
    expected_uts: str = "",
    recovery_path: Path | None = None,
) -> dict[str, Any]:
    baseline = parse_baseline(read_lines(log_dir / "baseline.txt"))
    watch = parse_watch(read_lines(log_dir / "watch.tsv"))
    kprobes = parse_kprobes(read_lines(log_dir / "kprobe.log"))
    dmesg = parse_dmesg(
        read_lines(log_dir / "dmesg-full.txt"),
        read_lines(log_dir / "dmesg-filtered.log"),
    )
    recovery = parse_recovery(read_lines(recovery_path)) if recovery_path else parse_recovery([])

    checks: dict[str, dict[str, Any]] = {}

    def set_check(key: str, status: str, detail: str, evidence: Any = None) -> None:
        checks[key] = {"status": status, "detail": detail, "evidence": evidence}

    # --- V0: Identity, single boot_id, v20 path active ---
    uts = baseline["uts"]
    watch_boots = sorted({r["boot_id"] for r in watch if r["boot_id"]})
    v0_errs: list[str] = []
    if not uts:
        v0_errs.append("missing baseline uts")
    elif expected_uts and uts != expected_uts:
        v0_errs.append(f"uts={uts!r} != expected {expected_uts!r}")
    elif not expected_uts and "v20" not in uts:
        v0_errs.append(f"uts={uts!r} does not look like a v20 candidate kernel")

    if not watch:
        v0_errs.append("watch.tsv has 0 valid rows")
    elif len(watch_boots) != 1:
        v0_errs.append(f"expected 1 boot_id across window, got {len(watch_boots)}: {watch_boots}")
    elif baseline["boot_id"] and watch_boots[0] != baseline["boot_id"]:
        v0_errs.append(f"baseline boot_id {baseline['boot_id']} != watch boot_id {watch_boots[0]}")

    req_switches = [
        "a600000.usb-role-switch",
        "usb-hs-mux-port0-role-switch",
        "usb-hs-mux-port1-role-switch",
    ]
    for sw in req_switches:
        sw_info = baseline["switches"].get(sw)
        if not sw_info:
            v0_errs.append(f"missing usb_role switch {sw}")
        elif sw_info["waiting_for_supplier"] != "0":
            v0_errs.append(f"{sw} waiting_for_supplier={sw_info['waiting_for_supplier']}")
    if not baseline["mux_chips"]:
        v0_errs.append("no /sys/class/mux/* chip recorded in baseline")
    if baseline["symbols"] and "usb_role_switch_register_group" not in baseline["symbols"]:
        v0_errs.append("v20 symbol usb_role_switch_register_group missing in kallsyms")

    if v0_errs:
        set_check("V0_identity", "FAIL", "; ".join(v0_errs), {"uts": uts, "boot_ids": watch_boots})
    else:
        set_check(
            "V0_identity",
            "PASS",
            f"uts={uts}, single boot_id={watch_boots[0]}, 3 usb_role switches ready, mux={baseline['mux_chips']}",
            {"uts": uts, "boot_id": watch_boots[0], "rows": len(watch)},
        )

    # --- C1/C2: 4-cell single-port matrix ---
    c1l_rows = [
        r for r in watch
        if r["p0_partner"] and not r["p1_partner"]
        and r["p0_role"] == "device" and r["gpio"] == "out low"
        and r["udc_state"] == "configured"
    ]
    c1s_rows = [
        r for r in watch
        if r["p1_partner"] and not r["p0_partner"]
        and r["p1_role"] == "device" and r["gpio"] == "out high"
        and r["udc_state"] == "configured"
    ]
    c2l_rows = [
        r for r in watch
        if r["p0_partner"] and not r["p1_partner"]
        and r["p0_role"] == "host" and r["gpio"] == "out low"
        and host_corroborated(r, dmesg["usb_enums"])
    ]
    c2s_rows = [
        r for r in watch
        if r["p1_partner"] and not r["p0_partner"]
        and r["p1_role"] == "host" and r["gpio"] == "out high"
        and host_corroborated(r, dmesg["usb_enums"])
    ]

    for key, label, matched in [
        ("C1L_long_device", "port0 device (gpio29=out low, UDC configured)", c1l_rows),
        ("C1S_short_device", "port1 device (gpio29=out high, UDC configured)", c1s_rows),
        ("C2L_long_host", "port0 host (gpio29=out low, USB enumerated)", c2l_rows),
        ("C2S_short_host", "port1 host (gpio29=out high, USB enumerated)", c2s_rows),
    ]:
        if matched:
            first = matched[0]
            speeds = sorted({r["udc_speed"] for r in matched if r["udc_speed"] not in ("na", "UNKNOWN", "")})
            devs = sorted({r["usb_devices"] for r in matched if r["usb_devices"] not in ("none", "na", "")})
            set_check(
                key,
                "PASS",
                f"{label}: {len(matched)} samples (first up={first['uptime']:.2f}s, speeds={speeds or '-'}, devs={devs or '-'})",
                {"count": len(matched), "first_uptime": first["uptime"], "speeds": speeds, "devices": devs},
            )
        else:
            set_check(key, "MISSING", f"No confirmed sample for {label}")

    # --- C3: GPIO29 tracking ---
    gpios = [r["gpio"] for r in watch if r["gpio"] in ("out low", "out high")]
    gpio_seq = []
    for r in watch:
        if r["gpio"] in ("out low", "out high") and (not gpio_seq or gpio_seq[-1][1] != r["gpio"]):
            gpio_seq.append((r["uptime"], r["gpio"]))

    # Steady-state contradiction check: if a single port has been exclusively attached for >1.5s
    # and has active data_role, gpio29 must match that port (low for port0, high for port1).
    # Exception: if that single port was JUST blocked by an overlap and never detached yet,
    # it must NOT flip GPIO29 (that's expected no-live-handover!). So track blocked state.
    contradictions = []
    blocked_port: str | None = None
    last_owner: str | None = None
    single_since: tuple[str, float] | None = None

    for r in watch:
        if r["p0_partner"] and r["p1_partner"]:
            if last_owner == "port0":
                blocked_port = "port1"
            elif last_owner == "port1":
                blocked_port = "port0"
            single_since = None
            continue
        if not r["p0_partner"] and not r["p1_partner"]:
            blocked_port = None
            last_owner = None
            single_since = None
            continue

        cur_p = "port0" if r["p0_partner"] else "port1"
        if cur_p == blocked_port:
            # Waiting blocked peer after owner unplugged: staying at old GPIO29 is REQUIRED!
            single_since = None
            continue
        if single_since is None or single_since[0] != cur_p:
            single_since = (cur_p, r["uptime"])
        expected_gp = "out low" if cur_p == "port0" else "out high"
        cur_r = r["p0_role"] if cur_p == "port0" else r["p1_role"]
        if cur_r in ("device", "host"):
            if r["gpio"] == expected_gp:
                last_owner = cur_p
            elif r["uptime"] - single_since[1] > 1.5:
                contradictions.append((r["uptime"], cur_p, r["gpio"], expected_gp))

    if "out low" in gpios and "out high" in gpios and not contradictions:
        set_check(
            "C3_gpio29_tracking",
            "PASS",
            f"GPIO29 toggled {max(0, len(gpio_seq) - 1)} times across out low/out high with 0 steady-state contradictions",
            {"transitions": len(gpio_seq), "sequence": gpio_seq[:20]},
        )
    elif contradictions:
        set_check(
            "C3_gpio29_tracking",
            "FAIL",
            f"{len(contradictions)} steady-state GPIO29 mismatch(es), first={contradictions[0]}",
            {"contradictions": contradictions[:5]},
        )
    else:
        set_check(
            "C3_gpio29_tracking",
            "MISSING",
            f"Need both 'out low' and 'out high' GPIO29 observations; saw {sorted(set(gpios))}",
            {"seen": sorted(set(gpios))},
        )

    # --- C4: Bidirectional clean sequential swaps (port -> detach -> other port) ---
    l2s_swaps: list[tuple[float, float]] = []
    s2l_swaps: list[tuple[float, float]] = []
    last_port: str | None = None
    last_port_up = 0.0
    detached = False

    for r in watch:
        if not r["p0_partner"] and not r["p1_partner"]:
            if last_port is not None:
                detached = True
            continue
        p, _role = active_single_port(r, dmesg["usb_enums"])
        if p is None:
            continue
        if detached and last_port is not None and p != last_port:
            if last_port == "port0" and p == "port1":
                l2s_swaps.append((last_port_up, r["uptime"]))
            elif last_port == "port1" and p == "port0":
                s2l_swaps.append((last_port_up, r["uptime"]))
        last_port = p
        last_port_up = r["uptime"]
        detached = False

    set_check(
        "C4_swap_long_to_short",
        "PASS" if l2s_swaps else "MISSING",
        f"{len(l2s_swaps)} clean port0 -> detach -> port1 swap(s)"
        if l2s_swaps
        else "No clean sequential swap port0 -> detach -> port1 observed",
        {"swaps": l2s_swaps},
    )
    set_check(
        "C4_swap_short_to_long",
        "PASS" if s2l_swaps else "MISSING",
        f"{len(s2l_swaps)} clean port1 -> detach -> port0 swap(s)"
        if s2l_swaps
        else "No clean sequential swap port1 -> detach -> port0 observed",
        {"swaps": s2l_swaps},
    )

    # --- C5: Dual-partner overlap -EBUSY, active undisturbed, no live handover ---
    ebusy_events = [
        ev for ev in kprobes
        if ev["name"] == "usb_hs_mux_set_role_ret" and ev.get("ret") == -16
    ]

    # Segment dual-partner overlap windows
    overlap_windows: list[dict[str, Any]] = []
    in_ov = False
    ov_start_idx = -1
    for idx, r in enumerate(watch):
        both = r["p0_partner"] and r["p1_partner"]
        if both and not in_ov:
            in_ov = True
            ov_start_idx = idx
        elif not both and in_ov:
            overlap_windows.append({"start_idx": ov_start_idx, "end_idx": idx - 1})
            in_ov = False
    if in_ov:
        overlap_windows.append({"start_idx": ov_start_idx, "end_idx": len(watch) - 1})

    # Inspect each overlap window
    undisturbed_windows = 0
    disturbed_details: list[str] = []
    no_handover_verified = False
    live_handover_violation: list[str] = []
    reattach_takeover_verified = False

    for w in overlap_windows:
        si, ei = w["start_idx"], w["end_idx"]
        t_start, t_end = watch[si]["uptime"], watch[ei]["uptime"]

        # Identify pre-overlap active owner (look back up to 10 samples)
        owner = None
        owner_gp = None
        owner_role = None
        for b in range(si - 1, max(-1, si - 12), -1):
            p, rl = active_single_port(watch[b], dmesg["usb_enums"])
            if p is not None:
                owner = p
                owner_gp = "out low" if p == "port0" else "out high"
                owner_role = rl
                break

        w["owner"] = owner
        w["t_start"] = t_start
        w["t_end"] = t_end

        if owner is not None:
            flipped = [
                watch[k]["uptime"]
                for k in range(si, ei + 1)
                if watch[k]["gpio"] != owner_gp
            ]
            udc_lost = (
                [
                    watch[k]["uptime"]
                    for k in range(si, ei + 1)
                    if watch[k]["udc_state"] != "configured"
                ]
                if owner_role == "device"
                else []
            )
            if not flipped and not udc_lost:
                undisturbed_windows += 1
            else:
                disturbed_details.append(
                    f"overlap up={t_start:.2f}-{t_end:.2f}s owner={owner}: "
                    f"gpio_flips={len(flipped)}, udc_lost={len(udc_lost)}"
                )

            # Check what happened right after overlap ended:
            # Did owner unplug while the blocked peer remained plugged?
            peer = "port1" if owner == "port0" else "port0"
            peer_gp = "out high" if peer == "port1" else "out low"
            if ei + 1 < len(watch):
                nxt = watch[ei + 1]
                peer_only = (
                    (nxt["p1_partner"] and not nxt["p0_partner"])
                    if peer == "port1"
                    else (nxt["p0_partner"] and not nxt["p1_partner"])
                )
                if peer_only:
                    # Scan until peer detaches (both=0) or owner returns
                    k = ei + 1
                    stayed_blocked = True
                    while k < len(watch):
                        rk = watch[k]
                        still_peer_only = (
                            (rk["p1_partner"] and not rk["p0_partner"])
                            if peer == "port1"
                            else (rk["p0_partner"] and not rk["p1_partner"])
                        )
                        if not still_peer_only:
                            break
                        if rk["gpio"] == peer_gp:
                            stayed_blocked = False
                            live_handover_violation.append(
                                f"after overlap up={t_end:.2f}s, {peer} took over gpio29={peer_gp} at up={rk['uptime']:.2f}s without detaching"
                            )
                            break
                        k += 1
                    if stayed_blocked:
                        no_handover_verified = True
                        # Now check if peer detached (both=0) and then reattached & took over!
                        saw_clean_detach = False
                        for m in range(k, min(len(watch), k + 240)):
                            rm = watch[m]
                            if not rm["p0_partner"] and not rm["p1_partner"]:
                                saw_clean_detach = True
                                continue
                            if saw_clean_detach:
                                mp, _mrl = active_single_port(rm, dmesg["usb_enums"])
                                if mp == peer:
                                    reattach_takeover_verified = True
                                    break

    # C5a: overlap + -EBUSY (-16)
    if overlap_windows and ebusy_events:
        set_check(
            "C5a_overlap_ebusy",
            "PASS",
            f"{len(overlap_windows)} dual-partner overlap window(s) and {len(ebusy_events)} usb_hs_mux_set_role() -> -EBUSY (-16) return(s)",
            {
                "overlap_windows": len(overlap_windows),
                "ebusy_count": len(ebusy_events),
                "first_ebusy_uptime": ebusy_events[0]["uptime"],
            },
        )
    elif overlap_windows and not ebusy_events:
        set_check(
            "C5a_overlap_ebusy",
            "FAIL",
            f"Saw {len(overlap_windows)} dual-partner overlap window(s) but 0 -EBUSY (-16) returns in kprobe.log",
            {"overlap_windows": len(overlap_windows), "ebusy_count": 0},
        )
    else:
        set_check(
            "C5a_overlap_ebusy",
            "MISSING",
            f"Dual-partner overlap not yet tested (overlap_windows={len(overlap_windows)}, ebusy_count={len(ebusy_events)})",
        )

    # C5b: active owner undisturbed during overlap
    if disturbed_details:
        set_check(
            "C5b_overlap_undisturbed",
            "FAIL",
            "; ".join(disturbed_details),
            {"disturbed": disturbed_details},
        )
    elif undisturbed_windows > 0:
        set_check(
            "C5b_overlap_undisturbed",
            "PASS",
            f"Active owner session stayed undisturbed across {undisturbed_windows} overlap window(s)",
            {"undisturbed_windows": undisturbed_windows},
        )
    else:
        set_check(
            "C5b_overlap_undisturbed",
            "MISSING",
            "No overlap window with an identifiable pre-overlap active owner observed",
        )

    # C5c: no automatic live handover + independent detach/reattach takeover
    if live_handover_violation:
        set_check(
            "C5c_no_live_handover",
            "FAIL",
            "; ".join(live_handover_violation),
            {"violations": live_handover_violation},
        )
    elif no_handover_verified and reattach_takeover_verified:
        set_check(
            "C5c_no_live_handover",
            "PASS",
            "Waiting peer did not auto-takeover on owner unplug, and cleanly took over after independent detach + reattach",
        )
    elif no_handover_verified:
        set_check(
            "C5c_no_live_handover",
            "MISSING",
            "Verified waiting peer did not auto-takeover on owner unplug, but did not yet observe peer detach + reattach takeover afterwards",
        )
    else:
        set_check(
            "C5c_no_live_handover",
            "MISSING",
            "Did not observe owner unplugging while blocked peer remained attached (to test no-live-handover + independent reattach)",
        )

    # --- C6: Kernel stability ---
    c6_errs = []
    if dmesg["panics"]:
        c6_errs.append(f"{len(dmesg['panics'])} panic/Oops/BUG line(s)")
    if dmesg["other_warns"]:
        c6_errs.append(f"{len(dmesg['other_warns'])} non-display WARNING(s)")
    if dmesg["usb_errors"]:
        c6_errs.append(f"{len(dmesg['usb_errors'])} usb-hs-mux/dwc3 error line(s)")

    if c6_errs:
        set_check(
            "C6_stability",
            "FAIL",
            "; ".join(c6_errs),
            {
                "panics": dmesg["panics"][:5],
                "other_warns": dmesg["other_warns"][:5],
                "usb_errors": dmesg["usb_errors"][:5],
                "vblank_warns": dmesg["vblank_warns"],
            },
        )
    else:
        set_check(
            "C6_stability",
            "PASS",
            f"0 panic/Oops/BUG, 0 non-display WARNING, 0 usb-hs-mux/dwc3 errors "
            f"(expected display vblank WARNs={dmesg['vblank_warns']}, benign ep3in={dmesg['ep3in_benign']})",
            {
                "vblank_warns": dmesg["vblank_warns"],
                "ep3in_benign": dmesg["ep3in_benign"],
                "dmesg_lines": dmesg["source_lines"],
            },
        )

    # --- C7: Production slot recovery (optional when recovery.txt provided) ---
    if recovery["present"]:
        rec_errs = []
        if not recovery["uts"]:
            rec_errs.append("missing recovery uts")
        elif uts and recovery["uts"] == uts:
            rec_errs.append(f"still running test kernel {uts}")
        if not recovery["boot_id"]:
            rec_errs.append("missing recovery boot_id")
        elif watch_boots and recovery["boot_id"] == watch_boots[0]:
            rec_errs.append("recovery boot_id equals test boot_id (did not reboot)")
        if recovery["slot"] and "_b" not in recovery["slot"] and recovery["slot"] != "b":
            rec_errs.append(f"unexpected active slot {recovery['slot']!r}")
        if recovery["pstore_count"] not in (None, 0):
            rec_errs.append(f"pstore non-empty ({recovery['pstore_count']} files)")

        if rec_errs:
            set_check("C7_production_recovery", "FAIL", "; ".join(rec_errs), recovery)
        else:
            set_check(
                "C7_production_recovery",
                "PASS",
                f"Recovered to {recovery['uts']} (boot_id={recovery['boot_id']}, slot={recovery['slot'] or '_b'}, pstore={recovery['pstore_count']})",
                recovery,
            )
    else:
        set_check(
            "C7_production_recovery",
            "SKIPPED",
            "recovery.txt not provided (run `dwc3-v20-hwtest.sh collect` after rebooting to production)",
        )

    # Kprobe diagnostics (informational summary)
    kp_counts = Counter(ev["name"] for ev in kprobes)
    kp_groups: list[dict[str, Any]] = []
    for ev in kprobes:
        if not kp_groups or ev["uptime"] - kp_groups[-1]["end"] > 1.0:
            kp_groups.append({"start": ev["uptime"], "end": ev["uptime"], "events": []})
        kp_groups[-1]["end"] = ev["uptime"]
        kp_groups[-1]["events"].append(ev)

    mux_only_groups = sum(
        1
        for g in kp_groups
        if not ({e["name"] for e in g["events"]} & REINIT_PROBES)
        and ("usb_hs_mux_set_role" in {e["name"] for e in g["events"]})
    )

    # Overall verdict
    required_keys = [
        "V0_identity",
        "C1L_long_device",
        "C1S_short_device",
        "C2L_long_host",
        "C2S_short_host",
        "C3_gpio29_tracking",
        "C4_swap_long_to_short",
        "C4_swap_short_to_long",
        "C5a_overlap_ebusy",
        "C5b_overlap_undisturbed",
        "C5c_no_live_handover",
        "C6_stability",
    ]
    if recovery["present"]:
        required_keys.append("C7_production_recovery")

    statuses = [checks[k]["status"] for k in required_keys]
    if "FAIL" in statuses:
        overall = "FAIL"
    elif "MISSING" in statuses:
        overall = "INCOMPLETE"
    else:
        overall = "PASS"

    missing_keys = [k for k in required_keys if checks[k]["status"] == "MISSING"]
    failed_keys = [k for k in required_keys if checks[k]["status"] == "FAIL"]

    return {
        "overall": overall,
        "required_passed": sum(1 for s in statuses if s == "PASS"),
        "required_total": len(required_keys),
        "failed_checks": failed_keys,
        "missing_checks": missing_keys,
        "checks": checks,
        "kprobe_summary": {
            "total_events": len(kprobes),
            "groups": len(kp_groups),
            "mux_only_groups": mux_only_groups,
            "counts": dict(kp_counts),
        },
        "watch_summary": {
            "rows": len(watch),
            "duration_s": round(watch[-1]["uptime"] - watch[0]["uptime"], 2) if len(watch) >= 2 else 0.0,
            "usb_enum_lines": len(dmesg["usb_enums"]),
        },
    }


def render_report(verdict: dict[str, Any]) -> str:
    lines = [
        f"# dwc3 v20 WP3 Hardware Test Report — **{verdict['overall']}** "
        f"({verdict['required_passed']}/{verdict['required_total']})",
        "",
        "## Acceptance Matrix",
        "",
        "| Check | Verdict | Detail |",
        "|---|---|---|",
    ]
    for key, info in verdict["checks"].items():
        badge = {"PASS": "PASS", "FAIL": "FAIL", "MISSING": "MISSING", "SKIPPED": "SKIPPED"}.get(
            info["status"], info["status"]
        )
        detail = info["detail"].replace("|", "\\|")
        lines.append(f"| `{key}` | **{badge}** | {detail} |")

    ws = verdict["watch_summary"]
    ks = verdict["kprobe_summary"]
    lines.extend(
        [
            "",
            "## Telemetry Summary",
            "",
            f"- `watch.tsv`: {ws['rows']} rows ({ws['duration_s']} s span)",
            f"- `dmesg` USB device enumeration lines: {ws['usb_enum_lines']}",
            f"- `kprobe.log`: {ks['total_events']} events in {ks['groups']} burst group(s) "
            f"({ks['mux_only_groups']} mux-only / non-reinit group(s))",
        ]
    )
    if ks["counts"]:
        lines.append("- Key probe counts: " + ", ".join(
            f"`{k}`={v}" for k, v in sorted(ks["counts"].items())
        ))

    if verdict["missing_checks"]:
        lines.extend(
            [
                "",
                "## Remaining Actions Needed",
                "",
                "The following checks are still MISSING (re-run or continue plugging/unplugging):",
            ]
        )
        for k in verdict["missing_checks"]:
            lines.append(f"- `{k}`: {verdict['checks'][k]['detail']}")

    if verdict["failed_checks"]:
        lines.extend(
            [
                "",
                "## Failures",
                "",
            ]
        )
        for k in verdict["failed_checks"]:
            lines.append(f"- `{k}`: {verdict['checks'][k]['detail']}")

    lines.append("")
    return "\n".join(lines)


def render_cover_snippet(verdict: dict[str, Any]) -> str:
    if verdict["overall"] != "PASS":
        reasons = verdict["failed_checks"] + verdict["missing_checks"]
        return (
            "BLOCKED: WP3 hardware verification is "
            f"{verdict['overall']} ({verdict['required_passed']}/{verdict['required_total']}).\n"
            f"Do NOT replace @@V20_HWTEST_PENDING@@ yet.\n"
            f"Unmet checks: {', '.join(reasons)}\n"
        )
    eb = verdict["checks"]["C5a_overlap_ebusy"].get("evidence", {})
    eb_cnt = eb.get("ebusy_count", 1) if isinstance(eb, dict) else 1
    return (
        "Tested on Lenovo Legion Y700 Gen4 (SM8750, dual Type-C receptacles\n"
        "sharing the DWC3 HS pair via TLMM GPIO 29): verified device and host\n"
        "enumeration on both connectors with GPIO 29 following the active port,\n"
        "bidirectional sequential port swaps after clean detach, and dual-partner\n"
        f"overlap rejection (-EBUSY observed {eb_cnt} time(s) via kretprobe)\n"
        "without disturbing the active session or performing live handover until\n"
        "the blocked peer detached and reattached independently.\n"
    )


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("log_dir", type=Path, help="Directory containing baseline.txt, watch.tsv, kprobe.log, dmesg-*.txt")
    ap.add_argument("--expected-uts", default="", help="Require exact kernel UTS match")
    ap.add_argument("--recovery", type=Path, default=None, help="Optional post-reboot production recovery.txt")
    ap.add_argument("--json-out", type=Path, default=None, help="Write structured verdict JSON here")
    ap.add_argument("--report-out", type=Path, default=None, help="Write Markdown report here")
    ap.add_argument("--cover-out", type=Path, default=None, help="Write cover-letter testing snippet here")
    args = ap.parse_args()

    verdict = evaluate(args.log_dir, expected_uts=args.expected_uts, recovery_path=args.recovery)
    report = render_report(verdict)
    snippet = render_cover_snippet(verdict)

    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(json.dumps(verdict, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if args.report_out:
        args.report_out.parent.mkdir(parents=True, exist_ok=True)
        args.report_out.write_text(report, encoding="utf-8")
    if args.cover_out:
        args.cover_out.parent.mkdir(parents=True, exist_ok=True)
        args.cover_out.write_text(snippet, encoding="utf-8")

    print(report)
    if verdict["overall"] == "PASS":
        return 0
    if verdict["overall"] == "INCOMPLETE":
        return 2
    return 1


if __name__ == "__main__":
    sys.exit(main())
