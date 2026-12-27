#!/bin/sh
# tools/ime-text-input-capture.sh — IME 链路运行时取证件（客户端发出的 zwp_text_input_v3 请求 vs OSK 收到的
# zwp_input_method_v2 事件），供「foot 发了 enable/set_cursor_rectangle/disable，键盘侧到底收到什么」这类判定用。
#
# 为什么必须在**设备真会话**里跑（而不是本机 vscreen）：
#   IME 链路 = phoc（wlr_text_input_v3 + wlr_input_method_v2 中继；stock 0.59 官方包或旧 0.46 自编件）+ phosh + phosh-osk-stevia。
#   2026-12-27 N4 两态：IME_STATE=stock（sid 官方 0.59 四包）/ overlay（/usr/local 本地补丁件在位）；
#   每个前提检查带 [stock]/[overlay] 标签；会话用户/UID/HOME/OSK comm 不再硬编码个人名，均可 env 覆盖并按 /etc/passwd 自动发现。
#   headless sway（vscreen）只能证明「客户端真的发、本脚本的正则真打得到行」，证明不了 phoc 有没有中继给键盘。
#   vscreen 那一段的做法与原始输出见 reports/ime-text-input-capture-20261202.md §②。
#
# 纪律（硬约束，脚本按此写死）：
#   · **不重启 phoc / phosh / 会话 / 设备**；phoc 侧只读 journal，不注入环境变量（重启才能注入 ⇒ 不做）。
#   · 唯一会动的进程是 OSK（phosh-osk-stevia）：--run 里先 `systemctl --user set-environment WAYLAND_DEBUG=1`，
#     `systemctl --user stop` → **等进程与 D-Bus 名 `sm.puri.OSK0` 都空出来** → `start`（直接 pkill+restart 会撞名，
#     新进程以 "Failed to acquire DBus name" 退出并进入 1.2 s 一次的快速重启循环，OSK 侧日志整段作废），
#     **结束时无条件 unset-environment + 重启 OSK**（EXIT/INT/TERM trap，幂等）。
#   · 客户端侧那一步会**在用户 :0 会话里开可见窗口** ⇒ 只在 --run 里做；默认 --dry-run 只打印将执行的命令
#     + 环境检查，不改变任何会话状态。
#
# 用法（设备上，root；脚本只写 POSIX sh，整文件 scp 到 /tmp 再跑）：
#   scp tools/ime-text-input-capture.sh root@192.168.7.1:/tmp/
#   ssh root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --dry-run'          # 只检查，不动状态
#   ssh -t root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --run'           # 会开窗，按提示打字/切走
#   ssh -t root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --run --no-gtk4' # 只跑 foot（跳过 GTK4 对照）
# 已知口径坑（本脚本已处理，见 §"抽行"与 write_summary 的注）：
#   · WAYLAND_DEBUG 的时间戳**不是秒**：本环境实测同一段 18.05 s 运行的时间戳跨 18024（≈1000×），
#     设备上一次 wl-copy 的 0.04 s 运行跨 34.8（≈600×）⇒ SUMMARY 里客户端 t+ 会按实测比例归一，
#     并在旁边声明「结论以计数与序号对齐为准」。
#   · journald 里没有 SYSLOG_IDENTIFIER（`journalctl -t phosh-osk-stevi` = No entries），
#     OSK 侧日志必须用 `_COMM=phosh-osk-stevi`（内核截断到 15 字符）过滤。
# 输出目录：/tmp/ime-tti-<UTC>/{client.log,client.ime.log,osk.log,osk.ime.log,phoc.log,SUMMARY.md}
#   client.ime.log / osk.ime.log = 用本脚本同一套正则抽出来的行（SUMMARY 里也贴，并打到 stdout）。
#
# 退出码：0 = 取证完成（或 dry-run 正常）· 2 = 用法/前提不满足 · 130 = 被 Ctrl-C（已恢复 OSK 状态）

set -u

# ---------------------------------------------------------------- 会话常量（env 可覆盖；默认自动发现首个 uid>=1000 的 /home 账号）
_disc_uid=$(getent passwd 2>/dev/null | awk -F: '$3>=1000 && $3<65534 && $6 ~ /^\/home\// {print $3; exit}')
S_UID=${S_UID:-${_disc_uid:-1001}}
S_USER=${S_USER:-$(getent passwd "$S_UID" 2>/dev/null | cut -d: -f1)}
S_HOME=${S_HOME:-$(getent passwd "$S_UID" 2>/dev/null | cut -d: -f6)}
S_RUNTIME=${S_RUNTIME:-/run/user/$S_UID}
S_DBUS=${S_DBUS:-unix:path=/run/user/$S_UID/bus}
S_WAYLAND=${S_WAYLAND:-wayland-0}
OSK_UNIT=${OSK_UNIT:-mobi.phosh.OSK.service}
OSK_PAT='[p]hosh-osk-stevi'          # comm 截断到 15 字符 ⇒ 必须 -f 且用字符组防自匹配
IME_STATE=${IME_STATE:-auto}
if [ "$IME_STATE" = auto ]; then
    if [ -x /usr/local/bin/phosh-osk-stevia ] || [ -e /usr/local/share/glib-2.0/schemas/mobi.phosh.osk.Completers.Rime.gschema.xml ]; then
        IME_STATE=overlay
    else
        IME_STATE=stock
    fi
fi
# journald 里**没有** SYSLOG_IDENTIFIER（实测 `journalctl -t phosh-osk-stevi` = No entries），
# 唯一可用的稳定键是内核给的 `_COMM`（截断到 15 字符）；默认从当前运行进程名推导，仍可 env 覆盖。
OSK_IDENT=${OSK_IDENT:-$(ps -eo comm 2>/dev/null | grep -m1 '^phosh-osk-st' || true)}
OSK_IDENT=${OSK_IDENT:-phosh-osk-stevi}

MODE=dry-run
CLIENT_SECS=25
GTK4_SECS=15
OSK_SETTLE=6
WANT_GTK4=1
INSTRUMENT_OSK=0
OUTDIR=
OSK_TOUCHED=0

usage() {
    cat <<'EOF'
用法: sh ime-text-input-capture.sh [--dry-run|--run] [--client-secs N] [--gtk4-secs N]
                                   [--osk-settle N] [--no-gtk4] [--out DIR]

  --dry-run       （默认）只打印将执行的命令 + 环境检查；不改任何会话状态、不开窗、不重启 OSK
  --run           真取证：OSK 带 WAYLAND_DEBUG 重启 → 开 foot 窗等用户打字 → 收两侧日志 → 恢复 OSK
  --client-secs N 客户端窗口存活秒数（默认 25；够「聚焦→打字→切走」两轮）
  --gtk4-secs N   GTK4 阳性对照窗口存活秒数（默认 15）
  --osk-settle N  OSK 重启后等它就绪的秒数（默认 6）
  --no-gtk4       跳过 GTK4 阳性对照（只测 foot）
  --instrument-osk  **默认不做**：给 OSK 注入 WAYLAND_DEBUG 并重启它。本机 OSK 由
                   gnome-session（sm.puri.OSK0）启动，systemd unit 是第二条路径，撞名会
                   引发重启风暴并让整个会话重启（PITFALLS #818）⇒ 只在明确知道后果时用。
  --out DIR       输出目录（默认 /tmp/ime-tti-<UTC>）
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) MODE=dry-run ;;
        --run) MODE=run ;;
        --client-secs) shift; CLIENT_SECS=${1:?} ;;
        --gtk4-secs) shift; GTK4_SECS=${1:?} ;;
        --osk-settle) shift; OSK_SETTLE=${1:?} ;;
        --no-gtk4) WANT_GTK4=0 ;;
        --instrument-osk) INSTRUMENT_OSK=1 ;;
        --out) shift; OUTDIR=${1:?} ;;
        -h|--help) usage; exit 0 ;;
        *) printf '未知参数: %s\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

say() { printf '%s\n' "$*"; }
hr() { printf '%s\n' '--------------------------------------------------------------------------'; }
die() { printf 'FATAL: %s\n' "$*" >&2; exit 2; }

# 以会话用户身份跑一条命令（gsettings 以 root 读会拿到 schema 默认值，必须这样读）
asuser() {
    setpriv --reuid="$S_UID" --regid="$S_UID" --init-groups \
        env HOME="$S_HOME" USER="$S_USER" LOGNAME="$S_USER" \
            XDG_RUNTIME_DIR="$S_RUNTIME" DBUS_SESSION_BUS_ADDRESS="$S_DBUS" \
            WAYLAND_DISPLAY="$S_WAYLAND" XDG_SESSION_TYPE=wayland \
            PATH=/usr/local/bin:/usr/bin:/bin \
            "$@"
}

wall_now() { date -u +%s; }
stamp_utc() { date -u +%Y%m%dT%H%M%SZ; }

osk_pids() { pgrep -f "$OSK_PAT" 2>/dev/null | tr '\n' ' ' | sed 's/ *$//'; }
osk_pid_first() { pgrep -f "$OSK_PAT" 2>/dev/null | head -n1; }
# OSK 抢的 well-known name（stevia 退出码 1 + "Failed to acquire DBus name" 就是撞在它上面）
osk_name_taken() {
    asuser dbus-send --session --print-reply --dest=org.freedesktop.DBus \
        /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner \
        string:sm.puri.OSK0 2>/dev/null | grep -q "boolean true"
}
# 停 OSK 并**等到进程与 D-Bus 名都空出来**再起新的。2026-12-02 实测：pkill 后立刻 restart
# 会让新进程撞名退出（"Input method unavailable" / "Failed to acquire DBus name
# 'sm.puri.OSK0'"），systemd 在 1.2 s 间隔内快速重启 5 次后 "start request repeated too
# quickly"，整个采样窗口内 OSK 从没起来过 ⇒ OSK 侧 0 事件是**假结论**。
osk_stop_and_wait() {
    asuser systemctl --user stop "$OSK_UNIT" >/dev/null 2>&1
    _j=0
    while [ "$_j" -lt 15 ]; do
        [ -z "$(osk_pid_first)" ] && ! osk_name_taken && return 0
        sleep 1; _j=$((_j + 1))
    done
    asuser pkill -f "$OSK_PAT" 2>/dev/null
    sleep 2
    [ -z "$(osk_pid_first)" ] && ! osk_name_taken
}
phoc_pid() {
    # ps 的 user 列会截成 8 字符（xuqianh+）⇒ 按 uid 比，不按用户名比。
    ps -eo pid,uid,comm 2>/dev/null | awk -v u="$S_UID" '$2 == u && $3 == "phoc" {print $1; exit}'
}
unit_prop() { asuser systemctl --user show "$OSK_UNIT" -p "$1" --value 2>/dev/null | head -n1; }

# ---------------------------------------------------------------- 前提检查（dry-run 与 run 共用）
check_env() {
    ENV_FAIL=0
    hr; say "① 前提检查（只读）"; hr

    if [ "$(id -u)" = 0 ]; then say "  [ok]   [stock] root: 可 setpriv 到 uid $S_UID、可读 system journal"
    else say "  [FAIL] [stock] 不是 root（setpriv/日志都要 root）"; ENV_FAIL=1; fi
    if command -v setpriv >/dev/null 2>&1; then
        say "  [ok]   [stock] setpriv: $(command -v setpriv)"
    else
        say "  [FAIL] [stock] 缺 setpriv（util-linux）"; ENV_FAIL=1
    fi

    if [ -S "$S_RUNTIME/$S_WAYLAND" ]; then say "  [ok]   [stock] wayland socket: $S_RUNTIME/$S_WAYLAND"
    else say "  [FAIL] [stock] 无 $S_RUNTIME/$S_WAYLAND（会话没跑？）"; ENV_FAIL=1; fi
    if [ -S "$S_RUNTIME/bus" ]; then say "  [ok]   [stock] dbus socket: $S_RUNTIME/bus"
    else say "  [FAIL] [stock] 无 $S_RUNTIME/bus"; ENV_FAIL=1; fi

    # systemd --user 可达性 + 会话环境（WAYLAND_DISPLAY 是否真在 user manager 里）
    _env=$(asuser systemctl --user show-environment 2>/dev/null)
    if [ -n "$_env" ]; then
        say "  [ok]   [stock] systemd --user 可达（uid $S_UID 的 manager）"
        say "         [stock] WAYLAND_DISPLAY=$(printf '%s\n' "$_env" | sed -n 's/^WAYLAND_DISPLAY=//p')"
        say "         [stock] WAYLAND_DEBUG（现值，必须为空）=「$(printf '%s\n' "$_env" | sed -n 's/^WAYLAND_DEBUG=//p')」"
    else
        say "  [FAIL] [stock] systemd --user 不可达（setpriv 环境不对？）"; ENV_FAIL=1
    fi

    # foot（客户端侧主力）+ 关键构建项 +ime
    if asuser foot --version >/dev/null 2>&1; then
        _fv=$(asuser foot --version 2>&1 | head -n1)
        say "  [ok]   [stock] foot: $_fv"
        case "$_fv" in
            *+ime*) say "         [stock] [ok] 含 +ime（否则注册表里根本不 bind zwp_text_input_manager_v3）" ;;
            *) say "         [stock] [WARN] 构建里没有 +ime ⇒ 不会发 text-input 请求，本次取证无意义" ;;
        esac
    else
        say "  [FAIL] [stock] foot 不可用（客户端侧取证无主体）"; ENV_FAIL=1
    fi

    # OSK 现态
    _p=$(osk_pids)
    if [ -n "$_p" ]; then
        say "  [ok]   [stock] OSK 进程 pid=$_p（comm 被截断到 15 字符 ⇒ 必须 pgrep -f）"
        say "         [stock] unit ActiveState=$(unit_prop ActiveState) MainPID=$(unit_prop MainPID)"
        say "         [stock] unit 不是 MainPID 时 = 进程由 gnome-session 直启，restart 后变成 unit 托管（脚本收尾会说明）"
    else
        say "  [WARN] [stock] 当前无 OSK 进程（--run 会把它拉起，收尾仍是拉起态，不还原成「无 OSK」）"
    fi

    # journald 侧：本项目实测 `journalctl --user --machine=<u>@.host` 走不通（machine1 未提供），必须 setpriv
    if asuser journalctl --user -b -n0 --no-pager >/dev/null 2>&1; then
        say "  [ok]   [stock] journalctl --user（setpriv 身份）可读"
    else
        say "  [FAIL] [stock] journalctl --user 不可读（OSK 侧日志取不到）"; ENV_FAIL=1
    fi

    # phoc 侧：只读 journal；G_MESSAGES_DEBUG 是否已含文本输入相关域（不含 ⇒ 拿不到 g_debug 细节）
    _ph=$(phoc_pid)
    if [ -n "$_ph" ]; then
        say "  [ok]   [stock] phoc pid=$_ph（只读；本脚本绝不重启它）"
        _gmd=$(tr '\0' '\n' < "/proc/$_ph/environ" 2>/dev/null | sed -n 's/^G_MESSAGES_DEBUG=//p')
        say "         [stock] phoc G_MESSAGES_DEBUG=「${_gmd}」（未含 phoc/text-input 域 ⇒ phoc 侧只能取已有日志 + global 行）"
    else
        say "  [WARN] [stock] 找不到 phoc 进程（按 uid $S_UID 过滤 comm=phoc）"
    fi

    # 键盘显示策略（决定「OSK 会不会被 phosh 叫出来」）
    _ign=$(asuser gsettings get mobi.phosh.osk ignore-hw-keyboards 2>/dev/null)
    _act=$(asuser gsettings get mobi.phosh.osk ignore-activation 2>/dev/null)
    say "  gsettings mobi.phosh.osk（**以 uid $S_UID 读**，root 读会得到 schema 默认值）："
    say "         [stock] ignore-hw-keyboards = ${_ign:-<读不到>}"
    say "         [stock] ignore-activation  = ${_act:-<读不到>}"
    _kbd=$(grep -il -e keyboard -e 键盘 /sys/class/input/event*/device/name 2>/dev/null | head -n5)
    if [ -n "$_kbd" ]; then
        say "         [stock] [WARN] 检测到硬件键盘设备（ignore-hw-keyboards=true 时 phosh 不弹 OSK ⇒ OSK 侧可能只有 disable）："
        for f in $_kbd; do say "         [stock]        $(cat "$f" 2>/dev/null)"; done
    else
        say "         [stock] 未检测到硬件键盘设备（OSK 侧应能被叫出来）"
    fi

    # GTK4 阳性对照候选
    GTK4_CMD=
    if [ "$WANT_GTK4" = 1 ]; then
        for c in gtk4-demo gtk4-widget-factory gnome-text-editor gcr-viewer-gtk4; do
            if asuser sh -c "command -v $c" >/dev/null 2>&1; then GTK4_CMD=$c; break; fi
        done
        if [ -n "$GTK4_CMD" ]; then
            say "  [ok]   [stock] GTK4 阳性对照候选: $GTK4_CMD"
            case "$GTK4_CMD" in
                gnome-text-editor|nautilus|gcr-viewer-gtk4)
                    if pgrep -f "[g]nome-text-editor" >/dev/null 2>&1; then
                        say "         [stock] [WARN] 该应用已在跑（单实例）⇒ 新调用不开新进程，WAYLAND_DEBUG 抓不到东西"
                    fi ;;
            esac
        else
            say "  [WARN] [stock] 未找到 GTK4 客户端（跳过阳性对照；foot 仍可自证）"
        fi
    else
        say "  --no-gtk4: 跳过 GTK4 阳性对照"
    fi

    hr
    if [ "$ENV_FAIL" = 0 ]; then say "前提检查: PASS"
    else say "前提检查: FAIL（--run 前必须修掉带 [FAIL] 的项）"; fi
    hr
}

# ---------------------------------------------------------------- 计划（dry-run 打印 = --run 实际执行）
print_plan() {
    _p=$(osk_pids)
    say "② 将执行的命令（--run 才真跑；dry-run 到此为止）"
    hr
    say "[阶段 0] 记原状（不改状态）"
    say "  OSK 原 pid           : ${_p:-<无>}"
    say "  unit ActiveState     : $(unit_prop ActiveState)"
    say "  WAYLAND_DEBUG 现值    : 「$(asuser systemctl --user show-environment 2>/dev/null | sed -n 's/^WAYLAND_DEBUG=//p')」"
    say ""
    say "[阶段 1] OSK 侧开 WAYLAND_DEBUG 并重启（**唯一的会话状态改动**，收尾无条件还原）"
    say "  setpriv --reuid=$S_UID --regid=$S_UID --init-groups env HOME=$S_HOME XDG_RUNTIME_DIR=$S_RUNTIME \\"
    say "      DBUS_SESSION_BUS_ADDRESS=$S_DBUS systemctl --user set-environment WAYLAND_DEBUG=1"
    say "  setpriv ... systemctl --user show-environment | grep WAYLAND_DEBUG          # 自证已设"
    say "  setpriv ... pkill -f '[p]hosh-osk-stevi'                                    # comm 截断，-x 永不命中"
    say "  setpriv ... systemctl --user restart $OSK_UNIT                              # unit 是权威入口"
    say "  （等 ${OSK_SETTLE}s 让它绑上 input-method 并画出键盘）"
    say ""
    say "[阶段 2] 客户端侧（**会开可见窗口**，等用户打字/切走）"
    say "  setpriv ... env WAYLAND_DEBUG=1 timeout -k 3 $CLIENT_SECS foot --app-id=tti-textinput-probe -- \\"
    say "      sh -c 'printf \"...在这里打几个字...\"; sleep $CLIENT_SECS'   2>> client.log   # foot 1.21 +ime"
    if [ "${GTK4_CMD:-}" ]; then
        say "  setpriv ... env WAYLAND_DEBUG=1 timeout -k 3 $GTK4_SECS $GTK4_CMD   2>> client.log   # GTK4 阳性对照"
    fi
    say ""
    say "[阶段 3] 收两侧日志（只读）"
    say "  setpriv ... journalctl --user _COMM=$OSK_IDENT --since @<T1> --output=short-unix --no-pager > osk.log"
    say "  journalctl -b --since @<T1> _PID=$(phoc_pid) --no-pager | grep -iE 'text.?input|input.?method|osk|stevia' > phoc.log"
    say ""
    say "[阶段 4] 收尾（**无条件执行**，trap EXIT/INT/TERM）"
    say "  setpriv ... systemctl --user unset-environment WAYLAND_DEBUG"
    say "  setpriv ... pkill -f '[p]hosh-osk-stevi' ; systemctl --user restart $OSK_UNIT"
    say "  自证: show-environment 里 WAYLAND_DEBUG 已消失 + OSK 新 pid 画得出来"
    say ""
    say "[阶段 5] 抽行 + SUMMARY：把 client 发的 set_cursor_rectangle 与 OSK 收到的 set_cursor_rectangle 按"
    say "         [stock] 同一时间轴并排对齐（客户端 t+ 用实测尺度归一，OSK 侧 = journald epoch），打到 stdout。"
    say ""
    hr
    say "③ --run 时用户要按的动作（窗口都在 :0，脚本会先提示）"
    hr
    say "  1) 阶段 2 一来先出现 1 个 foot 窗口（标题/scrollback 里写着「在这里打几个字」）"
    say "     → 点它聚焦，打 3–5 个字符（不会执行任何命令）                    约 3 s"
    say "  2) 把焦点切到别处（点桌面空白 / 另一个窗），让 foot 收到 leave     约 3 s"
    say "  3) 再点回 foot 窗口（第二轮 enter），再打 2–3 个字符               约 3 s"
    say "  4) 若找到 GTK4 对照：同样的「聚焦→打字→切走」在它的窗口做一遍      约 3 s"
    say "  5) 别的都别动（不要锁屏、不要切 TTY、不要重启会话）"
    say ""
    say "输出目录: ${OUTDIR:-/tmp/ime-tti-$(stamp_utc)}"
}

# ---------------------------------------------------------------- 恢复（幂等）
restore_osk() {
    [ "$OSK_TOUCHED" = 1 ] || return 0
    OSK_TOUCHED=0
    hr; say "④ 恢复 OSK（unset WAYLAND_DEBUG + 按 unit 重启）"; hr
    asuser systemctl --user unset-environment WAYLAND_DEBUG 2>/dev/null
    if asuser systemctl --user show-environment 2>/dev/null | grep -q '^WAYLAND_DEBUG='; then
        say "  [FAIL] [stock] WAYLAND_DEBUG 仍在 user manager 环境里 —— 手工：systemctl --user unset-environment WAYLAND_DEBUG"
    else
        say "  [ok]   [stock] WAYLAND_DEBUG 已从 user manager 环境移除"
    fi
    osk_stop_and_wait || true
    asuser systemctl --user start "$OSK_UNIT" >/dev/null 2>&1
    _i=0
    while [ "$_i" -lt 15 ]; do
        [ -n "$(osk_pid_first)" ] && break
        sleep 1; _i=$((_i + 1))
    done
    _np=$(osk_pids)
    if [ -n "$_np" ]; then
        say "  [ok]   [stock] OSK 已回原状（pid $_np；由 $OSK_UNIT 托管）"
        say "         [stock] 若键盘画不出/按不动（PITFALLS #595 那类），再跑一次:"
        say "         [stock] setpriv --reuid=$S_UID --regid=$S_UID --init-groups env HOME=$S_HOME XDG_RUNTIME_DIR=$S_RUNTIME DBUS_SESSION_BUS_ADDRESS=$S_DBUS systemctl --user restart $OSK_UNIT"
    else
        say "  [FAIL] [stock] OSK 没起来 —— 手工救：systemctl --user restart $OSK_UNIT（见上完整命令）"
    fi
    hr
}

# ---------------------------------------------------------------- 抽行（client 侧 / OSK 侧）
# 判据（2026-12-02 vscreen 实测校正）：
#   ① 接口行一律长这样：`[<mono>] {Default Queue} zwp_text_input_v3#20.enable()` —— 时间戳和队列名
#      不一定跟在 `]` 后面就接接口名，所以**不能**拿 `] zwp_...` 当模式（实测一条都抓不到）。
#   ② 「本进程发出的请求」带 `-> `，「收到的事件」不带 ⇒ 方向只靠这个区分。
# 因此抽取 = 先按接口名后接 `.` 抓行，再用箭头分类。
# 模式里一律不写 `\.` / `\(`：本机 awk 是 mawk，遇到这些转义会**打警告并当普通字符**处理
#（实测 `awk: 警告: 转义序列"\."被当作单纯的"."`），所以用 `[.]` / `[(]` 这类字符组。
TI_ANY='zwp_text_input_v3#[0-9]+[.]'
IM_ANY='zwp_input_method_v2#[0-9]+[.]'
glob_lines() {
    # 合成器广播 / 客户端绑定 global（这是 phoc 侧的正面证据：它到底有没有把这两个 global 给出来）
    grep -hE 'wl_registry.*"(zwp_text_input_manager_v3|zwp_input_method_manager_v2|zwp_text_input_manager_v2)"' \
        "$@" 2>/dev/null | sed 's/^/  /'
}
grab_client() { grep -E "$TI_ANY" "$1" 2>/dev/null; }
grab_osk()    { grep -E "$IM_ANY" "$1" 2>/dev/null; }

# 对齐刻度：两侧都换算成「距 foot 启动的秒数」（t+）。
#   客户端侧：WAYLAND_DEBUG 时间戳是 CLOCK_MONOTONIC，**不能**拿 /proc/uptime 当锚点
#     （本机实测 /proc/uptime 被虚拟化成 41301 s，而 client 报 1066317 s，差 12 天）⇒
#     改用日志里第一条时间戳当锚点，误差 = foot 自身启动延迟（亚秒级）。
#   OSK 侧：journald 给绝对 epoch（--output=short-unix），直接减 T_CLIENT。
rel_client() {   # $1=log [$2=尺度 k，默认 1]
    # 时间戳 = 行首 `[<n>]`，用 substr/index 解析（避开 mawk 的转义警告）；乘 k 归一到真实秒。
    awk -v k="${2:-1}" '{
        if (substr($0, 1, 1) == "[" && index($0, "]") > 2) {
            ts = substr($0, 2, index($0, "]") - 2) + 0
            if (!seen) { t_first = ts; seen = 1 }
            printf "%.3f\t%s\n", (ts - t_first) * k, $0
        } else printf "-\t%s\n", $0
    }' "$1"
}
# 客户端日志的 `[ts]` 是不是真按真实秒走？**本环境实测不是**：
#   · host/vscreen 一次 18.05 s 的 foot 运行，日志时间戳跨 18024（≈1000×）；
#   · 设备上一次 0.04 s 的 wl-copy 运行，时间戳值 1685512 而 CLOCK_MONOTONIC 只有 2857.8 s（≈600×）。
# 两者比例在每次运行内近似恒定 ⇒ 这里量出 k = 真实时长/时间戳跨度，把客户端 t+ 归一化，
# 并把「时间戳不是秒」这条写进 SUMMARY（不隐藏，方便复核）。
ts_span() {   # $1=log → 打印 last_ts - first_ts（秒，3 位小数）
    awk '{
        if (substr($0, 1, 1) == "[" && index($0, "]") > 2) {
            ts = substr($0, 2, index($0, "]") - 2) + 0
            if (!seen) { first = ts; seen = 1 }
            last = ts
        }
    } END { if (seen) printf "%.3f\n", last - first; else print "0" }' "$1"
}

rel_journal() {  # $1=journal 文件  $2=foot 启动 epoch
    # 非数据行（`-- Boot ... --` / `-- No entries --`）没有 epoch 首列 ⇒ 打 `-`，别算成 t≈-1.8e9
    awk -v t0="$2" '{
        if ($1 ~ /^[0-9]+[.][0-9]+$/) printf "%.3f\t%s\n", ($1 + 0) - t0, $0
        else printf "-\t%s\n", $0
    }' "$1"
}

# $1=文件 $2=ERE $3=req|evt：按「有没有 `-> `」分类计数（协议名两侧不同：客户端 enable/disable/commit，
#   输入法侧对应 activate/deactivate/done）。
count_ev() {
    awk -v re="$2" -v want="$3" '
        $0 ~ re { if ((index($0, "-> ") > 0) == (want == "req")) n++ }
        END { print n + 0 }' "$1"
}

# ---------------------------------------------------------------- 取证主体
do_run() {
    [ -n "$OUTDIR" ] || OUTDIR="/tmp/ime-tti-$(stamp_utc)"
    mkdir -p "$OUTDIR" || die "建不了 $OUTDIR"
    CL="$OUTDIR/client.log"; OL="$OUTDIR/osk.log"; PL="$OUTDIR/phoc.log"
    CLI="$OUTDIR/client.ime.log"; OLI="$OUTDIR/osk.ime.log"
    : >"$CL"; : >"$OL"; : >"$PL"
    log_env() { { echo "# $*"; } >>"$OUTDIR/env.log"; }
    : >"$OUTDIR/env.log"

    T0_WALL=$(wall_now)
    log_env "t0_wall=$T0_WALL"
    log_env "osk_pids_before=$(osk_pids)"
    log_env "osk_unit_activestate=$(unit_prop ActiveState) mainpid=$(unit_prop MainPID)"
    log_env "wayland_debug_before=$(asuser systemctl --user show-environment 2>/dev/null | sed -n 's/^WAYLAND_DEBUG=//p')"
    log_env "foot=$(asuser foot --version 2>&1 | head -n1)"
    log_env "phoc_pid=$(phoc_pid)"
    log_env "gsettings_ignore_hw_kbd=$(asuser gsettings get mobi.phosh.osk ignore-hw-keyboards 2>/dev/null)"
    log_env "gsettings_ignore_activation=$(asuser gsettings get mobi.phosh.osk ignore-activation 2>/dev/null)"

    # ---- 阶段 1: OSK 带 WAYLAND_DEBUG 重启（**默认不做**，见 PITFALLS #818）
    hr; say "① OSK 侧（阶段 1/5）"; hr
    OSK_SIDE=0
    if [ "$INSTRUMENT_OSK" != 1 ]; then
        say "  [skip] 默认不触碰 OSK：本机 OSK 由 gnome-session（sm.puri.OSK0）启动，systemd unit"
        say "         [stock] 是第二条路径，撞名会引发重启风暴并让整个会话重启（PITFALLS #818）。"
        say "         [stock] 要 OSK 侧日志：--instrument-osk（后果自负）。"
    else
    OSK_TOUCHED=1
    asuser systemctl --user set-environment WAYLAND_DEBUG=1 || die "set-environment 失败"
    say "  set-environment WAYLAND_DEBUG=1 -> 现值「$(asuser systemctl --user show-environment 2>/dev/null | sed -n 's/^WAYLAND_DEBUG=//p')」"
    T_OSK=$(wall_now)
    osk_stop_and_wait || say "  [warn] 等了 15s OSK 的进程/D-Bus 名仍未释放，继续尝试启动"
    asuser systemctl --user start "$OSK_UNIT" >/dev/null 2>&1
    _i=0
    while [ "$_i" -lt 20 ]; do [ -n "$(osk_pid_first)" ] && break; sleep 1; _i=$((_i + 1)); done
    _p1=$(osk_pid_first)
    say "  OSK 新 pid=$(osk_pids)（等 ${OSK_SETTLE}s 就绪）"
    sleep "$OSK_SETTLE"
    _p2=$(osk_pid_first)
    if [ -z "$_p2" ]; then
        die "OSK 没起来（pid 空）⇒ 本次采样无效；看 journalctl --user -u $OSK_UNIT"
    fi
    if [ "$_p1" != "$_p2" ]; then
        say "  [warn] OSK 在 ${OSK_SETTLE}s 内换过 pid（$_p1 → $_p2）⇒ 可能在重启循环，OSK 侧日志不可信"
        OSK_UNSTABLE=1
    fi
    OSK_SIDE=1
    fi

    # ---- 阶段 2: 客户端侧（开窗）
    hr; say "② 客户端侧（阶段 2/5）—— 现在请按提示操作"; hr
    say "  >>> 马上出现 1 个 foot 窗口：点它聚焦 → 打 3–5 个字符 → 切走 → 再点回来打 2–3 个字符"
    say "  >>> 窗口会在 ${CLIENT_SECS}s 后自动关闭（timeout -k 3）"
    T_CLIENT=$(wall_now)
    printf '# ==== foot run (app-id=tti-textinput-probe) launched at epoch %s ====\n' \
        "$T_CLIENT" >>"$CL"
    asuser env WAYLAND_DEBUG=1 timeout -k 3 "$CLIENT_SECS" foot \
        --app-id=tti-textinput-probe -- \
        sh -c "printf '\n\n\n  ← 在这里打几个字（不会执行任何命令；窗口 %ss 后关）\n' '$CLIENT_SECS'; sleep $CLIENT_SECS" \
        </dev/null >>"$CL" 2>&1
    say "  foot 退出 rc=$?"

    if [ "${GTK4_CMD:-}" ] && [ "$WANT_GTK4" = 1 ]; then
        say "  >>> GTK4 阳性对照（$GTK4_CMD）：同样的「聚焦→打字→切走」做一遍"
        printf '# ==== gtk4 run (%s) at %s ====\n' "$GTK4_CMD" "$(wall_now)" >>"$CL"
        asuser env WAYLAND_DEBUG=1 timeout -k 3 "$GTK4_SECS" "$GTK4_CMD" \
            </dev/null >>"$CL" 2>&1
        say "  $GTK4_CMD 退出 rc=$?"
    fi
    T_CLIENT_END=$(wall_now)
    T_END=$T_CLIENT_END

    # ---- 阶段 3: 收日志（只读）
    hr; say "③ 收两侧日志（阶段 3/5，只读）"; hr
    asuser journalctl --user _COMM="$OSK_IDENT" --since "@$T_OSK" --output=short-unix --no-pager >"$OL" 2>&1
    say "  OSK journal: $(wc -l <"$OL") 行"
    if grep -qi suppressed "$OL"; then
        say "  [WARN] [stock] journald 有 Suppressed 提示（限流丢行），OSK 侧可能缺行"
    fi
    _ph=$(phoc_pid)
    {
        echo "# phoc 侧（只读；未重启 phoc/phosh/会话；journalctl -b _PID=$_ph）"
        echo "# 说明：phoc 的 text-input 链路日志是 g_debug 级，本机 phoc 的 G_MESSAGES_DEBUG 未含相关域，"
        echo "#   而规则禁止重启 phoc 去注入环境变量 ⇒ 这里是「已有日志 + 合成器广播的 global 行」。"
        echo "#   global 行来自 client.log / osk.log 的 wl_registry（= phoc 真给出过哪些接口的正面证据）。"
        echo "# ---- journal slice ----"
        if [ -n "$_ph" ]; then
            journalctl -b --since "@$T_OSK" --until "@$((T_END + 2))" _PID="$_ph" --no-pager 2>/dev/null \
                | grep -iE 'text.?input|input.?method|osk|stevia|cursor' || echo "  <无匹配行>"
        else
            echo "  <phoc pid 未找到>"
        fi
        echo "# ---- compositor globals (wl_registry) ----"
        glob_lines "$CL" "$OL"
    } >"$PL"
    say "  phoc: $(wc -l <"$PL") 行"

    # ---- 阶段 4: 恢复
    restore_osk

    # ---- 阶段 5: 抽取 + SUMMARY
    grab_client "$CL" >"$CLI"
    grab_osk "$OL" >"$OLI"
    write_summary
    say ""
    say "输出目录: $OUTDIR"
    say "（SUMMARY.md 已打到上面；client.log 是原始 WAYLAND_DEBUG，可能很大）"
}

write_summary() {
    SM="$OUTDIR/SUMMARY.md"
    c_enable=$(count_ev  "$CLI" 'zwp_text_input_v3#[0-9]+[.]enable[(]' req)
    c_rect=$(count_ev    "$CLI" 'zwp_text_input_v3#[0-9]+[.]set_cursor_rectangle[(]' req)
    c_disable=$(count_ev "$CLI" 'zwp_text_input_v3#[0-9]+[.]disable[(]' req)
    c_commit=$(count_ev  "$CLI" 'zwp_text_input_v3#[0-9]+[.]commit[(]' req)
    o_activate=$(count_ev   "$OLI" 'zwp_input_method_v2#[0-9]+[.]activate[(]' evt)
    o_rect=$(count_ev       "$OLI" 'zwp_input_method_v2#[0-9]+[.]set_cursor_rectangle[(]' evt)
    o_deactivate=$(count_ev "$OLI" 'zwp_input_method_v2#[0-9]+[.]deactivate[(]' evt)
    o_done=$(count_ev       "$OLI" 'zwp_input_method_v2#[0-9]+[.]done[(]' evt)
    # OSK 在采样窗口内的启动次数（>1 ⇒ 有重启，OSK 侧日志不可作整体结论）
    OSK_CHURN=$(asuser journalctl --user --since "@$T_CLIENT" --until "@$T_END" --no-pager 2>/dev/null \
        | grep -c 'Started mobi.phosh.OSK.service' || true)
    [ "${OSK_CHURN:-0}" -gt 1 ] && OSK_UNSTABLE=1
    # OSK 侧默认不采样（PITFALLS #818）⇒ 计数栏必须显式写「未采样」，否则 0 会被读成「收到了 0 条」
    if [ "${OSK_SIDE:-0}" != 1 ]; then
        o_activate=未采样; o_rect=未采样; o_deactivate=未采样; o_done=未采样
    fi

    # 时间戳自洽性（客户端侧）
    _span=$(ts_span "$CLI")
    _wall=$(( ${T_CLIENT_END:-$T_CLIENT} - ${T_CLIENT:-0} ))
    CLOCK_OK=1
    awk -v a="$_span" -v b="$_wall" 'BEGIN {
        if (b <= 0 || a <= 0) exit 0
        r = a / b
        exit !(r > 0.9 && r < 1.1)
    }' || CLOCK_OK=0
    _k=$(awk -v a="$_span" -v b="$_wall" 'BEGIN { if (a > 0 && b > 0) printf "%.6f", b / a; else print "1" }')
    [ "$CLOCK_OK" = 1 ] && _k=1

    {
        echo "# IME text-input 取证 SUMMARY"
        echo
        echo "- 输出目录: \`$OUTDIR\`"
        echo "- 窗口: epoch $T0_WALL .. $(wall_now)（UTC $(date -u -d "@$T0_WALL" '+%F %T' 2>/dev/null || echo "$T0_WALL")）"
        echo "- 客户端: foot 1.21.0 +ime（\`foot --version\`）${GTK4_CMD:+；GTK4 对照 = $GTK4_CMD}"
        echo "- 合成器: phoc pid $(phoc_pid)（本脚本未重启它）"
        echo "- 键盘[$IME_STATE]: $OSK_UNIT / $(asuser sh -c 'command -v phosh-osk-stevia' 2>/dev/null || echo /usr/bin/phosh-osk-stevia)"
        echo
        echo '## 1. 计数（一眼判「发没发 / 收没收到」）'
        echo
        echo '| 事件（两侧协议名不同） | 客户端发出（zwp_text_input_v3） | OSK 收到（zwp_input_method_v2） |'
        echo '|---|---|---|'
        echo "| enable / activate | $c_enable | $o_activate |"
        echo "| set_cursor_rectangle | $c_rect | $o_rect |"
        echo "| disable / deactivate | $c_disable | $o_deactivate |"
        echo "| commit / done | $c_commit | $o_done |"
        echo
        if [ "${OSK_SIDE:-0}" != 1 ]; then
            echo '> OSK 侧**本次未采样**（脚本默认不触碰 OSK，原因见 PITFALLS #818：本机 OSK 由 gnome-session 启动，'
            echo '>  systemd unit 是第二条路径，撞名会让整个会话重启）。本文件只给客户端与 phoc 侧证据；'
            echo '>  要 OSK 侧日志必须显式 --instrument-osk，且会承担会话重启风险。'
        elif [ "$c_rect" = 0 ]; then
            echo '> 客户端 0 条 set_cursor_rectangle ⇒ 客户端那侧就没发（先查 foot 是否 +ime / 窗口有没有拿到焦点）。'
        elif [ "$o_rect" = 0 ]; then
            # 先排「采样无效」再谈结论：2026-12-02 首次运行就是 OSK 撞 D-Bus 名在重启循环里，
            # 0 事件纯属假绿，差点被当成"中继丢包"。
            if [ "${OSK_UNSTABLE:-0}" = 1 ] || [ "$o_activate" = 0 ]; then
                echo '> **本次 OSK 侧采样可能无效**：OSK 全程 0 条 activate 且'
                echo "> ${OSK_CHURN:-未知} —— 先确认 OSK 在采样窗口内没有重启（journalctl --user -u $OSK_UNIT | grep -c 'Started'）。"
                echo '> 若 OSK 稳定却仍 0 条 activate，才轮到"合成器中继没送达"这条结论。'
            else
                echo '> 客户端发了 rectangle 而 OSK 0 条 ⇒ 合成器把 activate 送到了、但 rectangle 没有对应事件'
                echo '>（协议层即如此：zwp_input_method_v2 没有 cursor rectangle 事件，唯一通道是'
                echo '>  zwp_input_popup_surface_v2.text_input_rectangle）⇒ 不是丢包，是终点对象不存在（phoc #77 / stevia 不建 popup）。'
            fi
        else
            echo '> 两侧都有 rectangle ⇒ 协议链路通；若键盘仍不显示/定位错，问题在 stevia 的显隐或落点计算，不在中继。'
        fi
        echo
        echo '## 2. 并排对齐（同一时间轴，t+ = 距客户端日志第一条的秒数）'
        echo
        echo "时间戳尺度：客户端日志跨度 ${_span} vs 客户端阶段实际时长 ${_wall}s ⇒ $([ "$CLOCK_OK" = 1 ] && echo '一致（t+ 直接用）' || echo "**不一致：WAYLAND_DEBUG 时间戳不是秒**（本环境实测 600–1000×，见脚本头注释）；下面客户端 t+ 已按 k=${_k} 归一，误差约 ±10%，**结论以计数与序号对齐为准**")"
        echo
        echo '| t+(client) | client 行 | t+(osk) | osk 行 |'
        echo '|---|---|---|---|'
        rel_client "$CLI" "$_k" >"$OUTDIR/.c.rel"
        rel_journal "$OLI" "$T_CLIENT" >"$OUTDIR/.o.rel"
        # 只对齐「关键事件」：enable / set_cursor_rectangle / disable（避免 commit 刷屏）
        awk -F'\t' '
            function key(s) {
                return index(s, ".enable(") || index(s, ".activate(") ||
                       index(s, ".set_cursor_rectangle(") ||
                       index(s, ".disable(") || index(s, ".deactivate(")
            }
            FILENAME ~ /[.]c[.]rel$/ {
                if (key($2)) { n++; ct[n] = $1; cl[n] = $2 }
                next
            }
            FILENAME ~ /[.]o[.]rel$/ {
                if (key($2)) { m++; ot[m] = $1; ol[m] = $2 }
                next
            }
            END {
                k = (n > m) ? n : m
                for (i = 1; i <= k; i++)
                    printf "| %s | %s | %s | %s |\n",
                        (i <= n ? ct[i] : ""), (i <= n ? cl[i] : ""),
                        (i <= m ? ot[i] : ""), (i <= m ? ol[i] : "")
            }' "$OUTDIR/.c.rel" "$OUTDIR/.o.rel" | tee "$OUTDIR/.table"
        echo
        echo '## 3. 合成器广播的 global（phoc 侧正面证据，来自 wl_registry 行）'
        echo
        echo '```'
        glob_lines "$CL" "$OL" | sed 's/^  //'
        echo '```'
        echo
        echo '## 4. 判读与下一步'
        echo
        echo "- 两侧 rectangle 都非 0 ⇒ 中继通。查 stevia 侧 xtest/落点/显隐（不是协议问题）。"
        echo "- 客户端有、OSK 无 ⇒ 断点可能在 ①phoc 没有把 text_input 的客户端与 OSK 的 input_method 对上（focus 没落到"
        echo "  被 OSK 服务的 surface）②phosh 没把 OSK 叫出来（\`ignore-hw-keyboards=true\` + 接了硬件键盘）。"
        echo "  下一步取证：在 foot 聚焦时看 \`journalctl --user _COMM=$OSK_IDENT\` 是否有键盘 show/hide 日志。"
        echo "- 客户端也无 ⇒ 客户端侧问题（foot 是否 +ime、窗口是否真拿到键盘焦点）。"
        echo
        echo '## 5. 原始行（前 40 条）'
        echo
        echo '```'
        sed -n '1,40p' "$CLI"
        echo '```'
        echo
        echo '```'
        sed -n '1,40p' "$OLI"
        echo '```'
        echo
        echo '## 6. 环境快照（阶段 0）'
        echo
        echo '```'
        sed 's/^/  /' "$OUTDIR/env.log"
        echo '```'
        echo
        echo '## 7. 复现'
        echo
        echo '```'
        echo 'sh /tmp/ime-text-input-capture.sh --run     # 本文件就是它产出的'
        echo "grep -E '$TI_ANY' $CL     # 客户端侧抽行（与脚本同一正则；带 -> 的是发出的请求）"
        echo "grep -E '$IM_ANY' $OL     # OSK 侧抽行（不带 -> 的行 = 收到的事件）"
        echo '```'
    } >"$SM"
    cat "$SM"
}

# ---------------------------------------------------------------- main
check_env
if [ "$MODE" = dry-run ]; then
    print_plan
    say ""
    say "dry-run 结束：未开窗、未 restart OSK、未改任何会话状态。"
    say "确认上面「前提检查: PASS」后，再跑:  sh $0 --run"
    exit 0
fi

if [ "$ENV_FAIL" != 0 ]; then
    die "前提检查 FAIL，拒绝 --run（--run 会动会话，先修 [FAIL] 项；--dry-run 可反复跑）"
fi

trap 'restore_osk' EXIT
trap 'exit 130' INT TERM HUP
do_run
