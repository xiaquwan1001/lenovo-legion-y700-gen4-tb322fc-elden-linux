#!/bin/bash
# osk-face-run.sh — phoc issue #436 的 A/B/C 三面实测驱动（r73 接管版，2026-12-10）
#
# 为什么另起一个（不复用 phosh/stevia/scripts/osk-retrigger-probe.sh）：
#   * probe 的「收起 OSK」用 `wtype -k Escape`，本机实测**不成立**（phoc:src/keyboard.c:191 的 Escape
#     只 end_grab 不隐藏 OSK；实测 Visible 仍 true）⇒ 换成「Super 进 overview（OSK 随焦点离开而隐藏）
#     → Escape 回应用（焦点回编辑器、OSK 保持隐藏）」这条**实测可用**的收起路径。
#   * probe 的坐标映射（native↔逻辑）在本机旋转屏上标定未收敛（见 PITFALLS #893 家族），本驱动
#     **不依赖精确坐标**：唯一要求「点在编辑器文本区内」（整屏几乎都是文本区），
#     所以 3 组落点都取屏中部；判据只依赖 `sm.puri.OSK0 Visible` 与截图 sha。
#     ★2026-12-10 第七十四轮：映射已查清（`PITFALLS #895`）—— Transform 270 下 `nat_x = 1904 - ly·scale`（带镜像），
#     probe 的 `lg2ph` 已修。本驱动里写死的 native 坐标都是屏中部，镜像后仍在文本区（正向对照每面都过），
#     但要知道：`drag 1600→500` 实际是**向下拖**（方向被镜像），所以别把它当「上滑滚动」引用。
#   * 已知限制（写进报告，不许当成 scroll）：gnome-text-editor 里**触摸拖拽是选区不是滚动**
#     （实测出现选区手柄）；本驱动测的是「触摸按下落在已启用 text-input 的表面上」这一条代码路径
#     —— 这正是 T98/T114 与上游的差异点，滚动与否不影响该路径是否被触发。
#
# 用法：
#   phosh/stevia/scripts/osk-face-run.sh --face A|B|C [--scenario s1|s1b|both] [--dry]
#   phosh/stevia/scripts/osk-face-run.sh --check <readings.tsv>
# 产物：device/out/osk-r73-manual/<face>/readings.tsv + shots/ + env.txt
# 退出码：0 = 三态判定完成（含 SKIP）；1 = 判红线或正向对照失败；2 = 环境错
set -u
ROOT=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
. "$ROOT/device/scripts/lib-ssh.sh" 2>/dev/null || { echo "缺 device/scripts/lib-ssh.sh" >&2; exit 2; }
UID_=${DEV_UID:-1001}; UNAME_=${DEV_USER:-$(S 'getent passwd 1001 2>/dev/null | cut -d: -f1' 5)}
[ -n "$UNAME_" ] || { echo "需 DEV_USER=<设备桌面用户>" >&2; exit 2; }
DRVDST=/tmp/oskr73-drv.sh
OUTROOT=$ROOT/device/out/osk-r73-manual
FACE=""; SCEN=both; DRY=0; CHECK=""
PASS=0; FAIL=0; SKIP=0
ok()   { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }
skip() { echo "  SKIP  $*"; SKIP=$((SKIP+1)); }

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
TEARDOWN_OUT=""
TEARDOWN_DONE=0
teardown_screen() {
  [ "${DRY:-0}" = 1 ] && return 0
  [ -n "${TEARDOWN_OUT:-}" ] || return 0
  [ "$TEARDOWN_DONE" = 1 ] && return 0
  TEARDOWN_DONE=1
  local tout rc=0
  if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
    echo "  FAIL  screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"
    FAIL=$((FAIL+1))
    return 4
  fi
  tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$TEARDOWN_OUT" 2>&1) || rc=$?
  printf '%s\n' "$tout" > "$TEARDOWN_OUT/screen-teardown.log" 2>/dev/null || true
  printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | sed 's/^/  /'
  if [ "$rc" = 0 ]; then ok "screen_teardown=PASS (drm_dpms=Off)"; else bad "screen_teardown=FAIL rc=$rc"; fi
  return "$rc"
}

U() { local b64; b64=$(printf '%s' "$1" | base64 -w0)
  S "su - $UNAME_ -c \"XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus WAYLAND_DISPLAY=wayland-0 sh -c \\\"echo $b64 | base64 -d | sh\\\"\""; }

vis() { U "busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible" 2>/dev/null | grep -o 'true\|false'; }
shot() { # shot <name> → 设备侧截图 + 主机侧取回；echo sha8
  U "rm -f $OSKDEV/shot-$1.png; grim $OSKDEV/shot-$1.png" >/dev/null 2>&1
  timeout 30 scp -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    "$TAB:$OSKDEV/shot-$1.png" "$OUT/shots/$1.png" >/dev/null 2>&1 || { echo "SHOT-FAIL"; return 1; }
  sha256sum "$OUT/shots/$1.png" | cut -c1-8
}
rec() { # rec <scenario> <phase> [note]：读 Visible + 截图，落 readings.tsv，并回显
  local scen=$1 phase=$2 note=${3:-} v s
  v=$(vis); s=$(shot "${scen}-${phase}")
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -Is)" "$FACE" "$scen" "$phase" "${v:-ERR}" "${s:-SHOT-FAIL}" "$note" >> "$OUT/readings.tsv"
  echo "    [$scen/$phase] Visible=${v:-ERR} shot=${s:-FAIL} $note" >&2
  echo "${v:-ERR}"
}
tap() { U ". $DRVDST; osk_tap $1 $2" >/dev/null 2>&1; }
drag() { # drag <x1> <y1> <x2> <y2> <steps> <ms>
  U ". $DRVDST; osk_drag $1 $2 $3 $4 $5 $6" >/dev/null 2>&1; }

dismiss_osk() { # 实测可用的收起路径：Super → overview（焦点离开，OSK 隐藏）→ Escape 回应用
  U "wtype -k Super_L" >/dev/null 2>&1; sleep 2
  U "wtype -k Escape"  >/dev/null 2>&1; sleep 2
}

POSITIVE_TAP="950 1500"   # 屏中部（编辑器文本区内，实测可把 OSK 点出来）

gate_positive() { # 正向对照：tap 文本区必须使 OSK 弹起；不过 = 本面读数无效
  local v
  tap $POSITIVE_TAP; sleep 2
  v=$(vis)
  if [ "$v" = true ]; then ok "正向对照：tap 文本区 ⇒ OSK 弹起"
  else
    # 换一个落点再试一次（屏右下 1/3 处）
    tap 600 2100; sleep 2; v=$(vis)
    if [ "$v" = true ]; then ok "正向对照（第二次落点）：tap ⇒ OSK 弹起"
    else bad "正向对照未过（tap 未使 OSK 弹起）⇒ 本面读数无效，按 SKIP 记"; return 1; fi
  fi
}

SCEN_S1() { # 主场景：聚焦 → 收起 → 拖拽 3 段（期间稠密采样 Visible）→ 拖后读数
  local v0 v1 v2 n_true
  v0=$(rec s1 pre "前置（上一场景遗留状态）")
  gate_positive || return 1
  v0=$(rec s1 focus "")
  dismiss_osk
  v1=$(rec s1 collapse "Super+Escape 收起")
  [ "$v1" = false ] && ok "收起成立（Visible=false）" || { bad "收起不成立（Visible=$v1）⇒ 后续读数无效"; return 1; }
  U ". $DRVDST; osk_poll_start $FACE-s1" >/dev/null 2>&1
  drag 1600 900 500 900 40 14
  sleep 0.4
  drag 1600 900 500 900 40 14
  sleep 0.4
  drag 1600 900 500 900 40 14
  sleep 0.6
  U ". $DRVDST; osk_poll_stop $FACE-s1" >/dev/null 2>&1
  v2=$(rec s1 drag-end "3 段拖拽后")
  n_true=$(S "grep -c true $OSKDEV/vis-$FACE-s1.log 2>/dev/null" 2>/dev/null)
  printf 'dense\t%s\ts1\tdrag-poll\t%s\ttrue_count=%s\n' "$(date -Is)" "$FACE" "${n_true:-?}" >> "$OUT/readings.tsv"
  echo "    稠密采样 true 计数 = ${n_true:-?}（$OSKDEV/vis-$FACE-s1.log）"
  if [ "$v2" = true ] || [ "${n_true:-0}" -gt 0 ]; then
    bad "拖拽期间 OSK 弹起（$FACE 面复现）"; return 1
  fi
  ok "拖拽期间 OSK 保持隐藏（$FACE 面不复现）"
}

SCEN_S1B() { # 阴性缺口：收起后再 tap 同一文本区，OSK 会不会回来
  local v
  gate_positive || return 1
  rec s1b focus "" >/dev/null
  dismiss_osk
  v=$(rec s1b collapse "Super+Escape 收起")
  [ "$v" = false ] || { bad "收起不成立"; return 1; }
  tap $POSITIVE_TAP; sleep 2
  v=$(rec s1b retap "收起后点同一文本区")
  if [ "$v" = true ]; then ok "收起后 tap 能把 OSK 请回来（缺口不成立）"; else skip "收起后 tap 请不回 OSK（缺口成立，需另开窄 issue）"; fi
}

SCEN_S1C() { # 窄缺口（干净版）：用 OSK 自己的 SetVisible(false) 收面板（= phosh 锁屏/主页键盘按钮用的同一个调用），
  # 客户端 text-input 保持 enabled 且焦点不变；再 tap 同一文本区，看面板会不会回来。
  local v
  gate_positive || return 1
  rec s1c focus "" >/dev/null
  U "busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b false" >/dev/null 2>&1
  sleep 1.5
  v=$(rec s1c im-hide "IM 自己隐藏（SetVisible false，不改焦点）")
  [ "$v" = false ] || { bad "IM 自隐不成立（Visible=$v）⇒ 本次读数无效"; return 1; }
  ok "IM 自隐成立（客户端 text-input 未被 disable）"
  tap $POSITIVE_TAP; sleep 2
  v=$(rec s1c retap "自隐后 tap 同一文本区")
  if [ "$v" = true ]; then ok "自隐后 tap 能把面板请回来（窄缺口不成立）"
  else skip "自隐后 tap 请不回来（窄缺口成立）"; fi
}

SCEN_S1D() { # 主场景的干净版：用 IM 自隐（SetVisible false）代替 overview 收起，再拖拽 3 段（无焦点变化）
  local v n_true
  gate_positive || return 1
  rec s1d focus "" >/dev/null
  U "busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b false" >/dev/null 2>&1
  sleep 1.5
  v=$(rec s1d im-hide "IM 自隐")
  [ "$v" = false ] || { bad "IM 自隐不成立（Visible=$v）"; return 1; }
  U ". $DRVDST; osk_poll_start $FACE-s1d" >/dev/null 2>&1
  drag 1600 900 500 900 40 14; sleep 0.4
  drag 1600 900 500 900 40 14; sleep 0.4
  drag 1600 900 500 900 40 14; sleep 0.6
  U ". $DRVDST; osk_poll_stop $FACE-s1d" >/dev/null 2>&1
  v=$(rec s1d drag-end "IM 自隐后 3 段拖拽")
  n_true=$(S "grep -c true $OSKDEV/vis-$FACE-s1d.log 2>/dev/null" 2>/dev/null)
  printf 'dense\t%s\ts1d\tdrag-poll\t%s\ttrue_count=%s\n' "$(date -Is)" "$FACE" "${n_true:-?}" >> "$OUT/readings.tsv"
  echo "    稠密采样 true 计数 = ${n_true:-?}"
  if [ "$v" = true ] || [ "${n_true:-0}" -gt 0 ]; then bad "IM 自隐后拖拽使面板弹回（$FACE 复现）"; return 1; fi
  ok "IM 自隐后拖拽仍隐藏（$FACE 不复现）"
}

CHECK_FILE() {
  local f=$1 red=0 seen=0
  [ -f "$f" ] || { echo "check: 无读数 $f" >&2; return 2; }
  while IFS=$'\t' read -r ts face scen phase v sha note; do
    [ "$scen" = s1 ] || continue
    case "$phase" in drag-end|drag-poll) seen=1;;
    esac
    if [ "$phase" = drag-end ] && [ "$v" = true ]; then echo "RED $face s1 drag-end Visible=true"; red=1; fi
    if [ "$phase" = drag-poll ]; then n=${note#true_count=}; [ "${n:-0}" -gt 0 ] 2>/dev/null && { echo "RED $face s1 稠密采样 true=$n"; red=1; }; fi
  done < "$f"
  [ "$seen" = 0 ] && { echo "NOT-JUDGABLE 无 s1 拖拽行"; return 2; }
  [ "$red" = 1 ] && { echo "VERDICT: REPRODUCED"; return 1; }
  echo "VERDICT: NOT-REPRODUCED"; return 0
}

face_setup() {
  local src
  mkdir -p "$ROOT/device/out/phoc-distro-059"
  case "$FACE" in
    A) src=$ROOT/device/out/phoc-distro-059/phoc
       [ -f "$src" ] || timeout 60 scp -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
         "$TAB:/usr/bin/phoc.dpkg-dist" "$src" || { echo "取不到发行版件 /usr/bin/phoc.dpkg-dist" >&2; return 2; }
       ;;
    B) src=$ROOT/device/out/phoc-t98-20261203/phoc ;;
    C) src=$ROOT/device/out/phoc-t114-tap-r72/phoc ;;
    *) echo "未知 face: $FACE" >&2; return 2 ;;
  esac
  [ -f "$src" ] || { echo "缺 phoc 件: $src" >&2; return 2; }
  local want; want=$(sha256sum "$src" | cut -d' ' -f1)
  local cur; cur=$(S "sha256sum /usr/bin/phoc" | cut -d' ' -f1)
  if [ "$cur" != "$want" ]; then
    echo "  换 phoc: ${cur:0:8} → ${want:0:8}（源 $src）"
    [ "$DRY" = 1 ] && return 0
    timeout 60 scp -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$src" "$TAB:/usr/bin/phoc.face-new" || return 2
    S "chmod 755 /usr/bin/phoc.face-new && mv /usr/bin/phoc.face-new /usr/bin/phoc" || return 2
    # ★PITFALLS #889：先停 user session target，否则新 start 与旧 stop 同事务 ⇒ init-worker SIGABRT ⇒ 会话反复死
    U "systemctl --user stop gnome-session@phosh.target" >/dev/null 2>&1; sleep 3
    S "systemctl restart greetd" 20
    sleep 12
    # ★greetd 重启后停在「向上滑动以解锁」页（phosh greeter）；触摸滑动手势未标定，键盘按键可过闸（#894）
    U "wtype -k space" >/dev/null 2>&1; sleep 1
    U "wtype -k Return" >/dev/null 2>&1; sleep 1
    U "wtype -k Escape" >/dev/null 2>&1; sleep 1
  else
    echo "  phoc 已是本面件（${want:0:8}），不重启会话"
  fi
  S "sha256sum /usr/bin/phoc /usr/libexec/phosh /usr/bin/phosh-osk-stevia; dpkg-query -W -f='\${Package} \${Version}\n' phoc phosh phosh-common phosh-osk-stevia" > "$OUT/env.txt" 2>/dev/null
  sed -i 's/^/  /' "$OUT/env.txt"
  ok "环境快照已落 $OUT/env.txt"
}

main() {
  OUT=$OUTROOT/$FACE; mkdir -p "$OUT/shots"
  TEARDOWN_OUT=$OUT
  [ "$DRY" = 1 ] || trap 'teardown_screen || true' EXIT
  # ★追加而非清空（2026-12-10 19:1x：早先版本每次 run 都 `: >` ⇒ 前一次场景的读数被抹掉，事后对不上账）
  mkdir -p "$OUT"
  echo "== face $FACE =="
  face_setup || return 2
  # 头部写在 face_setup 之后，否则记的是换件前的 sha（2026-12-10 19:1x 踩过）
  printf '# run %s phoc=%s scenario=%s\n' "$(date -Is)" "$(S 'sha256sum /usr/bin/phoc' | cut -c1-8)" "$SCEN" >> "$OUT/readings.tsv"
  # 换 phoc 会重启 greetd（会话重拉 ⇒ 所有客户端被杀）；先把客户端拉起来再做正向对照
  if ! S "pgrep -x gnome-text-editor >/dev/null && echo up" | grep -q up; then
    S 'test -f /tmp/oskr73-big.txt || { seq 1 4000 | sed "s/^/oskr73 scroll line /" > /tmp/oskr73-big.txt; chmod 644 /tmp/oskr73-big.txt; }'
    U 'nohup gnome-text-editor /tmp/oskr73-big.txt >/tmp/oskr73-gte.log 2>&1 &' >/dev/null 2>&1
    sleep 7
    echo "  已拉起 gnome-text-editor（会话重启后客户端不存）"
  fi
  # helper 必须先起（或确认在位）→ 再保证 phoc 打开的是同一个 event inode
  local hlp; hlp=$(S --stdin 30 <<'EOS'
chmod 666 /tmp/oskr73-fifo 2>/dev/null
pgrep -x oskr73-virt >/dev/null && echo HELPER=KEEP || echo HELPER=MISSING
EOS
)
  echo "  $hlp"
  echo "$hlp" | grep -q KEEP || { echo "helper 不在（先跑 phosh/stevia/scripts/osk-retrigger-probe.sh 的 deploy/start 或手工起）" >&2; return 2; }
  local curn phocfd
  curn=$(S "grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null | sed 's|.*/\(input[0-9]*\)/name|\1|'")
  phocfd=$(S "for fd in /proc/\$(pgrep -x phoc)/fd/*; do readlink \$fd; done 2>/dev/null | grep -c 'event9'")
  echo "  当前 uinput 设备=$curn，phoc 打开的 event9 fd 数=$phocfd"
  OSKDEV=$(S "s=\$(sed -n 's|^OSK_STAMP=||p' /tmp/oskr73-drv.sh); echo /tmp/oskr73-\$s")
  if [ -z "$OSKDEV" ] || ! S "test -f /tmp/oskr73-drv.sh && pgrep -x oskr73-virt >/dev/null && echo ok" | grep -q ok; then
    echo "  注入器不在（驱动/helper 缺）⇒ 先跑 phosh/stevia/scripts/osk-retrigger-probe.sh --prepare"
    ( cd "$ROOT" && bash "$ROOT/phosh/stevia/scripts/osk-retrigger-probe.sh" --prepare ) || { echo "prepare 失败" >&2; return 2; }
    OSKDEV=$(S "s=\$(sed -n 's|^OSK_STAMP=||p' /tmp/oskr73-drv.sh); echo /tmp/oskr73-\$s")
  fi
  [ -n "$OSKDEV" ] || { echo "缺 /tmp/oskr73-drv.sh（先跑 probe 部署一次）" >&2; return 2; }
  echo "  设备侧读数目录=$OSKDEV"
  U "loginctl show-session \$(loginctl list-sessions --no-legend | awk '\$3==\"$UNAME_\"{print \$1; exit}') -p LockedHint 2>/dev/null" 
  [ "$DRY" = 1 ] && return 0
  case "$SCEN" in
    s1)   SCEN_S1 ;;
    s1b)  SCEN_S1B ;;
    s1c)  SCEN_S1C ;;
    s1d)  SCEN_S1D ;;
    both) SCEN_S1 && SCEN_S1B ;;
    all)  SCEN_S1; SCEN_S1B; SCEN_S1C; SCEN_S1D ;;
  esac
  echo "== $FACE 汇总：PASS=$PASS FAIL=$FAIL SKIP=$SKIP =="
  # 收尾统一屏态终态（restore 之后；EXIT trap 兼作提前退出兜底）
  teardown_screen || true
  echo "== $FACE 汇总（含屏态终态）：PASS=$PASS FAIL=$FAIL SKIP=$SKIP =="
  [ "$FAIL" -eq 0 ]
}

while [ $# -gt 0 ]; do
  case "$1" in
    --face) FACE=${2^^}; shift 2 ;;
    --scenario) SCEN=$2; shift 2 ;;
    --dry) DRY=1; shift ;;
    --check) CHECK=$2; shift 2 ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) echo "未知参数 $1" >&2; exit 2 ;;
  esac
done
if [ -n "$CHECK" ]; then CHECK_FILE "$CHECK"; exit $?; fi
[ -n "$FACE" ] || { echo "必须 --face A|B|C" >&2; exit 2; }
main; exit $?
