#!/usr/bin/env bash
# ux-keybindings.sh — 真机 UX 键位口径（可复跑、幂等）：外接键盘 Alt+Tab 走「抽屉切换」而不是 phoc 的两档轮转
#
# 背景（T115，2026-12-10）：phoc 0.59 把 `switch-applications` 绑在 `<Alt>Tab` 上，实现是
# `keybindings.c:775-780`（上游自留 TODO）+ `seat.c:1536` 的 peek_tail/nth(1)「两档轮转、零 UI」；
# 真正的应用切换器是 phosh 的抽屉（`home.c:520 toggle_application_view_action`，键名
# `org.gnome.shell.keybindings toggle-application-view`）。⇒ 把 Alt+Tab 从 phoc 手里拿走、交给 phosh 抽屉，
# **零代码**即可复用底部栏下拉那套切换菜单。
#
# 用法：
#   scripts/ux-keybindings.sh check   # 只读：打印三处现值 + 判定（默认）
#   scripts/ux-keybindings.sh apply   # 幂等写入设备用户 dconf（经 ssh 以 xuqianhui1001 身份）
#   scripts/ux-keybindings.sh revert  # 回到发行版默认
#
# 判据（apply 后 check 必须全绿）：
#   switch-applications        == ['<Super>Tab']            （不含 <Alt>Tab）
#   toggle-application-view    ⊇ ['<Super>a','<Alt>Tab']    （含 <Alt>Tab）
# 说明：用户 dconf 优先于任何 gschema override ⇒ 持久化靠本脚本，而不是打包件（重装/重置 dconf 后重跑 apply）。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/scripts/lib-ssh.sh" 2>/dev/null || { echo "ux-keybindings: 缺少 scripts/lib-ssh.sh" >&2; exit 2; }
DEV_USER=${DEV_USER:-xuqianhui1001}
DEV_UID=${DEV_UID:-1001}

# 以设备侧普通用户身份跑一段 shell：命令走 base64 传输，避免多层引号被吃掉（实测 su -c "…" 嵌套会碎）
as_user() {
	local b64
	b64=$(printf '%s' "$1" | base64 -w0)
	S --stdin 20 <<EOS
su - $DEV_USER -c "XDG_RUNTIME_DIR=/run/user/$DEV_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$DEV_UID/bus sh -c \"echo $b64 | base64 -d | sh\"" 2>&1
EOS
}

STATE=$(as_user 'printf "%s|" "$(gsettings get org.gnome.desktop.wm.keybindings switch-applications)" "$(gsettings get org.gnome.shell.keybindings toggle-application-view)"')
[ -n "$STATE" ] || { echo "ux-keybindings: 设备不可达或取不到 gsettings（ssh ${TAB} / 用户 ${DEV_USER}）" >&2; exit 2; }
SW=${STATE%%|*}; TOGV=${STATE#*|}; TOGV=${TOGV%|}

judge() {
	local ok=0
	case "$SW" in *"'<Alt>Tab'"*) echo "FAIL  switch-applications 仍含 <Alt>Tab（phoc 会先抢键做两档轮转）"; ok=1;; esac
	case "$TOGV" in *"'<Alt>Tab'"*) ;; *) echo "FAIL  toggle-application-view 不含 <Alt>Tab（Alt+Tab 到不了抽屉）"; ok=1;; esac
	return $ok
}

case "${1:-check}" in
check)
	echo "switch-applications     = $SW"
	echo "toggle-application-view = $TOGV"
	judge && echo "== 键位口径 OK（Alt+Tab ⇒ phosh 抽屉）==" || { echo "== 键位口径未达标 ⇒ 跑 $0 apply =="; exit 1; }
	;;
apply)
	as_user "gsettings set org.gnome.desktop.wm.keybindings switch-applications \"['<Super>Tab']\"" >/dev/null
	as_user "gsettings set org.gnome.shell.keybindings toggle-application-view \"['<Super>a','<Alt>Tab']\"" >/dev/null
	echo "applied（用户 $DEV_USER）"; exec "$0" check
	;;
revert)
	as_user "gsettings reset org.gnome.desktop.wm.keybindings switch-applications" >/dev/null
	as_user "gsettings reset org.gnome.shell.keybindings toggle-application-view" >/dev/null
	echo "reverted"; exec "$0" check
	;;
*) sed -n '3,20p' "$0"; exit 2 ;;
esac
