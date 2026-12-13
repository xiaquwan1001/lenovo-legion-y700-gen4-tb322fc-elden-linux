#!/usr/bin/env python3
"""enable-sensors-projection.py — 幂等地给 cell.json 加 sensors 目录投影（T131 r95）

作用：在 `/etc/droidloom/cell.json` 的 `android_runtime_directories` 里保证有
      {"source": "/var/lib/droidloom-sensors", "target": "/droidloom/sensors"}
其余键与顺序逐字保留（只在这一项缺失时 append）。

为什么要它：r94 的目录投影是**手工**加进 cell.json 的，r94 收尾把 cell.json 回滚回基线
（`cell.json.r94-baseline`，sha 5f7941…）时这条就一起没了 ⇒ 换回宿主桩镜像后
cell 里没有 `/droidloom/sensors`，HAL 连不上桩、传感器列表为空（devInitCheck 仍是 0）。

用法：enable-sensors-projection.py <cell.json> [--check]
退出码：0=已在位/已追加；2=文件或结构不满足；--check 时 0=在位、1=缺失。
"""
import json
import sys

SOURCE = "/var/lib/droidloom-sensors"
TARGET = "/droidloom/sensors"


def main() -> int:
    if len(sys.argv) < 2:
        sys.exit("用法: enable-sensors-projection.py <cell.json> [--check]")
    path = sys.argv[1]
    check_only = "--check" in sys.argv[2:]

    with open(path) as f:
        data = json.load(f)
    dirs = data.get("android_runtime_directories")
    if not isinstance(dirs, list):
        sys.exit(f"{path}: android_runtime_directories 不是列表")

    present = any(d.get("source") == SOURCE and d.get("target") == TARGET for d in dirs)
    if check_only:
        print("sensors projection:", "在位" if present else "缺失")
        return 0 if present else 1
    if present:
        print("sensors projection: 已在位（未改）")
        return 0

    dirs.append({"source": SOURCE, "target": TARGET})
    with open(path, "w") as f:
        json.dump(data, f, indent=2)
    print(f"sensors projection: 已追加 {SOURCE} -> {TARGET}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
