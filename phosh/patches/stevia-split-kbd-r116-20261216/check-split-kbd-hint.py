#!/usr/bin/env python3
"""A9 静态门 — 分栏键盘 D5：q 行 hint 只画，不做长按候选（r116，2026-12-16）。

背景（phosh/archive/2026-12-21-decisions/stevia-split-kbd-decisions-r96-20261213.md D5）：
  v3 的 `us-split.json` 用数组式 `["q","1"]` 给 q 行加数字 hint；`parse_symbols()`
  把下标 1..N 全部收进 `PosOskKey:symbols`，于是 `1` 既是右上角 hint 又是长按弹窗
  候选（`q` 这种无变音键长按会弹一个只有 `1` 的弹窗）。
D5 改法（`0003-osk-split-hint-field-not-longpress.patch`）：
  * `PosOskKey` 新增构造属性 `hint`（字符串）与 getter `pos_osk_key_get_hint()`；
  * `draw_key()` 优先画 `hint`，没有 `hint` 时回退 `symbols[0]`（旧布局格式兼容）；
  * `on_long_pressed()` 仍只看 `symbols`，`symbols` 为空直接 return（无弹窗）；
  * `us-split.json` 的 q 行 10 键改成对象式 `{"symbol":"q","hint":"1"}`
    （e/u/i/o 保留 `"symbols":[变音…]`，数字不再混进长按候选）。

门（A9）：
  A9.1 布局 q 行（normal 层第 0 行）：每键必须是带显式 `hint` 的对象；`hint` 不得
       出现在 `symbols`（长按候选）里；`symbol`/`hint` 非空、`symbols` 条目合法。
  A9.2 widget 源码：渲染走 `pos_osk_key_get_hint` + `render_hint(..., hint, ...)`；
       保留 `hint = symbols[0]` 回退；`on_long_pressed` 里不得出现 `get_hint` 且保留
       `symbols == NULL || symbols[0] == NULL` 的提前 return。
  A9.3 `pos-osk-key.{c,h}`：有 `PROP_HINT`、`g_param_spec_string ("hint"`、getter
       定义与声明。

用法：
  python3 check-split-kbd-hint.py --layout <us-split.json> \
      --widget <pos-osk-widget.c> --key <pos-osk-key.c> --header <pos-osk-key.h> \
      [--baseline-layout <旧布局.json>] [--selftest]
`--baseline-layout` = 单变量阴性对照：旧布局必须被 A9.1 打红（证明门有判别力）。
`--selftest` = 对 A9.1/A9.2/A9.3 各造负控制（mutant 必须全红）。
"""
import copy
import json
import re
import sys

KEEP = ("A9.1", "A9.2", "A9.3")


def check_layout(doc):
    """A9.1：q 行 hint 与长按候选解耦。"""
    fails = []
    try:
        row = doc["levels"][0]["rows"][0]
    except (KeyError, IndexError, TypeError) as exc:
        return [f"A9.1 layout has no normal-level q row: {exc}"], {}
    keys = [k for k in row if k is not None]
    if len(keys) < 8:
        fails.append(f"A9.1 q row has only {len(keys)} keys (expected >= 8)")
    hints = []
    for i, key in enumerate(keys):
        if not isinstance(key, dict):
            fails.append(
                f"A9.1 q-row key {i} is not an object with an explicit \"hint\" "
                f"(array form binds the hint to the long-press symbols: {key!r})"
            )
            continue
        symbol = key.get("symbol")
        if not isinstance(symbol, str) or not symbol:
            fails.append(f"A9.1 q-row key {i} missing symbol")
        hint = key.get("hint")
        if not isinstance(hint, str) or not hint:
            fails.append(f"A9.1 q-row key {i} ({symbol}) missing hint")
        else:
            hints.append(hint)
        symbols = key.get("symbols", [])
        if not isinstance(symbols, list):
            fails.append(f"A9.1 q-row key {i} ({symbol}) symbols is not a list")
            symbols = []
        for entry in symbols:
            if not isinstance(entry, str) or not entry:
                fails.append(f"A9.1 q-row key {i} ({symbol}) invalid symbols entry {entry!r}")
        if isinstance(hint, str) and hint and hint in symbols:
            fails.append(
                f"A9.1 q-row key {i} ({symbol}) hint {hint!r} is also a long-press candidate"
            )
        if symbol in symbols:
            fails.append(f"A9.1 q-row key {i} ({symbol}) symbol also in long-press candidates")
    if len(set(hints)) != len(hints):
        fails.append(f"A9.1 duplicate hints in q row: {hints}")
    return fails, {"keys": len(keys), "hints": hints}


def _func_body(src, name):
    """Return the body of the C function `name` (brace balanced)."""
    m = re.search(re.escape(name) + r"\s*\([^{]*\{", src)
    if not m:
        return None
    start = m.end() - 1
    depth = 0
    for idx in range(start, len(src)):
        if src[idx] == "{":
            depth += 1
        elif src[idx] == "}":
            depth -= 1
            if depth == 0:
                return src[start:idx + 1]
    return None


def check_widget(src):
    """A9.2：widget 渲染读 hint、长按只读 symbols。"""
    fails = []

    if "pos_osk_key_get_hint (key)" not in src:
        fails.append("A9.2 draw path does not read pos_osk_key_get_hint (key)")
    if "render_hint (cr, self->key_context, hint, box)" not in src:
        fails.append("A9.2 render_hint does not draw the resolved hint")
    if "hint = symbols[0]" not in src:
        fails.append("A9.2 legacy fallback (hint = symbols[0]) missing")
    if "hint == NULL" not in src:
        fails.append("A9.2 explicit hint-precedence check missing")

    body = _func_body(src, "on_long_pressed")
    if body is None:
        fails.append("A9.2 on_long_pressed not found")
    else:
        if "pos_osk_key_get_hint" in body:
            fails.append("A9.2 on_long_pressed uses the hint field as a long-press candidate")
        if "pos_osk_key_get_symbols (key)" not in body:
            fails.append("A9.2 on_long_pressed does not read pos_osk_key_get_symbols (key)")
        if not re.search(r"if \(symbols == NULL \|\| symbols\[0\] == NULL\)\s*\n\s*return;", body):
            fails.append("A9.2 on_long_pressed lost the empty-symbols early return")
    return fails


def check_key_src(key_c, key_h):
    """A9.3：PosOskKey 的 hint 属性/getter/释放。"""
    fails = []
    if "PROP_HINT" not in key_c:
        fails.append("A9.3 pos-osk-key.c missing PROP_HINT")
    if not re.search(r'g_param_spec_string \("hint"', key_c):
        fails.append('A9.3 pos-osk-key.c missing g_param_spec_string ("hint", ...)')
    if "pos_osk_key_get_hint (PosOskKey *self)" not in key_c:
        fails.append("A9.3 pos-osk-key.c missing pos_osk_key_get_hint() definition")
    if "g_clear_pointer (&self->hint, g_free)" not in key_c:
        fails.append("A9.3 pos-osk-key.c does not free hint in finalize")
    if "pos_osk_key_get_hint" not in key_h:
        fails.append("A9.3 pos-osk-key.h missing pos_osk_key_get_hint declaration")
    return fails


def selftest(doc, widget, key_c, key_h):
    bad = []
    muts = []

    def add_mut(name, fails):
        muts.append(name)
        print(f"mutant {name} -> {'RED' if fails else 'GREEN(bug)'}")
        if not fails:
            bad.append(name)

    # --- A9.1 layout mutants (all must turn the gate RED) ---
    d = copy.deepcopy(doc)
    d["levels"][0]["rows"][0][0] = ["q", "1"]
    add_mut("layout-array-form-key", check_layout(d)[0])

    d = copy.deepcopy(doc)
    old = json.load(open(sys.argv[sys.argv.index("--baseline-layout") + 1], encoding="utf-8")) \
        if "--baseline-layout" in sys.argv else None
    if old is not None:
        add_mut("layout-v3-baseline-all-array", check_layout(old)[0])

    d = copy.deepcopy(doc)
    key0 = next(k for k in d["levels"][0]["rows"][0] if k is not None)
    key0["symbols"] = [key0["hint"], "à"]
    add_mut("layout-hint-in-symbols", check_layout(d)[0])

    d = copy.deepcopy(doc)
    next(k for k in d["levels"][0]["rows"][0] if k is not None).pop("hint", None)
    add_mut("layout-missing-hint", check_layout(d)[0])

    d = copy.deepcopy(doc)
    next(k for k in d["levels"][0]["rows"][0] if k is not None)["hint"] = ""
    add_mut("layout-empty-hint", check_layout(d)[0])

    d = copy.deepcopy(doc)
    next(k for k in d["levels"][0]["rows"][0] if k is not None).pop("symbol", None)
    add_mut("layout-missing-symbol", check_layout(d)[0])

    d = copy.deepcopy(doc)
    ks = [k for k in d["levels"][0]["rows"][0] if k is not None]
    ks[1]["hint"] = ks[0]["hint"]
    add_mut("layout-duplicate-hint", check_layout(d)[0])

    # --- A9.2 widget mutants ---
    add_mut("widget-drop-get-hint",
            check_widget(widget.replace("const char *hint = pos_osk_key_get_hint (key);", "")))
    add_mut("widget-longpress-uses-hint",
            check_widget(widget.replace(
                "symbols = pos_osk_key_get_symbols (key);",
                "symbols = pos_osk_key_get_symbols (key); (void) pos_osk_key_get_hint (key);")))
    add_mut("widget-drop-empty-symbols-return",
            check_widget(widget.replace(
                "if (symbols == NULL || symbols[0] == NULL)\n    return;", "")))
    add_mut("widget-drop-legacy-fallback",
            check_widget(widget.replace("hint = symbols[0];", "")))

    # --- A9.3 key source mutants ---
    add_mut("key-drop-PROP_HINT", check_key_src(key_c.replace("PROP_HINT", "PROP_XX"), key_h))
    add_mut("key-drop-getter",
            check_key_src(key_c.replace("pos_osk_key_get_hint (PosOskKey *self)", "x"), key_h))
    add_mut("key-drop-header-decl",
            check_key_src(key_c, key_h.replace("pos_osk_key_get_hint", "x")))
    add_mut("key-drop-finalize",
            check_key_src(key_c.replace("g_clear_pointer (&self->hint, g_free);", ""), key_h))

    if bad:
        print("FAIL 负控制未变红：", bad)
        return 1
    print(f"selftest: {len(muts)} 个 A9 负控制（NEG）全红")
    return 0


def main():
    argv = sys.argv[1:]
    if "--layout" not in argv or "--widget" not in argv or "--key" not in argv or "--header" not in argv:
        print(__doc__)
        return 2
    doc = json.load(open(argv[argv.index("--layout") + 1], encoding="utf-8"))
    widget = open(argv[argv.index("--widget") + 1], encoding="utf-8").read()
    key_c = open(argv[argv.index("--key") + 1], encoding="utf-8").read()
    key_h = open(argv[argv.index("--header") + 1], encoding="utf-8").read()

    layout_fails, info = check_layout(doc)
    fails = layout_fails + check_widget(widget) + check_key_src(key_c, key_h)
    print(f"A9 layout: keys={info.get('keys')} hints={info.get('hints')}")

    rc = 0
    if fails:
        for f in fails:
            print("FAIL", f)
        rc = 1
    else:
        print("A9 PASS")

    if "--baseline-layout" in argv:
        base = json.load(open(argv[argv.index("--baseline-layout") + 1], encoding="utf-8"))
        base_fails, base_info = check_layout(base)
        if not base_fails:
            print("FAIL baseline layout unexpectedly passes A9.1 (gate has no discriminating power)")
            rc = 1
        else:
            print(f"NEG baseline layout (v3 array form): {len(base_fails)} A9.1 FAIL as expected")
            print("  first:", base_fails[0])

    if "--selftest" in argv:
        rc |= selftest(doc, widget, key_c, key_h)

    if rc == 0:
        print("PASS")
    return rc


if __name__ == "__main__":
    sys.exit(main())
