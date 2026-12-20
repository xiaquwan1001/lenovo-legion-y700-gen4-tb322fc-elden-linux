#!/bin/bash
# RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md）
# denial-droidloom-evidence.sh — droidloom 67 在 Denial 根上的上机取证（只读 + 启一个内置应用 + 截图）
# 用法：
#   scripts/device-lock.sh -w 600 bash scripts/denial-droidloom-evidence.sh            # 全部
#   scripts/device-lock.sh -w 300 bash scripts/denial-droidloom-evidence.sh readonly   # 只读（不启应用/不截图）
# env：TAB / R（产物目录）
set -u
TAB=${TAB:-root@192.168.7.1}
R=${R:-out/denial-droidloom-20261218}
U=xuqianhui1001
E="XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
MODE=${1:-full}
mkdir -p "$R"

say() { printf '\n===== %s (%s) =====\n' "$*" "$(date -u +%FT%TZ)"; }
ssh_() { timeout -k 5 300 ssh -o ConnectTimeout=10 "$TAB" "$@" 2>&1; }
usys_() { ssh_ "timeout -k 3 60 runuser -u $U -- env $E $*"; }

if [ "$MODE" = full ]; then
  say "0. 用户单元 enable + 清旧 failed 态（legacy autostart 单元）" | tee -a "$R/08-evidence.txt"
  ssh_ "timeout -k 3 30 runuser -u $U -- env $E systemctl --user enable droidloom.service 2>&1; \
        timeout -k 3 30 runuser -u $U -- env $E mkdir -p /home/$U/.local/state/droidloom; \
        touch /home/$U/.local/state/droidloom/starts-at-login; chown -R $U:$U /home/$U/.local/state/droidloom; \
        timeout -k 3 30 runuser -u $U -- env $E systemctl --user reset-failed 'app-droidloom\\x2dcell@autostart.service' 2>&1 || true; \
        ls -l /home/$U/.config/systemd/user/graphical-session.target.wants/ 2>&1" | tee -a "$R/08-evidence.txt"
fi

say "1. droidloomctl status（用户身份）" | tee -a "$R/08-evidence.txt"
ssh_ "timeout -k 3 40 runuser -u $U -- env $E droidloomctl status 2>&1" | tee -a "$R/08-evidence.txt"

say "2. 单元状态（system droidloomd + user droidloom*）" | tee -a "$R/08-evidence.txt"
ssh_ "echo '--- system'; systemctl is-active droidloomd.service; systemctl is-enabled droidloomd.service 2>&1; \
      echo '--- user'; timeout -k 3 40 runuser -u $U -- env $E systemctl --user list-units 'droidloom*' --all --no-pager 2>&1 | head -16; \
      echo '--- failed (system)'; systemctl --failed --no-legend 2>&1; echo '--- failed (user)'; \
      timeout -k 3 40 runuser -u $U -- env $E systemctl --user --failed --no-legend 2>&1" | tee -a "$R/08-evidence.txt"

say "3. adb 端点 + Android 属性" | tee -a "$R/08-evidence.txt"
ssh_ "timeout -k 3 20 adb devices 2>&1; \
      echo '--- props'; timeout -k 3 15 adb -s 10.177.0.2:5555 shell getprop sys.boot_completed 2>&1; \
      timeout -k 3 15 adb -s 10.177.0.2:5555 shell getprop ro.build.version.release 2>&1; \
      timeout -k 3 15 adb -s 10.177.0.2:5555 shell getprop ro.build.version.sdk 2>&1; \
      echo '--- focus'; timeout -k 3 15 adb -s 10.177.0.2:5555 shell 'dumpsys window | grep -m2 -E \"mCurrentFocus|mFocusedApp\"' 2>&1" | tee -a "$R/08-evidence.txt"

[ "$MODE" = readonly ] && { echo "READONLY DONE"; exit 0; }

say "4. 内置应用清单" | tee -a "$R/08-evidence.txt"
ssh_ "timeout -k 3 60 runuser -u $U -- env $E droidloomctl applications 2>&1 | head -25" | tee -a "$R/08-evidence.txt"

say "5. 启动 com.android.settings" | tee -a "$R/08-evidence.txt"
ssh_ "timeout -k 3 120 runuser -u $U -- env $E droidloomctl launch com.android.settings 2>&1; echo LAUNCH_RC=\$?" | tee -a "$R/08-evidence.txt"

say "6. 启动后取证：窗口/焦点 + 截图" | tee -a "$R/08-evidence.txt"
sleep 8
ssh_ "echo '--- adb focus'; timeout -k 3 15 adb -s 10.177.0.2:5555 shell 'dumpsys window | grep -m3 -E \"mCurrentFocus|mFocusedApp|Settings\"' 2>&1; \
      echo '--- wayland clients'; timeout -k 3 20 runuser -u $U -- env $E wlr-randr --json 2>/dev/null | head -c 300; echo; \
      echo '--- grim screenshot'; timeout -k 3 30 runuser -u $U -- env $E WAYLAND_DISPLAY=\$(basename \$(ls /run/user/1001/wayland-[0-9]* 2>/dev/null | grep -v lock | head -1)) grim - 2>/dev/null | wc -c" | tee -a "$R/08-evidence.txt"
# 截图取回（grim 走 stdout，二进制不能混进 tee）
ssh_ "timeout -k 3 40 runuser -u $U -- env $E WAYLAND_DISPLAY=\$(basename \$(ls /run/user/1001/wayland-[0-9]* 2>/dev/null | grep -v lock | head -1)) grim - " > "$R/settings-window.png" 2>"$R/grim.err"
echo "grim size = $(stat -c%s "$R/settings-window.png") B ; err=$(head -c 200 "$R/grim.err")" | tee -a "$R/08-evidence.txt"

say "7. 启动后 droidloomctl status + journal 摘要" | tee -a "$R/08-evidence.txt"
ssh_ "timeout -k 3 40 runuser -u $U -- env $E droidloomctl status 2>&1; \
      echo '--- user journal tail'; timeout -k 3 40 runuser -u $U -- env $E journalctl --user -u droidloom.service --no-pager -n 15 2>&1 | tail -18" | tee -a "$R/08-evidence.txt"
echo "EVIDENCE DONE"
