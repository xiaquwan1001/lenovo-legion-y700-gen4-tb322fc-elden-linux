#!/usr/bin/env python3
"""edit-cell-json.py — 只改 cell.json 的 vendor_image 一项，其余逐字保留（JSON 重排缩进 2）。"""
import json
import sys

path, value = sys.argv[1], sys.argv[2]
with open(path) as f:
    data = json.load(f)
if "vendor_image" not in data:
    sys.exit(f"{path}: 没有 vendor_image 键")
data["vendor_image"] = value
with open(path, "w") as f:
    json.dump(data, f, indent=2)
print("vendor_image =", data["vendor_image"])
