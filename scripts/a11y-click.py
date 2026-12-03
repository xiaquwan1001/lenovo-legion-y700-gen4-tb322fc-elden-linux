#!/usr/bin/env python3
"""a11y-click.py — AT-SPI node extents → `device-ctl tap` coordinates (host side, no device needed to self-test).

Why (T80, reports/t80-atspi-pilot-20261203.md §2/§3): `a11y-act` fires AT-SPI actions, but GTK4 list
rows expose none (PITFALLS #799) and non-phosh windows are refused by its whitelist. Those nodes still
report real `Component.GetExtents(SCREEN)` rectangles, so the fallback for "activate the row named X"
is: name → extents → centre → `device-ctl tap X Y` (one pointer event, in the device-lock discipline).

Input = the node list printed by `scripts/atspi-probe.sh --list --json` (the single AT-SPI
implementation; `device-ctl a11y-dump` wraps the same script). `--nodes-json FILE|-` takes a saved
dump and `--selftest` uses synthetic samples, so both work with no device at all.

usage:
  scripts/a11y-click.py NAME [--app APP] [--role ROLE] [--apply]
  scripts/a11y-click.py NAME [--app APP] --dry-run        # print the commands, touch nothing
  scripts/a11y-click.py NAME --nodes-json dump.json       # offline: rank a saved dump
  scripts/a11y-click.py --selftest                        # synthetic samples, no device

Output: one `node:` line per name match, `SKIP:` (with a reason) for matches that cannot be tapped,
then `tap X Y` for the first usable one. `--apply` additionally runs `<scripts/device-ctl> tap X Y`.

Exit codes:
  0  extents available (tap printed; really sent only with --apply)
  1  probe or tap command failed
  2  usage error
  4  no node matched NAME (within --app/--role)
  5  propagated from atspi-probe: AT-SPI bus/registry unreachable
  6  matched, but no candidate has usable extents (phosh reports INT32_MIN; T80 §2.3)
"""

import argparse
import contextlib
import io
import json
import os
import shlex
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
PROBE_SH = os.path.join(HERE, "atspi-probe.sh")
DEVICE_CTL = os.path.join(HERE, "device-ctl")

# phosh 的节点 extents 全是 -2147483648：AT-SPI 侧没实现 GetExtents，用一个 INT32_MIN 哨兵顶替。
# 它和「真实负坐标（控件滚出屏幕）」必须分开报，否则会被读成「控件就在 (0,0) 附近」。
INT32_MIN = -2147483648

PROBE_CALLS = 0


def usable_extents(extents):
    """(True, "") when this rectangle can be tapped, else (False, reason)."""
    if not extents:
        return False, "extents 缺失（节点没有 Component 接口）"
    if len(extents) != 4:
        return False, "extents 不是 4 元组：%r" % (list(extents),)
    x, y, w, h = (int(v) for v in extents)
    if INT32_MIN in (x, y, w, h):
        return False, "extents 是 INT32_MIN 哨兵（AT-SPI 未实现 GetExtents；T80 §2.3）"
    if x < 0 or y < 0:
        return False, "坐标越界（x=%d y=%d < 0：控件在屏幕外）" % (x, y)
    if w <= 0 or h <= 0:
        return False, "宽高非正（w=%d h=%d：控件没有面积）" % (w, h)
    return True, ""


def centre(extents):
    """Centre of an already-validated rectangle (integer pixel coordinates)."""
    x, y, w, h = (int(v) for v in extents)
    return x + w // 2, y + h // 2


def raw_extents(node):
    ext = node.get("extents")
    if ext and len(ext) == 4:
        return "%d,%d,%d,%d" % tuple(int(v) for v in ext)
    return "-"


def node_line(label, node, reason=""):
    line = "%s: app=%s role=%s name=%s extents=%s" % (
        label, node.get("app") or "?", node.get("role") or "?", node.get("name") or "",
        raw_extents(node))
    return line + (" reason=%s" % reason if reason else "")


def select(nodes, name, app=None, role=None):
    """(matched, chosen): name/app/role filtered nodes, and the first one with usable extents.

    depth 0 is the application pseudo-node (atspi-probe's root wrapper) and is never a tap target.
    """
    needle = name.casefold()
    app_needle = app.casefold() if app else None
    role_needle = role.casefold() if role else None
    matched = []
    for node in nodes or []:
        if node.get("depth") == 0:
            continue
        if needle not in (node.get("name") or "").casefold():
            continue
        if app_needle and app_needle not in (node.get("app") or "").casefold():
            continue
        if role_needle and role_needle not in (node.get("role") or "").casefold():
            continue
        matched.append(node)
    chosen = None
    for node in matched:
        if usable_extents(node.get("extents"))[0]:
            chosen = node
            break
    return matched, chosen


def build_probe_argv(name, app=None):
    argv = [PROBE_SH, "--list", "--json", "--grep", name]
    if app:
        argv += ["--app", app]
    return argv


def build_tap_argv(x, y):
    return [DEVICE_CTL, "tap", str(int(x)), str(int(y))]


def probe_json(name, app=None):
    """Run the probe; returns (nodes, 0) or (None, rc). Probe stderr is passed through."""
    global PROBE_CALLS
    PROBE_CALLS += 1
    argv = build_probe_argv(name, app)
    proc = subprocess.run(argv, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if proc.stderr:
        sys.stderr.write(proc.stderr.decode("utf-8", "replace"))
    if proc.returncode != 0:
        if proc.returncode == 4:
            return [], 0
        return None, proc.returncode
    try:
        return json.loads(proc.stdout.decode("utf-8", "replace") or "[]"), 0
    except ValueError as exc:
        sys.stderr.write("a11y-click: probe 输出不是 JSON（%s）\n" % exc)
        return None, 1


def parse_args(argv):
    parser = argparse.ArgumentParser(
        prog="a11y-click.py",
        description="Turn an AT-SPI node's extents into a device-ctl tap (host side).",
        epilog="exit: 0 ok, 1 probe/tap failed, 2 usage, 4 no match, 5 bus down, 6 no usable extents")
    parser.add_argument("name", nargs="?", default="", help="case-insensitive substring on node Name")
    parser.add_argument("--app", default=None, help="restrict to one application name")
    parser.add_argument("--role", default=None, help="restrict to one AT-SPI role name")
    parser.add_argument("--nodes-json", default=None,
                        help="read a saved `atspi-probe.sh --list --json` dump instead of the device ('-' = stdin)")
    parser.add_argument("--apply", action="store_true", help="really run `device-ctl tap X Y`")
    parser.add_argument("--dry-run", action="store_true", help="print the commands, touch no device")
    parser.add_argument("--selftest", action="store_true", help="run the offline synthetic self-test")
    return parser, parser.parse_args(argv)


def load_nodes(path):
    """Read a saved probe dump; '-' means stdin."""
    if path == "-":
        text = sys.stdin.read()
    else:
        with open(path, "r", encoding="utf-8") as handle:
            text = handle.read()
    nodes = json.loads(text or "[]")
    if not isinstance(nodes, list):
        raise ValueError("dump 顶层必须是节点数组")
    return nodes


def run(args):
    if args.apply and args.dry_run:
        sys.stderr.write("a11y-click: --apply 与 --dry-run 互斥（--dry-run 不碰设备）\n")
        return 2
    if args.nodes_json is not None:
        try:
            nodes = load_nodes(args.nodes_json)
        except (OSError, ValueError) as exc:
            sys.stderr.write("a11y-click: 读节点 dump 失败（%s）\n" % exc)
            return 1
    elif args.dry_run:
        print("[dry-run] %s" % " ".join(shlex.quote(a) for a in build_probe_argv(args.name, args.app)))
        print("[dry-run] 有可用 extents 才下发：%s tap X Y   # --apply 才真点" % DEVICE_CTL)
        return 0
    else:
        nodes, rc = probe_json(args.name, args.app)
        if nodes is None:
            return rc

    matched, chosen = select(nodes, args.name, args.app, args.role)
    if not matched:
        sys.stderr.write("a11y-click: a11y 树里无名字含 %r 的节点（app=%r role=%r）\n"
                         % (args.name, args.app, args.role))
        return 4
    for node in matched:
        if node is chosen:
            print(node_line("node", node))
        else:
            ok, reason = usable_extents(node.get("extents"))
            print(node_line("node" if ok else "SKIP", node, "" if ok else reason))
    if chosen is None:
        sys.stderr.write("a11y-click: 匹配 %d 个节点但都没有可用 extents ⇒ SKIP，不发点击（rc=6）\n"
                         % len(matched))
        return 6

    x, y = centre(chosen["extents"])
    print("tap %d %d" % (x, y))
    tap = build_tap_argv(x, y)
    if not args.apply:
        print("dry-run: nothing sent (add --apply to run `%s`)" % " ".join(tap))
        return 0
    proc = subprocess.run(tap)
    if proc.returncode != 0:
        sys.stderr.write("a11y-click: %s 失败（rc=%d）\n" % (" ".join(tap), proc.returncode))
        return 1
    return 0


# --------------------------------------------------------------------------- selftest

# 合成样本：全部照 T80 的真实读数形状造（第三方 app 有真 extents；phosh 的节点是 INT32_MIN）。
SAMPLE_NODES = [
    {"depth": 0, "app": "phosh-mobile-settings", "role": "application",
     "name": "移动设备设置", "extents": [0, 0, 634, 576]},
    {"depth": 2, "app": "phosh-mobile-settings", "role": "group",
     "name": "Miui 设置", "extents": [0, 200, 634, 96]},
    {"depth": 2, "app": "phosh-mobile-settings", "role": "group",
     "name": "零面积行", "extents": [10, 10, 0, 0]},
    {"depth": 2, "app": "phosh", "role": "push button",
     "name": "wifi 图标", "extents": [INT32_MIN, INT32_MIN, INT32_MIN, INT32_MIN]},
    {"depth": 2, "app": "phosh", "role": "push button",
     "name": "蓝牙图标", "extents": [-10, 20, 30, 40]},
    {"depth": 2, "app": "phosh-osk-stevia", "role": "push button",
     "name": "123", "extents": [100, 1200, 40, 80]},
]


def selftest():
    tmp = tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8")
    try:
        json.dump(SAMPLE_NODES, tmp, ensure_ascii=False)
        tmp.close()
        dump = tmp.name
        before = PROBE_CALLS
        cases = []

        def run_case(args):
            out, err = io.StringIO(), io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                rc = run(parse_args(args)[1])
            return rc, out.getvalue() + err.getvalue()

        def case(label, args, want_rc, needles=(), forbids=()):
            rc, text = run_case(args)
            ok = rc == want_rc
            detail = "rc=%d want=%d" % (rc, want_rc)
            if ok:
                for needle in needles:
                    if needle not in text:
                        ok, detail = False, "输出缺 %r" % needle
                        break
            if ok:
                for forbid in forbids:
                    if forbid in text:
                        ok, detail = False, "输出不该含 %r" % forbid
                        break
            cases.append((label, ok, detail, text))

        # ① 第三方 app 的 group 行有真 extents ⇒ 中心点 = (0+634//2, 200+96//2)
        case("centre-int", ["Miui", "--nodes-json", dump], 0,
             needles=["tap 317 248", "extents=0,200,634,96"])
        # ② phosh 的节点（INT32_MIN 哨兵 / 真负坐标）必须如实 SKIP，不是点 (0,0)
        case("int32min-skip", ["图标", "--nodes-json", dump], 6,
             needles=["SKIP", "INT32_MIN", "坐标越界"], forbids=["tap "])
        # ③ 零面积 ⇒ SKIP
        case("zero-area-skip", ["零面积行", "--nodes-json", dump], 6,
             needles=["宽高非正", "w=0 h=0"])
        # ④ 无匹配 ⇒ 4
        case("no-match", ["nosuch", "--nodes-json", dump], 4, needles=["无名字含"])
        # ⑤ --app/--role 过滤生效
        # --app 是子串口径（与 atspi-probe 的 app 过滤一致）：'phosh' 也会命中 phosh-mobile-settings
        case("app-filter", ["Miui", "--app", "phosh-osk-stevia", "--nodes-json", dump], 4)
        case("role-filter", ["图标", "--role", "push button", "--nodes-json", dump], 6,
             needles=["SKIP"])
        # ⑥ depth 0 应用伪节点不是可点目标
        case("depth0-excluded", ["移动设备设置", "--nodes-json", dump], 4)
        # ⑦ 默认不点（无 --apply）；--apply 的 argv 形状固定
        case("plan-only", ["123", "--nodes-json", dump], 0,
             needles=["tap 120 1240", "add --apply"])
        tap = build_tap_argv(317, 248)
        cases.append(("tap-argv", tap == [DEVICE_CTL, "tap", "317", "248"],
                      "argv=%r" % (tap,), "\n".join(tap)))
        probe_argv = build_probe_argv("Miui", "phosh-mobile-settings")
        cases.append(("probe-argv",
                      probe_argv[1:] == ["--list", "--json", "--grep", "Miui", "--app",
                                         "phosh-mobile-settings"],
                      "argv=%r" % (probe_argv[1:],), "\n".join(probe_argv)))
        # ⑧ --dry-run 不调用 probe（只打印命令）；--apply 与 --dry-run 互斥
        case("dry-run-no-probe", ["Miui", "--dry-run"], 0,
             needles=["atspi-probe.sh", "--json"])
        cases.append(("dry-run-probe-calls", PROBE_CALLS == before,
                      "PROBE_CALLS %d -> %d" % (before, PROBE_CALLS), ""))
        case("apply-dry-run-conflict", ["Miui", "--apply", "--dry-run"], 2,
             needles=["互斥"])
        # ⑨ 参数解析口径：`--nodes-json -`（stdin）也算离线路径
        args = parse_args(["Miui", "--nodes-json", "-"])[1]
        cases.append(("nodes-json-stdin", args.nodes_json == "-", "got %r" % (args.nodes_json,), ""))

        failed = 0
        for label, ok, detail, text in cases:
            if ok:
                print("[a11y-click selftest] %s PASS" % label)
                continue
            failed += 1
            print("[a11y-click selftest] %s FAIL (%s)" % (label, detail))
            for line in (text or "").splitlines():
                print("           | %s" % line)
        total = len(cases)
        print("== a11y-click selftest %d/%d PASS ==" % (total - failed, total))
        return 0 if failed == 0 else 1
    finally:
        try:
            os.unlink(tmp.name)
        except OSError:
            pass


def main(argv):
    parser, args = parse_args(argv)
    if args.selftest:
        return selftest()
    if not args.name:
        parser.print_usage(sys.stderr)
        sys.stderr.write("a11y-click: 需要 NAME（或 --selftest）\n")
        return 2
    return run(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
