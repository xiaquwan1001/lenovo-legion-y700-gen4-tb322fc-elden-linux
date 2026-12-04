#!/usr/bin/env bash
# round-new.sh — 派发轮骨架生成器：一条命令产出 PLAN.md + gate.sh，不再手抄样板
#
# 为什么存在（实测）：2026-12-04 一天 6 轮派发，每轮手写 PLAN.md（lane 表 + 不改动声明 + 复核安排 +
# 裁定记录）和 gate.sh（66–121 行、结构与退出码契约逐轮相同、md5 全不同）。样板税不走任何判据，
# 却占掉 L0 每轮开工的头十几分钟。
#
# 用法：
#   scripts/round-new.sh <slug> --lanes <a,b[,c]> [--date YYYY-MM-DD] [--root DIR] [--dry-run] [--force]
#   scripts/round-new.sh selftest                  # 离线自检（生成到临时目录，绝不碰 .pi/plans）
#
# 产出：<root>/<date>-<slug>/PLAN.md、<root>/<date>-<slug>/gate.sh（自动 chmod +x）
#   默认 root = .pi/plans；默认 date = 今天。
#
# 硬约束（空门不许绿）：
#   * 生成的 gate.sh 对每条 lane 都只有 `fail "…未填写判据（模板占位）"` 占位 ⇒ **未填写就一定红**，
#     不允许出现「生成了但什么也没判」的绿色门。
#   * 已存在的目录**不覆盖**（要覆盖须显式 --force，且会先打印将删除的路径）。
#
# 退出码：0 = 生成成功 / 1 = 已存在或自检失败 / 2 = 用法错
set -uo pipefail
SELF=$(basename "$0")
ROOT_REPO=$(cd "$(dirname "$0")/.." && pwd)

usage() {
	sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
}
die_usage() {
	echo "round-new: $*" >&2
	echo "用法：scripts/round-new.sh <slug> --lanes a,b | selftest | --help" >&2
	exit 2
}

# ---------------- 生成 ----------------
gen() { # gen <dir> <slug> <date> [--force] <lane...>
	local dir=$1 slug=$2 date=$3
	shift 3
	local force=0 lanes=() l
	for l in "$@"; do
		case "$l" in --force) force=1 ;; *) lanes+=("$l") ;; esac
	done
	if [ -e "$dir" ]; then
		if [ "$force" = 0 ]; then
			echo "round-new: $dir 已存在（不覆盖；要覆盖加 --force）" >&2
			return 1
		fi
		echo "[round-new] --force：先删除 $dir" >&2
		rm -rf "$dir" || return 1
	fi

	mkdir -p "$dir" || return 1

	# ---- PLAN.md ----
	{
		printf '# PLAN: %s %s\n' "$date" "$slug"
		printf '\n> 生成器：`scripts/round-new.sh`（骨架）；**判据必须逐条填写**，否则 gate 恒红。\n'
		printf '\n需求原文（交接 brief）：\n1. \n\n'
		printf '## 0. 开工实测（父代理）\n\n| 项 | 读数 | 命令 |\n|---|---|---|\n| 仓 |  | `git log --oneline -1` |\n| 设备 |  | `scripts/device-ctl who` |\n| 资源 |  | `build-slot avail` |\n\n'
		printf '## 1. lane 表\n\n| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |\n|---|---|---|---|---|---|\n'
		for l in "${lanes[@]}"; do
			printf '| %s | worker |  | `bash %s/%s-%s/gate.sh --lane %s` | — | 无 |\n' \
				"$l" "${dir#"$ROOT_REPO"/}" "$date" "$slug" "$l"
		done
		printf '\n## 2. 不改动声明\n\n- 各 lane 不碰领域层 SSOT（`INDEX.md`/`TASKS/README.md`/`DEVICE/OPERATIONS` 一类）；父代理收口时同步。\n- 设备动作一律串行（`scripts/device-lock.sh`），不得并行派上机。\n- 外发（补丁/信件）走 `scripts/send-approval.sh --request/--approve`，不用 lane 局部决定。\n\n'
		printf '## 3. 复核安排（全局规则 7：不压 L0）\n\n| 产出 lane | 复核者 | 方式 | 必须回报 |\n|---|---|---|---|\n'
		for l in "${lanes[@]}"; do
			printf '| %s | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane %s` | 退出码 + 关键数字 |\n' "$l" "$l"
		done
		printf '\n**阴性对照（门必须会红）**：生成的 gate 未填判据时必须红；填完后要有一条「故意造坏 ⇒ 红」的对照。\n\n'
		printf '## 4. 裁定记录\n\n| 时间 | lane | 决定 | 依据 |\n|---|---|---|---|\n| %s | — | 骨架生成 | `scripts/round-new.sh` |\n' "$date"
	} >"$dir/PLAN.md" || return 1

	# ---- split 形态：gates/_common.sh + gates/<lane>.sh + 薄 gate.sh ----
	# 生成即分文件（与 scripts/round-gate-split.sh 拆出来的形态一致）：
	#   函数库 _common.sh / 逐 lane 入口 gates/<x>.sh / 薄调度器 gate.sh。
	mkdir -p "$dir/gates" || return 1

	# ---- gates/_common.sh（共享库：变量 + lane 函数占位）----
	{
		printf '#!/usr/bin/env bash\n'
		printf '# %s %s 门共享库 gates/_common.sh（由 scripts/round-new.sh 生成）\n' "$date" "$slug"
		printf '# 退出码：0 = PASS；1 = FAIL；2 = 用法错\n'
		printf '# ★ 骨架占位：每条 lane 只有「未填写判据」的 fail() ⇒ 未填即红，空门不许绿。\n'
		printf 'set -uo pipefail\n'
		printf 'REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)   # gates/ 在 .pi/plans/<slug>/gates ⇒ 仓根 = 上四级\n'
		printf 'cd "$REPO" || exit 2\n'
		printf 'RC=0\n'
		printf 'fail() { echo "  FAIL: $*"; RC=1; }\n'
		printf 'ok()   { echo "  ok:   $*"; }\n'
		printf 'skip() { echo "  SKIP: $*"; }\n\n'
		printf 'LANES="%s"\n\n' "${lanes[*]}"
		for l in "${lanes[@]}"; do
			printf 'lane_%s() {\n' "$l"
			printf '  echo "== lane %s =="\n' "$l"
			printf '  # A1 静态不变量（不跑被测件也能判）：TODO\n'
			printf '  fail "A1 未填写判据（模板占位）"\n'
			printf '  # S1 分层自测（真跑，套 timeout -k）：TODO\n'
			printf '  fail "S1 未填写判据（模板占位）"\n'
			printf '  # X 反作弊/阴性对照（门必须会红）：TODO\n'
			printf '}\n\n'
		done
	} >"$dir/gates/_common.sh" || return 1

	# ---- gates/<lane>.sh（逐 lane 可执行入口）----
	for l in "${lanes[@]}"; do
		{
			printf '#!/usr/bin/env bash\n'
			printf '# %s %s lane %s 入口（由 scripts/round-new.sh 生成）\n' "$date" "$slug" "$l"
			printf 'set -uo pipefail\n'
			printf 'GATES=$(cd "$(dirname "$0")" && pwd)\n'
			printf '. "$GATES/_common.sh"\n'
			printf 'lane_%s\n' "$l"
			printf 'echo "== gate rc=$RC =="\n'
			printf 'exit "$RC"\n'
		} >"$dir/gates/$l.sh" || return 1
		chmod +x "$dir/gates/$l.sh" || return 1
	done

	# ---- 薄 gate.sh（调度器：--lane/--all/--list）----
	{
		printf '#!/usr/bin/env bash\n'
		printf '# %s %s gate：薄调度器 --lane <x> | --all | --list（由 scripts/round-new.sh 生成）\n' "$date" "$slug"
		printf '# 退出码：0 = PASS；1 = FAIL；2 = 用法错\n'
		printf '# ★ 骨架占位：每条 lane 只有「未填写判据」的 fail() ⇒ 未填即红，空门不许绿。\n'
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

	echo "[round-new] 生成 $dir"
	echo "  - PLAN.md（lane 表骨架：$(printf '%s ' "${lanes[@]}")）"
	echo "  - gates/_common.sh（共享库）+ gates/{$(printf '%s,' "${lanes[@]}" | sed 's/,$//')}.sh（逐 lane 入口）"
	echo "  - gate.sh（薄调度器；未填判据 ⇒ 恒红，填完再跑）"
}

# ---------------- 自检 ----------------
selftest() {
	local pass=0 total=0
	SELFTEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/round-new-selftest.XXXXXX") || return 1
	tmp=$SELFTEST_TMP
	trap 'rm -rf "${SELFTEST_TMP:-}"' EXIT
	chk() { total=$((total + 1)); if eval "$2"; then pass=$((pass + 1)); echo "  ok   $1"; else echo "  FAIL $1"; fi; }

	gen "$tmp/r1" "示例轮" "2026-12-04" a b >/dev/null 2>&1
	chk "生成 PLAN.md" '[ -f "$tmp/r1/PLAN.md" ]'
	chk "生成 gate.sh" '[ -f "$tmp/r1/gate.sh" ]'
	chk "gate.sh 可执行" '[ -x "$tmp/r1/gate.sh" ]'
	chk "gate.sh 语法" 'bash -n "$tmp/r1/gate.sh"'
	chk "split 形态：gates/_common.sh" '[ -f "$tmp/r1/gates/_common.sh" ]'
	chk "split 形态：gates/a.sh 可执行" '[ -x "$tmp/r1/gates/a.sh" ]'
	chk "split 形态：gates/b.sh 可执行" '[ -x "$tmp/r1/gates/b.sh" ]'
	chk "split 形态：入口各自引用 _common" 'grep -q "_common.sh" "$tmp/r1/gates/a.sh" && grep -q "lane_a" "$tmp/r1/gates/a.sh"'
	chk "薄 gate.sh 内嵌 lane 函数（应为空）" '[ -z "$(grep -E "^lane_[a-z]+\(\)" "$tmp/r1/gate.sh")" ]'
	chk "gate.sh --list 出 2 条" '[ "$(bash "$tmp/r1/gate.sh" --list | wc -l)" = 2 ]'
	chk "PLAN 含两条 lane 行" '[ "$(grep -cE "^\| [ab] \| worker" "$tmp/r1/PLAN.md")" = 2 ]'
	chk "PLAN 含 lane 表头" 'grep -q "| lane | 角色 | 文件边界 | gate 命令 |" "$tmp/r1/PLAN.md"'

	# 空门不许绿：每条 lane 未填判据就必须 rc=1
	local rc=0
	bash "$tmp/r1/gate.sh" --lane a >"$tmp/a.out" 2>&1 || rc=$?
	chk "空门 lane a 判红" '[ "$rc" = 1 ]'
	chk "空门报「未填写判据」" 'grep -q "未填写判据" "$tmp/a.out"'
	rc=0
	bash "$tmp/r1/gates/a.sh" >"$tmp/ga.out" 2>&1 || rc=$?
	chk "空门 gates/a.sh 判红" '[ "$rc" = 1 ]'
	chk "空门 gates/a.sh 报「未填写判据」" 'grep -q "未填写判据" "$tmp/ga.out"'
	rc=0
	bash "$tmp/r1/gate.sh" >"$tmp/all.out" 2>&1 || rc=$?
	chk "空门无参也判红" '[ "$rc" = 1 ]'
	chk "空门覆盖两条 lane" '[ "$(grep -c "^== lane " "$tmp/all.out")" = 2 ]'

	# 用法错
	rc=0
	bash "$tmp/r1/gate.sh" --lane nosuch >/dev/null 2>&1 || rc=$?
	chk "gate 未知 lane ⇒ rc=2" '[ "$rc" = 2 ]'

	# 不覆盖
	echo "MARKER" >"$tmp/r1/PLAN.md"
	rc=0
	gen "$tmp/r1" "示例轮" "2026-12-04" a >/dev/null 2>&1 || rc=$?
	chk "重复生成被拒" '[ "$rc" = 1 ] && [ "$(cat "$tmp/r1/PLAN.md")" = MARKER ]'

	# 生成器本体不覆盖（走命令行而不是内部函数）
	rc=0
	bash "$ROOT_REPO/scripts/round-new.sh" selftest-x --lanes a --root "$tmp" --date 2026-12-04 >/dev/null 2>&1 || rc=$?
	chk "命令行生成成功" '[ "$rc" = 0 ] && [ -f "$tmp/2026-12-04-selftest-x/gate.sh" ]'
	rc=0
	bash "$ROOT_REPO/scripts/round-new.sh" selftest-x --lanes a --root "$tmp" --date 2026-12-04 >/dev/null 2>&1 || rc=$?
	chk "命令行重复生成被拒（rc=1）" '[ "$rc" = 1 ]'
	rc=0
	bash "$ROOT_REPO/scripts/round-new.sh" selftest-x --lanes a --root "$tmp" --date 2026-12-04 --force >/dev/null 2>&1 || rc=$?
	chk "--force 覆盖成功" '[ "$rc" = 0 ]'

	# 用法错：缺 slug / 缺 --lanes / 非法 date
	rc=0
	bash "$ROOT_REPO/scripts/round-new.sh" >/dev/null 2>&1 || rc=$?
	chk "缺参 ⇒ rc=2" '[ "$rc" = 2 ]'
	rc=0
	bash "$ROOT_REPO/scripts/round-new.sh" x --lanes "" --root "$tmp" >/dev/null 2>&1 || rc=$?
	chk "空 --lanes ⇒ rc=2" '[ "$rc" = 2 ]'
	rc=0
	bash "$ROOT_REPO/scripts/round-new.sh" x --lanes a --root "$tmp" --date 2026-13-01 >/dev/null 2>&1 || rc=$?
	chk "非法 date ⇒ rc=2" '[ "$rc" = 2 ]'

	trap - EXIT
	rm -rf "${SELFTEST_TMP:-}"
	echo "== round-new selftest $pass/$total PASS =="
	[ "$pass" = "$total" ]
}

# ---------------- 主 ----------------
[ $# -ge 1 ] || die_usage "缺 <slug>"
case "$1" in
-h | --help) usage; exit 0 ;;
selftest) selftest; exit $? ;;
esac
SLUG=$1
shift

LANES=""
DATE=$(date +%F)
ROOTDIR="$ROOT_REPO/.pi/plans"
DRY=0
FORCE=0
while [ $# -gt 0 ]; do
	case "$1" in
	--lanes) shift; [ $# -gt 0 ] || die_usage "--lanes 需要参数"; LANES=$1 ;;
	--date) shift; [ $# -gt 0 ] || die_usage "--date 需要参数"; DATE=$1 ;;
	--root) shift; [ $# -gt 0 ] || die_usage "--root 需要参数"; ROOTDIR=$1 ;;
	--dry-run) DRY=1 ;;
	--force) FORCE=1 ;;
	*) die_usage "未知参数 $1" ;;
	esac
	shift
done
[ -n "$LANES" ] || die_usage "缺 --lanes（逗号分隔，如 --lanes a,b）"
case "$DATE" in
[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
	[ "$(date -d "$DATE" +%F 2>/dev/null)" = "$DATE" ] || die_usage "非法 --date：$DATE（不是真实日历日）" ;;
*) die_usage "非法 --date：$DATE（要 YYYY-MM-DD）" ;;
esac
IFS=, read -r -a LANE_ARR <<<"$LANES"
[ "${#LANE_ARR[@]}" -ge 1 ] && [ -n "${LANE_ARR[0]}" ] || die_usage "--lanes 为空"
for l in "${LANE_ARR[@]}"; do
	case "$l" in '' | *[!A-Za-z0-9_-]*) die_usage "lane 名非法：'$l'（只允许字母数字 _ -）" ;; esac
done

DIR="$ROOTDIR/$DATE-$SLUG"
# slug 自带日期时不重复加前缀
case "$SLUG" in "$DATE"-*) DIR="$ROOTDIR/$SLUG" ;; esac

if [ "$DRY" = 1 ]; then
	echo "[round-new] dry-run：将生成 $DIR/{PLAN.md,gate.sh}（lanes: ${LANE_ARR[*]}）"
	exit 0
fi
if [ "$FORCE" = 1 ]; then
	gen "$DIR" "$SLUG" "$DATE" --force "${LANE_ARR[@]}" || { echo "round-new: 生成失败" >&2; exit 1; }
else
	gen "$DIR" "$SLUG" "$DATE" "${LANE_ARR[@]}" || exit 1
fi
