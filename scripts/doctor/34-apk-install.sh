#!/bin/bash
# 34-apk-install.sh — §34 `tools/apk-install/apk_install.py` 自测门（T51 apk 基础设施的回归保护）。
#
# 立此节的原因（2026-11-29）：T51 的 plan/install/uninstall/verify 四个动词只靠「临时手跑」证明过，
#   没有门 ⇒ 改一行就可能把「装完查不到包名也判成功」这类假绿放回来。本门把工具自带 `--self-test`
#   （内置 AXML 夹具 + 假 runner，**不碰设备、不联网**）接进 doctor：
#   T1–T11 硬判据 + R1 兔子上位四连（顺序反 / wmclass 错 / 图标 <1 KiB / 装完查不到包名 ⇒ 都必须变红）。
# 三态：
#   rc=0 = ok（自测全绿且反例都判红）；rc=1 = FAIL（自测红或反例没判红）；其余 rc（124 超时/崩溃）
#   = warn「未核」，**不当成 PASS**；缺 python3 / 缺工具文件 = warn SKIP。
# 耗时：--self-test 实测 ~0.3 s（纯本地夹具）⇒ 进 ALL 与 FAST 都安全。
. "$(dirname "$0")/_lib.sh"

section '34. apk-install 自测门（plan/install/uninstall/verify + 兔子上位反例）'

TOOL="$ROOT/tools/apk-install/apk_install.py"
if [ ! -f "$TOOL" ]; then
  warnf "SKIP：$TOOL 缺失（T51 工具不存在，判据未核）"
  exit 0
fi
if ! command -v python3 >/dev/null 2>&1; then
  warnf 'SKIP：环境缺 python3，自测未核'
  exit 0
fi

OUT=$(mktemp "${TMPDIR:-/tmp}/apk-install-gate.XXXXXX") || { bad "无法建临时文件（判据未核）"; exit 0; }
trap 'rm -f "$OUT"' EXIT INT TERM

_rc=0
timeout 120 python3 "$TOOL" --self-test > "$OUT" 2>&1 || _rc=$?
_sum=$(sed -n 's/^RESULT //p' "$OUT" | head -1)
_rev=$(grep -c '^FAIL ' "$OUT" 2>/dev/null || true)

case "$_rc" in
  0) ok "自测全绿（${_sum:-RESULT 未打印}）" ;;
  1) bad "自测判红（${_sum:-无 RESULT 行}）→ 单跑 python3 tools/apk-install/apk_install.py --self-test 看逐条：
$(sed -n 's/^FAIL /     /p' "$OUT" | head -5)" ;;
  *) warnf "自测异常退出（rc=$_rc，超时 124 / 崩溃？）—— T51 判据本轮**未核**，不要当成 PASS" ;;
esac

# 图形入口脚本的自测（纯本地：解析函数 + 两条干跑模板 + fail-closed；不弹窗、不碰设备）
GUI="$ROOT/packaging/elden-userland/files/usr/local/bin/apk-install-gui"
if [ -f "$GUI" ]; then
  if _g=$(APK_INSTALL_TOOL="$TOOL" timeout 60 sh "$GUI" --selftest 2>&1); then
    ok "图形入口 apk-install-gui --selftest 全绿（$(printf '%s' "$_g" | sed -n 's/^SELFTEST //p' | head -1)）"
  else
    bad "图形入口 apk-install-gui --selftest 判红：$(printf '%s' "$_g" | grep '^FAIL' | head -3 | tr '\n' ' ')→ 单跑 APK_INSTALL_TOOL=$TOOL sh $GUI --selftest"
  fi
  grep -q 'parse_apps' "$GUI" && ok "GUI 有 parse_apps 纯函数（列表解析可被自测覆盖）" \
    || bad "GUI 缺 parse_apps（列表解析又散回内联 sed，自测覆盖不到）"
else
  bad "缺图形入口脚本 $GUI"
fi

# 反作弊：自测里必须真的出现「兔子」反例串，否则说明 R1 被删/被短路（门会恒绿）
if grep -q 'postcheck-absent->red=True' "$OUT" && grep -q 'order-reversed->red=True' "$OUT"; then
  ok "反作弊通过（R1 四连反例都在，且都判红；FAIL 行 = ${_rev}）"
else
  bad "反作弊失败（自测输出里缺 R1 反例串）→ 判据可能被删或被短路，本门绿了也不算数"
fi
