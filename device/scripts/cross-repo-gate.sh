#!/usr/bin/env bash
# cross-repo-gate.sh — 跨仓验收门（合并吸收自 kb-unify 计划 legs/*.sh，2026-12-22）。
#
# 覆盖 6 组只读检查：y700 / armlinux×5 / general(kb+mem+docs-health) / pi-hub / lobcorp / P40pro。
# 设计：逐组独立判定，缺目标仓记 SKIP（不判 PASS、不计 FAIL）；输出 SUMMARY pass/fail/skip。
# 用法：device/scripts/cross-repo-gate.sh [--only y700|armlinux|general|pihub|lobcorp|p40pro]
# 退出码：0 全绿（至少一组 PASS）；1 有 FAIL；3 仅 SKIP；2 用法错。
set -u

ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --only) ONLY="${2:?}"; shift 2 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

PASS=0; FAIL=0; SKIP=0
ok()   { PASS=$((PASS + 1)); echo "PASS $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "FAIL $1: $2"; }
skip() { SKIP=$((SKIP + 1)); echo "SKIP $1: $2"; }
want() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }

if [ -n "$ONLY" ]; then
  case "$ONLY" in y700|armlinux|general|pihub|lobcorp|p40pro) ;; *)
    echo "unknown --only: $ONLY" >&2; exit 2 ;;
  esac
fi

# 1) y700 本仓：pitfall 台账 + 统一 kb 条目数
if want y700; then
  R=$(cd "$(dirname "$0")/../.." && pwd)
  if [ ! -d "$R" ]; then skip y700 "no y700 repo"
  else
    yfail=0
    python3 "$R/device/scripts/pitfall" check >/dev/null 2>&1 || { bad y700 "pitfall check fail"; yfail=1; }
    python3 - <<'PY'
import os, sqlite3, sys
p = os.path.expanduser('~/.pi/agent/state/taskboard/board.db')
if not os.path.isfile(p):
    sys.exit(3)
c = sqlite3.connect(p)
tabs = {r[0] for r in c.execute("select name from sqlite_master where type in ('table','view')")}
if 'entries' not in tabs:
    sys.exit(4)
n = list(c.execute("select count(*) from entries where repo='y700-elden'"))[0][0]
print(n)
sys.exit(0 if n >= 600 else 1)
PY
    rc=$?
    if [ "$rc" -eq 3 ] || [ "$rc" -eq 4 ]; then
      skip y700 "taskboard board.db/entries 缺失（rc=$rc）"
    elif [ "$rc" -ne 0 ]; then
      bad y700 "taskboard entries(y700) < 600"; yfail=1
    fi
    [ "$yfail" = 0 ] && ok y700
  fi
fi

# 2) armlinux×5（phosh/gaming/ime/waydroid/atl）：redline 棘轮 + trajectory 元数据门
if want armlinux; then
  afail=0; aseen=0
  for r in phosh gaming ime waydroid atl; do
    d="$R/$r/external/projects/armlinux-$r"
    [ -d "$d" ] || d="$HOME/projects/armlinux-$r"
    if [ ! -d "$d" ]; then skip "armlinux-$r" "missing repo"; continue; fi
    aseen=$((aseen + 1))
    (cd "$d" && python3 tools/redline-check.py >/dev/null 2>&1) || { bad "armlinux-$r" "redline-check rc!=0"; afail=1; }
    if [ -f "$d/tools/trajectory-check.py" ]; then
      (cd "$d" && python3 tools/trajectory-check.py >/dev/null 2>&1) || { bad "armlinux-$r" "trajectory-check rc!=0"; afail=1; }
    elif [ ! -f "$d/TRAJECTORY.md" ]; then
      bad "armlinux-$r" "TRAJECTORY.md missing"; afail=1
    fi
  done
  [ "$afail" = 0 ] && [ "$aseen" -gt 0 ] && ok "armlinux×$aseen"
fi

# 3) general：kb / mem / docs-health 宿主工具烟测
if want general; then
  KB="$HOME/.pi/agent/bin/kb"; MEM="$HOME/.pi/agent/bin/mem"
  gfail=0
  if [ ! -x "$KB" ]; then bad general "kb missing/executable"; gfail=1
  else
    "$KB" --help >/dev/null 2>&1 || { bad general "kb --help fail"; gfail=1; }
    "$KB" check >/dev/null 2>&1 || { bad general "kb check fail"; gfail=1; }
  fi
  if [ ! -x "$MEM" ]; then bad general "mem missing/executable"; gfail=1
  else
    "$MEM" -t failure -n 3 pkill >/dev/null 2>&1; mrc=$?
    # mem 无命中返回 1 属正常；>1 才是用法/崩溃错
    [ "$mrc" -le 1 ] || { bad general "mem -t failure -n 3 fail rc=$mrc"; gfail=1; }
  fi
  python3 "$HOME/.pi/agent/bin/docs-health" --brief >/dev/null 2>&1; drc=$?
  [ "$drc" -le 2 ] || { bad general "docs-health crashed rc=$drc"; gfail=1; }
  [ "$gfail" = 0 ] && ok general
fi

# 4) pi-hub：taskboard 指针不漂移 + 无遗留日 TODO
if want pihub; then
  R="$HOME/pi-hub"
  [ -d "$R/.pi/plans" ] || R="$HOME/agent-utility/pi-related/pi-packages/pi-hub"
  if [ ! -d "$R" ]; then skip pihub "missing pi-hub repo"
  else
    hfail=0
    ~/.pi/agent/bin/taskboard index --board pi-hub-9c5b9377 --check >/dev/null 2>&1 || { bad pihub "taskboard pointer drift"; hfail=1; }
    if [ -d "$R/.pi/plans" ] && find "$R/.pi/plans" -maxdepth 1 -name 'TODO-*.md' | grep -q .; then
      bad pihub "daily TODO still present"; hfail=1
    fi
    [ "$hfail" = 0 ] && ok pihub
  fi
fi

# 5) lobcorp-remake-rs：文档状态门 + commit trailer 检查器在位
if want lobcorp; then
  R="$HOME/lobcorp-remake-rs"
  if [ ! -d "$R" ]; then skip lobcorp "missing repo"
  else
    lfail=0
    (cd "$R" && python3 tools/check_doc_status.py --check >/dev/null 2>&1) || { bad lobcorp "check_doc_status fail"; lfail=1; }
    ls "$R"/tools/check_commit_trailer* >/dev/null 2>&1 || { bad lobcorp "check_commit_trailer missing"; lfail=1; }
    [ "$lfail" = 0 ] && ok lobcorp
  fi
fi

# 6) P40pro：preflight-docs 绿
if want p40pro; then
  R="$HOME/P40pro"
  if [ ! -d "$R" ]; then skip p40pro "missing repo"
  else
    (cd "$R" && bash scripts/tools/preflight-docs.sh >/dev/null 2>&1) && ok p40pro || bad p40pro "preflight-docs fail"
  fi
fi

echo "SUMMARY pass=$PASS fail=$FAIL skip=$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
if [ "$PASS" -eq 0 ]; then exit 3; fi
exit 0
