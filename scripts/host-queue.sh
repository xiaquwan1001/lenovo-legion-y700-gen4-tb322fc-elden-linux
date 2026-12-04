#!/usr/bin/env bash
# host-queue.sh — 主机侧「只读巡检队列」：把机械可判的定期检查变成一条队列 + 一个 timer 出口
#
# 为什么存在（2026-12-04 瓶颈分析 Q4）：`.pi/plans/tablet-night-runner.sh`（2026-10-30）设计完备
# ——6 个任务 / 写白名单 / retry / 断电续作——但 `.pi/night-state` 不存在 ⇒ **从未真跑**：
# 缺的是「出口」，不是设计。另一方面，机器人评审全扫、待批台账到期、reports 孤儿是真机检项，
# 却只能靠 L0 每轮想起（2026-12-04 一天 6 轮，靠记性排节奏）。
#
# 本脚本刻意只做**确定性**部分：不调 LLM、不写 SSOT、不外发、不碰设备。
# 「该派通信轮了 / 该上机了」这类判断仍归 agent —— 但 digest 会把待办推到眼前，不再靠记性。
#
# 用法：
#   scripts/host-queue.sh                  跑队列（受每 job 的 every_minutes 节流）
#   scripts/host-queue.sh --force          忽略节流，全部重跑
#   scripts/host-queue.sh --only bot-review-all,pending-due
#   scripts/host-queue.sh --dry-run        只打印将跑什么，不执行、不写 digest
#   scripts/host-queue.sh --json           机器可读（一行 JSON）
#   scripts/host-queue.sh --list           列出队列（含节流窗口与上次运行）
#   scripts/host-queue.sh --install-timer  安装 systemd --user timer（每 15 min 唤醒，节流在脚本内）
#   scripts/host-queue.sh --uninstall-timer
#   scripts/host-queue.sh --timer-status
#   scripts/host-queue.sh --selftest       离线自检（桩 job，绝不联网/碰设备）
#
# spec（`.pi/host-queue/queue.json`）：
#   {"jobs":[{"id":"bot-review-all","name":"机器人评审全扫","every_minutes":60,
#             "argv":["python3","scripts/bot-review-check.py","--series-dir","patches/upstream"],
#             "box":600,"ok_rc":[0],"attention_rc":[1,2,3],
#             "needs_network":true,"note":"..."}]}
#   * `ok_rc`：视为通过；`attention_rc`：**不算失败**但计入 digest 的 ATTENTION 段；
#     其余 rc（含超时 124）⇒ 整轮 rc=1（真错误）。
#   * `every_minutes`：节流窗口；`--force` 忽略。
#
# 退出码：0 = 全部按预期（可能含 ATTENTION 项）；1 = 有 job 出现非预期 rc（含超时）；
#         2 = 用法/spec 错
#
# 产物：out/host-queue/<ts>/{digest.md,<job>.log,summary.json}；节流状态 out/host-queue/state.json
# 环境覆盖（自检/验收接缝）：HOST_QUEUE_SPEC / HOST_QUEUE_OUT / HOST_QUEUE_UNIT_DIR
set -uo pipefail
SELF=$(basename "$0")
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT" || { echo "host-queue: 进不了仓库根 $ROOT" >&2; exit 2; }

SPEC=${HOST_QUEUE_SPEC:-$ROOT/.pi/host-queue/queue.json}
OUT=${HOST_QUEUE_OUT:-$ROOT/out/host-queue}
UNIT_DIR=${HOST_QUEUE_UNIT_DIR:-$HOME/.config/systemd/user}
UNIT_NAME=elden-host-queue
LOCK=$OUT/.lock

JSON=0
DRY=0
FORCE=0
ONLY=""
ACTION=run

usage() { sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'; }
die_usage() {
	echo "host-queue: $*" >&2
	echo "用法：scripts/host-queue.sh [--force] [--only a,b] [--dry-run] [--json] [--list]" >&2
	echo "      [--install-timer|--uninstall-timer|--timer-status|--selftest]" >&2
	exit 2
}

while [ $# -gt 0 ]; do
	case "$1" in
	--json) JSON=1 ;;
	--dry-run) DRY=1 ;;
	--force) FORCE=1 ;;
	--only) shift; [ $# -gt 0 ] || die_usage "--only 需要参数"; ONLY=$1 ;;
	--list) ACTION=list ;;
	--install-timer) ACTION=install ;;
	--uninstall-timer) ACTION=uninstall ;;
	--timer-status) ACTION=timer-status ;;
	--selftest) ACTION=selftest ;;
	-h | --help) usage; exit 0 ;;
	*) die_usage "未知参数 $1" ;;
	esac
	shift
done

need_jq() { command -v jq >/dev/null 2>&1 || { echo "host-queue: 缺 jq" >&2; exit 2; }; }

# ---------------- spec ----------------
validate_spec() {
	[ -f "$SPEC" ] || { echo "host-queue: spec 不存在：$SPEC" >&2; return 1; }
	jq empty "$SPEC" >/dev/null 2>&1 || { echo "host-queue: spec 不是合法 JSON：$SPEC" >&2; return 1; }
	local errs
	errs=$(jq -r '
		[ (if (.jobs|type) != "array" or (.jobs|length)==0 then "jobs 必填且非空" else empty end),
		  ( (.jobs // [])[] | select((.id|type) != "string" or (.id|length)==0) | "job 缺 id" ),
		  ( (.jobs // [])[] | select((.argv|type) != "array" or (.argv|length)==0) | "job \(.id) 的 argv 必须是非空数组" ),
		  ( (.jobs // [])[] | select(has("box") and ((.box|type) != "number" or .box<=0)) | "job \(.id) 的 box 必须是正数" ),
		  ( (.jobs // [])[] | select(has("every_minutes") and ((.every_minutes|type) != "number" or .every_minutes<=0)) | "job \(.id) 的 every_minutes 必须是正数" ),
		  ( [ (.jobs // [])[].id ] | group_by(.) | map(select(length>1) | .[0]) | .[] | "id 重复：\(.)" )
		] | .[]' "$SPEC" 2>/dev/null)
	[ -z "$errs" ] || { echo "host-queue: spec 校验失败：" >&2; printf '%s\n' "$errs" >&2; return 1; }
	return 0
}

# ---------------- 节流状态 ----------------
now_epoch() { date +%s; }

last_run_of() { # <id> → epoch 或 0
	[ -f "$OUT/state.json" ] || { echo 0; return; }
	jq -r --arg id "$1" '.[$id] // 0' "$OUT/state.json" 2>/dev/null || echo 0
}

is_due() { # <id> <every_minutes>
	[ "$FORCE" = 1 ] && return 0
	local every=${2:-0} last
	[ "$every" = 0 ] && return 0
	last=$(last_run_of "$1")
	[ "$(( $(now_epoch) - last ))" -ge "$(( every * 60 ))" ]
}

save_last() { # <id> <epoch>
	mkdir -p "$OUT" || return 1
	local tmp=$OUT/.state.tmp
	# 注意：state.json 不存在时**先建空对象再更新**（旧实现建了 {} 却没把这次更新写进去 ⇒ 节流永不生效）
	[ -f "$OUT/state.json" ] || echo '{}' >"$OUT/state.json"
	jq --arg id "$1" --argjson t "$2" '.[$id] = $t' "$OUT/state.json" >"$tmp" 2>/dev/null \
		&& mv "$tmp" "$OUT/state.json"
}

# ---------------- list ----------------
cmd_list() {
	need_jq
	validate_spec || exit 2
	printf '%-20s %-8s %-10s %s\n' JOB 节流 上次 命令
	jq -r '.jobs[] | [.id, ((.every_minutes // 0)|tostring)+"m", (.argv|join(" "))] | @tsv' "$SPEC" |
		while IFS=$'\t' read -r id every cmd; do
			local last ts="从未"
			last=$(last_run_of "$id")
			[ "$last" != 0 ] && ts=$(date -d "@$last" '+%m-%d %H:%M')
			printf '%-20s %-8s %-10s %s\n' "$id" "$every" "$ts" "$cmd"
		done
}

# ---------------- run ----------------
run_queue() {
	need_jq
	validate_spec || exit 2

	mkdir -p "$OUT" || exit 1
	# 单实例：抢不到锁就安静退出（timer 每 15 min 触发，重叠无意义）
	exec 8>>"$LOCK"
	if ! flock -n 8; then
		[ "$JSON" = 1 ] && echo '{"rc":0,"skipped":"locked"}'
		[ "$JSON" = 0 ] && echo "[host-queue] 已有一轮在跑（锁 $LOCK）⇒ 本轮跳过"
		exit 0
	fi

	local ts run
	ts=$(date +%Y%m%dT%H%M%S)
	run=$OUT/$ts
	[ "$DRY" = 0 ] && { mkdir -p "$run" || exit 1; }
	DIGEST=${run}/digest.md
	[ "$DRY" = 1 ] && DIGEST=/dev/null

	local n pass attn err skip_n
	pass=0
	attn=0
	err=0
	skip_n=0
	SUMMARY_JSON=$([[ "$DRY" = 0 ]] && echo "$run/summary.json" || echo "")
	[ -n "$SUMMARY_JSON" ] && echo '[]' >"$SUMMARY_JSON"

	n=$(jq '.jobs | length' "$SPEC")
	local i id name every box okrc attnrc argvj
	for ((i = 0; i < n; i++)); do
		id=$(jq -r ".jobs[$i].id" "$SPEC")
		name=$(jq -r ".jobs[$i].name // .jobs[$i].id" "$SPEC")
		every=$(jq -r ".jobs[$i].every_minutes // 0" "$SPEC")
		box=$(jq -r ".jobs[$i].box // 600" "$SPEC")
		okrc=$(jq -r ".jobs[$i].ok_rc // [0] | map(tostring) | join(\",\")" "$SPEC")
		attnrc=$(jq -r ".jobs[$i].attention_rc // [] | map(tostring) | join(\",\")" "$SPEC")
		argvj=$(jq -c ".jobs[$i].argv" "$SPEC")

		if [ -n "$ONLY" ] && ! printf ',%s,' "$ONLY" | grep -q ",$id,"; then continue; fi
		if ! is_due "$id" "$every"; then
			skip_n=$((skip_n + 1))
			[ "$JSON" = 0 ] && printf '[skip] %-20s 未到节流窗口（%sm；--force 忽略）\n' "$id" "$every"
			continue
		fi
		local -a argv
		mapfile -t argv < <(printf '%s' "$argvj" | jq -r '.[]')

		if [ "$DRY" = 1 ]; then
			printf '[dry-run] %-20s %s\n' "$id" "${argv[*]}"
			continue
		fi

		local t0 t1 rc st
		local detail=""
		t0=$(now_epoch)
		# 低优先级：不抢交互（与夜间队列同一口径）
		{ echo "== $id · $name =="; echo "argv: ${argv[*]}";
		  nice -n 19 ionice -c3 timeout -k 10 "$box" "${argv[@]}" 2>&1; } >"$run/$id.log" 2>&1
		rc=$?
		t1=$(now_epoch)
		if printf ',%s,' "$okrc" | grep -q ",$rc,"; then
			st=ok
			pass=$((pass + 1))
		elif [ -n "$attnrc" ] && printf ',%s,' "$attnrc" | grep -q ",$rc,"; then
			st=attention
			attn=$((attn + 1))
		elif [ "$rc" = 124 ]; then
			st=error
			err=$((err + 1))
			detail="超时（box=${box}s）"
		else
			st=error
			err=$((err + 1))
			detail="rc=$rc（不在 ok_rc=$okrc / attention_rc=${attnrc:-空}）"
		fi
		[ -n "${detail:-}" ] || detail="rc=$rc"
		[ "$JSON" = 0 ] && printf '[%-9s] %-20s %-10s %ss\n' "$st" "$id" "$detail" "$((t1 - t0))"
		jq --arg id "$id" --arg st "$st" --argjson rc "$rc" --argjson secs "$((t1 - t0))" \
			--arg detail "$detail" '. += [{id:$id,status:$st,rc:$rc,secs:$secs,detail:$detail}]' \
			"$SUMMARY_JSON" >"$SUMMARY_JSON.tmp" && mv "$SUMMARY_JSON.tmp" "$SUMMARY_JSON"
		save_last "$id" "$t1"
	done

	if [ "$DRY" = 1 ]; then
		echo "  （dry-run：不执行、不写 digest、不改节流状态）"
		exit 0
	fi

	# digest：一屏，「该看什么」在前
	{
		echo "# host-queue digest ${ts}"
		echo
		echo "ok=$pass attention=$attn error=$err skipped=$skip_n"
		echo
		if [ "$err" -gt 0 ]; then
			echo "## 需要修（非预期退码 / 超时）"
			jq -r '.[] | select(.status=="error") | "- \(.id)：\(.detail)（日志 \(.id).log）"' "$SUMMARY_JSON"
			echo
		fi
		if [ "$attn" -gt 0 ]; then
			echo "## 需要注意（不算失败，但该看一下）"
			jq -r '.[] | select(.status=="attention") | "- \(.id)：\(.detail)（日志 \(.id).log）"' "$SUMMARY_JSON"
			echo
		fi
		echo "## 全部作业"
		jq -r '.[] | "- \(.id)  \(.status)  \(.secs)s"' "$SUMMARY_JSON"
	} >"$DIGEST"
	cp -f "$DIGEST" "$OUT/latest.md" 2>/dev/null || true

	local rc=0
	[ "$err" -gt 0 ] && rc=1
	if [ "$JSON" = 1 ]; then
		jq -cn --argjson rc "$rc" --arg run "$(basename "$run")" --argjson pass "$pass" \
			--argjson attn "$attn" --argjson err "$err" --argjson skip "$skip_n" \
			--slurpfile jobs "$SUMMARY_JSON" \
			'{rc:$rc,run:$run,summary:{pass:$pass,attention:$attn,error:$err,skipped:$skip},jobs:$jobs[0]}'
	else
		echo "== ok=$pass attention=$attn error=$err skipped=$skip_n ⇒ rc=$rc =="
		echo "   digest: $DIGEST（latest: $OUT/latest.md）"
	fi
	exit "$rc"
}

# ---------------- timer ----------------
cmd_install() {
	mkdir -p "$UNIT_DIR" || exit 1
	local svc=$UNIT_DIR/$UNIT_NAME.service tmr=$UNIT_DIR/$UNIT_NAME.timer
	cat >"$svc" <<EOF
[Unit]
Description=y700-elden 只读巡检队列（host-queue：bot-review / pending / orphan；结果写 out/host-queue/）

[Service]
Type=oneshot
WorkingDirectory=$ROOT
ExecStart=$ROOT/scripts/host-queue.sh
TimeoutStartSec=1800
Nice=19
IOSchedulingClass=idle
EOF
	cat >"$tmr" <<EOF
[Unit]
Description=每 15 min 唤醒 y700-elden 只读巡检队列（真正的节流在脚本内 every_minutes）

[Timer]
OnCalendar=*-*-* *:0/15:00
Persistent=false
RandomizedDelaySec=120

[Install]
WantedBy=timers.target
EOF
	echo "[host-queue] 已写 $svc"
	echo "[host-queue] 已写 $tmr"
	timeout -k 5 60 systemctl --user daemon-reload 2>/dev/null && echo "[host-queue] daemon-reload ok"
	if timeout -k 5 120 systemctl --user enable --now "$UNIT_NAME.timer" 2>/dev/null; then
		echo "[host-queue] timer 已启用：systemctl --user list-timers $UNIT_NAME.timer"
	else
		echo "[host-queue] enable 失败（无 user systemd 会话？手动：systemctl --user enable --now $UNIT_NAME.timer）" >&2
		exit 1
	fi
}

cmd_uninstall() {
	timeout -k 5 120 systemctl --user disable --now "$UNIT_NAME.timer" 2>/dev/null || true
	rm -f "$UNIT_DIR/$UNIT_NAME.timer" "$UNIT_DIR/$UNIT_NAME.service"
	timeout -k 5 60 systemctl --user daemon-reload 2>/dev/null || true
	echo "[host-queue] 已卸载 $UNIT_DIR/$UNIT_NAME.{service,timer}"
}

cmd_timer_status() {
	if [ -f "$UNIT_DIR/$UNIT_NAME.timer" ]; then
		echo "[host-queue] unit 在位：$UNIT_DIR/$UNIT_NAME.timer"
	else
		echo "[host-queue] unit 不存在（--install-timer 安装）"
	fi
	timeout -k 5 60 systemctl --user list-timers --all "$UNIT_NAME.timer" --no-pager 2>/dev/null | head -3
	[ -f "$OUT/latest.md" ] && { echo "--- 最近一次 digest ---"; head -6 "$OUT/latest.md"; }
}

# ---------------- selftest ----------------
selftest() {
	local pass=0 total=0 tmp
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/host-queue-selftest.XXXXXX") || return 1
	trap 'rm -rf "${tmp:-}"' EXIT
	chk() { total=$((total + 1)); if eval "$2"; then pass=$((pass + 1)); echo "  ok   $1"; else echo "  FAIL $1"; fi }

	export HOST_QUEUE_OUT=$tmp/out
	local S=$tmp/q.json
	mkq() { printf '%s' "$1" >"$S"; }
	mkq '{"jobs":[{"id":"j-ok","argv":["sh","-c","echo hi"],"box":10,"every_minutes":60,"ok_rc":[0]},
	             {"id":"j-attn","argv":["sh","-c","exit 3"],"box":10,"ok_rc":[0],"attention_rc":[3]}]}'
	export HOST_QUEUE_SPEC=$S

	local rc=0 out
	out=$(bash "$ROOT/scripts/host-queue.sh" 2>&1) || rc=$?
	chk "全绿+注意 ⇒ rc=0" '[ "$rc" = 0 ]'
	chk "digest 落盘" '[ -f "$tmp"/out/*/digest.md ]'
	chk "latest.md 更新" '[ -f "$tmp/out/latest.md" ]'
	chk "digest 有 ATTENTION 段" 'grep -q "需要注意" "$tmp/out/latest.md"'
	chk "state 记了两次运行" '[ "$(jq "length" "$tmp/out/state.json")" = 2 ]'
	chk "job 日志落盘" '[ -f "$tmp"/out/*/j-ok.log ]'

	# 节流：立刻再跑应全部 skip
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" 2>&1) || rc=$?
	chk "节流窗口内跳过" 'printf "%s" "$out" | grep -q "\[skip\]"'
	chk "节流全跳过仍 rc=0" '[ "$rc" = 0 ]'
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" --force 2>&1) || rc=$?
	chk "--force 忽略节流" '! printf "%s" "$out" | grep -q "\[skip\] j-ok"'

	# 非预期 rc ⇒ rc=1
	mkq '{"jobs":[{"id":"j-err","argv":["sh","-c","exit 7"],"box":10,"ok_rc":[0]}]}'
	rc=0
	bash "$ROOT/scripts/host-queue.sh" >"$tmp/o3" 2>&1 || rc=$?
	chk "非预期 rc ⇒ rc=1" '[ "$rc" = 1 ]'
	chk "digest 有「需要修」段" 'grep -q "需要修" "$tmp/out/latest.md"'

	# 超时 ⇒ rc=1 且 detail 提到超时
	mkq '{"jobs":[{"id":"j-slow","argv":["sh","-c","sleep 30"],"box":2,"ok_rc":[0]}]}'
	rc=0
	bash "$ROOT/scripts/host-queue.sh" >"$tmp/o4" 2>&1 || rc=$?
	chk "超时 ⇒ rc=1" '[ "$rc" = 1 ]'
	chk "超时文案" 'grep -q "超时" "$tmp/o4"'

	# --only 只跑指定的
	mkq '{"jobs":[{"id":"a","argv":["sh","-c","true"],"box":10},{"id":"b","argv":["sh","-c","true"],"box":10}]}'
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" --only a --force 2>&1) || rc=$?
	chk "--only 只跑 a" 'printf "%s" "$out" | grep -q "\[ok" && ! printf "%s" "$out" | grep -q " b "'

	# 单实例：持锁时第二轮跳过
	mkdir -p "$tmp/out"
	( flock -x 9 && sleep 3 ) 9>>"$tmp/out/.lock" &
	local holder=$!
	sleep 0.7
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" --force 2>&1) || rc=$?
	wait "$holder" 2>/dev/null
	chk "持锁时第二轮跳过且 rc=0" '[ "$rc" = 0 ] && printf "%s" "$out" | grep -q "已有一轮在跑"'

	# dry-run 不执行、不写 digest
	rm -rf "$tmp/out"
	mkq '{"jobs":[{"id":"d","argv":["sh","-c","touch '"$tmp"'/should-not"],"box":10}]}'
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" --dry-run 2>&1) || rc=$?
	chk "dry-run rc=0" '[ "$rc" = 0 ]'
	chk "dry-run 不执行" '[ ! -e "$tmp/should-not" ]'
	chk "dry-run 不写 digest" '[ ! -e "$tmp/out/latest.md" ]'

	# spec 负向
	for bad in '{}' '{"jobs":[]}' '{"jobs":[{"id":"x"}]}' '{"jobs":[{"id":"x","argv":[]}]}' \
		'{"jobs":[{"id":"x","argv":["a"]},{"id":"x","argv":["b"]}]}' 'not json'; do
		mkq "$bad"
		rc=0
		bash "$ROOT/scripts/host-queue.sh" >/dev/null 2>&1 || rc=$?
		chk "坏 spec 判红：$(printf '%s' "$bad" | cut -c1-30)" '[ "$rc" = 2 ]'
	done

	# --json 结构
	mkq '{"jobs":[{"id":"j1","argv":["sh","-c","true"],"box":10}]}'
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" --json --force 2>&1) || rc=$?
	chk "--json 单行可解析" 'printf "%s" "$out" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"rc\"]==0 and d[\"summary\"][\"pass\"]==1"'

	# --list
	rc=0
	out=$(bash "$ROOT/scripts/host-queue.sh" --list 2>&1) || rc=$?
	chk "--list rc=0 且含 j1" '[ "$rc" = 0 ] && printf "%s" "$out" | grep -q j1'

	echo "== host-queue selftest $pass/$total PASS =="
	[ "$pass" = "$total" ]
}

case "$ACTION" in
list) cmd_list ;;
install) need_jq; cmd_install ;;
uninstall) cmd_uninstall ;;
timer-status) cmd_timer_status ;;
selftest) selftest; exit $? ;;
run) run_queue ;;
esac
