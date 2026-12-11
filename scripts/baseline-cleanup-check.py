#!/usr/bin/env python3
"""baseline-cleanup-check.py — 抬基线清件判据（S3 的「一条命令」）。

背景（`reports/upstream-divergence-plan-20261210.md` §4 S3）：抬到 7.5 时自动消失的本地件只有三项，
判据原来写成人话（「git grep -l wl2868c 只剩上游路径；dtbs_check 绿」）⇒ 7.5 发布那天得现编命令、
现判「删了没功能回退」。本脚本把三件的存在性判据固化，输出 **可删 / 须留 / 无本地件 / SKIP**。

三件（出处 = `reports/upstream-replacement-inventory-20261211.md` §1 K1/K2/K3，`versions/kernel-local-ledger.tsv` §1/§1b）：

  K1 wl2868c       本地 regulator 驱动 + binding（上游 regulator.git for-7.5 已收）
  K2 fastrpc       sm8750.dtsi 的 `qcom,non-secure-domain`（M10 已 Applied 6b032524be16）
  K3 M6 DSI-PHY    dsi_7nm_phy_enable() 里的 PLL_SYSTEM_MUXES 首次补写（维护者已给 R-b，等取件）

判据（每件两问）：
  A 我们的树里还有没有本地件？（有 / 无）
  B 上游参照里有没有等价物？（有 / 无；`--upstream <dir>` 或 `--upstream <repo>@<ref>` 用 git show，免建工作树）
组合：A有 B有 ⇒ **可删**；A有 B无 ⇒ **须留**；A无 ⇒ **无本地件**；B 未给 ⇒ **SKIP**。

用法：
  scripts/baseline-cleanup-check.py                       # 只判「本地件在不在」
  scripts/baseline-cleanup-check.py --upstream ~/elden-cache/wt/lts-74@v7.4-base
  scripts/baseline-cleanup-check.py --upstream <7.5 工作树>
  scripts/baseline-cleanup-check.py --selftest
退出码：0 = 给了判定（含「须留」）；1 = 有件判「可删」却没删（**该动手了**）；2 = 用法错。
  （「须留」不是失败——7.4 上三项都应「须留」；7.5 之后 K1/K2 应变「可删」才算门在动。）
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile


class DirReader:
    """工作树读取器。"""

    def __init__(self, root):
        self.root = root
        self.desc = root

    def exists(self, path):
        return os.path.exists(os.path.join(self.root, path))

    def text(self, path):
        try:
            return open(os.path.join(self.root, path), encoding="utf-8", errors="replace").read()
        except OSError:
            return ""


class GitReader:
    """`repo@ref` 读取器（git show，不落工作树——7.4/7.5 树各 2 GB，清件判据不值得为它建 worktree）。"""

    def __init__(self, repo, ref):
        self.repo, self.ref = repo, ref
        self.desc = "%s@%s" % (repo, ref)

    def exists(self, path):
        r = subprocess.run(["git", "-C", self.repo, "cat-file", "-e", "%s:%s" % (self.ref, path)],
                           capture_output=True)
        return r.returncode == 0

    def text(self, path):
        r = subprocess.run(["git", "-C", self.repo, "show", "%s:%s" % (self.ref, path)],
                           capture_output=True, text=True)
        return r.stdout if r.returncode == 0 else ""


def func_body(text, fname, max_lines=400):
    """粗糙但够用的函数体抽取：从 `fname(` 的定义行开始按花括号配平。"""
    lines = text.split("\n")
    start = None
    for i, l in enumerate(lines):
        if re.search(r"\b%s\s*\(" % re.escape(fname), l) and not l.rstrip().endswith(";"):
            start = i
            break
    if start is None:
        return ""
    depth, out = 0, []
    for l in lines[start:start + max_lines]:
        out.append(l)
        depth += l.count("{") - l.count("}")
        if depth == 0 and "{" in "".join(out):
            break
    return "\n".join(out)


def adsp_fastrpc_nonsecure(reader):
    """sm8750.dtsi 里 **ADSP** 的 fastrpc 节点是否带 `qcom,non-secure-domain`。

    不能只 grep 整文件：上游 7.4 的 CDSP fastrpc 节点本来就带该属性（`qcom,remote-pid = <5>`），
    grep 全文会把 K2 误判成「可删」。判据 = 在 `fastrpc {` 块内找 `label = "adsp"` 的那一块。
    """
    text = reader.text("arch/arm64/boot/dts/qcom/sm8750.dtsi")
    blocks = re.split(r"\bfastrpc\s*\{", text)[1:]
    for b in blocks:
        block = b.split("};")[0]
        if re.search(r'label\s*=\s*"adsp"', block):
            return "non-secure-domain" in block
    return False


def in_func(reader, path, fname, pat):
    return bool(re.search(pat, func_body(reader.text(path), fname)))


SPECS = [
    ("K1", "wl2868c regulator",
     lambda r: all(r.exists(p) for p in (
         "drivers/regulator/wl2868c-regulator.c",
         "Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml"))),
    ("K2", "fastrpc ADSP qcom,non-secure-domain", adsp_fastrpc_nonsecure),
    ("K3", "M6 DSI-PHY PLL_SYSTEM_MUXES 补写",
     lambda r: in_func(r, "drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c",
                       "dsi_7nm_phy_enable", r"PLL_SYSTEM_MUXES")),
]
UPSTREAM = {cid: fn for cid, _, fn in SPECS}


def classify(tree_reader, up_reader):
    rows = []
    for cid, name, has in SPECS:
        a = bool(has(tree_reader))
        if not a:
            rows.append((cid, name, "无本地件", "A=无"))
        elif up_reader is None:
            rows.append((cid, name, "SKIP", "A=有 / B=未给 --upstream"))
        else:
            b = bool(UPSTREAM[cid](up_reader))
            rows.append((cid, name, "可删" if b else "须留", "A=有 / B=%s" % ("有" if b else "无")))
    return rows


def main_check(tree, upstream):
    rows = classify(tree, upstream)
    w = max(len(r[1]) for r in rows)
    for cid, name, verdict, why in rows:
        print("  %-3s %-*s %-8s %s" % (cid, w, name, verdict, why))
    n = {v: sum(1 for r in rows if r[2] == v) for v in ("可删", "须留", "无本地件", "SKIP")}
    print("[cleanup] 可删=%d 须留=%d 无本地件=%d SKIP=%d" % (
        n["可删"], n["须留"], n["无本地件"], n["SKIP"]))
    if upstream is not None:
        print("[cleanup] B 侧参照 = %s" % upstream.desc)
    if n["可删"]:
        print("== 有 %d 件可删（上游已收）：按 ledger §1 同名行删本地件并跑 dtbs_check ==" % n["可删"])
        return 1
    if upstream is None:
        print("== SKIP：未给 --upstream，只报了「本地件在不在」（诚实 SKIP，不冒充可删）==")
        return 0
    print("== PASS：无件可删（本地件都还必要）==")
    return 0


def selftest():
    tmp = tempfile.mkdtemp(prefix="cleanup-")
    cases = bad = 0

    def w(root, rel, text):
        p = os.path.join(root, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w", encoding="utf-8").write(text)

    def want(cond, msg):
        nonlocal cases, bad
        cases += 1
        ok = bool(cond)
        bad += 0 if ok else 1
        print("[selftest] %-58s %s" % (msg, "PASS" if ok else "FAIL"))

    ours = os.path.join(tmp, "ours")
    up_none = os.path.join(tmp, "up_none")
    up_with = os.path.join(tmp, "up_with")
    w(ours, "drivers/regulator/wl2868c-regulator.c", "x")
    w(ours, "Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml", "x")
    w(ours, "arch/arm64/boot/dts/qcom/sm8750.dtsi",
      "\t\t\tfastrpc {\n\t\t\t\tlabel = \"cdsp\";\n\t\t\t\tqcom,non-secure-domain;\n\t\t\t};\n"
      "\t\t\tfastrpc {\n\t\t\t\tlabel = \"adsp\";\n\t\t\t\tqcom,non-secure-domain;\n\t\t\t};\n")
    w(ours, "drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c",
      "static int dsi_7nm_phy_enable(struct msm_dsi_phy *phy)\n{\n"
      "\twritel(0xc0, pll->phy->pll_base + REG_DSI_7nm_PHY_PLL_SYSTEM_MUXES);\n\treturn 0;\n}\n")
    w(up_none, "drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c",
      "static int dsi_7nm_phy_enable(struct msm_dsi_phy *phy)\n{\n\treturn 0;\n}\n")
    w(up_with, "drivers/regulator/wl2868c-regulator.c", "x")
    w(up_with, "Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml", "x")
    w(up_with, "arch/arm64/boot/dts/qcom/sm8750.dtsi",
      "\t\t\tfastrpc {\n\t\t\t\tlabel = \"cdsp\";\n\t\t\t\tqcom,non-secure-domain;\n\t\t\t};\n"
      "\t\t\tfastrpc {\n\t\t\t\tlabel = \"adsp\";\n\t\t\t\tqcom,non-secure-domain;\n\t\t\t};\n")
    w(up_with, "drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c",
      "static int dsi_7nm_phy_enable(struct msm_dsi_phy *phy)\n{\n"
      "\twritel(0xc0, x + REG_DSI_7nm_PHY_PLL_SYSTEM_MUXES);\n}\n")

    ro = DirReader(ours)
    want([x[2] for x in classify(ro, None)] == ["SKIP"] * 3, "未给 --upstream ⇒ 三件都 SKIP（不冒充可删）")
    want([x[2] for x in classify(ro, DirReader(up_none))] == ["须留"] * 3, "上游无等价物 ⇒ 三件都「须留」")
    want([x[2] for x in classify(ro, DirReader(up_with))] == ["可删"] * 3, "上游有等价物 ⇒ 三件都「可删」")

    w(ours, "arch/arm64/boot/dts/qcom/sm8750.dtsi",
      "\t\t\tfastrpc {\n\t\t\t\tlabel = \"cdsp\";\n\t\t\t\tqcom,non-secure-domain;\n\t\t\t};\n"
      "\t\t\tfastrpc {\n\t\t\t\tlabel = \"adsp\";\n\t\t\t};\n")
    r = {x[0]: x[2] for x in classify(ro, DirReader(up_with))}
    want(r["K2"] == "无本地件" and r["K1"] == "可删", "NEG：本地件被删 ⇒ K2 立刻变「无本地件」")

    w(ours, "drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c",
      "static void other(struct msm_dsi_phy *phy)\n{\n\twritel(0xc0, REG_DSI_7nm_PHY_PLL_SYSTEM_MUXES);\n}\n"
      "static int dsi_7nm_phy_enable(struct msm_dsi_phy *phy)\n{\n\treturn 0;\n}\n")
    r = {x[0]: x[2] for x in classify(ro, DirReader(up_with))}
    want(r["K3"] == "无本地件", "NEG：补写在别的函数里 ⇒ K3 不误判为本地件")

    # GitReader 与 DirReader 必须同判（造一个真 git 仓，防两条读取路径漂移）
    repo = os.path.join(tmp, "repo")
    os.makedirs(repo)
    subprocess.run(["git", "-C", repo, "init", "-q"], check=True)
    for cmd in (["config", "user.name", "t"], ["config", "user.email", "t@t"]):
        subprocess.run(["git", "-C", repo, *cmd], check=True)
    w(repo, "drivers/regulator/wl2868c-regulator.c", "x")
    subprocess.run(["git", "-C", repo, "add", "-A"], check=True)
    subprocess.run(["git", "-C", repo, "commit", "-qm", "base"], check=True)
    subprocess.run(["git", "-C", repo, "tag", "base"], check=True)
    gr = GitReader(repo, "base")
    want(gr.exists("drivers/regulator/wl2868c-regulator.c") and not gr.exists("nope.c"),
         "GitReader：存在性判据正确（有 / 无）")
    want([x[2] for x in classify(ro, gr)] == [x[2] for x in classify(ro, DirReader(repo))],
         "GitReader 与 DirReader 同判（两条读取路径不漂移）")
    print("== selftest %d/%d PASS ==" % (cases - bad, cases))
    shutil.rmtree(tmp, ignore_errors=True)
    return bad


def parse_upstream(spec):
    if os.path.isdir(spec):
        return DirReader(spec)
    if "@" in spec:
        repo, ref = spec.rsplit("@", 1)
        if os.path.isdir(repo):
            return GitReader(repo, ref)
    print("baseline-cleanup-check: --upstream 必须是目录或 <git-repo>@<ref>: %s" % spec, file=sys.stderr)
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tree", default=os.path.expanduser("~/elden-cache/wt/lts-74"))
    ap.add_argument("--upstream", default=None, help="上游参照：目录或 <git-repo>@<ref>；不给则 SKIP")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return 1 if selftest() else 0
    if not os.path.isdir(a.tree):
        print("baseline-cleanup-check: 树不存在: %s" % a.tree, file=sys.stderr)
        return 2
    up = None
    if a.upstream is not None:
        up = parse_upstream(a.upstream)
        if up is None:
            return 2
    return main_check(DirReader(a.tree), up)


if __name__ == "__main__":
    sys.exit(main())
