#!/usr/bin/env bash
# gate-upstream-dtbs.sh — 上游补丁系列的 DTS 机械门（缺口 N6，2026-12-01）
#
# 为什么有这个：每个上游 DTS 系列出件前都要人肉跑四道门（apply / checkpatch /
# dt_binding_check / dtbs_check）+ 一条 DTB md5 回归对照，步骤散在系列目录的
# GATES.md 里，靠人抄。本脚本把那一套固化成一条命令，并让「跳过」必须带理由
# （诚实 SKIP：不许静默略过一门）。
#
# 用法:
#   kernel/upstream/scripts/gate-upstream-dtbs.sh <patches/upstream/系列目录> [--base <commit>]
#                                 [--jobs N] [--extra-binding <yaml>] [--keep]
#   kernel/upstream/scripts/gate-upstream-dtbs.sh --self-test
#
# 门（按序，每门前置依赖未过则后续门 SKIP 并写明原因）:
#   G1 逐枚 `git apply --check` + 成套 apply（N/N 计数）
#   G2 逐枚 `checkpatch.pl --strict --no-tree`（stdin 喂，PITFALLS #725）
#   G3 系列改了 binding ⇒ `make dt_binding_check`
#   G4 系列改了 dts/dtsi ⇒ `make CHECK_DTBS=1 <dtb…>`，按诊断行计数（PITFALLS #696）
#   G5 系列 README/GATES 记了 elden DTB md5 ⇒ 复算对照
#
# 退出码（三态，不许含混）:
#   0 = 全绿（可以带 SKIP，但每门 SKIP 都打印了原因）
#   1 = 有门红
#   2 = 输入/环境不满足（系列目录/补丁/基线/工具缺失等，一门都没跑成）
#
# 判绿口径（与 device/archive/20261219-reports-old/upstream-readiness-audit-20261201.md §2 一致）:
#   - checkpatch 只看 ERROR：`added, moved or deleted file(s), does MAINTAINERS
#     need updating?` 这类 W 是 v7–v10 同款提示，不修也不判红（计数照打）。
#   - dtbs_check 不看 rc：`scripts/Makefile.dtbs:cmd_dtb_check` 末尾 `|| true`（PITFALLS #696），
#     判据 = `^arch/…\.dtb: ` 开头的诊断行数。
#   - dt_binding_check 不看 `DT_SCHEMA_FILES` 捷径：7.4-rc5 的
#     `Documentation/devicetree/bindings/Makefile:find_cmd` 是把
#     `,<DT_SCHEMA_FILES>` 当**一个** `grep -F` 固定串，实测命中 0 个文件
#     ⇒ 限定的只是「例子 dtb 全不编」，等于假绿。所以这里永远跑全量。
#
# 约束: 不联网；只读系列目录；写盘限于 ~/y700-elden/kernel/cache/trees/{active（worktree）,gate-dtbs（obj/日志）}
#       （GATE_DTBS_WT_ROOT / GATE_DTBS_WORK_ROOT 可覆盖）；不改仓库任何既有文件；不外发、不 commit。

set -eu

# pre-commit hook 会导出 GIT_DIR/GIT_INDEX_FILE 等（PITFALLS #874）：本脚本只在显式 -C/路径上工作，
# 继承 hook 环境会让 `worktree add` 拿父仓的 index 而建不出树 ⇒ 入口处一律剥掉。
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH

SELF="$(readlink -f "$0")"
ROOT="$(cd "$(dirname "$SELF")/../../.." && pwd)"

# git common dir：本机内核源码真源（不是 kernel/cache/build/* 里的一次性 worktree）。
KREPO="${GATE_DTBS_REPO:-/home/xuqianhui/y700-elden/kernel/cache/src/geekidos-linux}"
BASE_DEFAULT=fe6ff8d5d675c	# 7.4-rc5（上游发包默认基线，见 TASKS/README.md §7）
# 本仓唯一机型（AGENTS.md：「机型唯一」）⇒ 诊断/md5 只看这一枚 dtb。
BOARD_DTB=qcom/sm8750-lenovo-elden.dtb
DTSTREE_ARM64=arch/arm64/boot/dts
WT_ROOT=${GATE_DTBS_WT_ROOT:-${TREE_LEASE_ROOT:-$HOME/y700-elden/kernel/cache/trees}/active}   # 树根（默认 active/，接 tree-lease）
WORK_ROOT=${GATE_DTBS_WORK_ROOT:-${TREE_LEASE_ROOT:-$HOME/y700-elden/kernel/cache/trees}/gate-dtbs}  # obj/日志（不是 worktree，不占 active/）
SELFTEST_OUT=/tmp/gate-dtbs-selftest
SELFTEST_FULL=${GATE_DTBS_SELFTEST_FULL:-0}  # 0=快速自检（只验 G1/G2 正反样本）；1=连 G3/G4 内核 make 也真跑（约 10min+）
# tree-lease：树根 = active/ 时建树/收尾都走租约（owner=y700-elden:gate-upstream-dtbs）。
# TTL 0 = 不自动回收：本门的树本来就是 --keep 跨轮复用的缓存；不 keep 时 cleanup 会 release。
TREE_LEASE=${GATE_DTBS_TREE_LEASE:-$ROOT/kernel/build/scripts/tree-lease.sh}
TREES_ROOT=${TREE_LEASE_ROOT:-$HOME/y700-elden/kernel/cache/trees}
ACTIVE_DIR=$TREES_ROOT/active
LEASE_TTL=${GATE_DTBS_LEASE_TTL:-0}

CROSS=aarch64-linux-gnu-
JOBS=4		# 只是向 build-slot 申请的并行度；实得值可能更小（kmake 用授予值编）
BASE="$BASE_DEFAULT"
KEEP=0
EXTRA_BINDINGS=()	# 系列外依赖的 binding yaml（临时并进树，只为让 dtbs_check 能匹配）

# 门结果账：GATE_LINES 逐行打印，REDS/SKIPS 记账
GATE_LINES=()
REDS=0
SKIPS=0

say() { printf '%s\n' "$*"; }
die_env() { say "ENV-FAIL: $*" >&2; exit 2; }

hr() { printf '%s\n' "----------------------------------------------------------------"; }

# kmake <超时秒数> <make 目标/变量...> —— 本门的内核构建通道。
# 为什么要它：G3/G4 的 make 是内核构建，旧版用自建 `make -j$JOBS` 通道 ⇒ build-slot 只在
# 注释里，槽位纪律只覆盖 kbuild() 这一条实现。不能直接换成 kbuild()：kbuild 是 shell 函数，
# 套不进本轮原有的 `timeout` 边界（那是卡死 dt-validate/make 挂死的，不是装饰）。所以这里
# 复用**同一套槽位口径**：编前 take、用授予值当 -j、编后 drop（drop 恒在 make 之后）。
# 拿不到槽位时按原 JOBS 编并打印警告（与 kbuild 同口径：不静默提速）。
kmake() {
	local dur=$1; shift
	local owner jobs=$JOBS g rc=0
	owner="y700-elden:kbuild-$(basename "${0%.sh}")"
	if command -v build-slot >/dev/null 2>&1 &&
		g=$(build-slot take "$owner" --jobs "$jobs" --pid $$ --quiet 2>/dev/null) &&
		[ -n "$g" ] && [ "$g" -ge 1 ] 2>/dev/null; then
		[ "$g" = "$jobs" ] || say "   build-slot: 申请 -j$jobs，实得 -j$g（他人在用，口径见硬规则 17）"
		jobs=$g
	else
		say "   WARNING: build-slot 未取到槽位，按 -j$jobs 直接编（未公示）"
	fi
	timeout -k 10 "$dur" make -j"$jobs" -C "$WT" ARCH=arm64 CROSS_COMPILE="$CROSS" O="$OBJ" "$@" || rc=$?
	build-slot drop --owner "$owner" >/dev/null 2>&1 || true
	return $rc
}

# 规范化某个 worktree 的 git common dir（主/链接 worktree 的相对 vs 绝对差异）
common_abs() { ( cd "$1" && readlink -f "$(git rev-parse --git-common-dir)" ) 2>/dev/null; }

# ---------------------------------------------------------------- lease（树地契）
# 树根不在 active/（GATE_DTBS_WT_ROOT 指到别处）⇒ 不登记：登记簿的路径就是 active/<tag>，
# 两套树根混用会让 lease 路径与实际树错位。
LEASE_ID=""
lease_ready() { [ "$(readlink -f "$WT_ROOT" 2>/dev/null)" = "$(readlink -f "$ACTIVE_DIR" 2>/dev/null)" ]; }
lease_renew() { # $1=tag —— 已在租就续（心跳）；不在租返回 1
	[ -e "$TREES_ROOT/.leases/$1.lease" ] || return 1
	TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" renew "$1" >/dev/null 2>&1 || return 1
	LEASE_ID="$1"; return 0
}
lease_take() { # $1=tag $2=committish
	LEASE_ID="$1"   # 先占上：take 被打断时收尾才知道该清哪棵树
	TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" take "y700-elden:gate-upstream-dtbs" "$1" \
		--base "$KREPO" --sha "$2" --ttl "$LEASE_TTL" >>"$LOGDIR/worktree.log" 2>&1 || return 1
	return 0
}
# 收尾：有租约走 release；lease 还没写出来（`worktree add` 中途被 timeout/SIGTERM 打断）时补一手
# worktree remove —— 否则留下一棵「无主树」，正是本节要灭的那种。
lease_release() {
	[ -n "$LEASE_ID" ] || return 0
	local tag="$LEASE_ID"
	LEASE_ID=""
	if [ -e "$TREES_ROOT/.leases/$tag.lease" ]; then
		TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" release "$tag" >/dev/null 2>&1 \
			|| say " warn: tree-lease release $tag 失败（可手动重试）"
	elif [ -d "$WT_ROOT/$tag" ]; then
		git -C "$KREPO" worktree remove --force "$WT_ROOT/$tag" >/dev/null 2>&1 || rm -rf "$WT_ROOT/$tag"
		git -C "$KREPO" worktree prune >/dev/null 2>&1 || true
	fi
	return 0
}

# record <门名> <GREEN|RED|SKIP> <一句话证据>
record() {
	GATE_LINES+=("$(printf '%-6s %-4s %s' "$1" "$2" "$3")")
	case "$2" in
		RED) REDS=$((REDS + 1)) ;;
		SKIP) SKIPS=$((SKIPS + 1)) ;;
	esac
}

usage() {
	sed -n '3,40p' "$SELF" | sed 's/^# \{0,1\}//'
	exit 0
}

# ---------------------------------------------------------------- 环境预检

need_cmd() {
	command -v "$1" >/dev/null 2>&1 || die_env "缺命令 $1（本脚本不装依赖，请先补齐）"
}

preflight_tools() {
	need_cmd git
	need_cmd make
	need_cmd perl
	need_cmd md5sum
	need_cmd timeout
	need_cmd "${CROSS}gcc"
	# dt_binding_check 的两个外部工具：缺了 make 会失败，那会被记成「门红」而其实是环境问题
	need_cmd dt-doc-validate
	need_cmd yamllint
}

# ---------------------------------------------------------------- 单次门运行

# 全局状态（run_gate 里赋值，汇总用）
WT=""
OBJ=""
LOGDIR=""
CHANGED=()
BINDING_CHANGED=()
DTS_CHANGED=()

cleanup() {
	[ -n "$WT" ] || return 0
	[ "${KEEP}" = 1 ] && { say "保留 worktree=$WT obj=$OBJ（--keep，复跑可省一次全量编译）"; return 0; }
	if [ -n "$LEASE_ID" ]; then
		lease_release   # release 自己做 worktree remove --force + prune
	else
		git -C "$KREPO" worktree remove --force "$WT" >/dev/null 2>&1 || rm -rf "$WT"
		git -C "$KREPO" worktree prune >/dev/null 2>&1 || true
	fi
	rm -rf "$OBJ"
	return 0
}

# setup_worktree <series-dir>
# 复用同路径 worktree：dt_binding_check 全量要 ~10 min（-j6），复跑靠的是同一份 obj 增量。
setup_worktree() {
	local series="$1" name ours=0 leased=0
	name="$(basename "$series")"
	WT="$WT_ROOT/$name"
	OBJ="$WORK_ROOT/$name-obj"
	LOGDIR="$WORK_ROOT/$name-logs"
	mkdir -p "$WT_ROOT" "$WORK_ROOT" "$LOGDIR"

	# 主 worktree 里 `rev-parse --git-common-dir` 回相对路径（`.git`），
	# 链接 worktree 里回绝对路径 ⇒ 两边都先 cd 到根再 readlink -f 才能比。
	if [ -d "$WT" ] && \
	   git -C "$WT" rev-parse --is-inside-work-tree >/dev/null 2>&1 && \
	   [ "$(common_abs "$WT")" = "$(common_abs "$KREPO")" ]; then ours=1; fi
	if lease_ready && lease_renew "$name"; then leased=1; fi

	if [ "$ours" = 1 ] && { ! lease_ready || [ "$leased" = 1 ]; }; then
		say " worktree: 复用 $WT（回基线 $(git -C "$WT" rev-parse --short=12 "$BASE") + clean -xffd）"
		timeout -k 10 600 git -C "$WT" checkout --detach --force "$BASE" >>"$LOGDIR/worktree.log" 2>&1 \
			|| die_env "worktree 回基线失败（见 $LOGDIR/worktree.log）"
		timeout -k 10 600 git -C "$WT" clean -xffdq || die_env "worktree clean 失败"
	else
		# 残留目录 / 别的仓库的 worktree / 树在 active/ 却没 lease 登记：清掉重建，不猜。
		# prune 必须先跑：目录被删但注册还在时，`worktree add` 会报「丢失但已经注册」。
		lease_release
		[ -e "$WT" ] && rm -rf "$WT"
		git -C "$KREPO" worktree prune >/dev/null 2>&1 || true
		if lease_ready; then
			say " worktree: tree-lease take $name（新建 $WT）"
			lease_take "$name" "$BASE" || die_env "tree-lease take 失败（tag=$name，看 kernel/build/scripts/tree-lease.sh list）"
		else
			say " worktree: 新建 $WT（树根不在 active/ ⇒ 不登记租约）"
			timeout -k 10 900 git -C "$KREPO" worktree add --detach "$WT" "$BASE" \
				>>"$LOGDIR/worktree.log" 2>&1 || die_env "worktree add 失败（见 $LOGDIR/worktree.log）"
		fi
	fi
	[ -x "$WT/scripts/checkpatch.pl" ] || die_env "基线树里没有 scripts/checkpatch.pl（基线 $BASE 不对劲）"
}

# ---------------------------------------------------------------- G1 落树

gate_apply() {
	local p rc ok=0 total applied=0 i=0
	total="${#PATCHES[@]}"
	for p in "${PATCHES[@]}"; do
		i=$((i + 1))
		rc=0
		timeout -k 5 180 git -C "$WT" apply --check -v "$p" >"$LOGDIR/g1-check-$i.log" 2>&1 || rc=$?
		if [ "$rc" = 0 ]; then
			ok=$((ok + 1))
			say "   --check $(basename "$p") rc=0"
		else
			say "   --check $(basename "$p") rc=$rc（见 g1-check-$i.log）"
			tail -5 "$LOGDIR/g1-check-$i.log" | sed 's/^/      /'
		fi
	done
	say "   --check: $ok/$total"
	if [ "$ok" -ne "$total" ]; then
		record G1 RED "--check $ok/$total（有枚不落树，见 $LOGDIR/g1-check-*.log）"
		return 1
	fi

	for p in "${PATCHES[@]}"; do
		rc=0
		timeout -k 5 180 git -C "$WT" apply "$p" >>"$LOGDIR/g1-apply.log" 2>&1 || rc=$?
		[ "$rc" = 0 ] || break
		applied=$((applied + 1))
	done
	say "   成套 apply: $applied/$total"
	if [ "$applied" -ne "$total" ]; then
		record G1 RED "apply $applied/$total（见 $LOGDIR/g1-apply.log）"
		return 1
	fi
	record G1 GREEN "$total/$total apply --check rc=0 + 成套 apply 落树"
	return 0
}

# 落树后从工作区状态反推系列改了哪几类文件（新文件是 untracked，--porcelain 才看得见）
collect_changed() {
	local f line
	while IFS= read -r line; do
		f="${line#?? }"
		[ -n "$f" ] || continue
		CHANGED+=("$f")
		case "$f" in
			Documentation/devicetree/bindings/*.yaml|Documentation/devicetree/bindings/*.yml)
				BINDING_CHANGED+=("$f") ;;
			# case 的 `*` 跨 `/`，所以这两条已覆盖子目录里的 dts/dtsi
			arch/*/boot/dts/*.dts|arch/*/boot/dts/*.dtsi)
				DTS_CHANGED+=("$f") ;;
		esac
	done < <(git -C "$WT" status --porcelain --untracked-files=all)
	say "   改动文件 ${#CHANGED[@]} 个（binding ${#BINDING_CHANGED[@]} / dts ${#DTS_CHANGED[@]}）"
	local x
	for x in "${CHANGED[@]}"; do say "      $x"; done
}

# ---------------------------------------------------------------- 外依赖 binding

# --extra-binding 的口径：yaml 里的 `$id:` 自带目标路径
#   $id: http://devicetree.org/schemas/regulator/willsemi,wl2868c.yaml#
#   ⇒ Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml
# 这样调用方不需要额外知道「放哪」。放不进去就 SKIP 并说清楚，不静默跳过。
install_extra_bindings() {
	local y id sub dest
	for y in "${EXTRA_BINDINGS[@]}"; do
		[ -f "$y" ] || die_env "--extra-binding 给的 $y 不存在"
		id="$(grep -m1 '^\$id:' "$y" 2>/dev/null || true)"
		# `$id:` 带尾 `#`（`…/willsemi,wl2868c.yaml#`）⇒ 必须去掉，否则文件名变 `…yaml#`，
		# `find -name '*.yaml'` 找不到它，binding 等于没并树。
		sub="$(printf '%s' "$id" | sed -n 's|.*devicetree\.org/schemas/||p' | sed 's/#.*$//')"
		if [ -z "$sub" ]; then
			say "   extra-binding $(basename "$y"): 无 \$id 行 ⇒ 无法定位目标路径（跳过该 yaml）"
			continue
		fi
		dest="$WT/Documentation/devicetree/bindings/$sub"
		if [ -e "$dest" ]; then
			say "   extra-binding $(basename "$y"): 树内已有 $sub ⇒ 不需要并树（跳过）"
			continue
		fi
		mkdir -p "$(dirname "$dest")"
		cp "$y" "$dest"
		say "   extra-binding: 并树 $(basename "$y") -> Documentation/devicetree/bindings/$sub"
	done
}

# ---------------------------------------------------------------- G2 checkpatch

gate_checkpatch() {
	local p rc bad=0 errs=0 warns=0 line e w
	for p in "${PATCHES[@]}"; do
		# 必须 stdin（PITFALLS #725：`checkpatch.pl <file.patch>` 可能把补丁当源码文件解析）
		rc=0
		timeout -k 5 300 perl "$WT/scripts/checkpatch.pl" --no-tree --strict - \
			< "$p" >"$LOGDIR/g2-checkpatch-$(basename "$p").log" 2>&1 || rc=$?
		line="$(grep -E '^total: ' "$LOGDIR/g2-checkpatch-$(basename "$p").log" | tail -1 || true)"
		say "   $(basename "$p"): ${line:-无 total 行（rc=$rc）}"
		if [ -z "$line" ]; then
			bad=$((bad + 1))
			continue
		fi
		e="$(printf '%s' "$line" | sed -n 's/^total: \([0-9]*\) errors.*/\1/p')"
		w="$(printf '%s' "$line" | sed -n 's/.*, \([0-9]*\) warnings.*/\1/p')"
		errs=$((errs + ${e:-0}))
		warns=$((warns + ${w:-0}))
		[ "${e:-0}" = 0 ] || bad=$((bad + 1))
	done
	if [ "$bad" -gt 0 ]; then
		record G2 RED "$bad/$((${#PATCHES[@]})) 枚有 ERROR（$errs E / $warns W 合计）"
		return 1
	fi
	record G2 GREEN "$((${#PATCHES[@]})) 枚 0 ERROR（W 合计 $warns；口径=只看 E，逐枚日志 g2-checkpatch-*.log）"
	return 0
}

# ---------------------------------------------------------------- G3 dt_binding_check

gate_binding_check() {
	if [ "${GATE_DTBS_IN_SELFTEST:-0}" = 1 ] && [ "$SELFTEST_FULL" != 1 ]; then
		record G3 SKIP "self-test 快速模式：略过全量 dt_binding_check（需 --self-test 配 GATE_DTBS_SELFTEST_FULL=1）"
		return 0
	fi
	if [ "${#BINDING_CHANGED[@]}" -eq 0 ]; then
		record G3 SKIP "系列未改 Documentation/devicetree/bindings（无 binding 可检）"
		return 0
	fi
	say "   全量 make dt_binding_check（7.4-rc5 上约 10 min/-j6，obj 增量后复跑很快）"
	local rc=0
	# 全量 dt_binding_check（kmake = 内核构建通道：build-slot 授予的 -j + 原超时边界）
	kmake 3600 dt_binding_check >"$LOGDIR/g3-dt-binding-check.log" 2>&1 || rc=$?
	say "   rc=$rc（日志 g3-dt-binding-check.log，$(wc -l <"$LOGDIR/g3-dt-binding-check.log") 行）"
	if [ "$rc" != 0 ]; then
		grep -E 'ERROR|Error|error:' "$LOGDIR/g3-dt-binding-check.log" | head -10 | sed 's/^/      /' || true
		record G3 RED "dt_binding_check rc=$rc"
		return 1
	fi
	record G3 GREEN "dt_binding_check rc=0（含 CHKDT/LINT/STYLE/examples）"
	return 0
}

# ---------------------------------------------------------------- G4 dtbs_check

gate_dtbs_check() {
	if [ "${GATE_DTBS_IN_SELFTEST:-0}" = 1 ] && [ "$SELFTEST_FULL" != 1 ]; then
		record G4 SKIP "self-test 快速模式：略过 dtbs_check 内核 make（需 --self-test 配 GATE_DTBS_SELFTEST_FULL=1）"
		return 0
	fi
	if [ "${#DTS_CHANGED[@]}" -eq 0 ]; then
		record G4 SKIP "系列未改 arch/*/boot/dts/**/*.dts|dtsi（无 dtb 可检）"
		return 0
	fi
	# 目标 = 系列改的 arm64 dts（make 目标要 .dtb，不是 .dts）+ elden 板本身
	# （改 dtsi 时板 dtb 才是实际受影响者）。路径必须相对 dtstree（PITFALLS #696）。
	local targets=() t rel
	for t in "${DTS_CHANGED[@]}"; do
		case "$t" in
			"$DTSTREE_ARM64"/*.dts)
				rel="${t#"$DTSTREE_ARM64"/}"
				targets+=("${rel%.dts}.dtb") ;;
		esac
	done
	targets+=("$BOARD_DTB")
	# --base 时改的板 + 默认板可能重合，去重后再交给 make
	local uniq=()
	while IFS= read -r t; do uniq+=("$t"); done < <(printf '%s\n' "${targets[@]}" | sort -u)
	targets=("${uniq[@]}")
	# 基线树的板文件是 .dts；.dtb 是构建产物。这里查源码里在不在。
	[ -f "$WT/$DTSTREE_ARM64/${BOARD_DTB%.dtb}.dts" ] || { record G4 SKIP "树内无 ${BOARD_DTB%.dtb}.dts（该基线还没有这块板）"; return 0; }

	local rc=0
	kmake 900 defconfig >"$LOGDIR/g4-defconfig.log" 2>&1 || rc=$?
	[ "$rc" = 0 ] || { record G4 RED "defconfig rc=$rc"; return 1; }

	# binding 变了 processed-schema.json 不一定重建（PITFALLS #696）⇒ 删掉强制全量重生成，
	# 否则 schema 是旧的，诊断数会假绿。
	rm -f "$OBJ/Documentation/devicetree/bindings/processed-schema.json"

	say "   目标 dtb: ${targets[*]}"
	rc=0
	kmake 3600 CHECK_DTBS=1 "${targets[@]}" >"$LOGDIR/g4-dtbs-check.log" 2>&1 || rc=$?

	# rc 不可作判据（cmd_dtb_check 带 `|| true`）；例外是构建失败/校验器崩溃，那 rc 会非 0
	if grep -qE '^Traceback|TypeError' "$LOGDIR/g4-dtbs-check.log"; then
		record G4 RED "dt-validate 崩溃（日志有 Traceback，需重跑；不作绿）"
		return 1
	fi
	if [ "$rc" != 0 ]; then
		tail -10 "$LOGDIR/g4-dtbs-check.log" | sed 's/^/      /'
		record G4 RED "dtbs 构建 rc=$rc（见 g4-dtbs-check.log）"
		return 1
	fi

	local all elden
	all="$(grep -cE '^arch/[^:]*\.dtb: ' "$LOGDIR/g4-dtbs-check.log" || true)"
	elden="$(grep -cE "^arch/arm64/boot/dts/$BOARD_DTB: " "$LOGDIR/g4-dtbs-check.log" || true)"
	say "   诊断: 合计 $all 条；$BOARD_DTB $elden 条"
	if [ "$all" -gt 0 ]; then
		grep -E '^arch/[^:]*\.dtb: ' "$LOGDIR/g4-dtbs-check.log" | head -20 | sed 's/^/      /' || true
		record G4 RED "$all 条诊断（$BOARD_DTB $elden 条），见 g4-dtbs-check.log"
		return 1
	fi
	record G4 GREEN "${#targets[@]} 枚 dtb 0 诊断（$BOARD_DTB 0 条）"
	return 0
}

# ---------------------------------------------------------------- G5 DTB md5

gate_dtb_md5() {
	local dtb="$OBJ/$DTSTREE_ARM64/$BOARD_DTB"
	if [ ! -f "$dtb" ]; then
		record G5 SKIP "本次没编出 $BOARD_DTB（G4 跳过或未过）⇒ 无 md5 可对照"
		return 0
	fi
	local files=() f
	for f in "$SERIES/README.md" "$SERIES/GATES.md"; do
		[ -f "$f" ] && files+=("$f")
	done
	for f in "$SERIES"/logs/*; do
		[ -f "$f" ] && files+=("$f")
	done
	if [ "${#files[@]}" -eq 0 ]; then
		record G5 SKIP "系列目录无 README.md/GATES.md/logs ⇒ 无 md5 记录"
		return 0
	fi

	local want
	want="$(md5sum "$dtb" | cut -d' ' -f1)"
	say "   复算 md5: $want  $BOARD_DTB"

	local pairs=() line val path needle bad=0 compared=0
	needle="$(basename "$BOARD_DTB")"
	# 全量记录形如：`50f7cede1d01a45f9c1eb647b4577cc4  arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb`
	# 同一记录会在 GATES.md 与 device/logs/ 里重复出现 ⇒ 去重后才计数，免得「6 条一致」看着像六份独立证据。
	while IFS= read -r line; do
		[ -n "$line" ] && pairs+=("$line")
	done < <(grep -ohE '[0-9a-f]{32}[[:space:]]+[^[:space:]]*\.dtb' "${files[@]}" 2>/dev/null | sort -u || true)
	for line in "${pairs[@]:-}"; do
		[ -n "$line" ] || continue
		val="${line%%[[:space:]]*}"
		path="${line##*[[:space:]]}"
		[ "$(basename "$path")" = "$needle" ] || continue
		compared=$((compared + 1))
		if [ "$val" = "$want" ]; then
			say "   记录(全量) $val = 一致"
		else
			say "   记录(全量) $val ≠ 复算，见 $path"
			bad=$((bad + 1))
		fi
	done

	# 截断记录（README 表里的 `50f7cede…`）：同一行往往还带着上一代的对照值
	# （v10 README：「elden `50f7cede…`（v9 `4707d3de…`）」）⇒ 多条时不作判据，
	# 只打印；全量记录（带 .dtb 路径的那种）才是可判红的证据。
	local pres=() pre judged_pre=0
	while IFS= read -r pre; do
		[ -n "$pre" ] && pres+=("$pre")
	done < <(grep -h 'elden' "${files[@]}" 2>/dev/null \
			| grep -ohE '[0-9a-f]{8,31}(…|\.\.\.)' | sed 's/[….].*//' | sort -u || true)
	if [ "${#pres[@]}" -eq 1 ]; then
		judged_pre=1
		compared=$((compared + 1))
		case "$want" in
			"${pres[0]}"*) say "   记录(截断) ${pres[0]}… = 一致" ;;
			*) say "   记录(截断) ${pres[0]}… ≠ 复算前 ${#pres[0]} 位"; bad=$((bad + 1)) ;;
		esac
	elif [ "${#pres[@]}" -gt 1 ]; then
		for pre in "${pres[@]}"; do
			case "$want" in
				"$pre"*) say "   参考(截断) $pre… = 一致（不作判据：同一行还记了上一代值）" ;;
				*) say "   参考(截断) $pre… ≠ 复算（可能是上一代对照值，不作判据）" ;;
			esac
		done
	fi

	if [ "$compared" -eq 0 ]; then
		record G5 SKIP "有 md5 字样但无可判记录（全量 $needle 记录 0 条，截断记录 ${#pres[@]} 条且歧义）"
		return 0
	fi
	if [ "$bad" -gt 0 ]; then
		record G5 RED "$bad/$compared 条记录与复算不符（md5=$want）"
		return 1
	fi
	record G5 GREEN "$compared 条 md5 记录一致（$want；截断值已判=$judged_pre）"
	return 0
}

# ---------------------------------------------------------------- 汇总

summary() {
	local l
	hr
	say "门禁汇总（系列 $(basename "$SERIES")，基线 $(git -C "$KREPO" rev-parse --short=12 "$BASE")）"
	hr
	for l in "${GATE_LINES[@]}"; do say "  $l"; done
	hr
	say "RED=$REDS SKIP=$SKIPS 日志=$LOGDIR"
}

# ---------------------------------------------------------------- main

run_gate() {
	preflight_tools
	[ -d "$SERIES" ] || die_env "系列目录不存在: $SERIES"
	[ -f "$KREPO/scripts/checkpatch.pl" ] || die_env "内核仓库不对: $KREPO"

	local p
	# cover letter（0000）是邮件正文，不是 diff：`git apply --check` 必报「输入中没有合法补丁」
	# （rc=128），checkpatch 也不检它 ⇒ 只把真补丁算进 N/N。
	PATCHES=()
	COVERS=()
	while IFS= read -r p; do
		case "$(basename "$p")" in
			*0000*|*cover*) COVERS+=("$p") ;;
			*) PATCHES+=("$p") ;;
		esac
	done < <(find "$SERIES" -maxdepth 1 -name '*.patch' | sort)
	[ "${#PATCHES[@]}" -gt 0 ] || die_env "$SERIES 内没有可落树的 *.patch（只有 cover？）"
	git -C "$KREPO" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null \
		|| die_env "基线 $BASE 不在 $KREPO"

	local desc
	desc="$(git -C "$KREPO" log -1 --format='%h %s' "$BASE")"
	hr
	say "门禁: $SERIES"
	say " 基线: $desc"
	say " 仓库: $KREPO（git common dir）"
	say " 补丁: ${#PATCHES[@]} 枚（另 cover ${#COVERS[@]} 枚不计），jobs=$JOBS，base=$BASE"
	hr

	setup_worktree "$SERIES"

	if gate_apply; then
		# 先记账「系列自己改了什么」，再把外依赖 binding 并树，
		# 否则外依赖会被当成系列改动统计进去。
		collect_changed
		install_extra_bindings
	else
		# 树没成型 ⇒ 后面每门都诚实 SKIP，不伪造绿
		record G2 SKIP "G1 未过 ⇒ 树未成型，checkpatch 不重跑"
		record G3 SKIP "G1 未过 ⇒ 树未成型"
		record G4 SKIP "G1 未过 ⇒ 树未成型"
		record G5 SKIP "G1 未过 ⇒ 树未成型"
		summary
		return 1
	fi

	gate_checkpatch || true
	gate_binding_check || true
	gate_dtbs_check || true
	gate_dtb_md5 || true

	summary
	[ "$REDS" -eq 0 ] || return 1
	return 0
}

# ---------------------------------------------------------------- 自检

# --self-test：正样本必须 rc=0，反样本（改坏一枚补丁）必须 rc=1。
# 默认快速模式（只验 G1/G2，秒级）；GATE_DTBS_SELFTEST_FULL=1 才连 G3/G4 内核 make 真跑（约 10min+）。
# 两面都真跑并落日志 —— 「门会红」这件事只有真红过一次才算验过。
#
# 正样本夹具（2026-12-06 修）：v10 系列投出后 patch 件按 2026-12-02 的仓库整理
# 移进 `archive/topics/patches-upstream/`，`kernel/dts/drafts/elden-dts-v10-20261126/`
# 只剩 README/GATES 空壳 ⇒ 旧写法恒 rc=2（「只有 cover」）。现在按候选列表取第一个
# 真带 *.patch 的目录，并把缺夹具报成一句可读的 ENV-FAIL。
SELFTEST_FIXTURE_CANDIDATES=(
	"$ROOT/kernel/dts/drafts/elden-dts-v10-20261126"
	"$ROOT/kernel/dts/archive/topics/patches-upstream/elden-dts-v10-20261126"
)
self_test() {
	local pos="" cand
	for cand in "${SELFTEST_FIXTURE_CANDIDATES[@]}"; do
		if ls -1 "$cand"/*.patch >/dev/null 2>&1; then pos=$cand; break; fi
	done
	[ -n "$pos" ] || die_env "自检正样本找不到（候选：${SELFTEST_FIXTURE_CANDIDATES[*]}；都缺 *.patch）"
	local args=() pos_rc=0 neg_rc=0 broken="$SELFTEST_OUT/series-broken"
	rm -rf "$SELFTEST_OUT"
	mkdir -p "$SELFTEST_OUT"

	# v10 的外依赖 = wl2868c binding（系列外，上游 for-7.5 才合入）。带走它才能 0 诊断；
	# 文件不在就不带，正样本仍应绿（只是 G4 会因那条「缺 schema」诊断红 —— 见下）。
	local dep="$pos/logs/merged-for-7.5-willsemi,wl2868c.yaml"
	args=(--jobs "$JOBS")
	[ -f "$dep" ] && args+=(--extra-binding "$dep")

	say "[self-test 1/2] 正样本 $pos 期望 rc=0"
	env GATE_DTBS_IN_SELFTEST=1 bash "$SELF" "$pos" "${args[@]}" >"$SELFTEST_OUT/positive.log" 2>&1 || pos_rc=$?
	say "  实际 rc=$pos_rc（日志 $SELFTEST_OUT/positive.log）"

	say "[self-test 2/2] 反样本（拷一份改坏一枚补丁的上下文行）期望 rc=1"
	cp -a "$pos" "$broken"
	local last
	last="$(find "$broken" -maxdepth 1 -name '*.patch' ! -name '*0000*' ! -name '*cover*' | sort | tail -1)"
	[ -n "$last" ] || die_env "反样本里找不到可改坏的补丁"
	# 破坏手法：把第 1 个 hunk 的第一条上下文行换成不存在的文本 ⇒ `git apply --check` 必红。
	# （不能改文件名：new file patch 换个名字照样能 apply，那样反样本测不出东西）
	awk 'BEGIN{done=0} /^@@/ {inhunk=1} inhunk && !done && /^ / {print " GATE-SELFTEST-BROKEN-CONTEXT"; done=1; next} {print}' \
		"$last" > "$last.broken" && mv "$last.broken" "$last"
	say "   改坏: $(basename "$last")（首条上下文行 → GATE-SELFTEST-BROKEN-CONTEXT）"
	env GATE_DTBS_IN_SELFTEST=1 bash "$SELF" "$broken" "${args[@]}" >"$SELFTEST_OUT/negative.log" 2>&1 || neg_rc=$?
	say "   实际 rc=$neg_rc（日志 $SELFTEST_OUT/negative.log）"

	hr
	if [ "$pos_rc" = 0 ] && [ "$neg_rc" = 1 ]; then
		say "SELF-TEST PASS：正样本 rc=0，反样本 rc=1（日志 $SELFTEST_OUT/）"
		return 0
	fi
	say "SELF-TEST FAIL：期望 0/1，实际 $pos_rc/$neg_rc（日志 $SELFTEST_OUT/）"
	return 1
}

# ---------------------------------------------------------------- 参数

SERIES=""
SELFTEST=0
[ "$#" -gt 0 ] || usage
while [ "$#" -gt 0 ]; do
	case "$1" in
		--base) [ "$#" -ge 2 ] || die_env "--base 需要参数"; BASE="$2"; shift 2 ;;
		--jobs) [ "$#" -ge 2 ] || die_env "--jobs 需要参数"; JOBS="$2"; shift 2 ;;
		--extra-binding)
			[ "$#" -ge 2 ] || die_env "--extra-binding 需要参数"
			EXTRA_BINDINGS+=("$(readlink -f "$2")"); shift 2 ;;
		--keep) KEEP=1; shift ;;
		# 只置标志：先解析完再派发，否则 `--self-test --jobs 6` 的 --jobs 会被吃掉
		--self-test) SELFTEST=1; shift ;;
		-h|--help) usage ;;
		-*) die_env "未知参数 $1（--help 看用法）" ;;
		*)
			[ -z "$SERIES" ] || die_env "只接受一个系列目录（多余参数 $1）"
			SERIES="$1"; shift ;;
	esac
done
case "$JOBS" in ''|*[!0-9]*) die_env "--jobs 必须是正整数";; esac
[ "$JOBS" -gt 0 ] || die_env "--jobs 必须是正整数"

if [ "$SELFTEST" = 1 ]; then
	[ -z "$SERIES" ] || die_env "--self-test 不接受系列目录参数（自检自带正/反样本）"
	trap cleanup EXIT
	rc=0
	self_test || rc=$?
	exit "$rc"
fi

[ -n "$SERIES" ] || die_env "缺系列目录参数"
SERIES="$(readlink -f "$SERIES")"
trap cleanup EXIT
rc=0
run_gate || rc=$?
exit "$rc"
