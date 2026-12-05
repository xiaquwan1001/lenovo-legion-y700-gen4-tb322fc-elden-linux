#!/usr/bin/env bash
# 2026-12-05 第十七轮 门共享库 gates/_common.sh
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d"
DATE=2026-12-05

ne_bytes() { # ne_bytes <file> <min>
	[ -s "$1" ] || { echo "missing/empty: $1"; return 1; }
	local n; n=$(wc -c <"$1")
	[ "$n" -ge "$2" ] || { echo "too small: $1 = $n B < $2"; return 1; }
	return 0
}
has_all() { local f=$1 desc=$2; shift 2; local re
	for re in "$@"; do grep -qE "$re" "$f" || { echo "缺 $desc: $re"; return 1; }; done
	return 0
}

# ================= lane a：ATL T107 OpenSLES =================
A_REPORT=reports/atl-opensles-20261205.md
a_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 1500 || return 1
	has_all "$f" "OpenSLES 面" 'OpenSLES|slCreateEngine' || return 1
	has_all "$f" "挂载方式" 'LD_PRELOAD|cfg\.d' || return 1
	has_all "$f" "tunnel 读数" 'tunnel|ndk_sample_endless_tunnel' || return 1
	has_all "$f" "不回归" 'gles3jni' || return 1
	has_all "$f" "--net 语义" '\-\-net' || return 1
	has_all "$f" "沙箱矩阵" '矩阵|matrix' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local s=scripts/atl-opensles-shim.sh m=scripts/atl-sandbox-matrix.sh f=$A_REPORT
	for x in "$s" "$m"; do
		if [ ! -f "$x" ]; then fail "A1 缺脚本 $x"; continue; fi
		bash -n "$x" && ok "A1 bash -n $x" || fail "A1 bash -n $x"
		timeout -k 3 20 bash "$x" --help >/dev/null 2>&1 && ok "A1 --help $x" || fail "A1 --help $x（rc≠0）"
	done
	if a_check_report "$f"; then ok "A2 报告契约（OpenSLES/挂载/tunnel/不回归/--net/矩阵/回滚）"; else fail "A2 $(a_check_report "$f" | tail -1)"; fi
	# S1 shim 2 进制必须真导出 7 枚符号
	local so hits=0
	so=$(find out/atl-t107-20261205 -name '*.so*' -type f 2>/dev/null | head -1)
	if [ -n "$so" ]; then
		hits=$(nm -D --defined-only "$so" 2>/dev/null | grep -cE ' (slCreateEngine|SL_IID_(ENGINE|PLAY|BUFFERQUEUE|VOLUME|EFFECTSEND|ENVIRONMENTALREVERB))$')
		[ "$hits" -ge 7 ] && ok "S1 shim 导出 7 枚符号（$so）" || fail "S1 shim 只导出 $hits/7 枚（$so）"
	else
		fail "S1 找不到 shim 产物 out/atl-t107-20261205/**/*.so*"
	fi
	# S2 沙箱矩阵 tsv 至少 4 枚 APK
	local tsv
	tsv=$(find out/atl-t107-20261205 -name 'sandbox-matrix*.tsv' 2>/dev/null | head -1)
	if [ -n "$tsv" ]; then
		local n; n=$(($(wc -l <"$tsv") - 1))
		[ "$n" -ge 4 ] && ok "S2 沙箱矩阵 $n 枚 APK（$tsv）" || fail "S2 沙箱矩阵只有 $n 枚（<4）"
	else
		fail "S2 缺 sandbox-matrix*.tsv"
	fi
	# S3 tunnel 前进证据：stages.tsv 出现 signal=0 或 stage 提升
	if grep -rqsE 'signal=0|5-window' out/atl-t107-20261205/*tunnel*/stages.tsv; then
		ok "S3 tunnel stages 出现 signal=0/5-window"
	else
		fail "S3 tunnel 未前进（stages.tsv 仍 signal=1）"
	fi
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if a_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane b：WCN7861 v2 备料 =================
B_DIR=patches/upstream/wcn7861-bt-v2-20261205
B_REPORT=reports/wcn7861-v2-20261205.md
b_check_report() {
	local f=$1
	ne_bytes "$f" 1200 || return 1
	has_all "$f" "checkpatch 读数" 'checkpatch' || return 1
	has_all "$f" "风格检查" 'msg-style' || return 1
	has_all "$f" "diff 读数" 'diff --stat|files changed' || return 1
	has_all "$f" "回滚/撤回" '回滚|撤回|withdraw' || return 1
	has_all "$f" "逐条回应" 'sashiko|\[High\]|\[Medium\]|\[Low\]' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local d=$B_DIR f=$B_REPORT p
	[ -d "$d" ] && ok "A1 系列目录在位 $d" || fail "A1 缺系列目录 $d"
	local np; np=$(compgen -G "$d/*.patch" | wc -l)
	[ "$np" -ge 2 ] && ok "A1 补丁 $np 枚" || fail "A1 补丁不足 2 枚（现 $np）"
	compgen -G "$d/*cover*" >/dev/null && ok "A1 cover 在位" || fail "A1 缺 cover-letter"
	if b_check_report "$f"; then ok "A2 报告契约（checkpatch/风格/diff/回滚/逐条回应）"; else fail "A2 $(b_check_report "$f" | tail -1)"; fi
	# S1 负向：不得仍写 8000000 作为速率（必须 3200000 或有 8 Mbps 映射证据）
	if grep -q '3200000' "$d"/*.patch; then
		ok "S1 binding 例子已改 3200000"
	elif grep -qE '8000000' "$d"/*.patch && grep -qiE 'map|映射' "$f"; then
		ok "S1 保留 8000000 且报告给出映射方案"
	else
		fail "S1 既未改 3200000 也无映射方案"
	fi
	# S2 checkpatch 真跑（离线，逐枚）
	# 判据：0 ERROR；WARN 只允许 inherent 的 FILE_PATH_CHANGES（任何 new file mode 补丁必触发，
	# checkpatch.pl:3483-3493；v1 同枚也是 0 errors/1 warnings，见 send-preflight 归档）。
	local e=0 exec_ok=0 out
	for p in "$d"/*.patch; do
		case "$p" in *cover*) continue ;; esac
		out=$(timeout -k 5 120 perl linux/scripts/checkpatch.pl --strict --no-tree --no-signoff - <"$p" 2>&1)
		if ! printf '%s\n' "$out" | grep -qE '^total: [0-9]+ errors, [0-9]+ warnings'; then
			fail "S2 $(basename "$p") checkpatch 未输出 total 行（执行失败？）"; e=1; continue
		fi
		exec_ok=1
		printf '%s\n' "$out" | grep -qE '^ERROR:' && { fail "S2 $(basename "$p") 有 ERROR"; e=1; }
		printf '%s\n' "$out" | grep -qE '^total: [1-9][0-9]* errors' && { fail "S2 $(basename "$p") total 有 ERROR"; e=1; }
		# WARN 集合必须 ⊆ {FILE_PATH_CHANGES}
		local bad
		bad=$(printf '%s\n' "$out" | grep -E '^WARNING:' | grep -v 'added, moved or deleted file(s), does MAINTAINERS need updating' | head -3)
		[ -z "$bad" ] && ok "S2 $(basename "$p") checkpatch 0 ERROR、WARN 仅 FILE_PATH_CHANGES（$(printf '%s\n' "$out" | grep -E '^total:' | head -1)）" \
			|| { fail "S2 $(basename "$p") 出现非 inherent WARN：$bad"; e=1; }
	done
	[ "$exec_ok" = 1 ] && [ "$e" = 0 ] || fail "S2 checkpatch 未全过"
	# S3 简洁回复草案在位
	compgen -G "$d/*reply*" >/dev/null && ok "S3 回复草案在位" || fail "S3 缺 sashiko 回复草案"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if b_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane c：设备侧波特率取证 =================
C_REPORT=reports/wcn7861-baud-evidence-20261205.md
c_check_report() {
	local f=$1
	ne_bytes "$f" 1200 || return 1
	has_all "$f" "dmesg/原始日志" 'dmesg|journalctl|dynamic_debug' || return 1
	has_all "$f" "速率读数" '115200' || return 1
	has_all "$f" "零写盘声明" '零写盘|未写盘|只读' || return 1
	has_all "$f" "回滚/恢复" '回滚|恢复|重启' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local f=$C_REPORT
	if c_check_report "$f"; then ok "A1 报告契约（原文/115200/零写盘/回滚）"; else fail "A1 $(c_check_report "$f" | tail -1)"; fi
	grep -qE 'qca_set_baudrate|host_set_baudrate|oper_speed' "$f" && ok "S1 含 hci_qca 速率链路证据" || fail "S1 缺 hci_qca 速率链路证据"
	compgen -G "out/wcn7861-evidence-20261205/*" >/dev/null && ok "S2 原始日志落盘 out/wcn7861-evidence-20261205/" || fail "S2 缺原始日志落盘"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if c_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane d：D10 + bot 轻扫 =================
d_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 900 || return 1
	has_all "$f" "凭据来源" 'tokens\.env' || return 1
	has_all "$f" "窗口起止" '窗' || return 1
	has_all "$f" "人类计数" '人类|human' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f1=reports/d10-monitor-20261205-c.md f2=reports/bot-review-sweep-20261205-c.md
	if d_check_report "$f1"; then ok "A1 D10 报告契约"; else fail "A1 D10 $(d_check_report "$f1" | tail -1)"; fi
	if ne_bytes "$f2" 800 >/dev/null && grep -qE 'self[- ]test|rc[= ]+[0-9]' "$f2"; then ok "A2 bot 报告契约"; else fail "A2 bot 报告缺 self-test/rc"; fi
	timeout -k 5 120 python3 scripts/bot-review-check.py --self-test >/tmp/gate17-d.log 2>&1 && ok "S1 bot --self-test rc=0" || fail "S1 bot --self-test rc≠0"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if d_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}
