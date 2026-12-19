#!/bin/sh
# verify.sh — T98 phoc+stevia 补丁的**静态**自检（含阴性对照的结构性证明）
#
# 为什么只能静态：真行为（点哪弹不弹键盘）要跑 phoc，判在设备上（见
# archive/20261219-reports-old/t98-ime-deactivate-20261203.md「上机验收序列」）。本脚本保证的是
# 「activate 只可能发生在 relay 判定该 surface 有**已启用** text-input 之后」这条结构，
# 一旦有人把调用挪到 guard 之前、或加了无 guard 的调用点，脚本立刻 FAIL。
#
# 用法：
#   sh verify.sh                 # 用默认源码树
#   PHOC_SRC=… STEVIA_SRC=… sh verify.sh
#   sh verify.sh --patch-only    # 只对补丁文件本身判（不需要源码树）
set -eu

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELF_DIR/../.." && pwd)
PHOC_SRC=${PHOC_SRC:-$HOME/elden-cache/wt/phoc-059-rebase-20261202}
STEVIA_SRC=${STEVIA_SRC:-$HOME/elden-cache/wt/stevia-rebase-20261202}
PATCH=$SELF_DIR/0001-input-method-activate-on-press.patch

fail=0
ok()   { printf 'OK   %s\n' "$*"; }
bad()  { printf 'FAIL %s\n' "$*"; fail=$((fail + 1)); }

# 取一个 C 函数体：从「行首函数名」到下一个行首 '}' （够用：本仓函数体不含行首 '}' 的嵌套）
body_of() { # $1=文件 $2=函数名
    awk -v fn="$2" '
        !inb && $0 ~ "^" fn "[ (]" { inb = 1 }
        inb { print; if ($0 ~ /^}/) exit }
    ' "$1"
}

line_of() { # $1=文件 $2=正则：第一处命中的行号（无命中则空）
    grep -n -m1 -E "$2" "$1" | cut -d: -f1 || true
}

echo "== 0. 补丁文件"
for pat in "$PATCH" "$REPO/patches-userland/stevia-059-rebase-20261202/13-ime-activate-on-press.patch"; do
    if [ -s "$pat" ]; then ok "存在 $(basename "$pat") ($(wc -l < "$pat") 行)"; else bad "缺 $pat"; fi
done

echo "== 1. phoc：调用点结构（阳性 = 按下时调，阴性 = 无 text-input 时不调）"
RELAY=$PHOC_SRC/src/input-method-relay.c
CURSOR=$PHOC_SRC/src/cursor.c
if [ ! -f "$RELAY" ] || [ ! -f "$CURSOR" ]; then
    bad "找不到 phoc 源码树：$PHOC_SRC（用 PHOC_SRC=… 指定）"
else
    fn=$(body_of "$RELAY" phoc_input_method_relay_im_activate)
    if [ -n "$fn" ]; then ok "phoc_input_method_relay_im_activate 存在"; else bad "phoc_input_method_relay_im_activate 缺失"; fi

    # 阴性对照的结构证明：guard 在 activate_osk 之前
    g=$(printf '%s\n' "$fn" | grep -n "phoc_input_method_relay_is_enabled (self, surface)" | head -1 | cut -d: -f1 || true)
    a=$(printf '%s\n' "$fn" | grep -n "activate_osk (text_input)" | head -1 | cut -d: -f1 || true)
    if [ -n "$g" ] && [ -n "$a" ] && [ "$g" -lt "$a" ]; then
        ok "guard(第 ${g} 行) 先于 activate_osk(第 ${a} 行)"
    else
        bad "guard 不在 activate_osk 之前（guard=$g activate=$a）⇒ 阴性对照不成立"
    fi

    # guard 本身必须要求 current_enabled（客户端 text-input 真的 enabled）
    en=$(body_of "$RELAY" phoc_input_method_relay_is_enabled | grep -c "current_enabled" || true)
    if [ "${en:-0}" -ge 1 ]; then ok "is_enabled() 要求 text_input->input->current_enabled"; else bad "is_enabled() 不再检查 current_enabled"; fi

    # 调用点数：pointer-press 1 处 + touch-down 1 处，且 press 那处在 WLR_BUTTON_PRESSED 分支里
    n=$(grep -c "phoc_input_method_relay_im_activate" "$CURSOR" || true)
    if [ "${n:-0}" -eq 2 ]; then ok "cursor.c 调用点 = 2（pointer-press + touch-down）"; else bad "cursor.c 调用点 = ${n:-0}（期望 2）"; fi
    if [ "$(line_of "$CURSOR" 'state == WLR_BUTTON_PRESSED\)')" ] && \
       [ "$(line_of "$CURSOR" 'state == WLR_BUTTON_PRESSED\)')" -lt "$(line_of "$CURSOR" 'phoc_input_method_relay_im_activate')" ]; then
        ok "pointer 调用点位于 state == WLR_BUTTON_PRESSED 之后"
    else
        bad "pointer 调用点不在 WLR_BUTTON_PRESSED 分支内"
    fi

    # 不许新增无 guard 的 activate_osk 调用点（定义 1 + enable 1 + show_input_panel 1 + 本函数 1 = 4）
    m=$(grep -c "activate_osk (" "$RELAY" || true)
    if [ "${m:-0}" -eq 4 ]; then ok "input-method-relay.c 里 activate_osk 引用 = 4（无多余调用点）"; else bad "activate_osk 引用 = ${m:-0}（期望 4）"; fi
fi

echo "== 2. stevia：只在「已 active 但 surface 被隐藏」时才重新显示"
APP=$STEVIA_SRC/src/pos-app.c
IM=$STEVIA_SRC/src/pos-input-method.c
if [ ! -f "$APP" ] || [ ! -f "$IM" ]; then
    bad "找不到 stevia 源码树：$STEVIA_SRC（用 STEVIA_SRC=… 指定）"
else
    hb=$(body_of "$IM" handle_activate)
    e=$(printf '%s\n' "$hb" | grep -n "signals\[ACTIVATE\]" | head -1 | cut -d: -f1 || true)
    r=$(printf '%s\n' "$hb" | grep -n "pending->active == TRUE" | head -1 | cut -d: -f1 || true)
    if [ -n "$e" ] && [ -n "$r" ] && [ "$e" -lt "$r" ]; then
        ok "handle_activate：信号在早退之前（重复 activate 也能被看见）"
    else
        bad "handle_activate：信号不在早退之前（emit=$e early-return=$r）"
    fi

    cb=$(body_of "$APP" on_input_method_activate)
    if [ -n "$cb" ]; then ok "on_input_method_activate 存在"; else bad "on_input_method_activate 缺失"; fi
    # 三道闸：已 active / 当前不可见 / 门控允许 —— 缺一条就会「点哪都弹」或「第一次 activate 被劫持」
    for pat in 'pos_input_method_get_active' 'pos_input_surface_get_visible' 'input_surface_can_show'; do
        if printf '%s\n' "$cb" | grep -q "$pat"; then ok "on_input_method_activate 含判据 $pat"; else bad "on_input_method_activate 缺判据 $pat"; fi
    done
    if grep -q "G_CALLBACK (on_input_method_activate)" "$APP" && grep -q '"activate"' "$APP"; then
        ok "pos-app 已连接 input-method::activate"
    else
        bad "pos-app 没有连接 input-method::activate"
    fi
fi

echo "== 结论"
if [ "$fail" -eq 0 ]; then
    echo "静态自检全部通过（行为判据在设备上：点输入区 ⇒ Visible true；点非输入区 ⇒ 仍 false）"
    exit 0
fi
echo "有 $fail 条 FAIL"
exit 1
