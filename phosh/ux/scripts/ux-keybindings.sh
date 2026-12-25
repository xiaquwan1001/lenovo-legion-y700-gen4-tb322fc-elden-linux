#!/usr/bin/env bash
# ux-keybindings.sh — 真机 UX 键位口径（可复跑、幂等）：外接键盘 Alt+Tab 走「phosh 抽屉里的窗口切换器」
#
# 背景（T115）：
#   ① 2026-12-10 一阶（零代码）：phoc 0.59 把 `<Alt>Tab` 绑在 `switch-applications` 上，实现是
#      `keybindings.c:775-780`（上游自留 TODO）+ `seat.c:1536` 的 peek_tail/nth(1)「两档轮转、零 UI」；
#      真正的应用切换器是 phosh 抽屉 ⇒ 把 Alt+Tab 从 phoc 手里拿走，交给 phosh。
#   ② 2026-12-10 二阶（本版，自编 phosh `+elden3`）：phosh 新增 `cycle_application_view_{next,prev}`
#      两个动作（复用 `org.gnome.shell.keybindings shift-overview-{up,down}` 这两个 phosh 从不消费的槽位，
#      避免新增 gsettings-desktop-schemas key）⇒ Alt+Tab 首次按下展开抽屉并聚焦当前窗口，
#      **再按**在 MRU 顺序里步进到下一个窗口，`<Shift><Alt>Tab` 反向。
#
# 用法：
#   phosh/ux/scripts/ux-keybindings.sh check   # 只读：打印五处现值 + 判定（默认）
#   phosh/ux/scripts/ux-keybindings.sh apply   # 幂等写入设备用户 dconf（经 ssh 以 xuqianhui1001 身份）
#   phosh/ux/scripts/ux-keybindings.sh revert  # 回到发行版默认
#
# 判据（apply 后 check 必须全绿）：
#   switch-applications          == ['<Super>Tab']                     （不含 <Alt>Tab ⇒ phoc 不抢）
#   switch-applications-backward == ['<Shift><Super>Tab']              （不含 <Shift><Alt>Tab ⇒ phoc 不抢）
#   shift-overview-up            ⊇ ['<Alt>Tab']                        （phosh cycle next）
#   shift-overview-down          ⊇ ['<Shift><Alt>Tab']                 （phosh cycle prev）
#   toggle-application-view      == ['<Super>a']                       （一阶口径作废：Alt+Tab 归 cycle，不再进 toggle）
# 前置：设备 phosh 必须是带 cycle 动作的自编件（+elden3 起）；否则 Alt+Tab 会「什么都不发生」，
#   check 会先看 `/usr/libexec/phosh` 里有没有 `shift-overview-up` 字符串来判这一面。
# 说明：用户 dconf 优先于任何 gschema override ⇒ 持久化靠本脚本，而不是打包件（重装/重置 dconf 后重跑 apply）。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
. "$ROOT/device/scripts/lib-ssh.sh" 2>/dev/null || { echo "ux-keybindings: 缺少 device/scripts/lib-ssh.sh" >&2; exit 2; }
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

STATE=$(as_user 'for k in \
	"org.gnome.desktop.wm.keybindings switch-applications" \
	"org.gnome.desktop.wm.keybindings switch-applications-backward" \
	"org.gnome.shell.keybindings shift-overview-up" \
	"org.gnome.shell.keybindings shift-overview-down" \
	"org.gnome.shell.keybindings toggle-application-view"; do
	  printf "%s|" "$(gsettings get $k)"; done')
[ -n "$STATE" ] || { echo "ux-keybindings: 设备不可达或取不到 gsettings（ssh ${TAB} / 用户 ${DEV_USER}）" >&2; exit 2; }
IFS='|' read -r SW SWB UP DOWN TOGV _ <<<"$STATE"

# phosh 件是否带 cycle 动作（键名字符串编进 .rodata；一阶旧件里没有）
PHOSH_HAS_CYCLE=$(S 'strings /usr/libexec/phosh 2>/dev/null | grep -cx shift-overview-up' 20 2>/dev/null | tr -dc '0-9')
[ -n "$PHOSH_HAS_CYCLE" ] || PHOSH_HAS_CYCLE=unknown

judge() {
	local ok=0
	case "$PHOSH_HAS_CYCLE" in
	unknown) echo "WARN  取不到 /usr/libexec/phosh 的字符串（设备不可达/strings 缺席）⇒ cycle 动作那一面未判" ;;
	0) echo "FAIL  /usr/libexec/phosh 里没有 shift-overview-up ⇒ 设备 phosh 还是旧的（需 +elden3 件），Alt+Tab 会无反应"; ok=1 ;;
	esac
	case "$SW" in *"'<Alt>Tab'"*) echo "FAIL  switch-applications 仍含 <Alt>Tab（phoc 会先抢键做两档轮转）"; ok=1;; esac
	case "$SWB" in *"'<Shift><Alt>Tab'"*) echo "FAIL  switch-applications-backward 仍含 <Shift><Alt>Tab（phoc 会抢反向键）"; ok=1;; esac
	case "$UP" in *"'<Alt>Tab'"*) ;; *) echo "FAIL  shift-overview-up 不含 <Alt>Tab（Alt+Tab 到不了 phosh 切换器）"; ok=1;; esac
	case "$DOWN" in *"'<Shift><Alt>Tab'"*) ;; *) echo "FAIL  shift-overview-down 不含 <Shift><Alt>Tab（反向切换缺失）"; ok=1;; esac
	case "$TOGV" in *"'<Alt>Tab'"*) echo "FAIL  toggle-application-view 仍含 <Alt>Tab（与 cycle 抢同一 accelerator，后到的订阅会被拒）"; ok=1;; esac
	return $ok
}

case "${1:-check}" in
check)
	echo "switch-applications          = $SW"
	echo "switch-applications-backward = $SWB"
	echo "shift-overview-up            = $UP"
	echo "shift-overview-down          = $DOWN"
	echo "toggle-application-view      = $TOGV"
	echo "phosh 带 cycle 动作          = $([ "$PHOSH_HAS_CYCLE" = 1 ] && echo yes || echo "NO($PHOSH_HAS_CYCLE)")"
	judge && echo "== 键位口径 OK（Alt+Tab ⇒ 抽屉切换器；再按 = MRU 步进；Shift+Alt+Tab 反向）==" \
	      || { echo "== 键位口径未达标 ⇒ 跑 $0 apply =="; exit 1; }
	;;
apply)
	as_user "gsettings set org.gnome.desktop.wm.keybindings switch-applications \"['<Super>Tab']\"" >/dev/null
	as_user "gsettings set org.gnome.desktop.wm.keybindings switch-applications-backward \"['<Shift><Super>Tab']\"" >/dev/null
	as_user "gsettings set org.gnome.shell.keybindings shift-overview-up \"['<Alt>Tab']\"" >/dev/null
	as_user "gsettings set org.gnome.shell.keybindings shift-overview-down \"['<Shift><Alt>Tab']\"" >/dev/null
	as_user "gsettings set org.gnome.shell.keybindings toggle-application-view \"['<Super>a']\"" >/dev/null
	echo "applied（用户 $DEV_USER）"; exec "$0" check
	;;
revert)
	as_user "gsettings reset org.gnome.desktop.wm.keybindings switch-applications" >/dev/null
	as_user "gsettings reset org.gnome.desktop.wm.keybindings switch-applications-backward" >/dev/null
	as_user "gsettings reset org.gnome.shell.keybindings shift-overview-up" >/dev/null
	as_user "gsettings reset org.gnome.shell.keybindings shift-overview-down" >/dev/null
	as_user "gsettings reset org.gnome.shell.keybindings toggle-application-view" >/dev/null
	echo "reverted"; exec "$0" check
	;;
*) sed -n '3,26p' "$0"; exit 2 ;;
esac
