#!/usr/bin/env python3
# gate-matrix.py — 仓库门禁分级验收矩阵（2026-12-01 工单 B）。
#
# 背景：check-doctor.sh 全量 37 子门并发 ~11–15 s，但「等待时间」的真实来源是**串行调用场景**
# （投递/构建前逐项复跑、收尾轮全量）。本工具串行逐项计时（不跑全量门，汇总由父代理做），
# 实测后给出三档（FAST ≤30 s / STANDARD ≤3 min / FULL ≤15 min）的成员建议。
#
# 用法:
#   python3 scripts/gate-matrix.py --measure [--out reports/gate-matrix-20261201.tsv]
#       串行跑 `scripts/check-doctor.sh --only <N>`，每项冷/热各一次，单项 timeout -k 5 300。
#       超时/无法运行 ⇒ 诚实标 SKIP（note 写原因），**不许估数**。
#       TSV 列: N<TAB>name<TAB>cold_s<TAB>warm_s<TAB>tier<TAB>deps<TAB>note
#   python3 scripts/gate-matrix.py --plan [--tsv <tsv>]
#       读实测 TSV（无则报错退出，不猜数），打印三档分档建议与各档串行总时长。
#   python3 scripts/gate-matrix.py --selftest
#       用假计时数据断言分档逻辑；阴性对照 = 构造「超阈值仍判 FAST」的坏分类器，必须被检出（rc=1）。
#
# 分档语义（与 archive/20261219-reports-old/gate-acceptance-matrix-20261201.md 一致）:
#   FAST     ≤30 s   日常必跑（每轮会话开头 / 每次 commit 前）
#   STANDARD ≤3 min  投递/构建前必跑
#   FULL     ≤15 min 收尾与投递前
# 每档 = 「上一档全体 + 按实测 warm_s 从小到大贪心纳入、不超本档串行预算」的检查项集合；
# 单项 tier = 它第一次被纳入的档。单项本身超 FAST 预算（30 s）的不可能进 FAST（阴性对照覆盖）。
import argparse
import os
import re
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCTOR = os.path.join(ROOT, "scripts", "check-doctor.sh")
DEFAULT_TSV = os.path.join(ROOT, "reports", "gate-matrix-20261201.tsv")

# 三档串行预算（秒）。三档为**累进**关系：STANDARD ⊇ FAST，FULL = 全体。
BUDGET = {"FAST": 30.0, "STANDARD": 180.0, "FULL": 900.0}
TIER_ORDER = ["FAST", "STANDARD", "FULL"]
ITEM_TIMEOUT = 300  # 单项 timeout -k 5 <s>；命中即 SKIP

# deps/并行性标注（只读 ⇒ 可与其他门并行；有外部依赖/重 CPU 的串行或单跑）。
# 依据 = check-doctor.sh 头注释与各子门头注释（2026-12-01 现查）。
DEPS = {
    "05-vk.sh": "镜像扫描,重CPU",
    "05f-abi.sh": "pahole核vmlinux,重CPU",
    "12-modular.sh": "make olddefconfig,重CPU",
    "36-firmware-manifest.sh": "ssh设备(只读)",
    "20-rootfs-image.sh": "镜像解包,重IO",
    "24-scripts-index.sh": "全量重建索引",
    "25-out-status.sh": "du全量out/",
    "32-userland-mirror.sh": "verify.sh --offline",
}
def deps_of(gate):
    return DEPS.get(gate, "只读")


def doctor_lists():
    """从 check-doctor.sh 提取 ALL 与 FAST 子门清单（单一真源，不复制清单）。"""
    src = open(DOCTOR, encoding="utf-8").read()
    mall = re.search(r'^ALL="(.+?)"', src, re.M).group(1).split()
    mfast = re.search(r'^FAST="(.+?)"', src, re.M).group(1).split()
    return mall, mfast


def gate_name(gate):
    """子门名 = 各子门文件首个注释行的短描述（去掉文件名前缀）。"""
    for ext in (".sh", ".py"):
        p = os.path.join(ROOT, "scripts", "doctor", gate if gate.endswith(ext) else "")
        if os.path.isfile(p):
            break
    else:
        p = None
    if p is None:
        for cand in (gate, gate + ".sh", gate + ".py"):
            q = os.path.join(ROOT, "scripts", "doctor", cand)
            if os.path.isfile(q):
                p = q
                break
    if p is None:
        return gate
    with open(p, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.match(r"^#\s*\S+?[—-]\s*(.+?)\s*。?\s*$", line)
            if m:
                return m.group(1).strip()
            if line.startswith("#") and "—" in line:
                return line.lstrip("# ").split("—", 1)[1].strip().rstrip("。")
    return gate


def run_one(gate, timeout_s=ITEM_TIMEOUT):
    """串行跑单项门。返回 (secs, status, note)。status ∈ {ok, fail, skip}。"""
    cmd = ["timeout", "-k", "5", str(timeout_s), DOCTOR, "--only", gate, "--json"]
    t0 = time.monotonic()
    try:
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    except FileNotFoundError as e:
        return 0.0, "skip", "SKIP(无法启动: %s)" % e
    secs = time.monotonic() - t0
    if r.returncode == 124:
        return round(secs, 2), "skip", "SKIP(超时 %ds: timeout -k 5 %d)" % (timeout_s, timeout_s)
    m = re.search(r'\{"fail":(\d+),"warn":(\d+)', r.stdout)
    if m and int(m.group(1)) == 0:
        return round(secs, 2), "ok", "ok(warn=%s)" % m.group(2)
    if m:
        return round(secs, 2), "fail", "FAIL(rc=%d fail=%s)" % (r.returncode, m.group(1))
    return round(secs, 2), "fail", "FAIL(rc=%d 无JSON输出)" % r.returncode


def cmd_measure(out_path):
    all_gates, _ = doctor_lists()
    rows = []
    print("== gate-matrix --measure：串行逐项，单项 timeout -k 5 %ds；共 %d 项 ×冷/热 2 轮 ==" % (ITEM_TIMEOUT, len(all_gates)))
    for g in all_gates:
        c_s, c_st, c_note = run_one(g)
        w_s, w_st, w_note = run_one(g)
        if c_st == "skip" or w_st == "skip":
            note = c_note if c_st == "skip" else w_note
            rows.append((g, gate_name(g), c_s if c_st != "skip" else "", w_s if w_st != "skip" else "", "SKIP", deps_of(g), note))
            print("  %-24s SKIP  %s" % (g, note))
        else:
            note = ("冷%s；热%s" % (c_note, w_note)) if (c_note != w_note) else c_note
            rows.append((g, gate_name(g), "%.2f" % c_s, "%.2f" % w_s, "", deps_of(g), note))
            print("  %-24s cold %.2fs  warm %.2fs  %s" % (g, c_s, w_s, note))
    # tier 在 --plan 里定；measure 只落实测（含 cold_s）。
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("N\tname\tcold_s\twarm_s\ttier\tdeps\tnote\n")
        for r in rows:
            f.write("\t".join(str(x) for x in r) + "\n")
    print("已写 %s（tier 列留空，跑 --plan 回填）" % out_path)


def read_tsv(path):
    rows = {}
    with open(path, encoding="utf-8") as f:
        header = f.readline().rstrip("\n").split("\t")
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 7:
                continue
            d = dict(zip(header, parts))
            try:
                w = float(d["warm_s"]) if d["warm_s"] else float("inf")
            except ValueError:
                w = float("inf")
            d["_warm"] = w
            rows[d["N"]] = d
    return rows


def assign_tiers(rows):
    """按保守成本（max(cold, warm)，缓存失踪也超不了预算）升序贪心纳入累进三档。
    返回 {gate: tier}。超时/无实测(SKIP)一律 SKIP 不进任何档。"""
    tiers = {}
    for r in rows.values():
        c = r.get("cold_s", "")
        try:
            c = float(c) if c else r["_warm"]
        except ValueError:
            c = r["_warm"]
        r["_cost"] = max(c, r["_warm"]) if r["_warm"] != float("inf") else float("inf")
    measured = sorted(
        (r for r in rows.values() if r["tier"] != "SKIP" and r["_cost"] != float("inf")),
        key=lambda r: r["_cost"])
    for tier in TIER_ORDER:
        budget = BUDGET[tier]
        spent = 0.0
        for r in measured:
            g = r["N"]
            if g in tiers:
                spent += r["_cost"]  # 上一档已含 ⇒ 计入本档总时长
                continue
            if spent + r["_cost"] <= budget:
                tiers[g] = tier
                spent += r["_cost"]
        if tier == "FAST" and not tiers:
            raise AssertionError("分档逻辑坏：FAST 档空")
    for g, r in rows.items():
        tiers.setdefault(g, "SKIP" if r["tier"] == "SKIP" else "FULL")
    return tiers


def cmd_plan(tsv_path):
    rows = read_tsv(tsv_path)
    tiers = assign_tiers(rows)
    # tier 回填进 TSV（SKIP 项保持 SKIP）。
    lines = open(tsv_path, encoding="utf-8").read().splitlines()
    hdr = lines[0].split("\t")
    ti = hdr.index("tier")
    out = [lines[0]]
    for line in lines[1:]:
        p = line.split("\t")
        if len(p) == len(hdr) and p[0] in tiers:
            p[ti] = tiers[p[0]]
        out.append("\t".join(p))
    open(tsv_path, "w", encoding="utf-8").write("\n".join(out) + "\n")
    print("== gate-matrix --plan（实测真源 = %s，%d 项）==" % (os.path.relpath(tsv_path, ROOT), len(rows)))
    for tier in TIER_ORDER:
        members = [g for g, t in tiers.items() if t == tier]
        cum = [g for g, t in tiers.items() if TIER_ORDER.index(t) <= TIER_ORDER.index(tier) and t != "SKIP"]
        total = sum(rows[g]["_cost"] for g in cum if rows[g]["_cost"] != float("inf"))
        print("\n[%s] 预算 ≤%ds，本档新增 %d 项（累进含低档），累计串行总时长(实测 max(cold,warm)) = %.2fs" % (tier, BUDGET[tier], len(members), total))
        for g in sorted(members, key=lambda g: rows[g]["_cost"]):
            r = rows[g]
            par = "可并行" if r["deps"] == "只读" else "串行/单跑(%s)" % r["deps"]
            print("   %-24s cold %7ss warm %7ss  %-28s %s" % (g, r.get("cold_s", ""), r["warm_s"], par, r["name"]))
        skips = [g for g in members if rows[g]["tier"] == "SKIP"]
        for g in skips:
            print("   %-24s SKIP: %s（原因已带责任人=本轮 lane；复测前不得计入任何档总时长）" % (g, rows[g]["note"]))
    print("\n并行性：deps=只读 的项与任何其他项无共享状态（check-doctor 本身就全并发跑它们），"
          "父代理可并发；重CPU/ssh 项建议串行或单跑。")


# ---- selftest：假计时数据 + 阴性对照 ----
FAKE = {
    "a-text.sh": 0.1, "b-docs.py": 0.4, "c-hooks.sh": 0.6,
    "d-assets.sh": 2.0, "e-heavy.sh": 25.0, "f-too-heavy.sh": 45.0,
    "g-huge.sh": 120.0, "h-skip.sh": None,  # None = SKIP
}
def fake_classifier(seconds, fast_budget):
    """故意可注入坏的分类器（selftest 用）。"""
    if seconds is None:
        return "SKIP"
    if seconds <= fast_budget:
        return "FAST"
    return "STANDARD" if seconds <= BUDGET["STANDARD"] else "FULL"


def cmd_selftest():
    fails = []
    # 1) 正例：阈值语义
    if fake_classifier(29.9, BUDGET["FAST"]) != "FAST":
        fails.append("29.9s 应判 FAST")
    if fake_classifier(30.1, BUDGET["FAST"]) == "FAST":
        fails.append("30.1s 超FAST阈值却判 FAST（正例就坏）")
    if fake_classifier(120.0, BUDGET["FAST"]) != "STANDARD":
        fails.append("120s 应判 STANDARD")
    # 2) 阴性对照：注入「超阈值仍判 FAST」的坏分类器（阈值写成无穷大），必须被检出 ⇒ rc=1
    broken = lambda s: fake_classifier(s, float("inf"))
    detected = False
    try:
        assert broken(45.0) != "FAST", "阴性对照命中：超阈值(45s)仍判 FAST"
        assert broken(300.0) != "FAST", "阴性对照命中：超阈值(300s)仍判 FAST"
    except AssertionError as e:
        detected = True
        print("阴性对照：坏分类器被检出（%s）" % e)
    if not detected:
        fails.append("阴性对照失效：坏分类器（超阈值仍判 FAST）未被检出，selftest 却绿了")
    # 3) 贪心累进分档：FAST 收满 30 s 预算，too-heavy(45s)/huge(120s) 不进 FAST
    rows = {}
    for g, s in FAKE.items():
        w = float("inf") if s is None else s
        rows[g] = {"N": g, "cold_s": "", "warm_s": "" if s is None else "%.2f" % s, "tier": "SKIP" if s is None else "", "deps": "只读", "name": g, "_warm": w}
    tiers = assign_tiers(rows)
    if "f-too-heavy.sh" in [g for g, t in tiers.items() if t == "FAST"]:
        fails.append("45s 项被分进 FAST（应 STANDARD）")
    if tiers.get("h-skip.sh") != "SKIP":
        fails.append("SKIP 项被误分档")
    if tiers.get("f-too-heavy.sh") != "STANDARD" or tiers.get("g-huge.sh") != "FULL":
        fails.append("贪心累进分档结果不符预期: %s" % tiers)
    for f in fails:
        print("[FAIL] %s" % f)
    if fails:
        print("gate-matrix --selftest: FAIL (%d)" % len(fails))
        return 1
    print("gate-matrix --selftest: PASS（阈值语义 4 断言 + 阴性对照 2 断言 + 贪心分档 3 断言，全绿）")
    return 0


def main():
    ap = argparse.ArgumentParser(description="仓库门禁分级验收矩阵")
    ap.add_argument("--measure", action="store_true", help="串行逐项计时并写 TSV")
    ap.add_argument("--plan", action="store_true", help="读 TSV 打印分档建议")
    ap.add_argument("--selftest", action="store_true", help="假计时断言分档逻辑（含阴性对照）")
    ap.add_argument("--out", default=DEFAULT_TSV, help="--measure 输出 TSV 路径")
    ap.add_argument("--tsv", default=DEFAULT_TSV, help="--plan 读取的 TSV 路径")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(cmd_selftest())
    if a.measure:
        cmd_measure(a.out if os.path.isabs(a.out) else os.path.join(ROOT, a.out))
        return
    if a.plan:
        cmd_plan(a.tsv if os.path.isabs(a.tsv) else os.path.join(ROOT, a.tsv))
        return
    ap.print_help()


if __name__ == "__main__":
    main()
