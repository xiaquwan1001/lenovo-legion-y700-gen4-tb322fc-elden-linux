#!/usr/bin/env python3
"""stevia-keymap.py — 从 us-split.json 机械导出 split 布局的期望键表（单位网格）。

真源：src/layouts/us-split.json（width: 17）+ stevia `pos-osk-widget.c` 的
`add_common_keys_pre/post` 规则（功能键 shift/backspace/menu/123/enter 不在 JSON 里，
由布局引擎生成；space 键宽 2.0，expand spacer 吸收剩余宽度）。

用法:
  python3 stevia-keymap.py [--layout PATH] [--out FILE]     # 输出期望键表 JSON（stdout/文件）
  python3 stevia-keymap.py --selftest                       # 离线自检（单位网格断言）
默认 --layout 从仓库补丁里抽取 us-split.json（见 default_layout()）。
"""
import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
DEFAULT_PATCH = (
    ROOT
    / "phosh/stevia/stevia-350/drafts/stevia-350-rework-20261226"
    / "0002-layouts-Add-a-split-two-thumb-layout-for-us.patch"
)
LAYOUT_MEMBER = "src/layouts/us-split.json"
EXPECTED_COUNTS = [10, 9, 9, 7]
TOTAL_KEYS = 35


def extract_json_from_patch(patch_path: Path) -> dict:
    """从 unified diff 里抽出 us-split.json 的 '+' 行并解析为 JSON。"""
    text = patch_path.read_text(encoding="utf-8")
    lines = text.splitlines()
    collecting = False
    buf = []
    for line in lines:
        if line.startswith("diff --git "):
            collecting = LAYOUT_MEMBER in line
            continue
        if not collecting:
            continue
        if line.startswith("+++ ") or line.startswith("--- "):
            continue
        if line.startswith("+"):
            buf.append(line[1:])
        elif line.startswith("@@") or line.startswith(" "):
            continue
    if not buf:
        raise ValueError(f"{patch_path}: 未找到 {LAYOUT_MEMBER} 的新增内容")
    return json.loads("\n".join(buf))


def load_layout(path: str | Path | None = None) -> dict:
    if path is None:
        return extract_json_from_patch(DEFAULT_PATCH)
    p = Path(path)
    if p.suffix == ".patch":
        return extract_json_from_patch(p)
    return json.loads(p.read_text(encoding="utf-8"))


def _default_level(layout: dict) -> dict:
    for lv in layout.get("levels", []):
        if lv.get("mode") == "default" or lv.get("level") == "":
            return lv
    raise ValueError("layout 缺 default level")


def build_keymap(layout: dict) -> dict:
    """把 layout JSON 变成单位网格期望键表（不含实测坐标）。"""
    width = float(layout.get("width", 0))
    if width <= 0:
        raise ValueError("layout 缺 width")
    levels = layout.get("levels", [])
    has_shift = any(lv.get("level") == "shift" for lv in levels)
    default = _default_level(layout)
    rows_in = default.get("rows", [])
    nrows = len(rows_in)
    keys = {}
    key_order = []
    rows_out = []
    for r, row in enumerate(rows_in):
        items = []  # {"kind":"key"|"spacer", ...}
        for raw in row:
            if isinstance(raw, dict):
                if raw.get("use") != "spacer":
                    raise ValueError(f"row{r}: 不支持的 key object {raw}")
                items.append({
                    "kind": "spacer",
                    "width": float(raw.get("width", 1.0)),
                    "expand": bool(raw.get("expand", False)),
                })
            elif isinstance(raw, list) and raw:
                symbols = [str(s) for s in raw]
                is_space = symbols[0] == " "
                items.append({
                    "kind": "key",
                    "width": 2.0 if is_space else 1.0,
                    "symbols": symbols,
                    "is_space": is_space,
                })
            else:
                raise ValueError(f"row{r}: 无法解析项 {raw!r}")

        def common(kid, w, display):
            return {"kind": "key", "width": w, "symbols": [],
                    "common_id": kid, "display_label": display}

        if r == nrows - 2 and has_shift:
            items.insert(0, common("shift", 1.5, "shift"))
            items.append(common("backspace", 1.5, "backspace"))
        if r == nrows - 1:
            # add_common_keys_pre: menu 插到 0，再把 123 插到 0 ⇒ 顺序 [123, menu, ...]
            items.insert(0, common("menu", 1.0, "layout-menu"))
            items.insert(0, common("123", 1.0, "123"))
            items.append(common("enter", 2.0, "enter"))

        total = sum(it["width"] for it in items)
        extra = width - total
        if extra < -1e-6:
            raise ValueError(f"row{r}: 键宽合计 {total} 超过声明宽度 {width}")
        if extra > 1e-6:
            expands = [it for it in items if it["kind"] == "spacer" and it["expand"]]
            if not expands:
                raise ValueError(f"row{r}: 需要 expand spacer 吸收 {extra}")
            expands[-1]["width"] += extra

        x = 0.0
        row_keys = []
        spacers = []
        space_idx = 0
        for it in items:
            x0, x1 = x, x + it["width"]
            x = x1
            if it["kind"] == "spacer":
                spacers.append({
                    "units": [round(x0, 4), round(x1, 4)],
                    "width": round(it["width"], 4),
                    "expand": it["expand"],
                })
                continue
            if it.get("common_id"):
                kid = it["common_id"]
                label = it["display_label"]
                symbols = []
            else:
                symbols = it["symbols"]
                if it["is_space"]:
                    kid = "spaceL" if space_idx == 0 else "spaceR"
                    space_idx += 1
                    label = kid
                else:
                    base = symbols[0]
                    kid = base if len(base) == 1 else base
                    label = kid
            if kid in keys:
                raise ValueError(f"重复 key_id {kid}")
            entry = {
                "id": kid,
                "row": r,
                "units": [round(x0, 4), round(x1, 4)],
                "width": round(it["width"], 4),
                "label": label,
                "symbols": symbols,
            }
            keys[kid] = entry
            row_keys.append(kid)
            key_order.append(kid)
        springs = [s for s in spacers if s["expand"]]
        rows_out.append({
            "row": r,
            "count": len(row_keys),
            "keys": row_keys,
            "spacers": spacers,
            "spring": springs[0] if springs else None,
        })
        if abs(x - width) > 1e-6:
            raise ValueError(f"row{r}: 宽度合计 {x} != {width}")
    return {
        "layout_name": layout.get("name", ""),
        "layout_width": width,
        "rows": rows_out,
        "keys": keys,
        "key_order": key_order,
    }


def get_template(path: str | Path | None = None) -> dict:
    return build_keymap(load_layout(path))


def selftest() -> int:
    fails, total = [], 0

    def check(cond, name, detail=""):
        nonlocal total
        total += 1
        if cond:
            print(f"[selftest] {name} PASS")
        else:
            fails.append(f"{name}: {detail}")
            print(f"[selftest] {name} FAIL {detail}")

    tmpl = get_template()
    check(TOTAL_KEYS == len(tmpl["key_order"]), "key-count-35",
          f"got {len(tmpl['key_order'])}")
    check([r["count"] for r in tmpl["rows"]] == EXPECTED_COUNTS,
          "rows-10-9-9-7", str([r["count"] for r in tmpl["rows"]]))
    # 每行单位区间必须从 0 到 17 且键不重叠
    for r in tmpl["rows"]:
        ks = [tmpl["keys"][k] for k in r["keys"]]
        ok = all(0 <= k["units"][0] < k["units"][1] <= 17 for k in ks)
        ok = ok and all(ks[i]["units"][1] <= ks[i + 1]["units"][0] + 1e-9 for i in range(len(ks) - 1))
        check(ok, f"row{r['row']}-units-monotonic", str([k["units"] for k in ks]))
        sp = r["spring"]
        check(sp is not None and abs(sp["width"] - 7.0) < 1e-6,
              f"row{r['row']}-spring-7u", str(sp))
    expected_ids = [
        "q", "w", "e", "r", "t", "y", "u", "i", "o", "p",
        "a", "s", "d", "f", "g", "h", "j", "k", "l",
        "shift", "z", "x", "c", "v", "b", "n", "m", "backspace",
        "123", "menu", ",", "spaceL", "spaceR", ".", "enter",
    ]
    check(tmpl["key_order"] == expected_ids, "key-order-matches-table",
          str(tmpl["key_order"]))
    unit_checks = {
        "q": [0, 1], "e": [2, 3], "t": [4, 5], "y": [12, 13], "p": [16, 17],
        "a": [0.5, 1.5], "g": [4.5, 5.5], "h": [12.5, 13.5], "l": [15.5, 16.5],
        "shift": [0, 1.5], "z": [1.5, 2.5], "v": [4.5, 5.5], "b": [12.5, 13.5],
        "m": [14.5, 15.5], "backspace": [15.5, 17],
        "123": [0, 1], "menu": [1, 2], ",": [2, 3],
        "spaceL": [3, 5], "spaceR": [12, 14], ".": [14, 15], "enter": [15, 17],
    }
    for kid, want in unit_checks.items():
        got = tmpl["keys"][kid]["units"]
        check(all(abs(got[i] - want[i]) < 1e-6 for i in (0, 1)),
              f"units-{kid}={want}", f"got {got}")
    check(tmpl["keys"]["e"]["symbols"] == ["e", "è", "é", "ê", "ë", "ē"],
          "e-longpress-symbols", str(tmpl["keys"]["e"]["symbols"]))
    check(len(tmpl["keys"]["o"]["symbols"]) == 9, "o-9-symbols",
          str(tmpl["keys"]["o"]["symbols"]))
    check(len(tmpl["keys"]["."]["symbols"]) == 9, "dot-9-symbols",
          str(tmpl["keys"]["."]["symbols"]))
    check(tmpl["keys"]["spaceL"]["symbols"] == [" "] and
          tmpl["keys"]["spaceR"]["symbols"] == [" "], "space-symbols",
          "space symbols not [' ']")
    # 阴性：width 改成 16 后 spring 不再是 7u，模板必须反映（不写死数字）
    bad_layout = load_layout()
    bad_layout["width"] = 16
    bad = build_keymap(bad_layout)
    check(abs(bad["rows"][0]["spring"]["width"] - 6.0) < 1e-6,
          "compact-width-16-spring-6u", str(bad["rows"][0]["spring"]))
    # 未知布局 shape 必须报错
    try:
        build_keymap({"width": 17, "levels": [{"mode": "default", "rows": [[{"nope": 1}]]}]})
        check(False, "reject-unknown-item", "未抛错")
    except ValueError:
        check(True, "reject-unknown-item")

    print(f"[stevia-keymap] {'FAIL' if fails else 'PASS'} ({total - len(fails)}/{total})")
    return 1 if fails else 0


def main() -> int:
    ap = argparse.ArgumentParser(description="us-split.json -> 单位网格键表")
    ap.add_argument("--layout", default=None, help="us-split.json 或含它的 .patch（缺省用仓库补丁）")
    ap.add_argument("--out", default=None, help="输出 JSON 文件（缺省 stdout）")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    tmpl = get_template(args.layout)
    text = json.dumps(tmpl, ensure_ascii=False, indent=2)
    if args.out:
        Path(args.out).write_text(text + "\n", encoding="utf-8")
        print(f"wrote {args.out}: {len(tmpl['key_order'])} keys", file=sys.stderr)
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
