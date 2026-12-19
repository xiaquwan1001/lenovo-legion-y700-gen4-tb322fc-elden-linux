#!/usr/bin/env bash
# gate — 第一百三十四轮（2026-12-19，主机侧零外发三 lane）
# 用法：bash .pi/plans/2026-12-19-r134.gate.sh [--lane a|b|c]
# 退出码：0=全绿  1=有 FAIL  3=只有 SKIP
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 4
LANE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --lane) LANE="${2:-}"; shift 2 ;;
    *) echo "未知参数: $1"; exit 4 ;;
  esac
done
want() { [ -z "$LANE" ] || [ "$LANE" = "$1" ]; }
FAIL=0; SKIP=0
say() { printf '%s %s %s\n' "$1" "$2" "${3:-}"; }
ok() { say PASS "$@"; }
bad() { say FAIL "$@"; FAIL=1; }
skip() { say SKIP "$@"; SKIP=1; }

# ---------- A：GTK GDK 挂点最小 patch ----------
if want a; then
  say INFO "lane a GTK-NAV-GDK-PATCH"
  R=reports/gtk-nav-gdk-patch-20261219.md
  [ -f "$R" ] && ok "a 报告在位" "$(wc -c <"$R") B" || bad "a 缺 $R"
  if [ -f "$R" ]; then
    grep -qE 'g_signal_new|signal' "$R" && ok "a 报告含信号面" || bad "a 报告缺信号面"
    grep -qE 'set_navigation_availability|set_availability' "$R" && ok "a 报告含 availability 反向 API" || bad "a 缺 availability API"
    grep -qE '未外发|零外发|不 push' "$R" && ok "a 零外发声明" || bad "a 缺零外发声明"
    grep -qE '编译|meson|ninja|gcc|cc ' "$R" && ok "a 含编译读数" || bad "a 缺编译读数"
  fi
  P=$(ls -1 patches-userland/wayland-nav-gdk-20261219/*.patch 2>/dev/null | head -1)
  [ -n "${P:-}" ] && ok "a 补丁文件在位" "$P" || bad "a 缺 patches-userland/wayland-nav-gdk-20261219/*.patch"
  if [ -n "${P:-}" ]; then
    grep -qE '^\+.*navigation' "$P" && ok "a 补丁含 navigation 新增行" || bad "a 补丁无 navigation 新增行"
    grep -qE '^-{3} |^\+\+\+ ' "$P" && ok "a 补丁格式为 unified diff" || bad "a 补丁非 unified diff"
  fi
fi

# ---------- B：comm-monitor fd.o wayland-protocols 面 ----------
if want b; then
  say INFO "lane b COMM-MONITOR-FDO-FACE"
  R=reports/comm-monitor-fdo-face-20261219.md
  [ -f "$R" ] && ok "b 报告在位" "$(wc -c <"$R") B" || bad "b 缺 $R"
  grep -qE 'fdowp|fdo' scripts/comm-monitor.py && ok "b comm-monitor.py 含新面" || bad "b comm-monitor.py 无新面"
  grep -qE '未外发|零外发|只读' "$R" 2>/dev/null && ok "b 零外发声明" || bad "b 缺零外发声明"
  grep -qE '阴性对照|负例|fixture' "$R" 2>/dev/null && ok "b 含阴性对照/fixture" || bad "b 缺阴性对照"
  grep -qE 'selftest|自检' "$R" 2>/dev/null && ok "b 含自检读数" || bad "b 缺自检读数"
  grep -qE 'note|iid|343' "$R" 2>/dev/null && ok "b 含 #343 读数锚点" || bad "b 缺 #343 读数锚点"
fi

# ---------- C：#343 本地 Draft MR 备料 ----------
if want c; then
  say INFO "lane c WP343-DRAFT-MR-PREP"
  R=reports/wayland-343-draft-mr-prep-20261219.md
  [ -f "$R" ] && ok "c 报告在位" "$(wc -c <"$R") B" || bad "c 缺 $R"
  X=$(ls -1 patches/upstream/wayland-navigation-intent-20261129/draft-20261219/*.xml 2>/dev/null | head -1)
  [ -n "${X:-}" ] && ok "c XML 在位" "$X" || bad "c 缺 draft-20261219/*.xml"
  if [ -n "${X:-}" ]; then
    if timeout -k 5 30 wayland-scanner --strict client-header "$X" /dev/null 2>/tmp/r134-sc.log; then
      ok "c wayland-scanner --strict rc=0"
    else
      bad "c wayland-scanner --strict 失败: $(head -1 /tmp/r134-sc.log)"
    fi
  fi
  grep -qE '零外发|未外发|不 push' "$R" 2>/dev/null && ok "c 零外发声明" || bad "c 缺零外发声明"
  grep -qE 'commit|subject|Subject' "$R" 2>/dev/null && ok "c 含 commit/MR 文本草案" || bad "c 缺文本草案"
fi

if [ "$FAIL" -ne 0 ]; then exit 1; fi
if [ "$SKIP" -ne 0 ]; then exit 3; fi
exit 0
