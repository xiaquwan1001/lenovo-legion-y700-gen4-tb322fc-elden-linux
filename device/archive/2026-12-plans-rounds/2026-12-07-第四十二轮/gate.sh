#!/bin/bash
# 第四十二轮 lane gate（2026-12-07）：a = T84 MR 2/3+3/3；b = D10 r43。
# 用法：gate.sh --lane a|b | --all
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
FORK=build/phosh-fork-1156439
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

lane_a() {
  say "lane a: T84 MR 2/3 + 3/3"
  for f in reports/t84-mr-progress2-20261207.md reports/t84-mr-progress3-20261207.md; do
    [ -s "$f" ] && ok "报告在盘 $f" || bad "缺报告 $f"
  done
  if [ -d "$FORK/.git" ]; then
    b=$(git -C "$FORK" rev-parse --abbrev-ref HEAD 2>/dev/null)
    [ "$b" = rotation-suggestion ] && ok "fork 分支 = $b" || bad "fork 分支 = $b（应 rotation-suggestion）"
    n=$(git -C "$FORK" rev-list --count f6e7ffc..HEAD 2>/dev/null)
    [ "${n:-0}" -ge 4 ] && ok "fork 领先 upstream/main = $n 笔提交" || bad "fork 提交数 = ${n:-?}（应 ≥4）"
    for subj in 'rotation suggestion helper' 'expose a rotation suggestion' 'geometry helper' 'show a rotate button'; do
      git -C "$FORK" log --format=%s f6e7ffc..HEAD 2>/dev/null | grep -q "$subj" \
        && ok "提交主题在盘：$subj" || bad "缺提交主题：$subj"
    done
    # 语法门（宿主 gcc -fsyntax-only；chroot 头来自既有构建）
    if scripts/check-phosh-fork-syntax.sh "$FORK" \
         src/rotate-button.c src/rotate-button-geometry.c src/rotation-manager.c src/shell.c >/tmp/gate42-syntax.log 2>&1; then
      ok "语法门 4/4 OK"
    else
      bad "语法门失败（见 /tmp/gate42-syntax.log）"
    fi
    # 几何单测
    gcc -o /tmp/gate42-geom "$FORK/tests/test-rotate-button-geometry.c" \
        "$FORK/src/rotate-button-geometry.c" -I"$FORK/src" \
        $(pkg-config --cflags --libs glib-2.0) -Wall >/tmp/gate42-geom-build.log 2>&1 \
      && /tmp/gate42-geom >/tmp/gate42-geom.log 2>&1 \
      && ok "几何单测 10/10 ok" || bad "几何单测失败（见 /tmp/gate42-geom.log）"
    # 阴性对照 1：语法门遇错拼必红
    sed 's/phosh_trigger_feedback/phosh_trigger_feedbac/' "$FORK/src/rotate-button.c" > /tmp/gate42-neg.c
    if scripts/check-phosh-fork-syntax.sh "$FORK" /tmp/gate42-neg.c >/dev/null 2>&1; then
      bad "阴性对照①失效：错拼仍判 OK"
    else
      ok "阴性对照①：错拼 ⇒ 语法门 FAIL"
    fi
    # 阴性对照 2：几何映射改错 ⇒ 单测必红
    sed 's/    anchor.corner = PHOSH_ROTATE_BUTTON_CORNER_BOTTOM_RIGHT;/    anchor.corner = PHOSH_ROTATE_BUTTON_CORNER_BOTTOM_LEFT;/' \
      "$FORK/src/rotate-button-geometry.c" > /tmp/gate42-geom-neg.c
    if gcc -o /tmp/gate42-geom-neg "$FORK/tests/test-rotate-button-geometry.c" /tmp/gate42-geom-neg.c \
         -I"$FORK/src" $(pkg-config --cflags --libs glib-2.0) -Wall >/dev/null 2>&1 \
       && /tmp/gate42-geom-neg >/dev/null 2>&1; then
      bad "阴性对照②失效：改错映射仍通过"
    else
      ok "阴性对照②：改错映射 ⇒ 单测转红"
    fi
  else
    bad "缺 fork 克隆 $FORK"
  fi
}

lane_b() {
  say "lane b: D10 r43"
  f=reports/d10-monitor-r43-20261207.md
  if [ -s "$f" ]; then
    ok "报告在盘 $f"
    grep -q '2026-12-07T00:08:58Z' "$f" && ok "窗口起点在报告里" || bad "报告缺窗口起点"
    grep -q 'rc=0' "$f" && ok "bot-review rc=0 在报告里" || bad "报告缺 bot-review rc=0"
    if grep -q '零外发' "$f"; then
      ok "零外发自查行在报告里"
    else
      bad "报告缺零外发自查行"
    fi
  else
    bad "缺报告 $f"
  fi
  grep -q 'd10-monitor-r43-20261207.md' TASKS/dim/D10.md \
    && ok "D10.md 表行指向 r43" || bad "D10.md 缺 r43 指针行"
  python3 scripts/reports-orphan-check.py --check >/tmp/gate42-orphan.log 2>&1 \
    && ok "reports 孤儿 0" || bad "reports 孤儿门 rc=1（见 /tmp/gate42-orphan.log）"
}

case "${1:-}" in
  --lane) case "${2:-}" in a) lane_a;; b) lane_b;; *) echo "usage: $0 --lane a|b | --all" >&2; exit 2;; esac;;
  --all) lane_a; lane_b;;
  *) echo "usage: $0 --lane a|b | --all" >&2; exit 2;;
esac

printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
