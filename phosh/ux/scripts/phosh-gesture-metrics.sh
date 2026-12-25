#!/bin/sh
# phosh-gesture-metrics.sh — phosh/phoc 手势量化「实测侧」只读采集（设备侧执行）
#
# 用途：为 U3/U4/U6a 一次设备窗采集手势/动画/缩放相关「实测值」，与
#   phosh/archive/20261219-reports-old/phosh-gesture-visual-hostprep-20261129.md §2 的「源码常量 → 预期值」表逐条对照。
# 纪律：只读。不 gsettings set、不写文件（除 stdout）、不注入输入、不动服务。
#   所有命令都是读：dpkg -l / gsettings get / cat /sys / ps / systemctl is-active / wlr-randr(可选)。
#
# 用法（设备侧，项目规则：整文件 scp 到 /tmp 再 sh）：
#   scp phosh/ux/scripts/phosh-gesture-metrics.sh elden:/tmp/ && ssh elden 'sh /tmp/phosh-gesture-metrics.sh'
# 可选：--json   末尾追加一行机器可读 JSON（便于脚本化 diff 预期/实测）
#
# 输出：`KEY=VALUE # EXPECTED: ...` 行（EXPECTED = 源码常量/设备取证预期，见报告 §2）。

set -u

JSON=0
for arg in "$@"; do
  case "$arg" in
    --json) JSON=1 ;;
    *) echo "unknown arg: $arg" >&2; exit 2 ;;
  esac
done

COLLECT=""

emit() {  # emit KEY VALUE "EXPECTED note"
  printf '%s=%s # EXPECTED: %s\n' "$1" "$2" "$3"
  COLLECT="$COLLECT
$1=$2"
}

have() { command -v "$1" >/dev/null 2>&1; }

echo "## phosh-gesture-metrics $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# --- 0) 版本与运行形态 ------------------------------------------------------
if have dpkg; then
  emit PHOC_VERSION "$(dpkg-query -W -f='${Version}' phoc 2>/dev/null)" "0.46.0-1（设备在版，device-probe.log 2026-11-27）"
  emit PHOSH_VERSION "$(dpkg-query -W -f='${Version}' phosh 2>/dev/null)" "0.46.0-3+deb13u1"
  emit WLROOTS_VERSION "$(dpkg -l 'libwlroots-0.18' 2>/dev/null | awk '/^ii/{print $3}')" "0.18.2-3"
fi

# --- 1) 面板模式 / 刷新率 / 实际 scale --------------------------------------
MODE_FILE=""
for f in /sys/class/drm/card*-*/modes; do
  [ -r "$f" ] || continue
  if grep -q '3040' "$f" 2>/dev/null; then MODE_FILE="$f"; break; fi
done
if [ -n "$MODE_FILE" ]; then
  MODE="$(head -n1 "$MODE_FILE")"
  emit PANEL_MODE "$MODE" "1904x3040（U1 几何真值）"
  W="$(echo "$MODE" | sed 's/^\([0-9]*\)x.*/\1/')"
  H="$(echo "$MODE" | sed 's/^[0-9]*x\([0-9]*\).*/\1/')"
  # 刷新率：modes 文件只有分辨率；优先 wlr-randr 的 `… , 60.000000 Hz (current…)`，其次 mode 串里的 @60，最后诚实 UNKNOWN
  RR=""
  if have wlr-randr; then
    RR="$(wlr-randr 2>/dev/null | awk '/current/{for(i=1;i<=NF;i++) if($i=="Hz"){print $(i-1); exit}}')"
  fi
  [ -n "$RR" ] || RR="$(echo "$MODE" | sed -n 's/.*@\([0-9.]*\).*/\1/p')"
  emit PANEL_WIDTH_PX "${W:-?}" "1904"
  emit PANEL_HEIGHT_PX "${H:-?}" "3040"
  emit PANEL_REFRESH_HZ "${RR:-UNKNOWN}" "60（面板刷新率，U4-R4）"
  emit PANEL_MODE_FILE "$MODE_FILE" "card0-DSI-1"
else
  emit PANEL_MODE "UNKNOWN" "1904x3040@60"
fi

# 实际 scale：scaling-factor=0（自动）时只有会话内 wlr-randr 知道真值 —— U4-R2 的第一手数据
if have wlr-randr && [ -n "${WAYLAND_DISPLAY:-}" ]; then
  emit WLR_RANDR_SCALE "$(wlr-randr 2>/dev/null | grep -m1 -oE 'Scale: [0-9.]+' | awk '{print $2}')" "自动缩放真值（U4 必采；预期 1/2/3 未知）"
else
  emit WLR_RANDR_SCALE "NOT-AVAILABLE" "需在会话内跑 wlr-randr（U4-R2 待实测）"
fi

# --- 2) gsettings 实测 ------------------------------------------------------
gs() { # gs SCHEMA KEY EXPECTED-NOTE
  if have gsettings; then
    v="$(gsettings get "$1" "$2" 2>/dev/null || echo UNREADABLE)"
  else
    v="NO-GSETTINGS"
  fi
  emit "GS_$(echo "$1.$2" | tr 'a-z.-' 'A-Z__')" "$v" "$3"
}

gs org.gnome.desktop.interface enable-animations "true=动效总闸开（phosh animation.c:223 唯一总闸）"
gs org.gnome.desktop.interface scaling-factor "uint32 0=自动（U4 复现面；真值看 WLR_RANDR_SCALE）"
gs org.gnome.desktop.interface text-scaling-factor "1.0"
gs sm.puri.phoc auto-maximize "设备偏离上游默认：设备=false，上游=true（影响 phoc 淡入门 view.c:1299-1301）"
gs sm.puri.phoc scale-to-fit "false"
gs sm.puri.phosh shell-layout "'device'（非 device 则圆角避让整体跳过，layout-manager.c get_corner_shift）"
gs sm.puri.phosh osk-unfold-delay "1.0（唯一可配手势手感键，范围 [0.5,2.0]）"
if have gsettings; then
  emit GS_WM_KEYBINDINGS_CLOSE "$(gsettings get org.gnome.desktop.wm.keybindings close 2>/dev/null || echo UNREADABLE)" "须含 XF86Back（D13 链路；phoc keybindings.c 消费）"
else
  emit GS_WM_KEYBINDINGS_CLOSE "NO-GSETTINGS" "须含 XF86Back"
fi

# --- 3) 边缘手势（lisgd 旁路）实测 ------------------------------------------
LISGD_ARGS=""
for p in /proc/[0-9]*/cmdline; do
  [ -r "$p" ] || continue
  if tr '\0' ' ' < "$p" 2>/dev/null | grep -q 'lisgd'; then
    LISGD_ARGS="$(tr '\0' ' ' < "$p" 2>/dev/null | sed 's/ *$//')"
    break
  fi
done
emit LISGD_CMDLINE "${LISGD_ARGS:-NOT-RUNNING}" "-t 60(px) -m 800(ms) -r 45(deg) -w 1904 -h 3040，LR 双侧 45° 档"
if have systemctl; then
  LISGD_SVC="$(systemctl is-active lisgd-edge-swipe 2>/dev/null)"
  [ -n "$LISGD_SVC" ] || LISGD_SVC=unknown
  emit LISGD_SERVICE "$LISGD_SVC" "active（D13 常驻件）"
fi

# --- 4) 预期值速查（源码常量，非实测；供与上面对照） -------------------------
cat <<'EOF'
# --- SOURCE CONSTANTS (compile-time, phosh/phoc 0.46.0; 见报告 §2 表) ---
# CONST PHOSH_HOME_BAR_HEIGHT=15              # 逻辑px  phosh home.h:16；设备px = 15*scale
# CONST PHOSH_HOME_DRAG_THRESHOLD=0.3         # 屏高比例 phosh home.c:31；设备px = 0.3*3040 = 912
# CONST PHOSH_TOP_BAR_HEIGHT=32               # 逻辑px  phosh top-panel.h:16
# CONST REVEALER_TRANSITION_MS=400            # ms      phosh revealer.c:194
# CONST APP_GRID_DECK_MS=200                  # ms      phosh app-grid.c:783
# CONST PHOC_ANIM_DURATION_WINDOW_FADE=150    # ms      phoc view.c:28（auto-maximize 窗口被门掉）
# CONST PHOC_CAPTURE_THRESHOLD_MS=150         # ms      phoc gesture-swipe.c:21
# CONST PHOC_DRAG_ACCEPT_THRESHOLD=16         # 逻辑px  phoc layer-shell-effects.c:22 ⇒ 未补偿 jump_px ≥ 16 逻辑px
# CONST PHOC_DRAG_REJECT_THRESHOLD=24         # 逻辑px  phoc layer-shell-effects.c:23
# CONST PHOC_SLIDE_ANIM_MS=300                # ms      phoc layer-shell-effects.c:24
# CONST PHOC_FLING_V_MIN=1500                 # 逻辑px/s phoc layer-shell-effects.c:25
# CONST PHOC_ANIM_DURATION_SHIELD_MS=250      # ms      phoc output-shield.c:21
# 换算（设备 1904x3040）：逻辑px = 设备px / scale
#   scale=1: jump≥16设备px, home-drag=912设备px, bar=15设备px, top=32设备px
#   scale=2: jump≥32设备px, bar=30设备px, top=64设备px
#   scale=3: jump≥48设备px, bar=45设备px, top=96设备px
EOF

# --- 5) 可选 JSON -----------------------------------------------------------
if [ "$JSON" = 1 ]; then
  printf '# JSON '
  echo "$COLLECT" | sed '1d' | awk -F= '
    {
      k=$1; $1=""; v=substr($0,2);
      gsub(/\\/,"\\\\",v); gsub(/"/,"\\\"",v);
      printf "%s\"%s\":\"%s\"", (n++?",":""), k, v
    }'
  printf '\n'
fi
