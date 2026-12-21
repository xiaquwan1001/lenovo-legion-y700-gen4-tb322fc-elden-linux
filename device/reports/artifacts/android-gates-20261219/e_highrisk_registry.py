#!/usr/bin/env python3
"""e_highrisk_registry.py — E-HIGHRISK-REGISTRY 最小草案（只读、纯主机）。

目的：把不可逆高危动作登记成机读表；触发前必须命中「已阅读规定文档 + 已给 receipt」，
否则 FAIL 阻止执行。防的是 2026-12-18：`scripts/t2-stock-lun45.sh`（自带全 LUN 覆写）
+ 原厂 rawprogram/patch0 + `fastboot -w` + `--set-active` 连续执行而全程无门
（reports/android-linux-destroyed-20261218.md:10-14,138-147；L3 §4 R1/R2）。

登记表（内置 5 条，对应 12-18 报告 §6 第 5 条）：
  HR-001 scripts/t2-stock-lun45.sh
  HR-002 rawprogram*.xml + patch*.xml 组合（qdl 全量线刷）
  HR-003 fastboot ... -w / --wipe / erase
  HR-004 fastboot ... --set-active
  HR-005 qdl ... write

子命令：
  list
  check --cmd STRING [--receipt FILE]     或 check --cmd-file FILE [--receipt FILE]
  --selftest

receipt 文件（key=value；必须 5 段全非空，risk_id 命中，cmd_sha256 精确匹配）：
  risk_id=HR-003
  cmd_sha256=<sha256（对实际命令行字符串）>
  docs_read=RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md§S2§S3,PITFALLS#673,#706
  evidence=<备份/回执路径>
  approver=<人>

rc 0 = PASS（不命中高危，或命中且 receipt 有效）
rc 1 = FAIL（命中高危但无/坏 receipt；缺少规定文档阅读收据）
rc 3 = SKIP（空夹具：空命令行/空 cmd-file/空 registry，不许当 PASS）
rc 2 = 用法错

草案壳未完成（TODO）：
  - 未接 .pi/AGENT-OPS 执行链 / device-job.sh pre / lib-fastboot.sh（只在报告给接线点）；
  - receipt 未与 upstream-gate receipt 共用格式（可后续统一）；
  - 不真正阻断命令（调用方必须把 rc!=0 当硬阻断）。
"""
import argparse
import hashlib
import os
import re
import sys
import tempfile

REGISTRY = [
    {
        "id": "HR-001",
        "title": "t2-stock-lun45.sh 原厂全 LUN 线刷",
        "patterns": [r"scripts/t2-stock-lun45\.sh\b"],
        "docs": "RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md §S2/§S3；PITFALLS #673/#706；reports/android-linux-destroyed-20261218.md",
    },
    {
        "id": "HR-002",
        "title": "rawprogram*.xml + patch*.xml（qdl 全量线刷包）",
        "patterns": [r"rawprogram[^\s]*\.xml[\s\S]*patch[^\s]*\.xml", r"patch[^\s]*\.xml[\s\S]*rawprogram[^\s]*\.xml"],
        "docs": "RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md §S2/§S3；PITFALLS #673/#706；reports/android-linux-destroyed-20261218.md",
    },
    {
        "id": "HR-003",
        "title": "fastboot -w / --wipe / erase",
        "patterns": [r"\bfastboot\b[^\n]*\s(?:-w|--wipe|erase)(?:\s|$)"],
        "docs": "RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md §S2/§S3；PITFALLS #673/#706；reports/android-linux-destroyed-20261218.md:44-57",
    },
    {
        "id": "HR-004",
        "title": "fastboot --set-active（搬 type GUID，非幂等）",
        "patterns": [r"\bfastboot\b[^\n]*--set-active\b"],
        "docs": "archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md；PITFALLS #673/#706；scripts/gpt-slot-flip-active.py 头注",
    },
    {
        "id": "HR-005",
        "title": "qdl write（裸 EDL 写分区）",
        "patterns": [r"\bqdl\b[^\n]*\bwrite\b"],
        "docs": "RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md §S2/§S3；PITFALLS #669/#675/#673",
    },
]


def match_risks(cmd):
    hits = []
    for r in REGISTRY:
        for p in r["patterns"]:
            if re.search(p, cmd, re.IGNORECASE):
                hits.append(r)
                break
    return hits


def parse_receipt(path):
    out = {}
    if not path or not os.path.exists(path) or os.path.getsize(path) == 0:
        return out
    for line in open(path, encoding="utf-8"):
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if "=" in s:
            k, v = s.split("=", 1)
            out[k.strip()] = v.strip()
    return out


def evaluate(cmd, receipt_path):
    if not cmd or not cmd.strip():
        return "SKIP", ["SKIP 空命令行（空夹具）"]
    hits = match_risks(cmd)
    if not hits:
        return "PASS", ["PASS 未命中高危登记表"]
    need = []
    for r in hits:
        need.append("%s %s —— 必读：%s" % (r["id"], r["title"], r["docs"]))
    rc = parse_receipt(receipt_path)
    cmd_sha = hashlib.sha256(cmd.strip().encode("utf-8")).hexdigest()
    fails = []
    for r in hits:
        if rc.get("risk_id") != r["id"]:
            fails.append("缺少 receipt 或 risk_id 不匹配（期望 %s）" % r["id"])
            continue
        if rc.get("cmd_sha256") != cmd_sha:
            fails.append("receipt cmd_sha256 与当前命令不符")
        for k in ("docs_read", "evidence", "approver"):
            if not rc.get(k, "").strip():
                fails.append("receipt 缺字段/为空：%s" % k)
    if fails:
        return "FAIL", ["FAIL " + x for x in fails] + need
    return "PASS", ["PASS 高危已登记且 receipt 有效（cmd_sha256=%s…）" % cmd_sha[:12]] + need


def selftest():
    d = tempfile.mkdtemp(prefix="ehr-")
    def w(name, text):
        p = os.path.join(d, name)
        with open(p, "w", encoding="utf-8") as f:
            f.write(text)
        return p

    cmd_w = "fastboot -s HA2EXB0E -w"
    receipt_ok = w("r_ok.kv",
                   "risk_id=HR-003\ncmd_sha256=%s\ndocs_read=RUNBOOK §S2/§S3,PITFALLS #673/#706\nevidence=backup/android-restore/gpt\napprover=user\n"
                   % hashlib.sha256(cmd_w.encode()).hexdigest())
    receipt_wrong = w("r_wrong.kv",
                      "risk_id=HR-003\ncmd_sha256=%s\ndocs_read=x\nevidence=y\napprover=user\n"
                      % ("0" * 64))
    receipt_missing_field = w("r_miss.kv",
                              "risk_id=HR-003\ncmd_sha256=%s\ndocs_read=x\nevidence=\napprover=\n"
                              % hashlib.sha256(cmd_w.encode()).hexdigest())
    empty_file = w("empty.txt", "")

    cases = [
        ("正例-良性命令 fastboot devices", "PASS", evaluate("fastboot devices", None)),
        ("正例-良性命令 git status", "PASS", evaluate("git status --short", None)),
        ("正例-预检工具不算高危", "PASS",
         evaluate("python3 scripts/rawprogram-preflight.py rawprogram0.xml", None)),
        ("反例-fastboot -w 无 receipt", "FAIL", evaluate(cmd_w, None)),
        ("反例-fastboot --set-active 无 receipt", "FAIL", evaluate("fastboot -s HA2EXB0E --set-active=a", None)),
        ("反例-bash t2-stock-lun45.sh 无 receipt", "FAIL", evaluate("bash scripts/t2-stock-lun45.sh", None)),
        ("反例-qdl write 无 receipt", "FAIL", evaluate("qdl -s ufs loader.melf write 0/0 x.img", None)),
        ("反例-rawprogram+patch 无 receipt", "FAIL", evaluate("qdl -s ufs l.melf rawprogram0.xml patch0.xml", None)),
        ("反例-receipt cmd_sha 不符", "FAIL", evaluate(cmd_w, receipt_wrong)),
        ("反例-receipt 缺字段", "FAIL", evaluate(cmd_w, receipt_missing_field)),
        ("正例-receipt 有效放行", "PASS", evaluate(cmd_w, receipt_ok)),
        ("空夹具-空命令", "SKIP", evaluate("", None)),
    ]
    failed = 0
    for name, want, (got, lines) in cases:
        ok = got == want
        print("  [%s] %-38s expect=%-4s got=%-4s" % ("ok" if ok else "FAIL", name, want, got))
        for l in lines[:2]:
            print("         %s" % l)
        if not ok:
            failed += 1

    # 空 cmd-file ⇒ SKIP
    got, _ = evaluate(open(empty_file).read(), None)
    if got == "SKIP":
        print("  [ok]   空夹具-空 cmd-file 映射 SKIP")
    else:
        print("  [FAIL] 空夹具-空 cmd-file got=%s" % got)
        failed += 1

    if failed:
        print("SELFTEST FAIL: %d case(s)" % failed)
        return 1
    print("SELFTEST OK: %d cases (good=PASS bad=FAIL empty=SKIP)" % (len(cases) + 1))
    return 0


def main():
    ap = argparse.ArgumentParser(description="E-HIGHRISK-REGISTRY 草案")
    sub = ap.add_subparsers(dest="sub")
    sub.add_parser("list")
    c = sub.add_parser("check")
    c.add_argument("--cmd")
    c.add_argument("--cmd-file")
    c.add_argument("--receipt")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if a.sub == "list":
        for r in REGISTRY:
            print("%s  %-44s docs=%s" % (r["id"], r["title"], r["docs"]))
        return 0
    if a.sub == "check":
        cmd = a.cmd
        if a.cmd_file:
            if not os.path.exists(a.cmd_file) or os.path.getsize(a.cmd_file) == 0:
                print("SKIP 空夹具/文件缺失：%s" % a.cmd_file)
                return 3
            cmd = open(a.cmd_file, encoding="utf-8").read()
        verdict, lines = evaluate(cmd or "", a.receipt)
        for l in lines:
            print(l)
        return {"PASS": 0, "FAIL": 1, "SKIP": 3}[verdict]
    print("用法：list | check --cmd STRING [--receipt FILE] | check --cmd-file FILE | --selftest")
    return 2


if __name__ == "__main__":
    sys.exit(main())
