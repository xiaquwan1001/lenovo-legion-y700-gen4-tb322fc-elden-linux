#!/usr/bin/env bash
# round-gate-split.sh — 把「一轮一坨」的 gate.sh 拆成逐 lane 入口 + 共享库 + 薄调度器
#
# 为什么存在（实测）：每轮 .pi/plans/<slug>/gate.sh 是单体（第十四轮 268 行、7 条 lane 函数 +
# 一个 `for l in ...; do "lane_$l"; done` 派发尾）。派发轮次一多，改一条 lane 要在整坨里定位，
# diff 噪声大、并行复核时无法只跑单文件。本工具把它机械拆成稳定形态，且拆完 rc 契约不变。
#
# 拆分形态（对 <round-dir>）：
#   <round-dir>/gate.monolith.sh   原单体（逐字保留，只作为回归对照）
#   <round-dir>/gates/_common.sh   原文件的变量 / fail|ok|skip / 判据助手 / 各 lane_<x> 函数（逐字搬，
#                                  只把 REPO 的路径深度重算一层：gates/ 比原 gate.sh 深一级）
#   <round-dir>/gates/<lane>.sh    每条 lane 一个可执行入口：source _common.sh 后调用 lane_<x>
#   <round-dir>/gate.sh            薄调度器：--lane <x> | --all | --list（退出码 0/1/2 契约不变）
#
# 用法：
#   scripts/round-gate-split.sh --write <round-dir>   # 就地拆分（已拆过则拒绝，幂等不套壳）
#   scripts/round-gate-split.sh --check <round-dir>   # 只读校验「已拆形态 + 每 lane 有入口 + 无 drift」
#   scripts/round-gate-split.sh selftest              # 离线自检（临时目录，绝不碰 .pi/plans）
#
# 退出码：0 = 成功/校验通过；1 = 拒绝/校验失败/自检失败；2 = 用法错
set -uo pipefail
SELF=$(basename "$0")
SELF_PATH=$(cd "$(dirname "$0")" && pwd)/$SELF

usage() { sed -n '2,/^set -uo pipefail/p' "$SELF_PATH" | grep '^#' | sed 's/^# \{0,1\}//'; }
die_usage() {
	echo "round-gate-split: $*" >&2
	echo "用法：scripts/round-gate-split.sh --write <round-dir> | --check <round-dir> | selftest | --help" >&2
	exit 2
}

# 单 lane 入口模板（字面 $ 全部是运行时变量 ⇒ 用带参 printf 生成，不在此处展开）
write_lane_entry() { # $1=round-dir $2=lane
	local dir=$1 lane=$2
	{
		printf '#!/usr/bin/env bash\n'
		printf '# 单 lane 入口：gates/%s.sh（由 scripts/round-gate-split.sh 生成）\n' "$lane"
		printf 'set -uo pipefail\n'
		printf 'GATES=$(cd "$(dirname "$0")" && pwd)\n'
		printf '. "$GATES/_common.sh"\n'
		printf 'lane_%s\n' "$lane"
		printf 'echo "== gate rc=$RC =="\n'
		printf 'exit "$RC"\n'
	} >"$dir/gates/$lane.sh" || return 1
	chmod +x "$dir/gates/$lane.sh" || return 1
}

# 薄调度器模板（LANES 由 _common.sh 提供）
write_thin_gate() { # $1=round-dir $2=slug-ish
	local dir=$1
	{
		printf '#!/usr/bin/env bash\n'
		printf '# %s gate：薄调度器（由 scripts/round-gate-split.sh 生成）\n' "$2"
		printf '# 用法：bash gate.sh --lane <x> | --all | --list\n'
		printf '# 退出码：0 = PASS；1 = FAIL；2 = 用法错\n'
		printf 'set -uo pipefail\n'
		printf 'GDIR=$(cd "$(dirname "$0")" && pwd)\n'
		printf '. "$GDIR/gates/_common.sh"\n'
		printf 'SEL=()\n'
		printf 'case "${1:---all}" in\n'
		printf '  --lane)\n'
		printf '    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }\n'
		printf '    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;\n'
		printf '  --all|"") SEL=($LANES) ;;\n'
		printf '  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;\n'
		printf '  -h|--help) echo "usage: $0 [--lane <lane>|--list]（可选：$LANES）"; exit 0 ;;\n'
		printf '  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;\n'
		printf 'esac\n'
		printf 'RC=0\n'
		printf 'for l in "${SEL[@]}"; do\n'
		printf '  bash "$GDIR/gates/$l.sh" || RC=1\n'
		printf 'done\n'
		printf 'echo "== gate rc=$RC =="\n'
		printf 'exit "$RC"\n'
	} >"$dir/gate.sh" || return 1
	chmod +x "$dir/gate.sh" || return 1
}

# 从单体抽取 LANES 值（"a b c"）
mono_lanes() { # $1=mono
	grep -m1 '^LANES=' "$1" 2>/dev/null | sed -e 's/^LANES=//' -e 's/^["'\'']//' -e 's/["'\'']*$//'
}

# 从 _common.sh 抽取 LANES 值
common_lanes() { # $1=common
	grep -m1 '^LANES=' "$1" 2>/dev/null | sed -e 's/^LANES=//' -e 's/^["'\'']//' -e 's/["'\'']*$//'
}

# ---- 拆分 ----
split_write() { # $1=round-dir
	local dir=${1%/}
	[ -n "$dir" ] || die_usage "--write 需要 <round-dir>"
	[ -d "$dir" ] || { echo "round-gate-split: 目录不存在：$dir" >&2; return 1; }
	[ -f "$dir/gate.sh" ] || { echo "round-gate-split: 缺 $dir/gate.sh（不是单体门？）" >&2; return 1; }
	if [ -e "$dir/gate.monolith.sh" ] || [ -d "$dir/gates" ]; then
		echo "round-gate-split: $dir 已经是拆分形态（有 gate.monolith.sh 或 gates/），拒绝二次套壳" >&2
		return 1
	fi
	local mono=$dir/gate.sh lanes
	lanes=$(mono_lanes "$mono")
	[ -n "$lanes" ] || { echo "round-gate-split: 单体里找不到 LANES= 行" >&2; return 1; }

	# 定位三段：可选层 SEL=() .. esac；派发尾 for l in "${SEL[@]}" .. 文件末
	local case_start case_end disp_start
	case_start=$(grep -n '^SEL=(' "$mono" | head -1 | cut -d: -f1)
	[ -n "$case_start" ] || { echo "round-gate-split: 找不到选 lane 的 SEL=() 段（非标准单体）" >&2; return 1; }
	case_end=$(awk -v s="$case_start" 'NR>s && /^esac$/ {print NR; exit}' "$mono")
	[ -n "$case_end" ] || { echo "round-gate-split: 找不到 SEL 段的 esac" >&2; return 1; }
	disp_start=$(grep -n '^for l in "\${SEL\[@\]}"' "$mono" | head -1 | cut -d: -f1)
	[ -n "$disp_start" ] || { echo "round-gate-split: 找不到派发尾 for 循环" >&2; return 1; }

	mkdir -p "$dir/gates" || return 1

	# ---- gates/_common.sh：保留 [1,case_start) 与 (case_end,disp_start)，重算 REPO 深度 ----
	{
		printf '%s\n' '# ===== gates/_common.sh（由 scripts/round-gate-split.sh 生成，源：gate.monolith.sh）====='
		printf '%s\n' '# 共享库：变量 / fail|ok|skip / 判据助手 / 各 lane_<x> 函数；不含参数解析与派发尾。'
		awk -v cs="$case_start" -v ce="$case_end" -v ds="$disp_start" 'NR<cs || (NR>ce && NR<ds)' "$mono" |
			awk '
        /^REPO=/ {
          print "REPO=$(cd \"$(dirname \"${BASH_SOURCE[0]}\")/../../../..\" 2>/dev/null && pwd)   # gates/_common.sh 在 .pi/plans/<slug>/gates/ ⇒ 仓根 = 上四级"
          next
        }
        { print }'
	} >"$dir/gates/_common.sh" || return 1
	if ! grep -q '^REPO=' "$dir/gates/_common.sh"; then
		# 单体无 REPO 行时补一条（极少见，保证相对路径可解析）
		{
			printf '%s\n' 'REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." 2>/dev/null && pwd)'
			printf '%s\n' 'cd "$REPO" || exit 2'
			cat "$dir/gates/_common.sh"
		} >"$dir/gates/_common.sh.tmp" && mv "$dir/gates/_common.sh.tmp" "$dir/gates/_common.sh" || return 1
	fi

	# ---- 每条 lane 一个入口 ----
	local l
	for l in $lanes; do
		write_lane_entry "$dir" "$l" || return 1
	done

	# ---- 原单体保留为 gate.monolith.sh，再写薄 gate.sh ----
	mv "$mono" "$dir/gate.monolith.sh" || return 1
	write_thin_gate "$dir" "$(basename "$dir")" || return 1

	echo "[round-gate-split] 拆分 $dir"
	echo "  - gates/_common.sh（共享库）"
	for l in $lanes; do echo "  - gates/$l.sh"; done
	echo "  - gate.sh（薄调度器，--lane/--all/--list）"
	echo "  - gate.monolith.sh（原件保留，回归对照）"
}

# ---- 只读校验 ----
check_split() { # $1=round-dir
	local dir=${1%/} rc=0 lanes l
	[ -n "$dir" ] || die_usage "--check 需要 <round-dir>"
	[ -d "$dir" ] || { echo "round-gate-split: 目录不存在：$dir" >&2; return 1; }
	local fail=0
	ck() { if eval "$2"; then :; else echo "  缺: $1" >&2; fail=1; fi; }
	ck "gate.monolith.sh（原件）" '[ -f "$dir/gate.monolith.sh" ]'
	ck "gates/_common.sh（共享库）" '[ -f "$dir/gates/_common.sh" ]'
	ck "gate.sh（薄调度器）" '[ -f "$dir/gate.sh" ] && [ -x "$dir/gate.sh" ]'
	[ "$fail" = 0 ] || return 1

	lanes=$(common_lanes "$dir/gates/_common.sh")
	[ -n "$lanes" ] || { echo "  缺: _common.sh 内 LANES=" >&2; return 1; }

	# 每 lane：入口存在/可执行/引用 _common/调用 lane_<x>；_common 内有该函数定义
	for l in $lanes; do
		ck "gates/$l.sh 可执行入口" '[ -x "$dir/gates/$l.sh" ]'
		ck "gates/$l.sh source _common" 'grep -q "_common.sh" "$dir/gates/$l.sh"'
		ck "gates/$l.sh 调用 lane_$l" 'grep -q "lane_$l" "$dir/gates/$l.sh"'
		ck "_common.sh 定义 lane_$l" 'grep -qE "^lane_$l\(\)" "$dir/gates/_common.sh"'
	done
	[ "$fail" = 0 ] || return 1

	# drift：入口数 == LANES 数；非 _common 的 gates/*.sh 不得多出/缺失
	local want have extra
	want=$(printf '%s\n' $lanes | grep -c .)
	have=$(find "$dir/gates" -maxdepth 1 -type f -name '*.sh' ! -name '_common.sh' | wc -l | tr -d ' ')
	if [ "$want" != "$have" ]; then
		echo "  drift: LANES 有 $want 条，但 gates/*.sh 入口有 $have 个" >&2
		fail=1
	fi
	for l in $lanes; do
		[ -f "$dir/gates/$l.sh" ] || { echo "  drift: 缺入口 $l.sh" >&2; fail=1; }
	done
	# 薄调度器不得内嵌 lane 函数；共享库不得留派发尾
	if grep -qE '^lane_[A-Za-z0-9_]+\(\)' "$dir/gate.sh"; then
		echo "  drift: gate.sh 不是薄调度器（内嵌了 lane_ 函数定义）" >&2
		fail=1
	fi
	if grep -q 'for l in "\${SEL\[@\]}"' "$dir/gates/_common.sh"; then
		echo "  drift: _common.sh 残留派发尾" >&2
		fail=1
	fi
	[ "$fail" = 0 ] || return 1
	echo "[round-gate-split] OK 已拆形态（lanes: $lanes；入口 $have 个）"
}

# ---- 自检（临时目录，绝不碰 .pi/plans） ----
make_mono() { # $1=dir $2=lanes $3=report(绝对路径,可为空) $4=mode(pass|stub|empty)
	local dir=$1 lanes=$2 report=${3:-} mode=${4:-pass}
	mkdir -p "$dir"
	{
		printf '#!/usr/bin/env bash\n'
		printf 'set -uo pipefail\n'
		printf 'REPO=$(cd "$(dirname "$0")/../../.." && pwd)\n'
		printf 'cd "$REPO" || exit 2\n'
		printf 'RC=0\n'
		printf 'fail() { echo "  FAIL: $*"; RC=1; }\n'
		printf 'ok()   { echo "  ok:   $*"; }\n'
		printf 'skip() { echo "  SKIP: $*"; }\n\n'
		printf 'LANES="%s"\n' "$lanes"
		printf 'SEL=()\n'
		printf 'case "${1:---all}" in\n'
		printf '  --lane)\n'
		printf '    [ $# -ge 2 ] || { echo "usage"; exit 2; }\n'
		printf '    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage"; exit 2 ;; esac ;;\n'
		printf '  --all|"") SEL=($LANES) ;;\n'
		printf '  -h|--help) echo usage; exit 0 ;;\n'
		printf '  *) echo usage; exit 2 ;;\n'
		printf 'esac\n\n'
		printf 'REPORT=%s\n' "${report:-}"
		printf 'a_check_report() { local f=$1\n'
		printf '  [ -s "$f" ] || return 1\n'
		printf '  [ "$(wc -c <"$f")" -ge 40 ] || return 1\n'
		printf '  grep -q evidence "$f" || return 1\n'
		printf '  return 0\n'
		printf '}\n'
		case "$mode" in
		stub)
			printf 'lane_a() { echo "== lane a =="; if a_check_report "$REPORT"; then ok pass; else fail "桩文件判红"; fi; }\n'
			;;
		empty)
			printf 'lane_a() { echo "== lane a =="; fail "A1 未填写判据（模板占位）"; }\n'
			;;
		*)
			printf 'lane_a() { echo "== lane a =="; if a_check_report "$REPORT"; then ok pass; else fail "报告判红"; fi; }\n'
			;;
		esac
		printf 'lane_b() { echo "== lane b =="; echo "lane b ok"; }\n'
		printf '\nfor l in "${SEL[@]}"; do "lane_$l"; done\n'
		printf 'echo "== gate rc=$RC =="\n'
		printf 'exit "$RC"\n'
	} >"$dir/gate.sh" || return 1
	chmod +x "$dir/gate.sh"
}

selftest() {
	local pass=0 total=0 tmp
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/round-gate-split-selftest.XXXXXX") || return 1
	trap 'rm -rf "$tmp"' EXIT
	chk() { total=$((total + 1)); if eval "$2"; then pass=$((pass + 1)); echo "  ok   $1"; else echo "  FAIL $1"; fi; }
	run() { bash "$SELF_PATH" "$@"; }

	# 1) 正常拆分（a 判绿，b 无判据直接打印）
	printf 'evidence line padded to more than forty bytes .....\n' >"$tmp/good.md"
	make_mono "$tmp/r1" "a b" "$tmp/good.md" pass
	chk "正常拆分 rc=0" 'run --write "$tmp/r1" >/dev/null 2>&1'
	chk "生成 gates/_common.sh" '[ -f "$tmp/r1/gates/_common.sh" ]'
	chk "生成 gates/a.sh" '[ -f "$tmp/r1/gates/a.sh" ] && [ -x "$tmp/r1/gates/a.sh" ]'
	chk "生成 gates/b.sh" '[ -f "$tmp/r1/gates/b.sh" ]'
	chk "保留 gate.monolith.sh" '[ -f "$tmp/r1/gate.monolith.sh" ]'
	chk "生成薄 gate.sh" '[ -x "$tmp/r1/gate.sh" ] && bash -n "$tmp/r1/gate.sh"'
	chk "gate.sh --list 出 2 条" '[ "$(bash "$tmp/r1/gate.sh" --list | wc -l)" = 2 ]'
	chk "gates/a.sh rc=0" 'bash "$tmp/r1/gates/a.sh" >/dev/null 2>&1'
	chk "gates/a.sh rc == mono --lane a rc" '[ "$(bash "$tmp/r1/gates/a.sh" >/dev/null 2>&1; echo $?)" = "$(bash "$tmp/r1/gate.monolith.sh" --lane a >/dev/null 2>&1; echo $?)" ]'
	chk "--check 通过" 'run --check "$tmp/r1" >/dev/null 2>&1'

	# 2) 幂等：二次 --write 拒绝，原件不变
	local h1 h2
	h1=$(sha256sum "$tmp/r1/gate.monolith.sh" | cut -d' ' -f1)
	chk "二次 --write 被拒（rc=1）" '! run --write "$tmp/r1" >/dev/null 2>&1'
	h2=$(sha256sum "$tmp/r1/gate.monolith.sh" | cut -d' ' -f1)
	chk "二次 --write 未改原件" '[ "$h1" = "$h2" ]'

	# 3) 空门必红
	make_mono "$tmp/r2" "a" "" empty
	chk "空门拆分 rc=0" 'run --write "$tmp/r2" >/dev/null 2>&1'
	chk "空门 gates/a.sh rc=1" '[ "$(bash "$tmp/r2/gates/a.sh" >/dev/null 2>&1; echo $?)" = 1 ]'
	chk "空门 mono --lane a 也 rc=1" '[ "$(bash "$tmp/r2/gate.monolith.sh" --lane a >/dev/null 2>&1; echo $?)" = 1 ]'

	# 4) 缺 lane 入口必红（--check）
	rm -f "$tmp/r1/gates/b.sh"
	chk "缺 lane 入口 --check 失败" '! run --check "$tmp/r1" >/dev/null 2>&1'

	# 5) 桩文件（小且无证据字）必红，拆分前后一致
	printf 'stub\n' >"$tmp/stub.md"
	make_mono "$tmp/r3" "a" "$tmp/stub.md" stub
	chk "桩文件拆分 rc=0" 'run --write "$tmp/r3" >/dev/null 2>&1'
	chk "桩文件 gates/a.sh rc=1" '[ "$(bash "$tmp/r3/gates/a.sh" >/dev/null 2>&1; echo $?)" = 1 ]'
	chk "桩文件 mono --lane a 也 rc=1" '[ "$(bash "$tmp/r3/gate.monolith.sh" --lane a >/dev/null 2>&1; echo $?)" = 1 ]'

	# 6) 用法错
	local rc=0
	run >/dev/null 2>&1 || rc=$?
	chk "缺参 ⇒ rc=2" '[ "$rc" = 2 ]'

	trap - EXIT
	rm -rf "$tmp"
	echo "== round-gate-split selftest $pass/$total PASS =="
	[ "$pass" = "$total" ]
}

# ---------------- 主 ----------------
[ $# -ge 1 ] || die_usage "缺子命令"
case "$1" in
-h | --help) usage; exit 0 ;;
--write) shift; [ $# -ge 1 ] || die_usage "--write 需要 <round-dir>"; split_write "$1" || exit 1 ;;
--check) shift; [ $# -ge 1 ] || die_usage "--check 需要 <round-dir>"; check_split "$1" || exit 1 ;;
selftest) selftest; exit $? ;;
*) die_usage "未知子命令：$1" ;;
esac
