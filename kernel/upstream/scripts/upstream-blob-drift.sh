#!/usr/bin/env bash
# upstream-blob-drift.sh — 「上游件基线漂移 ⇒ 强制 rebase」机械门（缺口 = 12-03 报告 §3 #10 / §5）
#
# 为什么存在：
#   12-03 报告（device/archive/20261219-reports-old/upstream-ready-check-20261203.md §R0/§R1/§R15）的 blob 比对是
#   人肉跑的：逐枚 `sed -n 's/^index \([0-9a-f]*\)\.\..*/\1/p'` 取记录值，再逐个
#   `curl cgit plain/<path>` + `git hash-object` 取现值，肉眼对 sha。每次投递前重跑一遍
#   （12-08/12-09 定稿前必须再跑），漏一枚就可能在漂掉的基线上原样重投。
#   本脚本把那条比对固化成一条命令，并让「不可核」不可能被当成绿（rc=2，不是 0）。
#
# 判定口径（与 12-03 报告 §R0/§R1 逐字对齐）：
#   recorded = 系列自己对「上游 pre-image」的记录值，来源两种，优先 BASELINE.tsv：
#     a) `<series>/BASELINE.tsv`：`file<TAB>tree_ref<TAB>blob_id`（`#` 注释、空行忽略）。
#     b) 系列目录里每枚 *.patch 的 `index <old>..<new>` 行的 <old>（这就是既有写法：
#        每个系列目录本来就用 index 行记着它是从哪个 blob 切出来的；12-03 报告 §R1
#        给的值与它逐字节一致）。
#   current  = 目标树当前 blob id：cgit `plain/<path>?h=<branch>` 取内容 + `git hash-object`
#             现算（Linux 是 sha1 仓，两者同一个 id）。local 树用
#              `git -C <repo> rev-parse --verify <branch>:<path>`。
#   verdict  = same / new-file / drift / gone / unverified:<原因>（见下）。
#   ★「blob 相同」只等于「pre-image 内容没变」。它不等于 `git apply` 会过（行偏移、
#     相邻上下文、冲突的 hunk 都可能变），也不等于「上游没做同样的功能」。
#     否掉本门只说明 rebase 的必要性，说明不了可发性。
#
# 用法:
#   kernel/upstream/scripts/upstream-blob-drift.sh --check [--series <dir>]... [--tree <tree_ref>]
#                                   [--max-seconds N] [--quiet]
#   kernel/upstream/scripts/upstream-blob-drift.sh --write-baseline <series> [--tree <tree_ref>]
#   kernel/upstream/scripts/upstream-blob-drift.sh --self-test
#
#   --check
#     默认扫各主题 drafts/ 下所有含 index 记录的系列目录（分仓后旧 patches/upstream/ 已拆到
#     <topic>/drafts/<系列>/ 与 <topic>/drafts/upstream/<系列>/；SERIES_ROOTS 可显式覆盖）；`--series` 可多次给，
#     给定时只跑这几枚（在飞清单由 TASKS/UPSTREAM.md 台账维护，本脚本不猜「在飞」）。
#     输出：首行表头 + 每（系列, 文件）一行 tsv
#       series <TAB> file <TAB> tree_ref <TAB> recorded <TAB> current <TAB> verdict
#     tsv 走 stdout（可 `| column -t -s$'\t'`），诊断行走 stderr，所以
#     `--check > drift.tsv` 拿到的是干净表。
#   --write-baseline <series>
#     把该系列「自己的 index 记录 / 已有 BASELINE 记录」里那批文件的**当前** blob 写进
#     `<series>/BASELINE.tsv`（覆盖写，按 file 排序）。有任何一枚不可核 ⇒ rc=2 且**不写**
#     （不许把半张表落盘冒充基线）。默认不写任何东西：本脚本只有这个选项会动仓库。
#   --tree <tree_ref>
#     目标树，格式 `<tree>@<branch>`；tree 见下面 TREES 表（`local:<repo-dir>` 亦可）。
#     缺省 = `torvalds@master`。**注意**：BASELINE.tsv 里有 tree_ref 列时以它为准，
#     `--tree` 只覆盖「从 index 行派生」的那些行 ⇒ 一个系列要核维护者树，就把它写进
#     BASELINE.tsv，不要靠命令行一把梭（那样会把 mainline 记录拿去比 usb-next）。
#
# 退出码（三态，不可核不许当绿）:
#   0 = 全部 same / new-file
#   1 = 有 drift / gone（汇总行列出系列名）；同时有不可核也算 1，但两者计数都打出来
#   2 = 没有漂移，但有「不可核」（网络/TLS/鉴权/HTTP 非 200/总超时/无记录/未登录树/缺工具）
#       ★ 2 不是绿：它只表示这一枚没判到，不许静默降级成放行。
#
# 约束：纯只读 GET（cgit `plain/`），零 push / 零发信 / 零设备操作；写盘限于 /tmp
#       （下载缓存 + 自检仓库）与 `--write-baseline` 指定的 `<series>/BASELINE.tsv`。
# 超时：单次 GET `--connect-timeout 5 --max-time 8`，外套 `timeout -k 2 10`；
#       整轮 `--max-seconds`（默认 900 s；12-03 全量 193 行实测 172–300 s）到点后
#       剩余行记 `unverified:total-timeout`（rc=2，不给绿）。

set -uo pipefail

SELF="$(readlink -f "$0")"
ROOT="$(cd "$(dirname "$SELF")/../../.." && pwd)"
# 分仓后上游系列散在各主题 drafts/ 下；除旧的顶层与 kernel/<主题>/drafts 根外，
# 还收 kernel/<主题>/<子主题>/drafts（如 dwc3/usb、daily-next/audio-haptics）。
# 归档不是草稿来源，含 archive 路径段的根一律不纳入。`SERIES_ROOTS`（空格/冒号分隔）
# 仍可整体覆盖默认发现。
series_roots() {
	if [ -n "${SERIES_ROOTS:-}" ]; then
		printf '%s\n' "$SERIES_ROOTS" | tr ':' ' ' | tr ' ' '\n' | sed '/^$/d'
		return 0
	fi
	local d rel
	for d in "$ROOT"/*/drafts "$ROOT"/kernel/*/drafts "$ROOT"/kernel/*/*/drafts; do
		[ -d "$d" ] || continue
		rel="${d#"$ROOT"/}"
		case "$rel" in archive/*|*/archive/*) continue ;; esac
		printf '%s\n' "$d"
	done
}

# cgit 树表：tree 名 -> 仓库 URL。只收本项目实际用到的树（12-03 报告 §R0–R12 出现过的那几棵）。
# `drm-misc` = gitlab `-/raw`，URL 必须带仓库段 `/drm/misc/kernel/-/raw`：少写 `kernel`
# 时 gitlab 回 200 + HTML 错误页（不是 404），会被探活判成 branch-unreachable（2026-12-04
# 修：原登记值缺该段，导致 drm-misc 系列恒 rc=2）。匿名 raw 取件本身可用（实测 200 + 正文），
# 所以「不可核」不再是它的固有属性；鉴权/限流仍按 html-body 嗅探判 unverified。
# 用 case 而不是 `TREE_URL_<name>` 变量：树名带 `-`（gregkh-usb），bash 的变量名不许。
tree_url() {
	case "$1" in
		torvalds)            printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git" ;;
		next)                printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git" ;;
		gregkh-usb)          printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/usb.git" ;;
		sre-power-supply)    printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/sre/linux-power-supply.git" ;;
		broonie-sound)       printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/broonie/sound.git" ;;
		broonie-regulator)   printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/broonie/regulator.git" ;;
		dtor-input)          printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/dtor/input.git" ;;
		remoteproc)          printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/remoteproc/linux.git" ;;
		qcom)                printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git" ;;
		lee-leds)            printf '%s\n' "https://git.kernel.org/pub/scm/linux/kernel/git/lee/leds.git" ;;
		# gitlab freedesktop：匿名 302 到登录页（12-03 报告 §4.6）⇒ 恒不可核（见上）
		drm-misc)            printf '%s\n' "https://gitlab.freedesktop.org/drm/misc/kernel/-/raw" ;;
		*) return 1 ;;
	esac
}

DEFAULT_TREE="torvalds@master"
DEFAULT_MAX_SECONDS=900
DOWNLOAD_DIR=/tmp/upstream-blob-drift
SELFTEST_ROOT=/tmp/upstream-blob-drift-selftest

say()  { printf '%s\n' "$*" >&2; }      # 诊断行一律 stderr，stdout 只留 tsv
tsv()  { printf '%s\n' "$*"; }
hr()   { say "----------------------------------------------------------------"; }
die_env() { say "ENV-FAIL: $*"; exit 2; }

need_cmd() {
	command -v "$1" >/dev/null 2>&1 || die_env "缺命令 $1（本脚本不装依赖）"
}

preflight_tools() {
	need_cmd git
	need_cmd curl
	need_cmd timeout
	need_cmd mktemp
	need_cmd date
	need_cmd sha1sum	# 只用来给 /tmp 下载文件名加个去重后缀
}

usage() { sed -n '3,60p' "$SELF" | sed 's/^# \{0,1\}//' >&2; exit 0; }

# ---------------------------------------------------------------- 树解析

# resolve_tree <tree_ref> -> 设 TR_KIND / TR_TARGET / TR_BRANCH
#   tree_ref = `<tree>@<branch>`；`local:<repo-dir>@<branch>` 走本地 git。
#   返回 1 = 未登录的树（调用方记 unverified:unknown-tree）
resolve_tree() {
	local ref="$1" tree branch url
	case "$ref" in
		*@*) tree="${ref%@*}"; branch="${ref##*@}" ;;
		*)   return 1 ;;
	esac
	[ -n "$tree" ] && [ -n "$branch" ] || return 1
	case "$tree" in
		local:*)
			TR_KIND=local
			TR_TARGET="${tree#local:}"
			TR_BRANCH="$branch"
			[ -d "$TR_TARGET/.git" ] || [ -f "$TR_TARGET/HEAD" ] || return 1
			return 0 ;;
	esac
	# 只认 tree_url() 登记过的树，别的名字一律 unknown-tree（不猜 URL）
	url="$(tree_url "$tree")" || return 1
	TR_KIND=cgit
	TR_TARGET="$url"
	TR_BRANCH="$branch"
	return 0
}

# ---------------------------------------------------------------- 取当前 blob

# fetch_blob <tree_ref> <path> -> 设 FB_STATUS / FB_BLOB / FB_NOTE
#   FB_STATUS = ok | absent | unverified
#   absent  = 该路径在目标树里没有（不是错误：新文件补丁的 recorded 就是 0{40}）
#   unverified = 没判到，NOTE 带原因；调用方必须把它记成 unverified:*
# 分支探活：每个 tree_ref 一次 `plain/Makefile`。存在的意义 = 分支名写错时 cgit 对每个路径
# 都回 404，若直接当 absent 就会把「写错了」误报成「一整批 pre-image 全没了」（假 drift）。
# 探活失败 ⇒ 该 tree_ref 下所有行记 unverified:branch-unreachable（rc=2，不是红也不是绿）。
declare -A BRANCH_OK=() BR_NOTE=()
branch_alive() {   # <tree_ref>；返回 0 = 活；1 = 不活（FB_NOTE 已写）
	local ref="$1" cached
	cached="${BRANCH_OK[$ref]:-}"
	case "$cached" in
		yes) return 0 ;;
		no)  FB_NOTE="${BR_NOTE[$ref]:-branch-unreachable}"; return 1 ;;
	esac
	if ! resolve_tree "$ref"; then
		BRANCH_OK[$ref]=no; BR_NOTE[$ref]="unknown-tree"
		FB_NOTE="unknown-tree"; return 1
	fi
	if [ "$TR_KIND" = local ]; then
		if timeout -k 2 10 git -C "$TR_TARGET" rev-parse --verify --quiet "$TR_BRANCH^{commit}" >/dev/null 2>&1; then
			BRANCH_OK[$ref]=yes; return 0
		fi
		BRANCH_OK[$ref]=no; BR_NOTE[$ref]="local-branch-missing"
		FB_NOTE="local-branch-missing"; return 1
	fi
	local out="$DOWNLOAD_DIR/probe.$$.$(printf '%s' "$ref" | sha1sum | cut -c1-16)"
	local http curl_rc=0
	case "$TR_TARGET" in
		*/-/raw) http="$(timeout -k 2 10 curl -sS -L --max-redirs 3 --connect-timeout 5 --max-time 8 \
			-o "$out" -w '%{http_code}' "$TR_TARGET/$TR_BRANCH/Makefile" 2>/dev/null)" || curl_rc=$? ;;
		*)       http="$(timeout -k 2 10 curl -sS -L --max-redirs 3 --connect-timeout 5 --max-time 8 \
			-o "$out" -w '%{http_code}' "$TR_TARGET/plain/Makefile?h=$TR_BRANCH" 2>/dev/null)" || curl_rc=$? ;;
	esac
	if [ "$curl_rc" != 0 ]; then
		BRANCH_OK[$ref]=no; BR_NOTE[$ref]="curl-rc=$curl_rc"
		FB_NOTE="curl-rc=$curl_rc"; rm -f "$out"; return 1
	fi
	if [ "$http" != 200 ] || head -c 200 "$out" 2>/dev/null | grep -qiE '<!doctype|<html|^\s*<\?xml'; then
		BRANCH_OK[$ref]=no; BR_NOTE[$ref]="branch-unreachable(http=$http)"
		FB_NOTE="branch-unreachable(http=$http)"; rm -f "$out"; return 1
	fi
	rm -f "$out"
	BRANCH_OK[$ref]=yes
	return 0
}

declare -A BLOB_CACHE=()
# 每个系列的 (总行数, gone 行数)：用来在汇总里点名「全部文件都 404」的系列
declare -A SER_ROWS=() SER_GONE=()
fetch_blob() {
	local ref="$1" path="$2" key="$1|$2"
	if [ -n "${BLOB_CACHE[$key]:-}" ]; then
		FB_STATUS="${BLOB_CACHE[$key]%%|*}"
		FB_BLOB="${BLOB_CACHE[$key]#*|}"
		FB_NOTE="cache"
		return 0
	fi
	FB_STATUS=unverified
	FB_BLOB=""
	FB_NOTE=""

	if [ "$(( $(date +%s) - RUN_START ))" -ge "$MAX_SECONDS" ]; then
		FB_NOTE="total-timeout"
		return 0
	fi
	if ! resolve_tree "$ref"; then
		FB_NOTE="unknown-tree"
		return 0
	fi
	branch_alive "$ref" || return 0

	if [ "$TR_KIND" = local ]; then
		if timeout -k 2 10 git -C "$TR_TARGET" cat-file -e "${TR_BRANCH}:${path}" >/dev/null 2>&1; then
			FB_BLOB="$(timeout -k 2 10 git -C "$TR_TARGET" rev-parse --verify "${TR_BRANCH}:${path}" 2>/dev/null)"
		else
			FB_STATUS=absent
			FB_NOTE="local-absent"
			BLOB_CACHE[$key]="absent|"
			return 0
		fi
		if [ -z "$FB_BLOB" ]; then
			FB_NOTE="local-rev-parse-failed"
			return 0
		fi
		FB_STATUS=ok
		BLOB_CACHE[$key]="ok|$FB_BLOB"
		return 0
	fi

	local out="$DOWNLOAD_DIR/fetch.$$.$(printf '%s' "$key" | sha1sum | cut -c1-16)"
	local http curl_rc=0
	# gitlab 的 `-/raw` 用路径形态；cgit 用 `plain/<path>?h=<branch>`
	case "$TR_TARGET" in
		*/-/raw)
			http="$(timeout -k 2 10 curl -sS -L --max-redirs 3 --connect-timeout 5 --max-time 8 \
				-o "$out" -w '%{http_code}' \
				"$TR_TARGET/$TR_BRANCH/$path" 2>/dev/null)" || curl_rc=$? ;;
		*)
			http="$(timeout -k 2 10 curl -sS -L --max-redirs 3 --connect-timeout 5 --max-time 8 \
				-o "$out" -w '%{http_code}' \
				"$TR_TARGET/plain/$path?h=$TR_BRANCH" 2>/dev/null)" || curl_rc=$? ;;
	esac
	if [ "$curl_rc" != 0 ]; then
		# 124 = timeout(1) 到点，28 = curl 自己的 --max-time，6 = DNS；都不是「漂移」
		FB_NOTE="curl-rc=$curl_rc"
		rm -f "$out"
		return 0
	fi
	case "$http" in
		404)
			FB_STATUS=absent
			FB_NOTE="http-404"
			rm -f "$out"
			BLOB_CACHE[$key]="absent|"
			return 0 ;;
		200) ;;
		*)
			# 302/301/403/5xx：鉴权、重定向、限流、上游挂 —— 全都不许当漂移或绿
			FB_NOTE="http=$http"
			rm -f "$out"
			return 0 ;;
	esac
	# 200 也可能是登录页/错误页伪装（gitlab `-/raw` 实测会这样）⇒ 嗅 HTML 头
	if [ -s "$out" ] && head -c 200 "$out" | grep -qiE '<!doctype|<html|^\s*<\?xml'; then
		FB_NOTE="html-body"
		rm -f "$out"
		return 0
	fi
	[ -s "$out" ] || { FB_NOTE="empty-body"; rm -f "$out"; return 0; }
	FB_BLOB="$(git hash-object "$out" 2>/dev/null)"
	rm -f "$out"
	if ! [[ "$FB_BLOB" =~ ^[0-9a-f]{40}$ ]]; then
		FB_NOTE="hash-object-failed"
		FB_BLOB=""
		return 0
	fi
	FB_STATUS=ok
	BLOB_CACHE[$key]="ok|$FB_BLOB"
	return 0
}

# ---------------------------------------------------------------- 记录解析

# 从一棵系列目录里读出「file -> recorded blob」+「file -> tree_ref」。
# 返回 0 并填 REC_ORDER（去重后的 file 顺序）；没有任何记录时返回 1。
declare -a REC_ORDER=()
declare -A REC_BLOB=() REC_TREE=() REC_SRC=()
records_for_dir() {
	local dir="$1" f line path tree blob base first=() p old
	REC_ORDER=(); REC_BLOB=(); REC_TREE=(); REC_SRC=()

	local bl="$dir/BASELINE.tsv"
	if [ -f "$bl" ]; then
		while IFS= read -r line || [ -n "$line" ]; do
			case "$line" in ''|'#'*) continue ;; esac
			path="$(printf '%s' "$line" | cut -f1)"
			tree="$(printf '%s' "$line" | cut -f2)"
			blob="$(printf '%s' "$line" | cut -f3)"
			[ -n "$path" ] || continue
			if [ -z "$blob" ] || ! [[ "$blob" =~ ^[0-9a-f]{7,40}$ ]]; then
				REC_BLOB["$path"]=""
				REC_TREE["$path"]="$tree"
				REC_SRC["$path"]="baseline-invalid"
			else
				REC_BLOB["$path"]="$blob"
				REC_TREE["$path"]="$tree"
				REC_SRC["$path"]="BASELINE.tsv"
			fi
			[ -n "${REC_BLOB[$path]+x}" ] && first+=("$path")
		done < "$bl"
	fi

	# 补丁里的 index 行（既有写法）：`diff --git a/<path> b/<path>` 之后紧跟
	# `index <old>..<new>[ <mode>]`。new file 的 old 是 0{7,}，仍算记录（表示上游本来没有）。
	local -a patches=()
	while IFS= read -r p; do patches+=("$p"); done < <(find "$dir" -maxdepth 1 -name '*.patch' | sort)
	for f in "${patches[@]:-}"; do
		[ -n "$f" ] || continue
		while IFS=$'\t' read -r path old; do
			[ -n "$path" ] || continue
			if [ -n "${REC_SRC[$path]+x}" ]; then
				# BASELINE.tsv 优先。两处「真的不同」时只提示不静默取一个；一边是另一边的
				# 缩写前缀（40 hex vs index 行的 13 hex）不算不同。
				if [ -n "${REC_BLOB[$path]}" ] && ! blob_matches "${REC_BLOB[$path]}" "$old" \
				   && ! blob_matches "$old" "${REC_BLOB[$path]}"; then
					say "   [note] $path: ${REC_SRC[$path]}=${REC_BLOB[$path]} ≠ $(basename "$f") index=$old（按 BASELINE.tsv）"
				fi
				continue
			fi
			REC_BLOB["$path"]="$old"
			REC_TREE["$path"]=""
			REC_SRC["$path"]="$(basename "$f")"
			first+=("$path")
		done < <(awk '
			# awk 按空白切：$1=diff $2=--git $3=a/<path> $4=b/<path>
			# ⇒ $3 才是 pre-image 侧；rename 的 $4 是补丁产出的新名，拿它比上游会核到不存在的路径
			/^diff --git /{ p=$3; sub(/^a\//,"",p) }
			/^index [0-9a-f]+\.\.[0-9a-f]+/{
				o=$2; sub(/\.\..*/,"",o); if (p!="") print p "\t" o
			}' "$f")
	done

	# 去重保序
	local seen=" " x
	for x in "${first[@]:-}"; do
		[ -n "$x" ] || continue
		case "$seen" in *" $x "*) continue ;; esac
		seen="$seen$x "
		REC_ORDER+=("$x")
	done
	[ "${#REC_ORDER[@]}" -gt 0 ]
}

# ---------------------------------------------------------------- 比对

blob_matches() {   # <recorded> <current>
	local r="$1" c="$2"
	[ -n "$r" ] && [ -n "$c" ] || return 1
	case "$c" in "$r"*) return 0 ;; esac
	return 1
}

is_zero_blob() { case "$1" in ''|*[!0]*) return 1 ;; *) return 0 ;; esac; }

# 单行判定：把 (series, file, recorded, tree_ref) 变成一行 tsv，并递增计数
emit_row() {
	local series="$1" file="$2" recorded="$3" tree="$4" current="" verdict=""
	SER_ROWS[$series]=$(( ${SER_ROWS[$series]:-0} + 1 ))
	fetch_blob "$tree" "$file"
	case "$FB_STATUS" in
		absent)
			if is_zero_blob "$recorded"; then
				verdict="new-file"          # 上游本来没有这个文件，现在也没有 ⇒ 未漂
				COUNT_SAME=$((COUNT_SAME + 1))
			else
				verdict="gone"              # 记录的 pre-image 在上游树里根本不存在
				COUNT_DRIFT=$((COUNT_DRIFT + 1))
				DRIFT_SERIES+=("$series:$file(gone)")
				GONE_FILES+=("$series")
				SER_GONE[$series]=$(( ${SER_GONE[$series]:-0} + 1 ))
			fi
			current="-(absent)" ;;
		ok)
			current="$FB_BLOB"
			if is_zero_blob "$recorded"; then
				verdict="drift"             # 记录说「上游无此文件」，现在有了 ⇒ 有人先做了
				COUNT_DRIFT=$((COUNT_DRIFT + 1))
				DRIFT_SERIES+=("$series:$file(appeared)")
			elif blob_matches "$recorded" "$current"; then
				verdict="same"
				COUNT_SAME=$((COUNT_SAME + 1))
			else
				verdict="drift"
				COUNT_DRIFT=$((COUNT_DRIFT + 1))
				DRIFT_SERIES+=("$series:$file")
			fi ;;
		*)
			verdict="unverified:${FB_NOTE}"
			current="-"
			COUNT_UNV=$((COUNT_UNV + 1))
			UNV_NOTES+=("$series:$file=${FB_NOTE}")
			UNV_SERIES+=("$series") ;;
	esac
	tsv "$(printf '%s\t%s\t%s\t%s\t%s\t%s' "$series" "$file" "$tree" "${recorded:--}" "$current" "$verdict")"
}

# ---------------------------------------------------------------- --check

# 系列标签：仓内目录用相对 $ROOT 的路径（同名系列不串台；`drafts/upstream/<名>` 两层也保留），
# 仓外（--series 指到 /tmp 之类）用 basename。
series_label() {
	case "$1" in
		"$ROOT"/*) printf '%s\n' "${1#"$ROOT"/}" ;;
		*)         printf '%s\n' "$(basename "$1")" ;;
	esac
}

collect_series() {
	local d r seen=" "
	if [ "${#EXPLICIT_SERIES[@]}" -gt 0 ]; then
		for d in "${EXPLICIT_SERIES[@]}"; do
			[ -d "$d" ] || die_env "--series 给的目录不存在: $d"
			SERIES_LIST+=("$(readlink -f "$d")")
			done
		return 0
	fi
	# 深度 1 与 2 两层都算：`<topic>/drafts/upstream/<系列>/` 这种嵌套里的补丁才是现役副本，
	# 只扫 depth=1 会把它整批漏掉。只收「真有 *.patch 或 BASELINE.tsv」的目录：空壳不算系列。
	while IFS= read -r r; do
		[ -n "$r" ] || continue
		# 显式根可能带尾斜杠、重复或经符号链接；先规范化再找系列，避免同一物理目录
		# 以不同路径形态进入 SERIES_LIST（重复系列/双斜杠标签）。
		if [ -d "$r" ]; then r="$(readlink -f "$r")"; fi
		while IFS= read -r d; do
			[ -n "$d" ] || continue
			if [ -d "$d" ]; then d="$(readlink -f "$d")"; fi
			case "$seen" in *" $d "*) continue ;; esac
			seen="$seen$d "
			if [ -n "$(find "$d" -maxdepth 1 \( -name '*.patch' -o -name 'BASELINE.tsv' \) -print -quit)" ]; then
				SERIES_LIST+=("$d")
			fi
		done < <(find "$r" -mindepth 1 -maxdepth 2 -type d | sort)
	done < <(series_roots)
	[ "${#SERIES_LIST[@]}" -gt 0 ] || die_env "系列根下没有找到任何系列目录（找过的根: $(series_roots | paste -sd '、' -)）"
}

check() {
	RUN_START="$(date +%s)"
	collect_series
	mkdir -p "$DOWNLOAD_DIR"
	hr
	say "上游件基线漂移门（recorded vs 目标树当前 blob）"
	say " 系列根: $(series_roots | paste -sd '、' -)   默认树: $DEFAULT_TREE   总超时: ${MAX_SECONDS}s"
	hr
	tsv "$(printf 'series\tfile\ttree_ref\trecorded\tcurrent\tverdict')"
	local d name n_rec=0
	for d in "${SERIES_LIST[@]}"; do
		name="$(series_label "$d")"
		if ! records_for_dir "$d"; then
			if [ "${#EXPLICIT_SERIES[@]}" -gt 0 ]; then
				# 显式点名却没有记录 = 不可核，不是「跳过」
				tsv "$(printf '%s\t-\t%s\t-\t-\tunverified:no-record' "$name" "$DEFAULT_TREE")"
				COUNT_UNV=$((COUNT_UNV + 1))
				UNV_NOTES+=("$name=-=no-record")
				UNV_SERIES+=("$name")
			fi
			continue
		fi
		n_rec=$((n_rec + 1))
		local f tree
		for f in "${REC_ORDER[@]}"; do
			tree="${REC_TREE[$f]:-}"
			[ -n "$tree" ] || tree="$DEFAULT_TREE"
			emit_row "$name" "$f" "${REC_BLOB[$f]}" "$tree"
		done
	done

	TOTAL=$((COUNT_SAME + COUNT_DRIFT + COUNT_UNV))
	hr
	say "汇总: 系列 $n_rec / 行 $TOTAL = same+new $COUNT_SAME | drift/gone $COUNT_DRIFT | unverified $COUNT_UNV"
	if [ "$COUNT_DRIFT" -gt 0 ]; then
		say " 需 rebase（drift/gone）:"
		local x
		for x in "${DRIFT_SERIES[@]}"; do say "   - $x"; done
	fi
	if [ "${#GONE_FILES[@]}" -gt 0 ]; then
		# 某个系列的全部文件在上游都不存在 ⇒ 它记的 pre-image 不是内核上游（自带前像：我们自己的
		# payload 树，或 patches/upstream 里混着的 userland 系列）。这些行照样算 drift（不许绿），
		# 但必须点名，否则会被读成「内核上游把文件删了」。
		local -a flagged=()
		local nm
		for nm in "${SERIES_LIST[@]}"; do
			nm="$(series_label "$nm")"
			if [ "${SER_ROWS[$nm]:-0}" -gt 0 ] && [ "${SER_GONE[$nm]:-0}" = "${SER_ROWS[$nm]:-0}" ]; then
				flagged+=("$nm")
			fi
		done
		if [ "${#flagged[@]}" -gt 0 ]; then
			say " 提示: 下列系列「全部文件在上游均不存在」⇒ 记录的前像不是内核上游（自带前像 / userland 系列）;"
			say "       要对着它们自己的树核，请在各自 BASELINE.tsv 里 pin tree_ref: ${flagged[*]}"
		fi
	fi
	if [ "$COUNT_UNV" -gt 0 ]; then
		say " 不可核（不是绿，重跑或换树再判）:"
		local y
		for y in "${UNV_NOTES[@]}"; do say "   - $y"; done
	fi
	hr
	if [ "$COUNT_DRIFT" -gt 0 ]; then
		say "VERDICT: DRIFT（rc=1）—— 上列系列原样重投会被拒/冲突，先 rebase 再谈可发"
		return 1
	fi
	if [ "$COUNT_UNV" -gt 0 ]; then
		say "VERDICT: UNVERIFIABLE（rc=2）—— 有 $COUNT_UNV 行没判到，本门不给绿"
		return 2
	fi
	say "VERDICT: NO-DRIFT（rc=0）—— $TOTAL 行 pre-image 全部与目标树一致"
	return 0
}

# ---------------------------------------------------------------- --write-baseline

write_baseline() {
	local dir="$1" out name
	[ -d "$dir" ] || die_env "--write-baseline 给的目录不存在: $dir"
	dir="$(readlink -f "$dir")"
	name="$(basename "$dir")"
	RUN_START="$(date +%s)"
	mkdir -p "$DOWNLOAD_DIR"
	records_for_dir "$dir" || die_env "$name 里既无 BASELINE.tsv 也无 index 行 ⇒ 没文件可写"
	# 先全部取到内存，一枚不可核就整张表放弃：半张基线比没有基线更危险
	local -a lines=()
	local f tree blob
	for f in "${REC_ORDER[@]}"; do
		tree="${REC_TREE[$f]:-}"
		[ -n "$tree" ] || tree="$DEFAULT_TREE"
		fetch_blob "$tree" "$f"
		if [ "$FB_STATUS" != ok ]; then
			say "ABORT: $name:$f 不可核（${FB_NOTE}）⇒ 不写 BASELINE.tsv（避免半张表冒充基线）"
			return 2
		fi
		blob="$FB_BLOB"
		lines+=("$(printf '%s\t%s\t%s' "$f" "$tree" "$blob")")
	done
	out="$dir/BASELINE.tsv"
	{
		printf '# %s 基线记录（%s 生成）\n' "$name" "$(date -u +%Y-%m-%dT%H:%MZ)"
		printf '# 格式: file<TAB>tree_ref<TAB>blob_id（blob_id = 生成时刻目标树里的 blob）\n'
		printf '# 由 kernel/upstream/scripts/upstream-blob-drift.sh --write-baseline 写；手工改前先跑 --check 对照\n'
		printf '%s\n' "${lines[@]}" | sort
	} > "$out" || die_env "写 $out 失败"
	say "WROTE $out（${#lines[@]} 行，$(sha256sum "$out" | cut -d' ' -f1)）"
	return 0
}

# ---------------------------------------------------------------- --self-test

# 自检必须证明「门会红」：用 /tmp 里的两个本地 git 仓（= 上游树 + 两个系列目录）构造
# drift / same / 不可核 三个样本，三条断言各打印一行。
# 本地树走 `local:<repo>@<branch>`（与生产同一条 fetch_blob 路径，只是不走网络）。
self_test() {
	local T="$SELFTEST_ROOT" up same drift other
	rm -rf "$T"; mkdir -p "$T"
	up="$T/upstream"; same="$T/series-same"; drift="$T/series-drift"
	git -C "$T" init -q upstream 2>/dev/null || { mkdir -p "$up"; git -C "$up" init -q; }
	git -C "$up" checkout -q -b master 2>/dev/null || true
	git -C "$up" config user.email selftest@localhost
	git -C "$up" config user.name  selftest
	printf 'int a(void) { return 1; }\n' > "$up/a.c"
	printf 'void b(void) {}\n'           > "$up/b.c"
	git -C "$up" add -A >/dev/null && git -C "$up" commit -qm base
	local blob_old
	blob_old="$(git -C "$up" rev-parse master:a.c)"
	printf 'int a(void) { return 2; }\n' > "$up/a.c"     # 上游动了 a.c
	git -C "$up" commit -qam drift
	local blob_new
	blob_new="$(git -C "$up" rev-parse master:a.c)"
	[ "$blob_old" != "$blob_new" ] || die_env "自检构造失败：两次 commit 的 blob 相同"

	# 系列目录 = 只有 BASELINE.tsv 的最小形态（本门不要求有 *.patch 才能核）
	mkdir -p "$same" "$drift"
	printf 'a.c\tlocal:%s@master\t%s\n' "$up" "$blob_new" > "$same/BASELINE.tsv"
	printf 'b.c\tlocal:%s@master\t%s\n' "$up" "$(git -C "$up" rev-parse master:b.c)" >> "$same/BASELINE.tsv"
	printf 'a.c\tlocal:%s@master\t%s\n' "$up" "$blob_old" > "$drift/BASELINE.tsv"

	hr
	say "[self-test] 上游仓 $up  master:a.c 旧=$blob_old 现=$blob_new"
	say "[self-test 1/3] 一致样本 $same 期望 rc=0"
	local rc1=0 rc2=0 rc3=0 out
	out="$(bash "$SELF" --check --series "$same" 2>"$T/same.err")" || rc1=$?
	say "   实际 rc=$rc1"
	printf '%s\n' "$out" | sed 's/^/     | /' >&2
	say "   判定行: $(printf '%s\n' "$out" | awk -F'\t' 'NR>1{print $2"="$6}' | paste -sd' ')"
	grep -q 'unverified' <<<"$out" && [ "$rc1" = 0 ] && { say "   异常：一致样本里有 unverified 行"; rc1=99; }

	say "[self-test 2/3] 漂移样本 $drift（记录旧 blob）期望 rc=1"
	out="$(bash "$SELF" --check --series "$drift" 2>"$T/drift.err")" || rc2=$?
	say "   实际 rc=$rc2"
	printf '%s\n' "$out" | sed 's/^/     | /' >&2
	say "   判定行: $(printf '%s\n' "$out" | awk -F'\t' 'NR>1{print $6}')"
	grep -q 'VERDICT: DRIFT' "$T/drift.err" || { say "   异常：stderr 没有 VERDICT: DRIFT"; rc2=99; }

	say "[self-test 3/3] 不可核样本（树没登记）期望 rc=2"
	printf 'a.c\tnosuch-tree@master\t%s\n' "$blob_new" > "$drift/BASELINE.tsv.tmp"
	mkdir -p "$T/series-unv"; mv "$drift/BASELINE.tsv.tmp" "$T/series-unv/BASELINE.tsv"
	out="$(bash "$SELF" --check --series "$T/series-unv" 2>"$T/unv.err")" || rc3=$?
	say "   实际 rc=$rc3"
	printf '%s\n' "$out" | sed 's/^/     | /' >&2
	say "   判定行: $(printf '%s\n' "$out" | awk -F'\t' 'NR>1{print $6}')"

	hr
	local ok=1
	printf 'ASSERT 一致样本 => rc=0 : %s (rc=%s)\n' "$([ "$rc1" = 0 ] && echo PASS || echo FAIL)" "$rc1" >&2
	printf 'ASSERT 漂移样本 => rc=1 : %s (rc=%s)\n' "$([ "$rc2" = 1 ] && echo PASS || echo FAIL)" "$rc2" >&2
	printf 'ASSERT 不可核   => rc=2 : %s (rc=%s)\n' "$([ "$rc3" = 2 ] && echo PASS || echo FAIL)" "$rc3" >&2
	[ "$rc1" = 0 ] && [ "$rc2" = 1 ] && [ "$rc3" = 2 ] || ok=0
	hr
	if [ "$ok" = 1 ]; then
		say "SELF-TEST PASS：三条断言全中（会红、会绿、不可核不给绿）"
		return 0
	fi
	say "SELF-TEST FAIL：期望 0/1/2，实际 $rc1/$rc2/$rc3（样本留在 $T）"
	return 1
}

# ---------------------------------------------------------------- 参数

MODE=""
declare -a EXPLICIT_SERIES=()
MAX_SECONDS="$DEFAULT_MAX_SECONDS"
WRITE_SERIES=""
RUN_START=0
declare -a SERIES_LIST=() DRIFT_SERIES=() UNV_NOTES=() UNV_SERIES=() GONE_FILES=()
COUNT_SAME=0 COUNT_DRIFT=0 COUNT_UNV=0 TOTAL=0
TR_KIND="" TR_TARGET="" TR_BRANCH=""
FB_STATUS="" FB_BLOB="" FB_NOTE=""

[ "$#" -gt 0 ] || usage
while [ "$#" -gt 0 ]; do
	case "$1" in
		--check) MODE=check; shift ;;
		--self-test) MODE=selftest; shift ;;
		--write-baseline)
			[ "$#" -ge 2 ] || die_env "--write-baseline 需要系列目录"
			MODE=write-baseline; WRITE_SERIES="$2"; shift 2 ;;
		--series)
			[ "$#" -ge 2 ] || die_env "--series 需要目录"
			EXPLICIT_SERIES+=("$2"); shift 2 ;;
		--tree)
			[ "$#" -ge 2 ] || die_env "--tree 需要 <tree>@<branch>"
			DEFAULT_TREE="$2"; shift 2 ;;
		--max-seconds)
			[ "$#" -ge 2 ] || die_env "--max-seconds 需要整数"
			MAX_SECONDS="$2"; shift 2 ;;
		--quiet) shift ;;   # 兼容：诊断行本来就只走 stderr
		-h|--help) usage ;;
		*) die_env "未知参数 $1（--help 看用法）" ;;
	esac
done
case "$MAX_SECONDS" in ''|*[!0-9]*) die_env "--max-seconds 必须是正整数" ;; esac
[ "$MAX_SECONDS" -gt 0 ] || die_env "--max-seconds 必须是正整数"
[ -n "$MODE" ] || die_env "缺动作（--check / --write-baseline / --self-test）"

preflight_tools
rc=0
case "$MODE" in
	selftest)      self_test || rc=$? ;;
	check)         check || rc=$? ;;
	write-baseline) write_baseline "$WRITE_SERIES" || rc=$? ;;
esac
exit "$rc"
