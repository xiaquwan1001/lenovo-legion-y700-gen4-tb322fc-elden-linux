#!/bin/sh
# elden-crash-rotate.sh — 按「保留最近 N 份」+「/var/crash 总量上限 MB」裁剪 kdump dump
#   （T134 ② kdump 的欠账①：每次 panic 在 /var/crash 落 ~190 MB，此前只能人工清理）
#
# 真源 = packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh（设备上勿手改）。
# 装卸由 services.tsv 的 elden-crash-rotate 服务（oneshot，render.py 生成）+ extra 里的
# elden-crash-rotate.timer（每日一次 + 开机 5 min 后）驱动；详见 reports/crash-rotation-20261214.md。
#
# 判据（双轨，任一触发即裁，全部只删「本脚本认识的」dump 件）：
#   ① 份数：每组 dump 按文件名里的 TS token（`YYYYmmddTHHMMSSZ`）**降序**排，只保留最新 N 组；
#   ② 体量：/var/crash 的**表观大小**总和超过 CAP_MB 时，从**最老**的组开始删，直到 ≤ 上限。
#   ⇒ 两组都先按**文件名 TS**排序，不用 mtime（同秒多组时 mtime 无法分先后，见 PITFALLS #931）。
#
# 安全（防误删）：只删 basename 匹配 `dmesg-kdump-*.txt` / `kdump-*.meta` / `vmcore*` 的件；
#   `kdump_lock`、`core.*`、`.kdump-rehearse-*`、`.init-*` 等一律不碰；同 TS 的 dmesg/meta/vmcore
#   视为一组**同删**。**默认 dry-run**，只有 `--apply` 才真删。
#
# 用法：
#   elden-crash-rotate.sh [--dir DIR] [--keep N] [--cap-mb M] [--apply] [--json]
#   elden-crash-rotate.sh --selftest          # 四例夹具自检（不碰 /var/crash）
# 退出码：0 = 正常（含「目录不存在」「无候选」）；2 = 参数非法（不删任何东西）；1 = 运行期错误。
# 目录不存在时 rc=0 立即退出（等价 systemd 的 ConditionPathIsDirectory=/var/crash）。
set -u

PROG=elden-crash-rotate
TAB=$(printf '\t')

KEEP=${KEEP:-5}
CAP_MB=${CAP_MB:-2048}
DIR=${CRASH_DIR:-/var/crash}
APPLY=0
JSON=0
MODE=run

say() { printf '[%s] %s\n' "$PROG" "$*"; }
err() { printf '[%s] ERROR: %s\n' "$PROG" "$*" >&2; }

usage() {
	cat <<EOF
用法: $0 [--dir DIR] [--keep N] [--cap-mb M] [--apply] [--json]
       $0 --selftest
默认 dry-run；--apply 才真删。目录不存在时 rc=0 直接退出。
EOF
}

is_uint() {
	case "${1:-}" in
	'' | *[!0-9]*) return 1 ;;
	*) return 0 ;;
	esac
}

parse_args() {
	while [ $# -gt 0 ]; do
		case "$1" in
		--apply) APPLY=1 ;;
		--json) JSON=1 ;;
		--selftest) MODE=selftest ;;
		--keep) KEEP=${2:-}; shift ;;
		--keep=*) KEEP=${1#*=} ;;
		--cap-mb) CAP_MB=${2:-}; shift ;;
		--cap-mb=*) CAP_MB=${1#*=} ;;
		--dir) DIR=${2:-}; shift ;;
		--dir=*) DIR=${1#*=} ;;
		-h | --help) usage; exit 0 ;;
		*)
			err "未知参数: $1"
			usage >&2
			exit 2
			;;
		esac
		shift
	done
}

# 表观大小（字节）。**不要用 du**：sparse 文件 du 只算已分配块（能是 0），
# 而 dump 的「占多少」要按表观大小判（PITFALLS #931）。wc -c 读的是 st_size。
fsize() { wc -c <"$1" 2>/dev/null | tr -d ' \t'; }

bytes_to_mb() { awk -v b="${1:-0}" 'BEGIN{ printf "%.1f", b/1048576 }'; }

# ---------------------------------------------------------------- 主流程
run_rotate() {
	if ! is_uint "$KEEP" || [ "$KEEP" -le 0 ]; then
		err "keep 必须是正整数，实际 '$KEEP'（拒绝当 0 静默处理）"
		return 2
	fi
	if ! is_uint "$CAP_MB" || [ "$CAP_MB" -le 0 ]; then
		err "cap-mb 必须是正整数，实际 '$CAP_MB'"
		return 2
	fi
	if [ ! -d "$DIR" ]; then
		say "skip: $DIR 不存在（等价 ConditionPathIsDirectory=/var/crash）"
		return 0
	fi

	TMPD=$(mktemp -d) || {
		err "mktemp 失败"
		return 1
	}
	trap 'rm -rf "$TMPD"' EXIT HUP INT TERM
	map="$TMPD/map"   # key \t path \t size
	sel="$TMPD/sel"   # key \t idx \t group_size \t reason
	fin="$TMPD/fin"   # key \t idx \t group_size \t final_reason
	capdel="$TMPD/capdel"
	: >"$map"
	: >"$sel"
	: >"$fin"
	: >"$capdel"

	# 1) 枚举候选件 → 按文件名 TS 归组
	for f in "$DIR"/dmesg-kdump-*.txt "$DIR"/kdump-*.meta "$DIR"/vmcore*; do
		[ -f "$f" ] || continue
		n=${f##*/}
		key=
		case "$n" in
		dmesg-kdump-*.txt) key=${n#dmesg-kdump-}; key=${key%.txt} ;;
		kdump-*.meta) key=${n#kdump-}; key=${key%.meta} ;;
		vmcore-kdump-*) key=${n#vmcore-kdump-} ;;
		vmcore*) key="#$n" ;; # 无 TS 的裸 vmcore：自成一组，按名字排
		*) continue ;;
		esac
		printf '%s\t%s\t%s\n' "$key" "$f" "$(fsize "$f")" >>"$map"
	done

	# 2) 每组的表观大小 + 全目录表观总量
	total_all=$(find "$DIR" -maxdepth 1 -type f -exec wc -c {} + 2>/dev/null |
		awk '$NF != "total" { s += $1 } END { printf "%d", s + 0 }')
	cap_bytes=$(awk -v m="$CAP_MB" 'BEGIN { printf "%d", m * 1024 * 1024 }')

	# 3) 按文件名 TS 降序（最新在前）排组 → 份数判据
	idx=0
	for key in $(cut -f1 "$map" | sort -ur); do
		g=$(awk -F'\t' -v k="$key" '$1 == k { s += $3 } END { printf "%d", s + 0 }' "$map")
		if [ "$idx" -ge "$KEEP" ]; then reason=count; else reason=keep; fi
		printf '%s\t%s\t%s\t%s\n' "$key" "$idx" "$g" "$reason" >>"$sel"
		idx=$((idx + 1))
	done

	# 4) 体量判据：超出部分从最老的「keep」组开始删
	rem=$(awk -v t="$total_all" -v c="$cap_bytes" 'BEGIN { printf "%d", t - c }')
	if [ "$rem" -gt 0 ]; then
		# 已被份数判据删掉的组也算进「已腾出」，先扣掉它们再决定还要删多少
		freed_so_far=$(awk -F'\t' '$4 == "count" { s += $3 } END { printf "%d", s + 0 }' "$sel")
		still=$(awk -v n="$rem" -v f="$freed_so_far" 'BEGIN { printf "%d", n - f }')
		if [ "$still" -gt 0 ]; then
			awk -F'\t' '$4 == "keep" { print $2"\t"$1"\t"$3 }' "$sel" |
				sort -t"$TAB" -k1,1nr >"$TMPD/keep_desc"
			add=0
			while IFS="$TAB" read -r _i k g; do
				[ "$add" -ge "$still" ] && break
				printf '%s\n' "$k" >>"$capdel"
				add=$((add + g))
			done <"$TMPD/keep_desc"
		fi
	fi

	# 5) 合并最终判据
	while IFS="$TAB" read -r key i g reason; do
		if [ "$reason" = count ]; then
			fr=count
		elif grep -qxF "$key" "$capdel" 2>/dev/null; then
			fr=size
		else
			fr=keep
		fi
		printf '%s\t%s\t%s\t%s\n' "$key" "$i" "$g" "$fr" >>"$fin"
	done <"$sel"

	emit_report
	st=$?

	# 6) 执行删除（仅 --apply）
	del_groups=0
	del_bytes=0
	if [ "$APPLY" = 1 ]; then
		while IFS="$TAB" read -r key i g fr; do
			[ "$fr" = keep ] && continue
			awk -F'\t' -v k="$key" '$1 == k { print $2 }' "$map" |
				while IFS= read -r p; do
					bn=${p##*/}
					case "$bn" in
					dmesg-kdump-*.txt | kdump-*.meta | vmcore*) rm -f -- "$p" ;;
					esac
				done
			del_groups=$((del_groups + 1))
			del_bytes=$((del_bytes + g))
		done <"$fin"
		say "applied: 删除 $del_groups 组，释放 $(bytes_to_mb "$del_bytes") MiB"
	fi
	return $st
}

emit_report() {
	if [ "$APPLY" = 1 ]; then guard=apply; else guard=dry-run; fi
	if [ "$JSON" = 1 ]; then
		printf '{"dir":"%s","keep":%s,"cap_mb":%s,"mode":"%s","total_bytes":%s,"groups":[' \
			"$DIR" "$KEEP" "$CAP_MB" "$guard" "$total_all"
		first=1
		while IFS="$TAB" read -r key i g fr; do
			[ "$first" = 1 ] || printf ','
			first=0
			files=$(awk -F'\t' -v k="$key" '$1 == k { printf "%s\"%s\"", sep, $2; sep = "," }' "$map")
			printf '{"ts":"%s","idx":%s,"size_bytes":%s,"action":"%s","files":[%s]}' \
				"$key" "$i" "$g" "$( [ "$fr" = keep ] && echo keep || echo delete )" "$files"
		done <"$fin"
		printf ']}\n'
		return 0
	fi
	printf '# %s dir=%s keep=%s cap_mb=%s mode=%s total=%s MiB\n' \
		"$PROG" "$DIR" "$KEEP" "$CAP_MB" "$guard" "$(bytes_to_mb "$total_all")"
	printf '%-24s %10s %-7s %-6s %s\n' TS SIZE_MiB ACTION REASON FILES
	while IFS="$TAB" read -r key i g fr; do
		case "$fr" in
		keep) act=keep ;;
		count) act=DELETE ;;
		size) act=DELETE ;;
		*) act=? ;;
		esac
		files=$(awk -F'\t' -v k="$key" '$1 == k { printf "%s%s", sep, $2; sep = "," }' "$map")
		printf '%-24s %10s %-7s %-6s %s\n' "$key" "$(bytes_to_mb "$g")" "$act" "$fr" "$files"
	done <"$fin"
	return 0
}

# ---------------------------------------------------------------- selftest
# 四例夹具：不碰真 /var/crash，用 mktemp + sparse 假 190 MB 件。
BYTES_190M=199229440 # 190 * 1024 * 1024（vmcore 的主体）
DMESG_BYTES=235520  # ≈0.23 MiB，与实测 dmesg-kdump-*.txt（227–229 KiB）同量级
META_BYTES=1024     # kdump-*.meta 只有几行，留 1 KiB 占位

mk_sparse() { # $1=路径 $2=字节数（sparse，不占真磁盘）
	if command -v truncate >/dev/null 2>&1; then
		truncate -s "$2" "$1"
	else
		dd if=/dev/zero of="$1" bs=1 count=0 seek="$2" 2>/dev/null
	fi
}

mk_group() { # $1=目录 $2=TS
	mk_sparse "$1/dmesg-kdump-$2.txt" "$DMESG_BYTES"
	mk_sparse "$1/kdump-$2.meta" "$META_BYTES"
	mk_sparse "$1/vmcore-kdump-$2" "$BYTES_190M"
}

st_fails=0
st_ok() { printf '  ok    %s\n' "$*"; }
st_bad() {
	printf '  FAIL  %s\n' "$*"
	st_fails=$((st_fails + 1))
}
st_eq() { # $1=期望 $2=实际 $3=说明
	if [ "$1" = "$2" ]; then st_ok "$3 ($2)"; else st_bad "$3：期望 '$1' 实际 '$2'"; fi
}

selftest() {
	SELF=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/$(basename -- "$0")
	R=$(mktemp -d) || {
		err "selftest: mktemp 失败"
		return 1
	}
	trap 'rm -rf "$R"' EXIT HUP INT TERM
	printf '== elden-crash-rotate selftest ==\n'

	# (a) 5 组 × ≈190 MB，保留 2 组 → 只剩最新 2 组，且 dmesg/meta/vmcore 三件配套
	d="$R/a"
	mkdir -p "$d"
	for n in 1 2 3 4 5; do mk_group "$d" "2026010${n}T000000Z"; done
	sh "$SELF" --dir "$d" --keep 2 --cap-mb 100000 --apply >/dev/null 2>&1
	rc=$?
	st_eq 0 "$rc" "a. rc=0"
	nd=$(find "$d" -maxdepth 1 -name 'dmesg-kdump-*.txt' | wc -l | tr -d ' ')
	nm=$(find "$d" -maxdepth 1 -name 'kdump-*.meta' | wc -l | tr -d ' ')
	nv=$(find "$d" -maxdepth 1 -name 'vmcore-kdump-*' | wc -l | tr -d ' ')
	st_eq 2 "$nd" "a. dmesg 剩 2 份"
	st_eq 2 "$nm" "a. meta 剩 2 份"
	st_eq 2 "$nv" "a. vmcore 剩 2 份"
	# 剩的必须是最新两组（04、05），且每组三件都在
	got=$(for p in "$d"/dmesg-kdump-*.txt; do [ -e "$p" ] && basename "$p"; done | sort | tr '\n' ' ')
	st_eq "dmesg-kdump-20260104T000000Z.txt dmesg-kdump-20260105T000000Z.txt " "$got" "a. 保留的正是最新 2 组"
	allthree=1
	for ts in 20260104T000000Z 20260105T000000Z; do
		for p in "dmesg-kdump-$ts.txt" "kdump-$ts.meta" "vmcore-kdump-$ts"; do
			[ -f "$d/$p" ] || allthree=0
		done
	done
	st_eq 1 "$allthree" "a. 保留组的 dmesg/meta/vmcore 三件配套齐全"
	# 释放量：3 组 × (190 MiB vmcore + 0.23 MiB dmesg + 1 KiB meta) 的表观大小
	freed_a=$((3 * (BYTES_190M + DMESG_BYTES + META_BYTES)))
	printf '  info  a. 释放(表观) = %s MiB（3 组 × ≈190 MiB）\n' "$(bytes_to_mb "$freed_a")"

	# (b) 体量超限 → 只按最老优先删（keep 很大，单靠 cap 触发）
	d="$R/b"
	mkdir -p "$d"
	for n in 1 2 3 4; do mk_group "$d" "2026020${n}T000000Z"; done
	# 4 组约 761 MiB；cap 500 MiB ⇒ 从最老删：删 01/02 后剩 03+04（≈380 MiB）≤500
	sh "$SELF" --dir "$d" --keep 10 --cap-mb 500 --apply >/dev/null 2>&1
	rc=$?
	st_eq 0 "$rc" "b. rc=0"
	got=$(for p in "$d"/dmesg-kdump-*.txt; do [ -e "$p" ] && basename "$p"; done | sort | tr '\n' ' ')
	st_eq "dmesg-kdump-20260203T000000Z.txt dmesg-kdump-20260204T000000Z.txt " "$got" "b. 超限按最老优先删：只剩最新 2 组"
	[ -f "$d/vmcore-kdump-20260204T000000Z" ] && st_ok "b. 最新组 vmcore 保留" || st_bad "b. 最新组 vmcore 被误删"
	[ ! -e "$d/vmcore-kdump-20260201T000000Z" ] && st_ok "b. 最老组 01 已删" || st_bad "b. 最老组 01 未删"
	[ ! -e "$d/vmcore-kdump-20260202T000000Z" ] && st_ok "b. 次老组 02 已删" || st_bad "b. 次老组 02 未删"

	# (c) 阴性对照：目录无候选 → 零改动、rc=0
	d="$R/c"
	mkdir -p "$d"
	: >"$d/kdump_lock"
	printf 'core\n' >"$d/core.12345"
	printf 'note\n' >"$d/notes.txt"
	before=$(for p in "$d"/* "$d"/.*; do [ -f "$p" ] && printf '%s %s\n' "${p##*/}" "$(wc -c <"$p")"; done 2>/dev/null | sort)
	sh "$SELF" --dir "$d" --apply >/dev/null 2>&1
	rc=$?
	after=$(for p in "$d"/* "$d"/.*; do [ -f "$p" ] && printf '%s %s\n' "${p##*/}" "$(wc -c <"$p")"; done 2>/dev/null | sort)
	st_eq 0 "$rc" "c. rc=0"
	if [ "$before" = "$after" ]; then st_ok "c. 零改动（kdump_lock/core.*/notes 未被碰）"; else st_bad "c. 目录被改动"; fi
	[ -e "$d/kdump_lock" ] && [ -e "$d/core.12345" ] && st_ok "c. kdump_lock 与 core.* 仍在" || st_bad "c. 保护件被删"

	# (d) 判别力：非法 keep（abc）必须非零退出且不删任何东西
	d="$R/d"
	mkdir -p "$d"
	for n in 1 2 3 4 5; do mk_group "$d" "2026030${n}T000000Z"; done
	n_before=$(find "$d" -type f | wc -l | tr -d ' ')
	sh "$SELF" --dir "$d" --keep abc --apply >/dev/null 2>&1
	rc=$?
	n_after=$(find "$d" -type f | wc -l | tr -d ' ')
	[ "$rc" -ne 0 ] && st_ok "d. 非法 keep 非零退出（rc=$rc）" || st_bad "d. 非法 keep 竟 rc=0"
	st_eq "$n_before" "$n_after" "d. 非法 keep 不删任何件"
	# 附带：非法 cap-mb 也拒绝
	sh "$SELF" --dir "$d" --cap-mb xyz --apply >/dev/null 2>&1
	[ $? -ne 0 ] && st_ok "d. 非法 cap-mb 非零退出" || st_bad "d. 非法 cap-mb 竟 rc=0"
	n_after2=$(find "$d" -type f | wc -l | tr -d ' ')
	st_eq "$n_before" "$n_after2" "d. 非法 cap-mb 不删任何件"

	if [ "$st_fails" = 0 ]; then
		printf '== selftest: PASS（四例全 ok）==\n'
		return 0
	fi
	printf '== selftest: FAIL（%s 项）==\n' "$st_fails"
	return 1
}

# ---------------------------------------------------------------- 入口
parse_args "$@"
if [ "$MODE" = selftest ]; then
	selftest
	exit $?
fi
run_rotate
exit $?
