#!/usr/bin/env bash
# device-job.sh — 设备窗事务队列：把「一串必须串行的上机动作」变成可排队、可续跑、可回放的一笔事务
#
# 为什么存在（2026-12-04 瓶颈分析）：设备是**唯一真串行资源**，但每一轮设备窗都是 L0 现场手敲
# 3–5 步（重启 → 等 SSH → 刷写 → 多维判据 → 落 trial），失败在中途就得从头再来；同时 114 个脚本
# 提到设备地址、只有 39 个持锁 ⇒ 「隐性串行冲突」靠人记。本脚本把一次设备窗变成：
#   **job spec（声明式）→ 单 runner 全程持锁 → 逐步落 journal → 断了可 --resume 续跑**。
#
# 用法：
#   device/scripts/device-job.sh new <id> [--title T] [--needs-device]     生成 spec 骨架到 .pi/device-jobs/<id>.json
#   device/scripts/device-job.sh run <id> [--resume] [--dry-run] [--json]  跑一笔事务（默认从上次中断处续跑）
#   device/scripts/device-job.sh run  <spec-path>                          （也可直接给路径）
#   device/scripts/device-job.sh list                                      列出队列与各自状态
#   device/scripts/device-job.sh status <id>                               看该 job 的 journal 摘要
#   device/scripts/device-job.sh validate <spec>                           只做 schema 校验
#   device/scripts/device-job.sh --selftest                                离线自检（桩替掉全部 argv，绝不碰设备）
#
# spec（JSON，一行也行、多行也行；**argv 数组**，不拼字符串，免引号地狱）：
#   {
#     "id": "20261204-audio-selfheal",
#     "title": "重启并验收音频自愈",
#     "needs_device": true,
#     "box_total": 1800,
#     "pre":    [ {"name":"who",  "argv":["device/scripts/device-ctl","who"]} ],
#     "steps":  [ {"name":"reboot","argv":["device/scripts/device-ctl","--yes","boot-bootloader"],"box":120},
#                 {"name":"wait",  "argv":["device/scripts/device-ctl","wait-ssh","90"],"box":150} ],
#     "judge":  [ {"name":"quick","argv":["device/scripts/device-regression.sh","--quick","--json"],"expect_rc":0} ],
#     "note":   "为什么这么排、回退是什么"
#   }
#
# 硬约束（与 .pi/AGENT-OPS.md 一致）：
#   * `needs_device: true`（默认）⇒ **runner 全程持 device-lock**（lib-device-lock 的 fd 9），
#     并发 run 两笔 job 时后到者按 LOCK_WAIT 排队，不会互相踩。
#   * 每步 `timeout -k 5 <box>`；整笔另有 `box_total` 上限（超时判总失败并落 journal）。
#   * **步骤幂等口径**：跑成功的步骤写进 state 的 `done[]`，`--resume`（默认行为）跳过它们；
#     要重跑全流程用 `--from-scratch`。判据**不缓存在 done 里**——judge 每次都重跑。
#   * 不猜物理动作：需要按键/插拔的步骤**不要**写进 spec（那是用户的事），spec 里只放可执行动作。
#
# 退出码：0 = 全绿（pre/steps/judge 全过）；1 = 有失败（含 pre 阻断、步骤超时、judge 不符，
#         以及**另一个 agent 持设备锁等满 LOCK_WAIT**——此时 stderr 有 `[lock] device busy`）；
#         2 = 用法/spec 错
#
# 产物：device/out/device-jobs/<id>/<run-ts>/{journal.jsonl,summary.json,steps/<name>.log}
set -uo pipefail
SELF=$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$ROOT" || { echo "device-job: 进不了仓库根 $ROOT" >&2; exit 2; }

JOBS_DIR=${DEVICE_JOBS_DIR:-$ROOT/.pi/device-jobs}
OUT_DIR=${DEVICE_JOBS_OUT:-$ROOT/device/out/device-jobs}
LOCK_WAIT=${LOCK_WAIT:-300}
BOX_TOTAL=${DEVICE_JOBS_BOX_TOTAL:-3600}
LOCK_LIB=${DEVICE_LOCK_LIB:-$ROOT/device/scripts/lib-device-lock.sh}

JSON=0
DRY=0
RESUME=1
FROM_SCRATCH=0
SELFTEST_ENV=${DEVICE_JOB_SELFTEST:-}

usage() { sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'; }
die_usage() {
	echo "device-job: $*" >&2
	echo "用法：device/scripts/device-job.sh {new|run|list|status|validate} <id|spec> [--dry-run] [--json] [--resume|--from-scratch]" >&2
	exit 2
}

have_jq() { command -v jq >/dev/null 2>&1; }

spec_path() { # <id|path> → 实际谱文件路径
	case "$1" in
	*/* | *.json) printf '%s' "$1" ;;
	*) printf '%s/%s.json' "$JOBS_DIR" "$1" ;;
	esac
}

# ---------------- schema 校验 ----------------
validate_spec() { # <path>；返回 0 或用 stderr 报错 + 返回 1
	local p=$1 errs=""
	[ -f "$p" ] || { echo "spec 不存在：$p" >&2; return 1; }
	jq empty "$p" >/dev/null 2>&1 || { echo "spec 不是合法 JSON：$p" >&2; return 1; }
	local id
	id=$(jq -r '.id // empty' "$p")
	[ -n "$id" ] || errs="$errs id 必填"
	region() { # region <key> <required>
		local k=$1 req=$2 n
		n=$(jq --arg k "$k" 'if has($k) then (.[$k] | length) else 0 end' "$p")
		if [ "$req" = 1 ] && [ "$n" = 0 ]; then errs="$errs $k 必填且非空"; fi
		jq -r --arg k "$k" '(.[$k] // []) | to_entries[] | .key as $i | .value | "\($k)\t\($i)\t\(.name // "")\t\((.argv // []) | length)"' "$p" |
			while IFS=$'\t' read -r key idx name nargs; do
				[ -n "$name" ] || echo "$key[$idx] 缺 name" >&2
				[ "$nargs" -ge 1 ] || echo "$key[$idx]（$name）argv 必填且非空" >&2
			done
	}
	# 结构性问题用一次 jq 判（避免多次解释器启动）
	local jerr
	jerr=$(jq -r '
		[ (if (.steps|type) != "array" or (.steps|length)==0 then "steps 必填且非空" else empty end),
		  (if has("pre") and ((.pre|type) != "array") then "pre 必须是数组" else empty end),
		  (if has("judge") and ((.judge|type) != "array") then "judge 必须是数组" else empty end),
		  (if has("box_total") and ((.box_total|type) != "number" or .box_total <= 0) then "box_total 必须是正数" else empty end),
		  ( ( ( .pre // [] ) + .steps + ( .judge // [] ) )[] | select((.name|type) != "string" or (.name|length)==0) | "条目缺 name" ),
		  ( ( ( .pre // [] ) + .steps + ( .judge // [] ) )[] | select((.argv|type) != "array" or (.argv|length)==0) | "条目 \(.name) 的 argv 必须是非空数组" ),
		  ( ( ( .pre // [] ) + .steps + ( .judge // [] ) )[] | select(has("box") and ((.box|type) != "number" or .box <= 0)) | "条目 \(.name) 的 box 必须是正数" )
		] | .[]' "$p" 2>/dev/null)
	[ -z "$jerr" ] || errs="$errs $(printf '%s' "$jerr" | tr '\n' ';')"
	if [ -n "${errs// /}" ]; then
		echo "spec 校验失败（$p）：$errs" >&2
		return 1
	fi
	return 0
}

# ---------------- new ----------------
cmd_new() {
	local id=${1:-}
	[ -n "$id" ] || die_usage "new 需要 <id>"
	shift
	local title="todo" needs=1
	while [ $# -gt 0 ]; do
		case "$1" in
		--title) shift; title=${1:-todo} ;;
		--needs-device) needs=1 ;;
		--no-device) needs=0 ;;
		*) die_usage "new 未知参数 $1" ;;
		esac
		shift
	done
	have_jq || { echo "device-job: 缺 jq" >&2; exit 2; }
	mkdir -p "$JOBS_DIR" || exit 1
	local p="$JOBS_DIR/$id.json"
	[ -e "$p" ] && { echo "device-job: $p 已存在（不覆盖）" >&2; exit 1; }
	cat >"$p" <<EOF
{
  "id": "$id",
  "title": "$title",
  "needs_device": $([ "$needs" = 1 ] && echo true || echo false),
  "box_total": 1800,
  "pre": [
    {"name": "who", "argv": ["device/scripts/device-ctl", "who"]}
  ],
  "steps": [
    {"name": "todo-step", "argv": ["device/scripts/device-ctl", "ssh", "uname -r"], "box": 60}
  ],
  "judge": [
    {"name": "quick", "argv": ["device/scripts/device-regression.sh", "--quick", "--json"], "expect_rc": 0}
  ],
  "note": "把上面的占位步骤换成真实动作；需要按键/插拔的步骤不要写进来（那是用户的操作）"
}
EOF
	echo "[device-job] 生成 spec：$p"
	echo "  下一步：编辑 spec（argv 数组）→ device/scripts/device-job.sh validate $id → device/scripts/device-job.sh run $id --dry-run"
}

# ---------------- 运行 ----------------
journal() { # journal <file> <json>
	printf '%s\n' "$2" >>"$1"
}

step_argv_json() { jq -c --arg k "$1" --argjson i "$2" ".[\$k][\$i].argv" "$SPEC"; }
step_field() { jq -r --arg k "$1" --argjson i "$2" --arg f "$3" "(.[\$k][\$i][\$f]) // empty" "$SPEC"; }
step_count() { jq -r --arg k "$1" "if has(\$k) then (.[\$k] | length) else 0 end" "$SPEC"; }

run_one() { # run_one <kind> <index> <name> <box> <argv-json> → 写 STEP_RC / STEP_MS
	local kind=$1 idx=$2 name=$3 box=$4 argvj=$5 t0 t1
	local -a argv
	mapfile -t argv < <(printf '%s' "$argvj" | jq -r '.[]')
	t0=$(date +%s%N)
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s/%s: %s\n' "$kind" "$name" "${argv[*]}"
		STEP_RC=0
		STEP_MS=0
		return 0
	fi
	{
		echo "== $kind/$name =="
		echo "argv: ${argv[*]}"
		timeout -k 5 "$box" "${argv[@]}" 2>&1
	} >"$RUN_DIR/steps/$kind-$name.log" 2>&1
	STEP_RC=$?
	t1=$(date +%s%N)
	STEP_MS=$(((t1 - t0) / 1000000))
	return 0
}

cmd_run() {
	local specarg=${1:-}
	[ -n "$specarg" ] || die_usage "run 需要 <id|spec>"
	SPEC=$(spec_path "$specarg")
	have_jq || { echo "device-job: 缺 jq" >&2; exit 2; }
	validate_spec "$SPEC" || exit 2

	ID=$(jq -r '.id' "$SPEC")
	TITLE=$(jq -r '.title // ""' "$SPEC")
	NEEDS=$(jq -r 'if has("needs_device") then (.needs_device|tostring) else "true" end' "$SPEC")
	BOX=$(jq -r '(.box_total // 3600)' "$SPEC")

	local ts
	ts=$(date +%Y%m%dT%H%M%S)
	if [ "$DRY" = 1 ]; then
		# dry-run 不落盘：日志与 state 都指向 /dev/null，运行目录用临时目录并在退出时清理
		DRY_TMP=$(mktemp -d "${TMPDIR:-/tmp}/device-job-dry.XXXXXX")
		RUN_DIR=$DRY_TMP
		mkdir -p "$RUN_DIR/steps"
		STATE=/dev/null
		JOURNAL=/dev/null
		trap 'rm -rf "${DRY_TMP:-}"' EXIT
	else
		STATE_DIR=$OUT_DIR/$ID
		mkdir -p "$STATE_DIR" || exit 1
		STATE=$STATE_DIR/state.json
		[ -f "$STATE" ] || echo '{"done":[]}' >"$STATE"
		if [ "$FROM_SCRATCH" = 1 ]; then echo '{"done":[]}' >"$STATE"; fi
		RUN_DIR=$STATE_DIR/$ts
		mkdir -p "$RUN_DIR/steps" || exit 1
		JOURNAL=$RUN_DIR/journal.jsonl
	fi

	if [ "$DRY" = 1 ]; then
		echo "== device-job dry-run：$ID（$TITLE）needs_device=$NEEDS box_total=$BOX =="
	else
		echo "== device-job $ID（$TITLE）· needs_device=$NEEDS · box_total=$BOX =="
	fi

	# 设备锁：整笔事务持锁（子进程继承 fd 9）
	if [ "$NEEDS" = "true" ] && [ "$DRY" = 0 ]; then
		if [ ! -f "$LOCK_LIB" ]; then
			echo "[device-job] 缺 $LOCK_LIB（device-lock 的唯一实现）" >&2
			exit 1
		fi
		# shellcheck disable=SC1090
		. "$LOCK_LIB"
		device_lock_acquire || exit 1
		echo "[lock] acquired（整笔 job 期间持有）"
	fi

	START=$(date +%s)
	over_budget() { [ $(($(date +%s) - START)) -ge "$BOX" ]; }

	fail_now() { # fail_now <stage> <name> <rc> <ms> <detail>
		journal "$JOURNAL" "$(jq -cn --arg st "$1" --arg nm "$2" --argjson rc "$3" --argjson ms "$4" --arg d "$5" \
			'{stage:$st,name:$nm,rc:$rc,ms:$ms,detail:$d,ts:(now|todate)}')"
		finish 1 "$1/$2 rc=$3 · $5"
	}

	finish() { # finish <rc> <reason>
		local rc=$1 reason=$2
		if [ "$DRY" = 0 ]; then
			jq -n --arg id "$ID" --argjson rc "$rc" --arg reason "$reason" --arg run "$(basename "$RUN_DIR")" \
				--argjson ms "$((($(date +%s) - START) * 1000))" \
				'{id:$id,rc:$rc,reason:$reason,run:$run,ms:$ms}' >"$RUN_DIR/summary.json"
		fi
		if [ "$JSON" = 1 ]; then
			if [ "$DRY" = 1 ]; then
				echo "{\"id\":\"$ID\",\"rc\":$rc,\"reason\":\"$reason\",\"dry_run\":true}"
			else
				cat "$RUN_DIR/summary.json"
			fi
		else
			echo "== 结论 rc=$rc · $reason =="
			[ "$DRY" = 0 ] && echo "   journal: $JOURNAL"
		fi
		exit "$rc"
	}

	# ---- pre（阻断性前置断言）----
	local n i name box argvj
	n=$(step_count pre)
	for ((i = 0; i < n; i++)); do
		name=$(step_field pre "$i" name)
		box=$(step_field pre "$i" box)
		[ -n "$box" ] || box=60
		argvj=$(step_argv_json pre "$i")
		run_one pre "$i" "$name" "$box" "$argvj"
		if [ "$STEP_RC" != 0 ]; then
			journal "$JOURNAL" "$(jq -cn --arg nm "$name" --argjson rc "$STEP_RC" --argjson ms "$STEP_MS" \
				'{stage:"pre",name:$nm,rc:$rc,ms:$ms,ts:(now|todate)}')"
			fail_now pre "$name" "$STEP_RC" "$STEP_MS" "前置断言失败 ⇒ 整笔不执行（未动设备）"
		fi
		journal "$JOURNAL" "$(jq -cn --arg nm "$name" --argjson rc 0 --argjson ms "$STEP_MS" \
			'{stage:"pre",name:$nm,rc:0,ms:$ms,ts:(now|todate)}')"
		[ "$JSON" = 0 ] && [ "$DRY" = 0 ] && printf '[pre ok] %s (%sms)\n' "$name" "$STEP_MS"
	done

	# ---- steps（可续跑）----
	n=$(step_count steps)
	for ((i = 0; i < n; i++)); do
		name=$(step_field steps "$i" name)
		box=$(step_field steps "$i" box)
		[ -n "$box" ] || box=300
		argvj=$(step_argv_json steps "$i")
		if [ "$RESUME" = 1 ] && [ "$FROM_SCRATCH" = 0 ] && jq -e --arg nm "$name" '.done | index($nm)' "$STATE" >/dev/null 2>&1; then
			[ "$JSON" = 0 ] && printf '[skip done] %s（--from-scratch 可重跑）\n' "$name"
			journal "$JOURNAL" "$(jq -cn --arg nm "$name" '{stage:"steps",name:$nm,skipped:true,ts:(now|todate)}')"
			continue
		fi
		over_budget && fail_now steps "$name" 124 0 "整笔超 box_total=${BOX}s ⇒ 停"
		run_one steps "$i" "$name" "$box" "$argvj"
		if [ "$STEP_RC" != 0 ]; then
			journal "$JOURNAL" "$(jq -cn --arg nm "$name" --argjson rc "$STEP_RC" --argjson ms "$STEP_MS" \
				'{stage:"steps",name:$nm,rc:$rc,ms:$ms,ts:(now|todate)}')"
			fail_now steps "$name" "$STEP_RC" "$STEP_MS" "步骤失败 ⇒ 停（已完成的步骤记在 state，--resume 续跑）"
		fi
		if [ "$DRY" = 0 ]; then
			jq --arg nm "$name" '.done += [$nm] | .done |= (unique)' "$STATE" >"$STATE.tmp" && mv "$STATE.tmp" "$STATE"
		fi
		journal "$JOURNAL" "$(jq -cn --arg nm "$name" --argjson rc 0 --argjson ms "$STEP_MS" \
			'{stage:"steps",name:$nm,rc:0,ms:$ms,ts:(now|todate)}')"
		[ "$JSON" = 0 ] && printf '[ok] %s (%sms)\n' "$name" "$STEP_MS"
	done

	# ---- judge（每次必跑，不缓存）----
	n=$(step_count judge)
	for ((i = 0; i < n; i++)); do
		name=$(step_field judge "$i" name)
		box=$(step_field judge "$i" box)
		[ -n "$box" ] || box=300
		local want
		want=$(jq -r --argjson i "$i" '.judge[$i].expect_rc // 0' "$SPEC")
		argvj=$(step_argv_json judge "$i")
		run_one judge "$i" "$name" "$box" "$argvj"
		if [ "$STEP_RC" != "$want" ]; then
			journal "$JOURNAL" "$(jq -cn --arg nm "$name" --argjson rc "$STEP_RC" --argjson want "$want" --argjson ms "$STEP_MS" \
				'{stage:"judge",name:$nm,rc:$rc,want:$want,ms:$ms,ts:(now|todate)}')"
			fail_now judge "$name" "$STEP_RC" "$STEP_MS" "判据不符（want rc=$want）"
		fi
		journal "$JOURNAL" "$(jq -cn --arg nm "$name" --argjson rc "$STEP_RC" --argjson ms "$STEP_MS" \
			'{stage:"judge",name:$nm,rc:$rc,ms:$ms,ts:(now|todate)}')"
		[ "$JSON" = 0 ] && printf '[judge ok] %s (rc=%s, %sms)\n' "$name" "$STEP_RC" "$STEP_MS"
	done

	finish 0 "全部步骤与判据通过"
}

# ---------------- list / status ----------------
cmd_list() {
	have_jq || { echo "device-job: 缺 jq" >&2; exit 2; }
	local f id title st
	printf '%-32s %-8s %-6s %s\n' JOB 状态 已完成 标题
	for f in "$JOBS_DIR"/*.json; do
		[ -e "$f" ] || continue
		id=$(jq -r '.id // "?"' "$f")
		title=$(jq -r '.title // ""' "$f")
		st="queued"
		if [ -f "$OUT_DIR/$id/state.json" ]; then
			local n
			n=$(jq -r '.done | length' "$OUT_DIR/$id/state.json" 2>/dev/null || echo 0)
			st="$([ "$n" -gt 0 ] && echo partial || echo fresh)"
		fi
		local last
		last=$(ls -1d "$OUT_DIR/$id"/*/ 2>/dev/null | tail -1)
		if [ -n "$last" ] && [ -f "$last/summary.json" ]; then
			st="rc=$(jq -r '.rc' "$last/summary.json")"
		fi
		printf '%-32s %-8s %-6s %s\n' "$id" "$st" "$(jq -r '.done | length' "$OUT_DIR/$id/state.json" 2>/dev/null || echo 0)" "$title"
	done
}

cmd_status() {
	local id=${1:-}
	[ -n "$id" ] || die_usage "status 需要 <id>"
	local d=$OUT_DIR/$id
	[ -d "$d" ] || { echo "device-job: 无运行记录 $d" >&2; exit 1; }
	echo "== $id =="
	[ -f "$d/state.json" ] && echo "已完成步骤：$(jq -r '.done | join(", ")' "$d/state.json")"
	local last
	last=$(ls -1d "$d"/*/ 2>/dev/null | tail -1)
	[ -n "$last" ] || { echo "（无运行目录）"; return 0; }
	[ -f "$last/summary.json" ] && cat "$last/summary.json"
	[ -f "$last/journal.jsonl" ] && { echo "-- journal --"; tail -10 "$last/journal.jsonl"; }
}

# ---------------- selftest ----------------
selftest() {
	local pass=0 total=0 tmp
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/device-job-selftest.XXXXXX") || return 1
	trap 'rm -rf "${tmp:-}"' EXIT
	chk() { total=$((total + 1)); if eval "$2"; then pass=$((pass + 1)); echo "  ok   $1"; else echo "  FAIL $1"; fi }

	mkdir -p "$tmp/bin"
	cat >"$tmp/bin/stub" <<'EOS'
#!/bin/bash
echo "stub $*"
[ -n "${STUB_FAIL_ON:-}" ] && [ "$1" = "$STUB_FAIL_ON" ] && exit 1
[ -n "${STUB_RC:-}" ] && exit "$STUB_RC"
exit 0
EOS
	chmod +x "$tmp/bin/stub"

	local S=$tmp/spec.json
	mk() { # mk <file> <pre-rc> <steps...>
		cat >"$1" <<EOF
{"id":"$2","title":"自检","needs_device":false,"box_total":60,
 "pre":[{"name":"pre1","argv":["$tmp/bin/stub","ok"]}],
 "steps":[{"name":"s1","argv":["$tmp/bin/stub","one"],"box":10},
          {"name":"s2","argv":["$tmp/bin/stub","two"],"box":10}],
 "judge":[{"name":"j1","argv":["$tmp/bin/stub","judge"],"expect_rc":${3:-0}}]}
EOF
	}

	mk "$S" good 0
	export DEVICE_JOBS_DIR=$tmp/jobs DEVICE_JOBS_OUT=$tmp/out
	local rc=0
	bash "$ROOT/device/scripts/device-job.sh" validate "$S" >/dev/null 2>&1 || rc=$?
	chk "validate 合法 spec ⇒ rc=0" '[ "$rc" = 0 ]'

	rc=0
	bash "$ROOT/device/scripts/device-job.sh" run "$S" >"$tmp/o1" 2>&1 || rc=$?
	chk "全绿 ⇒ rc=0" '[ "$rc" = 0 ]'
	chk "journal 记 pre+2 步+judge" '[ "$(cat "$tmp"/out/good/*/journal.jsonl | grep -c "\"stage\"")" -ge 4 ]'
	chk "state 记了 done 两步" '[ "$(jq -r ".done|length" "$tmp/out/good/state.json")" = 2 ]'
	chk "summary 存在且 rc=0" '[ "$(jq -r .rc "$tmp"/out/good/*/summary.json)" = 0 ]'

	# resume：done 的两步必须跳过
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" run "$S" >"$tmp/o2" 2>&1 || rc=$?
	chk "resume 跳过已完成步骤" 'grep -q "\[skip done\] s1" "$tmp/o2"'
	# --from-scratch：必须重跑
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" run "$S" --from-scratch >"$tmp/o3" 2>&1 || rc=$?
	chk "--from-scratch 重跑 s1" 'grep -q "\[ok\] s1" "$tmp/o3"'

	# pre 失败 ⇒ 整笔不执行
	cat >"$S" <<EOF
{"id":"prebad","title":"x","needs_device":false,
 "pre":[{"name":"pre1","argv":["$tmp/bin/stub","fail"]}],
 "steps":[{"name":"s1","argv":["$tmp/bin/stub","one"],"box":10}]}
EOF
	rc=0
	STUB_RC=1 bash "$ROOT/device/scripts/device-job.sh" run "$S" >"$tmp/o4" 2>&1 || rc=$?
	chk "pre 失败 ⇒ rc=1" '[ "$rc" = 1 ]'
	chk "pre 失败不跑 steps" '! grep -q "\[ok\] s1" "$tmp/o4"'
	chk "pre 失败文案" 'grep -q "未动设备" "$tmp/o4"'

	# 步骤失败 ⇒ 停，且 state 只记成功的前序
	mk "$S" stepbad 0
	rc=0
	STUB_FAIL_ON=two bash "$ROOT/device/scripts/device-job.sh" run "$S" >"$tmp/o5" 2>&1 || rc=$?
	chk "步骤失败 ⇒ rc=1" '[ "$rc" = 1 ]'
	chk "步骤失败文案" 'grep -q "步骤失败" "$tmp/o5"'

	# judge 不符 ⇒ rc=1（判据不缓存）
	mk "$S" judgebad 7
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" run "$S" >"$tmp/o6" 2>&1 || rc=$?
	chk "judge 不符 ⇒ rc=1" '[ "$rc" = 1 ]'
	chk "judge 文案含 want" 'grep -q "want rc=7" "$tmp/o6"'
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" run "$S" --from-scratch >"$tmp/o7" 2>&1 || rc=$?
	chk "judge 每轮都重跑（不缓存）" 'grep -q "\[judge ok\]\|判据不符" "$tmp/o7"'

	# schema 负向
	for bad in '{"id":"x","steps":[]}' '{"title":"no id","steps":[{"name":"a","argv":["x"]}]}' \
		'{"id":"x","steps":[{"name":"a"}]}' '{"id":"x","steps":[{"name":"a","argv":[]}]}' \
		'{"id":"x","steps":[{"name":"a","argv":["x"],"box":0}]}' 'not json'; do
		printf '%s' "$bad" >"$tmp/bad.json"
		rc=0
		bash "$ROOT/device/scripts/device-job.sh" validate "$tmp/bad.json" >/dev/null 2>&1 || rc=$?
		chk "坏 spec 判红：$(printf '%s' "$bad" | cut -c1-28)" '[ "$rc" = 2 ]'
	done

	# dry-run：不执行任何 argv
	rm -f "$tmp/stubcalled"
	cat >"$S" <<EOF
{"id":"dry","title":"x","needs_device":true,
 "steps":[{"name":"s1","argv":["sh","-c","touch $tmp/stubcalled"],"box":10}]}
EOF
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" run "$S" --dry-run >"$tmp/o8" 2>&1 || rc=$?
	chk "dry-run rc=0" '[ "$rc" = 0 ]'
	chk "dry-run 不执行 argv" '[ ! -e "$tmp/stubcalled" ]'
	chk "dry-run 不取设备锁" 'grep -q "dry-run" "$tmp/o8" && ! grep -q "acquired" "$tmp/o8"'

	# new 子命令不覆盖
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" new t1 --title "自检" >/dev/null 2>&1 || rc=$?
	chk "new 生成骨架" '[ "$rc" = 0 ] && [ -f "$tmp/jobs/t1.json" ]'
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" new t1 >/dev/null 2>&1 || rc=$?
	chk "new 不覆盖" '[ "$rc" = 1 ]'
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" validate t1 >/dev/null 2>&1 || rc=$?
	chk "骨架可通过 validate" '[ "$rc" = 0 ]'

	# list
	rc=0
	bash "$ROOT/device/scripts/device-job.sh" list >"$tmp/o9" 2>&1 || rc=$?
	chk "list rc=0 且含 t1" '[ "$rc" = 0 ] && grep -q t1 "$tmp/o9"'

	echo "== device-job selftest $pass/$total PASS =="
	[ "$pass" = "$total" ]
}

# ---------------- 参数解析 ----------------
[ $# -ge 1 ] || die_usage "缺子命令"
CMD=$1
shift
args=()
while [ $# -gt 0 ]; do
	case "$1" in
	--json) JSON=1 ;;
	--dry-run) DRY=1 ;;
	--from-scratch) FROM_SCRATCH=1; RESUME=0 ;;
	--resume) RESUME=1; FROM_SCRATCH=0 ;;
	--title | --no-device | --needs-device) args+=("$@"); shift ;;  # 仅 new 用，原样透传（带值的一次）
	-h | --help) usage; exit 0 ;;
	--selftest) selftest; exit $? ;;
	-*) die_usage "未知选项 $1" ;;
	*) args+=("$1") ;;
	esac
	shift
done

case "$CMD" in
--selftest | selftest) selftest; exit $? ;;
new) cmd_new "${args[@]}" ;;
run) cmd_run "${args[@]}" ;;
list) cmd_list ;;
status) cmd_status "${args[@]}" ;;
validate)
	[ -n "${args[0]:-}" ] || die_usage "validate 需要 <id|spec>"
	have_jq || { echo "device-job: 缺 jq" >&2; exit 2; }
	validate_spec "$(spec_path "${args[0]}")" && { echo "[device-job] spec OK：$(spec_path "${args[0]}")"; exit 0; }
	exit 2
	;;
-h | --help) usage ;;
*) die_usage "未知子命令：$CMD" ;;
esac
