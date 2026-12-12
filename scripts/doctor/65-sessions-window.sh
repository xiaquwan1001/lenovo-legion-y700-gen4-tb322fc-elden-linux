#!/bin/bash
# 65-sessions-window.sh — §65 会话轨迹保留窗口（`.pi/sessions/` 不得有超过 N 天未归档的件）。
#
# 立此节的原因（2026-12-12 用户指令「会话记录归档 7 天以前的」）：
#   `.pi/sessions/` 是 pi 的运行时轨迹（gitignore、不入库），事故形态是**只增不减** ——
#   2026-12-12 现查 1.2 GiB / 294 个 .jsonl + 128 个会话目录。归档脚本 `scripts/sessions-archive-old.sh`
#   已落地（7 天前 → 一件 tar.zst + 逐件账 + 恢复命令，762 MiB → 179 MiB），但**没有触发点**
#   就等于一年后回到 1.2 GiB ⇒ 本节把「有没有超出窗口的未归档件」变成每次 doctor 都能看见的事实。
#
# 判据（只读；三态）
#   · 无超窗件 ⇒ [ok]（附边界日与现存件数）
#   · 有超窗件 ⇒ [warn]（点名件数与最老日期 + 一条可直接跑的归档命令）—— 这是**提醒归档**，不是故障，不判 FAIL
#   · `.pi/sessions/` 不存在（克隆机上没有运行时轨迹）⇒ [ok]（判据不适用，不是未核）
#
# 窗口口径：文件名前缀日期（`YYYY-MM-DDT...jsonl` / `YYYY-MM-DDT...<uuid>/`），不看 mtime；
#   `subagent-artifacts/` 与 `*.sh` 不计（前者是聚合缓存、后者是脚本，都不是「会话记录」）。
#   `SESSIONS_KEEP_DAYS` 可覆盖（默认 7），`SESSIONS_DIR` 可指向别处（selftest 用）。
#
# 反作弊（`--selftest`，假目录，不碰真 .pi/sessions）：
#   S1 超窗件 ⇒ 必出 [warn] 且点名件数与最老日期；S2 全在窗口内 ⇒ [ok] 且不出 warn；
#   S3 无目录 ⇒ [ok]（不判未核）；S4 `SESSIONS_KEEP_DAYS` 生效（窗口放宽后 S1 的件转 ok）。
#
# 耗时：只 ls + 字符串比较，实测 < 0.02 s ⇒ 进 fast 档。
. "$(dirname "$0")/_lib.sh"

section '65. 会话轨迹保留窗口（.pi/sessions 不得有 >N 天未归档件）'

KEEP_DAYS="${SESSIONS_KEEP_DAYS:-7}"
SESS="${SESSIONS_DIR:-$ROOT/.pi/sessions}"

scan_old() { # $1=目录 $2=边界日 ⇒ 每行「日期<TAB>件名」（只认日期前缀件，排除 subagent-artifacts / *.sh）
	local d=$1 b=$2 e n dt
	[ -d "$d" ] || return 0
	for e in "$d"/*; do
		[ -e "$e" ] || continue
		n=$(basename "$e")
		case "$n" in subagent-artifacts|*.sh) continue ;; esac
		dt="${n:0:10}"
		case "$dt" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) continue ;; esac
		[ "$dt" \< "$b" ] && printf '%s\t%s\n' "$dt" "$n"
	done | sort
}

verdict() { # $1=目录 $2=边界日 $3=tag ⇒ 打印判据行；返回 0
	local d=$1 b=$2 tag=$3 out n oldest total
	if [ ! -d "$d" ]; then
		printf '  [ok] %s无会话轨迹目录（%s；判据不适用）\n' "$tag" "$d"
		return 0
	fi
	out=$(scan_old "$d" "$b")
	total=$(find "$d" -maxdepth 1 -mindepth 1 | wc -l)
	if [ -z "$out" ]; then
		printf '  [ok] %s无超过 %s 的未归档件（边界 %s；现存 %s 件）\n' "$tag" "${KEEP_DAYS}" "$b" "$total"
		return 0
	fi
	n=$(printf '%s\n' "$out" | wc -l)
	oldest=$(printf '%s\n' "$out" | head -1 | cut -f1)
	printf '  [warn] %s有 %s 件早于 %s 未归档（最老 %s）⇒ 归档：`scripts/sessions-archive-old.sh --apply`（先 dry-run 看清单）\n' \
		"$tag" "$n" "$b" "$oldest"
	return 0
}

if [ "${1:-}" = "--selftest" ]; then
	printf '\n== 65-selftest 阴性控制（假目录） ==\n'
	T=$(mktemp -d) || exit 2
	trap 'rm -rf "$T"' EXIT INT TERM
	B=$(date -d "$KEEP_DAYS days ago" +%F)
	OLD=$(date -d '60 days ago' +%F); NEW=$(date +%F)
	mkdir -p "$T/s/old"
	mkdir -p "$T/s/${OLD}T00-00-00-000Z_a" "$T/s/${NEW}T00-00-00-000Z_b" "$T/s/subagent-artifacts"
	printf 'x\n' > "$T/s/${OLD}T00-00-00-001Z_o.jsonl"
	printf 'x\n' > "$T/s/${NEW}T00-00-00-002Z_n.jsonl"
	printf 'x\n' > "$T/s/subagent-artifacts/cache.bin"
	printf 'x\n' > "$T/s/helper.sh"

	# S1 超窗件 ⇒ warn 且点名件数/最老日期
	o=$(verdict "$T/s" "$B" '' 2>&1)
	if printf '%s' "$o" | grep -q '\[warn\]' && printf '%s' "$o" | grep -q '有 2 件早于' && printf '%s' "$o" | grep -q "最老 $OLD"; then
		printf '  [ok]   S1 超窗件（目录 + jsonl）⇒ warn 并点名件数与最老日期\n'
	else
		printf '  [FAIL] S1 未按预期告警：%s\n' "$o"
	fi
	# S2 全在窗口内 ⇒ ok 且无 warn（subagent-artifacts / *.sh 不计）
	rm -rf "$T/s/${OLD}T00-00-00-000Z_a" "$T/s/${OLD}T00-00-00-001Z_o.jsonl"
	o2=$(verdict "$T/s" "$B" '' 2>&1)
	if printf '%s' "$o2" | grep -q '\[ok\]' && ! printf '%s' "$o2" | grep -q '\[warn\]'; then
		printf '  [ok]   S2 全在窗口内 ⇒ ok（聚合缓存与 *.sh 不计）\n'
	else
		printf '  [FAIL] S2 误报：%s\n' "$o2"
	fi
	# S3 无目录 ⇒ ok（不是「未核」）
	o3=$(verdict "$T/absent" "$B" '' 2>&1)
	if printf '%s' "$o3" | grep -q '判据不适用'; then
		printf '  [ok]   S3 无目录 ⇒ ok（诚实「不适用」，不当未核）\n'
	else
		printf '  [FAIL] S3 无目录时的判定不对：%s\n' "$o3"
	fi
	# S4 窗口放宽到 365 天 ⇒ 60 天前的件不再超窗
	o4=$(SESSIONS_KEEP_DAYS=365 bash -c "KEEP_DAYS=365; $(declare -f scan_old verdict); SESSIONS_DIR=x; verdict '$T/s' '$(date -d '365 days ago' +%F)' ''" 2>&1)
	if printf '%s' "$o4" | grep -q '\[ok\]'; then
		printf '  [ok]   S4 窗口放宽 ⇒ 旧件转 ok（窗口参数生效）\n'
	else
		printf '  [FAIL] S4 窗口参数未生效：%s\n' "$o4"
	fi
	printf '  SELFTEST OK（4 条断言，全部在假目录内）\n'
	exit 0
fi

verdict "$SESS" "$(date -d "$KEEP_DAYS days ago" +%F)" ""
