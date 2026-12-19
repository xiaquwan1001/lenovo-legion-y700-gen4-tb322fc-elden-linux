#!/usr/bin/env python3
"""e_post_state.py — E-POST-STATE 最小草案（只读、纯主机）。

目的：写盘/重启后，用**声明的落地判据**核对实际观测；判据不成立 ⇒ FAIL 并写 blocker
标记（供 handoff/next-step 消费：未收口不得推进）。防的是 2026-12-18：
  * t2-stock-lun45.sh 自判失败被吞后下一动作继续（reports/android-linux-destroyed-20261218.md:104-107）；
  * 设备落 fastboot/离线仍未判就交接下一会话继续写（同报告:114-119）；
  * E-I 观察只写到 +14 s、无 post/result.txt 就被当进展（reports/android-aslot-rawdump-rootcause-20261218.md:83-88）。

夹具语法（key=value，一行一项；`#` 注释与空行忽略）：
  --expect FILE   写前声明的期望：key=value
  --actual FILE   写后实测：key=value
  --blocker-out FILE  可选：FAIL 时写「未收口」标记（含缺失/不等项）
  rc 0 = PASS（所有声明 key 在 actual 中存在且相等）
  rc 1 = FAIL（期望 key 在 actual 缺 / 值不等 / 声明了期望但没有 actual）
  rc 3 = SKIP（空夹具：expect 缺失或为空 —— SKIP ≠ 可推进，接线方须仍阻断 next step）
  rc 2 = 用法错

草案壳未完成（TODO）：
  - 不采集设备读数（调用方/device-job judge 先把实际值落成 key=value 文件）；
  - 未接 handoff brief 生成器 / taskboard acceptance / close-txn.sh。
"""
import argparse
import os
import sys
import tempfile

VERDICT_RC = {"PASS": 0, "FAIL": 1, "SKIP": 3}


def read_kv(path):
    out = {}
    if not path or not os.path.exists(path) or os.path.getsize(path) == 0:
        return out
    for i, line in enumerate(open(path, encoding="utf-8"), 1):
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if "=" not in s:
            raise ValueError("第 %d 行不是 key=value：%r" % (i, s))
        k, v = s.split("=", 1)
        out[k.strip()] = v.strip()
    return out


def evaluate(expect_path, actual_path):
    exp = read_kv(expect_path)
    if not exp:
        return "SKIP", ["SKIP 没有声明任何期望判据（空夹具；空夹具不判通过）"]
    act = read_kv(actual_path)
    lines, fails = [], []
    if not act:
        fails.append("声明了 %d 条期望但 actual 缺失/为空 ⇒ 写后状态未判" % len(exp))
    for k, want in exp.items():
        if k not in act:
            fails.append("缺实测项 %s（期望 %s）" % (k, want))
        elif act[k] != want:
            fails.append("判据不符 %s: expect=%s actual=%s" % (k, want, act[k]))
        else:
            lines.append("OK   %s=%s" % (k, want))
    if fails:
        return "FAIL", ["FAIL " + x for x in fails] + lines
    return "PASS", lines + ["PASS 全部 %d 条写后判据成立" % len(exp)]


def selftest():
    d = tempfile.mkdtemp(prefix="epost-")
    def w(name, text):
        p = os.path.join(d, name)
        with open(p, "w", encoding="utf-8") as f:
            f.write(text)
        return p

    e_ok = w("e_ok.kv", "# 正例\ncurrent_slot=a\ngpt0_sha=abc123\n")
    a_ok = w("a_ok.kv", "current_slot=a\ngpt0_sha=abc123\n")
    a_bad = w("a_bad.kv", "current_slot=b\ngpt0_sha=abc123\n")
    a_miss = w("a_miss.kv", "current_slot=a\n")
    e_empty = w("e_empty.kv", "")
    a_empty = w("a_empty.kv", "")
    # 12-18 形态：期望「设备回 Linux _b + adb 枚举」，实测只有 fastboot / 空
    e_1218 = w("e_1218.kv", "adb_HA2EXB0E=device\nlinux_boot_id_changed=1\n")
    a_1218 = w("a_1218.kv", "adb_HA2EXB0E=none\nfastboot_HA2EXB0E=fastboot\n")

    cases = [
        ("正例-全部判据成立", "PASS", evaluate(e_ok, a_ok)),
        ("反例-值不符", "FAIL", evaluate(e_ok, a_bad)),
        ("反例-actual 缺 key", "FAIL", evaluate(e_ok, a_miss)),
        ("反例-12-18 落 fastboot 未达判据", "FAIL", evaluate(e_1218, a_1218)),
        ("反例-有期望但 actual 空", "FAIL", evaluate(e_ok, a_empty)),
        ("空夹具-空 expect 必须 SKIP", "SKIP", evaluate(e_empty, a_ok)),
        ("空夹具-两者皆空", "SKIP", evaluate(e_empty, a_empty)),
    ]
    failed = 0
    for name, want, (got, lines) in cases:
        ok = got == want
        print("  [%s] %-36s expect=%-4s got=%-4s" % ("ok" if ok else "FAIL", name, want, got))
        for l in lines[:2]:
            print("         %s" % l)
        if not ok:
            failed += 1

    # blocker 写出行为
    bpath = os.path.join(d, "blocker.txt")
    verdict, lines = evaluate(e_ok, a_bad)
    if verdict == "FAIL":
        with open(bpath, "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    if os.path.exists(bpath) and os.path.getsize(bpath) > 0:
        print("  [ok]   blocker 文件写出行为")
    else:
        print("  [FAIL] blocker 文件未写出")
        failed += 1

    if failed:
        print("SELFTEST FAIL: %d case(s)" % failed)
        return 1
    print("SELFTEST OK: %d cases (good=PASS bad=FAIL empty=SKIP)" % len(cases))
    return 0


def main():
    ap = argparse.ArgumentParser(description="E-POST-STATE 草案")
    ap.add_argument("--expect")
    ap.add_argument("--actual")
    ap.add_argument("--blocker-out")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.expect:
        print("用法：--expect FILE --actual FILE [--blocker-out FILE] | --selftest")
        return 2
    try:
        verdict, lines = evaluate(a.expect, a.actual)
    except Exception as ex:
        print("ERROR %s" % ex)
        return 2
    for l in lines:
        print(l)
    if verdict == "FAIL" and a.blocker_out:
        with open(a.blocker_out, "w", encoding="utf-8") as f:
            f.write("BLOCKED: post-state 判据不成立，禁止 next step / handoff 推进\n")
            for l in lines:
                if l.startswith("FAIL "):
                    f.write(l + "\n")
    return VERDICT_RC[verdict]


if __name__ == "__main__":
    sys.exit(main())
