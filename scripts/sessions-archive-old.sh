#!/bin/bash
# sessions-archive-old.sh — 把 `.pi/sessions/` 里 **N 天以前**的会话轨迹归档成一件 tar.zst（2026-12-12 立）。
#
# 为什么有它（用户指令 2026-12-12：**会话记录归档 7 天以前的**）
#   2026-12-12 现查：`.pi/sessions/` = **1.2 GiB / 294 个 .jsonl + 128 个会话目录**（+ subagent-artifacts 206 MiB）。
#   它是 pi 的运行轨迹（`.gitignore` 排除、不入库），但也是云盘 T3-sessions 的备份源 ⇒ 不能直接删。
#   归档 = 打成一件 `archive/pi-sessions/<stamp>-lt<边界>.tar.zst` + 逐件账 + 恢复命令；**先验后删**。
#
# 用法
#   scripts/sessions-archive-old.sh                 # dry-run（默认 7 天）：只打印将被归档的件数/大小
#   scripts/sessions-archive-old.sh --days 7
#   scripts/sessions-archive-old.sh --apply         # 真归档：tar→zstd→zstd -t→清单→三关全过才删原件
#   scripts/sessions-archive-old.sh --selftest      # 6 条阴控（假目录，绝不碰真 .pi/sessions）
#   scripts/sessions-archive-old.sh --no-subagent   # 不纳入 subagent-artifacts/（默认纳入，按 mtime 判）
#
# 判据（三关全过才删原件；任一不过 ⇒ 保留原件并 rc=1）
#   ① 压缩件 `zstd -t` 通过；② tar 清单条数 ≥ 顶层件数；③ 清单 + MANIFEST.tsv 落盘（含 sha256/大小/恢复命令）。
# 边界口径：**按文件名里的日期**（`2026-12-05T...jsonl` / `2026-12-05T...<uuid>/`），不看 mtime（checkout 会重置）。
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
ROOT_SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"

SESS_DEFAULT="$PWD/.pi/sessions"
DEST_DEFAULT="$PWD/archive/pi-sessions"
DAYS=7
INCLUDE_SUBAGENT=1   # subagent-artifacts/ 没有日期前缀 ⇒ 按 mtime 判（用户 2026-12-12：一样保留 7 天）
ZSTD_BIN="${ZSTD_BIN:-zstd}"   # 测试钩子：selftest K5 用它模拟「机器上没有 zstd」
APPLY=0
SELFTEST=0
DRYRUN_LIST=0
while [ $# -gt 0 ]; do
	case "$1" in
	-h|--help) sed -n '2,20p' "$0"; exit 0 ;;
	--selftest) SELFTEST=1 ;;
	--apply) APPLY=1 ;;
	--dryrun-list) DRYRUN_LIST=1 ;;
	--no-subagent) INCLUDE_SUBAGENT=0 ;;
	--days) DAYS="${2:?--days 需要数字}"; shift ;;
	--days=*) DAYS="${1#--days=}" ;;
	*) echo "sessions-archive-old: 未知参数 $1（--apply / --days N / --selftest）" >&2; exit 2 ;;
	esac
	shift
done

SESS="${SESS_DIR:-$SESS_DEFAULT}"
DEST="${DEST_DIR:-$DEST_DEFAULT}"
BOUNDARY="${BOUNDARY:-$(date -d "$DAYS days ago" +%F 2>/dev/null)}"
BOUNDARY_EPOCH=$(date -d "$BOUNDARY" +%s 2>/dev/null || echo 0)

# ---- 选件：会话件按文件名前缀日期 < BOUNDARY；subagent-artifacts/ 按 mtime < 边界日 00:00 ----
_old_list() {
	local e b d
	[ -d "$SESS" ] || return 0
	for e in "$SESS"/*; do
		[ -e "$e" ] || continue
		b=$(basename "$e")
		case "$b" in subagent-artifacts) continue ;; esac
		d="${b:0:10}"
		case "$d" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) continue ;; esac
		[ "$d" \< "$BOUNDARY" ] && printf '%s\n' "$b"
	done
	# subagent-artifacts/：文件名是 uuid、无日期 ⇒ 按 mtime（构件 mtime 由产出时刻决定，不被 checkout 重置）
	if [ "$INCLUDE_SUBAGENT" = 1 ] && [ -d "$SESS/subagent-artifacts" ]; then
		local e2 b2 m2
		for e2 in "$SESS/subagent-artifacts"/*; do
			[ -e "$e2" ] || continue
			b2=$(basename "$e2")
			case "$b2" in .last-cleanup) continue ;; esac
			m2=$(stat -c %Y "$e2" 2>/dev/null || echo 0)
			[ "$m2" -lt "$BOUNDARY_EPOCH" ] && printf 'subagent-artifacts/%s\n' "$b2"
		done
	fi
}

if [ "$SELFTEST" = 1 ]; then
	printf '== sessions-archive-old --selftest（假目录，不碰真 .pi/sessions）==\n'
	T=$(mktemp -d) || exit 2
	trap 'rm -rf "$T"' EXIT INT TERM
	mkdir -p "$T/.pi/sessions/2026-01-01T00-00-00-000Z_a" "$T/.pi/sessions/2099-01-01T00-00-00-000Z_b" "$T/archive/pi-sessions"
	printf '{"old":1}\n' > "$T/.pi/sessions/2026-01-01T00-00-00-000Z_a/x.jsonl"
	printf '{"old":2}\n' > "$T/.pi/sessions/2026-01-01T00-00-00-001Z_o.jsonl"
	printf '{"new":1}\n' > "$T/.pi/sessions/2099-01-01T00-00-00-002Z_n.jsonl"
	printf '{"new":2}\n' > "$T/.pi/sessions/2099-01-01T00-00-00-000Z_b/y.jsonl"
	mkdir -p "$T/.pi/sessions/subagent-artifacts"
	printf 'old\n' > "$T/.pi/sessions/subagent-artifacts/old_worker_output.md"
	printf 'new\n' > "$T/.pi/sessions/subagent-artifacts/new_worker_output.md"
	touch -d '2026-01-01' "$T/.pi/sessions/subagent-artifacts/old_worker_output.md"
	_env() { SESS_DIR="$T/.pi/sessions" DEST_DIR="$T/archive/pi-sessions" BOUNDARY=2026-12-05 "$ROOT_SELF" "$@"; }
	_rc=0
	_list=$(_env --dryrun-list 2>/dev/null)
	if printf '%s' "$_list" | grep -q '2026-01-01T00-00-00-000Z_a' \
	   && printf '%s' "$_list" | grep -q '2026-01-01T00-00-00-001Z_o.jsonl' \
	   && ! printf '%s' "$_list" | grep -q '2099-01-01'; then
		printf '  [ok]   K1 边界筛选：旧件（目录 + jsonl）入选、新件不入选\n'
	else
		printf '  [FAIL] K1 边界筛选不对：%s\n' "$_list"; _rc=1
	fi
	if _env --apply >/dev/null 2>&1; then
		if [ ! -e "$T/.pi/sessions/2026-01-01T00-00-00-000Z_a" ] && [ -e "$T/.pi/sessions/2099-01-01T00-00-00-002Z_n.jsonl" ]; then
			printf '  [ok]   K2 --apply：旧件已删、新件保留\n'
		else
			printf '  [FAIL] K2 --apply 后件状态不对\n'; _rc=1
		fi
	else
		printf '  [FAIL] K2 --apply 失败（假目录内）\n'; _rc=1
	fi
	_z=$(ls "$T"/archive/pi-sessions/*.tar.zst 2>/dev/null | head -1)
	if [ -n "${_z:-}" ] && timeout -k 5 60 zstd -t -q "$_z" >/dev/null 2>&1; then
		printf '  [ok]   K3 压缩件 zstd -t 通过（%s）\n' "$(basename "$_z")"
	else
		printf '  [FAIL] K3 压缩件缺失或 zstd -t 失败\n'; _rc=1
	fi
	if ls "$T"/archive/pi-sessions/MANIFEST*.tsv >/dev/null 2>&1 && [ -s "$T/archive/pi-sessions/ARCHIVES.tsv" ]; then
		printf '  [ok]   K4 MANIFEST + ARCHIVES 已落盘（逐件账 / sha256 / 恢复命令）\n'
	else
		printf '  [FAIL] K4 缺 MANIFEST 或 ARCHIVES\n'; _rc=1
	fi
	# K5：zstd 不在 PATH ⇒ 必须 rc≠0 且不删原件
	# 造一个「旧件仍在」的场景：先把它从压缩件解回来
	timeout -k 10 120 tar -xf "$_z" -C "$T/.pi/sessions" 2>/dev/null
	if ZSTD_BIN=/nonexistent/zstd SESS_DIR="$T/.pi/sessions" DEST_DIR="$T/archive/pi-sessions" BOUNDARY=2026-12-05 "$ROOT_SELF" --apply >/dev/null 2>&1; then
		printf '  [FAIL] K5 无 zstd 时应 rc≠0\n'; _rc=1
	elif [ -e "$T/.pi/sessions/2026-01-01T00-00-00-001Z_o.jsonl" ]; then
		printf '  [ok]   K5 无 zstd ⇒ rc≠0 且原件保留（不裸删）\n'
	else
		printf '  [FAIL] K5 无 zstd 却删了原件\n'; _rc=1
	fi
	# K6 subagent-artifacts 按 mtime：老件入选、新件不入选
	_sl=$(_env --dryrun-list 2>/dev/null | grep '^subagent-artifacts/' || true)
	if printf '%s' "$_sl" | grep -q 'old_worker_output.md' && ! printf '%s' "$_sl" | grep -q 'new_worker_output.md'; then
		printf '  [ok]   K6 subagent-artifacts 按 mtime：老件入选、新件不入选\n'
	else
		printf '  [FAIL] K6 subagent-artifacts mtime 判据不对：%s\n' "$_sl"; _rc=1
	fi
	[ "$_rc" -eq 0 ] && printf '  SELFTEST OK（6 条断言，全部在假目录内）\n'
	exit "$_rc"
fi

[ -n "$BOUNDARY" ] || { echo "sessions-archive-old: 算不出边界日期" >&2; exit 2; }
[ -d "$SESS" ] || { echo "sessions-archive-old: 无 $SESS" >&2; exit 2; }

mapfile -t OLD < <(_old_list)
if [ "$DRYRUN_LIST" = 1 ]; then
	printf '%s\n' "${OLD[@]+"${OLD[@]}"}"; exit 0
fi
if [ "${#OLD[@]}" -eq 0 ]; then
	echo "sessions-archive-old: 没有早于 $BOUNDARY 的会话件（无事可做）"
	exit 0
fi
_total=0
for b in "${OLD[@]}"; do
	_n=$(du -sb "$SESS/$b" 2>/dev/null | cut -f1)
	_total=$((_total + ${_n:-0}))
done
printf '== sessions-archive-old（边界 %s，%d 天）==\n' "$BOUNDARY" "$DAYS"
printf '  待归档 %d 件 / %.1f MiB → %s\n' "${#OLD[@]}" "$(awk -v t="$_total" 'BEGIN{printf "%.1f", t/1048576}')" "$DEST"
if [ "$APPLY" != 1 ]; then
	printf '  dry-run（未动盘）。真归档：%s --apply\n' "$0"
	for b in "${OLD[@]:0:8}"; do printf '    %s\n' "$b"; done
	[ "${#OLD[@]}" -gt 8 ] && printf '    … 另有 %d 件\n' "$((${#OLD[@]} - 8))"
	exit 0
fi

command -v "$ZSTD_BIN" >/dev/null 2>&1 || { echo "sessions-archive-old: 缺 zstd（$ZSTD_BIN）⇒ 不归档、不删任何件" >&2; exit 1; }
mkdir -p "$DEST"
_stamp=$(date +%Y%m%dT%H%M%S)
_zst="$DEST/${_stamp}-lt${BOUNDARY}.tar.zst"
_man="$DEST/MANIFEST-${_stamp}.tsv"

# ① 压缩
( cd "$SESS" && printf '%s\0' "${OLD[@]}" | timeout -k 30 1800 xargs -0 tar -cf - ) | \
	timeout -k 30 1800 "$ZSTD_BIN" -3 -T6 -q -o "$_zst" || { echo "压缩失败 ⇒ 不删原件" >&2; rm -f "$_zst"; exit 1; }
# ② 校验
timeout -k 10 300 "$ZSTD_BIN" -t -q "$_zst" || { echo "zstd -t 失败 ⇒ 不删原件" >&2; rm -f "$_zst"; exit 1; }
_incount=$(timeout -k 10 300 tar -tf "$_zst" 2>/dev/null | wc -l)
if [ "$_incount" -lt "${#OLD[@]}" ]; then
	echo "清单条数 $_incount < 顶层件数 ${#OLD[@]} ⇒ 疑似漏件，不删原件" >&2; exit 1
fi
# ③ 清单 + MANIFEST
{
	printf '# sessions-archive-old %s — 边界 %s（%s 天）\n' "$_stamp" "$BOUNDARY" "$DAYS"
	printf '# 恢复：cd .pi && tar -xf ../archive/pi-sessions/%s -C sessions\n' "$(basename "$_zst")"
	printf '# 原件目录：%s\n' "$SESS"
	printf '#size\ttype\tpath\n'
	for b in "${OLD[@]}"; do
		[ -d "$SESS/$b" ] && ty=dir || ty=file
		printf '%s\t%s\t%s\n' "$(du -sb "$SESS/$b" | cut -f1)" "$ty" "$b"
	done
} > "$_man"
_zs=$(sha256sum "$_zst" | cut -d' ' -f1)
_zsz=$(stat -c%s "$_zst")
printf '%s\t%s\t%d\t%d\t%s\t%d\n' "$_stamp" "$(basename "$_zst")" "$_total" "$_zsz" "$_zs" "${#OLD[@]}" >> "$DEST/ARCHIVES.tsv"

# ④ 三关全过 ⇒ 删原件
for b in "${OLD[@]}"; do
	rm -rf "${SESS:?}/$b" || { echo "删 $b 失败（已归档件在 $_zst）" >&2; exit 1; }
done
printf '  归档完成：%s（%.1f MiB）\n  清单：%s\n  记录：%s\n' \
	"$_zst" "$(awk -v t="$_zsz" 'BEGIN{printf "%.1f", t/1048576}')" "$_man" "$DEST/ARCHIVES.tsv"
printf '  恢复：cd .pi && tar -xf ../archive/pi-sessions/%s -C sessions\n' "$(basename "$_zst")"
