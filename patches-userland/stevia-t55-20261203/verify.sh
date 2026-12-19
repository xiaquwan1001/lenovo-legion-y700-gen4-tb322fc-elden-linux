#!/bin/sh
# verify.sh — T55 stevia 补丁的**静态**自检（含变异测试）
#
# 为什么只能静态：真行为（Android 里 OSK ⌫ 删不删）要跑 droidloom+Android，判在设备上
# （见 archive/20261219-reports-old/t55-fix-b-stevia-evdev-20261203.md「上机验收序列」）。本脚本钉死的是两条
# **结构**事实，一旦有人改回旧行为立刻 FAIL：
#
#   1. 编辑键（Enter/BackSpace/方向键）发的是各自**固定的 evdev 码**，不再由
#      get_next_valid_keycode() 从符号段里顺序分配 —— 这是"Android 收到 14 而不是 174"的充要条件；
#   2. 生成的 keymap 里 **每个键的 keysym 逐字未变**（U%04X / Return / BackSpace / Left…），
#      只有编辑键的 <Ixxx> 序号换成 evdev 码 +8 —— 这是"GTK/Electron 客户端零回归"的充要条件。
#
# 判法：从 v0.59.0(810aba7) 现场建基树 → 落 01..13 → 得 pre 参考树 → 落本补丁 → 得 post 树，
# 然后用把 `pos-vk-driver.c` 的分配算法与 `build_keymap()` 复刻一遍的 python 对拍（全 62 布局）。
#
# 用法：
#   sh verify.sh                 # 默认源码树
#   STEVIA_SRC=… sh verify.sh    # 指定源码树（须是 git 仓库且含 810aba7）
set -eu

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELF_DIR/../.." && pwd)
STEVIA_SRC=${STEVIA_SRC:-$HOME/elden-cache/wt/stevia-rebase-20261202}
SERIES=${SERIES:-$REPO/patches-userland/stevia-059-rebase-20261202}
PATCH=$SELF_DIR/0001-editing-keys-keep-evdev-codes.patch
BASE_REV=${BASE_REV:-810aba7}

fail=0
ok()  { printf 'OK   %s\n' "$*"; }
bad() { printf 'FAIL %s\n' "$*"; fail=$((fail + 1)); }

WORK=$(mktemp -d "${TMPDIR:-/tmp}/stevia-t55-verify.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM

echo "== 0. 补丁文件"
if [ -s "$PATCH" ]; then
    ok "存在 $(basename "$PATCH")（$(wc -l < "$PATCH") 行，sha256 $(sha256sum "$PATCH" | cut -c1-16)…）"
else
    bad "缺 $PATCH"; echo "== 结论：有 $fail 条 FAIL"; exit 1
fi

echo "== 1. 在 v0.59.0($BASE_REV) + 01..13 的树上 apply --check"
if [ ! -e "$STEVIA_SRC/.git" ] || [ ! -d "$SERIES" ]; then   # worktree 的 .git 是文件，不是目录
    bad "找不到源码树 $STEVIA_SRC 或补丁集 $SERIES（用 STEVIA_SRC=… SERIES=… 指定）"
else
    mkdir -p "$WORK/tree"
    ( cd "$STEVIA_SRC" && git archive "$BASE_REV" ) | tar -x -C "$WORK/tree"
    n=0
    for p in "$SERIES"/*.patch; do
        git -C "$WORK/tree" apply "$p" || bad "01..13 里的 $(basename "$p") 落不上"
        n=$((n + 1))
    done
    ok "基树 = $BASE_REV + 01..13（$n 件；$(git -C "$STEVIA_SRC" log -1 --format=%h "$BASE_REV") 下面就是 pre 参考树）"
    cp -a "$WORK/tree" "$WORK/pre"
    if git -C "$WORK/tree" apply --check "$PATCH" 2>"$WORK/check.err"; then
        ok "T55 补丁 git apply --check 干净"
        git -C "$WORK/tree" apply "$PATCH"
        ok "T55 补丁落上（post 树）"
    else
        bad "T55 补丁 apply --check 失败：$(cat "$WORK/check.err")"
    fi
fi

POST=$WORK/tree/src/pos-vk-driver.c
PRE=$WORK/pre/src/pos-vk-driver.c
LAYOUTS=$WORK/tree/src/layouts

echo "== 2. 编辑键不再走 get_next_valid_keycode（固定 evdev 码 + 保留表无碰撞）"
if [ -f "$POST" ] && [ -d "$LAYOUTS" ]; then
    cat > "$WORK/check.py" <<'PY'
import json, re, sys

HDR = '/usr/include/linux/input-event-codes.h'
KV = {m.group(1): int(m.group(2))
      for m in re.finditer(r'#define\s+(KEY_[A-Z0-9_]+)\s+(\d+)', open(HDR).read())}
EDITING = ['KEY_ENTER', 'KEY_BACKSPACE', 'KEY_LEFT', 'KEY_RIGHT', 'KEY_UP', 'KEY_DOWN']


def code_of(name):
    return int(name) if name.isdigit() else KV[name]


def parse(path):
    src = open(path).read()
    i = src.index('is_valid_for_electron_apps (int eventcode)')
    j = src.index('\nstatic int\n', i)
    reserved = set()
    for line in src[i:j].splitlines():
        # 注意 `case 84 /* unused */:` 这种带注释的（漏掉它整条码序会差 2：174 会算成 171）
        m = re.match(r'\s*case\s+([A-Z_0-9]+)\s*(?:/\*.*?\*/)?\s*:', line)
        if m:
            reserved.add(code_of(m.group(1)))
    tbl = src[src.index('PosKeysym extra_keysyms[] = {'):]
    tbl = tbl[:tbl.index('};')]
    entries = []
    for m in re.finditer(r'\{\s*"([A-Z_0-9]+)"\s*,\s*"([A-Za-z]+)"\s*(?:,\s*([A-Z_0-9]+)\s*)?\}', tbl):
        entries.append((m.group(1), m.group(2), code_of(m.group(3)) if m.group(3) else None))
    m = re.search(r'for \(int n = 0; extra_keysyms\[n\]\.key;[^)]*\)\s*\{(.*?)\n  \}', src, re.S)
    loop = m.group(1) if m else ''
    return dict(reserved=reserved, entries=entries, loop=loop,
                uses_seq='get_next_valid_keycode' in loop,
                uses_fixed='extra_keysyms[n].keycode' in loop)


def symbols(path):
    d = json.load(open(path))
    seq = []
    for lv in d['levels']:
        for row in lv['rows']:
            for k in row:
                s = k[0] if isinstance(k, list) else k.get('symbol')
                if s:
                    seq.append(s)
    return seq


def gen(vk, layout_path):
    reserved = vk['reserved']

    def nx(k):
        while k in reserved:
            k += 1
        return k

    code = 2  # KEY_1, as in pos_vk_driver_set_keymap_symbols()
    codes = {}
    for s in symbols(layout_path):
        code = nx(code)
        codes[s] = code
        code += 1
    for key, _keysym, c in vk['entries']:
        if vk['uses_fixed'] and c is not None:
            codes[key] = c
        else:
            code = nx(code)
            codes[key] = code
            code += 1
    names = {e[0]: e[1] for e in vk['entries']}
    syms = {}
    for key in codes:
        if key.startswith('KEY_'):
            syms[key] = names.get(key)
        else:
            val = ord(key[0])
            syms[key] = 'U%.4X' % val if (0x20 <= val <= 0x7e) or (0xa0 <= val <= 0x10ffff) else None
    return codes, syms


def keymap_text(vk, layout_path):
    """The text pos_vk_driver_build_keymap() would produce for this layout."""
    codes, syms = gen(vk, layout_path)
    keycodes, symbols = [], []
    for key in codes:
        c = codes[key]
        sym = syms[key]
        if sym is None:
            continue
        keycodes.append('    <I%.3d>         = %d;\n' % (c + 8, c + 8))
        symbols.append('    key <I%.3d> { [ %s ] };\n' % (c + 8, sym))
    return ('xkb_keymap {\n'
            '  xkb_keycodes "pos" {\n'
            '    include "evdev+aliases(qwerty)"\n'
            '    minimum = 8;\n'
            '    maximum = 255;\n' + ''.join(keycodes) +
            '  };\n'
            '  xkb_types "pos" {\n'
            '    include "complete"\n'
            '  };\n'
            '\n'
            '  xkb_compatibility "pos" {\n'
            '    include "complete"'
            '  };\n'
            '\n'
            '  xkb_symbols "pos" {\n'
            '    include "pc+us"'
            '    name[group1]="English (US)";\n' + ''.join(symbols) +
            '  };\n'
            '};\n')


def structure(src_path, layouts_dir):
    import glob, os
    vk = parse(src_path)
    rc = 0

    def ok(msg):
        print('OK   ' + msg)

    def bad(msg):
        nonlocal rc
        print('FAIL ' + msg)
        rc = 1

    if vk['uses_fixed']:
        ok('extra_keysyms 段用 extra_keysyms[n].keycode（不再顺序分配）')
    else:
        bad('extra_keysyms 段仍用 get_next_valid_keycode() 顺序分配')

    missing = [k for k, _s, c in vk['entries'] if c is None]
    if missing:
        bad('这些编辑键没带固定码：%s' % ', '.join(missing))
    else:
        ok('6 个编辑键都带固定 evdev 码：' +
           ', '.join('%s=%d' % (k, c) for k, _s, c in vk['entries']))

    wrong = ['%s 应为 %d 给了 %d' % (k, KV[k], c) for k, _s, c in vk['entries']
             if c is not None and c != KV[k]]
    if wrong:
        bad('编辑键的码不是自己的 evdev 码：' + '; '.join(wrong))
    else:
        ok('每个编辑键的码 == 自己的 evdev 码')

    unreserved = [k for k, _s, c in vk['entries']
                  if c is not None and c >= 2 and c not in vk['reserved']]
    if unreserved:
        bad('这些码没被 is_valid_for_electron_apps() 保留，符号段可能占用：%s' % ', '.join(unreserved))
    else:
        ok('编辑键的码全部在 is_valid_for_electron_apps() 保留表里（顺序分配不会撞）')

    # 全布局：符号码与编辑键码不得重叠，且所有码 < 256（keymap maximum = 255）
    clash, over = [], []
    for lp in sorted(glob.glob(os.path.join(layouts_dir, '*.json'))):
        codes, _syms = gen(vk, lp)
        fixed = {k: codes[k] for k, _s, c in vk['entries']}
        for key, c in codes.items():
            if c >= 256:
                over.append('%s/%s=%d' % (os.path.basename(lp), key, c))
        for name, c in fixed.items():
            holders = [s for s, sc in codes.items() if sc == c and s != name]
            if holders:
                clash.append('%s/%d 被 %s 与 %s 共用' % (os.path.basename(lp), c, name, holders[0]))
    if clash:
        bad('布局里出现码冲突：' + '; '.join(clash[:4]))
    else:
        ok('全部 %d 个布局：编辑键码与任何符号码都不冲突' %
           len(glob.glob(os.path.join(layouts_dir, '*.json'))))
    if over:
        bad('有码 ≥ 256（超出 keymap maximum）：' + '; '.join(over[:4]))
    else:
        ok('全部布局最大码 < 256（在 keymap maximum 内）')
    return rc


def keysyms(pre_path, post_path, layouts_dir):
    import glob, os
    rc = 0
    pre, post = parse(pre_path), parse(post_path)
    diffs, moved = [], []
    for lp in sorted(glob.glob(os.path.join(layouts_dir, '*.json'))):
        name = os.path.basename(lp)
        pc, ps = gen(pre, lp)
        qc, qs = gen(post, lp)
        if ps != qs:
            diffs.append('%s: %s' % (name, sorted(set(ps.items()) ^ set(qs.items()))[:3]))
        for k in qc:
            if pc.get(k) != qc[k]:
                moved.append((name, k, pc.get(k), qc[k]))
    if diffs:
        print('FAIL keysym 段有变化（keysym 文本必须逐字不变）：' + '; '.join(diffs[:3]))
        rc = 1
    else:
        print('OK   全部 %d 个布局：每个键的 keysym 文本逐字未变（U%%04X / Return / BackSpace / Left…）'
              % len(glob.glob(os.path.join(layouts_dir, '*.json'))))
    # 编辑键的码必须真的变了（否则不算修好），且只变了编辑键
    sym_keys = {k for k in gen(pre, sorted(glob.glob(os.path.join(layouts_dir, '*.json')))[0])[0]
                if not k.startswith('KEY_')}
    bad_moved = [m for m in moved if m[1] in sym_keys]
    us = [m for m in moved if m[0] == 'us.json' and m[1] in EDITING]
    if us:
        print('OK   us 布局编辑键码变化：' + ', '.join('%s %d→%d' % (m[1], m[2], m[3]) for m in us))
    else:
        print('FAIL us 布局下编辑键的码没变 —— 补丁没生效')
        rc = 1
    print('     （符号码因新保留 15/28 最多平移 2：%d 个键受影响，属预期；keymap 与码同轮重建）'
          % len(bad_moved))
    return rc


if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'structure':
        sys.exit(structure(sys.argv[2], sys.argv[3]))
    elif cmd == 'keysyms':
        sys.exit(keysyms(sys.argv[2], sys.argv[3], sys.argv[4]))
    elif cmd == 'keymap':
        sys.stdout.write(keymap_text(parse(sys.argv[2]), sys.argv[3]))
        sys.exit(0)
    sys.exit(2)
PY
    if python3 "$WORK/check.py" structure "$POST" "$LAYOUTS"; then
        ok "第 2 条判据通过"
    else
        bad "第 2 条判据不成立（编辑键仍可能走顺序分配）"
    fi

    echo "== 3. keymap 的 keysym 段逐字未变（pre 参考树 vs post 树，全布局）"
    if python3 "$WORK/check.py" keysyms "$PRE" "$POST" "$LAYOUTS"; then
        ok "第 2 条判据通过（GTK/Electron 侧语义不变）"
    else
        bad "keysym 段变了 ⇒ 有回归风险"
    fi
else
    bad "拿不到 post 树或布局目录，跳过第 2/3 节"
fi

echo "== 4. 变异测试（把行为改回旧样子 ⇒ 上面必须有 FAIL）"
if [ -f "$POST" ]; then
    # M1：编辑键改回顺序分配（= 补丁前的写法）
    sed 's|pos_keycode->keycode = extra_keysyms\[n\]\.keycode;|keycode = get_next_valid_keycode (keycode); pos_keycode->keycode = keycode;|' \
        "$POST" > "$WORK/mut1.c"
    if python3 "$WORK/check.py" structure "$WORK/mut1.c" "$LAYOUTS" >"$WORK/mut1.log" 2>&1; then
        bad "变异 M1（改回顺序分配）没被抓到"
    else
        ok "变异 M1（改回 get_next_valid_keycode 顺序分配）⇒ $(grep -m1 '^FAIL' "$WORK/mut1.log")"
    fi

    # M2：把 KEY_ENTER 从保留表里删掉 ⇒ 符号码会撞上 Enter 的 28
    sed 's|^  case KEY_ENTER:|\t/* mutated: KEY_ENTER no longer reserved */|' "$POST" > "$WORK/mut2.c"
    if python3 "$WORK/check.py" structure "$WORK/mut2.c" "$LAYOUTS" >"$WORK/mut2.log" 2>&1; then
        bad "变异 M2（KEY_ENTER 移出保留表）没被抓到"
    else
        ok "变异 M2（KEY_ENTER 移出保留表）⇒ $(grep -m1 '^FAIL' "$WORK/mut2.log")"
    fi

    # M3：改一个 keysym 名 ⇒ keysym 段对拍必须报差异
    sed 's|{ "KEY_BACKSPACE", "BackSpace", KEY_BACKSPACE }|{ "KEY_BACKSPACE", "BackSpaceX", KEY_BACKSPACE }|' \
        "$POST" > "$WORK/mut3.c"
    if python3 "$WORK/check.py" keysyms "$PRE" "$WORK/mut3.c" "$LAYOUTS" >"$WORK/mut3.log" 2>&1; then
        bad "变异 M3（BackSpace 改名）没被抓到"
    else
        ok "变异 M3（BackSpace 改名）⇒ $(grep -m1 '^FAIL' "$WORK/mut3.log" | cut -c1-60)…"
    fi
fi

echo "== 5. keymap 文本能被 libxkbcommon 解析，且编辑键落在标准 evdev 码上（宿主侧，可选）"
if command -v cc >/dev/null 2>&1 && pkg-config --exists xkbcommon 2>/dev/null && [ -f "$POST" ]; then
    cc -o "$WORK/kmsym" -x c - $(pkg-config --cflags --libs xkbcommon) <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <xkbcommon/xkbcommon.h>

int main (int argc, char **argv)
{
  struct xkb_context *ctx;
  struct xkb_keymap *map;
  struct xkb_state *state;
  char *text = NULL;
  long size;
  FILE *fp = fopen (argv[1], "rb");

  if (fp == NULL || fseek (fp, 0, SEEK_END) != 0) return 2;
  size = ftell (fp);
  rewind (fp);
  text = malloc (size + 1);
  if (fread (text, 1, size, fp) != (size_t) size) return 2;
  text[size] = '\0';
  fclose (fp);

  /* 需要默认 include 路径（/usr/share/X11/xkb）来解析 evdev / pc+us */
  ctx = xkb_context_new (XKB_CONTEXT_NO_FLAGS);
  if (ctx == NULL) return 2;
  map = xkb_keymap_new_from_string (ctx, text, XKB_KEYMAP_FORMAT_TEXT_V1,
                                    XKB_KEYMAP_COMPILE_NO_FLAGS);
  if (map == NULL) { fprintf (stderr, "xkb parse failed\n"); return 3; }
  state = xkb_state_new (map);
  for (xkb_keycode_t kc = 9; kc <= 255; kc++) {
    xkb_keysym_t ks = xkb_state_key_get_one_sym (state, kc);
    char name[64];
    if (ks == XKB_KEY_NoSymbol) continue;
    xkb_keysym_get_name (ks, name, sizeof (name));
    printf ("%u %s\n", kc, name);
  }
  return 0;
}
C
    python3 "$WORK/check.py" keymap "$PRE"  "$LAYOUTS/us.json" > "$WORK/pre.keymap"
    python3 "$WORK/check.py" keymap "$POST" "$LAYOUTS/us.json" > "$WORK/post.keymap"
    for t in pre post; do
        if "$WORK/kmsym" "$WORK/$t.keymap" > "$WORK/$t.syms"; then
            ok "$t keymap（us 布局）xkbcommon 解析通过（$(wc -l < "$WORK/$t.syms") 个键有 keysym）"
        else
            bad "$t keymap（us 布局）xkbcommon 解析失败 ⇒ 上机后 OSK 会直接换不上键图"
        fi
    done
    if grep -qx '22 BackSpace' "$WORK/post.syms" && grep -qx '36 Return' "$WORK/post.syms"; then
        ok "post：keycode 22=BackSpace、36=Return（= 标准 evdev 号 +8，GTK 侧按老样子读键图）"
    else
        bad "post：22/36 不是 BackSpace/Return（$(grep -E '^(22|36) ' "$WORK/post.syms" | tr '\n' ' ')）"
    fi
    for pair in 111:Up 113:Left 114:Right 116:Down; do
        kc=${pair%%:*}; want=${pair#*:}
        grep -qx "$kc $want" "$WORK/post.syms" || bad "post：keycode $kc 不是 $want"
    done
    ok "post：方向键 111/113/114/116 = Up/Left/Right/Down"
    if grep -qx '182 BackSpace' "$WORK/pre.syms"; then
        ok "pre：BackSpace 还在 182（= 顺序码 174 +8，就是在役件的坏行为）"
    else
        bad "pre：182 不是 BackSpace，参考树与报告口径不一致（$(grep -c . "$WORK/pre.syms") 行）"
    fi
else
    printf 'SKIP 宿主缺 cc/pkg-config xkbcommon（本节可选，不影响 1–4 节结论）\n'
fi

echo "== 结论"
if [ "$fail" -eq 0 ]; then
    echo "静态自检全部通过（行为判据在设备上：Android 搜索框按 ⌫ 应删、桌面 GTK 应用 ⌫ 仍删、Enter 在 Android 也应生效）"
    exit 0
fi
echo "有 $fail 条 FAIL"
exit 1
