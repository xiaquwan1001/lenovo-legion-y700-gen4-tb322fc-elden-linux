#!/usr/bin/env bash
# send-approval.sh —— 发信前「用户显式二次核对」的申请/批准台账（2026-12-01 用户要求）。
#
# 为什么存在（2026-12-01 用户改口径）：
#   此前对外发信是「默认允许、发完报备」；用户现改为**发之前显式通知他核对**。
#   与此同时要能回答「这封信是谁批准的、批的是哪一版内容」⇒ 本脚本把两件事变成可查台账：
#     ① `--request` 生成待发摘要（`device/out/mail-<UTC日期>/APPROVAL-REQUEST-<名>-<指纹>.md`）并把该系列的
#        **内容指纹**记进 `versions/send-approvals.tsv`（状态 pending）；
#     ② `--approve` 只把 pending 行改成 approved，且**指纹必须与当前投出件一致**——
#        内容一变（改了投出件 / 换了版本）就拒绝，逼着重新 `--request` 让用户再看一版；
#     ③ send/gate.sh 和 mail-schedule-run.sh 在投递前
#        查 `--status`：未批准 / 内容已变 ⇒ 拒发。
#
# 判据（三态退出码）：
#   0 = approved 且当前指纹 = 台账指纹（仅代表审批匹配，不是投递许可的全部条件）；
#   1 = 未批准（no-approval / pending）或内容已变（stale / pending 内容已变）⇒ 拒发；
#   2 = 用法/环境错误。
#
# 内容指纹（2026-12-12 起）= sha256( sorted(sha256(每个投出件)) + sha256(<系列目录>/SEND.conf) )
#   ⇒ 改收件面（CC/TO）、改件、换件集合都会 stale；无 SEND.conf 的旧系列退化为
#   sha256(sorted(sha256(件)))（与旧口径逐位相同）。
#   投出件集合 = SEND.conf 的 PATCH_GLOB（若给）；否则 `--send-sh` 里能静态解析的 `send <glob>` 行
#   （相对 SEND.sh 目录展开）；否则系列目录下 `*.patch`（根目录为空才回退 `series/*.patch`，按名排序）。
#   集合本身记进台账 artifacts 列，`--status` 按同一集合 + 同一 SEND.conf 复算指纹（文件缺失也算 stale）。
#
# 用法:
#   scripts/send-approval.sh --request --series <dir> [--send-sh <path>]
#   scripts/send-approval.sh --approve --series <dir> --by <user> [--note "..."]
#   reply.txt 批准另须 --confirmed-fingerprint <展示版完整指纹> --note <确认来源>；不是 DCO 或审阅人声明。
#   scripts/send-approval.sh --status  --series <dir>
#   scripts/send-approval.sh --fingerprint --series <dir>   # 只打印当前内容指纹（gate 复用同一实现）
#   scripts/send-approval.sh --selftest | --self-test（两者等价；纯本地夹具，不联网不发信）
#
# 环境：SEND_APPROVAL_LEDGER=<path> 换台账路径（自测/隔离开）；SEND_LOG_LEDGER=<path> 换频率台账。
#
#   --request 里两处口径（2026-12-04 修，见 archive/20261219-reports-old/send-approval-fixes-20261204.md）：
#     · preflight receipt 选「同系列最新一份 PREFLIGHT_OK」，不取 mtime 最新 —— 阴/阳性对照常在
#       同一分钟成对生成，mtime 最新那份可能是故意造的 FAIL 对照；有比绿更新的一份 FAIL 时，
#       两份都写进申请单并打一行「更新的一份是 FAIL（可能是阴性对照），请人工确认」。
#     · 未给 --send-sh 时自动探测 `<系列目录>/SEND.sh`；解析出 To+Cc=0（占位件 exit 99 之类）
#       就用内核树的 scripts/get_maintainer.pl 现算「拟收件人（非权威）」写进申请单。
#
# 台账 = versions/send-approvals.tsv（每系列一行；pending → approved）
#   列: series  status  fingerprint  by  approved_utc  requested_utc  request_doc  note  artifacts
#
# 本脚本不发送、不联网、不 commit；只写台账 / 申请单。
set -uo pipefail

REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "not in a git repo" >&2; exit 2; }
LEDGER="${SEND_APPROVAL_LEDGER:-$REPO/kernel/upstream/versions/send-approvals.tsv}"
SELF=$(readlink -f "$0")
SELF_RATE="$(dirname "$SELF")/rate.py"

# SEND.conf 派生的系列规格（resolve_series 里填；空 = 该系列没有 SEND.conf，走旧 SEND.sh 口径）
CONF="" CONF_SHA="" CONF_TO="" CONF_CC="" CONF_FROM="" CONF_PATCH_GLOB="" FAMILY_NAME=""

CONFIRMED_FP=""; MODE=""; SERIES_ARG=""; SEND_SH=""; BY=""; NOTE=""; OVERRIDE_REASON=""
usage() { sed -n '2,/^set -uo pipefail/p' "$0" | sed '$d'; exit 2; }

while [ $# -gt 0 ]; do
	case "$1" in
	--request|--approve|--status|--fingerprint|--selftest|--self-test)
		[ -z "$MODE" ] || { echo "只接受一个动作（已给 --${MODE}）" >&2; exit 2; }
		MODE=${1#--}; [ "$MODE" = self-test ] && MODE=selftest; shift ;;
	--series) SERIES_ARG="${2:?--series 需要目录}"; shift 2 ;;
	--send-sh) SEND_SH="${2:?--send-sh 需要路径}"; shift 2 ;;
	--confirmed-fingerprint) CONFIRMED_FP="${2:?缺展示版指纹}"; shift 2 ;;
	--by) BY="${2:?--by 需要用户名}"; shift 2 ;;
	--note) NOTE="${2:?--note 需要文本}"; shift 2 ;;
	--override-reason) OVERRIDE_REASON="${2:?--override-reason 需要理由}"; shift 2 ;;
	--override-reason=*) OVERRIDE_REASON="${1#*=}"; shift ;;
	-h|--help) usage ;;
	*) echo "unknown arg: $1" >&2; usage ;;
	esac
done
[ -n "$MODE" ] || usage
[ -z "$CONFIRMED_FP" ] || [ "$MODE" = approve ] || usage
[ "$MODE" = selftest ] || [ -n "$SERIES_ARG" ] || { echo "缺 --series" >&2; usage; }

die() { echo "❌ $*" >&2; exit 2; }

# ---------- 频率门（2026-12-05 事故后加；2026-12-10 加节奏层）----------
# 判据 = scripts/send/rate.py（旧名 scripts/send-rate.py = deprecated wrapper）：① 每人域 / 每邮件列表 / 每系列族 每天 ≤1 次投递；
# ② 节奏层（Marco 口径）：同一目标子系统列表 7 天 ≤2 次、同系列族两版间隔 ≥2 天（广播列表不计）；
# ③ 答复（mail-*/reply-*）不占上述额度。
# 系列在 request / approve 查频率。普通回信在展示前和发送前查，登记用户决定不占配额。
# 未拿 SEND.sh 或本仓缺脚本时**不假绿**：只 warn，不判红（口径与 preflight G6 一致）。
RATE_WHY=""
rate_gate() {
	RATE_WHY=""
	local rate="$SELF_RATE" sh="${SEND_SH:-}" out rc
	[ -f "$rate" ] || { echo "  [warn] 缺 scripts/send/rate.py ⇒ 频率门未判（先修工具）"; return 0; }
	if [ -n "$CONF" ]; then
		# SEND.conf 系列：收件面与族名都来自 conf（SEND.sh 只剩 shim，解析不出地址）。
		[ -n "$CONF_TO$CONF_CC" ] || { echo "  [warn] SEND.conf 未写 TO/CC ⇒ 频率门未判定，人工复核"; return 0; }
		out=$(timeout -k 5 120 python3 "$rate" --check --to "$CONF_TO" --cc "$CONF_CC" \
			--series "$FAMILY_NAME" ${SEND_LOG_LEDGER:+--ledger "$SEND_LOG_LEDGER"} \
			${OVERRIDE_REASON:+--override-reason "$OVERRIDE_REASON"} 2>&1); rc=$?
		printf '%s\n' "$out" | sed 's/^/  /'
		if [ "$CONF_PATCH_GLOB" = reply.txt ]; then
			case $rc in
			0) return 0 ;;
			1) RATE_WHY="回信同一地址当日已达 3 封"; return 1 ;;
			*) die "回信频率门异常 rc=$rc" ;;
			esac
		fi
		case $rc in
		0) echo "  ✓ 频率/节奏门：今日无同域/同列表/同族重复（SEND.conf 收件面），节奏层未满（可发）" ;;
		1) RATE_WHY="当日已给同一域/列表/系列族发过，或节奏层已满（目标列表 7 天 ≤2、同族间隔 ≥2 天）";;
		*) echo "  [warn] 频率门 rc=$rc（用法/环境）⇒ 未判定，人工复核" ;;
		esac
		return "$((rc == 1))"
	fi
	[ -n "$sh" ] && [ -f "$sh" ] || sh="$SERIES_DIR/SEND.sh"
	[ -f "$sh" ] || { echo "  [warn] 无 SEND.sh 且无 SEND.conf ⇒ 频率门未判（手工发送务必自跑 scripts/send/rate.py --check）"; return 0; }
	out=$(timeout -k 5 120 python3 "$rate" --check --from-send-sh "$sh" \
		${OVERRIDE_REASON:+--override-reason "$OVERRIDE_REASON"} 2>&1); rc=$?
	printf '%s\n' "$out" | sed 's/^/  /'
	case $rc in
	0) echo "  ✓ 频率/节奏门：今日无同域/同列表/同族重复，且节奉层（列表 7 天 ≤2、同族间隔 ≥2 天）未满（可发）" ;;
	1) RATE_WHY="当日已给同一域/列表/系列族发过，或节奉层已满（目标列表 7 天 ≤2、同族间隔 ≥2 天）";;
	*) echo "  [warn] 频率门 rc=$rc（用法/环境）⇒ 未判定，人工复核" ;;
	esac
	return "$((rc == 1))"
}

# ---------- 系列 / 投出件 / 指纹 ----------
SERIES_DIR=""; NAME=""
resolve_series() {
	if [ -d "$SERIES_ARG" ]; then SERIES_DIR=$(cd "$SERIES_ARG" && pwd)
	elif [ -d "$REPO/$SERIES_ARG" ]; then SERIES_DIR=$(cd "$REPO/$SERIES_ARG" && pwd)
	else die "series 目录不存在：$SERIES_ARG"; fi
	NAME=$(basename "$SERIES_DIR")
	FAMILY_NAME=$NAME
	# SEND.conf（2026-12-12 起系列规格的唯一处）：可选 SERIES_NAME/TO/CC/FROM/PATCH_GLOB。
	if [ -f "$SERIES_DIR/SEND.conf" ]; then
		CONF=$SERIES_DIR/SEND.conf
		CONF_SHA=$(sha256sum -- "$CONF" | awk '{print $1}')
		if [[ $NAME == reply-* ]]; then
			local spec
			spec=$(python3 "$(dirname "$SELF")/../mail-draft-check.py" --reply-name "$NAME" \
				--print-reply-spec "$SERIES_DIR/reply.txt") || die "回信或 SEND.conf 不合规格"
			CONF_TO=${spec%%$'\n'*} CONF_CC="" CONF_FROM=""
			if [[ $spec == *$'\n'* ]]; then CONF_CC=${spec#*$'\n'}; fi
			CONF_PATCH_GLOB=reply.txt
			return 0
		fi
		local cname cto ccc cfrom cglob
		{ IFS= read -r cname; IFS= read -r cto; IFS= read -r ccc; IFS= read -r cfrom; IFS= read -r cglob; } \
			< <(bash -c 'set +eu; . "$1" >/dev/null 2>&1; printf "%s\n%s\n%s\n%s\n%s\n" "${SERIES_NAME-}" "${TO-}" "${CC-}" "${FROM-}" "${PATCH_GLOB-}"' _ "$CONF") \
			|| die "SEND.conf 读不出（$CONF）"
		CONF_TO=$cto CONF_CC=$ccc CONF_FROM=$cfrom CONF_PATCH_GLOB=$cglob
		[ -n "$cname" ] && FAMILY_NAME=$cname
	elif [[ $NAME == reply-* ]]; then
		die "回信缺 SEND.conf"
	fi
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
	# SEND.conf 的 PATCH_GLOB 最高优先（与 scripts/send/gate.sh 的件发现同一口径）
	if [ -n "$CONF_PATCH_GLOB" ]; then
		while IFS= read -r f; do [ -n "$f" ] && found+=("$(relpath "$SERIES_DIR/$f")"); done \
			< <(cd "$SERIES_DIR" && compgen -G "$CONF_PATCH_GLOB" 2>/dev/null | sort)
	fi
	if [ ${#found[@]} -eq 0 ] && [ -n "$send_sh" ]; then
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
	# 2026-12-12：件放 series/ 子目录的系列（与 send-preflight 同一口径）；根目录为空才回退。
	if [ ${#found[@]} -eq 0 ] && [ -d "$SERIES_DIR/series" ]; then
		while IFS= read -r f; do [ -n "$f" ] && found+=("$(relpath "$f")"); done \
			< <(ls "$SERIES_DIR"/series/*.patch 2>/dev/null | sort)
	fi
	[ ${#found[@]} -gt 0 ] || return 1
	printf '%s\n' "${found[@]}" | awk '!seen[$0]++'
}

# stdin: 一行一个路径（仓库相对或绝对）；stdout: 内容指纹
# 公式（契约 §1）：sha256( sorted(sha256(每件)) + sha256(SEND.conf) )；无 SEND.conf ⇒ 只取前者（旧口径）。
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
	if [ -n "$CONF_SHA" ]; then
		{ printf '%s\n' "${digs[@]}" | sort; printf '%s\n' "$CONF_SHA"; } | sha256sum | awk '{print $1}'
	else
		printf '%s\n' "${digs[@]}" | sort | sha256sum | awk '{print $1}'
	fi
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
	ensure_ledger || die "无法初始化台账"
	local tmp; tmp=$(mktemp "$LEDGER.tmp.XXXXXX") || die "mktemp 失败"
	awk -F'\t' -v s="$1" 'BEGIN { OFS = "\t" } /^#/ || NF == 0 { print; next } $1 == s { next } { print }' \
		"$LEDGER" > "$tmp" &&
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" "$9" >> "$tmp" &&
	mv "$tmp" "$LEDGER"
}

now_utc() { date -u +%Y%m%dT%H%M%SZ; }

sanitize() { printf '%s' "$1" | tr '\t\n' '  '; }

# ---------- 收件人 ----------
# To = SEND.sh 里 TO= 赋值 / --to= / --to "..." 行上的地址；其余地址（除 From）= Cc 候选。
recipients_summary() { # $1=send_sh；stdout: "TO_COUNT|CC_COUNT|TO_LIST|CC_LIST"
	local send_sh=$1
	export LC_ALL=C
	# SEND.conf 系列的收件面 = conf 的 TO/CC（SEND.sh 只剩 shim）
	if [ -n "$CONF" ] && [ -n "$CONF_TO$CONF_CC" ]; then
		local cto ccc
		cto=$(printf '%s' "$CONF_TO" | tr ',' '\n' | sed 's/.*<\([^>]*\)>.*/\1/' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed '/^$/d' | sort -u)
		ccc=$(printf '%s' "$CONF_CC" | tr ',' '\n' | sed 's/.*<\([^>]*\)>.*/\1/' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed '/^$/d' | sort -u)
		printf '%s|%s|%s|%s\n' \
			"$(printf '%s\n' "$cto" | sed '/^$/d' | wc -l)" \
			"$(printf '%s\n' "$ccc" | sed '/^$/d' | wc -l)" \
			"$(printf '%s\n' "$cto" | sed '/^$/d' | paste -sd, -)" \
			"$(printf '%s\n' "$ccc" | sed '/^$/d' | paste -sd, -)"
		return 0
	fi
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

count_lines() { printf '%s\n' "$1" | sed '/^$/d' | wc -l | tr -d ' '; }

# ---------- preflight receipt 选择（2026-12-04 修） ----------
receipt_verdict_of() { sed -n 's/^\(PREFLIGHT_\(OK\|FAIL\)\).*/\1/p' "$1" 2>/dev/null | tail -1; }

receipt_utc_of() { # $1=receipt；stdout=UTC 时间戳 YYYYMMDDTHHMMSSZ（date_utc 行，缺则用文件名）
	local t
	t=$(sed -n 's/^date_utc:[[:space:]]*\([0-9]\{8\}T[0-9]\{6\}Z\).*/\1/p' "$1" 2>/dev/null | head -1)
	[ -n "$t" ] || t=$(basename "$1" .txt | sed -n 's/.*-\([0-9]\{8\}T[0-9]\{6\}Z\)$/\1/p')
	printf '%s\n' "$t"
}

age_hours_of() { # $1=UTC 时间戳；stdout=整数小时（解析不了则空）
	[ ${#1} -eq 16 ] || return 0
	local t
	t=$(date -u -d "${1:0:4}-${1:4:2}-${1:6:2} ${1:9:2}:${1:11:2}:${1:13:2}" +%s 2>/dev/null) || return 0
	printf '%s\n' $(( ($(date -u +%s) - t) / 3600 ))
}

# ---------- 拟收件人（SEND.sh 取不到时现算，非权威） ----------
# 为什么要它：有的系列 SEND.sh 是 `exit 99` 占位件，收件人本来打算发信时用 get_maintainer.pl 现取
# ⇒ 申请单上 To/Cc=0 会被误读成「没写收件人」。这里按每枚 .patch 现跑内核树的 get_maintainer.pl，
# 结果标成「拟收件人（非权威）」；取不到就如实写 rc + stderr 首行，不伪造。
kernel_tree_with_get_maintainer() { # $1=receipt 里记录的树（可空）；stdout=树根或空
	local t
	for t in ${SEND_APPROVAL_KTREE:-} "$REPO" "$1" \
		"$HOME/elden-cache/src/drm-misc-next" "$HOME/elden-cache/src/Y700-elden-linux"; do
		[ -n "$t" ] || continue
		[ -f "$t/scripts/get_maintainer.pl" ] && { printf '%s\n' "$t"; return 0; }
	done
	return 1
}

proposed_recipients() { # $1=receipt 树；其余=投出件（仓库相对路径）；结果落 PROPOSED_*
	PROPOSED_STATE="" PROPOSED_TO="" PROPOSED_CC="" MAINT_TREE=""
	local tree_hint=$1; shift
	local tree
	if ! tree=$(kernel_tree_with_get_maintainer "$tree_hint"); then
		PROPOSED_STATE="找不到带 scripts/get_maintainer.pl 的内核树（试过 \$SEND_APPROVAL_KTREE、仓库根、receipt 树、~/elden-cache/src/{drm-misc-next,Y700-elden-linux}）"
		return 1
	fi
	MAINT_TREE=$tree
	local -a lines=()
	local p out rc errf first_err
	errf=$(mktemp) || return 1
	for p in "$@"; do
		out=$(cd "$tree" && timeout -k 5 60 ./scripts/get_maintainer.pl --no-tree --no-git-fallback "$REPO/$p" 2>"$errf"); rc=$?
		if [ "$rc" -ne 0 ]; then
			first_err=$(head -1 "$errf" 2>/dev/null)
			PROPOSED_STATE="get_maintainer.pl rc=$rc（$p）；stderr 首行: ${first_err:-（空）}"
			rm -f "$errf"; return 1
		fi
		lines+=("$out")
	done
	rm -f "$errf"
	local re='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
	# 行格式 `Name <addr> (role:subsystem)`；role 含 list ⇒ 邮件列表进 Cc，其余（maintainer/reviewer）进 To。
	PROPOSED_TO=$(printf '%s\n' "${lines[@]}" | grep -vE '\((open|moderated|subscriber) list' | grep -oE "$re" | sort -u)
	PROPOSED_CC=$(printf '%s\n' "${lines[@]}" | grep -E '\((open|moderated|subscriber) list' | grep -oE "$re" | sort -u)
	PROPOSED_STATE=ok
}

# ---------- 动作 ----------
# 普通回信不套用补丁申请单。先核对同一份快照，再只展示一次整信。
request_reply() (
	local doc=$1 fp=$2 paths=$3 tmp file
	local receipt="device/out/mail-schedule/$NAME.reply.json"
	local scripts="$REPO/kernel/upstream/scripts"
	umask 077
	tmp=$(mktemp -d "$(dirname "$doc")/.reply.XXXXXX") || die "不能创建回信快照"
	trap 'rm -rf -- "$tmp"' EXIT
	cp -- "$SERIES_DIR/reply.txt" "$CONF" "$tmp/" || die "不能读取回信或配置"
	file="$tmp/reply.txt"
	[[ $(sha256sum -- "$tmp/SEND.conf" | awk '{print $1}') == "$CONF_SHA" &&
	   $(fp_of_paths <<<"$file") == "$fp" ]] || die "回信或配置已变，重新检查"
	"$REPO/kernel/upstream/cpg/bin/upstream-gate" verify --kernel-reply --draft "$file" \
		--receipt "$REPO/$receipt" || die "先刷新本版普通回信的严格回执，不申请人工批准"
	python3 "$scripts/mail-draft-check.py" --reply-name "$NAME" \
		--blacklist "$REPO/kernel/upstream/versions/mail-rcpt-blacklist.tsv" "$file" || die "回信收件面未通过"
	python3 "$scripts/mail-sub-check.py" --preflight "$tmp/SEND.conf" || die "回信列表未通过"
	{
		printf '# 原线程回信：请核对下列全文和所有收件人，确认是否按此版公开投递。\n\n'
		sed 's/^/    /' "$file" || die "读回信失败"
		printf '\n同版只确认一次；本次确认不是补丁签署。\n\n'
		printf 'series: %s\nfingerprint: %s\nreceipt: %s\n' "$NAME" "$fp" "$receipt"
	} > "$tmp/request.md" || die "写回信确认单失败"
	mv -- "$tmp/request.md" "$doc" || die "保存回信确认单失败"
	set_row "$NAME" pending "$fp" "-" "-" "$(now_utc)" "$(relpath "$doc")" "$(sanitize "$NOTE")" "$paths" || die "写申请记录失败"
	printf '确认单：%s\n展示版指纹：%s\n' "$(relpath "$doc")" "$fp"
	printf '同版已经展示并明确同意的，直接按原展示指纹和同意来源登记，不重复询问。\n'
)

do_request() {
	# 未给 --send-sh 时自动探测 <系列目录>/SEND.sh（占位件也算：至少让“本系列有发信脚本”可见）
	local send_sh_auto=0
	if [ -z "$SEND_SH" ] && [ -f "$SERIES_DIR/SEND.sh" ]; then
		SEND_SH="$SERIES_DIR/SEND.sh"; send_sh_auto=1
	fi
	local -a artifacts=()
	while IFS= read -r f; do artifacts+=("$f"); done < <(collect_artifacts "$SEND_SH")
	[ ${#artifacts[@]} -gt 0 ] || die "没有可投出件：$SERIES_DIR（既无 *.patch 也解析不出 send 行）"
	local fp
	fp=$(printf '%s\n' "${artifacts[@]}" | fp_of_paths) || die "算指纹失败（有投出件不存在）"

	# 系列沿用原有申请频率门；回信已确认时只是读取状态，不受当天时窗影响。
	if [ "$CONF_PATCH_GLOB" != reply.txt ]; then
		rate_gate || die "频率门拒：$RATE_WHY（等窗口滑过或间隔够了）"
	fi
	# 同一版、同一路径重复申请不抹掉已有批准；旧申请单也不改名或改指向。
	local paths row
	paths=$(printf '%s\n' "${artifacts[@]}" | paste -sd, -)
	row=$(row_of "$NAME")
	if [ "$(field_of "$row" 2)" = approved ] && [ "$(field_of "$row" 3)" = "$fp" ] &&
		[ "$(field_of "$row" 9)" = "$paths" ]; then
		echo "同版已批准，不重新申请；投前仍须刷新检查。"
		do_status
	fi
	local D; D=$(date -u +%Y%m%d)
	local outdir="$REPO/device/out/mail-$D"
	mkdir -p "$outdir" || die "不能创建申请单目录"
	local doc="$outdir/APPROVAL-REQUEST-$NAME-$fp.md"
	if [ "$CONF_PATCH_GLOB" = reply.txt ]; then
		rate_gate || die "频率门拒：$RATE_WHY（等窗口滑过；同版已获同意不重问）"
		request_reply "$doc" "$fp" "$paths"
		exit $?
	fi

	# preflight receipt（2026-12-04 修：按结论行选「同系列最新一份 PREFLIGHT_OK」，不取 mtime 最新一份 ——
	# 阴/阳性对照常在同一分钟成对跑，mtime 最新那份可能是故意构造的 FAIL 对照，
	# 直接拿它会把真绿的系列显示成 FAIL。有比绿更新的一份 FAIL 时两份都写进申请单并显式警告。）
	local receipt="" receipt_rel="-" receipt_sha="-" receipt_verdict="未找到（尚未跑 send-preflight）"
	local receipt_utc="" receipt_age="" receipt_stale="" no_ok_note="" receipt_tree=""
	local warn_line="" newer_fail_rel="-" newer_fail_sha="-" newer_fail_utc="-"
	local -a rcpts=()
	local f
	# 2026-12-12：SEND.conf 系列的 receipt 在 reports/artifacts/send-gate/（gate check 产出），
	# 旧系列在 send-preflight/ ⇒ 两处按 mtime 合并、新→旧。
	while IFS= read -r f; do [ -n "$f" ] && rcpts+=("$f"); done \
		< <(find "$REPO/device/reports/artifacts/send-preflight" "$REPO/device/reports/artifacts/send-gate" \
			-maxdepth 1 -name "$NAME-*.txt" -printf '%T@ %p\n' 2>/dev/null | sort -rn | cut -d' ' -f2-)
	if [ ${#rcpts[@]} -gt 0 ]; then
		local ok_receipt="" fail_receipt=""
		for f in "${rcpts[@]}"; do # rcpts 按 mtime 新→旧 ⇒ 首个即该类最新
			case "$(receipt_verdict_of "$f")" in
			PREFLIGHT_OK) [ -n "$ok_receipt" ] || ok_receipt=$f ;;
			PREFLIGHT_FAIL) [ -n "$fail_receipt" ] || fail_receipt=$f ;;
			esac
		done
		if [ -n "$ok_receipt" ]; then receipt=$ok_receipt
		elif [ -n "$fail_receipt" ]; then receipt=$fail_receipt; no_ok_note=1
		else receipt=${rcpts[0]}; fi
		receipt_rel=$(relpath "$receipt")
		receipt_sha=$(sha256sum -- "$receipt" | awk '{print $1}')
		receipt_verdict=$(receipt_verdict_of "$receipt")
		[ -n "$receipt_verdict" ] || receipt_verdict="receipt 内无 PREFLIGHT_OK/FAIL 行"
		receipt_utc=$(receipt_utc_of "$receipt")
		receipt_age=$(age_hours_of "$receipt_utc")
		receipt_tree=$(sed -n 's/^tree:[[:space:]]*//p' "$receipt" | head -1)
		if [ -n "$receipt_age" ] && [ "$receipt_age" -gt 24 ]; then
			receipt_stale="⚠ 已过期（${receipt_age} h > 24 h）⇒ 需重跑 send-preflight"
		fi
		if [ -n "$ok_receipt" ] && [ -n "$fail_receipt" ] && [ "$fail_receipt" -nt "$ok_receipt" ]; then
			warn_line="⚠ 更新的一份是 FAIL（可能是阴性对照），请人工确认"
			newer_fail_rel=$(relpath "$fail_receipt")
			newer_fail_sha=$(sha256sum -- "$fail_receipt" | awk '{print $1}')
			newer_fail_utc=$(receipt_utc_of "$fail_receipt")
		fi
	fi

	local diff_wt diff_st
	diff_wt=$(git -C "$REPO" diff --stat 2>/dev/null | tail -1); [ -n "$diff_wt" ] || diff_wt="-"
	diff_st=$(git -C "$REPO" diff --cached --stat 2>/dev/null | tail -1); [ -n "$diff_st" ] || diff_st="-"

	local to_cnt cc_cnt to_list cc_list
	IFS='|' read -r to_cnt cc_cnt to_list cc_list < <(recipients_summary "${SEND_SH:-/dev/null}")
	# 收件人面空（占位件 exit 99 之类）⇒ 用 get_maintainer.pl 现算“拟收件人”
	local proposed_state="" proposed_to="" proposed_cc="" maint_tree=""
	if [ $((to_cnt + cc_cnt)) -eq 0 ]; then
		proposed_recipients "$receipt_tree" "${artifacts[@]}"
		proposed_state=$PROPOSED_STATE proposed_to=$PROPOSED_TO proposed_cc=$PROPOSED_CC maint_tree=$MAINT_TREE
	fi

	local p subj
	{
		printf '# 待用户核对：%s\n\n' "$NAME"
		printf 'series: %s\n' "$NAME"
		printf 'requested_utc: %s\n' "$(now_utc)"
		printf 'series_dir: %s\n' "$(relpath "$SERIES_DIR")"
		printf 'send_sh: %s\n' "$(if [ -z "$SEND_SH" ]; then echo "（未提供）"; else printf '%s%s' "$(relpath "$SEND_SH")" "$([ "$send_sh_auto" = 1 ] && echo "（自动探测）")"; fi)"
		printf 'patch_count: %s\n' "${#artifacts[@]}"
		printf 'fingerprint: %s\n\n' "$fp"
		if [ -n "$CONF" ]; then
			printf '## SEND.conf（已计入指纹 ⇒ 改收件面/改件都令批准 stale）\n\n'
			printf -- '- 路径: %s\n' "$(relpath "$CONF")"
			printf -- '- sha256: %s\n' "$CONF_SHA"
			printf -- '- SERIES_NAME（频率门族名）: %s\n' "$FAMILY_NAME"
			printf -- '- TO: %s\n' "$CONF_TO"
			printf -- '- CC: %s\n' "$CONF_CC"
			[ -z "$CONF_FROM" ] || printf -- '- FROM: %s\n' "$CONF_FROM"
			[ -z "$CONF_PATCH_GLOB" ] || printf -- '- PATCH_GLOB: %s\n' "$CONF_PATCH_GLOB"
			printf '\n'
		fi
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
		if [ $((to_cnt + cc_cnt)) -eq 0 ]; then
			printf '\n### 拟收件人（未写入 SEND.sh，发时再取，非权威）\n\n'
			if [ "$proposed_state" = ok ]; then
				printf -- '- 来源: %s/scripts/get_maintainer.pl（每枚 .patch 现跑，timeout -k 5 60，--no-tree --no-git-fallback）\n' "$(relpath "$maint_tree")"
				printf -- '- 拟 To（%s）: %s\n' "$(count_lines "$proposed_to")" "$(list_head "$(printf '%s' "$proposed_to" | paste -sd, -)" 8)"
				printf -- '- 拟 Cc（%s）: %s\n' "$(count_lines "$proposed_cc")" "$(list_head "$(printf '%s' "$proposed_cc" | paste -sd, -)" 8)"
				printf -- '- 注意: 上表仅作人工核对参考；SEND.sh 里没写地址 ⇒ 真发时必须现取，本单不构成收件人权威清单。\n'
			else
				printf -- '- 取不到: %s\n' "$proposed_state"
				printf -- '- 结论: 收件人面仍为空 ⇒ 发信前必须现取（SEND.sh 占位件 + get_maintainer.pl 失败）。\n'
			fi
		fi
		printf '\n## 投前回执\n\n'
		printf -- '- 选择规则: 同系列最新一份 PREFLIGHT_OK（不取 mtime 最新；阴性对照常在同分钟生成）\n'
		printf -- '- 路径: %s\n' "$receipt_rel"
		printf -- '- sha256: %s\n' "$receipt_sha"
		printf -- '- 结论行: %s\n' "$receipt_verdict"
		[ -z "$receipt_utc" ] || printf -- '- receipt UTC: %s（年龄 %s h）\n' "$receipt_utc" "${receipt_age:-?}"
		[ -z "$receipt_stale" ] || printf -- '- 时效: %s\n' "$receipt_stale"
		[ -z "$no_ok_note" ] || printf -- '- 无 PREFLIGHT_OK: 同系列 receipt 里没有一份 PREFLIGHT_OK ⇒ 本结论行是 FAIL\n'
		if [ -n "$warn_line" ]; then
			printf -- '- %s\n' "$warn_line"
			printf -- '  - 更新的一份: %s（PREFLIGHT_FAIL，sha256 %s，UTC %s）\n' "$newer_fail_rel" "$newer_fail_sha" "$newer_fail_utc"
		fi
		printf '\n## git diff --stat 汇总\n\n'
		printf -- '- 工作区: %s\n' "$diff_wt"
		printf -- '- 暂存区: %s\n' "$diff_st"
		printf '\n批准方式：scripts/send-gate.sh approve --series %s --by <用户名>\n' "$(relpath "$SERIES_DIR")"
		printf '\n## 每枚 commit message 前 8 行\n'
		for p in "${artifacts[@]}"; do
			printf '\n### %s\n\n' "$p"
			body_of "$REPO/$p" | sed 's/^/    /'
		done
		printf '\n内容指纹变了（改过投出件 / 换版本）⇒ 必须重新 --request，让用户再看一版。\n'
	} > "$doc" || die "写申请单失败"

	set_row "$NAME" pending "$fp" "-" "-" "$(now_utc)" "$(relpath "$doc")" "$(sanitize "$NOTE")" "$paths" || die "写申请记录失败"

	echo "════════════════════════════════════════════════════════════════"
	echo "⚠  待用户核对：$NAME（${#artifacts[@]} 枚）——未获批准，真发必被拒"
	echo "════════════════════════════════════════════════════════════════"
	echo "  申请单      : $(relpath "$doc")"
	echo "  内容指纹    : $fp"
	echo "  preflight   : $receipt_rel（$receipt_verdict）"
	[ -z "$receipt_utc" ] || echo "  receipt 龄  : ${receipt_age:-?} h（UTC $receipt_utc）"
	[ -z "$receipt_stale" ] || echo "  $receipt_stale"
	if [ -n "$warn_line" ]; then
		echo "  $warn_line"
		echo "    更新的一份: $newer_fail_rel（PREFLIGHT_FAIL，UTC $newer_fail_utc）"
	fi
	echo "  收件人      : To $to_cnt / Cc $cc_cnt"
	if [ $((to_cnt + cc_cnt)) -eq 0 ]; then
		if [ "$proposed_state" = ok ]; then
			echo "  拟收件人    : To $(count_lines "$proposed_to") / Cc $(count_lines "$proposed_cc")（get_maintainer.pl 现算，未写入 SEND.sh，非权威）"
		else
			echo "  拟收件人    : 取不到（$proposed_state）"
		fi
	fi
	echo "  逐枚 Subject:"
	local j=0 p2
	for p2 in "${artifacts[@]}"; do
		j=$((j + 1))
		echo "    $j) $(subject_of "$REPO/$p2")"
	done
	echo
	echo "  👉 请用户核对上面这份申请单；批准：scripts/send-gate.sh approve --series $(relpath "$SERIES_DIR") --by <用户名>"
	echo "════════════════════════════════════════════════════════════════"
	exit 0
}

do_approve() {
	[ -n "$BY" ] || die "--approve 需要 --by <用户名>（= 谁批的）"
	# 回信只登记同版同意；展示后时窗变化由执行器重判，不能要求用户再批一遍。
	if [ "$CONF_PATCH_GLOB" != reply.txt ]; then
		rate_gate || die "频率门拒：$RATE_WHY（批准也不能绕过频率/节奏门）"
	fi
	local row; row=$(row_of "$NAME")
	[ -n "$row" ] || { echo "❌ $NAME 未建单 ⇒ 先 --request；回信同版已展示且获同意只补登记" >&2; exit 1; }
	local st fp by at rq doc note arts
	st=$(field_of "$row" 2); fp=$(field_of "$row" 3); by=$(field_of "$row" 4)
	at=$(field_of "$row" 5); rq=$(field_of "$row" 6); doc=$(field_of "$row" 7)
	note=$(field_of "$row" 8); arts=$(field_of "$row" 9)
	if [ "$CONF_PATCH_GLOB" = reply.txt ]; then
		[[ "$CONFIRMED_FP" =~ ^[0-9a-f]{64}$ && "$NOTE" =~ [^[:space:]-] &&
		   "$BY" =~ ^[^[:space:]]+$ && "$BY" != - ]] ||
			die "回信须给 --by、--confirmed-fingerprint <展示版完整指纹>、--note <本人同意来源>"
		[ "$arts" = "$(relpath "$SERIES_DIR/reply.txt")" ] || die "非本目录的回信"
	fi
	if [ -n "$CONFIRMED_FP" ] && [ "$CONFIRMED_FP" != "$fp" ]; then
		echo "❌ 展示版与本次申请指纹不一致" >&2; exit 1
	fi
	if [[ $CONF_PATCH_GLOB == reply.txt && $st == approved && $by == "$BY" ]]; then
		# 重试只重算当前指纹，不能改掉最初的批准人、时间或来源。
		do_status
	fi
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
	set_row "$NAME" approved "$fp" "$BY" "$(now_utc)" "$rq" "$doc" "$note" "$arts" || die "写批准记录失败"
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
		if [[ $CONF_PATCH_GLOB == reply.txt && $st == approved &&
		      ( $arts != "$(relpath "$SERIES_DIR/reply.txt")" || $by == - || -z $by || ! $note =~ [^[:space:]-] ) ]]; then
			st="stale（回信路径或确认来源缺失）"
		elif [ "$st" = approved ] && [ "$cur" = "$fp" ]; then
			st="approved"; rc=0
		elif [ "$st" = approved ]; then
			st="stale（批准后内容已变 ⇒ 拒发，重新 --request）"; rc=1
		elif [ "$cur" = "$fp" ]; then
			st="pending（待用户核对 ⇒ 拒发）"; rc=1
			if [ "$CONF_PATCH_GLOB" = reply.txt ]; then st="pending（未登记批准；同版已同意只补登记）"; fi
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
	[ -z "$CONF" ] || printf 'send_conf: %s (sha256 %s, SERIES_NAME %s)\n' "$(relpath "$CONF")" "$CONF_SHA" "$FAMILY_NAME"
	[ "$note" = "-" ] || printf 'note: %s\n' "$note"
	exit "$rc"
}

do_fingerprint() { # 只算指纹（scripts/send/gate.sh 复用同一实现，不另写一份公式）
	local -a artifacts=()
	while IFS= read -r f; do artifacts+=("$f"); done < <(collect_artifacts "${SEND_SH:-}")
	[ ${#artifacts[@]} -gt 0 ] || die "没有可投出件：$SERIES_DIR（既无 *.patch 也解析不出 PATCH_GLOB/send 行）"
	printf '%s\n' "${artifacts[@]}" | fp_of_paths || die "算指纹失败（有投出件不存在）"
	exit 0
}

# ---------- 自检 ----------
# 纯本地夹具（/tmp 建临时 git 仓 + 假 receipt + 假 get_maintainer.pl）：不联网、不发信、真跑 --request/--approve/--status。
do_selftest() {
	local pass=0 fail=0 t rc out doc
	st_fixture() {
		local d; d=$(mktemp -d /tmp/send-approval-selftest.XXXXXX)
		git init -q "$d"
		mkdir -p "$d/patches/upstream/demo" "$d/device/out" "$d/device/reports/artifacts/send-preflight" "$d/scripts"
		cat > "$d/patches/upstream/demo/0001-demo.patch" <<'PATCH'
From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
Subject: [PATCH 1/1] demo: add a demo thing

Demo commit message line one.
Demo commit message line two.

---
diff --git a/demo b/demo
PATCH
		# 假 get_maintainer.pl（真件在核树里；这里只验「拟收件人」链路）。
		# 行为开关：SELFTEST_GM_FAIL=1 ⇒ 打 stderr + rc=3，用于验「取不到就如实写 rc/stderr 首行」。
		cat > "$d/scripts/get_maintainer.pl" <<'GM'
#!/bin/sh
if [ "${SELFTEST_GM_FAIL:-0}" = 1 ]; then
	echo "fake get_maintainer.pl: boom" >&2
	exit 3
fi
printf '%s\n' 'Demo Maintainer <demo-maint@example.org> (maintainer:DEMO SUBSYSTEM)'
printf '%s\n' 'demo-list@example.org (open list:DEMO SUBSYSTEM)'
GM
		chmod +x "$d/scripts/get_maintainer.pl"
		printf '%s\n' "$d"
	}
	# 假 preflight receipt；$4 = touch -d 表达式（控制 mtime，缺省=现在）
	st_receipt() {
		local f="$1/device/reports/artifacts/send-preflight/demo-$2.txt"
		{ printf '# send-preflight receipt\nseries: demo\ndate_utc: %s\ntree: %s\n' "$2" "$1"
		  if [ "$3" = OK ]; then printf 'PREFLIGHT_OK\nVERDICT: OK\n'; else printf 'PREFLIGHT_FAIL\nVERDICT: FAIL\n'; fi
		} > "$f"
		[ -z "${4:-}" ] || touch -d "$4" "$f"
		printf '%s\n' "$f"
	}
	st_stamp() { date -u ${1:+-d "$1"} +%Y%m%dT%H%M%SZ; }
	st_doc() { ls -1t "$1"/device/out/mail-*/APPROVAL-REQUEST-demo-*.md 2>/dev/null | head -1; }
	note() { if [ "$1" = ok ]; then pass=$((pass + 1)); echo "selftest ok: $2"; else fail=$((fail + 1)); echo "selftest FAIL: $2"; fi; }

	# 例1：未 request 就 approve ⇒ rc=1
	t=$(st_fixture)
	out=$(cd "$t" && bash "$SELF" --approve --series patches/upstream/demo --by tester 2>&1); rc=$?
	if [ "$rc" -eq 1 ]; then note ok "1/10 未 request 就 approve ⇒ rc=1"; else note bad "1/10 期望 rc=1，得 $rc"; fi
	rm -rf "$t"

	# 例2：request 后内容改变再 approve ⇒ rc=1，且提示重新 request
	t=$(st_fixture)
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1) \
		|| note bad "2/10 request 前置失败"
	printf 'tweak\n' >> "$t/patches/upstream/demo/0001-demo.patch"
	out=$(cd "$t" && bash "$SELF" --approve --series patches/upstream/demo --by tester 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '内容已变'; then
		note ok "2/10 request 后内容改变再 approve ⇒ rc=1（内容已变）"
	else note bad "2/10 期望 rc=1 + 内容已变，得 rc=$rc"; fi
	rm -rf "$t"

	# 例3+4：正常 request→approve（rc=0）→ 再改内容 ⇒ status 报 stale（rc=1）
	t=$(st_fixture)
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1) \
		|| note bad "3/10 request 前置失败"
	(cd "$t" && bash "$SELF" --approve --series patches/upstream/demo --by tester >/dev/null 2>&1); rc=$?
	if [ "$rc" -eq 0 ]; then note ok "3/10 正常 request→approve ⇒ rc=0"; else note bad "3/10 期望 rc=0，得 $rc"; fi
	out=$(cd "$t" && bash "$SELF" --status --series patches/upstream/demo 2>&1); rc=$?
	if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^status: approved'; then
		note ok "4/10 approve 后 --status ⇒ approved + rc=0"
	else note bad "4/10 期望 status approved/rc=0，得 rc=$rc"; fi
	printf 'tweak again\n' >> "$t/patches/upstream/demo/0001-demo.patch"
	out=$(cd "$t" && bash "$SELF" --status --series patches/upstream/demo 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '^status: stale'; then
		note ok "5/10 approve 后内容再变 ⇒ --status 报 stale（rc=1）"
	else note bad "5/10 期望 status stale/rc=1，得 rc=$rc"; fi
	rm -rf "$t"

	# 例6（反例①）：只有一份 FAIL receipt ⇒ 申请单结论行必须是 FAIL
	t=$(st_fixture)
	st_receipt "$t" "$(st_stamp)" FAIL >/dev/null
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1); rc=$?
	doc=$(st_doc "$t")
	if [ "$rc" -eq 0 ] && grep -q '^- 结论行: PREFLIGHT_FAIL$' "$doc" 2>/dev/null; then
		note ok "6/10 只有 FAIL receipt ⇒ 结论行 PREFLIGHT_FAIL"
	else note bad "6/10 期望 rc=0 + 结论行 PREFLIGHT_FAIL，得 rc=$rc"; fi
	rm -rf "$t"

	# 例7（反例② / 缺陷 1 的原现场）：绿 + 比它更新的红（阴性对照）⇒ 选绿 + 显式警告行，两份都进单
	t=$(st_fixture)
	# 两份 receipt 的文件名必须不同（同秒会互相覆盖，夹具就失去意义）⇒ 绿件退 3 分钟。
	st_receipt "$t" "$(st_stamp '-3 minutes')" OK "$(date -u -d '-3 minutes' '+%Y-%m-%d %H:%M:%S')" >/dev/null
	st_receipt "$t" "$(st_stamp)" FAIL "$(date -u -d '-1 minute' '+%Y-%m-%d %H:%M:%S')" >/dev/null
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1); rc=$?
	doc=$(st_doc "$t")
	if [ "$rc" -eq 0 ] && grep -q '^- 结论行: PREFLIGHT_OK$' "$doc" 2>/dev/null \
		&& grep -q '更新的一份是 FAIL（可能是阴性对照），请人工确认' "$doc" \
		&& grep -q '更新的一份: .*PREFLIGHT_FAIL' "$doc"; then
		note ok "7/10 绿 + 更新的红 ⇒ 选绿 + 警告行 + 红件也进单"
	else note bad "7/10 期望 结论行 OK + 警告 + 红件进单，得 rc=$rc"; fi
	rm -rf "$t"

	# 例8（正例）：只有一份新鲜的绿 ⇒ 选绿且无警告行
	t=$(st_fixture)
	st_receipt "$t" "$(st_stamp)" OK >/dev/null
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1); rc=$?
	doc=$(st_doc "$t")
	if [ "$rc" -eq 0 ] && grep -q '^- 结论行: PREFLIGHT_OK$' "$doc" 2>/dev/null \
		&& ! grep -q '更新的一份是 FAIL' "$doc" \
		&& grep -q '^- receipt UTC: ' "$doc"; then
		note ok "8/10 只有新鲜绿 ⇒ 选绿 + 有 UTC/年龄，无警告"
	else note bad "8/10 期望 结论行 OK + UTC + 无警告，得 rc=$rc"; fi
	rm -rf "$t"

	# 例9：绿但超过 24 h ⇒ 标「已过期，需重跑」
	t=$(st_fixture)
	st_receipt "$t" "$(date -u -d '-30 hours' +%Y%m%dT%H%M%SZ)" OK >/dev/null
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1); rc=$?
	doc=$(st_doc "$t")
	if [ "$rc" -eq 0 ] && grep -q '结论行: PREFLIGHT_OK' "$doc" 2>/dev/null \
		&& grep -q '已过期' "$doc" && grep -q '需重跑' "$doc"; then
		note ok "9/10 绿但 >24 h ⇒ 标已过期/需重跑"
	else note bad "9/10 期望 已过期+需重跑，得 rc=$rc"; fi
	rm -rf "$t"

	# 例10（缺陷 2）：SEND.sh 自动探测 + 收件人面空 ⇒ 拟收件人（非权威）；取不到时如实写 rc/stderr 首行
	t=$(st_fixture)
	st_receipt "$t" "$(st_stamp)" OK >/dev/null
	printf '#!/bin/bash\n# placeholder\nexit 99\n' > "$t/patches/upstream/demo/SEND.sh"
	(cd "$t" && bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1); rc=$?
	doc=$(st_doc "$t")
	if [ "$rc" -eq 0 ] && grep -q 'send_sh: patches/upstream/demo/SEND.sh（自动探测）' "$doc" 2>/dev/null \
		&& grep -q '### 拟收件人（未写入 SEND.sh，发时再取，非权威）' "$doc" \
		&& grep -q 'demo-maint@example.org' "$doc" && grep -q 'demo-list@example.org' "$doc"; then
		note ok "10/10 SEND.sh 占位件 ⇒ 自动探测 + 拟收件人（非权威）"
	else note bad "10/10 期望 自动探测 + 拟收件人，得 rc=$rc"; fi
	(cd "$t" && SELFTEST_GM_FAIL=1 bash "$SELF" --request --series patches/upstream/demo >/dev/null 2>&1); rc=$?
	doc=$(st_doc "$t")
	if [ "$rc" -eq 0 ] && grep -q 'get_maintainer.pl rc=3' "$doc" 2>/dev/null \
		&& grep -q 'stderr 首行: fake get_maintainer.pl: boom' "$doc"; then
		note ok "10b/10 取不到 ⇒ 如实写 rc + stderr 首行（不伪造收件人）"
	else note bad "10b/10 期望 rc=3 + stderr 首行，得 rc=$rc"; fi
	rm -rf "$t"

	echo "selftest: pass=$pass fail=$fail"
	[ "$fail" -eq 0 ] || exit 1
	exit 0
}

[ "$MODE" = selftest ] && do_selftest

resolve_series
if [ "$CONF_PATCH_GLOB" = reply.txt ]; then
	[[ $NAME == reply-* && -n "$CONF_TO" && -z "$SEND_SH" && -z "$OVERRIDE_REASON" && -f "$SELF_RATE" ]] ||
		die "回信需要明确收件人、同名系列和频率检查，不能改道"
fi
if [ "$MODE" = request ] || [ "$MODE" = approve ]; then
	mkdir -p "$REPO/device/out" || die "不能创建锁目录"
	exec 8>"$REPO/device/out/mail-approval.lock" || die "无法打开审批锁"
	flock 8 || die "无法取得审批锁"
fi
case "$MODE" in
request) do_request ;;
approve) do_approve ;;
status) do_status ;;
fingerprint) do_fingerprint ;;
*) usage ;;
esac
