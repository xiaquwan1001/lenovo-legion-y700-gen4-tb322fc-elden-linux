#!/bin/bash
# ime-single-stack.sh — 把「中文输入法」在设备上收敛成**单一栈**（0.59；stock 官方四包 / overlay 本地补丁两态）
#
# 2026-12-27 N4 两态适配（task t-20261226-da2eaf）：
#   · 自动判状态：IME_STATE=stock（sid 官方 0.59 四包，无 /usr/local overlay）或 overlay（本地旧补丁件在位），
#     也可用 env IME_STATE=stock|overlay 强制。
#   · 每个检查带 [stock] / [overlay] / [obsolete] 标签：
#       [stock]    = 现役 stock 0.59 也必判的协议/全局/引脚/事件类；
#       [overlay]  = 仅在 overlay 件在位时判（官方四包无这些本地件，不误红）；
#       [obsolete] = 旧 fcitx5/focusd 单栈收敛路，stock 根只报 SKIP（不判红）。
#   · 无设备/无会话时 --check 不再 exit 9 误红：列出全部检查项与标签并给 SKIP。
#
# 为什么要有（2026-11-24 设备窗轮，用户报「输入法键盘无法唤起」）：
#   项目里同时存在两套 IME 部署路径，且都在 `daily-baseline.sh` 里被"保住"：
#     ① 老路 fcitx5（`--disable waylandim`）+ fcitx5-ime-toggle + fcitx5-indicator +
#        `elden-ime-focusd`（kimpanel → `sm.puri.OSK0.SetVisible`）+ `GTK_IM_MODULE=fcitx`；
#     ② 新路 phosh-osk-stevia（0.59 overlay 件；T66 起替代 stub）+ B 案 RIME completer（`Completers=rime`，
#        中文候选在 OSK 内产生，不需要 fcitx）。
#   两者在 `zwp_input_method_v2`（每个 seat 只允许一个 client）上互斥，且退出/进入不互知：
#     * 从应用网格点 `Fcitx 5` ⇒ fcitx5 以**默认**参数起（waylandim 已加载）⇒ 抢走 IM 槽；
#     * osk-stub 只印一行 `pos-input-method-WARNING: Input method unavailable`，
#       `Visible` 仍可被设成 true，**但键盘永远不显示**（layer surface 一直 set_margin -200）。
#   另一条独立的坑（本轮真根因）：`org.gnome.desktop.a11y.applications screen-keyboard-enabled`
#   为 false 时，osk-stub 的 `set_surface_prop_surface_visible()` 无条件把 visible 置 FALSE
#   （`phosh-osk-stub.c:221-238`）⇒ 收到 activate 也不弹。重建根后该项是默认 false。
#
# 用法：
#   ime/zh-ime/scripts/ime-single-stack.sh            # = --check（只读）
#   ime/zh-ime/scripts/ime-single-stack.sh --apply    # 收敛成单栈（幂等；可 --rollback）
#   ime/zh-ime/scripts/ime-single-stack.sh --rollback # 回到老路（fcitx5 自启 + focusd + 图钉/指示器）
#
# 判据（--check 全绿 = 单栈成立）：
#   C1 `screen-keyboard-enabled` = true            （OSK 能弹的硬前提）
#   C2 `mobi.phosh.osk.Completers default` = pipe（0.59）/ rime（0.46 且 Rime schema 在）
#      ⇒ pipe：另查 `Completers.Pipe command` 指向的脚本存在且可执行；
#      ⇒ rime 但本机无 `Completers.Rime` schema（0.59）⇒ SKIP（「0.59 无 Rime schema」，不计 FAIL）
#   C3 `mobi.phosh.osk.Completers.Rime user-data` 非空且目录存在（#713）——**schema 在才判**，
#      0.59 无该 schema ⇒ SKIP/N/A（不计 FAIL；词典由 pipe 后端承担）
#   C4 会话里没有 fcitx5 进程 / unit 未 enable      （IM 槽不被抢）
#   C5 fcitx5-indicator / elden-ime-focusd 未 active（老路的两个常驻件）
#   C6 应用网格里 `org.fcitx.Fcitx5.desktop` 已 NoDisplay（误点即毁键盘）
#   C7 osk-stevia 在跑、持有 sm.puri.OSK0、本 boot 无 `Input method unavailable`
#   C8 每键震动链在位（0.59 lfb：二进制 lfb 触发符 + feedbackd 主题 + 马达 FF 节点）
#   C9 每页候选数已抬（0.59 = /etc/environment 的 ELDEN_PINYIN_LIMIT；RIME page_size 不再适用）
#
# 回退：`--rollback` 只做「解除 mask + 恢复 wants 链接 + 删 NoDisplay 覆盖」，
#       不动 osk-stub（它本来就在），也不改 gsettings（两栈都要求 user-data 非空）。

set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
. "$ROOT/device/scripts/lib-ssh.sh"

MODE=check
case "${1:-}" in
	""|--check) MODE=check ;;
	--apply) MODE=apply ;;
	--rollback) MODE=rollback ;;
	-h|--help) sed -n '2,40p' "$0"; exit 0 ;;
	*) echo "用法: $0 [--check|--apply|--rollback]" >&2; exit 2 ;;
esac

fail=0
skipn=0
# 每个检查的标签（按编号）：C1/C2/C3/C7 = stock 协议/全局/引脚/事件；C4/C5/C6 = obsolete 旧路；C8/C9 = overlay 本地件
check_tag() {
	case "$1" in
		C1*|C2*|C3*|C7*|C0*) echo stock ;;
		C4*|C5*|C6*) echo obsolete ;;
		C8*|C9*) echo overlay ;;
		*) echo stock ;;
	esac
}
ok()   { printf '  OK    [%s] %s\n' "$(check_tag "$1")" "$*"; }
no()   { printf '  FAIL  [%s] %s\n' "$(check_tag "$1")" "$*"; fail=$((fail+1)); }
fix()  { printf '  FIX   [%s] %s\n' "$(check_tag "$1")" "$*"; }
warn() { printf '  WARN  [%s] %s\n' "$(check_tag "$1")" "$*"; }
skip() { printf '  SKIP  [%s] %s\n' "$(check_tag "$1")" "$*"; skipn=$((skipn+1)); }

list_checks() { # 无设备/无会话时只打印检查项与标签（纯主机离线，不判红）
	cat <<'EOF'
  SKIP  [stock]    C1 screen-keyboard-enabled=true（全局 a11y 开关）
  SKIP  [stock]    C2 mobi.phosh.osk.Completers default / Pipe command（completer 协议）
  SKIP  [stock]    C3 Completers.Rime user-data（schema 在才判；0.59 stock N/A）
  SKIP  [obsolete] C4 fcitx5 进程/自启（旧单栈收敛路；stock 不判）
  SKIP  [obsolete] C5 fcitx5-indicator / elden-ime-focusd（旧路常驻件）
  SKIP  [obsolete] C6 应用网格 Fcitx 5 入口（旧路误入口）
  SKIP  [stock]    C7 phosh-osk-stevi 进程 / sm.puri.OSK0 持有者 / 本 boot 事件（引脚/事件）
  SKIP  [overlay]  C8 每键震动 lfb 链（仅 overlay 本地件在位时判）
  SKIP  [overlay]  C9 ELDEN_PINYIN_LIMIT 每页候选数（仅 overlay helper 在位时判）
EOF
}

# 会话用户 / uid（appliance 模式：uid 1001；按 uid>=1000 且 /home 下首个账号自动发现）
TAB_LINE=$(S "awk -F: '\$3>=1000 && \$3<65534 && \$6 ~ /^\\/home\\// {print \$1\":\"\$3\":\"\$4; exit}' /etc/passwd" 12 2>/dev/null || true)
U=${TAB_LINE%%:*}; rest=${TAB_LINE#*:}; UID_N=${rest%%:*}; G=${rest##*:}
if [ -z "${U:-}" ] || [ -z "${UID_N:-}" ]; then
	echo "== ime-single-stack（$MODE）设备=$TAB 状态=UNKNOWN（无设备/无会话） =="
	list_checks
	echo "结果: SKIP（无设备/无会话；列出检查项，不误红）"
	echo "screen_teardown=N/A (无设备/无会话: 无法熄屏)"
	exit 0
fi
STATE=${IME_STATE:-auto}
if [ "$STATE" = auto ]; then
	_ov=$(S "if [ -x /usr/local/bin/phosh-osk-stevia ] || [ -e /usr/local/share/glib-2.0/schemas/mobi.phosh.osk.Completers.Rime.gschema.xml ]; then echo yes; else echo no; fi" 12 2>/dev/null | tr -d '\r\n')
	[ "$_ov" = yes ] && STATE=overlay || STATE=stock
fi
case "$STATE" in stock|overlay) ;; *) echo "IME_STATE 只能是 stock|overlay（得到 $STATE）" >&2; exit 2;; esac
NR="XDG_RUNTIME_DIR=/run/user/$UID_N DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_N/bus"
HOME_DIR="/home/$U"

# 远端：以会话用户跑一段 sh（带会话总线）。
# ★不要写成 `su -l U -c '...'` 里再套单引号——嵌套引号会把 awk/gsettings 的参数吃掉（本轮实测：
#   `busctl ... awk '$1=="sm.puri.OSK0"'` 在 as_user 里恒返回空）。统一 base64 传脚本。
as_user() {
	local b
	b=$(printf '%s\n' "export $NR" "$1" | base64 -w0)
	S "printf %s $b | base64 -d | su -l $U -s /bin/sh" 30
}
# 纯计数/单值取用：**不要**靠 grep 的退出码判 0（`grep -cx` 命中 0 条时 rc=1）
cnt() { S "$1; true" 15 2>/dev/null | tr -d '\r\n'; }
# 收尾统一屏态终态：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
teardown_screen() {
	local out tdout tdrc=0
	out=${IME_TEARDOWN_OUT:-$ROOT/device/out/ime-single-stack-teardown-$(date -u +%Y%m%dT%H%M%SZ)}
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then echo "screen_teardown=FAIL reason=missing-helper"; return 4; fi
	tdout=$(bash "$SCREEN_TEARDOWN_SH" --out "$out" 2>&1) || tdrc=$?
	printf '%s\n' "$tdout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' || true
	return "$tdrc"
}

echo "== ime-single-stack（$MODE）设备=$TAB 用户=$U($UID_N) 状态=$STATE =="

if [ "$MODE" = rollback ]; then
	echo "-- rollback：恢复老路（fcitx5 自启 + focusd/indicator wants + 可见入口）"
	S --stdin 60 <<EOS
set -u
asuser() { su -l $U -c "XDG_RUNTIME_DIR=/run/user/$UID_N DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_N/bus \$*"; }
asuser "systemctl --user unmask fcitx5.service fcitx5-indicator.service elden-ime-focusd.service" || true
mkdir -p /etc/systemd/user/graphical-session.target.wants
ln -sf /etc/systemd/user/fcitx5.service /etc/systemd/user/graphical-session.target.wants/fcitx5.service
ln -sf ../elden-ime-focusd.service /etc/systemd/user/graphical-session.target.wants/elden-ime-focusd.service
rm -f $HOME_DIR/.local/share/applications/org.fcitx.Fcitx5.desktop \\
      $HOME_DIR/.local/share/applications/org.fcitx.fcitx5-config-qt.desktop
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database $HOME_DIR/.local/share/applications || true
echo rollback-done
EOS
	echo "回退完成：重登（或 systemctl --user start fcitx5）后老路生效。"
	teardown_screen || true
	exit 0
fi

# ------------------------------------------------------------------ C1 screen-keyboard-enabled
SKE=$(as_user "gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled" 2>/dev/null | tr -d "'")
# 2026-11-25：只写 dconf 用户库不够 —— 2026-11-24 设过 true，**断电重启后回落到 false**（键盘又不弹）。
# 改用 system-db + lock 钉死（dconf 的 key 锁 ⇒ 任何会话都改不动），且可跨重启。
LOCKF=/etc/dconf/db/local.d/locks/00-elden-ime
SYSF=/etc/dconf/db/local.d/00-elden-ime
locked=no
S "grep -qs screen-keyboard-enabled $LOCKF && test -f /etc/dconf/db/local && echo yes || echo no" 12 >/tmp/.c1lock 2>/dev/null
[ "$(cat /tmp/.c1lock 2>/dev/null)" = yes ] && locked=yes
if [ "$SKE" = true ] && [ "$locked" = yes ]; then ok "C1 screen-keyboard-enabled=true（system-db 已锁）"
elif [ "$MODE" = check ]; then no "C1 screen-keyboard-enabled=${SKE:-查不到} lock=${locked}（false 或没锁 ⇒ osk-stub 收到 activate 也不弹 / 重启就回落，phosh-osk-stub.c:221-238）"
else
	S --stdin 90 <<EOS
set -u
mkdir -p /etc/dconf/db/local.d/locks /etc/dconf/profile
grep -qs '^system-db:local' /etc/dconf/profile/user || printf 'user-db:user\nsystem-db:local\n' >> /etc/dconf/profile/user
cat > $SYSF <<'D'
[org/gnome/desktop/a11y/applications]
screen-keyboard-enabled=true
D
cat > $LOCKF <<'L'
/org/gnome/desktop/a11y/applications/screen-keyboard-enabled
L
command -v dconf >/dev/null 2>&1 || apt-get install -y --no-install-recommends dconf-cli >/dev/null 2>&1 || true
dconf update >/dev/null 2>&1 || true
EOS
	as_user "gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled true" >/dev/null 2>&1 || true
	fix "C1 已用 system-db+lock 钉住 screen-keyboard-enabled=true（dconf-cli 缺失时自动装）"
fi

# ------------------------------------------------------------------ C2 候选后端（引擎名 = mobi.phosh.osk.Completers default）
# 两版共存，判据不硬编码版本号，只按**本机 schema 现态**分叉：
#   0.46（phosh-osk-stub）：引擎名 'rime'，后端 = in-tree RIME completer（C3 查 user-data 目录）。
#   0.59（stevia）        ：无 in-tree Rime completer（stevia-059 README §3 选 (a)；schema 只有
#                           `Completers`/`Completers.Pipe`）⇒ 中文候选走 'pipe' 引擎（pos-completer-manager.c:92
#                           只认名字 "pipe"），其 `Completers.Pipe command` 指向 pipe 后端脚本。
# 判定：pipe ⇒ 再验 Pipe command 可执行；rime ⇒ schema 在则按 0.46 语义 PASS，schema 不在则 SKIP（不计 FAIL）。
HAS_RIME=$(cnt "gsettings list-schemas 2>/dev/null | grep -qx mobi.phosh.osk.Completers.Rime && echo yes || echo no")
COMP=$(as_user "gsettings get mobi.phosh.osk.Completers default" 2>/dev/null | tr -d "'\"" | tr '[:upper:]' '[:lower:]')
PCMD=$(as_user "gsettings get mobi.phosh.osk.Completers.Pipe command" 2>/dev/null | tr -d "'\"")
# 值是脚本路径（也可能只是 PATH 上的名字，实测设备上曾是 'cat'）⇒ 绝对路径查 -x，否则查 command -v
PCMD_OK=$(cnt "if [ -z '$PCMD' ]; then echo no; elif [ -x '$PCMD' ]; then echo yes; elif command -v '$PCMD' >/dev/null 2>&1; then echo yes; else echo no; fi")
pipe_fix=no
case "$COMP" in
	pipe)
		if [ "$PCMD_OK" = yes ]; then ok "C2 Completers default=pipe；Pipe command=$PCMD（存在且可执行）"
		elif [ "$MODE" = check ]; then no "C2 Completers default=pipe，但 Pipe command=${PCMD:-空} 不存在/不可执行 ⇒ 无中文候选"
		else pipe_fix=yes; fi ;;
	rime)
		if [ "$HAS_RIME" = yes ]; then ok "C2 Completers default=rime（本机 schema 有 Completers.Rime ⇒ 0.46 in-tree 引擎路径可用）"
		else
			skip "C2 Completers default=rime，但本机 schema 无 Completers.Rime（0.59 无 Rime schema）⇒ 该值不出候选；按 0.59 判法 = SKIP（不计 FAIL）"
			[ "$MODE" = apply ] && pipe_fix=yes
		fi ;;
	"")
		if [ "$STATE" = stock ]; then skip "C2 Completers default 为空（stock 0.59 允许不启用 pipe completer；无候选 = 设计态，不误红）"
		elif [ "$MODE" = check ]; then no "C2 Completers default 读不到（gsettings 不可用，或会话总线没通）"
		else pipe_fix=yes; fi ;;
	*)
		if [ "$MODE" = check ]; then no "C2 Completers default=$COMP（应为 pipe；0.59 manager 只认 \"pipe\"，其它值 = 无候选）"
		else pipe_fix=yes; fi ;;
esac
if [ "$pipe_fix" = yes ]; then
	as_user "gsettings set mobi.phosh.osk.Completers default 'pipe'" >/dev/null 2>&1 || true
	PCMD=$(as_user "gsettings get mobi.phosh.osk.Completers.Pipe command" 2>/dev/null | tr -d "'\"")
	PCMD_OK=$(cnt "if [ -n '$PCMD' ] && { [ -x '$PCMD' ] || command -v '$PCMD' >/dev/null 2>&1; }; then echo yes; else echo no; fi")
	if [ "$PCMD_OK" != yes ]; then
		as_user "gsettings set mobi.phosh.osk.Completers.Pipe command /usr/local/bin/elden-pinyin-completer" >/dev/null 2>&1 || true
	fi
	fix "C2 已设 Completers default=pipe（Pipe command 缺失时补 /usr/local/bin/elden-pinyin-completer）"
fi

# ------------------------------------------------------------------ C3 RIME user-data（schema 在才判）
# #713：user-data 空串 ⇒ 用户词典不持久化。该键只存在于带 in-tree Rime completer 的那一版 schema；
# 0.59（stevia）没有 ⇒ N/A，不能当 FAIL（否则升 0.59 后本判据恒红，见 stevia-059 README §5-C3）。
if [ "$HAS_RIME" != yes ]; then
	skip "C3 Completers.Rime user-data：本机 schema 无 Completers.Rime（0.59 无 Rime schema）⇒ N/A（不计 FAIL；词典由 pipe 后端承担）"
else
	UD=$(as_user "gsettings get mobi.phosh.osk.Completers.Rime user-data" 2>/dev/null | tr -d "'\"")
	if [ -n "$UD" ] && S "test -d '$UD'" 10 >/dev/null 2>&1; then ok "C3 Rime user-data=$UD（目录在）"
	elif [ "$MODE" = check ]; then no "C3 Rime user-data=${UD:-查不到}（空串 ⇒ #713：用户词典不持久化）"
	else
		S "install -d -o $U -g ${G:-$U} $HOME_DIR/.local/share/rime" 20 >/dev/null 2>&1 || true
		as_user "gsettings set mobi.phosh.osk.Completers.Rime user-data $HOME_DIR/.local/share/rime" >/dev/null \
			&& fix "C3 已设 user-data=$HOME_DIR/.local/share/rime"
	fi
fi

# ------------------------------------------------------------------ C4 fcitx5 不在会话里（obsolete：旧单栈收敛路）
if [ "$STATE" = stock ]; then
	skip "C4 fcitx5 进程/自启（obsolete：stock 0.59 根允许 fcitx5 --disable waylandim 并存，不判红）"
else
FCPROCS=$(cnt "ps -eo comm | grep -cx fcitx5")
FCLINK=$(cnt "test -L /etc/systemd/user/graphical-session.target.wants/fcitx5.service && echo yes || echo no")
FCMASK=$(cnt "systemctl --user is-enabled fcitx5.service 2>/dev/null | head -1")
if [ "$FCPROCS" = 0 ] && [ "$FCLINK" = no ] && [ "$FCMASK" != enabled ] && [ "$FCMASK" != alias ]; then
	ok "C4 fcitx5 未运行、未自启（is-enabled=${FCMASK:-?}）"
elif [ "$MODE" = check ]; then
	no "C4 老路 fcitx5 仍在（进程=$FCPROCS wants链接=$FCLINK is-enabled=${FCMASK:-?}）⇒ 会抢 zwp_input_method_v2 槽，osk-stub 只印 'Input method unavailable'"
else
	S --stdin 60 <<EOS
set -u
asuser() { su -l $U -c "XDG_RUNTIME_DIR=/run/user/$UID_N DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_N/bus \$*"; }
rm -f /etc/systemd/user/graphical-session.target.wants/fcitx5.service
asuser "systemctl --user disable --now fcitx5.service" >/dev/null 2>&1 || true
asuser "systemctl --user mask fcitx5.service" >/dev/null 2>&1 || true
pkill -x fcitx5 || true
EOS
	fix "C4 已停/禁/mask fcitx5 并移除自启链接"
fi
fi

# ------------------------------------------------------------------ C5 老路常驻件（obsolete）
if [ "$STATE" = stock ]; then
	skip "C5 fcitx5-indicator / elden-ime-focusd（obsolete：旧路常驻件，stock 不判）"
else
ACT=$(cnt "ps -eo comm | grep -cE '^(fcitx5-indicator|elden-ime-focusd)\$'")
LNK=$(cnt "ls /etc/systemd/user/graphical-session.target.wants/ 2>/dev/null | grep -cE 'fcitx5-indicator|elden-ime-focusd'")
if [ "$ACT" = 0 ] && [ "$LNK" = 0 ]; then ok "C5 指示器/focusd 未运行、未自启"
elif [ "$MODE" = check ]; then no "C5 老路常驻件仍在（进程=$ACT wants链接=$LNK）⇒ 只在 fcitx5 路径有意义，留着会误导排障"
else
	S --stdin 60 <<EOS
set -u
rm -f /etc/systemd/user/graphical-session.target.wants/fcitx5-indicator.service \\
      /etc/systemd/user/graphical-session.target.wants/elden-ime-focusd.service
asuser() { su -l $U -c "XDG_RUNTIME_DIR=/run/user/$UID_N DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_N/bus \$*"; }
asuser "systemctl --user disable --now fcitx5-indicator.service elden-ime-focusd.service" >/dev/null 2>&1 || true
pkill -x fcitx5-indicator 2>/dev/null || true
pkill -x elden-ime-focusd 2>/dev/null || true
EOS
	fix "C5 已停用指示器/focusd 并移除自启链接（文件保留，--rollback 可恢复）"
fi
fi

# ------------------------------------------------------------------ C6 应用网格误入口（obsolete）
if [ "$STATE" = stock ]; then
	skip "C6 应用网格 Fcitx 5 入口（obsolete：旧路误入口，stock 不判）"
else
HID=$(cnt "grep -qs '^NoDisplay=true' $HOME_DIR/.local/share/applications/org.fcitx.Fcitx5.desktop && echo yes || echo no")
if [ "$HID" = yes ]; then ok "C6 应用网格 'Fcitx 5' 启动项已隐藏（NoDisplay=true）"
elif [ "$MODE" = check ]; then no "C6 应用网格仍能点开 'Fcitx 5'（以默认参数起 ⇒ waylandim 抢 IM 槽 ⇒ 键盘立刻永久不弹）"
else
	S --stdin 40 <<EOS
set -u
D=$HOME_DIR/.local/share/applications
mkdir -p "\$D" && chown $U:${G:-$U} "\$D" 2>/dev/null || true
for a in org.fcitx.Fcitx5 org.fcitx.fcitx5-config-qt; do
	printf '[Desktop Entry]\nType=Application\nName=%s (disabled: OSK 单栈)\nExec=/bin/true\nNoDisplay=true\nHidden=true\n' "\$a" > "\$D/\$a.desktop"
	chown $U:${G:-$U} "\$D/\$a.desktop" 2>/dev/null || true
done
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "\$D" >/dev/null 2>&1 || true
EOS
	fix "C6 已用 NoDisplay 覆盖隐藏 fcitx 启动项"
fi
fi

# ------------------------------------------------------------------ C7 osk-stub 健康
OSK=$(cnt "ps -eo comm | grep -cx 'phosh-osk-st\(ub\|evi\)'")
# 只看**当前实例**的日志：历史上（本 boot 早些时候）留下的 'Input method unavailable' 不算数，
# 否则一旦发生过就永远 FAIL（本轮实测踩过）。
OSKPID=$(cnt "ps -eo pid,comm | awk '\$2~ /^phosh-osk-st/{print \$1}' | head -1")
OWN=$(as_user "busctl --user list --no-legend 2>/dev/null | grep '^sm.puri.OSK0 ' | awk '{print \$2}'" 2>/dev/null | tr -d '\r\n')
if [ -n "$OSKPID" ]; then
	UNAV=$(cnt "journalctl -b _PID=$OSKPID --no-pager 2>/dev/null | grep -c 'Input method unavailable'")
else
	UNAV='?'
fi
if [ "$OSK" -ge 1 ] 2>/dev/null && [ -n "$OWN" ] && [ "$UNAV" = 0 ]; then
	ok "C7 osk-stevia 在跑（pid=$OWN）、持有 sm.puri.OSK0、本 boot 无 'Input method unavailable'"
elif [ "$MODE" = check ]; then
	no "C7 osk-stub 异常（进程=$OSK owner=${OWN:-无} 'Input method unavailable' 次数=${UNAV:-?}）"
else
	S "pkill -x phosh-osk-stevia" 12 >/dev/null 2>&1 || true
	sleep 2
	as_user "gdbus call --session -d sm.puri.OSK0 -o /sm/puri/OSK0 -m sm.puri.OSK0.SetVisible true" >/dev/null 2>&1 || true
	fix "C7 已重启 osk-stub（phosh 会在需要键盘时按需重拉）"
fi

# ------------------------------------------------------------------ C8 每键震动（haptic 钩子必须在件；overlay 本地件判据）
if [ "$STATE" = stock ]; then
	skip "C8 每键震动 lfb 链（overlay：stock 官方四包不判本地 lfb/主题件）"
else
# 2026-11-24 教训：重编 osk-stub 时只乘了 0003/0004/0005、**漏了** haptic 0001 与 layout 0002，
# 结果「震动悄无声息地没了」，而文档还写着"未上机"。判据 = 装的那颗二进制里必须有钩子字符串
# + 会话环境有开关 + 马达 FF 节点在。
# 0.59 起 haptic/sound 补丁作废（上游 lfb 已吸收，stevia-059-build-20261129.md §1）：判据改 lfb 链 =
# 二进制 lfb 符号在 + lfb 主题在位（feedbackd themes）+ 马达 FF 节点在。ELDEN_OSK_HAPTIC_* 链已废弃。
# 件路径现查（2026-12-03 修）：forky 迁移（T88/T91）后 OSK 执行体是**包内** `/usr/bin/phosh-osk-stevia`，
# 旧口径 `/usr/local/bin/phosh-osk-stevia` 已不存在 ⇒ C8 恒 0（假红）。按 `command -v` 解析，找不到才回退包路径。
OSKBIN=$(command -v phosh-osk-stevia 2>/dev/null || echo /usr/bin/phosh-osk-stevia)
HAPBIN=$(cnt "strings $OSKBIN 2>/dev/null | grep -c lfb_event_trigger_feedback_async")
HAPENV=$(cnt "test -f /usr/share/feedbackd/themes/default.json && echo 1")
HAPDEV=$(cnt "test -e /dev/input/event2 && echo yes || echo no")
if [ "${HAPBIN:-0}" -ge 1 ] 2>/dev/null && [ "${HAPENV:-0}" -ge 1 ] 2>/dev/null && [ "$HAPDEV" = yes ]; then
	ok "C8 每键震动链在位（0.59 lfb：二进制含 lfb 触发符、default.json 主题在、/dev/input/event2 在）"
elif [ "$MODE" = check ]; then
	no "C8 每键震动链缺失（lfb 符号=${HAPBIN:-?} 主题=${HAPENV:-?} event2=${HAPDEV:-?}）⇒ 需 feedbackd-common 主题 + event2；震动手感为人工判据"
else
	warn "C8 震动链缺失：装 feedbackd-common（主题）/核对 event2（脚本不自动修马达）"
fi
fi

# ------------------------------------------------------------------ C9 每页候选数（overlay：pipe helper 的 ELDEN_PINYIN_LIMIT；stock 不判）
if [ "$STATE" = stock ]; then
	skip "C9 ELDEN_PINYIN_LIMIT（overlay：stock 官方四包无本地 helper，不判红）"
else
# elden-pinyin-completer 每次 spawn 读 ELDEN_PINYIN_LIMIT（默认 9）；/etc/environment 写 20 抬到翻页量级。
PS=$(cnt "grep -s '^ELDEN_PINYIN_LIMIT=' /etc/environment | head -1")
if echo "${PS:-}" | grep -qE 'ELDEN_PINYIN_LIMIT=([1-9][0-9]|[6-9])\b'; then
	ok "C9 每页候选数已抬（/etc/environment: $PS）"
elif [ "$MODE" = check ]; then
	no "C9 每页候选数仍是默认 9（${PS:-/etc/environment 无 ELDEN_PINYIN_LIMIT}）⇒ 写 ELDEN_PINYIN_LIMIT=20"
else
	S "grep -qs '^ELDEN_PINYIN_LIMIT=' /etc/environment || printf 'ELDEN_PINYIN_LIMIT=20\n' >> /etc/environment" 20 >/dev/null 2>&1 || true
	fix "C9 已写 /etc/environment（ELDEN_PINYIN_LIMIT=20；下次会话登录生效，或重启 greetd）"
fi
fi

echo
# 收尾统一屏态终态：设备侧探针/配置夹具结束后熄屏并读回 drm_dpms=Off（幂等；防亮屏过夜）
TD_RC=0
teardown_screen || TD_RC=$?
if [ "$TD_RC" != 0 ]; then echo "screen_teardown=FAIL rc=$TD_RC"; fail=$((fail + 1)); fi
if [ "$fail" -eq 0 ]; then
	echo "结果: 单栈成立（FAIL=0 SKIP=$skipn；SKIP = 本机 schema 没有该键的 N/A 判据）"
	# device/archive/20261219-reports-old/device-ctl-integration-20261130.md 候选 #12：判据强度不变（仍靠人看），只把文字拆成
	# 「机器旁证 + 人看判据」两行。机器那一条只能证 wlrctl 里存在 toplevel，**不等于**按键链通。
	echo "机器部分（旁证，非判据升级）：device/scripts/device-ctl unlock && device/scripts/device-ctl assert-window 'osk|OSK'"
	echo "  ★这只证 osk toplevel 在（wlrctl list 命中），不证键盘真弹出、也不证按键进入应用 —— 输入框不收键 / 候选窗不出，它照样 PASS"
	echo "人看部分（判据本体）：点任意输入框（Firefox 地址栏最省事）→ 键盘应弹出；打 nihao 应出候选。"
	exit 0
fi
echo "结果: 未收敛（FAIL=$fail SKIP=$skipn）—— 加 --apply 修；要回老路用 --rollback"
exit 1
