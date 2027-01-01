#!/usr/bin/env python3
"""parse-uprobe.py — analyze cell 1.122.0 AppSealing uprobe trace (host-side, read-only).

Usage: python3 parse-uprobe.py [WINDOW_DIR] [--self-test]
  WINDOW_DIR defaults to the parent of this script's directory.
Reads device-results/{trace-raw.txt[.gz],pids.tsv,launch.txt,logcat/appsealing-extract.txt}
and writes WINDOW_DIR/device-results/{app-events.tsv,summary.txt,summary.json}.
"""
import gzip
import json
import os
import re
import sys
from collections import Counter, defaultdict

LINE_RE = re.compile(
    r"^\s*(?P<comm>.+?)-(?P<pid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+"
    r"(?P<ts>\d+\.\d+):\s+(?P<event>\w+):\s+\((?P<addr>0x[0-9a-f]+)\)"
    r"(?:\s+(?P<field>\w+)=(?P<val>\"[^\"]*\"|\([^)]*\)|[^\s]*))?"
)

SEL_PARAMS = {
    "u_selin_en": "is_selinux_enabled",
    "u_selin_enf": "security_getenforce",
    "u_selin_con": "getcon",
    "u_selin_prev": "getprevcon",
    "u_selin_pid": "getpidcon",
    "u_selin_peer": "getpeercon",
    "u_selin_gfc": "getfilecon",
    "u_selin_lgfc": "lgetfilecon",
    "u_selin_fgfc": "fgetfilecon",
    "u_selin_comp": "security_compute_create",
    "u_selin_acc": "selinux_check_access",
    "u_lib_en": "is_selinux_enabled(selinux.so)",
    "u_lib_enf": "security_getenforce(selinux.so)",
    "u_lib_con": "getcon(selinux.so)",
    "u_lib_prev": "getprevcon(selinux.so)",
    "u_lib_pid": "getpidcon(selinux.so)",
    "u_lib_peer": "getpeercon(selinux.so)",
    "u_lib_gfc": "getfilecon(selinux.so)",
    "u_lib_lgfc": "lgetfilecon(selinux.so)",
    "u_lib_fgfc": "fgetfilecon(selinux.so)",
    "u_lib_comp": "security_compute_create(selinux.so)",
    "u_lib_acc": "selinux_check_access(selinux.so)",
}


def open_trace(path):
    if os.path.exists(path):
        return open(path, "r", errors="replace")
    if os.path.exists(path + ".gz"):
        return gzip.open(path + ".gz", "rt", errors="replace")
    raise SystemExit(f"trace not found: {path}[.gz]")


def load_pids(pidfile):
    pids = set()
    if not os.path.exists(pidfile):
        return pids
    for line in open(pidfile, errors="replace"):
        parts = line.rstrip("\n").split("\t")
        for field in parts[1:]:
            for tok in field.split(","):
                tok = tok.strip()
                if tok.isdigit():
                    pids.add(int(tok))
    return pids


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--self-test" in sys.argv:
        # minimal parser self-test
        m = LINE_RE.match(
            ' n.LimbusCompany-123  [001] DBZff  4642.046310: u_dlopen: (0xff7997e24020) path="/x/libcovault-appsec.so"'
        )
        assert m and m.group("comm") == "n.LimbusCompany" and m.group("pid") == "123"
        assert m.group("event") == "u_dlopen" and m.group("val") == '"/x/libcovault-appsec.so"'
        m2 = LINE_RE.match(
            " Thread-3-9  [004] DBZff  4642.088250: u_selin_en: (0xff7982667014)"
        )
        assert m2 and m2.group("event") == "u_selin_en" and m2.group("val") is None
        print("SELFTEST_OK")
        return 0
    if args:
        wdir = os.path.abspath(args[0])
    else:
        wdir = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    ddir = os.path.join(wdir, "device-results")
    trace_path = os.path.join(ddir, "trace-raw.txt")
    pids = load_pids(os.path.join(ddir, "pids.tsv"))
    launch = {}
    lp = os.path.join(ddir, "launch.txt")
    if os.path.exists(lp):
        for line in open(lp):
            if "=" in line:
                k, v = line.strip().split("=", 1)
                launch[k] = v

    hdr = {"entries_in_buffer": None, "entries_written": None}
    ev_all = Counter()
    ev_app = Counter()
    app_events = []
    sel_app = []
    sel_nonapp = Counter()
    sel_nonapp_pid = defaultdict(Counter)
    lib_hits = 0
    dl_app = []
    thread3 = []
    prop_app = Counter()
    prop_t3 = Counter()
    getenv_app = Counter()
    getenv_t3 = Counter()
    pget_seq_t3 = []
    total_lines = 0

    with open_trace(trace_path) as fh:
        for line in fh:
            total_lines += 1
            if "entries-in-buffer/entries-written:" in line:
                m = re.search(r":\s*(\d+)/(\d+)", line)
                if m:
                    hdr["entries_in_buffer"] = int(m.group(1))
                    hdr["entries_written"] = int(m.group(2))
                continue
            if line.startswith("#"):
                continue
            m = LINE_RE.match(line)
            if not m:
                continue
            pid = int(m.group("pid"))
            comm = m.group("comm").strip()
            event = m.group("event")
            ts = float(m.group("ts"))
            val = m.group("val")
            if val is not None and val.startswith('"'):
                val = val[1:-1]
            ev_all[event] += 1
            in_app = pid in pids
            if in_app:
                ev_app[event] += 1
                app_events.append((ts, pid, comm, event, val or ""))
            if event in SEL_PARAMS:
                label = SEL_PARAMS[event]
                if in_app:
                    sel_app.append((ts, pid, comm, event, label))
                else:
                    sel_nonapp[label] += 1
                    sel_nonapp_pid[pid][label] += 1
            elif event.startswith("u_lib_"):
                lib_hits += 1
            elif event in ("u_dlopen", "u_adlopen", "u_dlsym"):
                if in_app:
                    dl_app.append((ts, pid, comm, event, val or ""))
            if in_app:
                if event in ("u_pget", "u_pfind") and val is not None:
                    prop_app[(event, val)] += 1
                    if comm == "Thread-3":
                        prop_t3[(event, val)] += 1
                        if event == "u_pget":
                            pget_seq_t3.append((ts, val))
                if event == "u_getenv" and val is not None:
                    getenv_app[val] += 1
                    if comm == "Thread-3":
                        getenv_t3[val] += 1
            if in_app and comm == "Thread-3":
                thread3.append((ts, pid, event, val or ""))

    app_events.sort(key=lambda x: x[0])
    with open(os.path.join(ddir, "app-events.tsv"), "w") as out:
        out.write("ts\ttid\tcomm\tevent\targ\n")
        for ts, pid, comm, event, val in app_events:
            out.write(f"{ts:.6f}\t{pid}\t{comm}\t{event}\t{val}\n")

    t3_first = thread3[0][0] if thread3 else None
    t3_last = thread3[-1][0] if thread3 else None
    t3_span_ms = round((t3_last - t3_first) * 1000, 3) if thread3 else 0.0
    app_pid_events = Counter(p for _, p, _, _, _ in app_events)

    dl_paths = Counter(v for _, _, _, ev, v in dl_app if ev in ("u_dlopen", "u_adlopen"))
    dl_syms = Counter(v for _, _, _, ev, v in dl_app if ev == "u_dlsym")
    t3_dl = [(round(ts - t3_first, 3) if t3_first else ts, pid, ev, v)
             for ts, pid, comm, ev, v in dl_app if comm == "Thread-3"]

    summary = {
        "window_dir": wdir,
        "trace_lines": total_lines,
        "entries_in_buffer": hdr["entries_in_buffer"],
        "entries_written": hdr["entries_written"],
        "overwritten": (hdr["entries_in_buffer"] != hdr["entries_written"]),
        "app_pid_count": len(pids),
        "app_event_count": len(app_events),
        "events_all": dict(ev_all.most_common()),
        "events_app": dict(ev_app.most_common()),
        "thread3": {
            "event_count": len(thread3),
            "first_ts": t3_first,
            "last_ts": t3_last,
            "span_ms": t3_span_ms,
            "events": [
                {"dt_ms": round(ts - t3_first, 3) if t3_first else None,
                 "tid": pid, "event": ev, "arg": v}
                for ts, pid, ev, v in thread3
            ],
        },
        "app_selinux_api_calls": sel_app,
        "nonapp_selinux_api_calls": dict(sel_nonapp),
        "nonapp_selinux_api_by_pid": {
            str(pid): dict(cnt) for pid, cnt in sel_nonapp_pid.items()
        },
        "selinux_so_probe_hits": lib_hits,
        "app_property_reads": {
            f"{ev}:{k}": n for (ev, k), n in prop_app.most_common()
        },
        "thread3_property_reads": {
            f"{ev}:{k}": n for (ev, k), n in prop_t3.most_common()
        },
        "thread3_pget_sequence": [
            {"dt_ms": round(ts - t3_first, 3), "key": k} for ts, k in pget_seq_t3
        ],
        "app_getenv_keys": dict(getenv_app.most_common()),
        "thread3_getenv_keys": dict(getenv_t3.most_common()),
        "app_dlopen_paths": dict(dl_paths.most_common()),
        "app_dlsym_count": sum(dl_syms.values()),
        "app_dlsym_unique": len(dl_syms),
        "thread3_dl_events": t3_dl,
        "launch": launch,
    }
    with open(os.path.join(ddir, "summary.json"), "w") as out:
        json.dump(summary, out, indent=2, ensure_ascii=False)

    lines = []
    lines.append(f"window={os.path.basename(wdir)}")
    lines.append(
        f"trace_lines={total_lines} entries={hdr['entries_in_buffer']}/{hdr['entries_written']} overwritten={summary['overwritten']}"
    )
    lines.append(f"app_pids={len(pids)} app_events={len(app_events)}")
    lines.append(f"events_all={dict(ev_all.most_common())}")
    lines.append(f"events_app={dict(ev_app.most_common())}")
    lines.append(
        f"thread3 events={len(thread3)} first={t3_first} last={t3_last} span_ms={t3_span_ms}"
    )
    lines.append(f"app_selinux_api_calls={len(sel_app)} {summary['app_selinux_api_calls']}")
    lines.append(f"nonapp_selinux_api_calls={dict(sel_nonapp)}")
    lines.append(f"selinux_so_probe_hits={lib_hits}")
    lines.append(f"thread3_property_reads={summary['thread3_property_reads']}")
    lines.append(f"thread3_pget_sequence={summary['thread3_pget_sequence']}")
    lines.append(f"app_property_reads_top={dict(list(summary['app_property_reads'].items())[:25])}")
    lines.append(f"thread3_getenv_keys={dict(getenv_t3)}")
    lines.append(f"thread3_dl_events={t3_dl}")
    lines.append(f"app_getenv_top={dict(getenv_app.most_common(15))}")
    lines.append(f"app_dlopen_paths={dict(dl_paths.most_common())}")
    lines.append(f"app_dlsym_count={sum(dl_syms.values())} unique={len(dl_syms)}")
    with open(os.path.join(ddir, "summary.txt"), "w") as out:
        out.write("\n".join(lines) + "\n")
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
