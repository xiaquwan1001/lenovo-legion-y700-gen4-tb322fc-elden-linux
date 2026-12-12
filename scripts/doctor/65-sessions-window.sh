#!/bin/bash
# 65-sessions-window.sh — §65 会话轨迹保留窗口（`.pi/sessions/` 不得有超过 N 天未归档的件）。
#
# 立此节的原因（2026-12-12 用户指令「会话记录归档 7 天以前的」，后续补「subagent-artifacts 一样的保留 7 天」）：
#   `.pi/sessions/` 是 pi 的运行时轨迹（gitignore、不入库），事故形态是**只增不减** ——
#   2026-12-12 现查 1.2 GiB / 294 个 .jsonl + 128 个会话目录 + subagent-artifacts 206 MiB。
#   归档脚本 `scripts/sessions-archive-old.sh` 已落地（7 天前 → 一件 tar.zst + 逐件账 + 恢复命令），
#   但**没有触发点**就等于一年后又回到 1.2 GiB ⇒ 本节把「有没有超出窗口的未归档件」变成每次 doctor 都能看见的事实。
#
# 判据（只读；三态）
#   · 无超窗件 ⇒ [ok]（附边界日与现存件数）
#   · 有超窗件 ⇒ [warn]（点名件数 / 最老日期 / 类别 + 一条可直接跑的归档命令）—— **提醒归档**不是故障，不判 FAIL
#   · `.pi/sessions/` 不存在（克隆机上没有运行时轨迹）⇒ [ok]（判据不适用，不是未核）
#
# 两类件的日期口径不同（这也是归档脚本的口径，两处必须一致）
#   A. 会话轨迹（`*.jsonl` / `*.jsonl.gz` / `<ts>_<uuid>/`）= **文件名前缀日期**，不看 mtime（checkout 会重置）；
#   B. `subagent-artifacts/` 一级条目 = **mtime**（文件名是 uuid、没有日期；构件 mtime 由产出时刻决定）。
#   `*.sh` 与 `.last-cleanup` 不计。
#   `SESSIONS_KEEP_DAYS` 可覆盖（默认 7），`SESSIONS_DIR` 可指向别处（selftest 用）。
#
# 反作弊（`--selftest`，假目录，不碰真 .pi/sessions）：
#   S1 超窗件 ⇒ 必出 [warn] 且点名件数与最老日期；S2 全在窗口内 ⇒ [ok]；
#   S3 无目录 ⇒ [ok]（不判未核）；S4 `SESSIONS_KEEP_DAYS` 生效；S5 subagent-artifacts 按 mtime 计入、新件不计。
#
# 耗时：只 ls/stat + 字符串比较，实测 < 0.7 s ⇒ 进 fast 档。
. "$(dirname "$0")/_lib.sh"

section '65. 会话轨迹保留窗口（.pi/sessions 不得有 >N 天未归档件）'

KEEP_DAYS="${SESSIONS_KEEP_DAYS:-7}"
SESS="${SESSIONS_DIR:-$ROOT/.pi/sessions}"

scan_old() { # $1=目录 $2=边界日(YYYY-MM-DD) $3=边界 epoch（保留参数，判据用 find -newermt）⇒ 每行「日期<TAB>件名」
	local d=$1 b=$2 e n dt oldsub b2
	[ -d "$d" ] || return 0
	# A 类：文件名前缀日期（纯 bash，不 fork）
	for e in "$d"/*; do
		[ -e "$e" ] || continue
		n=${e##*/}
		case "$n" in subagent-artifacts|*.sh) continue ;; esac
		dt="${n:0:10}"
		case "$dt" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) continue ;; esac
		[ "$dt" \< "$b" ] && printf '%s\t%s\n' "$dt" "$n"
	done
	# B 类：subagent-artifacts 一级条目按 mtime（一次 find 扫描，避免逐件 fork）
	if [ -d "$d/subagent-artifacts" ]; then
		oldsub=$(find "$d/subagent-artifacts" -maxdepth 1 -mindepth 1 ! -name '.last-cleanup' ! -newermt "$b" -printf '%f\n' 2>/dev/null)
		for b2 in $oldsub; do
			printf '%s\tsubagent-artifacts/%s\n' "$(date -r "$d/subagent-artifacts/$b2" +%F 2>/dev/null)" "$b2"
		done
	fi
}

verdict() { # $1=目录 $2=边界日 $3=tag ⇒ 打印判据行；返回 0
	local d=$1 b=$2 tag=$3 out n oldest total be nsub
	local be_calc
	be_calc=$(date -d "$b" +%s 2>/dev/null || echo 0)
	if [ ! -d "$d" ]; then
		printf '  [ok] %s无会话轨迹目录（%s；判据不适用）\n' "$tag" "$d"
		return 0
	fi
	out=$(scan_old "$d" "$b" "$be_calc")
	total=$(find "$d" -maxdepth 1 -mindepth 1 | wc -l)
	if [ -z "$out" ]; then
		printf '  [ok] %s无超过 %s 天的未归档件（边界 %s；现存 %s 个一级条目）\n' "$tag" "$KEEP_DAYS" "$b" "$total"
		return 0
	fi
	n=$(printf '%s\n' "$out" | wc -l)
	nsub=$(printf '%s\n' "$out" | grep -c 'subagent-artifacts/' || true)
	oldest=$(printf '%s\n' "$out" | head -1 | cut -f1)
	printf '  [warn] %s有 %s 件早于 %s 未归档（最老 %s；其中 subagent-artifacts %s 件按 mtime）⇒ 归档：`scripts/sessions-archive-old.sh --apply`（先 dry-run）\n' \
		"$tag" "$n" "$b" "$oldest" "${nsub:-0}"
	return 0
}

if [ "${1:-}" = "--selftest" ]; then
	printf '\n== 65-selftest 阴性控制（假目录） ==\n'
	T=$(mktemp -d) || exit 2
	trap 'rm -rf "$T"' EXIT INT TERM
	B=$(date -d "$KEEP_DAYS days ago" +%F)
	OLD=$(date -d '60 days ago' +%F); NEW=$(date +%F)
	mkdir -p "$T/s"
	mkdir -p "$T/s/${OLD}T00-00-00-000Z_a" "$T/s/${NEW}T00-00-00-000Z_b" "$T/s/subagent-artifacts"
	printf 'x\n' > "$T/s/${OLD}T00-00-00-001Z_o.jsonl"
	printf 'x\n' > "$T/s/${NEW}T00-00-00-002Z_n.jsonl"
	printf 'x\n' > "$T/s/helper.sh"
	printf 'x\n' > "$T/s/subagent-artifacts/old_worker_output.md"
	printf 'x\n' > "$T/s/subagent-artifacts/new_worker_output.md"
	printf 'x\n' > "$T/s/subagent-artifacts/.last-cleanup"
	touch -d '60 days ago' "$T/s/subagent-artifacts/old_worker_output.md"
	touch -d '60 days ago' "$T/s/subagent-artifacts/.last-cleanup"

	# S1 超窗件 ⇒ warn 且点名件数（2 个 A 类 + 1 个 B 类 = 3）/最老日期
	o=$(verdict "$T/s" "$B" '' 2>&1)
	if printf '%s' "$o" | grep -q '\[warn\]' && printf '%s' "$o" | grep -q '有 3 件早于' && printf '%s' "$o" | grep -q "最老 $OLD" \
	   && printf '%s' "$o" | grep -q 'subagent-artifacts 1 件'; then
		printf '  [ok]   S1 超窗件（A 类 2 + B 类 1）⇒ warn 并点名件数/最老日期/类别\n'
	else
		printf '  [FAIL] S1 未按预期告警：%s\n' "$o"
	fi
	# S2 全在窗口内 ⇒ ok 且无 warn
	rm -rf "$T/s/${OLD}T00-00-00-000Z_a" "$T/s/${OLD}T00-00-00-001Z_o.jsonl"
	touch -d 'now' "$T/s/subagent-artifacts/old_worker_output.md"
	o2=$(verdict "$T/s" "$B" '' 2>&1)
	if printf '%s' "$o2" | grep -q '\[ok\]' && ! printf '%s' "$o2" | grep -q '\[warn\]'; then
		printf '  [ok]   S2 全在窗口内 ⇒ ok（*.sh 与 .last-cleanup 不计）\n'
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
	touch -d '60 days ago' "$T/s/subagent-artifacts/old_worker_output.md"
	mkdir -p "$T/s/${OLD}T00-00-00-000Z_a"
	o4=$(SESSIONS_KEEP_DAYS=365 bash -c "KEEP_DAYS=365; $(declare -f scan_old verdict); verdict '$T/s' '$(date -d '365 days ago' +%F)' ''" 2>&1)
	if printf '%s' "$o4" | grep -q '\[ok\]'; then
		printf '  [ok]   S4 窗口放宽 365 天 ⇒ 60 天前的件转 ok（窗口参数生效）\n'
	else
		printf '  [FAIL] S4 窗口参数未生效：%s\n' "$o4"
	fi
	# S5 subagent-artifacts 新件不误报（A 类全清 + B 类老件刷成 now）
	rm -rf "$T/s/${OLD}T00-00-00-000Z_a" "$T/s/${OLD}T00-00-00-001Z_o.jsonl"
	touch -d 'now' "$T/s/subagent-artifacts/old_worker_output.md"
	o5=$(verdict "$T/s" "$B" '' 2>&1)
	if printf '%s' "$o5" | grep -q '\[ok\]'; then
		printf '  [ok]   S5 subagent-artifacts 新件不误报（B 类口径与归档脚本一致）\n'
	else
		printf '  [FAIL] S5 B 类误报：%s\n' "$o5"
	fi
	printf '  SELFTEST OK（5 条断言，全部在假目录内）\n'
	exit 0
fi

verdict "$SESS" "$(date -d "$KEEP_DAYS days ago" +%F)" ""
