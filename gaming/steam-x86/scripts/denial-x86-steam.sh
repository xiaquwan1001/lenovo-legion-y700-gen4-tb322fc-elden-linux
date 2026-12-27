#!/bin/bash
# denial-x86-steam.sh — 在 Denial Mobile（Wayland + 自带 rootless Xwayland :0）上启原生 ARM64 Steam
# （G3-A），采样进程/窗口/登录日志并截图。主机侧执行；设备动作须由 device/scripts/device-lock.sh 包住。
#
#   device/scripts/device-lock.sh -w 600 bash gaming/steam-x86/scripts/denial-x86-steam.sh [选项]
#
# 选项：
#   --secs N      Steam 运行秒数（timeout -k 10，默认 240）
#   --user NAME   设备桌面用户（默认 xuqianhui1001）
#   --display :N  X display（默认 :0 = Denial 自带 Xwayland）
#   --dry-run     只打印远程脚本与命令
#   --out DIR     主机侧证据目录（默认 device/out/denial-x86-20261218/steam）
#
# 设备侧落点：/home/<user>/g3-steam/logs/{launch-steam.sh,steam.stdout,steam.stderr,steam-shot.png,...}
set -u
TAB=${TAB:-root@192.168.7.1}
USR=xuqianhui1001
SECS=240
DISPN=:0
OUT=device/out/denial-x86-20261218/steam
DRY=0
while [ $# -gt 0 ]; do
	case "$1" in
	--secs) SECS=$2; shift 2 ;;
	--user) USR=$2; shift 2 ;;
	--display) DISPN=$2; shift 2 ;;
	--dry-run) DRY=1; shift ;;
	--out) OUT=$2; shift 2 ;;
	-h|--help) sed -n '2,16p' "$0"; exit 0 ;;
	*) echo "unknown arg: $1" >&2; exit 2 ;;
	esac
done
SSH="ssh -o BatchMode=yes -o ConnectTimeout=10 $TAB"
mkdir -p "$OUT"

cat > "$OUT/remote-steam.sh" <<REMOTE
set -u
USR=$USR
SECS=$SECS
DISPN=$DISPN
H=\$(getent passwd \$USR | cut -d: -f6)
UIDN=\$(id -u \$USR)
XDG=/run/user/\$UIDN
LOG=\$H/g3-steam/logs
STEAM=\$H/.local/share/Steam
FEED=\$H/g3-steam/work/feed
mkdir -p \$LOG; chown -R \$USR:\$USR \$LOG
WL=\$(ls \$XDG | grep -m1 '^wayland-')
[ -n "\$WL" ] || WL=wayland-1
asuser() { runuser -u \$USR -- env HOME=\$H XDG_RUNTIME_DIR=\$XDG WAYLAND_DISPLAY=\$WL DISPLAY=\$DISPN "\$@"; }

echo "=== 0. #464 取证前置 ==="
cat /sys/class/drm/card0-DSI-1/status /sys/class/drm/card0-DSI-1/enabled /sys/class/drm/card0-DSI-1/dpms 2>/dev/null | tr '\\n' ' '; echo
command -v grim xdotool xdpyinfo || true
echo "session user: \$USR uid=\$UIDN home=\$H wayland=\$WL"
echo "wayland sockets: \$(ls \$XDG | grep -E '^wayland-|^X' | tr '\\n' ' ')"
ls -l /tmp/.X11-unix/ 2>/dev/null | tail -3
asuser xdpyinfo -display \$DISPN 2>&1 | head -3

# 清掉可能残留的旧 steam
pkill -u \$USR -x steam 2>/dev/null; pkill -u \$USR -x steamwebhelper 2>/dev/null; sleep 1

echo "=== 1. local feed server ==="
pgrep -u \$USR -f "http.server 8080" >/dev/null || asuser bash -c "nohup python3 -m http.server 8080 --bind 127.0.0.1 --directory \$FEED >\$LOG/feed.log 2>&1 &"
for i in \$(seq 1 40); do curl -fsS -o /dev/null http://127.0.0.1:8080/ 2>/dev/null && break; sleep 0.25; done
curl -fsS -o /dev/null http://127.0.0.1:8080/ && echo "feed up 127.0.0.1:8080"

echo "=== 2. launch steam ==="
: > \$LOG/steam.stdout; : > \$LOG/steam.stderr
cat > \$LOG/launch-steam.sh <<LAUNCH
#!/bin/bash
export HOME=\$H XDG_RUNTIME_DIR=\$XDG WAYLAND_DISPLAY=\$WL DISPLAY=\$DISPN
export SDL_VIDEODRIVER=x11
export LD_LIBRARY_PATH=\$STEAM/steamrtarm64:\$STEAM/lib/aarch64-linux-gnu
export STEAM_RUNTIME=0
exec timeout -k 10 \$SECS \$STEAM/steamrtarm64/steam -overridepackageurl http://127.0.0.1:8080 -noreactlog -console
LAUNCH
chmod 755 \$LOG/launch-steam.sh; chown \$USR:\$USR \$LOG/launch-steam.sh
setsid runuser -u \$USR -- bash \$LOG/launch-steam.sh >\$LOG/steam.stdout 2>\$LOG/steam.stderr < /dev/null &
LPID=\$!
echo "launcher pid=\$LPID start=\$(date -u +%FT%TZ)"

echo "=== 3. sample ==="
prev=0
for t in 15 30 45 60 90 120 150 180 240; do
  [ \$t -gt \$SECS ] && break
  sleep \$((t - prev)); prev=\$t
  echo "-- t=\$t steams=\$(pgrep -u \$USR -c -x steam) webhelpers=\$(pgrep -u \$USR -c -x steamwebhelper) xwayland=\$(pgrep -c -x Xwayland)"
  asuser xdotool search --name "" getwindowname %@ 2>/dev/null | grep -v '^\$' | head -12
  grep -h "SetLoginState" \$STEAM/logs/steamui_login.txt 2>/dev/null | tail -2
done

echo "=== 4. screenshot (grim on Denial wayland) ==="
asuser bash -c "grim \$LOG/steam-shot.png 2>\$LOG/grim.err; echo grim_rc=\$? size=\$(stat -c%s \$LOG/steam-shot.png 2>/dev/null || echo 0)"
head -3 \$LOG/grim.err

echo "=== 5. final process/window snapshot ==="
ps -u \$USR -o pid,comm,etime --sort=-etime | grep -E 'steam|Xwayland' | head -20
asuser xdotool search --name "" getwindowname %@ 2>/dev/null | grep -v '^\$' > \$LOG/windows.txt
asuser xdotool search --name "Sign in to Steam" getwindowgeometry %@ 2>/dev/null
echo "=== 6. log tails ==="
echo "-- WaitingForCredentials count:"; grep -c "WaitingForCredentials - OK" \$STEAM/logs/steamui_login.txt 2>/dev/null
tail -3 \$STEAM/logs/steamui_login.txt 2>/dev/null
echo "-- bootstrap_log tail:"; tail -5 \$STEAM/logs/bootstrap_log.txt 2>/dev/null
echo "-- steam.stderr tail:"; tail -8 \$LOG/steam.stderr
echo "-- steam.stdout tail:"; tail -8 \$LOG/steam.stdout
echo "-- sigsegv/core matches:"; grep -rliE "sigsegv|core dumped" \$LOG/steam.stderr \$LOG/steam.stdout \$STEAM/logs/*.txt 2>/dev/null || echo 0
echo "=== 7. launcher alive? ==="
kill -0 \$LPID 2>/dev/null && echo alive || echo exited
REMOTE

if [ "$DRY" = 1 ]; then
	echo "[dry] ssh $TAB 'bash -s' < $OUT/remote-steam.sh"
	exit 0
fi

timeout -k 10 $((SECS + 150)) $SSH "bash -s" < "$OUT/remote-steam.sh" 2>&1 | tee "$OUT/run.log"

# 拉回设备侧日志（小件）
timeout -k 10 120 $SSH "tar -C /home/$USR/g3-steam/logs -cf - ." 2>/dev/null | tar -C "$OUT" -xf - 2>/dev/null || true
timeout -k 10 120 $SSH "tar -C /home/$USR/.local/share/Steam/logs -cf - ." 2>/dev/null | tar -C "$OUT" -xf - 2>/dev/null || true
# 收尾统一屏态终态：游戏/Steam 退出后回桌面再熄屏，读回 drm_dpms=Off（防亮屏过夜）
ROOT_ST=${ROOT_ST:-$(cd "$(dirname "$0")/../../.." && pwd)}
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT_ST/device/scripts/fixture-screen-teardown.sh}
if [ -x "$SCREEN_TEARDOWN_SH" ]; then
	tdrc=0; tdout=$(bash "$SCREEN_TEARDOWN_SH" --out "$OUT" 2>&1) || tdrc=$?
	printf '%s\n' "$tdout" | tee -a "$OUT/screen-teardown.log"
	[ "$tdrc" = 0 ] || echo "screen_teardown=FAIL rc=$tdrc（屏态终态未达 dpms=Off）"
else
	echo "screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"
fi
ls -la "$OUT" | head -30
