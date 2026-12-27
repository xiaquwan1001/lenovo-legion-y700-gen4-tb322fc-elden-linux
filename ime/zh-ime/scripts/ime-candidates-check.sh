#!/bin/bash
# ime-candidates-check.sh — 中文候选窗「可出候选」判据的只读体检（2026-11-15 立）
#
# 用途：一条命令现查「这一版设备到底满不满足出候选词的三件套」。
# 2026-12-27 N4 两态：每个 check 带 [stock]/[overlay]/[obsolete] 标签；stock 0.59 根只判
#   OSK 进程 / GTK_IM_MODULE 遮蔽等全局-引脚-事件项，旧 fcitx5/focusd/profile 项标 [obsolete] 给 SKIP（不误红）。
#   IME_STATE=stock|overlay 可强制；默认按远端 /usr/local overlay 标记自动判。
#      判据来源 = PITFALLS #618（GTK_IM_MODULE 遮蔽）/ #619（新 IC 取 Items/0 + 必须 CurrentUI=kimpanel）
#                / #653（focusd State==0 闸门）/ #660（fcitx5 两条启动路径 / profile 写回）
#      台账 = TASKS/sessions/2026-11-15-IME候选回归台账.md
#
# 只读：不发 D-Bus 请求、不启停 unit、不写 profile、不碰 /sys。
#       （注意：任何 `fcitx5-remote` 调用都可能 D-Bus 拉起 fcitx5 —— 本脚本一律不调它，见 #660）
#       （同样禁 `busctl --user status <name>`：对 org.kde.impanel 这类名会触发 D-Bus 激活，
#         而 .service 里 Exec 没带 --disable waylandim → 拉起第二个实例（2026-11-15 实测发生）。
#         查 owner 一律用 `busctl --user list`（走 ListNames，不激活）。）
#
# 用法：ime/zh-ime/scripts/ime-candidates-check.sh [-H ssh目标] [-q]
#   默认 HOST=elden-root；-q 只打汇总行。exit 0 = 全部 PASS，1 = 有 FAIL。
#   （默认目标经 device/scripts/device-ctl ssh；判据与阈值未改，只换通道 + 加设备锁）
set -u
HOST_SET=${HOST:+1}          # 只有显式 env HOST / -H 才算覆盖；未覆盖时走 device-ctl（只认 TAB）
HOST="${HOST:-elden-root}"
TAB=${TAB:-root@192.168.7.1}
ROOT=${ROOT:-$(cd "$(dirname "$0")/../../.." && pwd)}
QUIET=0
while [ $# -gt 0 ]; do
  case "$1" in
    -H) HOST="$2"; shift 2 ;;
    -q) QUIET=1; shift ;;
    -h|--help) sed -n '2,16p' "$0"
               echo "#   取远端体检输出默认走 device/scripts/device-ctl ssh（设备锁 + timeout -k + device/out/device-ctl/<ts>/cmd.log）；"
               echo "#   -H 或 env HOST 覆盖成其它目标（≠ TAB）时走原裸 ssh。"
               exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

remote=$(cat <<'EOF'
# ★ 必须读「会话用户」的 home，不能读 root 的 $HOME：
#   2026-11-15 实测 /root/.config/fcitx5/{profile,config} 存在（#660 的第二实例曾在 root 下跑过），
#   脚本按 $HOME 读会拿到 root 的陈旧 profile（Items/0=keyboard-us、无 config）⇒ G3/G4 恒 FAIL 假阳性。
UH=$(getent passwd "${1:-1001}" 2>/dev/null | cut -d: -f6)
[ -n "${UH:-}" ] || UH=/home/xuqianhui1001
export HOME="$UH"
echo "### session-home"
echo "$HOME"
echo "### fcitx5-procs"
ps -eo comm,args | grep -E '^fcitx5' | grep -v grep
# ★ 同理：`systemctl --user` / `busctl --user` 必须落到**会话用户**的总线上。
#   以 root 身份直跑会读到 root 的 user bus（空）⇒ "unit fcitx5 非 active" 与 "org.kde.impanel 无 owner" 两条恒假。
UID_=${1:-1001}
# ★ 不能继承调用者的 XDG_RUNTIME_DIR / DBUS_SESSION_BUS_ADDRESS：ssh 以 root 登录时
#   pam_systemd 会把它们设成 root 的（/run/user/0），asuser 那条就静默连不上会话总线（本轮实测）。
UR=/run/user/$UID_
UB=unix:path=$UR/bus
asuser() { setpriv --reuid="$UID_" --regid="$UID_" --init-groups \
  env HOME="$UH" XDG_RUNTIME_DIR="$UR" WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-0} \
  DBUS_SESSION_BUS_ADDRESS="$UB" "$@"; }
echo "### unit-active"
asuser systemctl --user is-active fcitx5 2>/dev/null
echo "### unit-enabled"
asuser systemctl --user is-enabled fcitx5 2>/dev/null
echo "### unit-exec"
asuser systemctl --user show -p ExecStart fcitx5 2>/dev/null
echo "### dbus-exec"
grep -h '^Exec=' /usr/share/dbus-1/services/org.fcitx.Fcitx5.service 2>/dev/null \
  || grep -h 'Exec=' /usr/share/dbus-1/services/*fcitx* 2>/dev/null
echo "### profile"
cat "$HOME/.config/fcitx5/profile" 2>/dev/null
echo "### profile-mtime"
stat -c '%y %s' "$HOME/.config/fcitx5/profile" 2>/dev/null
echo "### fcitx-config"
cat "$HOME/.config/fcitx5/config" 2>/dev/null
echo "### classicui-conf"
cat "$HOME/.config/fcitx5/conf/classicui.conf" 2>/dev/null
echo "### kimpanel-conf"
cat "$HOME/.config/fcitx5/conf/kimpanel.conf" 2>/dev/null
echo "### focusd-proc"
ps -eo comm,args | grep -E 'elden-ime-focusd' | grep -v grep
echo "### kimpanel-owner"
command -v busctl >/dev/null && asuser busctl --user --no-pager list 2>/dev/null | grep 'org\.kde\.impanel'
echo "### phosh-env"
pid=$(pgrep -x phosh | head -1)
[ -n "$pid" ] && tr '\0' '\n' < "/proc/$pid/environ" | grep -E '^(GTK|QT)_IM_MODULE=|^XMODIFIERS='
echo "### osk"
ps -eo comm,args | grep -E 'squeekboard|phosh-osk-stevia|phosh-osk-stub' | grep -v grep
echo "### im-module"
ls /usr/lib/*/gtk-3.0/*/immodules/im-fcitx5.so /usr/lib/*/gtk-4.0/*/immodules/libim-fcitx5.so 2>/dev/null
echo "### ime-state"
if [ -x /usr/local/bin/phosh-osk-stevia ] || [ -e /usr/local/share/glib-2.0/schemas/mobi.phosh.osk.Completers.Rime.gschema.xml ]; then echo overlay; else echo stock; fi
EOF
)

# 取远端体检输出（单次往返，只读）。默认走 device/scripts/device-ctl ssh：获设备锁 + `timeout -k` + 留证
# device/out/device-ctl/<ts>/cmd.log（device/archive/20261219-reports-old/device-ctl-integration-20261130.md 候选 #9）。S_TIMEOUT=60 保持
# 原来的 60 s 单次预算（device-ctl 的默认是 10 s，直接换会把体检判成超时）。
# HOST 被显式覆盖（env HOST / -H）且 ≠ TAB 时保留原裸 ssh：device-ctl 只认 TAB，换过去会静默查错目标。
fetch_remote() {
  if [ -z "$HOST_SET" ] || [ "$HOST" = "$TAB" ]; then
    S_TIMEOUT=60 "$ROOT/device/scripts/device-ctl" ssh "$remote" 2>&1
  else
    timeout 60 ssh -o BatchMode=yes -o ConnectTimeout=8 "$HOST" "$remote" 2>&1
  fi
}
out=$(fetch_remote) || {
  echo "FAIL  取远端体检输出失败（$HOST 不可达 / 设备锁等待超时；device-ctl 日志见 device/out/device-ctl/<ts>/cmd.log）"; exit 1; }

# 取一个 section 的正文。注意：不能用 `sed -n '/^### $1$/,/^### /p' | sed '1d;$d'`——
# 当 section 是远程输出的最后一段时，范围延伸到 EOF，末尾的 `$d` 会把它的**最后一行**删掉
# （2026-11-15 实测：im-module 段被吞掉 gtk-3.0 那行 → 误报 FAIL=1）。改用 awk 精确到 EOF。
# 收尾统一屏态终态：本脚本默认只读体检（不拉起键盘/不改屏态），按统一口径仍收尾熄屏读回 dpms=Off。
# HOST 被覆盖为非本机目标时禁止对其熄屏 → 显式 N/A + 原因。
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
teardown_screen() {
  if [ -n "$HOST_SET" ] && [ "$HOST" != "$TAB" ]; then
    echo "screen_teardown=N/A (HOST=$HOST 非本机目标，禁止对其熄屏)"
    return 0
  fi
  local out tdout tdrc=0
  out=${IME_TEARDOWN_OUT:-$ROOT/device/out/ime-candidates-teardown-$(date -u +%Y%m%dT%H%M%SZ)}
  if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then echo "screen_teardown=FAIL reason=missing-helper"; return 4; fi
  tdout=$(bash "$SCREEN_TEARDOWN_SH" --out "$out" 2>&1) || tdrc=$?
  printf '%s\n' "$tdout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' || true
  return "$tdrc"
}

sec() { printf '%s\n' "$out" | awk -v s="### $1" '$0==s{f=1;next} /^### /{f=0} f'; }

STATE=${IME_STATE:-$(sec ime-state | head -1)}
case "$STATE" in overlay|stock) ;; *) STATE=stock ;; esac
echo "状态: $STATE（stock=镜像官方 0.59 四包；overlay=本地 /usr/local 补丁件在位）"
fails=0; passes=0; defers=0; skips=0
tag_of() { case "$1" in
  *fcitx5*|*focusd*|*kimpanel*|*profile*|*classicui*|*D-Bus*|*systemd*|*im-fcitx5*) echo obsolete ;;
  *OSK*|*GTK_IM_MODULE*) echo stock ;;
  *) echo stock ;;
esac; }
# 策略（2026-11-21 用户裁决）：`OSK_FIRST=1`（默认）= 优先「虚拟键盘自动弹」，
# 把「候选窗/kimpanel/waylandim/focusd」这一路需要的项记为 DEFER（延后项），不再计 FAIL。
# 想按旧口径（候选窗也要求）判就 `OSK_FIRST=0 ime/zh-ime/scripts/ime-candidates-check.sh`。
OSK_FIRST=${OSK_FIRST:-1}
chk_defer() { # 在 osk-first 策略下不判 FAIL 的项
  local name="$1" want="$2" got="$3" tag
  tag=$(tag_of "$name")
  if [ "$STATE" = stock ] && [ "$tag" = obsolete ]; then
    skips=$((skips+1)); [ $QUIET -eq 0 ] && printf 'SKIP  [%s] %-46s %s（stock 0.59 不判旧路）\n' "$tag" "$name" "${got:-<空>}"
  elif [ "$OSK_FIRST" = 1 ]; then
    defers=$((defers+1)); [ $QUIET -eq 0 ] && printf 'DEFER [%s] %-46s %s（osk-first 策略：中文候选路延后）\n' "$tag" "$name" "${got:-<空>}"
  else
    chk "$name" "$want" "$got"
  fi
}
chk() { # name expected actual -> PASS/FAIL
  local name="$1" want="$2" got="$3" tag
  tag=$(tag_of "$name")
  if [ "$STATE" = stock ] && [ "$tag" = obsolete ]; then
    skips=$((skips+1)); [ $QUIET -eq 0 ] && printf 'SKIP  [%s] %-46s %s（stock 0.59 不判旧路）\n' "$tag" "$name" "${got:-<空>}"
    return
  fi
  if [ "$want" = "$got" ]; then passes=$((passes+1)); [ $QUIET -eq 0 ] && printf 'PASS  [%s] %-46s %s\n' "$tag" "$name" "$got"
  else fails=$((fails+1)); printf 'FAIL  [%s] %-46s want=%s got=%s\n' "$tag" "$name" "$want" "${got:-<空>}"; fi
}

# 1. 只有一个 fcitx5 实例，且带 --disable waylandim（否则与 OSK 抢 input-method 槽位）
procs=$(sec fcitx5-procs); nproc=$(printf '%s\n' "$procs" | grep -c 'fcitx5')
chk_defer "fcitx5 实例数(=1)" "1" "$nproc"
chk_defer "fcitx5 启动参数含 --disable waylandim" "1" "$(printf '%s\n' "$procs" | grep -c -- '--disable waylandim')"

# 2. 两条启动路径的 flag 必须一致（#660：D-Bus 激活那条若不带 flag，会拉起第二个实例并在退出时写回 profile）
uexec=$(sec unit-exec | sed 's/.*argv\[\]=//' | head -1)
dexec=$(sec dbus-exec | sed 's/^Exec=//' | head -1)
case "$uexec" in
  *--disable*) chk "systemd ExecStart 含 --disable waylandim" "yes" "yes" ;;
  "") printf 'WARN  %-46s %s\n' "systemd unit ExecStart 取不到" "-" ;;
  *) chk "systemd ExecStart 含 --disable waylandim" "yes" "no ($uexec)" ;;
esac
case "$dexec" in
  *--disable*) chk_defer "D-Bus 激活 Exec 也带 --disable waylandim" "yes" "yes" ;;
  "") printf 'WARN  %-46s %s\n' "找不到 D-Bus 激活文件" "-" ;;
  *) chk_defer "D-Bus 激活 Exec 也带 --disable waylandim" "yes" "no ($dexec)" ;;
esac

# 3. profile 的 Items/0 必须是 rime（新 IC 取 Items/0，DefaultIM 改不了它，#619）
first_im=$(sec profile | awk '/^\[Groups\/0\/Items\/0\]/{f=1;next} f&&/^Name=/{print substr($0,6);exit}')
chk "profile Items/0 = rime" "rime" "$first_im"

# 4. 首选 UI 必须是 kimpanel（classicui 在 phoc 出不了窗，#619）；fcitx5 里这是 config 的 [Behavior] 段
#    实证：存在 config 且 CurrentUI=kimpanel 才算过；没有 config = 走默认 classicui = 不出窗
sel_ui=$(sec fcitx-config | awk '/^CurrentUI=/{print substr($0,11);exit}')
chk_defer "config CurrentUI = kimpanel" "kimpanel" "$sel_ui"

# 5. focusd 活着（kimpanel owner）且自己没被 State==0 误收（#653 的闸门已上机）
chk_defer "elden-ime-focusd 在跑" "1" "$(sec focusd-proc | grep -c 'elden-ime-focusd')"
owner=$(sec kimpanel-owner | grep -ci 'impanel')
[ "$owner" -ge 1 ] && chk "org.kde.impanel 有 owner" "yes" "yes" || printf 'WARN  %-46s %s\n' "org.kde.impanel 无 owner（kimpanel 未注册）" "(busctl list 无此名)"

# 5b. unit 状态仅供参考（/--disable waylandim 的实例常由 D-Bus 或手工拉起，unit 可以 inactive）
uact=$(sec unit-active)
[ "$uact" = active ] || printf 'WARN  %-46s %s\n' "systemd unit fcitx5 非 active" "${uact:-<空>}（进程在跑即可，但两条启动路径不一致）"

# 6. GTK_IM_MODULE 遮蔽（#618）：设成 fcitx 时 GTK 客户端走 D-Bus IM，不发 text-input-v3
shadow=$(sec phosh-env | grep -c '^GTK_IM_MODULE=fcitx')
chk "phosh 环境无 GTK_IM_MODULE=fcitx（#618 遮蔽）" "0" "$shadow"

# 7. 前置依赖件在位
chk "im-fcitx5.so（GTK3/4 IM 模块）在位" "2" "$(sec im-module | grep -c 'im-fcitx5.so')"
chk "OSK 进程在跑（phosh-osk-stub / stevia / squeekboard 任一）" "1" "$(sec osk | grep -cE 'phosh-osk-stub|phosh-osk-stevia|squeekboard')"

echo "---"
echo "汇总: PASS=$passes FAIL=$fails DEFER=$defers SKIP=$skips 状态=$STATE  （策略 OSK_FIRST=$OSK_FIRST；判据正文 = PITFALLS #618/#619/#653/#660）"
[ "$defers" -gt 0 ] && echo "      DEFER = 2026-11-21 用户裁决「先要键盘能弹、中文组词延后」下暂不判的项；要旧口径用 OSK_FIRST=0 重跑"
[ $QUIET -eq 0 ] && echo "profile mtime: $(sec profile-mtime)"
TD_RC=0; teardown_screen || TD_RC=$?
[ "$TD_RC" = 0 ] || [ "$fails" -gt 0 ] || { echo "screen_teardown=FAIL rc=$TD_RC"; exit 1; }
[ "$fails" -eq 0 ] || exit 1
