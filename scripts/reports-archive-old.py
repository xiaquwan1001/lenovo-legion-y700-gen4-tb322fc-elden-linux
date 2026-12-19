#!/usr/bin/env python3
"""reports-archive-old.py — 把超过 N 天的旧报告归档出 `reports/`（默认 dry-run）。

既有口径（2026-12-19 立，用户指令「旧报告归档和删除；超过两周的必须归档在默认检索不到的位置」）：
  - 选件：`reports/*.md`（不含 `README.md`），日期取文件名里的 `YYYYMMDD`；无日期件退化取该文件
    首次 `git add` 的提交日期，再退化才用 mtime。严格早于 `今天 - --days`（默认 14 天）才入选。
  - 落点：`archive/<今天YYYYMMDD>-reports-old/`（目录内放 `.ignore`，ripgrep 等默认检索跳过），
    同目录写 `ARCHIVE-MANIFEST.tsv`（原名/日期/龄期/字节/sha256/引用改写数）与 `README.md`。
  - 搬迁后把全仓 tracked 文本里的 `reports/<旧名>`（含 `../reports/` 等相对写法）改写为归档路径，
    保持旧指针可落地；相对链接按各文件所在目录重新计算（不靠字符串拼）。
  - 先验后搬：只处理非空、UTF-8 可读、有 `# ` 标题的报告；异常件跳过并列清单，不静默吞。
  - 不改 git 历史；回滚 = 按 MANIFEST 从 archive 移回 `reports/`（并用 git revert 恢复引用改写）。

用法：
  python3 scripts/reports-archive-old.py                  # dry-run：只打印将归档的篇数/字节/样本
  python3 scripts/reports-archive-old.py --days 14        # 换阈值（仍 dry-run）
  python3 scripts/reports-archive-old.py --apply          # 真搬（git mv + 引用改写 + 索引重生成）
  python3 scripts/reports-archive-old.py --check          # 校验归档账 ↔ 磁盘
  python3 scripts/reports-archive-old.py --selftest       # 临时目录内阴性对照
"""
import argparse
import collections
import datetime as dt
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPORTS = os.path.join(ROOT, "reports")
DATE_RE = re.compile(r"(20\d{6})")
# 匹配 reports/<name>.md，前置相对前缀单独捕获；负向 lookbehind 防把 xreports/ 误匹配
REF_RE = re.compile(r"(?<![A-Za-z0-9_.-])(?P<pre>(?:\.\./|\./)*)reports/(?P<name>[A-Za-z0-9_.+-]+\.md)")


def git(*args, cwd=ROOT):
    return subprocess.run(["git"] + list(args), cwd=cwd, capture_output=True, text=True)


def report_date(relpath, name, today, root=ROOT):
    m = DATE_RE.search(name)
    if m:
        try:
            return dt.datetime.strptime(m.group(1), "%Y%m%d").date()
        except ValueError:
            pass
    r = git("-C", root, "log", "--diff-filter=A", "--format=%cs", "--", relpath).stdout.strip().splitlines()
    if r:
        try:
            return dt.date.fromisoformat(r[0])
        except ValueError:
            pass
    return dt.datetime.fromtimestamp(os.path.getmtime(os.path.join(root, relpath))).date()


def classify(day, today, days):
    return day is not None and (today - day).days > days


def collect(days, today, reports_dir=REPORTS, root=ROOT):
    """返回 [(name, date, age_days, bytes)] 与 skipped [(name, reason)]。"""
    bind = []
    skipped = []
    for name in sorted(os.listdir(reports_dir)):
        if not name.endswith(".md") or name == "README.md":
            continue
        p = os.path.join(reports_dir, name)
        if not os.path.isfile(p):
            continue
        rel = os.path.relpath(p, root)
        day = report_date(rel, name, today, root)
        if not classify(day, today, days):
            continue
        try:
            data = open(p, "rb").read()
            txt = data.decode("utf-8")
        except (OSError, UnicodeDecodeError) as e:
            skipped.append((name, "不可读/非 UTF-8: %s" % e))
            continue
        if not data:
            skipped.append((name, "空文件"))
            continue
        if not re.search(r"^# ", txt, re.M):
            skipped.append((name, "缺 # 标题"))
            continue
        bind.append((name, day, (today - day).days, len(data)))
    return bind, skipped


def rewrite_refs(old_names, dest_rel, root=ROOT):
    """改写 tracked 文本里的 reports/<旧名> → archive dest；返回 (files_changed, refs_changed)."""
    old_set = set(old_names)
    tracked = git("-C", root, "ls-files", "-z").stdout.split("\0")
    files_changed = 0
    refs_changed = 0
    for rel in tracked:
        if not rel or rel.startswith((".pi/sessions/", ".git/", "SESSIONS/", "packaging/", "HISTORY/")):
            continue
        p = os.path.join(root, rel)
        try:
            st = os.stat(p)
            if st.st_size > 5 * 1024 * 1024:
                continue
            data = open(p, "rb").read()
        except OSError:
            continue
        if b"\0" in data[:4096]:
            continue
        try:
            txt = data.decode("utf-8")
        except UnicodeDecodeError:
            continue

        def repl(m):
            nonlocal refs_changed
            name = m.group("name")
            if name not in old_set:
                return m.group(0)
            refs_changed += 1
            pre = m.group("pre")
            target_root = os.path.join(root, dest_rel, name)
            if pre:
                return os.path.relpath(target_root, os.path.dirname(p))
            return dest_rel + "/" + name

        new = REF_RE.sub(repl, txt)
        if new != txt:
            with open(p, "w", encoding="utf-8") as f:
                f.write(new)
            files_changed += 1
    return files_changed, refs_changed


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def apply_archive(days, today, dest_rel=None, root=ROOT):
    reports_dir = os.path.join(root, "reports")
    if not os.path.isdir(reports_dir):
        raise SystemExit("reports/ 不存在")
    bind, skipped = collect(days, today, reports_dir, root)
    if not bind:
        print("没有超过 %d 天的旧报告；无需归档" % days)
        return 0
    if dest_rel is None:
        dest_rel = "archive/%s-reports-old" % today.strftime("%Y%m%d")
    dest = os.path.join(root, dest_rel)
    if os.path.exists(dest):
        raise SystemExit("归档目录已存在：%s（拒绝覆盖）" % dest_rel)
    os.makedirs(dest)

    orig_sha = {name: sha256(os.path.join(reports_dir, name)) for name, _d, _a, _b in bind}
    # 1) git mv
    for name, _d, _a, _b in bind:
        src = os.path.join(reports_dir, name)
        dst = os.path.join(dest, name)
        r = git("-C", root, "mv", os.path.relpath(src, root), os.path.relpath(dst, root))
        if r.returncode != 0:
            raise SystemExit("git mv 失败 %s: %s" % (name, r.stderr.strip()))
    # 2) 改写引用
    files_changed, refs_changed = rewrite_refs([b[0] for b in bind], dest_rel, root)
    # 3) 账 / 说明 / 默认检索屏蔽
    manifest = os.path.join(dest, "ARCHIVE-MANIFEST.tsv")
    with open(manifest, "w", encoding="utf-8") as f:
        f.write("name\tdate\tage_days\tbytes_orig\tsha256_orig\tsha256_after\n")
        for name, day, age, nbytes in bind:
            after = sha256(os.path.join(dest, name))
            f.write("%s\t%s\t%d\t%d\t%s\t%s\n" % (name, day.isoformat(), age, nbytes, orig_sha[name], after))
    with open(os.path.join(dest, "README.md"), "w", encoding="utf-8") as f:
        f.write("# 旧报告归档（截止 %s，>%d 天）\n\n" % (today.isoformat(), days))
        f.write("- 篇数：**%d**；原字节：**%d**；引用改写：**%d 处 / %d 个文件**。\n"
                % (len(bind), sum(b[3] for b in bind), refs_changed, files_changed))
        f.write("- 原位置 `reports/<name>` 已不存在；逐篇原名/日期/龄期/sha256 见 `ARCHIVE-MANIFEST.tsv`。\n")
        f.write("- 本目录默认不参与检索（`.ignore` 含 `*`）；需要查历史用 `rg --no-ignore %s ...` 或按 MANIFEST 查。\n" % dest_rel)
        f.write("- 规则：归档件只作沿革与证据，不得当作「当前结论」引用（当前结论以 `INDEX.md` / 角度层 SSOT 为准）。\n")
        if skipped:
            f.write("\n## 跳过未归档（需人工复核）\n\n")
            for n, why in skipped:
                f.write("- `%s` — %s\n" % (n, why))
    with open(os.path.join(dest, ".ignore"), "w", encoding="utf-8") as f:
        f.write("# 归档目录：默认检索跳过本目录全部内容\n*\n")
    # 4) 派生索引
    idx = os.path.join(root, "scripts", "reports-index.py")
    if os.path.isfile(idx):
        subprocess.run([sys.executable, idx], cwd=root, check=False)
    print("ARCHIVED %d 篇 -> %s；引用改写 %d 处 / %d 文件；跳过 %d 篇"
          % (len(bind), dest_rel, refs_changed, files_changed, len(skipped)))
    if skipped:
        for n, why in skipped:
            print("  SKIP %s — %s" % (n, why))
    return 0


def check(dest_rel, root=ROOT):
    dest = os.path.join(root, dest_rel)
    manifest = os.path.join(dest, "ARCHIVE-MANIFEST.tsv")
    if not os.path.isfile(manifest):
        print("FAIL: 缺 %s/ARCHIVE-MANIFEST.tsv" % dest_rel)
        return 1
    rows = [ln.rstrip("\n").split("\t") for ln in open(manifest, encoding="utf-8")][1:]
    bad = 0
    for r in rows:
        if len(r) < 6:
            print("FAIL: 账行坏 %r" % r)
            bad += 1
            continue
        name, sha_after = r[0], r[5]
        p = os.path.join(dest, name)
        if not os.path.isfile(p):
            print("FAIL: 归档缺件 %s" % name)
            bad += 1
            continue
        if os.path.exists(os.path.join(root, "reports", name)):
            print("FAIL: 原位置仍在 reports/%s" % name)
            bad += 1
        if sha256(p) != sha_after:
            print("FAIL: sha 不符 %s" % name)
            bad += 1
    print("CHECK %s: %d 行 / %d FAIL" % (dest_rel, len(rows), bad))
    return 1 if bad else 0


def selftest():
    tmp = tempfile.mkdtemp(prefix="reports-archive-selftest.")
    try:
        subprocess.run(["git", "init", "-q"], cwd=tmp, check=True)
        subprocess.run(["git", "config", "user.email", "selftest@example.invalid"], cwd=tmp, check=True)
        subprocess.run(["git", "config", "user.name", "selftest"], cwd=tmp, check=True)
        os.makedirs(os.path.join(tmp, "reports"))
        os.makedirs(os.path.join(tmp, "archive"))
        today = dt.date(2026, 12, 19)
        with open(os.path.join(tmp, "reports", "old-20261101.md"), "w") as f:
            f.write("# old\n")
        with open(os.path.join(tmp, "reports", "new-20261218.md"), "w") as f:
            f.write("# new\n")
        with open(os.path.join(tmp, "INDEX.md"), "w") as f:
            f.write("见 reports/old-20261101.md 与 reports/new-20261218.md\n")
        subprocess.run(["git", "add", "."], cwd=tmp, check=True)
        bind, skipped = collect(14, today, os.path.join(tmp, "reports"), tmp)
        assert [b[0] for b in bind] == ["old-20261101.md"], bind
        assert not skipped
        rc = apply_archive(14, today, "archive/20261219-reports-old", tmp)
        assert rc == 0
        assert not os.path.exists(os.path.join(tmp, "reports", "old-20261101.md"))
        assert os.path.exists(os.path.join(tmp, "reports", "new-20261218.md"))
        assert os.path.exists(os.path.join(tmp, "archive", "20261219-reports-old", "README.md"))
        txt = open(os.path.join(tmp, "INDEX.md")).read()
        assert "archive/20261219-reports-old/old-20261101.md" in txt
        assert "reports/new-20261218.md" in txt
        assert check("archive/20261219-reports-old", tmp) == 0
        print("SELFTEST OK（6 条断言）")
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--days", type=int, default=14)
    ap.add_argument("--today", default=dt.date.today().isoformat())
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--check", nargs="?", const="auto")
    ap.add_argument("--dest")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    today = dt.date.fromisoformat(a.today)
    if a.selftest:
        return selftest()
    if a.check:
        if a.check == "auto":
            cands = sorted(d for d in os.listdir(os.path.join(ROOT, "archive"))
                           if d.endswith("-reports-old"))
            if not cands:
                print("没有 archive/*-reports-old")
                return 0
            return max(check("archive/" + d) for d in cands)
        return check(a.check)
    if a.apply:
        return apply_archive(a.days, today, a.dest)
    bind, skipped = collect(a.days, today)
    print("DRY-RUN: >%d 天旧报告 %d 篇 / %d B；跳过 %d 篇；目标 archive/%s-reports-old/"
          % (a.days, len(bind), sum(b[3] for b in bind), len(skipped), today.strftime("%Y%m%d")))
    for n, d, age, nb in bind[:10]:
        print("  %s  %s  age=%dd  %dB" % (n, d, age, nb))
    if len(bind) > 10:
        print("  ... 其余 %d 篇" % (len(bind) - 10))
    for n, why in skipped:
        print("  SKIP %s — %s" % (n, why))
    return 0


if __name__ == "__main__":
    sys.exit(main())
