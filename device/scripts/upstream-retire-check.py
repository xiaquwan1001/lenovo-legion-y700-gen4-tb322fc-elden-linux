#!/usr/bin/env python3
"""upstream-retire-check —— 下游补丁/草稿的退役棘轮与登记检查（upstream-watch lane C）。

用途
----
回答两个问题，纯只读、纯标准库、不联网、不调 taskboard：
  1) 仓内所有被跟踪的 `<topic>/(patches|drafts)/**` 下游件里，有没有「既不在旧存量基线
     device/versions/upstream-patch-baseline.tsv、也没有在 device/versions/upstream-watch.tsv
     用 local_artifacts 登记」的新增件？（棘轮：旧存量只准减不准增，新增未登记 = 红）
  2) 哪些已登记项已经到了可退役/该复核的时点（retirable：只报数，不自己红）？

规则（判据见 device/drafts/upstream-watch-20261223/DESIGN.md §5.2）
  · 当前集合：--root 是 git 仓根时用 `git ls-files`（只看被跟踪件）；夹具等非 git 目录（或
    git 不可用）退回文件系统 walk，仍按 `^[^/]+/(patches|drafts)/` 过滤。
  · 基线集合：baseline TSV 的 path 列（表头必须含 path）。
  · manifest 覆盖：local_artifacts 可按 `;` 或 `,` 分隔多条；条目等于该路径、是路径的目录
    前缀、或 glob（fnmatch）命中均算覆盖；但覆盖行 state 必须在合法枚举内，且
    state=temporary 必须同时有 retire_when 与 review_after，否则该行覆盖无效。
  · retirable：manifest 行 state=retired；或 review_after 非空且 <= --date；或 --scan-json
    里该 id 为 ACTIONABLE 且该行 state in (upstream-pending, temporary)。

用法
----
  upstream-retire-check.py --check [--manifest FILE] [--baseline FILE] [--root DIR]
                                 [--date YYYY-MM-DD] [--scan-json FILE]
  upstream-retire-check.py --selftest      # 完全离线（黑洞代理下 rc=0），临时夹具自检
  upstream-retire-check.py --help

默认（不给 --selftest）即 --check。默认值：--manifest device/versions/upstream-watch.tsv、
--baseline device/versions/upstream-patch-baseline.tsv、--root .、--date 今天（本地日期）。

输出
----
必有计数行：`registered=<n> unregistered=<n> retirable=<n>`
（registered + unregistered = 当前下游件总数；unregistered>0 时逐条列 `UNREGISTERED <path>`）

退出码
------
  0   无未登记下游件（绿；retirable 可能 >0，只是提示）
  10  有未登记下游件（红；新增下游件未在 manifest 登记）
  2   用法错 / 输入文件坏 / 表头坏 / 行坏（含坏列数、重复 id、非法 state、非法 review_after 日期）
  6   空输入 SKIP（baseline 或 manifest 没有数据行）——不得当绿
"""

import argparse
import contextlib
import datetime
import fnmatch
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

RC_OK = 0
RC_UNREGISTERED = 10
RC_USAGE = 2
RC_EMPTY = 6

DOWNSTREAM_PATH_RE = re.compile(r"^[^/]+/(patches|drafts)/")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")

VALID_STATES = ("watch", "upstream-pending", "temporary", "device-only", "retired")
RETIREABLE_SCAN_STATES = ("upstream-pending", "temporary")

DEFAULT_MANIFEST = "device/versions/upstream-watch.tsv"
DEFAULT_BASELINE = "device/versions/upstream-patch-baseline.tsv"

MANIFEST_REQUIRED_COLS = ("id", "state", "local_artifacts", "retire_when", "review_after")


class InputError(Exception):
    """输入/用法坏（rc=2）。"""


class EmptyInput(Exception):
    """空输入 SKIP（rc=6）。"""


def _data_lines(path):
    """读 TSV：返回 [(行号, 原始行)]，跳过空行与 # 注释行。"""
    try:
        with open(path, encoding="utf-8") as fh:
            raw = fh.read().splitlines()
    except OSError as exc:
        raise InputError(f"读不到文件 {path}: {exc}")
    out = []
    for lineno, line in enumerate(raw, 1):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        out.append((lineno, line))
    return out


def read_baseline(path):
    """baseline TSV → set(路径)。表头必须含 path；无数据行 = EmptyInput。"""
    lines = _data_lines(path)
    if not lines:
        raise InputError(f"baseline 无表头（空文件）: {path}")
    header = lines[0][1].split("\t")
    if "path" not in header:
        raise InputError(f"baseline 坏表头（缺 path 列）: {path} :: {header}")
    idx = header.index("path")
    rows = lines[1:]
    if not rows:
        raise EmptyInput(f"baseline 无数据行: {path}")
    paths = set()
    for lineno, line in rows:
        cells = line.split("\t")
        if len(cells) != len(header):
            raise InputError(f"baseline 行 {lineno} 列数 {len(cells)} != {len(header)}")
        p = cells[idx].strip()
        if not p:
            raise InputError(f"baseline 行 {lineno} path 为空")
        paths.add(p)
    return paths


def read_manifest(path):
    """manifest TSV → [row dict]（含 _lineno）。校验表头/列数/id 唯一/state 枚举/日期格式。"""
    lines = _data_lines(path)
    if not lines:
        raise InputError(f"清单无表头（空文件）: {path}")
    header = lines[0][1].split("\t")
    missing = [c for c in MANIFEST_REQUIRED_COLS if c not in header]
    if missing:
        raise InputError(f"清单坏表头（缺列 {','.join(missing)}）: {path} :: {header}")
    rows = lines[1:]
    if not rows:
        raise EmptyInput(f"清单无数据行: {path}")
    out = []
    seen = set()
    for lineno, line in rows:
        cells = line.split("\t")
        if len(cells) != len(header):
            raise InputError(f"清单行 {lineno} 列数 {len(cells)} != {len(header)}")
        row = dict(zip(header, cells))
        row["_lineno"] = lineno
        rid = row["id"].strip()
        if not rid:
            raise InputError(f"清单行 {lineno} id 为空")
        if rid in seen:
            raise InputError(f"清单行 {lineno} 重复 id: {rid}")
        seen.add(rid)
        row["id"] = rid
        state = row["state"].strip()
        if state not in VALID_STATES:
            raise InputError(f"清单行 {lineno} 非法 state: {row['state']!r}")
        row["state"] = state
        review_after = row["review_after"].strip()
        if review_after:
            if not DATE_RE.match(review_after):
                raise InputError(f"清单行 {lineno} review_after 非 YYYY-MM-DD: {review_after!r}")
            try:
                datetime.date.fromisoformat(review_after)
            except ValueError:
                raise InputError(f"清单行 {lineno} review_after 非法日期: {review_after!r}")
        row["review_after"] = review_after
        row["retire_when"] = row["retire_when"].strip()
        row["local_artifacts"] = row["local_artifacts"].strip()
        out.append(row)
    return out


def _git_tracked_paths(root_abs):
    """--root 是 git 仓根时返回被跟踪路径列表；否则 None（退回文件系统 walk）。"""
    try:
        top = subprocess.run(
            ["git", "-C", root_abs, "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, check=False,
        )
    except OSError:
        return None
    if top.returncode != 0:
        return None
    if os.path.realpath(top.stdout.strip()) != os.path.realpath(root_abs):
        return None
    ls = subprocess.run(
        ["git", "-C", root_abs, "ls-files", "-z"],
        capture_output=True, check=False,
    )
    if ls.returncode != 0:
        return None
    return [p for p in ls.stdout.decode("utf-8", "replace").split("\0") if p]


def current_downstream_paths(root_abs):
    """当前下游件路径集合（sorted list），过滤 `^[^/]+/(patches|drafts)/`。"""
    tracked = _git_tracked_paths(root_abs)
    if tracked is not None:
        return sorted(p for p in tracked if DOWNSTREAM_PATH_RE.match(p))
    found = []
    for topic in sorted(os.listdir(root_abs)):
        tdir = os.path.join(root_abs, topic)
        if not os.path.isdir(tdir):
            continue
        for kind in ("patches", "drafts"):
            kdir = os.path.join(tdir, kind)
            if not os.path.isdir(kdir):
                continue
            for dirpath, _dirnames, filenames in os.walk(kdir):
                for name in filenames:
                    rel = os.path.relpath(os.path.join(dirpath, name), root_abs)
                    rel = rel.replace(os.sep, "/")
                    if DOWNSTREAM_PATH_RE.match(rel):
                        found.append(rel)
    return sorted(found)


def split_artifacts(cell):
    """local_artifacts 单元格 → 条目列表（`;` 或 `,` 分隔，去空、去 ./ 前缀）。"""
    entries = []
    for chunk in re.split(r"[;,]", cell):
        e = chunk.strip()
        if e.startswith("./"):
            e = e[2:]
        if e:
            entries.append(e)
    return entries


def path_covered(path, entries):
    """条目等于路径、是路径的目录前缀、或 glob 命中 ⇒ 覆盖。"""
    for e in entries:
        if e == path:
            return True
        if path.startswith(e.rstrip("/") + "/"):
            return True
        if fnmatch.fnmatchcase(path, e):
            return True
    return False


def row_coverage_valid(row):
    """覆盖行是否有效：state 合法（读入时已校验），temporary 必须带 retire_when + review_after。"""
    if row["state"] == "temporary":
        return bool(row["retire_when"]) and bool(row["review_after"])
    return True


def actionable_ids_from_scan(path):
    """解析 --scan-json：返回上游状态为 ACTIONABLE 的 item id 集合（容错多种字段名）。"""
    try:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
    except OSError as exc:
        raise InputError(f"读不到 scan-json {path}: {exc}")
    except json.JSONDecodeError as exc:
        raise InputError(f"scan-json 非法 JSON ({path}): {exc}")
    if isinstance(data, list):
        items = data
    elif isinstance(data, dict):
        items = data.get("items", data.get("results", []))
    else:
        raise InputError(f"scan-json 顶层既非对象也非数组: {path}")
    if not isinstance(items, list):
        raise InputError(f"scan-json items 非数组: {path}")
    ids = set()
    for it in items:
        if not isinstance(it, dict):
            continue
        iid = it.get("id") or it.get("key")
        if not iid:
            continue
        state = ""
        for key in ("state", "status", "result", "verdict"):
            val = it.get(key)
            if isinstance(val, str) and val.strip():
                state = val.strip()
                break
        if state.upper() == "ACTIONABLE" or it.get("actionable") is True:
            ids.add(str(iid))
    return ids


def _parse_date_arg(text):
    if not DATE_RE.match(text or ""):
        raise InputError(f"--date 非 YYYY-MM-DD: {text!r}")
    try:
        return datetime.date.fromisoformat(text)
    except ValueError:
        raise InputError(f"--date 非法日期: {text!r}")


def check(args):
    """--check 主流程；返回退出码。"""
    root_abs = os.path.abspath(args.root)
    if not os.path.isdir(root_abs):
        raise InputError(f"--root 不是目录: {args.root}")
    today = _parse_date_arg(args.date) if args.date else datetime.date.today()

    baseline = read_baseline(args.baseline)
    rows = read_manifest(args.manifest)
    scan_ids = actionable_ids_from_scan(args.scan_json) if args.scan_json else set()
    current = current_downstream_paths(root_abs)

    covered = set()
    for row in rows:
        if not row_coverage_valid(row):
            continue
        entries = split_artifacts(row["local_artifacts"])
        if entries:
            for p in current:
                if p not in covered and path_covered(p, entries):
                    covered.add(p)

    unregistered = []
    registered = 0
    for p in current:
        if p in baseline or p in covered:
            registered += 1
        else:
            unregistered.append(p)

    retirable = []
    for row in rows:
        reasons = []
        if row["state"] == "retired":
            reasons.append("state=retired")
        if row["review_after"] and datetime.date.fromisoformat(row["review_after"]) <= today:
            reasons.append(f"review_after={row['review_after']}<={today.isoformat()}")
        if row["id"] in scan_ids and row["state"] in RETIREABLE_SCAN_STATES:
            reasons.append(f"upstream=ACTIONABLE(state={row['state']})")
        if reasons:
            retirable.append((row["id"], reasons))

    print(
        f"upstream-retire-check: root={root_abs} date={today.isoformat()} "
        f"current={len(current)} baseline_paths={len(baseline)} manifest_rows={len(rows)}"
    )
    for rid, reasons in retirable:
        print(f"retirable: {rid} :: {'; '.join(reasons)}")
    for p in unregistered:
        print(f"UNREGISTERED {p}")
    print(f"registered={registered} unregistered={len(unregistered)} retirable={len(retirable)}")
    return RC_UNREGISTERED if unregistered else RC_OK


# ---------------------------------------------------------------- selftest

def _write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)


MANIFEST_HEADER = (
    "id\ttopic\tcomponent\tlocal_baseline\tprovider\tupstream_project\t"
    "watch_refs\twatch_paths\tlocal_artifacts\tstate\tretire_when\treview_after\tnotes\n"
)
BASELINE_HEADER = "path\ttopic\tkind\tfrozen_at\n"


def _manifest_row(rid="r1", topic="phosh", state="watch", artifacts="",
                  retire_when="", review_after="", notes="selftest"):
    return "\t".join([
        rid, topic, "phosh", "v0.59.0", "gitlab", "gitlab.gnome.org/World/Phosh/phosh",
        "mr!1", "", artifacts, state, retire_when, review_after, notes,
    ]) + "\n"


def _baseline_row(path):
    parts = path.split("/")
    return f"{path}\t{parts[0]}\t{parts[1]}\t2026-12-23\n"


def _run(argv):
    """in-process 调 main，捕获 stdout/stderr，返回 (rc, 输出文本)。"""
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
        try:
            rc = main(argv)
        except SystemExit as exc:  # argparse 用法错
            rc = exc.code if isinstance(exc.code, int) else RC_USAGE
    return rc, buf.getvalue()


def selftest():
    """完全离线自检：临时夹具（非 git 目录）跑坏/好样本，不触网、不调 taskboard。"""
    results = []

    def check_case(label, cond, detail=""):
        results.append((label, bool(cond), detail))

    base = tempfile.mkdtemp(prefix="retire-selftest-")
    date = "2026-12-23"

    def fixture(name, files, baseline_rows, manifest_rows, scan_json=None):
        root = os.path.join(base, name, "repo")
        for rel in files:
            _write(os.path.join(root, rel), "x\n")
        for sub in ("versions",):
            os.makedirs(os.path.join(base, name, sub), exist_ok=True)
        bpath = os.path.join(base, name, "versions", "baseline.tsv")
        mpath = os.path.join(base, name, "versions", "manifest.tsv")
        _write(bpath, BASELINE_HEADER + "".join(_baseline_row(p) for p in baseline_rows))
        _write(mpath, MANIFEST_HEADER + "".join(manifest_rows))
        argv = ["--check", "--root", root, "--baseline", bpath, "--manifest", mpath,
                "--date", date]
        if scan_json is not None:
            spath = os.path.join(base, name, "versions", "scan.json")
            _write(spath, json.dumps(scan_json))
            argv += ["--scan-json", spath]
        return _run(argv)

    # 1) 旧 baseline 存量：登记过 ⇒ 绿
    rc, out = fixture(
        "old_allowed",
        ["phosh/patches/old.patch", "phosh/drafts/old-dir/DRAFT.md"],
        ["phosh/patches/old.patch", "phosh/drafts/old-dir/DRAFT.md"],
        [_manifest_row("legacy", state="watch")],
    )
    check_case("old_baseline_allowed", rc == RC_OK and "registered=2 unregistered=0" in out,
               f"rc={rc} out={out.strip()}")

    # 2) 新增未登记 patch ⇒ 红 rc=10 且逐条列出路径
    rc, out = fixture(
        "unregistered_red",
        ["phosh/patches/old.patch", "phosh/patches/new.patch"],
        ["phosh/patches/old.patch"],
        [_manifest_row("legacy", state="watch")],
    )
    check_case("unregistered_red",
               rc == RC_UNREGISTERED and "UNREGISTERED phosh/patches/new.patch" in out
               and "unregistered=1" in out,
               f"rc={rc} out={out.strip()}")

    # 3) 新增但 manifest local_artifacts 覆盖（精确/目录前缀/glob）⇒ 绿 rc=0
    rc, out = fixture(
        "covered_green",
        [
            "phosh/patches/old.patch",
            "phosh/patches/exact.patch",
            "phosh/patches/dirfile/inside.patch",
            "phosh/patches/glob.diff",
        ],
        ["phosh/patches/old.patch"],
        [
            _manifest_row("m-exact", state="upstream-pending",
                          artifacts="phosh/patches/exact.patch"),
            _manifest_row("m-dir", state="upstream-pending",
                          artifacts="phosh/patches/dirfile"),
            _manifest_row("m-glob", state="upstream-pending",
                          artifacts="phosh/patches/*.diff;phosh/patches/exact.patch"),
        ],
    )
    check_case("covered_by_local_artifacts_green",
               rc == RC_OK and "registered=4 unregistered=0" in out,
               f"rc={rc} out={out.strip()}")

    # 4) temporary 缺 retire_when ⇒ 覆盖无效 ⇒ 未登记红 rc=10
    rc, out = fixture(
        "temp_no_retire_when",
        ["phosh/patches/old.patch", "phosh/patches/tmp.patch"],
        ["phosh/patches/old.patch"],
        [_manifest_row("m-tmp", state="temporary", artifacts="phosh/patches/tmp.patch",
                       retire_when="", review_after="2027-01-31")],
    )
    check_case("temporary_missing_retire_when_red",
               rc == RC_UNREGISTERED and "unregistered=1" in out
               and "UNREGISTERED phosh/patches/tmp.patch" in out,
               f"rc={rc} out={out.strip()}")

    # 5) 空 manifest（只有表头）⇒ SKIP rc=6
    rc, out = fixture(
        "empty_manifest",
        ["phosh/patches/old.patch"],
        ["phosh/patches/old.patch"],
        [],
    )
    check_case("empty_manifest_skip", rc == RC_EMPTY, f"rc={rc} out={out.strip()}")

    # 6) 空 baseline（只有表头）⇒ SKIP rc=6
    rc, out = fixture(
        "empty_baseline",
        ["phosh/patches/old.patch"],
        [],
        [_manifest_row("legacy", state="watch")],
    )
    check_case("empty_baseline_skip", rc == RC_EMPTY, f"rc={rc} out={out.strip()}")

    # 7) review_after 过期/到期 ⇒ 计入 retirable（不红）
    rc, out = fixture(
        "review_expired",
        ["phosh/patches/old.patch"],
        ["phosh/patches/old.patch"],
        [
            _manifest_row("m-expired", state="temporary", artifacts="phosh/patches/old.patch",
                          retire_when="phosh>=0.60", review_after="2026-12-01"),
            _manifest_row("m-future", state="temporary",
                          retire_when="phosh>=0.60", review_after="2027-06-30"),
        ],
    )
    check_case("review_after_expired_retirable",
               rc == RC_OK and "retirable=1" in out and "retirable: m-expired" in out,
               f"rc={rc} out={out.strip()}")

    # 8) --scan-json ACTIONABLE 且 state in (upstream-pending,temporary) ⇒ 计入 retirable
    rc, out = fixture(
        "scan_actionable",
        ["phosh/patches/old.patch"],
        ["phosh/patches/old.patch"],
        [
            _manifest_row("m-pending", state="upstream-pending",
                          artifacts="phosh/patches/old.patch"),
            _manifest_row("m-watch", state="watch", notes="ACTIONABLE 但 state=watch 不算"),
        ],
        scan_json={"checked": 2, "actionable": 2, "items": [
            {"id": "m-pending", "state": "ACTIONABLE"},
            {"id": "m-watch", "state": "ACTIONABLE"},
        ]},
    )
    check_case("scan_json_actionable_retirable",
               rc == RC_OK and "retirable=1" in out and "retirable: m-pending" in out,
               f"rc={rc} out={out.strip()}")

    # 9) 坏表头/坏 state ⇒ rc=2
    root = os.path.join(base, "bad_header", "repo")
    _write(os.path.join(root, "phosh/patches/old.patch"), "x\n")
    os.makedirs(os.path.join(base, "bad_header", "versions"), exist_ok=True)
    bpath = os.path.join(base, "bad_header", "versions", "baseline.tsv")
    mpath = os.path.join(base, "bad_header", "versions", "manifest.tsv")
    _write(bpath, "path\ttopic\tkind\tfrozen_at\n" + _baseline_row("phosh/patches/old.patch"))
    _write(mpath, "id\tstate\nr1\twatch\n")
    rc, out = _run(["--check", "--root", root, "--baseline", bpath, "--manifest", mpath,
                    "--date", date])
    check_case("bad_manifest_header_rc2", rc == RC_USAGE and "坏表头" in out,
               f"rc={rc} out={out.strip()}")

    rc, out = fixture(
        "bad_state",
        ["phosh/patches/old.patch"],
        ["phosh/patches/old.patch"],
        [_manifest_row("m-bad", state="bogus")],
    )
    check_case("bad_state_rc2", rc == RC_USAGE and "非法 state" in out,
               f"rc={rc} out={out.strip()}")

    shutil.rmtree(base, ignore_errors=True)
    for label, good, detail in results:
        print(f"[{'PASS' if good else 'FAIL'}] {label}" + ("" if good else f" :: {detail}"))
    passed = sum(1 for _l, good, _d in results if good)
    failed = len(results) - passed
    print(f"SELFTEST pass={passed} fail={failed}")
    return 0 if failed == 0 else 1


# ---------------------------------------------------------------- CLI

def build_parser():
    p = argparse.ArgumentParser(
        prog="upstream-retire-check.py",
        description="下游 patch/draft 退役棘轮与登记检查（只读、离线；详见文件头 docstring）",
        epilog="退出码：0 无未登记 / 10 有未登记（红） / 2 用法或输入坏 / 6 空输入 SKIP",
    )
    p.add_argument("--check", action="store_true",
                   help="跑退役棘轮检查（默认动作）：报 registered/unregistered/retirable")
    p.add_argument("--manifest", default=DEFAULT_MANIFEST,
                   help=f"upstream-watch 清单 TSV（默认 {DEFAULT_MANIFEST}）")
    p.add_argument("--baseline", default=DEFAULT_BASELINE,
                   help=f"旧存量棘轮基线 TSV（默认 {DEFAULT_BASELINE}）")
    p.add_argument("--root", default=".",
                   help="仓根目录（默认 .；是 git 仓根时用 git ls-files，否则文件系统 walk）")
    p.add_argument("--date", default=None,
                   help="判定日期 YYYY-MM-DD（默认本地今天；用于 review_after 过期判定）")
    p.add_argument("--scan-json", dest="scan_json", default=None,
                   help="可选：upstream-watch.py --check --json 的产物；ACTIONABLE 项计入 retirable")
    p.add_argument("--selftest", action="store_true",
                   help="完全离线自检（临时夹具；不触网、不调 taskboard），输出 SELFTEST pass=N fail=0")
    return p


def main(argv=None):
    args = build_parser().parse_args(argv)
    if args.selftest:
        return selftest()
    try:
        return check(args)
    except EmptyInput as exc:
        print(f"SKIP: {exc}")
        return RC_EMPTY
    except InputError as exc:
        print(f"ERROR: {exc}")
        return RC_USAGE


if __name__ == "__main__":
    sys.exit(main())
