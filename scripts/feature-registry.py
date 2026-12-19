#!/usr/bin/env python3
"""feature-registry.py — `versions/feature-registry.tsv` 的机检与大版本生命周期管理。

用途：
  把「本仓已实现的功能 → 仓内代码产物 → 可考证验证/报告 → 引入产物的 git 提交」绑定成一张可机检的表，
  并支持按大版本周期（major = YYYY.MM）淘汰/退役条目；退役条目保留可考证，不删行。

只做能机检的部分，不装作能判语义：
  C0 表头含全部 9 列（id/feature/major/state/code_artifacts/verify_refs/git_refs/upstream/notes），
     每条数据行恰好 9 列（不吞坏行）；表里至少有 1 条数据行（空表必红）
  C1 id 唯一且格式合法（小写字母/数字/._-）
  C2 9 个字段全部非空；major 形如 YYYY.MM；state ∈ {active, deprecated, retired}
  C3 code_artifacts（; 分隔）每个相对路径在 --root 下存在（文件或目录）
  C4 verify_refs（; 分隔）每个相对路径在 --root 下存在（报告/判据脚本/trial JSON）
  C5 git_refs（; 分隔）每个 hash 可被 `git rev-parse --verify <hash>^{commit}` 解析，
     且该提交至少改动一个 code_artifact（目录按路径前缀匹配）—— 防「合法但无关的 hash」假绿
  C6 `--check` 只读；`--retire`/`--prune` 默认干跑，只有加 `--apply` 才写盘

用法：
  scripts/feature-registry.py --help
  scripts/feature-registry.py --check [--tsv FILE] [--root DIR]
  scripts/feature-registry.py --selftest
  scripts/feature-registry.py --list [--tsv FILE]
  scripts/feature-registry.py --show <id> [--tsv FILE]
  scripts/feature-registry.py --retire <id> [--apply] [--tsv FILE]
  scripts/feature-registry.py --prune --major YYYY.MM [--apply] [--tsv FILE]

退出码：0 = 过/成功；1 = 有 FAIL/操作失败；2 = 用法错。
"""
import argparse
import contextlib
import io
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HEADER = [
    "id",
    "feature",
    "major",
    "state",
    "code_artifacts",
    "verify_refs",
    "git_refs",
    "upstream",
    "notes",
]
STATES = ("active", "deprecated", "retired")
MAJOR_RE = re.compile(r"^\d{4}\.(0[1-9]|1[0-2])$")
ID_RE = re.compile(r"^[a-z0-9][a-z0-9._-]*$")
HASH_RE = re.compile(r"^[0-9a-f]{7,40}$")

_COMMIT_OK_CACHE = {}
_COMMIT_FILES_CACHE = {}


def is_comment_or_blank(line):
    s = line.strip()
    return (not s) or line.lstrip().startswith("#")


def split_list(value):
    return [x.strip() for x in value.split(";") if x.strip()]


def check_rel_path(root, rel):
    """返回 None 表示合法且存在；否则返回原因字符串。"""
    if not rel:
        return "空路径"
    if os.path.isabs(rel):
        return "不允许绝对路径"
    parts = rel.replace("\\", "/").split("/")
    if any(p == ".." for p in parts):
        return "不允许 .. 路径穿越"
    if not os.path.exists(os.path.join(root, rel)):
        return "在 root 下不存在"
    return None


def resolve_commit(root, sha):
    key = (root, sha)
    if key in _COMMIT_OK_CACHE:
        return _COMMIT_OK_CACHE[key]
    r = subprocess.run(
        ["git", "-C", root, "rev-parse", "--verify", "--quiet", f"{sha}^{{commit}}"],
        capture_output=True,
        text=True,
    )
    ok = r.returncode == 0 and bool(r.stdout.strip())
    _COMMIT_OK_CACHE[key] = ok
    return ok


def commit_touched_files(root, sha):
    key = (root, sha)
    if key in _COMMIT_FILES_CACHE:
        return _COMMIT_FILES_CACHE[key]
    r = subprocess.run(
        ["git", "-C", root, "show", "--name-only", "--format=", sha],
        capture_output=True,
        text=True,
    )
    if r.returncode != 0:
        _COMMIT_FILES_CACHE[key] = None
    else:
        _COMMIT_FILES_CACHE[key] = [ln.strip() for ln in r.stdout.splitlines() if ln.strip()]
    return _COMMIT_FILES_CACHE[key]


def touches_any(touched, artifacts):
    for art in artifacts:
        a = art.rstrip("/")
        if any(f == a or f.startswith(a + "/") for f in touched):
            return True
    return False


def parse_table(tsv_path):
    """返回 (header, entries, raw_lines, errors)；entry = {cells, lineno}。"""
    if not os.path.exists(tsv_path):
        return None, [], [], [f"表文件不存在: {tsv_path}"]
    with open(tsv_path, encoding="utf-8") as fh:
        raw_lines = fh.read().splitlines()
    header = None
    entries = []
    errors = []
    for lineno, line in enumerate(raw_lines, 1):
        if is_comment_or_blank(line):
            continue
        cells = [c.strip() for c in line.split("\t")]
        if header is None:
            header = cells
        else:
            entries.append({"cells": cells, "lineno": lineno})
    if header is None:
        errors.append("C0 缺少表头（没有任何非注释行）")
    return header, entries, raw_lines, errors


def major_key(major):
    if not MAJOR_RE.match(major):
        return None
    y, m = major.split(".")
    return (int(y), int(m))


def validate(tsv_path, root):
    """返回 (fails, stats)；不打印、不写盘。"""
    fails = []
    header, entries, _raw, parse_errors = parse_table(tsv_path)
    fails.extend(parse_errors)
    stats = {"rows": len(entries), "states": {s: 0 for s in STATES}, "majors": {}}
    if header is None:
        return fails, stats
    if header != HEADER:
        missing = [h for h in HEADER if h not in header]
        extra = [h for h in header if h not in HEADER]
        detail = []
        if missing:
            detail.append("缺列=" + ",".join(missing))
        if extra:
            detail.append("多列=" + ",".join(extra))
        if not detail:
            detail.append("列序不符")
        fails.append("C0 表头不符合约定: " + "; ".join(detail) + f"（读到头: {header}）")
        return fails, stats
    if not entries:
        fails.append("C1 表为空：至少需 1 条数据行")
    seen = {}
    for idx, ent in enumerate(entries, 1):
        cells = ent["cells"]
        lineno = ent["lineno"]
        if len(cells) != len(HEADER):
            fails.append(f"C0 行{idx}(line {lineno}) 列数={len(cells)} != {len(HEADER)}")
            continue
        row = dict(zip(HEADER, cells))
        rid = row["id"] or f"<line {lineno}>"
        if not row["id"]:
            fails.append(f"C1 id 为空: line {lineno}")
        elif not ID_RE.match(row["id"]):
            fails.append(f"C1 id 格式非法: line {lineno} -> {row['id']!r}")
        if row["id"] in seen:
            fails.append(f"C1 id 重复: {row['id']}（line {lineno} 与 line {seen[row['id']]}）")
        elif row["id"]:
            seen[row["id"]] = lineno
        for col in HEADER:
            if not row[col]:
                fails.append(f"C2 字段为空: id={rid} col={col}")
        if row["major"] and not MAJOR_RE.match(row["major"]):
            fails.append(f"C2 major 非法（需 YYYY.MM）: id={rid} -> {row['major']!r}")
        if row["state"] not in STATES:
            fails.append(f"C2 state 非法: id={rid} -> {row['state']!r}")
        else:
            stats["states"][row["state"]] += 1
        if MAJOR_RE.match(row["major"]):
            stats["majors"][row["major"]] = stats["majors"].get(row["major"], 0) + 1
        artifacts = split_list(row["code_artifacts"])
        for rel in artifacts:
            reason = check_rel_path(root, rel)
            if reason:
                fails.append(f"C3 code_artifact 不存在/非法: id={rid} {rel!r}（{reason}）")
        for rel in split_list(row["verify_refs"]):
            reason = check_rel_path(root, rel)
            if reason:
                fails.append(f"C4 verify_ref 不存在/非法: id={rid} {rel!r}（{reason}）")
        git_refs = split_list(row["git_refs"])
        if not git_refs:
            fails.append(f"C5 git_refs 为空: id={rid}")
        for sha in git_refs:
            if not HASH_RE.match(sha):
                fails.append(f"C5 git_ref 非 7-40 位小写十六进制: id={rid} -> {sha!r}")
                continue
            if not resolve_commit(root, sha):
                fails.append(f"C5 git commit 不可解析: id={rid} -> {sha}")
                continue
            touched = commit_touched_files(root, sha)
            if touched is None:
                fails.append(f"C5 git show 失败: id={rid} -> {sha}")
                continue
            if not touches_any(touched, artifacts):
                fails.append(f"C5 git commit 未改动任何 code_artifact: id={rid} -> {sha}")
    return fails, stats


def cmd_check(tsv_path, root):
    fails, stats = validate(tsv_path, root)
    shown = tsv_path
    if os.path.abspath(tsv_path).startswith(root + os.sep):
        shown = os.path.relpath(tsv_path, root)
    print(f"[feature-registry] 表={shown} root={root}")
    majors = ",".join(f"{k}:{v}" for k, v in sorted(stats["majors"].items())) or "-"
    print(
        "行数={rows} active={active} deprecated={deprecated} retired={retired} major={majors}".format(
            rows=stats["rows"],
            active=stats["states"]["active"],
            deprecated=stats["states"]["deprecated"],
            retired=stats["states"]["retired"],
            majors=majors,
        )
    )
    for f in fails:
        print("  FAIL " + f)
    if fails:
        print(f"CHECK FAIL: {len(fails)} 项")
        return 1
    print(f"CHECK PASS: {stats['rows']} 行，0 FAIL")
    return 0


def rewrite_updates(tsv_path, updates):
    with open(tsv_path, encoding="utf-8") as fh:
        raw = fh.read().splitlines()
    header_idx = None
    for i, line in enumerate(raw):
        if not is_comment_or_blank(line):
            header_idx = i
            break
    if header_idx is None:
        return False, "缺少表头"
    header = [c.strip() for c in raw[header_idx].split("\t")]
    if header != HEADER:
        return False, "表头不符合约定"
    rewritten = []
    for i, line in enumerate(raw):
        if i <= header_idx or is_comment_or_blank(line):
            rewritten.append(line)
            continue
        cells = line.split("\t")
        if len(cells) != len(HEADER):
            rewritten.append(line)
            continue
        rid = cells[0].strip()
        if rid in updates:
            for col, val in updates[rid].items():
                cells[HEADER.index(col)] = val
            rewritten.append("\t".join(cells))
        else:
            rewritten.append(line)
    with open(tsv_path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(rewritten) + "\n")
    return True, ""


def find_entry(tsv_path, fid):
    header, entries, _raw, errs = parse_table(tsv_path)
    if errs or header != HEADER:
        return None, None, "; ".join(errs or ["表头不符合约定"])
    for ent in entries:
        cells = ent["cells"]
        if len(cells) == len(HEADER) and cells[HEADER.index("id")] == fid:
            return dict(zip(HEADER, cells)), ent, None
    return None, None, f"未找到 id: {fid}"


def do_retire(tsv_path, root, fid, apply):
    row, _ent, err = find_entry(tsv_path, fid)
    if err:
        print("无法执行 retire: " + err)
        return 1
    old = row["state"]
    if old == "retired":
        print(f"retire id={fid}: 已是 retired（no-op）")
        return 0
    notes = row["notes"]
    stamp = "[retired by feature-registry.py]"
    if stamp not in notes:
        notes = (notes + " " + stamp).strip()
    print(f"retire id={fid}: state {old} -> retired")
    if not apply:
        print("DRY-RUN：未写盘（加 --apply 才改表）")
        return 0
    ok, msg = rewrite_updates(tsv_path, {fid: {"state": "retired", "notes": notes}})
    if not ok:
        print("写入失败: " + msg)
        return 1
    print("APPLIED: 已写盘")
    return cmd_check(tsv_path, root)


def do_prune(tsv_path, root, target_major, apply):
    target_key = major_key(target_major)
    if target_key is None:
        print(f"--major 非法（需 YYYY.MM）: {target_major!r}", file=sys.stderr)
        return 2
    header, entries, _raw, errs = parse_table(tsv_path)
    if errs or header != HEADER:
        print("无法执行 prune: " + "; ".join(errs or ["表头不符合约定"]))
        return 1
    candidates = []
    for ent in entries:
        cells = ent["cells"]
        if len(cells) != len(HEADER):
            continue
        row = dict(zip(HEADER, cells))
        rk = major_key(row["major"])
        if rk is not None and rk < target_key and row["state"] == "active":
            candidates.append(row)
    if not candidates:
        print(f"prune --major {target_major}: 无 active 且旧 major 的淘汰候选（deprecated/retired 行不动）")
        return 0
    print(f"prune --major {target_major}: 候选 {len(candidates)} 行（active 且 major < {target_major}）")
    for row in candidates:
        print(f"  {row['id']} major={row['major']} state={row['state']} feature={row['feature']}")
    if not apply:
        print("DRY-RUN：未写盘（加 --apply 才把候选置 deprecated）")
        return 0
    updates = {}
    for row in candidates:
        notes = row["notes"]
        stamp = "[deprecated by feature-registry.py --prune]"
        if stamp not in notes:
            notes = (notes + " " + stamp).strip()
        updates[row["id"]] = {"state": "deprecated", "notes": notes}
    ok, msg = rewrite_updates(tsv_path, updates)
    if not ok:
        print("写入失败: " + msg)
        return 1
    print(f"APPLIED: {len(candidates)} 行已置 deprecated")
    return cmd_check(tsv_path, root)


def cmd_list(tsv_path, root):
    header, entries, _raw, errs = parse_table(tsv_path)
    if errs or header != HEADER:
        for e in errs or ["表头不符合约定"]:
            print("FAIL " + e)
        return 1
    print("id\tmajor\tstate\tupstream\tfeature")
    for ent in entries:
        cells = ent["cells"]
        if len(cells) != len(HEADER):
            continue
        row = dict(zip(HEADER, cells))
        print(
            f"{row['id']}\t{row['major']}\t{row['state']}\t{row['upstream']}\t{row['feature']}"
        )
    return 0


def cmd_show(tsv_path, root, fid):
    row, _ent, err = find_entry(tsv_path, fid)
    if err:
        print(err, file=sys.stderr)
        return 1
    for col in HEADER:
        print(f"{col}: {row[col]}")
    return 0


def _quiet(fn, *args):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
        rc = fn(*args)
    return rc, buf.getvalue()


def selftest():
    passed = 0
    failed = 0

    def expect(name, cond):
        nonlocal passed, failed
        if cond:
            passed += 1
            print(f"  PASS {name}")
        else:
            failed += 1
            print(f"  FAIL {name}")

    with tempfile.TemporaryDirectory(prefix="feature-registry-selftest-") as td:
        os.makedirs(os.path.join(td, "art", "feature-one"))
        os.makedirs(os.path.join(td, "art", "feature-two"))
        os.makedirs(os.path.join(td, "reports"))
        with open(os.path.join(td, "art", "feature-one", "impl.c"), "w", encoding="utf-8") as fh:
            fh.write("/* fixture one */\n")
        with open(os.path.join(td, "art", "feature-two", "impl.c"), "w", encoding="utf-8") as fh:
            fh.write("/* fixture two */\n")
        with open(os.path.join(td, "reports", "one.md"), "w", encoding="utf-8") as fh:
            fh.write("# fixture report one\n")
        with open(os.path.join(td, "reports", "two.md"), "w", encoding="utf-8") as fh:
            fh.write("# fixture report two\n")
        subprocess.run(["git", "-C", td, "init", "-q"], check=True)
        subprocess.run(["git", "-C", td, "add", "-A"], check=True)
        subprocess.run(
            [
                "git",
                "-C",
                td,
                "-c",
                "user.name=selftest",
                "-c",
                "user.email=selftest@example.invalid",
                "commit",
                "-q",
                "-m",
                "fixture init",
            ],
            check=True,
        )
        sha_good = subprocess.run(
            ["git", "-C", td, "rev-parse", "HEAD"], capture_output=True, text=True, check=True
        ).stdout.strip()
        with open(os.path.join(td, "unrelated.txt"), "w", encoding="utf-8") as fh:
            fh.write("unrelated\n")
        subprocess.run(["git", "-C", td, "add", "-A"], check=True)
        subprocess.run(
            [
                "git",
                "-C",
                td,
                "-c",
                "user.name=selftest",
                "-c",
                "user.email=selftest@example.invalid",
                "commit",
                "-q",
                "-m",
                "unrelated",
            ],
            check=True,
        )
        sha_unrelated = subprocess.run(
            ["git", "-C", td, "rev-parse", "HEAD"], capture_output=True, text=True, check=True
        ).stdout.strip()

        def row(
            rid="alpha",
            feature="功能甲",
            major="2026.12",
            state="active",
            artifacts="art/feature-one",
            verify="reports/one.md",
            refs=None,
            upstream="local",
            notes="selftest fixture",
        ):
            if refs is None:
                refs = sha_good
            return [rid, feature, major, state, artifacts, verify, refs, upstream, notes]

        def make_tsv(name, rows, header=None):
            header = HEADER if header is None else header
            path = os.path.join(td, name)
            lines = ["# selftest fixture table", "\t".join(header)]
            lines.extend("\t".join(r) for r in rows)
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("\n".join(lines) + "\n")
            return path

        # 阳性对照：合法夹具（active + retired 两行）必须全绿
        good_tsv = make_tsv(
            "good.tsv",
            [
                row(),
                row(
                    rid="beta",
                    feature="功能乙",
                    state="retired",
                    artifacts="art/feature-two",
                    verify="reports/two.md",
                ),
            ],
        )
        fails, stats = validate(good_tsv, td)
        expect("阳性：合法夹具（active+retired）全绿", not fails and stats["rows"] == 2)

        # 阴性 1：坏 code_artifact 路径必红
        fails, _ = validate(make_tsv("bad-art.tsv", [row(artifacts="art/missing")]), td)
        expect("阴性：坏 code_artifact 路径必红", any("C3" in f for f in fails))

        # 阴性 2：假 commit hash 必红
        fails, _ = validate(make_tsv("bad-commit.tsv", [row(refs="0" * 40)]), td)
        expect(
            "阴性：假 commit hash 必红",
            any("C5" in f and "不可解析" in f for f in fails),
        )

        # 阴性 3：可解析但未改动产物的 commit 必红（防合法无关 hash 假绿）
        fails, _ = validate(make_tsv("unrelated-commit.tsv", [row(refs=sha_unrelated)]), td)
        expect(
            "阴性：合法但未关联 code_artifact 的 commit 必红",
            any("C5" in f and "未改动" in f for f in fails),
        )

        # 阴性 4：空表必红
        fails, _ = validate(make_tsv("empty.tsv", []), td)
        expect("阴性：空表必红", any("C1" in f and "为空" in f for f in fails))

        # 阴性 5：缺列必红
        bad_header = make_tsv("missing-col.tsv", [row()[:-1]], header=HEADER[:-1])
        fails, _ = validate(bad_header, td)
        expect("阴性：缺列必红", any("C0" in f and "缺列" in f for f in fails))

        # 阴性 6：id 重复必红
        fails, _ = validate(make_tsv("dup-id.tsv", [row(), row(feature="重复")]), td)
        expect("阴性：id 重复必红", any("C1" in f and "重复" in f for f in fails))

        # 阴性 7：state 非法必红
        fails, _ = validate(make_tsv("bad-state.tsv", [row(state="paused")]), td)
        expect("阴性：state 非法必红", any("C2" in f and "state 非法" in f for f in fails))

        # 阴性 8：verify_ref 不存在必红
        fails, _ = validate(make_tsv("bad-verify.tsv", [row(verify="reports/missing.md")]), td)
        expect("阴性：verify_ref 不存在必红", any("C4" in f for f in fails))

        # 干跑 retire：不得改文件
        retire_tsv = make_tsv("retire.tsv", [row()])
        with open(retire_tsv, encoding="utf-8") as fh:
            before = fh.read()
        rc, _out = _quiet(do_retire, retire_tsv, td, "alpha", False)
        with open(retire_tsv, encoding="utf-8") as fh:
            after = fh.read()
        expect("干跑 --retire 不改文件", rc == 0 and before == after)

        # --retire --apply：state 变 retired 且表仍全绿
        rc, _out = _quiet(do_retire, retire_tsv, td, "alpha", True)
        with open(retire_tsv, encoding="utf-8") as fh:
            retired_txt = fh.read()
        fails, _ = validate(retire_tsv, td)
        expect(
            "--retire --apply 置 retired 且仍全绿",
            rc == 0 and "\tretired\t" in retired_txt and not fails,
        )

        # 干跑 prune：不改文件且列出候选
        prune_tsv = make_tsv(
            "prune.tsv",
            [
                row(major="2026.11"),
                row(
                    rid="beta",
                    feature="功能乙",
                    major="2026.12",
                    artifacts="art/feature-two",
                    verify="reports/two.md",
                ),
            ],
        )
        with open(prune_tsv, encoding="utf-8") as fh:
            before = fh.read()
        rc, out = _quiet(do_prune, prune_tsv, td, "2026.12", False)
        with open(prune_tsv, encoding="utf-8") as fh:
            after = fh.read()
        expect(
            "干跑 --prune 不改文件且列出候选",
            rc == 0 and before == after and "alpha" in out,
        )

        # --prune --apply：旧 major active -> deprecated，新 major 保持 active
        rc, _out = _quiet(do_prune, prune_tsv, td, "2026.12", True)
        with open(prune_tsv, encoding="utf-8") as fh:
            pruned_txt = fh.read()
        fails, stats = validate(prune_tsv, td)
        expect(
            "--prune --apply 旧 major 置 deprecated 且新 major 不动",
            rc == 0
            and not fails
            and "alpha\t功能甲\t2026.11\tdeprecated\t" in pruned_txt
            and "beta\t功能乙\t2026.12\tactive\t" in pruned_txt
            and stats["states"]["deprecated"] == 1
            and stats["states"]["active"] == 1,
        )

    total = passed + failed
    print(f"SELFTEST {'PASS' if failed == 0 else 'FAIL'}: {passed}/{total} 例通过")
    return 0 if failed == 0 else 1


def main(argv=None):
    parser = argparse.ArgumentParser(
        prog="feature-registry.py",
        description="versions/feature-registry.tsv 的功能清单机检与大版本淘汰/退役工具（只读默认，写盘需 --apply）。",
        epilog=(
            "判据：字段完整/id 唯一/路径存在/verify_ref 存在/commit 可解析且关联/state 合法；"
            "坏必 rc!=0。--retire/--prune 默认干跑。"
        ),
    )
    parser.add_argument("--tsv", default=None, help="TSV 路径（默认 <root>/versions/feature-registry.tsv）")
    parser.add_argument("--root", default=ROOT, help=f"仓库根（默认脚本所在仓根 {ROOT}）")
    parser.add_argument("--check", action="store_true", help="机检 TSV（只读；坏行 rc!=0）")
    parser.add_argument("--selftest", action="store_true", help="跑阳性+阴性夹具自检（临时目录，不污染仓库）")
    parser.add_argument("--list", action="store_true", help="按 TSV 顺序列出功能")
    parser.add_argument("--show", metavar="ID", help="显示单条功能全部字段")
    parser.add_argument("--retire", metavar="ID", help="把条目置 retired（默认干跑；写盘加 --apply）")
    parser.add_argument("--prune", action="store_true", help="列出/淘汰旧 major 的 active 行（默认干跑）")
    parser.add_argument("--major", metavar="YYYY.MM", help="--prune 的目标大版本（如 2027.01）")
    parser.add_argument("--apply", action="store_true", help="与 --retire/--prune 连用才写盘")
    args = parser.parse_args(argv)

    root = os.path.abspath(args.root)
    tsv = args.tsv if args.tsv else os.path.join(root, "versions", "feature-registry.tsv")

    if args.selftest:
        return selftest()
    if args.check:
        return cmd_check(tsv, root)
    if args.list:
        return cmd_list(tsv, root)
    if args.show:
        return cmd_show(tsv, root, args.show)
    if args.retire:
        return do_retire(tsv, root, args.retire, args.apply)
    if args.prune:
        if not args.major:
            print("--prune 需要 --major YYYY.MM", file=sys.stderr)
            return 2
        return do_prune(tsv, root, args.major, args.apply)
    parser.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main())
