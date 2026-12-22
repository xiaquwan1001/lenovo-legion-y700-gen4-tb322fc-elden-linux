#!/usr/bin/env python3
"""TRAJECTORY.md 时效门：front-matter 必填字段、日期合法性、active 过期、source_commit 存在性。

脚本位于 atl/scripts/tools/：检查根 = ATL 主题目录 atl/（默认检查 atl/TRAJECTORY.md）；
source_commit 用主仓 git 历史校验（toplevel 由 `git -C <atl> rev-parse --show-toplevel` 取）。

用法:
  python3 atl/scripts/tools/trajectory-check.py            # 检查 atl/TRAJECTORY.md
  python3 atl/scripts/tools/trajectory-check.py --selftest # 阳性/阴性样本自测（坏样本必红）
  python3 atl/scripts/tools/trajectory-check.py --file PATH --today YYYY-MM-DD

退出码：0 = 通过；1 = 失败（front-matter 缺失/字段非法/日期非法/active 过期/source_commit 在 git 中不存在；
`--selftest` 在非 git 树取不到 HEAD 也返回 1 并打印 SELFTEST FAIL）。
"""
import argparse
import datetime
import os
import re
import subprocess
import sys
import tempfile

REQUIRED = ("status", "verified_at", "review_after", "source_commit")
STATUSES = {"active", "superseded", "expired", "unverified"}
FM_RE = re.compile(r"\A---\s*\n(.*?)\n---\s*(?:\n|\Z)", re.S)
SHA_RE = re.compile(r"[0-9a-f]{7,40}")


def parse_front_matter(text):
    m = FM_RE.match(text)
    if not m:
        return None
    data = {}
    for line in m.group(1).splitlines():
        line = line.strip()
        if not line or line.startswith("#") or ":" not in line:
            continue
        key, val = line.split(":", 1)
        data[key.strip()] = val.strip().strip('"').strip("'")
    return data


def validate(text, today, root=None, check_git=True):
    errors = []
    fm = parse_front_matter(text)
    if fm is None:
        return ["缺少 front-matter（文件头 --- ... ---）"]
    for key in REQUIRED:
        if not fm.get(key):
            errors.append(f"缺少必填字段: {key}")
    status = fm.get("status", "")
    if status and status not in STATUSES:
        errors.append(f"status 非法: {status}（允许: {','.join(sorted(STATUSES))}）")
    dates = {}
    for key in ("verified_at", "review_after"):
        raw = fm.get(key, "")
        if not raw:
            continue
        try:
            dates[key] = datetime.date.fromisoformat(raw)
        except ValueError:
            errors.append(f"{key} 不是 YYYY-MM-DD: {raw}")
    if len(dates) == 2:
        if dates["review_after"] < dates["verified_at"]:
            errors.append("review_after 早于 verified_at")
        elif status == "active" and today > dates["review_after"]:
            errors.append(f"active 条目已过期: today={today} > review_after={dates['review_after']}")
    sha = fm.get("source_commit", "")
    if sha:
        if not SHA_RE.fullmatch(sha):
            errors.append(f"source_commit 不是 7-40 位小写 hex: {sha}")
        elif check_git and root:
            rc = subprocess.run(
                ["git", "-C", root, "cat-file", "-e", sha + "^{commit}"],
                capture_output=True,
            ).returncode
            if rc != 0:
                errors.append(f"source_commit 在 git 历史中不存在: {sha}")
    return errors


def selftest(root):
    try:
        head = subprocess.check_output(
            ["git", "-C", root, "rev-parse", "HEAD"], text=True, stderr=subprocess.DEVNULL
        ).strip()
    except (subprocess.CalledProcessError, FileNotFoundError) as exc:
        print(
            f"SELFTEST FAIL: 需要 git 仓库才能取 HEAD 作为 source_commit 样本（{exc}）",
            file=sys.stderr,
        )
        return 1
    today = datetime.date.today()
    good = (
        f"---\nstatus: active\nverified_at: {today}\n"
        f"review_after: {today + datetime.timedelta(days=90)}\nsource_commit: {head}\n---\n# ok\n"
    )
    cases = [
        ("valid", good, False),
        ("missing_field", good.replace("review_after:", "review_after_x:"), True),
        ("no_front_matter", "# no front matter\n", True),
        ("bad_date", good.replace(f"verified_at: {today}", "verified_at: 2026-13-40"), True),
        ("expired_active", good.replace(f"review_after: {today + datetime.timedelta(days=90)}", "review_after: 2020-01-01"), True),
        ("bad_status", good.replace("status: active", "status: wip"), True),
        ("missing_commit", good.replace(head, "deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"), True),
    ]
    failed = []
    with tempfile.TemporaryDirectory() as td:
        for name, text, expect_red in cases:
            path = os.path.join(td, name + ".md")
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)
            errs = validate(text, today, root=root)
            is_red = bool(errs)
            if is_red != expect_red:
                failed.append((name, expect_red, errs))
    if failed:
        for name, expect_red, errs in failed:
            print(f"SELFTEST FAIL: {name} expect_red={expect_red} errors={errs}", file=sys.stderr)
        return 1
    print(f"SELFTEST OK: 1 positive + {len(cases) - 1} negative cases (all red as expected)")
    return 0


def main():
    # 脚本位于 atl/scripts/tools/ ⇒ 主题目录 = 上溯三层；git 校验用主仓 toplevel。
    theme_root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    try:
        git_root = subprocess.check_output(
            ["git", "-C", theme_root, "rev-parse", "--show-toplevel"], text=True, stderr=subprocess.DEVNULL
        ).strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        git_root = theme_root
    ap = argparse.ArgumentParser()
    ap.add_argument("--file", default=os.path.join(theme_root, "TRAJECTORY.md"))
    ap.add_argument("--today", default=datetime.date.today().isoformat())
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest(git_root)
    try:
        text = open(args.file, encoding="utf-8").read()
    except OSError as exc:
        print(f"TRAJECTORY FAIL: 无法读取 {args.file}: {exc}", file=sys.stderr)
        return 1
    try:
        today = datetime.date.fromisoformat(args.today)
    except ValueError:
        print(f"TRAJECTORY FAIL: --today 非法日期: {args.today}（需 YYYY-MM-DD）", file=sys.stderr)
        return 1
    errors = validate(text, today, root=git_root)
    if errors:
        print(f"TRAJECTORY FAIL: {len(errors)} 项", file=sys.stderr)
        for err in errors:
            print("  - " + err, file=sys.stderr)
        return 1
    print(f"TRAJECTORY OK: {os.path.relpath(args.file, theme_root)} front-matter 有效且未过期 (today={args.today})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
