#!/bin/bash
# 57-comm-monitor.sh — §57 通信巡检工具自身不腐（`scripts/comm-monitor.py` + `versions/lore-watch.tsv`）。
#
# 立此节的原因（2026-12-08 仓库重整批次 2）：D10 通信巡检此前每轮由 agent 现编 jq/curl，
# 七个面（三箱 / GNOME / salsa / gitlab.com+GitHub / lore / bot-review / fd.o wayland-protocols）的口径每轮都可能漂。
# 现在口径收进 `scripts/comm-monitor.py`（七 collector + `--fixture` 离线自检）与 `versions/lore-watch.tsv`，
# 但**工具一旦腐坏没人知道** —— 本节只跑**离线**自检，不联网、不碰设备、不发信：
#
#   A1 工具在且可跑（`--help` rc=0）
#   A2 `--selftest` 全绿（离线 fixture；含两条阴性对照：lore 字节变化必报「有新件」、单面 error 不得拖垮整跑）
#   A3 `versions/lore-watch.tsv` 表头逐字 `name<TAB>msgid<TAB>last_bytes` 且 ≥1 数据行
#   A4 工具自身没有设备/外发通道（`ssh`/`fastboot`/`smtplib`/`sendmail` 出现即 FAIL；只读巡检件不得有副作用）
#
# 分档：纯离线自检（实测 <0.5 s）⇒ 进 fast。
# 反作弊：`--selftest` 里的 A4 用**副本**塞一行 `smtplib` 必须判红（证明边界判据不是恒绿）。
. "$(dirname "$0")/_lib.sh"

section '57. 通信巡检工具（comm-monitor）离线自检 + 台账结构'

TOOL="$ROOT/scripts/comm-monitor.py"
TSV="$ROOT/versions/lore-watch.tsv"

if [ ! -f "$TOOL" ]; then
	bad "A1 缺 scripts/comm-monitor.py（D10 七面巡检的机械入口；恢复它或用 git show 取回）"
	exit 0
fi
if ! command -v python3 >/dev/null 2>&1; then
	warnf "SKIP 环境缺 python3 ⇒ 自检判据未核"
	exit 0
fi

if timeout -k 5 30 python3 "$TOOL" --help >/dev/null 2>&1; then
	ok "A1 工具可跑（--help rc=0）"
else
	bad "A1 scripts/comm-monitor.py --help 非 0（工具坏了）"
fi

_out=$(timeout -k 10 120 python3 "$TOOL" --selftest 2>&1); _rc=$?
if [ "$_rc" -eq 0 ] && printf '%s' "$_out" | grep -q '8/8'; then
	ok "A2 --selftest 8/8 绿（离线 fixture，含 lore 字节变化与单面 error 两条阴性对照）"
elif [ "$_rc" -eq 0 ]; then
	warnf "A2 --selftest rc=0 但未见「8/8」小结行（口径变了？核 --selftest 输出）"
else
	bad "A2 --selftest rc=$_rc（工具自检红）：$(printf '%s' "$_out" | tail -3 | tr '\n' ' ')"
fi

if [ ! -f "$TSV" ]; then
	bad "A3 缺 versions/lore-watch.tsv（lore 逐线程字节数基线）"
else
	_hdr=$(head -1 "$TSV")
	if [ "$_hdr" = "$(printf 'name\tmsgid\tlast_bytes')" ]; then
		_n=$(awk 'END{print NR-1}' "$TSV")
		[ "$_n" -ge 1 ] && ok "A3 lore-watch.tsv 表头逐字、$_n 行" || bad "A3 lore-watch.tsv 无数据行"
	else
		bad "A3 lore-watch.tsv 表头不符（期望 name<TAB>msgid<TAB>last_bytes，现查：$_hdr）"
	fi
fi

# A4：只读巡检件不得带设备/外发通道（判据本体，selftest 复用同一段，不另写一套）
side_effect_channels() { grep -nE '\b(ssh|fastboot|smtplib|sendmail)\b' "$1" | grep -vE '^\s*[0-9]+:\s*#' | head -3; }
_hits=$(side_effect_channels "$TOOL")
if [ -z "$_hits" ]; then
	ok "A4 工具无设备/外发通道（ssh/fastboot/smtplib/sendmail = 0）"
else
	bad "A4 工具出现设备/外发通道（只读巡检件不许有）：$(printf '%s' "$_hits" | tr '\n' ' | ')"
fi

if [ "${1:-}" = "--selftest" ]; then
	printf '\n== 57-selftest 阴性控制（副本改坏必红） ==\n'
	t=$(mktemp -d) || exit 2
	trap 'rm -rf "$t"' EXIT INT TERM
	cp "$TOOL" "$t/tool.py"
	_clean=$(side_effect_channels "$t/tool.py")
	if [ -z "$_clean" ]; then ok "X1 副本未改时 A4 干净（正样本，证明 X2 的命中不是恒红）"
	else bad "X1 副本未改时 A4 已命中（判据过宽）：$(printf '%s' "$_clean" | tr '\n' ' | ')"; fi
	printf '\nimport smtplib  # probe\n' >> "$t/tool.py"
	_dirty=$(side_effect_channels "$t/tool.py")
	if [ -n "$_dirty" ]; then ok "X2 副本塞 smtplib ⇒ A4 抓到（真件未被触碰）"
	else bad "X2 副本塞 smtplib 后 A4 仍未命中（判据空转）"; fi
	printf '  SELFTEST OK（%s 未被修改）\n' "scripts/comm-monitor.py"
fi
