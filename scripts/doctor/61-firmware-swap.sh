#!/bin/bash
# 61-firmware-swap.sh — §61 A 类固件换装/回滚门（scripts/firmware-swap-a-class.sh）。
#
# 立此节的原因（2026-12-08，PITFALLS #869）：T83 真上机回滚时发现 `--rollback --yes` 按 ledger
#   **整份历史**倒回（含半年前的 haptic 行）⇒ 回滚面 ≠ 本次改动面。修法 = 加选择器
#   （--last/--since/--only/--all；不带选择器时 `--yes` 拒跑 rc=2），但该脚本的 `--selftest`
#   当时**没有任何门跑它** ⇒ 修法落地也无人守。本节只把判据本体搬进 doctor，不带当轮报告锚点。
#
# 判据（A 静态不变量 / S 分层自测 / X 阴性控制）：
#   A1 `sh -n` 通过（脚本是 /bin/sh）
#   A2 入口面在：--check/--apply/--rollback/--selftest/--last/--since/--only/--all 都在参数表里
#   A3 回滚选择器不变量：do_rollback 有「不带选择器 ⇒ 拒跑」分支，且选中集合取自 rb_select_lines
#   A4 设备命令卫生：ssh 带 BatchMode=yes + ConnectTimeout（全局规则 14/17）
#   A5 apply 的 utc 只算一次 ⇒ 同一 batch 各行共享同一 ts（--last 的判据前提）
#   S1 脚本自带 `--selftest` 全过（含选择器回归「正例 5」；实测 ~2.1 s）
#   S2 自检输出里选择器三条断言仍在（无选择器 --yes ⇒ rc=2 / --last 不碰更早 batch / --only 定向复原）
#   X1 副本把拒跑分支的 `return 2` 改成 `return 0` ⇒ S2 那条必红（门有判别力）
# 分档：静态读 + 一次 ~2.1 s 自检 ⇒ 只进 ALL（pre-commit 的 FAST 档不跑）。
# 反作弊：X1 全在 mktemp 副本里做；真件只读、不联网、不碰设备（自检用 FW_DEV_STUB=1 夹具）。
. "$(dirname "$0")/_lib.sh"

MAIN="$HELPERS/firmware-swap-a-class.sh"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '61. A 类固件换装/回滚（firmware-swap-a-class.sh：选择器 / batch / 拒跑）'

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor61.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

if [ ! -f "$MAIN" ]; then
	bad "缺 scripts/firmware-swap-a-class.sh（T83 的换装/回滚唯一入口不见了）"
	printf '\n== 61 汇总: FAIL=%d WARN=0 ==\n' "$FAILS"
	exit 0
fi

run_selftest() { # $1 = 被跑的脚本路径（真件或副本）⇒ stdout = 自检输出
	FW_DEV_STUB=1 timeout -k 5 180 sh "$1" --selftest 2>&1
}
# 三条选择器断言（S2 与 X1 共用）
selector_asserts() { # $1 = 自检输出
	printf '%s\n' "$1" | grep -c 'selftest: 无选择器 --yes ⇒ rc=2（拒跑整份历史）'
	printf '%s\n' "$1" | grep -c 'selftest: --last 不碰更早 batch 的件'
	printf '%s\n' "$1" | grep -c 'selftest: --only legacy.bin 定向复原'
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	# A1 语法
	if sh -n "$MAIN" 2>/dev/null; then
		ok "A1 sh -n 通过（$MAIN）"
	else
		bad "A1 sh -n 失败（$MAIN）⇒ 换装/回滚命令整体不可用"
	fi

	# A2 入口面
	_miss=""
	for a in --check --apply --rollback --selftest --last --since --only --all; do
		grep -q -- "$a)" "$MAIN" || _miss="$_miss $a"
	done
	if [ -z "$_miss" ]; then
		ok "A2 入口面齐（--check/--apply/--rollback/--selftest/--last/--since/--only/--all）"
	else
		bad "A2 参数表缺：${_miss# }（PITFALLS #869 的选择器被删）"
	fi

	# A3 拒跑分支 + 选中集合来源
	if awk '/^do_rollback\(\)/,/^}/' "$MAIN" | grep -q 'PITFALLS #869'; then
		ok "A3 do_rollback 里有「不带选择器 ⇒ 拒绝回滚」判据（PITFALLS #869）"
	else
		bad "A3 do_rollback 缺拒跑判据（整份历史 ledger 会被一起倒回）"
	fi
	if awk '/^do_rollback\(\)/,/^}/' "$MAIN" | grep -q 'rb_select_lines'; then
		ok "A3 回滚集合取自 rb_select_lines（不是整份 ledger 原样遍历）"
	else
		bad "A3 do_rollback 未用 rb_select_lines（选择器没接上）"
	fi

	# A4 设备命令卫生
	if grep -q 'BatchMode=yes' "$MAIN" && grep -q 'ConnectTimeout=' "$MAIN"; then
		ok "A4 ssh 带 BatchMode=yes + ConnectTimeout（不会卡在密码提示上）"
	else
		bad "A4 ssh 缺 BatchMode/ConnectTimeout（未登录图形会话会无限阻塞）"
	fi

	# A5 batch 前提：apply 的 utc 只算一次，逐行写同一值
	_utc=$(awk '/^do_apply\(\)/,/^}/' "$MAIN" | grep -c 'date -u +%Y%m%dT%H%M%SZ' || true)
	if [ "$_utc" = 1 ]; then
		ok "A5 apply 的 utc 只取一次 ⇒ 同一 batch 各行共享同一 ts（--last 的判据前提）"
	else
		bad "A5 apply 里取 utc 出现 $_utc 次（期望 1：逐行各自算 ts ⇒ batch 判据失效）"
	fi

	# S1 真件自检全过
	_out=$(run_selftest "$MAIN")
	_rc=$?
	if [ "$_rc" -eq 0 ] && printf '%s\n' "$_out" | grep -q 'SELFTEST PASS'; then
		ok "S1 firmware-swap-a-class.sh --selftest 全过（check/apply/幂等/回滚/选择器 + 2 条负例）"
	else
		bad "S1 --selftest 未全过（rc=$_rc）：$(printf '%s\n' "$_out" | grep '\[FAIL\]' | head -3 | tr '\n' ' ')"
	fi

	# S2 选择器三条断言在输出里
	_n=$(selector_asserts "$_out" | grep -c '^1$')
	if [ "$_n" = 3 ]; then
		ok "S2 选择器三条断言齐（无选择器拒绝 / --last 不碰更早 batch / --only 定向复原）"
	else
		bad "S2 选择器断言只看到 $_n/3 条（判据被删或改名）"
	fi

	# X1 阴性控制：把拒跑分支改成放行 ⇒ 该断言必红（且门看得见）
	if [ "$NO_SELFTEST" = 0 ]; then
		cp "$MAIN" "$TMPD/fw-loosened.sh"
		awk '
/拒绝按整份历史 ledger 回滚/ { inblk = 1 }
inblk && /return 2/ { sub(/return 2/, "return 0"); inblk = 0 }
{ print }
' "$TMPD/fw-loosened.sh" >"$TMPD/fw-loosened.tmp" && mv "$TMPD/fw-loosened.tmp" "$TMPD/fw-loosened.sh"
		if ! cmp -s "$MAIN" "$TMPD/fw-loosened.sh"; then
			_x=$(run_selftest "$TMPD/fw-loosened.sh")
			_xrc=$?
			if [ "$_xrc" -ne 0 ] && ! printf '%s\n' "$_x" | grep -q 'selftest: 无选择器 --yes ⇒ rc=2（拒跑整份历史）'; then
				ok "X1 副本放开拒跑分支 ⇒ 该断言判红（门随代码走，不恒绿）"
			else
				bad "X1 副本放宽拒跑后自检仍绿（rc=$_xrc）⇒ 选择器判据没有判别力"
			fi
		else
			warnf "SKIP X1：变异没打进去（拒跑分支文本改了？判据未核，不是绿）"
		fi
	fi
fi

printf '\n== 61 汇总: FAIL=%d WARN=0 ==\n' "$FAILS"
exit 0
