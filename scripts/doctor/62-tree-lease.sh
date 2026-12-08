#!/bin/bash
# 62-tree-lease.sh — §62 内核树地契门（`/tmp` 新树 / 过期 lease / 未登记 worktree，三判据只 WARN）。
#
# 立此节的原因（reports/tmp-tree-policy-20261208.md §4–§6）：一次性内核树全建在 `/tmp`（74 份报告
# 有足迹），建树无 owner、收尾无触发点，`/tmp` 又是根盘普通目录 ⇒ 积到 228 GiB。§62 是「不许绕过」
# 的那一半：`scripts/tree-lease.sh` 提供 owner 真源（take/release/gc），本门把绕过它的人点名。
#
# 判据（全部只读；首版三条都是 WARN —— 存量 worktree/树会让 FAIL 恒红，先点名、后收紧）：
#   ① `/tmp` 下 mtime 晚于本门上线日（2026-12-08）且是 git 树的目录 ⇒ WARN 并点名（兼容期不 FAIL）。
#   ② lease 过期未回收（委托 `tree-lease.sh gc` 的 dry-run，读 `DRY <id>` 行）⇒ WARN 并点名。
#      额外租约根（`TREE_GATE_EXTRA_ROOTS` / `TREE_LEASE_EXTRA_ROOTS`，默认 `/dev/shm/elden`）
#      用 `tree-lease gc --path <根>` 一并扫；白名单随之补 `<根>/active/`。
#   ③ 已登记但不在 `~/elden-cache/trees/active/` 也不在白名单的 git worktree（五个 base 仓逐个
#      `worktree list`；只看一个 base 会漏 4 个，见报告 §1.4）⇒ WARN 并点名数量。
#   X 反作弊：`--selftest` 用临时夹具造四类坏件各 1 条（新树 / 过期 lease / 外在 worktree /
#      额外根里的过期 lease）并断言检测函数能抓到；干净夹具必须不被误报。先反作弊、再真值。
# 分档：只读 + 5 次 `git worktree list` + 一次 /tmp 一级目录 find（实测 <0.5 s）⇒ 进 fast 档。
# 兼容期口径：①②③ 都不判 FAIL；`/tmp` 是 tmpfs 时①自然空（树随重启消失），口径同报告 §5.3。
. "$(dirname "$0")/_lib.sh"

TL="$HELPERS/tree-lease.sh"
SINCE_EPOCH="${TREE_GATE_SINCE_EPOCH:-$(date -d '2026-12-08' +%s 2>/dev/null || echo 1796659200)}"
TMP_ROOTS="${TREE_GATE_TMP_ROOTS:-/tmp}"
TREES_ROOT="${TREE_LEASE_ROOT:-$HOME/elden-cache/trees}"
ACTIVE_DIR="$TREES_ROOT/active"
# 额外租约根：租约根随树根的地方（rambuild 的 /dev/shm/elden，LEASE_ROOT=$RAM_ROOT）默认根看不见
# ⇒ 用 tree-lease `--path` 一并扫（TREE_LEASE_EXTRA_ROOTS 同口径）。不存在就空，不算 FAIL。
EXTRA_ROOTS="${TREE_GATE_EXTRA_ROOTS:-${TREE_LEASE_EXTRA_ROOTS:-/dev/shm/elden}}"
EXTRA_ROOTS="$(for _r in $EXTRA_ROOTS; do [ -d "$_r" ] && printf '%s ' "$_r"; done)"
# 五个 base 仓（报告 §1.4 实测清单）+ 可用 TREE_GATE_BASES 覆盖/追加（空格分隔）
BASES="${TREE_GATE_BASES:-$HOME/elden-cache/src/geekidos-linux $HOME/elden-cache/build/replay-20261129/pristine-7.3.6 $ROOT/build/elden-tree $HOME/src/upstream/aalc-pr $HOME/elden-cache/build/phoc-mr-20261128}"
# 白名单前缀（带尾斜杠 ⇒ 前缀匹配不会误吞兄弟目录）
WL="$ACTIVE_DIR/ $TREES_ROOT/pi/ $ROOT/build/"
for _r in $EXTRA_ROOTS; do WL="$WL$_r/active/ "; done

FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
esac

section '62. 内核树地契（/tmp 新树 / 过期 lease / 未登记 worktree；tree-lease 为 owner 真源）'

# ---------------------------------------------------------------- 判据实现（判据本体，selftest 复用）
scan_tmp_trees() { # 读 $TMP_ROOTS / $SINCE_EPOCH ⇒ 每行一棵「上线后新建的 git 树」
	local root d
	for root in $TMP_ROOTS; do
		[ -d "$root" ] || continue
		find "$root" -mindepth 1 -maxdepth 1 -type d -newermt "@$SINCE_EPOCH" 2>/dev/null | sort |
			while IFS= read -r d; do
				[ -e "$d/.git" ] && printf '%s\n' "$d"
			done
	done
}

is_whitelisted() { # $1 = worktree 路径；读 $WL
	local p="$1" w
	for w in $WL; do
		case "$p" in "$w"*) return 0 ;; esac
	done
	return 1
}

scan_worktrees() { # 读 $BASES / $WL ⇒ 每行一个「未登记（不在 active/白名单）」的 worktree 绝对路径
	local base real line p
	for base in $BASES; do
		[ -d "$base" ] || continue
		real="$(cd "$base" && pwd -P)" || continue
		git -C "$real" worktree list --porcelain 2>/dev/null |
			while IFS= read -r line; do
				case "$line" in worktree\ *) p="${line#worktree }" ;; *) continue ;; esac
				[ "$p" = "$real" ] && continue
				is_whitelisted "$p" && continue
				printf '%s\n' "$p"
			done
	done
}

reclaimable_leases() { # 读 $TREES_ROOT / $EXTRA_ROOTS ⇒ 每行一个 `gc` dry-run 判可回收的 lease id
	[ -f "$TL" ] || return 0
	local r
	for r in "$TREES_ROOT" $EXTRA_ROOTS; do
		[ -d "$r/.leases" ] || continue
		if [ "$r" = "$TREES_ROOT" ]; then
			TREE_LEASE_ROOT="$TREES_ROOT" TREE_LEASE_DIR="$TREES_ROOT/.leases" \
				bash "$TL" gc 2>/dev/null | awk '/^DRY /{print $2}'
		else
			TREE_LEASE_ROOT="$TREES_ROOT" TREE_LEASE_DIR="$TREES_ROOT/.leases" \
				bash "$TL" gc --path "$r" 2>/dev/null | awk '/^DRY /{print $2}'
		fi
	done
}

print_names() { # $1 = 多行路径；$2 = 上限；打印「a、b…（共 N 个）」
	local out="$1" cap="${2:-5}" n shown
	n="$(printf '%s\n' "$out" | grep -c . || true)"
	shown="$(printf '%s\n' "$out" | grep . | head -"$cap" | paste -sd '、' -)"
	if [ "$n" -gt "$cap" ]; then
		printf '%s…（共 %s 个）' "$shown" "$n"
	else
		printf '%s' "$shown"
	fi
}

# ---------------------------------------------------------------- 反作弊（先跑）
run_selftest() { # 临时夹具：三类坏件各 1 条必须被抓；干净夹具不得误报
	# pre-commit hook 注入的 GIT_INDEX_FILE/GIT_DIR 会让夹具仓与 worktree 建不出来（2026-12-08 实测）
	unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
	      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH
	local tmpd fails=0 out n base
	tmpd="$(mktemp -d "${TMPDIR:-/tmp}/doctor62.XXXXXX")" || return 1
	# shellcheck disable=SC2064
	trap "rm -rf '$tmpd'" EXIT
	st_ok() { printf 'selftest: [ok]   %s\n' "$1"; }
	st_bad() { fails=$((fails + 1)); printf 'selftest: [FAIL] %s\n' "$1"; }

	# (a) /tmp 新树：newtree（mtime 现在）必抓，oldtree（mtime 2020）与无 .git 的 plain 不得误报
	mkdir -p "$tmpd/tmp/newtree/.git" "$tmpd/tmp/oldtree/.git" "$tmpd/tmp/plain"
	touch -d '2020-01-01 00:00:00' "$tmpd/tmp/oldtree"
	out="$(TMP_ROOTS="$tmpd/tmp" scan_tmp_trees)"
	n="$(printf '%s\n' "$out" | grep -c . || true)"
	if [ "$n" = 1 ] && printf '%s\n' "$out" | grep -q '/newtree$'; then
		st_ok "X1 /tmp 新树判据：上线后新建的 git 树抓到 1 棵，旧树/非 git 目录不误报"
	else
		st_bad "X1 /tmp 新树判据失效（抓到 $n 条：$(printf '%s' "$out" | tr '\n' ' ')）"
	fi

	# (b) 过期 lease：take 后把时钟拨过 TTL，gc dry-run 必须点名
	base="$tmpd/base.git"
	git init -q --bare "$base" 2>/dev/null || {
		st_bad "X2 夹具：git init 失败"
		return 1
	}
	local tree commit
	tree="$(git -C "$base" hash-object -t tree /dev/null)"
	commit="$(git -C "$base" -c user.email=st@example.com -c user.name=st commit-tree "$tree" -m init)"
	git -C "$base" update-ref HEAD "$commit"
	TREE_LEASE_ROOT="$tmpd/trees" TREE_LEASE_DIR="$tmpd/trees/.leases" TREE_LEASE_NOW=1000 \
		bash "$TL" take "doctor62:selftest" exp --base "$base" --ttl 10 >/dev/null 2>&1
	out="$(TREES_ROOT="$tmpd/trees" reclaimable_leases)"
	if [ "$(printf '%s\n' "$out" | grep -c . || true)" = 1 ] && printf '%s\n' "$out" | grep -qx exp; then
		st_ok "X2 过期 lease 判据：gc dry-run 点名 exp（tree-lease 为同一真源）"
	else
		st_bad "X2 过期 lease 判据失效（输出：$(printf '%s' "$out" | tr '\n' ' ')）"
	fi

	# (c) 未登记 worktree：base 外挂 outtree 必抓；active/ 内的 registered 必须跳过
	local base2="$tmpd/base2"
	git init -q "$base2" 2>/dev/null || {
		st_bad "X3 夹具：git init 失败"
		return 1
	}
	git -C "$base2" -c user.email=st@example.com -c user.name=st commit --allow-empty -m init >/dev/null 2>&1
	mkdir -p "$tmpd/trees/active"
	git -C "$base2" worktree add --detach "$tmpd/outtree" HEAD >/dev/null 2>&1
	git -C "$base2" worktree add --detach "$tmpd/trees/active/registered" HEAD >/dev/null 2>&1
	out="$(BASES="$base2" WL="$tmpd/trees/active/ $tmpd/trees/pi/" scan_worktrees)"
	n="$(printf '%s\n' "$out" | grep -c . || true)"
	if [ "$n" = 1 ] && printf '%s\n' "$out" | grep -q '/outtree$'; then
		st_ok "X3 未登记 worktree 判据：base 外的 outtree 抓到 1 条，active/ 内的 registered 不误报"
	else
		st_bad "X3 未登记 worktree 判据失效（抓到 $n 条：$(printf '%s' "$out" | tr '\n' ' ')）"
	fi

	# (d) 额外租约根：根 2 的过期租约必须被 EXTRA_ROOTS 扫到（rambuild 的 /dev/shm 那类根）
	local root2="$tmpd/trees2"
	mkdir -p "$root2/.leases" "$root2/active"
	TREE_LEASE_ROOT="$root2" TREE_LEASE_DIR="$root2/.leases" TREE_LEASE_NOW=2000 \
		bash "$TL" take "doctor62:selftest" exp2 --base "$base" --ttl 10 >/dev/null 2>&1
	out="$(TREES_ROOT="$tmpd/trees" EXTRA_ROOTS="$root2" reclaimable_leases)"
	if printf '%s\n' "$out" | grep -qx exp2; then
		st_ok "X4 额外根判据：EXTRA_ROOTS 里的过期 lease 被 gc dry-run 点名（--path 接线）"
	else
		st_bad "X4 额外根判据失效（输出：$(printf '%s' "$out" | tr '\n' ' ')）"
	fi

	printf 'selftest: %s/%s 通过（4 类坏件各 1 条 + 2 条干净对照不误报）\n' "$((4 - fails))" 4
	return "$fails"
}

if [ "$SELFTEST_ONLY" = 1 ]; then
	run_selftest
	exit $?
fi

# ---------------------------------------------------------------- 真值（反作弊先跑，再判现状）
if run_selftest >/dev/null 2>&1; then
	ok "反作弊 selftest 通过（/tmp 新树 / 过期 lease / 未登记 worktree 各 1 条被抓）"
else
	bad "本门 selftest 失败（判据可能空转；§62 的 WARN 不可信）"
fi

# ① /tmp 新树（兼容期只 WARN，点名）
_tmp_new="$(scan_tmp_trees)"
if [ -n "$_tmp_new" ]; then
	warnf "① /tmp 下上线后新建的 git 树：$(print_names "$_tmp_new" 5) ⇒ 应 tree-lease take 到 $ACTIVE_DIR/"
else
	ok "① /tmp 下无上线后新建的 git 树（2026-12-08 起）"
fi

# ② 过期 lease
_rec="$(reclaimable_leases)"
if [ -n "$_rec" ]; then
	warnf "② 过期未回收的 lease：$(print_names "$_rec" 8) ⇒ 跑 scripts/tree-lease.sh gc 复核后 --apply（额外根加 --path <根>）"
else
	ok "② 无过期/可回收的 lease"
fi

# ③ 未登记 worktree（只 WARN：存量就让 FAIL 恒红；点名数量）
_wt="$(scan_worktrees | sort -u)"
if [ -n "$_wt" ]; then
	warnf "③ 未登记 worktree：$(printf '%s\n' "$_wt" | grep -c . || true) 条不在 $ACTIVE_DIR/ 且不在白名单（$(print_names "$_wt" 4)）"
else
	ok "③ 五个 base 仓的 worktree 全在 active/ 或白名单"
fi

printf '\n== 62 汇总: FAIL=%d WARN（本门三条判据首版均为 WARN 级）==\n' "$FAILS"
exit 0
