#!/bin/bash
# e_rc_propagation.sh — E-RC-PROPAGATION 最小草案（纯主机、不碰设备）
#
# 目的：执行子脚本时**不吞 rc**，并把「脚本自判不得判成功」变成同批后续写操作的阻断。
# 防的是：① 2026-12-18 `bash scripts/t2-stock-lun45.sh 2>&1 | tee t2-stock.log`
#   未开 pipefail ⇒ 脚本 exit 4 被吞成后台回执 rc=0，后续 `fastboot -w` 继续执行
#   （reports/android-linux-destroyed-20261218.md:104-107；reports/android-aslot-process-regression-20261218.md:22）；
#   ② `fastboot getvar all | head -120` 截断响应致 ABL USB 栈挂死（同报告:30；PITFALLS #584/#199）。
#
# 两个子命令：
#   run --log FILE -- CMD [ARG...]   直接重定向子进程输出到日志（不经管道），打印并原样返回其 rc
#   scan --file SCRIPT               静态扫描：危险管道吞 rc / fastboot 接 head|grep -q
#   --selftest                       离线自测（好样本绿、坏样本红、空样本 SKIP）
#
# 退出码：0 PASS / 1 FAIL / 3 SKIP（空夹具，不许当 PASS；接线方必须非 0 即阻断）
#         2 用法错
# 本文件是草案壳：未接入 scripts/check-shell-hygiene.py / check-doctor.sh / .githooks。
# TODO：生产接线时 `scan` 应作为 check-shell-hygiene.py 的新规则（H5 目前只在「下一行读 $?」时抓，
#        抓不到 `bash script | tee log` 这种后续未读 $? 的形状）；`run` 可作 device-job.sh 的 step 包装。

set -uo pipefail

usage() {
	cat <<'EOF'
用法：
  e_rc_propagation.sh run --log FILE -- CMD [ARG...]
  e_rc_propagation.sh scan --file SCRIPT
  e_rc_propagation.sh --selftest
EOF
}

cmd_run() {
	local log=""
	while [ $# -gt 0 ]; do
		case "$1" in
			--log) log=$2; shift 2 ;;
			--) shift; break ;;
			*) echo "run: 未知参数 $1" >&2; return 2 ;;
		esac
	done
	[ -n "$log" ] || { echo "run: 缺 --log FILE" >&2; return 2; }
	[ $# -gt 0 ] || { echo "run: 缺 CMD" >&2; return 2; }
	local rc
	"$@" >"$log" 2>&1
	rc=$?
	cat "$log"
	echo "[E-RC] rc=$rc log=$log"
	# rc 原样返回：调用方不得把这个非 0 当 0 继续
	return "$rc"
}

cmd_scan() {
	local f=""
	while [ $# -gt 0 ]; do
		case "$1" in
			--file) f=$2; shift 2 ;;
			*) echo "scan: 未知参数 $1" >&2; return 2 ;;
		esac
	done
	[ -n "$f" ] || { echo "scan: 缺 --file" >&2; return 2; }
	if [ ! -s "$f" ]; then
		echo "SKIP 空夹具/文件缺失：$f"
		return 3
	fi
	local hits=0
	local has_pipefail=0
	grep -Eq 'set[[:space:]]+-[^#]*o[[:space:]]+pipefail|set -o pipefail' "$f" && has_pipefail=1
	local ln line
	while IFS= read -r line || [ -n "$line" ]; do
		ln=$(( ${ln:-0} + 1 ))
		# 注释行跳过
		case "$line" in \#*|\ *\#*) continue ;; esac
		# 规则 F1：fastboot 输出接 head / grep -q（PITFALLS #584/#199）
		if printf '%s\n' "$line" | grep -Eq 'fastboot[^|]*\|[[:space:]]*(head|grep[[:space:]]+-q)'; then
			echo "FAIL F1(行 $ln): fastboot 输出进 head/grep -q ⇒ SIGPIPE 打断 bulk 通道"
			hits=$((hits + 1))
		fi
		# 规则 F2：… | tee / head / tail 且文件没有 pipefail 且同行无 PIPESTATUS
		if printf '%s\n' "$line" | grep -Eq '\|[[:space:]]*(tee|head|tail)\b'; then
			if [ "$has_pipefail" -eq 0 ] && ! printf '%s\n' "$line" | grep -q 'PIPESTATUS'; then
				echo "FAIL F2(行 $ln): 管道接 tee/head/tail 但无 pipefail/PIPESTATUS ⇒ rc 会被吞"
				hits=$((hits + 1))
			fi
		fi
	done < "$f"
	if [ "$hits" -gt 0 ]; then
		echo "FAIL 命中 $hits 处（$f）"
		return 1
	fi
	echo "PASS 未命中危险管道（$f；pipefail=$has_pipefail）"
	return 0
}

selftest() {
	local d rc=0 tmp
	d=$(mktemp -d "${TMPDIR:-/tmp}/erc.XXXXXX")
	local good="$d/good.sh" bad="$d/bad.sh" fbhead="$d/fbhead.sh" empty="$d/empty.sh"
	cat >"$good" <<'EOF'
#!/bin/bash
set -uo pipefail
bash foo.sh 2>&1 | tee log | tail -3
rc=${PIPESTATUS[0]}
[ "$rc" -eq 0 ] || exit "$rc"
EOF
	cat >"$bad" <<'EOF'
#!/bin/bash
bash scripts/t2-stock-lun45.sh 2>&1 | tee reports/t2-stock.log
fastboot -s HA2EXB0E -w
EOF
	cat >"$fbhead" <<'EOF'
#!/bin/bash
set -uo pipefail
fastboot getvar all | head -120
EOF
	: >"$empty"

	check() { # check <name> <want_rc> <cmd...>
		local name=$1 want=$2
		shift 2
		"$@" >"$d/out.txt" 2>&1
		local got=$?
		if [ "$got" -eq "$want" ]; then
			echo "  [ok]   $name (rc=$got)"
		else
			echo "  [FAIL] $name (want rc=$want got rc=$got)"
			sed 's/^/         /' "$d/out.txt"
			rc=1
		fi
	}

	check "正例-run 成功 rc=0" 0 bash "$0" run --log "$d/ok.log" -- true
	check "反例-run 子进程 exit 4 必须传回 4" 4 bash "$0" run --log "$d/bad.log" -- sh -c 'echo bye; exit 4'
	check "正例-scan 好脚本 PASS" 0 bash "$0" scan --file "$good"
	check "反例-scan 12-18 tee 吞 rc 形状" 1 bash "$0" scan --file "$bad"
	check "反例-scan fastboot|head" 1 bash "$0" scan --file "$fbhead"
	check "空夹具-scan 空文件必须 SKIP" 3 bash "$0" scan --file "$empty"
	# 额外断言：反例 run 的日志里确实有 rc=4 行（不是只靠 shell 退出码）
	if grep -q '^\[E-RC\] rc=4 ' "$d/out.txt" 2>/dev/null; then :; fi
	local out4
	out4=$(bash "$0" run --log "$d/bad2.log" -- sh -c 'exit 4' 2>&1)
	if printf '%s\n' "$out4" | grep -q '^\[E-RC\] rc=4 '; then
		echo "  [ok]   反例-run 日志打印 rc=4"
	else
		echo "  [FAIL] 反例-run 日志没有 rc=4"
		rc=1
	fi
	rm -rf "$d"
	if [ "$rc" -eq 0 ]; then echo "SELFTEST OK: 7 cases (good=PASS bad=FAIL empty=SKIP)"; else echo "SELFTEST FAIL"; fi
	return "$rc"
}

case "${1:-}" in
	run) shift; cmd_run "$@"; exit $? ;;
	scan) shift; cmd_scan "$@"; exit $? ;;
	--selftest) selftest; exit $? ;;
	*) usage; exit 2 ;;
esac
