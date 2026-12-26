#!/usr/bin/env bash
# atl-desktop.sh — T105 P2：per-apk `.desktop` 的生成 / 安装 / 卸载 / 残留判据（2026-12-05，第十六轮 lane c）
#
# 上游 ATL 的 `--install` 走 xdg-desktop-portal dynamic launcher（决策⑦：沙箱自建，安装入口我们自己给），
# 这个脚本只做「文件层面的安装与可判据的卸载」，不碰 portal、不碰系统路径（只写 --prefix 下）。
#
# 安装落点（全部在 --prefix 内，删前缀即净）：
#   <prefix>/share/applications/atl-<stem>.desktop   XDG 入口（Exec 指向 atl-sandbox.sh，**不指向裸 ATL 二进制**）
#   <prefix>/bin/atl-<stem>                          同一条命名的命令行入口（可执行）
#
# 残留判据契约（--residue <prefix>）：
#   rc 0 = 残留 0；rc 1 = 有残留，逐条列出；rc 2 = 前缀不存在 / 用法错（不当成「干净」也不当成「有残留」）。
#   判为残留的四类：`*.desktop`、`bin/atl-*`、`data/|appdata/|art-cache/` 下的任何东西（含伪造残留）。
#
# 用法：
#   atl/runtime/scripts/atl-desktop.sh --help
#   atl/runtime/scripts/atl-desktop.sh --emit <apk> --out <dir>           只生成 .desktop 文件（不装）
#   atl/runtime/scripts/atl-desktop.sh --install <apk> --prefix <dir>     生成 + 装到 <prefix>（幂等，覆盖旧件）
#   atl/runtime/scripts/atl-desktop.sh --uninstall <apk> --prefix <dir>   删掉该 apk 的 .desktop 与 bin 入口
#   atl/runtime/scripts/atl-desktop.sh --residue <prefix>                 残留判据（rc0 干净 / rc1 有残留并列出）
#   atl/runtime/scripts/atl-desktop.sh --self-test                        离线自检（不建 GUI 窗、不跑 APK）
#
# 退出码：0 = 成功 / 干净；1 = 有残留（仅 --residue）；2 = 环境不可用或用法错。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SANDBOX="$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh"

MODE=""
APK=""
OUT_DIR=""
PREFIX=""

die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; }

apk_stem() { local b; b="$(basename "$1")"; printf '%s' "${b%.apk}"; }

# .desktop 的 Exec 必须走沙箱包装器：指向裸 ATL 会绕过显示隔离（P1 事故的入口就是这个形状）
desktop_body() { # $1=apk 绝对路径  $2=stem
  local apk="$1" stem="$2"
  printf '%s\n' \
    '[Desktop Entry]' \
    'Type=Application' \
    "Name=$stem" \
    "Comment=Android app $stem via ATL in a bwrap sandbox" \
    "Exec=$SANDBOX --run $apk" \
    "TryExec=$SANDBOX" \
    'Icon=application-x-android' \
    'Terminal=false' \
    'Categories=Utility;' \
    'X-ATL-Sandbox=bwrap' \
    "X-ATL-APK=$apk"
}

abspath() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s/%s' "$PWD" "$1" ;; esac; }

do_emit() {
  [ -n "$APK" ] || { echo "[usage] --emit 缺 APK" >&2; exit 2; }
  [ -n "$OUT_DIR" ] || { echo "[usage] --emit 缺 --out <dir>" >&2; exit 2; }
  local apk; apk="$(abspath "$APK")"
  [ -f "$apk" ] || die_env "APK 不存在: $apk"
  local stem; stem="$(apk_stem "$apk")"
  mkdir -p "$OUT_DIR" || die_env "建不了 $OUT_DIR"
  local f="$OUT_DIR/atl-$stem.desktop"
  desktop_body "$apk" "$stem" > "$f" || die_env "写不了 $f"
  echo "$f"
}

do_install() {
  [ -n "$APK" ] || { echo "[usage] --install 缺 APK" >&2; exit 2; }
  [ -n "$PREFIX" ] || { echo "[usage] --install 缺 --prefix <dir>" >&2; exit 2; }
  local apk; apk="$(abspath "$APK")"
  [ -f "$apk" ] || die_env "APK 不存在: $apk"
  local stem; stem="$(apk_stem "$apk")"
  mkdir -p "$PREFIX/share/applications" "$PREFIX/bin" || die_env "建不了 $PREFIX 下的目录"
  local df="$PREFIX/share/applications/atl-$stem.desktop"
  desktop_body "$apk" "$stem" > "$df" || die_env "写不了 $df"
  local bf="$PREFIX/bin/atl-$stem"
  cat > "$bf" <<EOF || die_env "写不了 $bf"
#!/bin/sh
# 由 atl/runtime/scripts/atl-desktop.sh --install 生成（apk=$apk）；删掉它 = 本入口卸载
exec "$SANDBOX" --run "$apk" "\$@"
EOF
  chmod 0755 "$bf" || die_env "chmod 失败: $bf"
  printf 'installed: %s\ninstalled: %s\n' "$df" "$bf"
  exit 0
}

do_uninstall() {
  [ -n "$APK" ] || { echo "[usage] --uninstall 缺 APK" >&2; exit 2; }
  [ -n "$PREFIX" ] || { echo "[usage] --uninstall 缺 --prefix <dir>" >&2; exit 2; }
  [ -d "$PREFIX" ] || die_env "前缀不存在: $PREFIX"
  local stem; stem="$(apk_stem "$(abspath "$APK")")"
  local n=0 f
  for f in "$PREFIX/share/applications/atl-$stem.desktop" "$PREFIX/bin/atl-$stem"; do
    if [ -e "$f" ]; then rm -f "$f" && { echo "removed: $f"; n=$((n+1)); }; fi
  done
  # 只回收「空掉的那几层」，不删前缀本身，也不碰别人的条目
  rmdir "$PREFIX/share/applications" "$PREFIX/share" "$PREFIX/bin" 2>/dev/null || true
  echo "removed_count=$n"
  exit 0
}

# 残留判据：四类，逐条打印；用 find 一次走完（前缀通常很小）
do_residue() {
  local p="${PREFIX:-}"
  [ -n "$p" ] || { echo "[usage] --residue 缺 <prefix>" >&2; exit 2; }
  [ -d "$p" ] || die_env "前缀不存在: $p（rc=2 表示无法判定，不是「干净」）"
  local hits
  hits="$(find "$p" -mindepth 1 \
      \( -name '*.desktop' \
         -o -path '*/bin/atl-*' \
         -o -path '*/data/*' -o -path '*/appdata/*' -o -path '*/art-cache/*' \) \
      -print 2>/dev/null | sort)"
  if [ -z "$hits" ]; then
    echo "residue=0 prefix=$p"
    exit 0
  fi
  local n; n="$(printf '%s\n' "$hits" | wc -l)"
  echo "residue=$n prefix=$p"
  printf '%s\n' "$hits" | sed 's/^/  leftover: /'
  exit 1
}

# ---- 自检（离线、非 GUI、≤60 s） ----
ST_PASS=0; ST_FAIL=0
st_ok()   { ST_PASS=$((ST_PASS+1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

do_self_test() {
  echo "== $SELF --self-test（离线；不启 vscreen、不跑 APK）"
  local tmp; tmp="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT
  local demo="$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks/demo_app.apk"
  local pre="$tmp/prefix"

  # D1 接口自证
  if bash "$0" --help > "$tmp/help.txt" 2>&1 && grep -q -- '--residue' "$tmp/help.txt" \
     && grep -q -- '--install' "$tmp/help.txt" && grep -q -- '--uninstall' "$tmp/help.txt"; then
    st_ok "D1 --help 列出 --emit/--install/--uninstall/--residue"
  else
    st_fail "D1 --help 契约不全"
  fi

  # D2 --emit：文件成形（Type/Exec/X-ATL-APK），且 Exec 走沙箱包装器不走裸 ATL 二进制
  local em=""
  if [ -f "$demo" ]; then em="$(bash "$0" --emit "$demo" --out "$tmp/emit" 2>&1)"; fi
  if [ -n "$em" ] && [ -f "$em" ] && grep -qx 'Type=Application' "$em" \
     && grep -q '^Exec=.*atl-sandbox\.sh --run ' "$em" && grep -qx "X-ATL-APK=$demo" "$em"; then
    st_ok "D2 --emit 生成 $(basename "$em")（Type/Exec→atl-sandbox/X-ATL-APK）"
  else
    st_fail "D2 --emit 产物不合格：${em:-<空>}"
  fi

  # D3 NEG：.desktop 里不得出现裸 ATL 二进制（那样会绕过显示隔离闸）
  if [ -n "$em" ] && [ -f "$em" ] && ! grep -q 'android-translation-layer' "$em"; then
    st_ok "D3 NEG: Exec 不含裸 android-translation-layer"
  else
    st_fail "D3 NEG 失效：.desktop 直接指向裸 ATL 二进制"
  fi

  # D4 --install：两件落位（.desktop + bin 入口可执行）
  if [ -f "$demo" ] && bash "$0" --install "$demo" --prefix "$pre" > "$tmp/inst.txt" 2>&1 \
     && [ -f "$pre/share/applications/atl-demo_app.desktop" ] && [ -x "$pre/bin/atl-demo_app" ]; then
    st_ok "D4 --install 落位：share/applications/atl-demo_app.desktop + bin/atl-demo_app(可执行)"
  else
    st_fail "D4 --install 未落位（见 $tmp/inst.txt）"
  fi

  # D5 敏感性正断言：**装好的**前缀上 --residue 必须 rc=1 并看见两条（判据恒绿/恒红都不可信）
  local o5 rc5
  o5="$(bash "$0" --residue "$pre" 2>&1)"; rc5=$?
  if [ "$rc5" = 1 ] && printf '%s' "$o5" | grep -q 'residue=2' \
     && printf '%s' "$o5" | grep -q 'atl-demo_app.desktop' && printf '%s' "$o5" | grep -q 'bin/atl-demo_app'; then
    st_ok "D5 --residue 在装好的前缀上 rc=1 且列出两件（$(printf '%s' "$o5" | head -1)）"
  else
    st_fail "D5 判据对安装痕迹不敏感：rc=$rc5 $(printf '%s' "$o5" | tr '\n' ' ')"
  fi

  # D6 NEG：伪造残留（applications/*.desktop + data/leftover）必须 rc=1 且逐条列出
  mkdir -p "$tmp/fake/applications" "$tmp/fake/data"
  : > "$tmp/fake/applications/fake.desktop"; : > "$tmp/fake/data/leftover"
  local o6 rc6
  o6="$(bash "$0" --residue "$tmp/fake" 2>&1)"; rc6=$?
  if [ "$rc6" = 1 ] && printf '%s' "$o6" | grep -q 'leftover: .*fake\.desktop' \
     && printf '%s' "$o6" | grep -q 'leftover: .*leftover'; then
    st_ok "D6 NEG: 伪造残留 ⇒ rc=1 且逐条列出（$(printf '%s' "$o6" | head -1)）"
  else
    st_fail "D6 NEG 失效：伪造残留 rc=$rc6，输出=$(printf '%s' "$o6" | tr '\n' ' ')"
  fi

  # D7 NEG：前缀不存在 ⇒ rc=2（不许把「无法判定」当成「干净」）
  local rc7
  bash "$0" --residue "$tmp/nope" >/dev/null 2>&1; rc7=$?
  if [ "$rc7" = 2 ]; then
    st_ok "D7 NEG: 前缀不存在 ⇒ rc=2（不当成干净）"
  else
    st_fail "D7 NEG 失效：前缀不存在时 rc=$rc7（应为 2）"
  fi

  # D8 全链：--uninstall 之后两件都不在，且 --residue 回到 rc=0
  if bash "$0" --uninstall "$demo" --prefix "$pre" > "$tmp/uninst.txt" 2>&1 \
     && [ ! -e "$pre/share/applications/atl-demo_app.desktop" ] && [ ! -e "$pre/bin/atl-demo_app" ] \
     && bash "$0" --residue "$pre" > "$tmp/res2.txt" 2>&1; then
    st_ok "D8 安装→卸载→residue rc=0（$(cat "$tmp/uninst.txt" | tail -1)）"
  else
    st_fail "D8 卸载链不干净：$(cat "$tmp/res2.txt" 2>/dev/null | head -3 | tr '\n' ' ')"
  fi

  echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="
  [ "$ST_FAIL" = 0 ]
}

# ---------- 参数解析 ----------
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) MODE=help; shift ;;
    --emit) MODE=emit; APK="${2:?--emit 需要 <apk>}"; shift 2 ;;
    --install) MODE=install; APK="${2:?--install 需要 <apk>}"; shift 2 ;;
    --uninstall) MODE=uninstall; APK="${2:?--uninstall 需要 <apk>}"; shift 2 ;;
    --residue) MODE=residue; PREFIX="${2:?--residue 需要 <prefix>}"; shift 2 ;;
    --self-test) MODE=selftest; shift ;;
    --out) OUT_DIR="${2:?--out 需要 <dir>}"; shift 2 ;;
    --prefix) PREFIX="${2:?--prefix 需要 <dir>}"; shift 2 ;;
    *) echo "[usage] 未知参数: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

case "${MODE:-}" in
  help) usage; exit 0 ;;
  emit) do_emit ;;
  install) do_install ;;
  uninstall) do_uninstall ;;
  residue) do_residue ;;
  selftest) do_self_test; exit $? ;;
  "") echo "[usage] 缺模式：--help / --emit / --install / --uninstall / --residue / --self-test" >&2; exit 2 ;;
esac
