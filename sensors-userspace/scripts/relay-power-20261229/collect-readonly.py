#!/usr/bin/env python3
"""Read-only snapshot collector for ssc-udp-relay power attribution.

Design constraints (2026-12-29):
  * STRICTLY READ-ONLY. It only reads /proc and /sys (or a fixture root passed
    with --root) and writes its own JSONL output stream. It never starts,
    stops, restarts or reconfigures any service, never writes to /sys, and
    never talks to devices or the network.
  * --arm is a *label only* recorded in the output; it never changes state.
    Pairing/stopping of the relay is an operator action outside this tool.
  * Missing files are recorded explicitly under tick["errors"]; nothing is
    imputed.

Output: JSONL, first line type=meta, then type=tick every --interval seconds,
last line type=end (also on SIGINT).  See reports/relay-power-20261229.md.
"""
import argparse
import glob
import json
import os
import signal
import sys
import time

UDP_PORT = 52012
SENSOR_CLIENTS = (
    "iio-sensor-proxy",
    "waydroid-sensord",
    "waydroid-sensord-udp",
    "hexagonrpcd-adsp-sensorspd",
)


def _root_path(root, path):
    return os.path.join(root, path.lstrip("/"))


def read_text(root, path, errors, required=True):
    try:
        with open(_root_path(root, path), "r", encoding="utf-8", errors="replace") as fh:
            return fh.read().strip()
    except OSError as exc:
        if required:
            errors.append("%s: %s" % (path, type(exc).__name__))
        return None


def to_int(value):
    if isinstance(value, bool):
        return int(value)
    if isinstance(value, int):
        return value
    if isinstance(value, float):
        return int(value)
    if isinstance(value, str):
        text = value.strip()
        try:
            return int(text)
        except ValueError:
            try:
                return int(float(text))
            except ValueError:
                return None
    return None


def parse_stat(pid, raw):
    """Return (ppid, utime, stime, state) from /proc/<pid>/stat."""
    if not raw:
        return None
    end = raw.rfind(")")
    if end < 0:
        return None
    rest = raw[end + 2:].split()
    # rest[0] = state (field 3), rest[1] = ppid (field 4),
    # rest[11] = utime (field 14), rest[12] = stime (field 15)
    if len(rest) < 13:
        return None
    return {
        "state": rest[0],
        "ppid": to_int(rest[1]),
        "utime": to_int(rest[11]),
        "stime": to_int(rest[12]),
    }


def parse_vol_ctx(root, pid, errors):
    text = read_text(root, "/proc/%s/status" % pid, errors, required=False)
    if not text:
        return None
    for line in text.splitlines():
        if line.startswith("voluntary_ctxt_switches:"):
            return to_int(line.split(":", 1)[1])
    return None


def scan_procs(root, errors, self_pid):
    procs = {
        "relay": [],
        "ssccli": [],
        "sensor_clients": [],
        "counts": {},
    }
    counts = {
        "relay": 0,
        "ssccli": 0,
        "iio-sensor-proxy": 0,
        "waydroid-sensord": 0,
        "hexagonrpcd-adsp-sensorspd": 0,
    }
    proc_root = _root_path(root, "/proc")
    try:
        names = sorted(os.listdir(proc_root))
    except OSError as exc:
        errors.append("/proc: %s" % type(exc).__name__)
        names = []
    for name in names:
        if not name.isdigit():
            continue
        pid = int(name)
        comm = read_text(root, "/proc/%s/comm" % name, errors, required=False)
        cmdline_raw = read_text(root, "/proc/%s/cmdline" % name, errors, required=False)
        if comm is None and cmdline_raw is None:
            continue
        cmdline = [part for part in (cmdline_raw or "").split("\0") if part]
        cmd_str = " ".join(cmdline)
        stat = parse_stat(pid, read_text(root, "/proc/%s/stat" % name, errors, required=False))
        vol = parse_vol_ctx(root, name, errors)
        base = {
            "pid": pid,
            "ppid": stat["ppid"] if stat else None,
            "comm": comm,
            "utime": stat["utime"] if stat else None,
            "stime": stat["stime"] if stat else None,
            "vol_ctx": vol,
        }
        is_relay = "ssc-udp-relay.py" in cmd_str
        is_ssccli = comm == "ssccli" or os.path.basename(cmdline[0]) == "ssccli" if cmdline else comm == "ssccli"
        if is_relay:
            entry = dict(base)
            entry["cmdline"] = cmd_str
            procs["relay"].append(entry)
            counts["relay"] += 1
        elif is_ssccli:
            entry = dict(base)
            sensor = None
            timeout = None
            for idx, arg in enumerate(cmdline):
                if arg == "--sensor" and idx + 1 < len(cmdline):
                    sensor = cmdline[idx + 1]
                if arg == "--timeout" and idx + 1 < len(cmdline):
                    timeout = to_int(cmdline[idx + 1])
            entry["sensor"] = sensor
            entry["timeout"] = timeout
            entry["cmdline"] = cmd_str
            procs["ssccli"].append(entry)
            counts["ssccli"] += 1
        else:
            matched = None
            for watch in SENSOR_CLIENTS:
                if comm == watch or watch in cmd_str:
                    matched = watch
                    break
            if matched:
                entry = dict(base)
                entry["watch"] = matched
                entry["cmdline"] = cmd_str
                procs["sensor_clients"].append(entry)
                if matched == "waydroid-sensord-udp":
                    counts["waydroid-sensord"] += 1
                else:
                    counts[matched] = counts.get(matched, 0) + 1
        if pid == self_pid and is_relay:
            # Should never happen, but never count ourselves as the relay.
            procs["relay"] = [p for p in procs["relay"] if p["pid"] != pid]
            counts["relay"] = max(0, counts["relay"] - 1)
    procs["counts"] = counts
    return procs


def parse_udp_52012(root, errors):
    result = {"listen_inodes": [], "bound_pids": [], "bind_keys": []}
    text = read_text(root, "/proc/net/udp", errors, required=False)
    if text:
        lines = text.splitlines()
        if lines:
            # Kernel /proc/net/udp header splits "tx_queue rx_queue" into two
            # tokens while data rows use one "tx:rx" token, so header.index()
            # does not align; positions 1 (local_address) and 9 (inode) are the
            # stable kernel layout.
            idx_local = 1
            idx_inode = 9
            for line in lines[1:]:
                cols = line.split()
                if len(cols) <= max(idx_local, idx_inode):
                    continue
                local = cols[idx_local]
                if ":" not in local:
                    continue
                try:
                    port = int(local.rsplit(":", 1)[1], 16)
                except ValueError:
                    continue
                if port != UDP_PORT:
                    continue
                inode = cols[idx_inode]
                result["listen_inodes"].append(inode)
                result["bind_keys"].append(local)
    # Map socket inodes to processes through /proc/<pid>/fd (read-only).
    if result["listen_inodes"]:
        wanted = set("socket:[%s]" % inode for inode in result["listen_inodes"])
        proc_root = _root_path(root, "/proc")
        try:
            pids = [n for n in os.listdir(proc_root) if n.isdigit()]
        except OSError:
            pids = []
        for name in pids:
            fd_dir = os.path.join(proc_root, name, "fd")
            try:
                fds = os.listdir(fd_dir)
            except OSError:
                continue
            for fd in fds:
                try:
                    target = os.readlink(os.path.join(fd_dir, fd))
                except OSError:
                    continue
                if target in wanted:
                    comm = read_text(root, "/proc/%s/comm" % name, errors, required=False)
                    result["bound_pids"].append({"pid": int(name), "comm": comm})
                    break
    result["bound_pids"].sort(key=lambda item: item["pid"])
    return result


def parse_udp_counters(root, errors):
    text = read_text(root, "/proc/net/snmp", errors, required=False)
    out = {"InDatagrams": None, "OutDatagrams": None, "NoPorts": None}
    if not text:
        return out
    lines = text.splitlines()
    for i, line in enumerate(lines[:-1]):
        if not line.startswith("Udp:"):
            continue
        headers = line.split()
        values = lines[i + 1].split()
        if not lines[i + 1].startswith("Udp:") or len(values) != len(headers):
            continue
        mapping = dict(zip(headers, values))
        for key in out:
            out[key] = to_int(mapping.get(key))
        break
    return out


def parse_wakeup_sources(root, errors):
    text = read_text(root, "/sys/kernel/debug/wakeup_sources", errors, required=False)
    if text is None:
        return None
    lines = [l for l in text.splitlines() if l.strip()]
    if not lines:
        return []
    header = lines[0].split()
    rows = []
    for line in lines[1:]:
        cols = line.split()
        if len(cols) < len(header):
            continue
        row = dict(zip(header, cols))
        name = row.get("name")
        if not name:
            continue
        try:
            active = int(row.get("active_count", "0"))
            events = int(row.get("event_count", "0"))
            wakeups = int(row.get("wakeup_count", "0"))
            expires = int(row.get("expire_count", "0"))
        except ValueError:
            continue
        if active == 0 and events == 0 and wakeups == 0 and expires == 0:
            continue
        rows.append({
            "name": name,
            "active_count": active,
            "event_count": events,
            "wakeup_count": wakeups,
            "expire_count": expires,
        })
    rows.sort(key=lambda r: (-r["wakeup_count"], r["name"]))
    return rows


def read_screen(root, errors):
    screen = {"dpms": None, "dpms_path": None, "bl_power": None, "bl_power_path": None,
              "fb_blank": None, "fb_blank_path": None}
    dpms_paths = sorted(glob.glob(_root_path(root, "/sys/class/drm/card*/card*-DSI-*/dpms")))
    if not dpms_paths:
        dpms_paths = sorted(glob.glob(_root_path(root, "/sys/class/drm/card*-DSI-*/dpms")))
    if dpms_paths:
        rel = "/" + os.path.relpath(dpms_paths[0], root)
        screen["dpms"] = read_text(root, rel, errors)
        screen["dpms_path"] = rel
    else:
        errors.append("/sys/class/drm/card*/card*-DSI-*/dpms: missing")
    bl_paths = sorted(glob.glob(_root_path(root, "/sys/class/backlight/*/bl_power")))
    if bl_paths:
        rel = "/" + os.path.relpath(bl_paths[0], root)
        screen["bl_power"] = read_text(root, rel, errors)
        screen["bl_power_path"] = rel
    else:
        errors.append("/sys/class/backlight/*/bl_power: missing")
    fb_path = "/sys/class/graphics/fb0/blank"
    screen["fb_blank"] = read_text(root, fb_path, errors, required=False)
    if screen["fb_blank"] is not None:
        screen["fb_blank_path"] = fb_path
    return screen


def read_power_supply(root, errors):
    supplies = {}
    base = _root_path(root, "/sys/class/power_supply")
    try:
        names = sorted(n for n in os.listdir(base) if os.path.isdir(os.path.join(base, n)))
    except OSError as exc:
        errors.append("/sys/class/power_supply: %s" % type(exc).__name__)
        names = []
    fields = ("type", "status", "online", "current_now", "voltage_now",
              "capacity", "charge_counter", "input_current_limit", "current_max")
    int_fields = ("online", "current_now", "voltage_now", "capacity",
                  "charge_counter", "input_current_limit", "current_max")
    for name in names:
        entry = {}
        for field in fields:
            raw = read_text(root, "/sys/class/power_supply/%s/%s" % (name, field), errors, required=False)
            if raw is None:
                entry[field] = None
            elif field in int_fields:
                entry[field] = to_int(raw)
                if entry[field] is None:
                    entry[field] = raw
            else:
                entry[field] = raw
        supplies[name] = entry
    return supplies


def read_thermal(root, errors):
    zones = {}
    base = _root_path(root, "/sys/class/thermal")
    try:
        names = sorted(n for n in os.listdir(base) if n.startswith("thermal_zone"))
    except OSError as exc:
        errors.append("/sys/class/thermal: %s" % type(exc).__name__)
        names = []
    for name in names:
        typ = read_text(root, "/sys/class/thermal/%s/type" % name, errors, required=False) or name
        temp = to_int(read_text(root, "/sys/class/thermal/%s/temp" % name, errors, required=False))
        key = "%s/%s" % (name, typ)
        zones[key] = temp
    return zones


def snapshot(root, arm, block, tick_index, errors):
    tick = {
        "type": "tick",
        "arm": arm,
        "block": block,
        "tick": tick_index,
        "ts": time.time(),
        "uptime": None,
        "boot_id": read_text(root, "/proc/sys/kernel/random/boot_id", errors, required=False),
        "screen": read_screen(root, errors),
        "power_supply": read_power_supply(root, errors),
        "thermal": read_thermal(root, errors),
        "procs": scan_procs(root, errors, self_pid=os.getpid()),
        "udp_52012": parse_udp_52012(root, errors),
        "udp_counters": parse_udp_counters(root, errors),
        "wakeup_count": to_int(read_text(root, "/sys/power/wakeup_count", errors, required=False)),
        "wakeup_sources": parse_wakeup_sources(root, errors),
        "errors": errors,
    }
    uptime = read_text(root, "/proc/uptime", errors, required=False)
    if uptime:
        try:
            tick["uptime"] = float(uptime.split()[0])
        except (ValueError, IndexError):
            pass
    return tick


def main():
    ap = argparse.ArgumentParser(description="Read-only ssc-udp-relay power snapshot collector")
    ap.add_argument("--root", default="/", help="filesystem root (fixtures only; default /)")
    ap.add_argument("--out", default="-", help="output JSONL path or - for stdout")
    ap.add_argument("--arm", default="", help="label only, e.g. A (relay resident) or B (relay stopped)")
    ap.add_argument("--block", default="", help="label only, unique per ABBA block e.g. A1/B1/B2/A2")
    ap.add_argument("--interval", type=float, default=1.0, help="seconds between snapshots")
    ap.add_argument("--duration", type=float, default=0.0,
                    help="total seconds; 0 = one snapshot only")
    ap.add_argument("--label", default="", help="free-form session label recorded in meta")
    args = ap.parse_args()
    if args.interval <= 0:
        ap.error("--interval must be > 0")

    stop = {"flag": False}

    def handle_signal(_signum, _frame):
        stop["flag"] = True

    signal.signal(signal.SIGINT, handle_signal)
    signal.signal(signal.SIGTERM, handle_signal)

    out_fh = sys.stdout if args.out == "-" else open(args.out, "w", encoding="utf-8")
    clk_tck = getattr(os, "sysconf", lambda _n: 100)("SC_CLK_TCK")
    meta = {
        "type": "meta",
        "tool": "relay-power-20261229/collect-readonly.py",
        "mode": "read-only",
        "root": args.root,
        "arm_label": args.arm,
        "block_label": args.block,
        "label": args.label,
        "interval_s": args.interval,
        "duration_s": args.duration,
        "clk_tck": clk_tck,
        "clk_tck_host": os.sysconf("SC_CLK_TCK") if hasattr(os, "sysconf") else 100,
        "pid": os.getpid(),
        "started_ts": time.time(),
        "service_state_changed": False,
        "notations": {
            "relay": "process whose cmdline contains ssc-udp-relay.py",
            "ssccli": "one persistent ssccli per relay thread (5 by default)",
            "udp_52012": "UDP listeners on port 52012 mapped via /proc/*/fd inodes",
            "wakeup_sources": "values read verbatim from /sys/kernel/debug/wakeup_sources",
            "missing": "absent sysfs/proc files are recorded in errors, never imputed",
        },
    }
    clk_tck_out = clk_tck
    out_fh.write(json.dumps(meta, sort_keys=True) + "\n")
    out_fh.flush()

    if args.root != "/":
        # Fixture mode: /proc/uptime etc. come from fixture; host clk_tck is
        # irrelevant to fixture values, keep host value documented.
        meta["clk_tck_host"] = clk_tck_out

    written = 0
    start = time.monotonic()
    deadline = start + args.duration if args.duration > 0 else start
    while True:
        errors = []
        tick = snapshot(args.root, args.arm, args.block, written, errors)
        out_fh.write(json.dumps(tick, sort_keys=True) + "\n")
        out_fh.flush()
        written += 1
        if stop["flag"]:
            break
        if args.duration <= 0:
            break
        now = time.monotonic()
        if now >= deadline:
            break
        next_at = min(deadline, now + args.interval)
        while not stop["flag"] and time.monotonic() < next_at:
            time.sleep(min(0.1, max(0.0, next_at - time.monotonic())))
        if stop["flag"]:
            break
    end_record = {
        "type": "end",
        "ticks": written,
        "arm_label": args.arm,
        "block_label": args.block,
        "ended_ts": time.time(),
        "service_state_changed": False,
    }
    out_fh.write(json.dumps(end_record, sort_keys=True) + "\n")
    if args.out != "-":
        out_fh.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
