#!/bin/sh
# probe-run.sh — device-side runner for popup-probe (POSIX sh)
# usage: sh probe-run.sh <mode-args...>   e.g. sh probe-run.sh --popup
# env must already contain XDG_RUNTIME_DIR / WAYLAND_DISPLAY
BIN=/tmp/popup-probe
LOG=/tmp/popup-probe.$$.log
echo "== probe-run start $(date) mode=$* =="
WAYLAND_DEBUG=1 "$BIN" "$@" 2>&1 | tee "$LOG"
rc=$?
echo "== probe-run end rc=$rc log=$LOG =="
# 收尾统一屏态终态：全屏 popup 探针结束后必须熄屏并读回 drm_dpms=Off（防亮屏过夜）
# 会话总线 ScreenSaver.SetActive(true) 是设备上实测有效的熄屏路径；失败则显式 FAIL，不假装熄灭。
BLANKED=0
if command -v gdbus >/dev/null 2>&1; then
  timeout 8 gdbus call --session --dest org.gnome.ScreenSaver \
    --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive true >/dev/null 2>&1 && BLANKED=1
fi
i=0
while [ "$i" -le 20 ]; do
  D=$(cat /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | head -1)
  [ "$D" = Off ] && break
  sleep 0.25 2>/dev/null || sleep 1
  i=$((i + 1))
done
D=$(cat /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | head -1)
B=$(cat /sys/class/backlight/*/bl_power 2>/dev/null | head -1)
echo "screen_teardown_dpms=${D:-na} bl_power=${B:-na} blank_rc=${BLANKED}"
if [ "${D:-na}" = Off ] || [ "${B:-na}" = 4 ]; then
  echo "screen_teardown=PASS"
else
  echo "screen_teardown=FAIL"
fi
exit 0
