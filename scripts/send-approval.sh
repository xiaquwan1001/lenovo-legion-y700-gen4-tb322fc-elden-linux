#!/usr/bin/env bash
# send-approval.sh —— 发信前「用户显式二次核对」的申请/批准台账（2026-12-01 用户要求）。
#
# 为什么存在（2026-12-01 用户改口径）：
#   此前对外发信是「默认允许、发完报备」；用户现改为**发之前显式通知他核对**。
#   与此同时要能回答「这封信是谁批准的、批的是哪一版内容」⇒ 本脚本把两件事变成可查台账：
#     ① `--request` 生成待发摘要（`out/mail-<UTC日期>/APPROVAL-REQUEST.md`）并把该系列的
#        **内容指纹**记进 `versions/send-approvals.tsv`（状态 pending）；
#     ② `--approve` 只把 pending 行改成 approved，且**指纹必须与当前投出件一致**——
#        内容一变（改了投出件 / 换了版本）就拒绝，逼着重新 `--request` 让用户再看一版；
#     ③ `patches/upstream/SEND-TEMPLATE.sh` 在 preflight 之后加第二道硬门，
#        查 `--status`：未批准 / 内容已变 ⇒ 拒发。
#
# 判据（三态退出码）：
#   0 = approved 且当前指纹 = 台账指纹（可发）；
#   1 = 未批准（no-approval / pending）或内容已变（stale / pending 内容已变）⇒ 拒发；
#   2 = 用法/环境错误。
#
# 内容指纹 = 所有投出件各自 sha256，按升序排列后再取一次 sha256。
#   投出件集合 = `--send-sh` 里能静态解析的 `send <glob>` 行（相对 SEND.sh 目录展开）；
#   解析不到（例如 SEND.sh 用 mapfile 数组、或没给 --send-sh）⇒ 用系列目录下 `*.patch`（按名排序）。
#   集合本身也记进台账 artifacts 列，`--status` 按同一集合复算指纹（文件缺失也算 stale）。
#
# 用法:
#   scripts/send-approval.sh --request --series <dir> [--send-sh <path>]
#   scripts/send-approval.sh --approve --series <dir> --by <user> [--note "..."]
#   scripts/send-approval.sh --status  --series <dir>
#   scripts/send-approval.sh --selftest
#
# 台账 = versions/send-approvals.tsv（每系列一行；pending → approved）
#   列: series  status  fingerprint  by  approved_utc  requested_utc  request_doc  note  artifacts
#
# 本脚本不发送、不联网、不 commit；只写台账 / 申请单。
set -uo pipefail

REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "not in a git repo" >&2; exit 2; }
LEDGER="$REPO/versions/send-approvals.tsv"
SELF=$(readlink -f "$0")

MODE=""; SERIES_ARG=""; SEND_SH=""; BY=""; NOTE=""
usage() { sed -n '2,/^set -uo pipefail/p' "$0" | sed '$d'; exit 2; }

while [ $# -gt 0 ]; do
	case "$1" in
	--request|--approve|--status|--selftest)
		[ -z "$MODE" ] || { echo "只接受一个动作（已给 --${MODE}）" >&2; exit 2; }
		MODE=${1#--}; shift ;;
	--series) SERIES_ARG="${2:?--series 需要目录}"; shift 2 ;;
	--send-sh) SEND_SH="${2:?--send-sh 需要路径}"; shift 2 ;;
	--by) BY="${2:?--by 需要用户名}"; shift 2 ;;
	--note) NOTE="${2:?--note 需要文本}"; shift 2 ;;
	-h|--help) usage ;;
	*) echo "unknown arg: $1" >&2; usage ;;
	esac
done
[ -n "$MODE" ] || usage
[ "$MODE" = selftest ] || [ -n "$SERIES_ARG" ] || { echo "缺 --series" >&2; usage; }

die() { echo "❌ $*" >&2; exit 2; }

# ---------- 系列 / 投出件 / 指纹 ----------
SERIES_DIR=""; NAME=""
resolve_series() {
	if [ -d "$SERIES_ARG" ]; then SERIES_DIR=$(cd "$SERIES_ARG" && pwd)
	elif [ -d "$REPO/$SERIES_ARG" ]; then SERIES_DIR=$(cd "$REPO/$SERIES_ARG" && pwd)
	else die "series 目录不存在：$SERIES_ARG"; fi
	NAME=$(basename "$SERIES_DIR")
}

relpath() {
	case "$1" in
	"$REPO"/*) printf '%s\n' "${1#"$REPO"/}" ;;
	*) printf '%s\n' "$1" ;;
	esac
}

# stdout: 一行一个投出件（仓库相对路径，文件系统顺序按传入顺序）
collect_artifacts() {
	local send_sh=$1
	local -a found=()
	if [ -n "$send_sh" ]; then
		[ -f "$send_sh" ] || die "--send-sh 不存在：$send_sh"
		local sd; sd=$(cd "$(dirname "$send_sh")" && pwd) || die "无法进入 $(dirname "$send_sh")"
		local spec
		while IFS= read -r spec; do
			# 只解析字面量 glob；变量/命令替换形态（"$p"、mapfile 数组）交给下面的兜底
			case "$spec" in *'$'*|*'`'*) continue ;; esac
			while IFS= read -r f; do
				[ -n "$f" ] && found+=("$(relpath "$sd/$f")")
			done < <( cd "$sd" && for g in $spec; do [ -f "$g" ] && printf '%s\n' "$g"; done )
		done < <(sed -n 's/^[[:space:]]*send[[:space:]][[:space:]]*\([^[:space:]\\]*\).*/\1/p' "$send_sh")
	fi
	if [ ${#found[@]} -eq 0 ]; then
		while IFS= read -r f; do [ -n "$f" ] && found+=("$(relpath "$f")"); done \
			< <(ls "$SERIES_DIR"/*.patch 2>/dev/null | sort)
	fi
	[ ${#found[@]} -gt 0 ] || return 1
	printf '%s\n' "${found[@]}" | awk '!seen[$0]++'
}

# stdin: 一行一个路径（仓库相对或绝对）；stdout: 内容指纹
fp_of_paths() {
	local p abs
	local -a digs=()
	while IFS= read -r p; do
		[ -n "$p" ] || continue
		abs=$p; case "$abs" in /*) ;; *) abs="$REPO/$abs" ;; esac
		[ -f "$abs" ] || return 1
		digs+=("$(sha256sum -- "$abs" | awk '{print $1}')")
	done
	[ ${#digs[@]} -gt 0 ] || return 1
	printf '%s\n' "${digs[@]}" | sort | sha256sum | awk '{print $1}'
}

subject_of() {
	awk '
		/^Subject: / { sub(/^Subject: /, ""); s = $0; f = 1; next }
		f && /^[ \t]/ { sub(/^[ \t]+/, " "); s = s $0; next }
		f { exit }
		END { if (f) print s }
	' "$1"
}

body_of() { # 前 8 行 commit message（header 后的正文，遇到 --- tearline 停）
	awk '
		/^Subject: / { inse = 1; next }
		inse && /^[ \t]/ { next }
		inse && /^$/ { inbody = 1; next }
		inbody && /^---$/ { exit }
		inbody { if (n < 8) { print; n++ } else exit }
	' "$1"
}

# ---------- 台账 ----------
ensure_ledger() {
	mkdir -p "$(dirname "$LEDGER")"
	[ -f "$LEDGER" ] || cat > "$LEDGER" <<'EOF'
# 发信前用户二次核对台账 —— scripts/send-approval.sh 的唯一真源；SEND 模板强制要求 approved 行 + 指纹一致。
# 列（TAB 分隔）：series  status(pending|approved)  fingerprint  by  approved_utc  requested_utc  request_doc  note  artifacts
# fingerprint = 投出件 sha256 升序后再 sha256；artifacts = 逗号分隔的仓库相对路径。
# 判据：approved 且当前指纹 = 行内指纹 ⇒ 可发（send-approval.sh --status rc=0）；否则拒发。
# 只由 scripts/send-approval.sh 写；`#` 开头为注释，空行忽略。
EOF
}

row_of() { # $1=series；stdout=整行（无匹配则空）
	[ -f "$LEDGER" ] || return 0
	awk -F'\t' -v s="$1" '$0 !~ /^#/ && NF >= 2 && $1 == s { print; exit }' "$LEDGER"
}

field_of() { printf '%s\n' "$1" | awk -F'\t' -v n="$2" '{print $n}'; }

set_row() { # 9 个字段；同系列旧行被替换
	local tmp; tmp=$(mktemp) || die "mktemp 失败"
	ensure_ledger
	awk -F'\t' -v s="$1" 'BEGIN { OFS = "\t" } /^#/ || NF == 0 { print; next } $1 == s { next } { print }' \
		"$LEDGER" > "$tmp"
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" "$9" >> "$tmp"
	mv "$tmp" "$LEDGER"
}

now_utc() { date -u +%Y%m%dT%H%M%SZ; }

sanitize() { printf '%s' "$1" | tr '\t\n' '  '; }

# ---------- 收件人 ----------
# To = SEND.sh 里 TO= 赋值 / --to= / --to "..." 行上的地址；其余地址（除 From）= Cc 候选。
recipients_summary() { # $1=send_sh；stdout: "TO_COUNT|CC_COUNT|TO_LIST|CC_LIST"
	local send_sh=$1
	export LC_ALL=C
	local from to_lines all
	from=$(sed -n 's/^[[:space:]]*FROM=.*<\([^>]*\)>.*/\1/p' "$send_sh" 2>/dev/null | head -1)
	local nc; nc=$(grep -v '^[[:space:]]*#' "$send_sh" 2>/dev/null)
	# To：TO= 赋值 / --to= 声明，以及 `send <patch>` 块的第 1 个含地址的续行（out/mail-* 体例）
	to_lines=$(printf '%s\n' "$nc" | awk '
		/^[ \t]*TO=/ || /--to[= ]/ { print }
		/^[ \t]*send[ \t]/ { st = 1; next }
		st == 1 && /@/ { print; st = 2; next }
		st == 2 && /@/ { st = 0 }
	')
	local re='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
	local to_list cc_list
	all=$(printf '%s\n' "$nc" | grep -oE "$re" | sort -u)
	to_list=$(printf '%s\n' "$to_lines" | grep -oE "$re" | sort -u)
	cc_list=$(printf '%s\n' "$all" | sed '/^$/d' | sort -u \
		| comm -23 - <(printf '%s\n%s\n' "$to_list" "$from" | sed '/^$/d' | sort -u))
	printf '%s|%s|%s|%s\n' \
		"$(printf '%s\n' "$to_list" | sed '/^$/d' | wc -l)" \
		"$(printf '%s\n' "$cc_list" | sed '/^$/d' | wc -l)" \
		"$(printf '%s\n' "$to_list" | sed '/^$/d' | paste -sd, -)" \
		"$(printf '%s\n' "$cc_list" | sed '/^$/d' | paste -sd, -)"
}

list_head() { # $1=逗号分隔；$2=前几个
	printf '%s' "$1" | tr ',' '\n' | sed '/^$/d' | head -n "$2" | paste -sd, - | sed 's/,/, /g'
}

# ---------- 动作 ----------
do_request() {
	local -a artifacts=()
	while IFS= read -r f; do artifacts+=("$f"); done < <(collect_artifacts "$SEND_SH")
	[ ${#artifacts[@]} -gt 0 ] || die "没有可投出件：$SERIES_DIR（既无 *.patch 也解析不出 send 行）"
	local fp
	fp=$(printf '%s\n' "${artifacts[@]}" | fp_of_paths) || die "算指纹失败（有投出件不存在）"

	local D; D=$(date -u +%Y%m%d)
	local outdir="$REPO/out/mail-$D"
	mkdir -p "$outdir"
	local doc="$outdir/APPROVAL-REQUEST.md"
	# 同日已有别的系列的申请单：先改名留档，保住「APPROVAL-REQUEST.md = 最新一份」这条路径约定。
	if [ -f "$doc" ]; then
		local old; old=$(sed -n 's/^series: //p' "$doc" | head -1)
		if [ -n "$old" ] && [ "$old" != "$NAME" ]; then
			mv "$doc" "$outdir/APPROVAL-REQUEST-$old.md"
		fi
	fi

	# preflight receipt（最新一份；路径 + sha256 + 结论行）
	local receipt="" receipt_rel="-" receipt_sha="-" receipt_verdict="未找到（尚未跑 send-preflight）"
	if compgen -G "$REPO/reports/artifacts/send-preflight/$NAME-*.txt" >/dev/null 2>&1; then
		receipt=$(ls -1t "$REPO"/reports/artifacts/send-preflight/"$NAME"-*.txt 2>/dev/null | head -1)
		receipt_rel=$(relpath "$receipt")
		receipt_sha=$(sha256sum -- "$receipt" | awk '{print $1}')
		receipt_verdict=$(sed -n 's/^\(PREFLIGHT_\(OK\|FAIL\)\).*/\1/p' "$receipt" | tail -1)
		[ -n "$receipt_verdict" ] || receipt_verdict="receipt 内无 PREFLIGHT_OK/FAIL 行"
	fi

	local diff_wt diff_st
	diff_wt=$(git -C "$REPO" diff --stat 2>/dev/null | tail -1); [ -n "$diff_wt" ] || diff_wt="-"
	diff_st=$(git -C "$REPO" diff --cached --stat 2>/dev/null | tail -1); [ -n "$diff_st" ] || diff_st="-"

	local to_cnt cc_cnt to_list cc_list
	IFS='|' read -r to_cnt cc_cnt to_list cc_list < <(recipients_summary "${SEND_SH:-/dev/null}")

	local p subj
	{
		printf '# 待用户核对：%s\n\n' "$NAME"
		printf 'series: %s\n' "$NAME"
		printf 'requested_utc: %s\n' "$(now_utc)"
		printf 'series_dir: %s\n' "$(relpath "$SERIES_DIR")"
		printf 'send_sh: %s\n' "${SEND_SH:-（未提供）}"
		printf 'patch_count: %s\n' "${#artifacts[@]}"
		printf 'fingerprint: %s\n\n' "$fp"
		printf '## 投出件（%s 件，各自 sha256）\n\n' "${#artifacts[@]}"
		for p in "${artifacts[@]}"; do
			printf -- '- %s — %s\n' "$p" "$(sha256sum -- "$REPO/$p" 2>/dev/null | awk '{print $1}')"
		done
		printf '\n## 逐枚 Subject\n\n'
		local i=0
		for p in "${artifacts[@]}"; do
			i=$((i + 1))
			subj=$(subject_of "$REPO/$p")
			printf '%s. %s\n' "$i" "${subj:-（无 Subject 行）}"
		done
		printf '\n## 收件人\n\n'
		printf -- '- To（%s）: %s\n' "$to_cnt" "$(list_head "$to_list" 5)"
		printf -- '- Cc（%s）: %s\n' "$cc_cnt" "$(list_head "$cc_list" 5)"
		printf -- '- 地址总数: %s（To + Cc 去重后）\n' "$((to_cnt + cc_cnt))"
		printf '\n## send-preflight receipt\n\n'
		printf -- '- 路径: %s\n' "$receipt_rel"
		printf -- '- sha256: %s\n' "$receipt_sha"
		printf -- '- 结论行: %s\n' "$receipt_verdict"
		printf '\n## git diff --stat 汇总\n\n'
		printf -- '- 工作区: %s\n' "$diff_wt"
		printf -- '- 暂存区: %s\n' "$diff_st"
		printf '\n## 每枚 commit message 前 8 行\n'
		for p in "${artifacts[@]}"; do
			printf '\n### %s\n\n' "$p"
			body_of "$REPO/$p" | sed 's/^/    /'
		done
		printf '\n## 批准方式\n\n'
		printf '    scripts/send-approval.sh --approve --series %s --by <用户名> [--note "..."]\n' "$(relpath "$SERIES_DIR")"
		printf '\n内容指纹变了（改过投出件 / 换版本）⇒ 必须重新 --request，让用户再看一版。\n'
	} > "$doc"

	set_row "$NAME" pending "$fp" "-" "-" "$(now_utc)" "$(relpath "$doc")" "$(sanitize "$NOTE")" \
		"$(printf '%s\n' "${artifacts[@]}" | paste -sd, -)"

	echo "════════════════════════════════════════════════════════════════"
	echo "⚠  待用户核对：$NAME（${#artifacts[@]} 枚）——未获批准，真发必被拒"
	echo "════════════════════════════════════════════════════════════════"
	echo "  申请单      : $(relpath "$doc")"
	echo "  内容指纹    : $fp"
	echo "  preflight   : $receipt_rel（$receipt_verdict）"
	echo "  收件人      : To $to_cnt / Cc $cc_cnt"
	echo "  逐枚 Subject:"
	local j=0 p2
	for p2 in "${artifacts[@]}"; do
		j=$((j + 1))
		echo "    $j) $(subject_of "$REPO/$p2")"
	done
	echo
	echo "  👉 请用户核对上面这份申请单；批准：scripts/send-approval.sh --approve --series $(relpath "$SERIES_DIR") --by <用户名>"
	echo "════════════════════════════════════════════════════════════════"
	exit 0
}

do_approve() {
	[ -n "$BY" ] || die "--approve 需要 --by <用户名>（= 谁批的）"
	local row; row=$(row_of "$NAME")
	[ -n "$row" ] || { echo "❌ 没有该系列的申请记录：$NAME ⇒ 先 --request 并把申请单给用户看" >&2; exit 1; }
	local st fp by at rq doc note arts
	st=$(field_of "$row" 2); fp=$(field_of "$row" 3); by=$(field_of "$row" 4)
	at=$(field_of "$row" 5); rq=$(field_of "$row" 6); doc=$(field_of "$row" 7)
	note=$(field_of "$row" 8); arts=$(field_of "$row" 9)
	if [ "$st" != pending ]; then
		echo "❌ 该系列状态是 $st（不是 pending）⇒ 不再改；要批新一版请先 --request" >&2
		exit 1
	fi
	local cur
	cur=$(printf '%s\n' "$arts" | tr ',' '\n' | fp_of_paths) \
		|| { echo "❌ 投出件缺失，无法复算指纹 ⇒ 重新 --request" >&2; exit 1; }
	if [ "$cur" != "$fp" ]; then
		echo "❌ 内容已变：申请时的指纹 $fp，当前 $cur" >&2
		echo "   ⇒ 拒绝批准（批的必须是用户看过的那一版）；重新 --request 生成新申请单。" >&2
		exit 1
	fi
	[ -z "$NOTE" ] || note=$(sanitize "$NOTE")
	set_row "$NAME" approved "$fp" "$BY" "$(now_utc)" "$rq" "$doc" "$note" "$arts"
	echo "✓ 已批准：$NAME（by $BY）"
	echo "  fingerprint: $fp（与申请时一致）"
	echo "  申请单     : $doc"
	exit 0
}

do_status() {
	local cur="-" st="no-approval" rc=1 by="-" at="-" rq="-" doc="-" note="-" arts="-"
	local row; row=$(row_of "$NAME")
	if [ -n "$row" ]; then
		st=$(field_of "$row" 2); fp=$(field_of "$row" 3); by=$(field_of "$row" 4)
		at=$(field_of "$row" 5); rq=$(field_of "$row" 6); doc=$(field_of "$row" 7)
		note=$(field_of "$row" 8); arts=$(field_of "$row" 9)
		cur=$(printf '%s\n' "$arts" | tr ',' '\n' | fp_of_paths 2>/dev/null) || cur="（投出件缺失）"
		if [ "$st" = approved ] && [ "$cur" = "$fp" ]; then
			st="approved"; rc=0
		elif [ "$st" = approved ]; then
			st="stale（批准后内容已变 ⇒ 拒发，重新 --request）"; rc=1
		elif [ "$cur" = "$fp" ]; then
			st="pending（待用户核对 ⇒ 拒发）"; rc=1
		else
			st="pending（内容已变，需重新 --request）"; rc=1
		fi
	fi
	printf 'series: %s\n' "$NAME"
	printf 'status: %s\n' "$st"
	printf 'fingerprint: %s\n' "${fp:-"-"}"
	printf 'current: %s\n' "$cur"
	printf 'by: %s\n' "$by"
	printf 'approved_utc: %s\n' "$at"
	printf 'requested_utc: %s\n' "$rq"
	printf 'request_doc: %s\n' "$doc"
	printf 'artifacts: %s\n' "$arts"
	[ "$note" = "-" ] || printf 'note: %s\n' "$note"
	exit "$rc"
}

# ---------- 自检 ----------
do_selftest() {
	local pass=0 fail=0 t rc out
	st_fixture() {
		local d; d=$(mktemp -d /tmp/send-approval-selftest.XXXXXX)
		git init -q "$d"
		mkdir -p "$d/patches/upstream/demo" "$d/out" "$d/reports/artifacts/send-preflight"
		cat > "$d/patches/upstream/demo/0001-demo.patch" <<'PATCH'
From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
Subject: [PATCH 1/1] demo: add a demo thing

Demo commit message line one.
Demo commit message line two.

---
diff --git a/demo b/demo
PATCH
		printf '%s\n' "$d"
	}
	note() { if [ "$1" = ok ]; then pass=$((pass + 1)); echo "selftest ok: $2"; else fail=$((fail + 1)); echo "selftest FAIL: $2"; fi; }

	# 例1：未 request 就 approve ⇒ rc=1
	t=$(st_fixture)
	out=$(cd "$t" && bash "$SELF" --approve --series patches/upstream/demo --by tester 2>&1); rc=$?
	if [ "$rc" -eq 1 ]; then note ok "1/4 未 request 就 approve ⇒ rc=1"; else note bad "1/4 期望 rc=1，得 $rc"; fi
	rm -rf "$t"

	# 例2：request 后内容改变再 approve ⇒ rc=1，且提示重新 request
	t=$(st_fixture)
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1) \
		|| note bad "2/4 request 前置失败"
	printf 'tweak\n' >> "$t/patches/upstream/demo/0001-demo.patch"
	out=$(cd "$t" && bash "$SELF" --approve --series patches/upstream/demo --by tester 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '内容已变'; then
		note ok "2/4 request 后内容改变再 approve ⇒ rc=1（内容已变）"
	else note bad "2/4 期望 rc=1 + 内容已变，得 rc=$rc"; fi
	rm -rf "$t"

	# 例3+4：正常 request→approve（rc=0）→ 再改内容 ⇒ status 报 stale（rc=1）
	t=$(st_fixture)
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1) \
		|| note bad "3/4 request 前置失败"
	(cd "$t" && bash "$SELF" --approve --series patches/upstream/demo --by tester >/dev/null 2>&1); rc=$?
	if [ "$rc" -eq 0 ]; then note ok "3/4 正常 request→approve ⇒ rc=0"; else note bad "3/4 期望 rc=0，得 $rc"; fi
	out=$(cd "$t" && bash "$SELF" --status --series patches/upstream/demo 2>&1); rc=$?
	if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^status: approved'; then
		note ok "3b/4 approve 后 --status ⇒ approved + rc=0"
	else note bad "3b/4 期望 status approved/rc=0，得 rc=$rc"; fi
	printf 'tweak again\n' >> "$t/patches/upstream/demo/0001-demo.patch"
	out=$(cd "$t" && bash "$SELF" --status --series patches/upstream/demo 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '^status: stale'; then
		note ok "4/4 approve 后内容再变 ⇒ --status 报 stale（rc=1）"
	else note bad "4/4 期望 status stale/rc=1，得 rc=$rc"; fi
	rm -rf "$t"

	echo "selftest: pass=$pass fail=$fail"
	[ "$fail" -eq 0 ] || exit 1
	exit 0
}

[ "$MODE" = selftest ] && do_selftest

resolve_series
case "$MODE" in
request) do_request ;;
approve) do_approve ;;
status) do_status ;;
*) usage ;;
esac
