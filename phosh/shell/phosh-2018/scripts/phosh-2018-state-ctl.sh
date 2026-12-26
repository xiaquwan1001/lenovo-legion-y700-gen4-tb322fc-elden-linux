#!/bin/sh
# phosh-2018-state-ctl.sh — 读/注入 phosh !2018 rotation-manager 状态（gdb 附着 phosh 主线程）
#
# 来源：从 phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh 的内嵌 heredoc
#       （原 /tmp/phosh2018-rew-ctl.sh）抽出，供多条夹具用例共享（草案 §5 A5）。
#       **标签逐字保留**（STATE / SUGG / BUTTON），历史报告的读数可逐字对账；
#       注意 SUGG/BUTTON 是 gdb state 标签，**不是 journal 行**（草案 §3 O1a）。
#
# 设备侧运行（POSIX sh，整文件 scp 到 /tmp 后 `sh /tmp/phosh-2018-state-ctl.sh <子命令>`）：
#   state                  STATE/SUGG/BUTTON 三行 + widget 可见性（管道过滤 gdb 噪声）
#   state-raw              同 state 但不过滤任何 gdb 输出（含可见性 `$N = 0|1`、报错原文）
#   enum-vals              p PHOSH_STATE_LOCKED / PHOSH_STATE_OVERVIEW / PHOSH_STATE_BLANKED
#   set-mode N             phosh_rotation_manager_set_mode($rm, N)（1=SENSOR 2=SENSOR_SUGGEST…）
#   set-lock 0|1           phosh_rotation_manager_set_orientation_locked($rm, 0|1)
#   inject-orient NAME     phosh_rotation_suggestion_set_orientation($rm->suggestion, NAME)（白盒，绕输入链）
#   reset-sugg             phosh_rotation_suggestion_reset($rm->suggestion)
#   click-button           直接调 rotate-button.c 的 button_clicked 回调（g_signal "clicked" 目标）
#   button-anchor T [W H]  调纯函数 phosh_rotate_button_anchor_for(T, W, H, 48) 打期望锚点；
#                         不给 W/H 时用当前 monitor 的 width/height（像素）
#
# Env:
#   PHOSH_PID    指定 phosh pid（默认按 comm=phosh 现查第一个）
#   GDB_TIMEOUT  单次 gdb 附着上限秒数（默认 30）
#
# 说明：phosh 需带调试符号（既有被测件/stock 都可用字段名读 $rm->mode 等）；无符号时 gdb 会打错，本脚本不猜。
set -eu

GDB_TIMEOUT=${GDB_TIMEOUT:-30}

usage() {
	cat >&2 <<'EOF'
usage: phosh-2018-state-ctl.sh <子命令> [参数]
  state | state-raw | enum-vals
  set-mode N | set-lock 0|1
  inject-orient NAME | reset-sugg | click-button
  button-anchor T [W H]
EOF
	exit 2
}

pid=${PHOSH_PID:-}
if [ -z "$pid" ]; then
	pid=$(ps -eo pid=,comm= | awk '$2=="phosh"{print $1; exit}')
fi
[ -n "$pid" ] || { echo "phosh-2018-state-ctl: phosh not running" >&2; exit 1; }

# PhoshShell 用 G_DEFINE_TYPE_WITH_CODE + G_ADD_PRIVATE：私有结构在实例内偏移 PhoshShell_private_offset 处
run_gdb() {
	timeout -k 5 "$GDB_TIMEOUT" gdb -q -p "$pid" -batch \
		-ex "set pagination off" -ex "set confirm off" -ex "thread 1" \
		-ex 'set $rm = (PhoshRotationManager*)phosh_shell_get_rotation_manager(phosh_shell_get_default())' \
		"$@" 2>&1 | grep -vE '^\[New LWP|^\[Thread debugging|^Using host libthread|^\[Switching|^#0 |^0x[0-9a-f]+ in '
}

run_gdb_raw() {
	timeout -k 5 "$GDB_TIMEOUT" gdb -q -p "$pid" -batch \
		-ex "set pagination off" -ex "set confirm off" -ex "thread 1" \
		-ex 'set $rm = (PhoshRotationManager*)phosh_shell_get_rotation_manager(phosh_shell_get_default())' \
		"$@" 2>&1
}

print_state() { # 三行标签（与历史 harness 逐字一致）
	run_gdb \
		-ex 'printf "STATE mode=%d claimed=%d desired=%d lock=%d inhibited=%d blanked=%d shell=%u\n", $rm->mode, $rm->claimed, $rm->desired_claim, $rm->orientation_locked, $rm->suggestion_inhibited, $rm->blanked, phosh_shell_get_state(phosh_shell_get_default())' \
		-ex 'printf "SUGG orient=%s\n", ($rm->suggestion->orientation ? $rm->suggestion->orientation : "(null)")' \
		-ex 'set $priv = (PhoshShellPrivate*)((char*)phosh_shell_get_default() + PhoshShell_private_offset)' \
		-ex 'set $rb = $priv->rotate_button' \
		-ex 'printf "BUTTON transform=%d\n", ($rb ? $rb->suggested_transform : -1)'
}

print_widget_visible() { # GtkWidget 可见性是 libgtk 私有结构，单独调用；失败不影响上面的标签
	run_gdb \
		-ex 'set $priv = (PhoshShellPrivate*)((char*)phosh_shell_get_default() + PhoshShell_private_offset)' \
		-ex 'set $rb = $priv->rotate_button' \
		-ex 'p (int) gtk_widget_get_visible((GtkWidget*)$rb)' || true
}

cmd=${1:-}
[ -n "$cmd" ] || usage
[ $# -gt 0 ] && shift

case "$cmd" in
	state)
		print_state
		print_widget_visible
		;;
	state-raw)
		run_gdb_raw \
			-ex 'printf "STATE mode=%d claimed=%d desired=%d lock=%d inhibited=%d blanked=%d shell=%u\n", $rm->mode, $rm->claimed, $rm->desired_claim, $rm->orientation_locked, $rm->suggestion_inhibited, $rm->blanked, phosh_shell_get_state(phosh_shell_get_default())' \
			-ex 'printf "SUGG orient=%s\n", ($rm->suggestion->orientation ? $rm->suggestion->orientation : "(null)")' \
			-ex 'set $priv = (PhoshShellPrivate*)((char*)phosh_shell_get_default() + PhoshShell_private_offset)' \
			-ex 'set $rb = $priv->rotate_button' \
			-ex 'printf "BUTTON transform=%d\n", ($rb ? $rb->suggested_transform : -1)' \
			-ex 'p (int) gtk_widget_get_visible((GtkWidget*)$rb)'
		;;
	enum-vals)
		# 位值一律运行时读，不硬编码（草案 §2.3 判据 2）
		run_gdb_raw \
			-ex 'printf "PHOSH_STATE_LOCKED=%d\n", PHOSH_STATE_LOCKED' \
			-ex 'printf "PHOSH_STATE_OVERVIEW=%d\n", PHOSH_STATE_OVERVIEW' \
			-ex 'printf "PHOSH_STATE_BLANKED=%d\n", PHOSH_STATE_BLANKED'
		;;
	set-mode)
		[ $# -ge 1 ] || usage
		run_gdb -ex "call (void) phosh_rotation_manager_set_mode(\$rm, $1)"
		;;
	set-lock)
		[ $# -ge 1 ] || usage
		run_gdb -ex "call (void) phosh_rotation_manager_set_orientation_locked(\$rm, $1)"
		;;
	inject-orient)
		[ $# -ge 1 ] || usage
		run_gdb -ex "call (void) phosh_rotation_suggestion_set_orientation(\$rm->suggestion, \"$1\")"
		;;
	reset-sugg)
		run_gdb -ex 'call (void) phosh_rotation_suggestion_reset($rm->suggestion)'
		;;
	# 直接调用 rotate-button.c 的 button_clicked 回调（GtkButton clicked 信号连接的目标）
	click-button)
		run_gdb \
			-ex 'set $priv = (PhoshShellPrivate*)((char*)phosh_shell_get_default() + PhoshShell_private_offset)' \
			-ex 'set $rb = $priv->rotate_button' \
			-ex 'call (void) button_clicked($rb, (GtkButton*)$rb->button)'
		;;
	button-anchor)
		[ $# -ge 1 ] || usage
		t=$1
		case "$t" in
			''|*[!0-9]*) echo "phosh-2018-state-ctl: transform 需为 0..3 的数字：$t" >&2; exit 2 ;;
		esac
		if [ $# -ge 3 ]; then
			w=$2; h=$3
			run_gdb \
				-ex "printf \"ANCHOR transform=$t screen_w=$w screen_h=$h button_size=48\\n\"" \
				-ex "p phosh_rotate_button_anchor_for ($t, $w, $h, 48)"
		else
			run_gdb \
				-ex 'set $m = phosh_rotation_manager_get_monitor($rm)' \
				-ex 'printf "ANCHOR transform='"$t"' screen_w=%d screen_h=%d button_size=48\n", $m->width, $m->height' \
				-ex "p phosh_rotate_button_anchor_for ($t, \$m->width, \$m->height, 48)"
		fi
		;;
	*) usage ;;
esac
