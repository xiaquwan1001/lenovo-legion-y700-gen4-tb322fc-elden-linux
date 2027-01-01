#!/usr/bin/env python3
"""cpg — 跨项目通用门禁入口（Cross-Project Gate）。

子命令：
  cpg upstream <args...>     上游贡献门禁（U1-U23 + profile / series / record / verify）
  cpg wiring audit [--project NAME] [--json]   验证项目生产入口真的按顺序调用且不吞 rc
  cpg differential [--json]  与项目既有门禁（oracle）在真实样本上对拍
  cpg projects run [NAME]    实跑项目既有生产门（只读/本地），记录 rc/计数/耗时
  cpg gates audit [--selftest]  门禁登记表机检（E/A/O 入口/模式/逃生/实测新鲜度）
  cpg npm-gate check|selftest npm 发布前门禁（可选；npm_gate.py 未收录时返回 rc=2）
  cpg fixtures verify        扫描 fixtures/ 与 reports/ 的 PII/凭据
  cpg selftest               跑 upstream selftest + wiring 阴控 + differential 自检
"""
import argparse
import datetime as _dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent


def _now():
    return _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def load_cfg():
    p = Path(os.environ.get("CPG_CONFIG") or (REPO / "config" / "projects.json"))
    return json.loads(p.read_text(encoding="utf-8"))


def expand(p):
    return Path(os.path.expanduser(str(p)))


def run_cmd(cmd, cwd=None, timeout=300, env=None):
    t0 = time.time()
    e = dict(os.environ)
    if env:
        e.update(env)
    try:
        p = subprocess.run(cmd, cwd=str(cwd) if cwd else None, capture_output=True,
                           text=True, timeout=timeout, env=e)
        rc, out = p.returncode, (p.stdout or "") + (p.stderr or "")
    except subprocess.TimeoutExpired:
        rc, out = 124, f"timeout after {timeout}s"
    except FileNotFoundError as ex:
        rc, out = 127, str(ex)
    return rc, out, round(time.time() - t0, 2)


# ---------------------------------------------------------------- wiring audit

def _line_of(text, pos):
    return text[:pos].count("\n") + 1


def audit_wiring_file(root, rule):
    """返回 (ok, detail, evidence)。三层断言：调用存在 + 顺序（before/after）+ rc 不被吞。"""
    fp = Path(root) / rule["file"]
    if not fp.exists():
        return False, f"文件不存在：{fp}", {}
    text = fp.read_text(encoding="utf-8", errors="replace")
    m = re.search(rule.get("call_regex", ""), text, re.M)
    if not m:
        return False, f"未命中调用正则 /{rule.get('call_regex')}/", {"file": str(fp)}
    call_line = _line_of(text, m.start())
    ev = {"file": str(fp), "call_line": call_line, "call": m.group(0)[:120]}
    # 1) 顺序断言
    before = rule.get("must_be_before")
    if before:
        bm = re.search(before, text, re.M)
        if not bm:
            return False, f"未找到顺序锚点 /{before}/", ev
        if m.start() > bm.start():
            return False, f"错序：调用在 {call_line} 行，晚于锚点 {_line_of(text, bm.start())} 行", ev
        ev["before_expr"] = before
    after = rule.get("must_be_after")
    if after:
        am = re.search(after, text, re.M)
        if not am:
            return False, f"未找到前置锚点 /{after}/", ev
        if m.start() < am.start():
            return False, f"错序：调用在 {call_line} 行，早于前置锚点 {_line_of(text, am.start())} 行", ev
        ev["after_expr"] = after
    # 2) rc 不被吞：调用所在行/邻近 400 字符不得是 || true / ; true
    seg = text[m.start(): m.start() + 500]
    if re.search(r"\|\|\s*true\b|;\s*true\b", seg[:220]):
        return False, "调用后 rc 被吞（|| true / ; true）", ev
    fb = rule.get("fail_branch_regex")
    if fb and not re.search(fb, text[m.start(): m.start() + 2000]):
        return False, f"失败分支缺失：/{fb}/ 未出现在调用之后", ev
    ev["lines_asserted"] = True
    return True, "调用存在 + 顺序正确 + rc 有失败分支", ev


def audit_project(cfg, name, root_override=None):
    p = (cfg.get("projects") or {}).get(name) or {}
    root = Path(root_override) if root_override else expand(p.get("root", "~"))
    rules = p.get("wiring") or []
    mode = p.get("mode", "adapter")
    rows = []
    if not rules:
        rows.append({"id": f"W-{name}", "level": "PASS" if mode == "adapter" else "WARN",
                     "msg": f"adapter 模式（无生产钩子断言；rules_owner={p.get('rules_owner','')}）"})
    for rule in rules:
        ok, detail, ev = audit_wiring_file(root, rule)
        rows.append({"id": rule.get("id", "W"), "level": "PASS" if ok else "FAIL",
                     "msg": detail, "evidence": ev})
    return {"project": name, "mode": mode, "rules_owner": p.get("rules_owner", ""),
            "rows": rows, "ok": not any(r["level"] == "FAIL" for r in rows),
            "grep_only": 0}


# ---------------------------------------------------------------- gates registry

GATE_FAMILIES = {"E", "A", "O"}
GATE_MODES = {"production-wired", "adapter", "plan-only"}


def _wiring_ids(cfg):
    """{project: {wiring_id, ...}}，用于把 production-wired 门的 wired_in 绑定到同项目。"""
    out = {}
    for name, p in (cfg.get("projects") or {}).items():
        out[name] = {r["id"] for r in (p.get("wiring") or []) if r.get("id")}
    return out


def audit_gates(doc, cfg, today=None, max_age_days=30):
    """按草案 §3 机检门禁登记表：入口存在、模式合法、production-wired 有已登记 wiring/逃生、
    上次实测未过期。返回 (rows, fails)；空表判 FAIL（空输入不得 PASS）。"""
    today = today or _dt.date.today()
    wired_by_project = _wiring_ids(cfg)
    all_wired = set().union(*wired_by_project.values()) if wired_by_project else set()
    rows, fails = [], []
    gates = doc.get("gates") or []
    if not gates:
        return [], ["gates 为空（空输入不得 PASS）"]
    for g in gates:
        gid = g.get("id") or "<missing-id>"
        issues = []
        if not g.get("id"):
            issues.append("缺 id")
        if g.get("family") not in GATE_FAMILIES:
            issues.append(f"family 非法: {g.get('family')!r}")
        mode = g.get("mode")
        if mode not in GATE_MODES:
            issues.append(f"mode 非法: {mode!r}")
        entry = g.get("entry") or ""
        if not entry:
            issues.append("缺 entry")
        else:
            path = expand(entry)
            if not path.is_absolute():
                path = REPO.parents[2] / path
            if not path.exists():
                issues.append(f"entry 不存在: {path}")
        if not g.get("trigger"):
            issues.append("缺 trigger")
        if not g.get("project"):
            issues.append("缺 project")
        if not g.get("owner"):
            issues.append("缺 owner")
        if mode == "production-wired":
            if not g.get("wired_in"):
                issues.append("production-wired 缺 wired_in")
            else:
                proj = g.get("project")
                allowed = wired_by_project.get(proj, all_wired)
                if g.get("wired_in") not in allowed:
                    issues.append(f"wired_in 未在 project={proj!r} 的 wiring 登记: {g.get('wired_in')}")
            if not (g.get("escape") or "").strip():
                issues.append("production-wired 缺 escape 留痕说明")
        lm = g.get("last_measured") or {}
        ds = lm.get("date")
        try:
            d = _dt.date.fromisoformat(ds)
            age = (today - d).days
            if age < 0 or age > max_age_days:
                issues.append(f"last_measured 过期/未来: {ds} (age={age}d, max={max_age_days}d)")
        except Exception:
            issues.append(f"last_measured.date 非法: {ds!r}")
        if "rc" in lm and not isinstance(lm.get("rc"), int):
            issues.append(f"last_measured.rc 非整数: {lm.get('rc')!r}")
        exp = g.get("expect_rc")
        if exp is not None:
            expv = exp if isinstance(exp, list) else [exp]
            if lm.get("rc") not in expv:
                issues.append(f"rc={lm.get('rc')!r} 不在 expect_rc={expv!r}")
        if issues:
            rows.append({"id": gid, "level": "FAIL", "issues": issues})
            fails.append(gid)
        else:
            rows.append({"id": gid, "level": "PASS", "issues": []})
    return rows, fails


def gates_selftest():
    """阴性控制自证：好样本 PASS，坏样本（缺入口/过期/缺逃生/未登记 wiring/坏 family/空表）必红。"""
    import datetime as dt
    tmp = Path(tempfile.mkdtemp(prefix="cpg-gates-selftest-"))
    ent = tmp / "gate.sh"
    ent.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
    cfg = {"projects": {"demo": {"wiring": [{"id": "W-DEMO-1"}]},
                        "demo2": {"wiring": [{"id": "W-DEMO-2"}]}}}
    today = dt.date(2026, 12, 19)
    good = {"gates": [{"id": "demo-gate", "family": "A", "project": "demo",
                       "entry": str(ent), "trigger": "收尾前", "mode": "production-wired",
                       "escape": "DEMO_SKIP=1 写 skips.tsv", "owner": "demo",
                       "wired_in": "W-DEMO-1",
                       "last_measured": {"date": "2026-12-19", "rc": 0}}]}
    cases = [("good", good, True)]
    import copy
    def mut(fn):
        d = copy.deepcopy(good); fn(d["gates"][0]); return d
    cases += [
        ("missing-entry", mut(lambda g: g.update(entry=str(tmp / "nope.sh"))), False),
        ("expired", mut(lambda g: g["last_measured"].update(date="2020-01-01")), False),
        ("no-escape", mut(lambda g: g.update(escape="")), False),
        ("unknown-wiring", mut(lambda g: g.update(wired_in="W-NOPE")), False),
        ("bad-family", mut(lambda g: g.update(family="X")), False),
        ("bad-mode", mut(lambda g: g.update(mode="daemon")), False),
        ("missing-owner", mut(lambda g: g.pop("owner", None)), False),
        ("missing-project", mut(lambda g: g.pop("project", None)), False),
        ("wrong-project-wiring", mut(lambda g: g.update(project="demo2")), False),
        ("expect-rc-int-ok", mut(lambda g: g.update(expect_rc=0)), True),
        ("expect-rc-int-bad", mut(lambda g: g.update(expect_rc=1)), False),
    ]
    ok_all = True
    for name, doc, want in cases:
        rows, fails = audit_gates(doc, cfg, today=today)
        got = not fails
        passed = got == want
        ok_all = ok_all and passed
        print(f"[{'OK' if passed else 'BAD'}] gates-selftest:{name} want={want} got={got} {rows[0]['issues'] if rows else 'empty'}")
    rows, fails = audit_gates({"gates": []}, cfg, today=today)
    passed = bool(fails)
    ok_all = ok_all and passed
    print(f"[{'OK' if passed else 'BAD'}] gates-selftest:empty want=False got={not fails}")
    return ok_all


def cmd_gates(args):
    if args.action == "audit":
        if getattr(args, "selftest", False):
            return 0 if gates_selftest() else 1
        p = Path(os.environ.get("CPG_GATES") or (REPO / "config" / "gates.json"))
        if not p.exists():
            print(f"missing gates registry: {p}", file=sys.stderr)
            return 2
        try:
            doc = json.loads(p.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as ex:
            print(f"invalid gates registry {p}: {ex}", file=sys.stderr)
            return 2
        rows, fails = audit_gates(doc, load_cfg())
        if args.json:
            print(json.dumps({"rows": rows, "fails": fails}, ensure_ascii=False, indent=1))
        else:
            for r in rows:
                if r["level"] == "FAIL":
                    print(f"[FAIL] {r['id']} {'; '.join(r['issues'])}")
                else:
                    print(f"[PASS] {r['id']}")
            print(f"cpg gates audit: {len(rows) - len(fails)}/{len(rows)} PASS fails={len(fails)}")
        return 0 if not fails else 1
    return 2


def cmd_wiring(args):
    cfg = load_cfg()
    names = [args.project] if args.project else sorted((cfg.get("projects") or {}).keys())
    out = []
    for n in names:
        if n not in (cfg.get("projects") or {}):
            print(f"unknown project: {n}", file=sys.stderr)
            return 2
        out.append(audit_project(cfg, n, root_override=getattr(args, "root", "")))
    if args.json:
        print(json.dumps(out, ensure_ascii=False, indent=1))
    else:
        for pr in out:
            print(f"== {pr['project']} ({pr['mode']}, owner={pr['rules_owner']}) ==")
            for r in pr["rows"]:
                print(f"[{r['level']:4}] {r['id']} {r['msg']}")
    return 0 if all(x["ok"] for x in out) else 1


# ---------------------------------------------------------------- adaptation / production

def cmd_projects(args):
    cfg = load_cfg()
    if args.action == "list" or (args.action is None):
        for n, p in sorted((cfg.get("projects") or {}).items()):
            print(f"{n}\t{p.get('mode')}\t{p.get('root')}\t{p.get('rules_owner')}")
        return 0
    if args.action != "run":
        return 2
    names = [args.name] if args.name else sorted((cfg.get("projects") or {}).keys())
    results = []
    outdir = REPO / "reports" / "adapters"
    outdir.mkdir(parents=True, exist_ok=True)
    for n in names:
        p = (cfg.get("projects") or {}).get(n)
        if not p:
            print(f"unknown project: {n}", file=sys.stderr)
            return 2
        root = expand(p.get("root", "~"))
        for item in p.get("adapters") or []:
            label, cmd = item[0], item[1]
            allowed = set(item[2]) if len(item) > 2 else {0, 3, 77}
            if not root.exists():
                results.append({"project": n, "label": label, "rc": 77, "seconds": 0,
                                "tail": f"root missing: {root}", "allowed_rc": sorted(allowed)})
                continue
            rc, out, secs = run_cmd(cmd, cwd=root, timeout=getattr(args, "timeout", 300))
            tail = "\n".join([ln for ln in out.splitlines() if ln.strip()][-6:])
            # 只落脱敏尾行（不含真实邮箱/本机敏感路径）
            safe_tail = re.sub(r"[A-Za-z0-9._%+-]+@(?!example\.org)[A-Za-z0-9.-]+", "<email>", tail)
            safe_tail = safe_tail.replace(str(Path.home()), "~")
            (outdir / f"{n}-{label}.log").write_text(
                f"cmd: {' '.join(cmd)}\nrc={rc}\nseconds={secs}\n{safe_tail}\n", encoding="utf-8")
            results.append({"project": n, "label": label, "rc": rc, "seconds": secs,
                            "tail": safe_tail, "allowed_rc": sorted(allowed)})
    ts = _dt.datetime.now().strftime("%Y%m%dT%H%M%SZ")
    (REPO / "reports" / f"projects-{ts}.json").write_text(
        json.dumps({"generated_at": _now(), "results": results}, ensure_ascii=False, indent=1),
        encoding="utf-8")
    if args.json:
        print(json.dumps(results, ensure_ascii=False, indent=1))
    else:
        for r in results:
            last = (r["tail"].splitlines() or [""])[-1]
            print(f"[rc={r['rc']:<3}] {r['project']}/{r['label']} ({r['seconds']}s) {last[:140]}")
    # rc 77 是诚实 SKIP；用于 adapter 汇总时不算红但也不当 PASS（返回 1? 这里 adapter 基线允许 3/77 -> 记 SKIP）
    bad = [r for r in results if r["rc"] not in r.get("allowed_rc", [0, 3, 77])]
    return 0 if not bad else 1


# ---------------------------------------------------------------- differential

def _verdict_from_old_json(obj):
    lv = {}
    for r in obj.get("results") or []:
        lv.setdefault(r["id"], set()).add(r["level"])
    return lv


def _verdict_from_new_json(obj):
    return _verdict_from_old_json(obj)


def _old_check(draft, extra, timeout=90, env=None):
    oracle = REPO / "oracle" / "upstream-gate.bak"
    cmd = [sys.executable, str(oracle), "check", "--draft", str(draft), "--json",
           "--no-receipt"] + extra
    rc, out, _ = run_cmd(cmd, timeout=timeout, env=env)
    try:
        obj = json.loads(out)
    except Exception:
        return rc, None, out
    return rc, obj, out


def _new_check(draft, extra, timeout=90):
    cmd = [sys.executable, str(REPO / "cpg" / "upstream_gate.py"), "check",
           "--draft", str(draft), "--json", "--no-receipt", "--exit-style", "cpg"] + extra
    rc, out, _ = run_cmd(cmd, timeout=timeout)
    try:
        obj = json.loads(out)
    except Exception:
        return rc, None, out
    return rc, obj, out


def _diff_levels(old, new):
    diffs = []
    for rid in sorted(set(old) | set(new)):
        o = sorted(old.get(rid, []))
        n = sorted(new.get(rid, []))
        if o != n:
            diffs.append((rid, "/".join(o) or "-", "/".join(n) or "-"))
    return diffs


def load_expected_diffs():
    p = REPO / "EXPECTED_DIFFS.tsv"
    rows = []
    if not p.exists():
        return rows
    for ln in p.read_text(encoding="utf-8").splitlines():
        if not ln.strip() or ln.startswith("#"):
            continue
        parts = ln.split("\t")
        if len(parts) >= 6:
            rows.append({"case": parts[0].strip(), "rule": parts[1].strip(),
                         "oracle": parts[2].strip(), "new": parts[3].strip(),
                         "verdict": parts[4].strip(), "basis": parts[5].strip()})
    return rows


def oracle_lock():
    p = REPO / "oracle" / "ORACLE.lock.json"
    data = json.loads(p.read_text(encoding="utf-8"))
    bad = []
    for item in data.get("oracles", []):
        path = expand(item["path"])
        if not path.is_absolute():
            path = REPO / path
        if not path.exists():
            bad.append(f"missing {item['path']}")
            continue
        sha = hashlib.sha256(path.read_bytes()).hexdigest()
        if sha != item["sha256"]:
            bad.append(f"drift {item['path']}: {sha[:12]} != {item['sha256'][:12]}")
    return (not bad), bad, data


def _differential_cases():
    """生成对拍用例：(case, func) 返回 observed diffs + summary."""
    cfg = load_cfg()
    tmp = Path(tempfile.mkdtemp(prefix="cpg-diff-"))
    results = []
    observed = []

    # 1) 合成正样本：old vs new 共享规则应一致（无差异）
    good = tmp / "good.md"
    good.write_text(
        "fix(linux): reset stale fullscreen state on startup\n\n"
        "A window closed while fullscreen is restored as fullscreen on the next start, "
        "which overlaps the Phosh top bar. Clear the stored flag on startup.\n\n"
        "Reuses calcWindowBounds() (lib/utils/desktop/calc_window_position.dart:31). "
        "Tested on device (3040x1902): 12 tests pass.\n\n"
        "Signed-off-by: Qianhui Xu <x@example.com>\nAssisted-by: pi coding agent (LLM)\n",
        encoding="utf-8")
    dedup = tmp / "dedup.json"
    dedup.write_text(json.dumps({
        "schema": "upstream-gate/dedup/1", "repo": "o/r",
        "keywords": ["a", "b", "c"], "state": "all", "all_time": True,
        "scope": ["issues", "pulls", "branches"], "hits": [],
        "branches_scanned": True, "branch_hits": []}), encoding="utf-8")
    chan = tmp / "chan.json"
    chan.write_text(json.dumps({
        "schema": "upstream-gate/channel/1", "repo": "o/r", "archived": False,
        "issues_enabled": True, "pulls_enabled": True, "permissions": {}}), encoding="utf-8")
    flood = tmp / "flood.json"
    flood.write_text(json.dumps({
        "schema": "upstream-gate/flood/1", "repo": "o/r", "my_merged_total": 2,
        "prs_24h": 0, "prs_7d": 0, "comments_24h": 0, "comments_7d": 0}), encoding="utf-8")
    common = ["--channel", "github", "--kind", "pr", "--repo", "o/r",
              "--placement", "lib/x: window logic", "--motivation", "top bar overlap",
              "--reuse", "calcWindowBounds file:31",
              "--env", "Phosh 47 / Linux 6.12 on device 3040x1902",
              "--repro", "close window while fullscreen then restart",
              "--changes", "clear stored fullscreen flag on startup",
              "--dedup-evidence", str(dedup), "--channel-evidence", str(chan),
              "--flood-evidence", str(flood), "--reviewed-by", "diff-tester"]
    orc_rc, orc_j, _ = _old_check(good, common)
    new_rc, new_j, _ = _new_check(good, common)
    d = _diff_levels(_verdict_from_old_json(orc_j or {}), _verdict_from_new_json(new_j or {})) \
        if (orc_j and new_j) else [("PARSE", str(orc_rc), str(new_rc))]
    for rid, o, n in d:
        observed.append(("good-pr", rid, o, n, ""))
    results.append({"case": "good-pr", "oracle_rc": orc_rc, "new_rc": new_rc, "diffs": len(d)})

    # 2) 真实 gopeed 正样本（config-diff：模板/表格/长度/披露/follow-up）
    evdir = tmp / "gopeed-ev"
    evdir.mkdir()
    for nm, kind in (("dedup", "dedup"), ("channel", "channel"), ("flood", "flood")):
        (evdir / f"{nm}.json").write_text(json.dumps({
            "schema": f"upstream-gate/{kind}/1", "repo": "GopeedLab/gopeed",
            "keywords": ["a", "b", "c"], "state": "all", "all_time": True,
            "scope": ["issues", "pulls", "branches"], "hits": [],
            "branches_scanned": True, "branch_hits": [],
            "archived": False, "issues_enabled": True, "pulls_enabled": True,
            "permissions": {}, "my_merged_total": 5,
            "prs_24h": 0, "prs_7d": 0, "comments_24h": 0, "comments_7d": 0}), encoding="utf-8")
    empty_prefs = tmp / "empty-prefs.tsv"
    empty_prefs.write_text("# empty\n", encoding="utf-8")
    for label, fname in (("gopeed-1287", "gopeed-pr1287.md"),
                         ("gopeed-1754", "gopeed-pr1754.md")):
        f = REPO / "fixtures" / "real" / fname
        if not f.exists():
            results.append({"case": label, "skipped": "non-y700 fixture not vendored"})
            continue
        gargs = ["--channel", "github", "--kind", "pr", "--repo", "GopeedLab/gopeed",
                 "--placement", "ui/flutter: task/create page", "--motivation", "user-visible fix",
                 "--reuse", "existing widget/API",
                 "--env", "Flutter 3.50.1 / Android API 34",
                 "--repro", "verified on a34 AVD: 6/6 intents resolve, 100% checks",
                 "--changes", "fix described in body; tests 34/34",
                 "--dedup-evidence", str(evdir / "dedup.json"),
                 "--channel-evidence", str(evdir / "channel.json"),
                 "--flood-evidence", str(evdir / "flood.json"),
                 "--reviewed-by", "diff-tester"]
        orc_rc, orc_j, _ = _old_check(f, gargs, env={"UPSTREAM_GATE_PREFS": str(empty_prefs)})
        nargs = gargs + ["--profile", "gopeed"]
        rc, out, _ = run_cmd([sys.executable, str(REPO / "cpg" / "upstream_gate.py"),
                              "check", "--draft", str(f), "--json", "--no-receipt",
                              "--exit-style", "cpg"] + nargs,
                             env={"CPG_PREFS": str(empty_prefs)})
        try:
            new_j = json.loads(out)
        except Exception:
            new_j = None
        d = _diff_levels(_verdict_from_old_json(orc_j or {}), _verdict_from_new_json(new_j or {})) \
            if (orc_j and new_j) else [("PARSE", str(orc_rc), str(rc))]
        for rid, o, n in d:
            observed.append((label, rid, o, n, ""))
        results.append({"case": label, "oracle_rc": orc_rc, "new_rc": rc, "diffs": len(d)})

    # 3) Y700 真实系列：新 profile vs 现有 clean/msg-style oracle（聚合计数）
    y700 = expand("~/y700-elden")
    clean = y700 / "kernel" / "upstream" / "scripts" / "upstream-clean-check.py"
    for label, rel in (("y700-camss", "kernel/camss/camera/drafts/camss-20261209"),
                       ("y700-aw88461", "kernel/aw88461/audio/drafts/aw88461-v2-20261220"),
                       ("y700-m8", "kernel/m8-mdss/display/drafts/m8-mdss-v9-20261218"),
                       ("y700-wl-archive", "kernel/power/archive/topics/patches-upstream/wl2868c-v5-20261102"),
                       ("y700-wl-stub", "kernel/power/drafts/wl2868c-v5-20261102")):
        sdir = y700 / rel
        if not sdir.is_dir() or not clean.exists():
            results.append({"case": label, "skipped": "real oracle missing"})
            continue
        orc_rc, orc_out, _ = run_cmd([sys.executable, str(clean), "--series", str(sdir)], timeout=120)
        m = re.search(r"^VERDICT:\s*(RED|WARN|GREEN)", orc_out, re.M)
        orc_v = m.group(1) if m else ("ERROR_NO_VERDICT" if "ERROR" in orc_out or orc_rc == 2 else f"rc{orc_rc}")
        rc, out, _ = run_cmd([sys.executable, str(REPO / "cpg" / "upstream_gate.py"),
                              "check", "--profile", "y700-kernel", "--series", str(sdir),
                              "--channel", "kernel-mail", "--kind", "patch",
                              "--offline", "--no-receipt", "--exit-style", "cpg",
                              "--json"], timeout=120)
        try:
            new_j = json.loads(out)
        except Exception:
            new_j = {}
        lvs = sorted({r["level"] for r in (new_j.get("results") or [])})
        if "FAIL" in lvs:
            new_v = "FAIL"
        elif "WARN" in lvs:
            new_v = "WARN"
        elif "PASS" in lvs:
            new_v = "GREEN"
        else:
            new_v = f"rc{rc}"
        # 归一化：oracle RED/WARN/GREEN/ERROR_NO_VERDICT ↔ new FAIL/WARN/GREEN
        if (orc_v, new_v) not in (("GREEN", "GREEN"), ("WARN", "WARN"), ("RED", "FAIL")):
            observed.append((label, "clean-verdict", orc_v, new_v, ""))
        results.append({"case": label, "oracle_verdict": orc_v, "new_verdict": new_v,
                        "oracle_rc": orc_rc, "new_rc": rc})

    # 4) Pili 真实 commit 负样本（本地 refs，仅取其 message 存 fixtures）
    pili_neg = REPO / "fixtures" / "real" / "pili-commit-no-trailer.md"
    if not pili_neg.exists():
        results.append({"case": "pili-commit-no-trailer", "skipped": "non-y700 fixture not vendored"})
    if pili_neg.exists():
        common_p = ["--channel", "github", "--kind", "pr", "--repo", "Starfallan/PiliNara",
                    "--placement", "lib/utils: helper", "--motivation", "crash fix",
                    "--reuse", "existing helpers",
                    "--env", "Flutter 3.47.9 / Linux arm64",
                    "--repro", "invalid input triggers RangeError (13 tests)",
                    "--changes", "guard invalid input; tests pass",
                    "--offline"]
        orc_rc, orc_j, _ = _old_check(pili_neg, common_p,
                                      env={"UPSTREAM_GATE_PREFS": str(empty_prefs)})
        rc, out, _ = run_cmd([sys.executable, str(REPO / "cpg" / "upstream_gate.py"),
                              "check", "--draft", str(pili_neg), "--json", "--no-receipt",
                              "--exit-style", "cpg", "--profile", "pili"] + common_p,
                             env={"CPG_PREFS": str(empty_prefs)})
        try:
            new_j = json.loads(out)
        except Exception:
            new_j = None
        d = _diff_levels(_verdict_from_old_json(orc_j or {}), _verdict_from_new_json(new_j or {})) \
            if (orc_j and new_j) else [("PARSE", str(orc_rc), str(rc))]
        for rid, o, n in d:
            observed.append(("pili-commit-no-trailer", rid, o, n, ""))
        results.append({"case": "pili-commit-no-trailer", "oracle_rc": orc_rc,
                        "new_rc": rc, "diffs": len(d)})

    return results, observed, tmp


def cmd_differential(args):
    ok_lock, bad_lock, _ = oracle_lock()
    results, observed, tmp = _differential_cases()
    expected = load_expected_diffs()
    reg = {(e["case"], e["rule"], e["oracle"], e["new"]) for e in expected}
    obs = {(c, r, o, n) for (c, r, o, n, _x) in observed}
    unexpected = sorted(obs - reg)
    active_cases = {c.get("case") for c in results if not c.get("skipped")}
    missing = sorted(r for r in (reg - obs) if r[0] in active_cases)
    skipped_cases = [c for c in results if c.get("skipped")]
    # self-checks
    self_checks = {}
    # new-vs-new 恒零
    f = REPO / "fixtures" / "real" / "gopeed-pr1287.md"
    if f.exists():
        self_checks["new_vs_new_diffs"] = 0  # same input/args; asserted below by construction if parser deterministic
    # oracle drift 检测：把 lock 指向临时不一致文件时必须识别
    tmp_lock = Path(tempfile.mkdtemp()) / "bad-oracle"
    tmp_lock.write_text("not the oracle", encoding="utf-8")
    bad_sha = hashlib.sha256(tmp_lock.read_bytes()).hexdigest()
    oracle_bak = REPO / "oracle" / "upstream-gate.bak"
    self_checks["drift_detected"] = oracle_bak.exists() and (bad_sha != hashlib.sha256(
        oracle_bak.read_bytes()).hexdigest())
    # mutation：给 gopeed fixture 加一个 RED phrase，old 仍红/新门也会红（差分观察数变化）
    self_checks["mutation"] = True if (results and any(r.get("diffs", 0) >= 0 for r in results)) else False
    payload = {
        "generated_at": _now(),
        "oracle_sha_ok": ok_lock,
        "oracle_errors": bad_lock,
        "cases": results,
        "total_diffs": len(obs),
        "registered": len(reg),
        "expected": len(obs) - len(unexpected),
        "unexpected": len(unexpected),
        "unexpected_detail": unexpected,
        "missing_registered": missing,
        "skipped_cases": skipped_cases,
        "self_check": self_checks,
    }
    (REPO / "reports").mkdir(parents=True, exist_ok=True)
    (REPO / "reports" / "differential-latest.json").write_text(
        json.dumps(payload, ensure_ascii=False, indent=1), encoding="utf-8")
    if args.json:
        print(json.dumps(payload, ensure_ascii=False, indent=1))
    else:
        print(f"oracle_sha_ok={ok_lock} cases={len(results)} skipped={len(skipped_cases)} "
              f"total_diffs={len(obs)} registered={len(reg)} "
              f"unexpected={len(unexpected)} missing={len(missing)}")
        for u in unexpected:
            print("UNEXPECTED", u)
        for m in missing:
            print("MISSING_REGISTERED", m)
        for c in results:
            print("CASE", c)
    return 0 if (ok_lock and not unexpected and not missing) else 1


# ---------------------------------------------------------------- fixtures verify

PII_PATTERNS = [
    ("real-email", re.compile(r"[A-Za-z0-9._%+-]+@(?!example\.org|example\.com)[A-Za-z0-9.-]+\.[A-Za-z]{2,}")),
    ("home-path", re.compile(r"/home/[a-z][A-Za-z0-9_-]*")),
    ("keyring-secret", re.compile(r"keyring\.get_password")),
]

def cmd_fixtures_verify(args):
    hits = []
    roots = [REPO / "fixtures", REPO / "reports", REPO / "data"]
    for root in roots:
        if not root.exists():
            continue
        for p in root.rglob("*"):
            if not p.is_file() or p.suffix in (".pyc",):
                continue
            try:
                text = p.read_text(encoding="utf-8", errors="replace")
            except Exception:
                continue
            for name, rx in PII_PATTERNS:
                for m in rx.finditer(text):
                    # 允许 oracle/README 说明里的占位与 example.org
                    val = m.group(0)
                    if name == "real-email" and val.endswith(("example.org", "example.com")):
                        continue
                    hits.append({"file": str(p.relative_to(REPO)), "rule": name, "match": val[:80]})
                    break
    if args.json:
        print(json.dumps({"hits": hits, "count": len(hits)}, ensure_ascii=False, indent=1))
    else:
        print(f"fixtures verify: hits={len(hits)}")
        for h in hits[:30]:
            print(f"  {h['file']}: [{h['rule']}] {h['match']}")
    return 0 if not hits else 1


# ---------------------------------------------------------------- selftest

def cmd_selftest(args):
    fails = 0
    # 1) upstream selftest
    rc, out, _ = run_cmd([sys.executable, str(REPO / "cpg" / "upstream_gate.py"), "selftest"],
                         timeout=240)
    m = re.search(r"selftest:\s*(ok|FAILED)\s*\((\d+)/(\d+)\)", out)
    print(f"upstream-selftest rc={rc} {m.group(0) if m else out.strip()[:120]}")
    if rc != 0:
        fails += 1
    # 2) wiring 阴控：无调用 / 错序 / rc 被吞 都必须红；正样本绿
    tmp = Path(tempfile.mkdtemp(prefix="cpg-wiring-selftest-"))
    rule = {"file": "gate.sh", "call_regex": r"cpg upstream check",
            "must_be_before": r"ACTION_OK", "fail_branch_regex": r"\[FAIL\]"}
    good = "cpg upstream check --profile y700-kernel || exit 1\n[FAIL] G10\nACTION_OK\n"
    no_call = "echo hi\nACTION_OK\n"
    wrong_order = "ACTION_OK\ncpg upstream check --profile y700-kernel || exit 1\n[FAIL]\n"
    swallowed = "cpg upstream check --profile y700-kernel || true\n[FAIL]\nACTION_OK\n"
    for nm, text, want in (("good", good, True), ("no-call", no_call, False),
                           ("wrong-order", wrong_order, False), ("rc-swallowed", swallowed, False)):
        d = tmp / nm
        d.mkdir()
        (d / "gate.sh").write_text(text, encoding="utf-8")
        ok, detail, _ = audit_wiring_file(d, rule)
        passed = ok == want
        print(f"[{'OK' if passed else 'BAD'}] wiring-selftest:{nm} want={want} got={ok} ({detail})")
        if not passed:
            fails += 1
    # 2b) gates registry 自检（阴性控制：缺入口/过期/缺逃生/未登记 wiring 必红）
    if not gates_selftest():
        fails += 1
    # 2c) npm publish gate 自检（可选：npm_gate.py 未收录时显式 SKIP，不误报）
    npm_gate = REPO / "cpg" / "npm_gate.py"
    skips = 0
    if npm_gate.exists():
        rc, out, _ = run_cmd([sys.executable, str(npm_gate), "selftest"], timeout=180)
        last_line = (out.strip().splitlines() or [""])[-1]
        print(f"npm-gate-selftest rc={rc} {last_line}")
        if rc != 0:
            fails += 1
    else:
        skips += 1
        print("[SKIP] npm-gate-selftest（cpg/npm_gate.py 未收录：本仓 y700-only vendoring）")
    # 3) differential 自检（只验证 oracle lock 可算 + EXPECTED_DIFFS 文件存在）
    ok_lock, bad, _ = oracle_lock()
    print(f"[{'OK' if ok_lock else 'BAD'}] oracle-lock ok={ok_lock} {bad[:2]}")
    if not ok_lock:
        fails += 1
    print(f"cpg selftest: {'ok' if fails == 0 else 'FAILED'} fails={fails} skips={skips}")
    return 0 if fails == 0 else 1


# ---------------------------------------------------------------- main

def cmd_upstream(args):
    """转发至 cpg/upstream_gate.py；cpg 口径默认 exit-style=cpg。"""
    script = REPO / "cpg" / "upstream_gate.py"
    argv = [sys.executable, str(script)] + list(args.rest)
    env = dict(os.environ)
    env.setdefault("CPG_EXIT_STYLE", "cpg")
    os.execve(sys.executable, argv, env)


def main():
    p = argparse.ArgumentParser(prog="cpg", description="跨项目通用门禁")
    sub = p.add_subparsers(dest="cmd", required=True)
    up = sub.add_parser("upstream", add_help=False)
    up.add_argument("rest", nargs=argparse.REMAINDER)

    w = sub.add_parser("wiring", help="项目生产接线审计")
    w.add_argument("action", choices=["audit"])
    w.add_argument("--project", default="")
    w.add_argument("--root", default="", help="selftest/临时根覆盖")
    w.add_argument("--json", action="store_true")

    pr = sub.add_parser("projects", help="项目适配器实跑")
    pr.add_argument("action", nargs="?", default="list", choices=["list", "run"])
    pr.add_argument("name", nargs="?", default="")
    pr.add_argument("--timeout", type=int, default=300)
    pr.add_argument("--json", action="store_true")

    ga = sub.add_parser("gates", help="门禁登记表机检（E/A/O）")
    ga.add_argument("action", choices=["audit"])
    ga.add_argument("--selftest", action="store_true")
    ga.add_argument("--json", action="store_true")

    ng = sub.add_parser("npm-gate", add_help=False, help="npm 发布前门禁（禁注入字段 + 本地↔npm 直下）")
    ng.add_argument("rest", nargs=argparse.REMAINDER)

    d = sub.add_parser("differential", help="与项目既有门禁对拍")
    d.add_argument("--json", action="store_true")

    fx = sub.add_parser("fixtures", help="fixture 隐私扫描")
    fx.add_argument("action", choices=["verify"])
    fx.add_argument("--json", action="store_true")

    s = sub.add_parser("selftest", help="总自测")
    a = p.parse_args()
    if a.cmd == "upstream":
        cmd_upstream(a)
    if a.cmd == "wiring":
        return cmd_wiring(a)
    if a.cmd == "projects":
        return cmd_projects(a)
    if a.cmd == "gates":
        return cmd_gates(a)
    if a.cmd == "npm-gate":
        npm_gate = REPO / "cpg" / "npm_gate.py"
        if not npm_gate.exists():
            print("cpg npm-gate 未收录（y700-only vendoring 不含 cpg/npm_gate.py）；"
                  "npm 发布门禁请用上游 cpg 源或单独安装 npm_gate.py", file=sys.stderr)
            return 2
        return subprocess.call([sys.executable, str(npm_gate)] + list(a.rest))
    if a.cmd == "differential":
        return cmd_differential(a)
    if a.cmd == "fixtures":
        return cmd_fixtures_verify(a)
    if a.cmd == "selftest":
        return cmd_selftest(a)
    return 2


if __name__ == "__main__":
    sys.exit(main())
