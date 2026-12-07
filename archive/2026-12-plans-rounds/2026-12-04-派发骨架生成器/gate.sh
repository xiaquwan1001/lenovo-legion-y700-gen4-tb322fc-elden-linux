#!/usr/bin/env bash
# 派发骨架生成器 gate：--lane r；无参 = 同 --lane r
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok() { echo "  ok:   $*"; }

RC=0
DO_R=0
case "${1:---all}" in
--lane) case "${2:-}" in r) DO_R=1 ;; *) echo "usage: $SELF --lane r"; exit 2 ;; esac ;;
--all | "") DO_R=1 ;;
*) echo "usage: $SELF [--lane r]"; exit 2 ;;
esac

GEN=scripts/round-new.sh
TMP=$(mktemp -d "${TMPDIR:-/tmp}/round-new-gate.XXXXXX") || { echo "cannot mktemp" >&2; exit 2; }
trap 'rm -rf "${TMP:-}"' EXIT

lane_r() {
	echo "== lane R：round-new 骨架生成器 =="

	# A1 语法与入口
	bash -n "$GEN" && ok "A1 bash -n $GEN" || fail "A1 bash -n $GEN"
	for f in selftest --lanes --date --root --dry-run --force; do
		grep -q -- "$f" "$GEN" && ok "A1 支持 $f" || fail "A1 缺 $f"
	done

	# A2 生成一份样例（临时目录），判结构
	bash "$GEN" 门检示例 --lanes a,b --root "$TMP" --date 2026-12-04 >"$TMP/gen.log" 2>&1 \
		&& ok "A2 生成成功（lanes a,b）" || fail "A2 生成失败：$(tail -2 "$TMP/gen.log")"
	D=$TMP/2026-12-04-门检示例
	[ -f "$D/PLAN.md" ] && ok "A2 有 PLAN.md" || fail "A2 缺 PLAN.md"
	[ -x "$D/gate.sh" ] && ok "A2 有可执行 gate.sh" || fail "A2 gate.sh 缺失/不可执行"
	bash -n "$D/gate.sh" && ok "A2 生成 gate 语法" || fail "A2 生成 gate 语法错"
	[ "$(grep -cE '^\| [ab] \| worker' "$D/PLAN.md")" = 2 ] && ok "A2 PLAN 两条 lane 行" || fail "A2 PLAN lane 行缺失"

	# A3 空门不许绿（阴性对照：未填判据必须红）
	local rc=0
	bash "$D/gate.sh" >"$TMP/all.out" 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "A3 未填判据 ⇒ rc=1（空门不绿）" || fail "A3 空门 rc=$rc（应为 1）"
	local ph
	ph=$(grep -c '未填写判据（模板占位）' "$D/gate.sh" || true)
	[ "$ph" = 4 ] && ok "A3 占位 fail 计数 2/lane × 2 lane = 4" || fail "A3 占位 fail 计数 $ph（应 4）"

	# A4 不覆盖
	local before
	before=$(md5sum "$D/PLAN.md" | cut -d' ' -f1)
	rc=0
	bash "$GEN" 门检示例 --lanes a,b --root "$TMP" --date 2026-12-04 >/dev/null 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "A4 重复生成 rc=1（不覆盖）" || fail "A4 重复生成 rc=$rc"
	[ "$(md5sum "$D/PLAN.md" | cut -d' ' -f1)" = "$before" ] && ok "A4 原文件未被改动" || fail "A4 原文件被覆盖"

	# A5 用法错（三态）
	for args in "" "x --lanes '' --root $TMP" "x --lanes a --root $TMP --date 2026-13-01" "x --lanes 'a b' --root $TMP"; do
		rc=0
		# shellcheck disable=SC2086
		eval "bash $GEN $args" >/dev/null 2>&1 || rc=$?
		[ "$rc" = 2 ] && ok "A5 用法错 ⇒ rc=2（${args:-空参}）" || fail "A5 用法错 rc=$rc（${args:-空参}）"
	done

	# S1 自检
	local out
	out=$(timeout -k 5 300 bash "$GEN" selftest 2>&1)
	rc=$?
	local cnt
	cnt=$(printf '%s' "$out" | sed -n 's/== round-new selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')
	[ "$rc" = 0 ] && ok "S1 自检 $cnt" || fail "S1 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"

	# S2 --dry-run 不建目录
	rc=0
	bash "$GEN" 干跑示例 --lanes a --root "$TMP" --date 2026-12-04 --dry-run >/dev/null 2>&1 || rc=$?
	[ "$rc" = 0 ] && [ ! -e "$TMP/2026-12-04-干跑示例" ] && ok "S2 --dry-run 不建目录" || fail "S2 --dry-run 建了目录或 rc=$rc"
}

[ "$DO_R" = 1 ] && lane_r
echo "== gate rc=$RC =="
exit "$RC"
