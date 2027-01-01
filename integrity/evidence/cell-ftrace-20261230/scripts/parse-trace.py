#!/usr/bin/env python3
"""parse-trace.py — host-side parser for the cell 1.122.0 AppSealing ftrace capture.

Inputs (device-results/):
  trace-raw.txt   ftrace sys_enter/exit lines (openat/openat2/faccessat/faccessat2/
                  newfstatat/statx/readlinkat) for the whole tablet host
  pids.tsv        elapsed_ms<TAB>host_pids<TAB>tids sampled for uid 10105
  launch.txt      t0 / first_seen_ms / dead_ms
  sealing/new-contents.txt  app-created .hkr fields (read-only copy)

Outputs (into evidence dir):
  app-events.tsv        paired syscall events for uid 10105 threads:
                        tid, comm, syscall, path, ret_raw, errno/success
  summary.txt / summary.json
"""
import gzip
import json
import os
import re
import sys
from collections import Counter, defaultdict

ENTER_RE = re.compile(
    r"^\s*(?P<task>.+?)-(?P<tid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+(?P<ts>\d+\.\d+):\s+sys_(?P<name>\w+)\((?P<args>.*)\)\s*$"
)
EXIT_RE = re.compile(
    r"^\s*(?P<task>.+?)-(?P<tid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+(?P<ts>\d+\.\d+):\s+sys_(?P<name>\w+) -> (?P<ret>0x[0-9a-fA-F]+)\s*$"
)
FNAME_RE = re.compile(r'filename: (?:0x)?[0-9a-fA-F]+ "(?P<p>.*)"(?:,|$)')
PATHNAME_RE = re.compile(r'pathname: (?:0x)?[0-9a-fA-F]+ "(?P<p>.*)"(?:,|$)')

ERRNO = {
    1: "EPERM", 2: "ENOENT", 5: "EIO", 9: "EBADF", 11: "EAGAIN", 12: "ENOMEM",
    13: "EACCES", 16: "EBUSY", 20: "ENOTDIR", 21: "EISDIR", 22: "EINVAL",
    28: "ENOSPC", 30: "EROFS", 36: "ENAMETOOLONG", 40: "ELOOP", 95: "EOPNOTSUPP",
}


def load_tids(path):
    """pids.tsv may wrap multi-pid lines (newlines inside field); every >=10000
    integer in the file is a sampled uid-10105 host pid or thread id."""
    tids = set()
    if not os.path.exists(path):
        return tids, set()
    for tok in re.findall(r"\d+", open(path, encoding="utf-8", errors="replace").read()):
        v = int(tok)
        if v >= 10000:
            tids.add(v)
    return tids, set(tids)


def parse_path(args):
    m = FNAME_RE.search(args) or PATHNAME_RE.search(args)
    return m.group("p") if m else None


def fmt_ret(v):
    iv = int(v, 16)
    if iv >= 0x8000000000000000:
        iv -= 1 << 64
    if iv < 0:
        e = -iv
        return iv, f"-{e} {ERRNO.get(e, 'E?')}"
    return iv, f"+{iv}"


def main():
    evid = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    dev = os.path.join(evid, "device-results")
    if not os.path.isdir(dev):
        dev = evid
    trace_p = os.path.join(dev, "trace-raw.txt")
    if not os.path.exists(trace_p) and os.path.exists(trace_p + ".gz"):
        trace_p = trace_p + ".gz"
    pids_p = os.path.join(dev, "pids.tsv")
    out_tsv = os.path.join(evid, "app-events.tsv")
    summary_p = os.path.join(evid, "summary.txt")
    summary_json_p = os.path.join(evid, "summary.json")

    tids, pids = load_tids(pids_p)
    total_lines = 0
    malformed = 0
    app_enter = Counter()
    app_exit = Counter()
    pending = defaultdict(list)  # (tid, name) -> [ [ts, task, path] ]
    rows = []
    # fallback: also catch app paths (data/app/...LimbusCompany) from all tids
    limbus_path_hit = 0

    opener = gzip.open if trace_p.endswith(".gz") else open
    with opener(trace_p, "rt", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            total_lines += 1
            m = ENTER_RE.match(line)
            if m:
                tid = int(m.group("tid"))
                name = m.group("name")
                args = m.group("args")
                path = parse_path(args)
                if path and "LimbusCompany" in path:
                    limbus_path_hit += 1
                if tid in tids or (path and "LimbusCompany" in path):
                    if path is None:
                        malformed += 1
                        continue
                    app_enter[name] += 1
                    pending[(tid, name)].append([float(m.group("ts")), m.group("task").strip("_"), path])
                continue
            m = EXIT_RE.match(line)
            if m:
                tid = int(m.group("tid"))
                name = m.group("name")
                if tid in tids:
                    app_exit[name] += 1
                    q = pending.get((tid, name))
                    if q:
                        ts0, task, path = q.pop(0)
                        ret_raw = m.group("ret")
                        ret_dec, ret_s = fmt_ret(ret_raw)
                        rows.append({
                            "ts": ts0, "ts_exit": float(m.group("ts")),
                            "tid": tid, "comm": task, "syscall": name,
                            "path": path, "ret_raw": ret_raw,
                            "ret_dec": ret_dec, "ret": ret_s,
                        })
                    else:
                        malformed += 1
                continue
            # header / other lines are ignored (not counted as malformed unless sys_ line)
            if ": sys_" in line:
                malformed += 1

    rows.sort(key=lambda r: (r["ts"], r["tid"]))
    with open(out_tsv, "w", encoding="utf-8") as fh:
        fh.write("ts\tts_exit\ttid\tcomm\tsyscall\tpath\tret_raw\tret_dec\tret\n")
        for r in rows:
            fh.write(f"{r['ts']:.6f}\t{r['ts_exit']:.6f}\t{r['tid']}\t{r['comm']}\t{r['syscall']}\t{r['path']}\t{r['ret_raw']}\t{r['ret_dec']}\t{r['ret']}\n")

    # summaries
    paths = Counter(r["path"] for r in rows)
    success = [r for r in rows if r["ret_dec"] >= 0]
    err = Counter(r["ret"] for r in rows)
    # AppSealing-like paths: anything outside app data/apk loading
    interesting = [r for r in rows if not r["path"].startswith(("/data/app/", "/data/user", "/data/data/com.ProjectMoon"))]
    early_paths = sorted({r["path"] for r in interesting})

    summary = {
        "trace_total_lines": total_lines,
        "malformed": malformed,
        "sampled_pids": sorted(pids),
        "sampled_tids_count": len(tids),
        "limbus_path_hits_in_trace": limbus_path_hit,
        "paired_events": len(rows),
        "unique_paths": len(paths),
        "success_events": len(success),
        "return_summary": dict(err.most_common()),
        "syscall_counts": dict(Counter(r["syscall"] for r in rows)),
        "app_enter_raw": dict(app_enter),
        "app_exit_raw": dict(app_exit),
    }
    with open(summary_json_p, "w", encoding="utf-8") as fh:
        json.dump(summary, fh, ensure_ascii=False, indent=2, sort_keys=True)

    with open(summary_p, "w", encoding="utf-8") as fh:
        for k, v in summary.items():
            fh.write(f"{k}={v}\n")
        fh.write("\n== success events (ret >= 0) ==\n")
        for r in success[:200]:
            fh.write(f"{r['ts']:.6f}\t{r['tid']}\t{r['comm']}\t{r['syscall']}\t{r['ret']}\t{r['path']}\n")
        fh.write("\n== unique interesting paths (outside app data) ==\n")
        for p in early_paths:
            rs = [r for r in rows if r["path"] == p]
            fh.write(f"{p}\t" + ";".join(sorted({f"{r['syscall']}={r['ret']}" for r in rs})) + "\n")
    print(f"OK events={len(rows)} unique_paths={len(paths)} success={len(success)} malformed={malformed} -> {out_tsv}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
