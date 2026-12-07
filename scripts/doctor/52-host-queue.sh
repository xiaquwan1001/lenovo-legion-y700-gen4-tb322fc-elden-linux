#!/bin/bash
# 52-host-queue.sh — §52 只读巡检队列门（`elden-host-queue.timer` 每 15 min 无人值守跑）。
#
# 立此节的原因（2026-12-08 门禁机械化盘点 reports/reorg-gates-20261208.md §1.1③）：
#   host-queue 是**无人值守的常驻件**：用户态 timer 每 15 min 起一次，跑 bot-review / pending-due
#   之类只读作业。它的安全边界是「不碰设备、不外发、低优先级、单实例」——这条边界此前只被
#   2026-12-04 那个**一次性轮次门**验过一次；轮次归档后，有人给巡检件加一行 ssh 或 curl，
#   或把 timer 周期/安装逻辑改坏，就再没有机器判据（`grep -rl host-queue scripts/doctor/` 曾为空）。
#   本节只搬判据本体，**不搬**当轮报告锚点（REPORT.md 存在性、引用者计数这类一次性断言已删）。
#
# 判据（A 静态不变量 / S 分层自测 / X 阴性控制）：
#   A1 `bash -n` 通过
#   A2 依赖 jq 在位（缺 ⇒ 后续真跑判据 SKIP，不判绿）
#   A3 入口面在：--selftest/--dry-run/--json/--list/--force/--only/--install-timer/--timer-status
#   A4 安全边界：设备通道 0 处（ssh/fastboot/192.168.7.1）、外发调用 0 处（curl/wget/sendmail/git push）
#   A5 资源纪律：`timeout -k` ≥2、`nice -n 19` + `ionice -c3`、`flock -n 8` 单实例锁
#   A6 timer 出口：`OnCalendar=*-*-* *:0/15:00`（15 min）+ 安装含 daemon-reload + enable --now
#   S1 timer unit 已装（~/.config/systemd/user/elden-host-queue.timer）：装了就问
#      `systemctl --user list-timers` 认不认得；没装/systemd 不可用 ⇒ `[warn] SKIP`（判据未核）
#   S2 最近一次 service `Result`：success ⇒ ok；无运行记录 ⇒ SKIP；其它 ⇒ FAIL
#   S3 真跑（桩 spec，写盘锁在临时目录）：手机账本里出现非预期退码作业 ⇒ rc=1 且 digest 有「需要修」段
#   S4 真跑阳性对照：健康作业 ⇒ rc=0（证明 S3 的 rc=1 不是恒红）
#   X  副本里塞一行 `ssh` ⇒ A4 的设备通道判据必红（这条边界不是靠记性）
# 分档：静态 grep + 2 次桩真跑（各 ~0.05 s）⇒ 进 fast 档。
#   被委托件全量 `--selftest` 实测 5.7 s（26 断言，含 file-lock/节流重跑），超 fast 档预算
#   ⇒ 默认 **不跑**，只打 `[warn] SKIP ...（判据未核）`；要跑：`FORCE=1 scripts/doctor/52-host-queue.sh`。
# 反作弊：桩 spec / 副本 / digest 全在 mktemp 目录，真件只读、不写仓、不联网、不碰设备。
. "$(dirname "$0")/_lib.sh"

HQ="$HELPERS/host-queue.sh"
UNIT="$HOME/.config/systemd/user/elden-host-queue.timer"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '52. 只读巡检队列（host-queue：不碰设备/不外发/低优先级/单实例 + timer 出口）'

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor52.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# $1 = host-queue.sh 路径；$2 = 消息前缀（X 段对副本复用）
static_checks() {
	local f="$1" tag="$2" n _miss
	if bash -n "$f" 2>/dev/null; then
		ok "${tag}A1 bash -n 通过（$f）"
	else
		bad "${tag}A1 bash -n 失败（$f）⇒ 巡检队列整体不可用"
	fi
	if command -v jq >/dev/null 2>&1; then
		ok "${tag}A2 依赖 jq 在位（$(jq --version 2>/dev/null)）"
	else
		warnf "${tag}SKIP A2 缺 jq（队列 spec 解析依赖它；后续真跑判据未核）"
	fi
	_miss=""
	for opt in --selftest --dry-run --json --list --force --only --install-timer --timer-status; do
		grep -q -- "$opt" "$f" || _miss="$_miss $opt"
	done
	if [ -z "$_miss" ]; then
		ok "${tag}A3 入口面齐全（--selftest/--dry-run/--json/--list/--force/--only/--install-timer/--timer-status）"
	else
		bad "${tag}A3 缺入口：${_miss# }（期望 8 个都在）"
	fi
	n=$(grep -cE '\b(ssh|fastboot)\b|192\.168\.7\.1' "$f" || true)
	if [ "$n" = 0 ]; then
		ok "${tag}A4 不碰设备（设备通道 0 处）"
	else
		bad "${tag}A4 出现 $n 处设备通道（期望 0：无人值守件绝不许碰设备）"
	fi
	n=$(grep -cE '\b(curl|wget|sendmail|git push)\b' "$f" || true)
	if [ "$n" = 0 ]; then
		ok "${tag}A4 不外发（外发调用 0 处）"
	else
		bad "${tag}A4 出现 $n 处外发调用（期望 0：外发只能走 send-approval 闸）"
	fi
	n=$(grep -c 'timeout -k' "$f" || true)
	if [ "$n" -ge 2 ]; then
		ok "${tag}A5 timeout -k 包裹 $n 处（≥2）"
	else
		bad "${tag}A5 timeout -k 仅 $n 处（期望 ≥2，全局规则 14）"
	fi
	if grep -q 'nice -n 19' "$f" && grep -q 'ionice -c3' "$f"; then
		ok "${tag}A5 低优先级在位（nice -n 19 + ionice -c3）"
	else
		bad "${tag}A5 缺低优先级（期望同时含 nice -n 19 与 ionice -c3）⇒ 巡检会抢前台负载"
	fi
	if grep -q 'flock -n 8' "$f"; then
		ok "${tag}A5 单实例锁在位（flock -n 8）"
	else
		bad "${tag}A5 缺单实例锁（期望 flock -n 8）⇒ 两轮巡检可能并发"
	fi
	if grep -q 'OnCalendar=\*-\*-\* \*:0/15:00' "$f"; then
		ok "${tag}A6 timer 周期在位（OnCalendar 每 15 min）"
	else
		bad "${tag}A6 timer 周期缺失（期望 OnCalendar=*-*-* *:0/15:00）"
	fi
	if grep -q 'daemon-reload' "$f" && grep -q 'enable --now' "$f"; then
		ok "${tag}A6 安装逻辑完整（daemon-reload + enable --now）"
	else
		bad "${tag}A6 安装逻辑不完整（期望同时含 daemon-reload 与 enable --now）"
	fi
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	if [ ! -f "$HQ" ]; then
		bad "缺 scripts/host-queue.sh（巡检队列本体不见了）"
	else
		static_checks "$HQ" ""

		# S1 timer unit
		# 2026-12-08（仓库重整）：原判据用 `list-timers <unit>`，在 doctor 并发多门时偶发 D-Bus 抖动
		# ⇒ 同一秒手跑为绿、门内为红（假红）。改成稳定两问：is-enabled + is-active；list-timers 只作补充证据。
		if [ ! -f "$UNIT" ]; then
			warnf "SKIP S1 timer unit 未安装（$UNIT 不存在；--install-timer 后再核）⇒ 判据未核"
		elif ! timeout -k 5 20 systemctl --user is-active --quiet elden-host-queue.timer 2>/dev/null \
			&& ! timeout -k 5 20 systemctl --user is-enabled --quiet elden-host-queue.timer 2>/dev/null; then
			if ! timeout -k 5 20 systemctl --user is-active --quiet elden-host-queue.timer >/dev/null 2>&1; then
				bad "S1 timer 未 enable/未 active（unit 文件在：$UNIT；期望 is-enabled=enabled 且 is-active=active）"
			fi
		elif timeout -k 5 20 systemctl --user is-enabled --quiet elden-host-queue.timer 2>/dev/null \
			&& timeout -k 5 20 systemctl --user is-active --quiet elden-host-queue.timer 2>/dev/null; then
			ok "S1 timer enabled + active（$(systemctl --user list-timers elden-host-queue.timer --no-pager 2>/dev/null | sed -n 2p | awk '{print "next="$0}' | cut -c1-40)…）"
		elif ! timeout -k 5 20 systemctl --user is-enabled --quiet elden-host-queue.timer 2>/dev/null; then
			bad "S1 timer 未 enable（unit 文件在：$UNIT；期望 is-enabled=enabled）"
		else
			bad "S1 timer inactive（enabled 但未起；期望 is-active=active）"
		fi

		# S2 最近一次 service 结果
		if timeout -k 5 20 systemctl --user list-timers elden-host-queue.timer --no-pager >/dev/null 2>&1; then
			_st=$(timeout -k 5 20 systemctl --user show -p Result --value elden-host-queue.service 2>/dev/null)
			case "$_st" in
			success) ok "S2 最近一次 service Result=success" ;;
			"") warnf "SKIP S2 无 elden-host-queue.service 运行记录（判据未核）" ;;
			*) bad "S2 最近一次 service Result=$_st（期望 success）⇒ 无人值守巡检在报错" ;;
			esac
		else
			warnf "SKIP S2 systemctl --user 不可用（判据未核）"
		fi

		# S3/S4 桩真跑（写盘锁在临时目录）
		if ! command -v jq >/dev/null 2>&1; then
			warnf "SKIP S3/S4 缺 jq（桩真跑未核）"
		else
			printf '%s' '{"jobs":[{"id":"bad-rc","argv":["sh","-c","exit 7"],"box":10,"ok_rc":[0]}]}' >"$TMPD/bad.json"
			_rc=0
			out=$(HOST_QUEUE_SPEC="$TMPD/bad.json" HOST_QUEUE_OUT="$TMPD/out-bad" timeout -k 5 60 bash "$HQ" 2>&1) || _rc=$?
			if [ "$_rc" -eq 1 ] && grep -q '^## 需要修' "$TMPD/out-bad/latest.md" 2>/dev/null; then
				ok "S3 非预期退码作业 ⇒ rc=1 且 digest 有「需要修」段（坏件不会被静默吞掉）"
			else
				bad "S3 非预期退码作业 期望 rc=1 + digest「需要修」，现查 rc=$_rc / digest=$(ls "$TMPD/out-bad" 2>/dev/null | head -1 | cut -c1-60)"
			fi
			printf '%s' '{"jobs":[{"id":"ok-rc","argv":["sh","-c","exit 0"],"box":10,"ok_rc":[0]}]}' >"$TMPD/ok.json"
			_rc=0
			out=$(HOST_QUEUE_SPEC="$TMPD/ok.json" HOST_QUEUE_OUT="$TMPD/out-ok" timeout -k 5 60 bash "$HQ" 2>&1) || _rc=$?
			if [ "$_rc" -eq 0 ] && grep -q 'ok=1 attention=0 error=0' "$TMPD/out-ok/latest.md" 2>/dev/null \
				&& ! grep -q '需要修' "$TMPD/out-ok/latest.md" 2>/dev/null; then
				ok "S4 健康作业 ⇒ rc=0 且 digest 无「需要修」段（阳性对照：S3 的 rc=1 不是恒红）"
			else
				bad "S4 健康作业 期望 rc=0 且 digest 'ok=1 attention=0 error=0'、无「需要修」段；现查 rc=$_rc"
			fi
		fi

		# S5 被委托件全量自检（默认跳过：5.7 s）
		if [ "${FORCE:-0}" = 1 ] || [ "${HOST_QUEUE_SELFTEST:-0}" = 1 ]; then
			_rc=0
			out=$(timeout -k 5 300 bash "$HQ" --selftest 2>&1) || _rc=$?
			_case=$(printf '%s' "$out" | sed -n 's/== host-queue selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS ==/\1/p')
			if [ "$_rc" -eq 0 ]; then
				ok "S5 被委托件 --selftest 全过（$_case）"
			else
				bad "S5 被委托件 --selftest rc=$_rc（$_case）：$(printf '%s' "$out" | grep -m3 '  FAIL' | tr '\n' ' ')"
			fi
		else
			printf '  [info] S5 全量 --selftest 本轮未跑（5.7 s 超 fast 档预算；判据未核、不是绿；FORCE=1 可跑）\n'
		fi
	fi
fi

# ---------------------------------------------------------------- X 阴性控制
if [ "$NO_SELFTEST" = 0 ] && [ -f "$HQ" ]; then
	printf '\n== 52-selftest 阴性控制（把副本改坏 ⇒ 对应判据必红） ==\n'
	{
		cat "$HQ"
		printf '\nssh root@192.168.7.1 true\n'
	} >"$TMPD/x1.sh"
	out=$(static_checks "$TMPD/x1.sh" "「副本」")
	if printf '%s' "$out" | grep -q 'A4 出现 .* 处设备通道'; then
		ok "X 副本塞一行 ssh ⇒ A4「不碰设备」判红（$(printf '%s' "$out" | grep '处设备通道' | sed 's/^ *\[FAIL\] //' | cut -c1-70)）"
	else
		bad "X 副本塞 ssh 后 A4 仍绿（漏判）⇒ 安全边界判据无判别力"
	fi
fi

[ "$SELFTEST_ONLY" = 1 ] && { [ "$FAILS" -eq 0 ] && echo "  SELFTEST OK（阴性控制全部按预期判红）" || echo "  SELFTEST FAIL（$FAILS 条）"; }
exit 0
