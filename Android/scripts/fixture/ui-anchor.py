#!/usr/bin/env python3
"""ui-anchor.py — uiautomator XML 锚点解析（宿主 python3 标准库 xml.etree；不碰设备）。

用法：
  ui-anchor.py match <window_dump.xml> <regex>   # 第一个 text/content-desc/resource-id 命中节点 → "x y label"
  ui-anchor.py hits  <window_dump.xml> <regex>   # 任一节点命中 rc=0，否则 rc=1
  ui-anchor.py blank <window_dump.xml>           # 第一个 clickable=false 且 text/content-desc 为空的节点 → "x y"
  ui-anchor.py texts <window_dump.xml>           # 打印所有非空 text/content-desc（--collect 回填锚点用）

坐标口径：bounds="[x1,y1][x2,y2]" 取中心，与 `input tap` 同一像素坐标系（草案 §5；不套 phosh 侧逻辑坐标换算）。
"""
import re
import sys
import xml.etree.ElementTree as ET

_BOUNDS = re.compile(r"\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]")


def center(bounds):
    m = _BOUNDS.match(bounds or "")
    if not m:
        return None
    x1, y1, x2, y2 = (int(v) for v in m.groups())
    if x2 <= x1 or y2 <= y1:
        return None
    return (x1 + x2) // 2, (y1 + y2) // 2


def nodes(path):
    root = ET.parse(path).getroot()
    return list(root.iter("node"))


def labels(node):
    return [node.get("text", ""), node.get("content-desc", ""), node.get("resource-id", "")]


def cmd_hits(path, pat):
    rx = re.compile(pat)
    for n in nodes(path):
        for t in labels(n):
            if t and rx.search(t):
                return 0
    return 1


def cmd_match(path, pat):
    rx = re.compile(pat)
    for n in nodes(path):
        hit = ""
        for t in labels(n):
            if t and rx.search(t):
                hit = t
                break
        if not hit:
            continue
        c = center(n.get("bounds", ""))
        if not c:
            continue
        print("%d %d %s" % (c[0], c[1], hit))
        return 0
    return 1


def cmd_blank(path):
    for n in nodes(path):
        if n.get("clickable", "") != "false":
            continue
        text = (n.get("text") or "").strip()
        desc = (n.get("content-desc") or "").strip()
        rid = (n.get("resource-id") or "").strip()
        if text or desc or rid:
            continue
        c = center(n.get("bounds", ""))
        if c:
            print("%d %d" % c)
            return 0
    return 1


def cmd_texts(path):
    seen = set()
    for n in nodes(path):
        for t in (n.get("text", ""), n.get("content-desc", ""), n.get("resource-id", "")):
            t = (t or "").strip()
            if t and t not in seen:
                seen.add(t)
                print(t)
    return 0


def main(argv):
    if len(argv) < 3:
        print(__doc__.strip().splitlines()[2], file=sys.stderr)
        return 2
    cmd = argv[1]
    if cmd == "hits" and len(argv) == 4:
        return cmd_hits(argv[2], argv[3])
    if cmd == "match" and len(argv) == 4:
        return cmd_match(argv[2], argv[3])
    if cmd == "blank" and len(argv) == 3:
        return cmd_blank(argv[2])
    if cmd == "texts" and len(argv) == 3:
        return cmd_texts(argv[2])
    print("ui-anchor.py: 用法错误", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
