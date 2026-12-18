#!/usr/bin/env python3
"""47-single-dm.py — check-doctor §47：只能有一个 display manager，且必须是 greetd。

立此节的原因（2026-12-04 用户报「设备进 phosh 锁屏后自己关掉、重新上电」）：
  gdm3/gdm 与 greetd 同时启用并抢 seat0/tty7，GDM 的 greeter GNOME Shell 起不来
  （`org.gnome.Shell@gdm.service: Failed with result 'protocol'`），GDM 内部每 1–2 s
  respawn 一轮 ⇒ 会话反复建拆（各 boot 16–24 次 `gnome-session-shutdown`）。
  屏幕表现为「进了锁屏又被关掉」。既有判据（phoc=1 / --failed=0 / card0 connected）
  在抖动结束后**全部成立** ⇒ 判据成立但状态是坏的。本门补上「谁占着 display-manager」。

判据（全部只读，两档）：
  A 静态（不需设备）：
    A1 `scripts/check-doctor.sh` 的 ALL 含 §47
    A2 本仓 `packaging/elden-userland/services.tsv` 里 gdm 必须是 mask/absent 口径
       （该文件登记「我们启用哪些服务」；gdm 不在清单里就不该被启用）
  B 设备（一次只读 ssh；不可达 ⇒ 诚实 SKIP）：
    B1 `systemctl is-enabled display-manager` 解析到的 unit 文件名必须含 `greetd`
    B2 `gdm` 与 `gdm3` 两个 unit 的 is-enabled 必须是 `masked` 或 `disabled`
    B3 `pgrep -xc gdm3` == 0 且桌面合成器进程唯一：`phoc`（Phosh）或 `deniald`（Denial）二选一恰好 1（两者同存也是红）
    B4 最近 90 s 内 `gdm-greeter` / `gnome-session-shutdown` 命中 0 次（无抖动）

用法：
  scripts/doctor/47-single-dm.py                 # 人读
  scripts/doctor/47-single-dm.py --selftest      # 反作弊（桩数据，零设备）
  scripts/doctor/47-single-dm.py --no-selftest
环境变量：ROOT（仓库根）、SINGLE_DM_HOST（默认 root@192.168.7.1，自检用）
"""
import os
import re
import subprocess
import sys

SELFDIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get("ROOT") or os.path.dirname(os.path.dirname(SELFDIR))
HOST = os.environ.get("SINGLE_DM_HOST", "root@192.168.7.1")


def ok(m):
    print("  [ok]   %s" % m)


def bad(m):
    print("  [FAIL] %s" % m)


def warnf(m):
    print("  [warn] %s" % m)


def section(t):
    print("\n== %s ==" % t)


def sh(cmd, timeout=60):
    """在设备上跑只读命令；失败返回 None。"""
    try:
        p = subprocess.run(
            ["ssh", "-o", "ConnectTimeout=8", "-o", "BatchMode=yes", HOST, cmd],
            capture_output=True, text=True, timeout=timeout,
        )
        if p.returncode != 0:
            return None
        return p.stdout
    except Exception:
        return None


# ---------------- 判定本体（纯函数，便于 --selftest 打桩） ----------------
def judge(facts):
    """facts: dict(enabled_display_manager, enabled_gdm, enabled_gdm3,
                   gdm3_procs, phoc_procs, churn_90s)
    返回 [(level, message)]，level in {ok, fail}"""
    out = []
    dm = (facts.get("enabled_display_manager") or "").strip()
    if "greetd" in dm:
        out.append(("ok", "display-manager ⇒ %s" % dm))
    else:
        out.append(("fail", "display-manager ⇒ %r（必须是 greetd）" % dm))

    for u in ("gdm", "gdm3"):
        v = (facts.get("enabled_" + u) or "").strip()
        if v in ("masked", "disabled", "not-found"):
            out.append(("ok", "%s is-enabled = %s" % (u, v)))
        else:
            out.append(("fail", "%s is-enabled = %s（必须 masked/disabled）" % (u, v)))

    try:
        g = int(facts.get("gdm3_procs") or 0)
    except ValueError:
        g = -1
    if g == 0:
        out.append(("ok", "gdm3 进程 = 0"))
    else:
        out.append(("fail", "gdm3 进程 = %s（应当为 0）" % facts.get("gdm3_procs")))

    try:
        ph = int(facts.get("phoc_procs") or 0)
    except ValueError:
        ph = -1
    try:
        dn = int(facts.get("deniald_procs") or 0)
    except ValueError:
        dn = -1
    if ph >= 0 and dn >= 0 and ph + dn == 1:
        which = "phoc" if ph == 1 else "deniald"
        out.append(("ok", "桌面合成器 %s 进程 = 1（桌面归属唯一）" % which))
    else:
        out.append(("fail", "桌面合成器进程 phoc=%s deniald=%s（应恰好一个=1）"
                    % (facts.get("phoc_procs"), facts.get("deniald_procs"))))

    try:
        c = int(facts.get("churn_90s") or 0)
    except ValueError:
        c = -1
    if c == 0:
        out.append(("ok", "90 s 内无 DM 会话抖动"))
    else:
        out.append(("fail", "90 s 内 DM 会话抖动 %d 次（gdm-greeter/gnome-session-shutdown）" % c))
    return out


# ---------------- A 静态 ----------------
def static_a():
    section("47. 单一 display manager（gdm 必须 masked，桌面由 greetd 起）")
    doc = os.path.join(ROOT, "scripts", "check-doctor.sh")
    try:
        txt = open(doc, encoding="utf-8", errors="replace").read()
    except OSError:
        bad("scripts/check-doctor.sh 读不到")
        return
    if re.search(r"\b47\b", txt):
        ok("check-doctor ALL 含 §47")
    else:
        bad("check-doctor ALL 未登记 §47")

    svc = os.path.join(ROOT, "packaging", "elden-userland", "services.tsv")
    try:
        lines = open(svc, encoding="utf-8", errors="replace").read().splitlines()
    except OSError:
        warnf("SKIP：packaging/elden-userland/services.tsv 缺失，未核服务清单")
        return
    body = [l for l in lines if l and not l.startswith("#")]
    gdm_rows = [l for l in body if re.match(r"^gdm3?\b", l)]
    greetd_rows = [l for l in body if re.match(r"^greetd\b", l)]
    if not greetd_rows:
        bad("services.tsv 未登记 greetd")
    else:
        ok("services.tsv 登记 greetd（会话入口）")
    if gdm_rows:
        # 允许登记，但必须是 mask 口径
        if any("mask" in l for l in gdm_rows):
            ok("services.tsv 里 gdm 为 mask 口径")
        else:
            bad("services.tsv 登记了 gdm 但未标注 mask ⇒ 装包会再抢 display-manager")
    else:
        ok("services.tsv 未登记 gdm（不会被我们启用）")


# ---------------- B 设备 ----------------
def probe_device():
    script = (
        "echo 'dm='$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null); "
        "echo 'gdm='$(systemctl is-enabled gdm 2>&1); "
        "echo 'gdm3='$(systemctl is-enabled gdm3 2>&1); "
        "echo 'gdm3procs='$(pgrep -xc gdm3 2>/dev/null; :); "
        "echo 'phoc='$(pgrep -x phoc | wc -l); "
        "echo 'deniald='$(pgrep -xc deniald 2>/dev/null; :); "
        "echo 'churn='$(journalctl -b 0 --since '-90s' --no-pager 2>/dev/null "
        "| grep -cE 'gdm-greeter|gnome-session-shutdown'); "
    )
    out = sh(script, timeout=90)
    if not out:
        return None
    facts = {}
    for line in out.splitlines():
        if "=" not in line:
            continue
        k, v = line.split("=", 1)
        k = k.strip()
        v = v.strip()
        if k == "dm":
            facts["enabled_display_manager"] = v
        elif k == "gdm":
            facts["enabled_gdm"] = v
        elif k == "gdm3":
            facts["enabled_gdm3"] = v
        elif k == "gdm3procs":
            facts["gdm3_procs"] = v
        elif k == "phoc":
            facts["phoc_procs"] = v
        elif k == "deniald":
            facts["deniald_procs"] = v
        elif k == "churn":
            facts["churn_90s"] = v
    return facts


def device_b(facts):
    res = judge(facts)
    for level, msg in res:
        (ok if level == "ok" else bad)(msg)


# ---------------- 反作弊 ----------------
def selftest():
    n = 0
    fail = 0

    def chk(name, cond):
        nonlocal n, fail
        n += 1
        if cond:
            print("  ok   %s" % name)
        else:
            print("  FAIL %s" % name)
            fail += 1

    healthy = {
        "enabled_display_manager": "/usr/lib/systemd/system/greetd.service",
        "enabled_gdm": "masked", "enabled_gdm3": "masked",
        "gdm3_procs": "0", "phoc_procs": "1", "deniald_procs": "0", "churn_90s": "0",
    }
    res = judge(healthy)
    chk("健康桩全 ok", all(l == "ok" for l, _ in res) and len(res) == 6)
    healthy_dn = dict(healthy, phoc_procs="0", deniald_procs="1")
    chk("健康桩（Denial）全 ok", all(l == "ok" for l, _ in judge(healthy_dn)))

    # 每条判据单独打坏都必须红
    for key, val, label in [
        ("enabled_display_manager", "/usr/lib/systemd/system/gdm3.service", "dm 指向 gdm3"),
        ("enabled_gdm", "enabled", "gdm enabled"),
        ("enabled_gdm3", "alias", "gdm3 alias"),
        ("gdm3_procs", "1", "gdm3 进程存活"),
        ("phoc_procs", "2", "phoc 两个"),
        ("phoc_procs", "0", "phoc 缺失"),
        ("churn_90s", "12", "仍有抖动"),
    ]:
        f = dict(healthy)
        f[key] = val
        r = judge(f)
        chk("打坏 %s(%s) ⇒ 红" % (label, val), any(l == "fail" for l, _ in r))
    both = dict(healthy, phoc_procs="1", deniald_procs="1")
    chk("两个桌面合成器同存 ⇒ 红", any(l == "fail" for l, _ in judge(both)))
    none = dict(healthy, phoc_procs="0", deniald_procs="0")
    chk("无桌面合成器 ⇒ 红", any(l == "fail" for l, _ in judge(none)))

    # masked 与 disabled 都算合法
    for v in ("masked", "disabled", "not-found"):
        f = dict(healthy)
        f["enabled_gdm"] = v
        f["enabled_gdm3"] = v
        chk("gdm=%s 合法" % v, all(l == "ok" for l, _ in judge(f)))

    print("== selftest %d/%d PASS ==" % (n - fail, n))
    return 0 if fail == 0 else 1


def main():
    if "--selftest" in sys.argv:
        return selftest()
    static_a()
    if os.environ.get("SINGLE_DM_SKIP_DEVICE") == "1":
        warnf("SKIP 设备档被环境变量关闭（不判 PASS）")
        return 0
    facts = probe_device()
    if facts is None:
        warnf("SKIP 设备不可达（不判 PASS）")
        return 0
    device_b(facts)
    return 0


if __name__ == "__main__":
    sys.exit(main())
