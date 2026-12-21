#!/usr/bin/env python3
"""atspi-probe.py — read/act on the device's AT-SPI accessibility tree (runs ON the device).

Why: injected touch cannot activate GTK4 list rows (PITFALLS #799), but the a11y tree still
names every widget and phosh's GTK3/St buttons expose a "点击" action.  This turns that
channel into a repeatable tool instead of blind `uinput-touch` coordinates.

Bus: the session a11y bus, e.g. `unix:path=/run/user/1001/at-spi/bus` (registry
`org.a11y.atspi.Registry`, apps at `/org/a11y/atspi/accessible/root`).

usage (on device):
  atspi-probe.py list [--grep NAME] [--actions-only] [--app APP] [--max-depth N] [--json]
  atspi-probe.py action --name NAME [--app APP] [--apply] [--json]

list line format:  depth|app|role|name|actions|extents
  actions  comma-joined Action.GetActions() names, '-' when the node has none
  extents  "x,y,w,h" from Component.GetExtents(SCREEN), '-' when unavailable

Exit codes:
  0 ok
  2 usage error
  3 refused by the action safety whitelist (not app=phosh, or non-click action,
    or a window-closing/quitting action)
  4 no node matched --name/--grep
  5 AT-SPI bus / registry unreachable
  6 matched node exposes no AT-SPI actions (GTK4 rows; PITFALLS #799)
"""

import argparse
import json
import os
import sys

try:
    import gi

    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib
except (ImportError, ValueError) as exc:  # pragma: no cover - environment dependent
    sys.stderr.write("atspi-probe: python3-gi/Gio unavailable: %s\n" % exc)
    sys.exit(5)

ACCESSIBLE_IFACE = "org.a11y.atspi.Accessible"
ACTION_IFACE = "org.a11y.atspi.Action"
COMPONENT_IFACE = "org.a11y.atspi.Component"
PROPS_IFACE = "org.freedesktop.DBus.Properties"
REGISTRY_DEST = "org.a11y.atspi.Registry"
REGISTRY_ROOT = "/org/a11y/atspi/accessible/root"
APP_ROOT = "/org/a11y/atspi/accessible/root"

CLICK_WORDS = ("点击", "click", "press")
FORBIDDEN_WORDS = ("关闭", "close", "退出", "quit")
# 允许的应用（按名字精确匹配，**不放宽**到通配）：phosh = shell 本体；phosh-osk-stevia = 屏上键盘
# （2026-12-01 加：`osk-flows.sh` 的 T49「数字键盘→布局菜单→Keypad→回数字面板」只有 AT-SPI 一条路，
#  因为注入触摸到不了 layer-shell 上的键，#755）。两者都是 shell 组件、不含用户数据，且仍受
#  FORBIDDEN_WORDS（关闭/退出/quit）与「节点名 + 动作名双查」两道闸约束。
ALLOWED_APPS = ("phosh", "phosh-osk-stevia")
ALLOWED_APP = ALLOWED_APPS[0]  # 兼容旧调用点（单名口径）


class BusError(Exception):
    pass


def resolve_bus(explicit):
    """Pick the session a11y bus address (root runs outside the user session, hence the glob)."""
    if explicit:
        return explicit if explicit.startswith("unix:") else "unix:path=%s" % explicit
    env = os.environ.get("ATSPI_BUS")
    if env:
        return env
    # at-spi2 新版把 socket 命名成 `bus_0`（老版是 `bus`）⇒ 两种都要试（2026-12-03 实测：
    # 设备上 /run/user/1001/at-spi/bus_0 在、旧路径不存在，探针因此报 rc=5）。
    def _candidates(runtime):
        out = []
        for name in ("bus", "bus_0", "bus_1"):
            p = os.path.join(runtime, "at-spi", name)
            if os.path.exists(p):
                out.append(p)
        return out

    runtime = os.environ.get("XDG_RUNTIME_DIR")
    if runtime:
        found = _candidates(runtime)
        if found:
            return "unix:path=%s" % found[0]
    try:
        users = sorted(os.listdir("/run/user"))
    except OSError:
        users = []
    for uid in users:
        found = _candidates("/run/user/%s" % uid)
        if found:
            return "unix:path=%s" % found[0]
    raise BusError("no at-spi bus found (tried $ATSPI_BUS, $XDG_RUNTIME_DIR, /run/user/*/at-spi/{bus,bus_0,bus_1})")


class Node:
    __slots__ = ("bus", "path", "depth", "app", "role", "name", "actions", "extents")

    def __init__(self, bus, path, depth, app):
        self.bus = bus
        self.path = path
        self.depth = depth
        self.app = app
        self.role = ""
        self.name = ""
        self.actions = []
        self.extents = None

    def as_dict(self):
        return {
            "depth": self.depth,
            "app": self.app,
            "role": self.role,
            "name": self.name,
            "actions": self.actions,
            "extents": list(self.extents) if self.extents else None,
            "bus": self.bus,
            "path": self.path,
        }

    def line(self):
        actions = ",".join(self.actions) if self.actions else "-"
        extents = "%d,%d,%d,%d" % self.extents if self.extents else "-"
        return "%d|%s|%s|%s|%s|%s" % (
            self.depth, self.app, self.role, clean(self.name), actions, extents)


def clean(text):
    """Keep the `|`-separated record parseable."""
    return (text or "").replace("|", "/").replace("\n", " ").replace("\r", " ")


class Probe:
    def __init__(self, address, timeout_ms=3000):
        self.timeout = timeout_ms
        try:
            self.conn = Gio.DBusConnection.new_for_address_sync(
                address,
                Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT
                | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
                None,
                None,
            )
        except GLib.Error as exc:
            raise BusError("cannot connect to %s: %s" % (address, exc.message))

    def call(self, bus, path, iface, method, params=None):
        return self.conn.call_sync(
            bus, path, iface, method, params, None, Gio.DBusCallFlags.NONE, self.timeout, None)

    def prop(self, bus, path, name):
        reply = self.call(bus, path, PROPS_IFACE, "Get",
                          GLib.Variant("(ss)", (ACCESSIBLE_IFACE, name)))
        return reply.unpack()[0]

    def children(self, bus, path):
        reply = self.call(bus, path, ACCESSIBLE_IFACE, "GetChildren")
        return [(str(ref[0]), str(ref[1])) for ref in reply.unpack()[0]]

    def fill(self, node):
        """Populate one node in place; a dead/defunct node just stays blank."""
        try:
            node.name = self.prop(node.bus, node.path, "Name")
        except GLib.Error:
            node.name = ""
        try:
            node.role = self.call(node.bus, node.path, ACCESSIBLE_IFACE, "GetRoleName").unpack()[0]
        except GLib.Error:
            node.role = ""
        node.actions = self.actions(node)
        try:
            node.extents = tuple(self.call(
                node.bus, node.path, COMPONENT_IFACE, "GetExtents",
                GLib.Variant("(u)", (0,))).unpack()[0])
        except GLib.Error:
            node.extents = None
        return node

    def actions(self, node):
        try:
            reply = self.call(node.bus, node.path, ACTION_IFACE, "GetActions")
        except GLib.Error:
            return []
        return [str(entry[0]) for entry in reply.unpack()[0]]

    def walk(self, max_depth):
        """Depth-first walk of every registered app; yields Node in tree order."""
        roots = self.children(REGISTRY_DEST, REGISTRY_ROOT)
        seen = set([(REGISTRY_DEST, REGISTRY_ROOT)])
        for bus, path in roots:
            seen.add((bus, path))
            app_node = Node(bus, path, 0, "")
            try:
                app_node.app = app_node.name = self.prop(bus, path, "Name")
            except GLib.Error:
                app_node.app = app_node.name = bus
            self.fill(app_node)
            yield app_node
            stack = [(bus, path, 1)]
            while stack:
                bus, path, depth = stack.pop()
                if depth > max_depth:
                    continue
                try:
                    kids = self.children(bus, path)
                except GLib.Error:
                    continue
                for cbus, cpath in kids:
                    if (cbus, cpath) in seen:
                        continue
                    seen.add((cbus, cpath))
                    child = self.fill(Node(cbus, cpath, depth, app_node.app))
                    yield child
                    stack.append((cbus, cpath, depth + 1))

    def find(self, needle, app, max_depth):
        needle = needle.casefold()
        app_needle = app.casefold() if app else None
        for node in self.walk(max_depth):
            if node.depth == 0:  # the application pseudo-node is not a clickable target
                continue
            if app_needle and app_needle not in (node.app or "").casefold():
                continue
            if needle in (node.name or "").casefold():
                return node
        return None

    def find_path(self, path, app, max_depth):
        """Exact AT-SPI path match (unnamed icon buttons: the tree gives no name to key on)."""
        app_needle = app.casefold() if app else None
        for node in self.walk(max_depth):
            if node.depth == 0:
                continue
            if app_needle and app_needle not in (node.app or "").casefold():
                continue
            if node.path == path:
                return node
        return None

    def do_action(self, node, index=0):
        reply = self.call(node.bus, node.path, ACTION_IFACE, "DoAction",
                          GLib.Variant("(i)", (index,)))
        return bool(reply.unpack()[0])


def whitelist_verdict(node, action_name):
    """Return (allowed, reason). Only phosh click/press actions on non-closing widgets may fire."""
    app = (node.app or "").casefold()
    if app not in tuple(a.casefold() for a in ALLOWED_APPS):
        return False, "app=%r is not one of %r" % (node.app, ALLOWED_APPS)
    # The forbidden words are checked on BOTH the widget name and the action name:
    # phosh's own close buttons are named "关闭" while their action is a plain "点击".
    for field in (node.name, action_name):
        lowered = (field or "").casefold()
        for word in FORBIDDEN_WORDS:
            if word in lowered:
                return False, "%r names a window-closing/quitting verb (%r)" % (field, word)
    lowered = action_name.casefold()
    for word in CLICK_WORDS:
        if word in lowered:
            return True, "click-like action %r on phosh" % action_name
    return False, "action %r is not click-like (%s)" % (action_name, "/".join(CLICK_WORDS))


def cmd_list(probe, args):
    rows = []
    for node in probe.walk(args.max_depth):
        if args.app and args.app.casefold() not in (node.app or "").casefold():
            continue
        if args.actions_only and not node.actions:
            continue
        if args.grep and args.grep.casefold() not in (node.name or "").casefold():
            continue
        rows.append(node)
    if args.json:
        print(json.dumps([n.as_dict() for n in rows], ensure_ascii=False, indent=1))
    else:
        for node in rows:
            print(node.line())
    return 0


def cmd_action(probe, args):
    if getattr(args, "path", None):
        node = probe.find_path(args.path, args.app, args.max_depth)
        if node is None:
            sys.stderr.write("atspi-probe: no accessible at path %r (app=%r) within depth %d\n"
                             % (args.path, args.app, args.max_depth))
            return 4
    else:
        node = probe.find(args.name, args.app, args.max_depth)
    if node is None:
        sys.stderr.write("atspi-probe: no accessible named like %r (app=%r) within depth %d\n"
                         % (args.name, args.app, args.max_depth))
        return 4
    header = "node: app=%s role=%s name=%s bus=%s path=%s extents=%s" % (
        node.app, node.role, node.name, node.bus, node.path,
        "%d,%d,%d,%d" % node.extents if node.extents else "-")
    if not node.actions:
        sys.stderr.write(header + "\n")
        sys.stderr.write("atspi-probe: node exposes no AT-SPI actions (GTK4 row: PITFALLS #799)\n")
        return 6
    action_name = node.actions[0]
    allowed, reason = whitelist_verdict(node, action_name)
    if args.json:
        print(json.dumps({
            "node": node.as_dict(),
            "chosen_action": action_name,
            "whitelist_allowed": allowed,
            "whitelist_reason": reason,
            "applied": bool(args.apply and allowed),
        }, ensure_ascii=False, indent=1))
    else:
        print(header)
        print("actions: %s" % ", ".join(node.actions))
        print("chosen: %s (index 0)" % action_name)
        print("whitelist: %s — %s" % ("allowed" if allowed else "REFUSED", reason))
    if not args.apply:
        if not args.json:
            print("dry-run: nothing sent (add --apply to fire DoAction 0)")
        return 0
    if not allowed:
        sys.stderr.write("atspi-probe: refused, --apply is limited to phosh click actions — %s\n" % reason)
        return 3
    fired = probe.do_action(node, 0)
    if not args.json:
        print("applied: DoAction(0) -> %s" % ("true" if fired else "false"))
    return 0 if fired else 6


def main(argv):
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--bus", default=None,
                        help="a11y bus address (default: $ATSPI_BUS, $XDG_RUNTIME_DIR, /run/user/*)")
    common.add_argument("--timeout-ms", type=int, default=3000, help="per D-Bus call timeout")
    common.add_argument("--max-depth", type=int, default=8, help="tree recursion limit (default 8)")
    parser = argparse.ArgumentParser(
        prog="atspi-probe.py", parents=[common],
        description="Enumerate/act on the session AT-SPI tree (runs on the device).",
        epilog="exit: 0 ok, 2 usage, 3 whitelist refusal, 4 no match, 5 bus down, 6 no actions")
    sub = parser.add_subparsers(dest="cmd")

    p_list = sub.add_parser("list", parents=[common], help="print the tree (default)")
    p_list.add_argument("--grep", default=None, help="case-insensitive substring on node Name")
    p_list.add_argument("--actions-only", action="store_true", help="only nodes with actions")
    p_list.add_argument("--app", default=None, help="restrict to one application name")
    p_list.add_argument("--json", action="store_true", help="machine-readable output")

    p_act = sub.add_parser("action", parents=[common], help="act on the first node named like NAME")
    p_act.add_argument("--name", default="", help="case-insensitive substring on node Name")
    p_act.add_argument("--app", default=None, help="restrict to one application name")
    p_act.add_argument("--apply", action="store_true", help="really send DoAction 0 (else dry-run)")
    p_act.add_argument("--path", default=None,
                       help="match this exact AT-SPI path instead of --name (unnamed icon buttons)")
    p_act.add_argument("--json", action="store_true", help="machine-readable output")

    args = parser.parse_args(argv)
    if args.cmd is None:  # bare invocation == list
        args.cmd = "list"
        args.grep = None
        args.actions_only = False
        args.app = None
        args.json = False

    try:
        probe = Probe(resolve_bus(args.bus), args.timeout_ms)
    except BusError as exc:
        sys.stderr.write("atspi-probe: %s\n" % exc)
        return 5

    try:
        if args.cmd == "list":
            return cmd_list(probe, args)
        return cmd_action(probe, args)
    except GLib.Error as exc:
        sys.stderr.write("atspi-probe: AT-SPI call failed: %s\n" % exc.message)
        return 5


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
