#!/bin/bash
# deploy-desktop-shell.sh — 把「minbase 根」补成能起 Phosh 桌面的 appliance（主机侧驱动，幂等）
#
# 为什么有这个脚本（2026-11-19）：11-19 下午的 root = 6 GiB minbase（Debian 13 trixie，165 包，
# 没有 udev/桌面包）。手工把桌面拉起来时踩到四个点，全部在此固化：
#   ① 缺 `udev` → 模块零加载（该坑已在 11-19 另一条 session 落账；本脚本 2b) 已机械化）
#   ② `phosh` 0.59 的 gnome-session 会话**必须**有 `sm.puri.OSK0`（overlay 件名
#      `phosh-osk-stevia`，Exec 见 /usr/local/share/applications/sm.puri.OSK0.desktop），缺它 = `Unable to find required component 'sm.puri.OSK0'`
#      → `gnome-session-failed` → 屏上只有黑底转圈；
#   ③ Debian trixie 的 Mesa 25.0.7 freedreno 不认识 Adreno 830
#      （`MESA: error: fd_pipe_new2: unsupported GPU id 0x0 / chip id 0xe844050000`）
#      → phoc GL 后端起不来 → greetd 5 次 start-limit-hit；
#      处置 = `/etc/elden-soft-render`（pixman 软合成，见 elden-session-user）；
#   ④ `gsettings`（`libglib2.0-bin`）缺失 → gnome-session 的环境探测脚本报错。
#
# 用法（主机侧，设备已在 USB-NCM 上可达）：
#   phosh/scripts/deploy-desktop-shell.sh            # 真跑
#   phosh/scripts/deploy-desktop-shell.sh --check    # 只报告（不改设备）
#   TAB=root@192.168.7.1 phosh/scripts/deploy-desktop-shell.sh
#
# 判据（--check 退出码 0 = 已达标）：
#   a) 包齐：udev phosh phoc greetd seatd gnome-session-bin phosh-osk-stevia libglib2.0-bin
#      gnome-settings-daemon upower dbus-x11 xwayland（2026-11-30 加，PITFALLS #787）
#   a2) systemd-udevd = active + /dev/dri/card0 + /dev/fb0 + DPU 聚合 bound（PITFALLS #681：
#      装有 udev 但服务没起来 = 零模块加载，症状与「显示链坏」无法区分）
#   b) 桌面用户存在（DEV_USER 指定，缺省按设备 uid 1001 解析）；/usr/local/sbin/elden-session-user 与仓内逐字节相同
#   c) `systemctl is-active greetd` = active；`phoc`+`phosh`+`phosh-osk-stevia` 三进程在
#   d) `grim` 截图 > 20 KB（黑底转圈那种只有 ~33 KB 且**没有顶栏**，靠人眼/字节双门，
#      脚本只判字节；顶栏判据见 PITFALLS 新增条）
#   e) 「返回」关窗链在位（§15）：`wm.keybindings close` 解析后含 'XF86Back' + lisgd + uinput-back
#   f) 传感器 FastRPC 服务不重启-loop（§20）：unit 与仓内一致 + `Type=simple` + `RestartPreventExitStatus` 含 4
#      + `SubState=running` 且 `NRestarts=0` + 本 boot 无 `Could not attach to FastRPC node`（PITFALLS #772/#773）
#
# 回归门：scripts/doctor/22-desktop-chain.py（check-doctor §22）静态校验「包集/服务/坑号/手册步」
#   四者不漂移——例如有人从 PKGS 里删掉 udev 或 phosh-osk-stevia，§22 立刻 FAIL。
#
# 纪律：设备访问走 device/scripts/lib-device-lock.sh（device_lock_acquire，见下方 MODE 解析后）；
#       apt 只装不升级；不动机器人内核/引导。
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
TAB=${TAB:-root@192.168.7.1}
T=${T:-8}
# 桌面会话用户（耳机/音频/触觉的 user unit 都跑在它下面；重建根实测 uid=1001）
DEV_USER=${DEV_USER:-}
DEV_UID=${DEV_UID:-1001}
SSH=(ssh -o StrictHostKeyChecking=no -o ConnectTimeout="$T" -o ConnectionAttempts=1 -o BatchMode=yes -b 0 "$TAB")
if [ -z "${DEV_USER:-}" ]; then
	DEV_USER=$("${SSH[@]}" "getent passwd 1001 2>/dev/null | cut -d: -f1" 2>/dev/null || true)
fi
[ -n "${DEV_USER:-}" ] || { echo "deploy-desktop-shell: 需 DEV_USER=<设备桌面用户>（或设备 1001 用户可查）" >&2; exit 2; }
SCP=(scp -o StrictHostKeyChecking=no -o ConnectTimeout="$T" -o BatchMode=yes -q)
# 落件统一走 device-ctl put（PITFALLS #800 / T81）：空源拒绝、两侧 sha256 对齐、<dst>.dctl-new 原子 mv。
# 设备锁已由本脚本持有（lib-device-lock 的 HELD 变量已 export）⇒ put 不会再抢锁。失败必须让调用方停（显式 || return）。
put_file() { # put_file <src> <dst> <mode> [owner]
	[ -f "$1" ] || { echo "put_file: 本地缺 $1" >&2; return 1; }
	"$ROOT/device/scripts/device-ctl" put "$1" "$2" --mode "$3" ${4:+--owner "$4"} >/dev/null \
		|| { echo "put_file: put 失败 $1 -> $2（具体原因见上一行 device-ctl stderr）" >&2; return 1; }
	return 0
}
SESS_USER=$ROOT/distro/packaging/elden-userland/files/usr/local/sbin/elden-session-user
ENSURE_USER=$ROOT/distro/rootfs/debian/ensure-desktop-user.sh
PKGS="udev phosh phoc greetd seatd gnome-session-bin phosh-osk-stevia libglib2.0-bin gnome-settings-daemon upower dbus-x11 xwayland" # xwayland: 2026-11-30 加入（PITFALLS #787：自编 phoc 的 Xwayland 基线依赖，不该靠临时装）
# 2026-12-07：OSK 件 phosh-osk-stub → phosh-osk-stevia（phosh 0.59 栈改名；#682 的事故语义不变 =
# 「没有 OSK 会话总线必黑底转圈」，设备现态 `phosh-osk-stevia 0.59.0-1`，`phosh-osk-stub` 不在位）
MODE=run
case "${1:-}" in
	--check) MODE=check ;;
	-h|--help) sed -n '2,35p' "$0"; exit 0 ;;
	"") ;;
	*) echo "未知参数 ${1:-}" >&2; exit 2 ;;
esac
missing=0
WARN=0
ok()   { printf '  ok    %s\n' "$*"; }
no()   { printf '  MISS  %s\n' "$*"; missing=$((missing + 1)); }
warn() { printf '  WARN  %s\n' "$*"; WARN=$((WARN + 1)); }
fix()  { printf '  FIX   %s\n' "$*"; }

# 设备锁（2026-11-30 修矛盾 2：下方纪律声称走 device-lock，实测 0 调用 ⇒ 两个 agent 同时跑
# --check 会互撞）。lib 内部先查已持锁标记 ⇒ 已持锁的调用方不会被自锁。
. "$ROOT/device/scripts/lib-device-lock.sh"
device_lock_acquire

[ -f "$SESS_USER" ] || { echo "缺 $SESS_USER" >&2; exit 2; }
[ -f "$ENSURE_USER" ] || { echo "缺 $ENSURE_USER" >&2; exit 2; }

echo "== 1) 设备可达性 =="
"${SSH[@]}" 'uname -r; . /etc/os-release; echo "$PRETTY_NAME"' || { echo "设备不可达（$TAB）" >&2; exit 3; }

echo "== 2) 包盘点 =="
for p in $PKGS; do
	st=$("${SSH[@]}" "dpkg-query -W -f='\${Status}' $p 2>/dev/null")
	case "$st" in
		# ★2026-11-24：`apt-mark hold` 会把 Status 首字段从 `install` 变成 `hold`
		# （我们用 divert+hold 装自编 osk-stub/phoc，PITFALLS #654）⇒ 只锁 `" ok installed"`，
		# 否则每日门会因「我们自己做的正确动作」常红（实测 phosh-osk-stub 假 MISS）。
		*" ok installed") ok "$p" ;;
		*)
			if [ "$MODE" = check ]; then no "$p"; else
				"${SSH[@]}" "DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends $p >/tmp/apt-$p.log 2>&1" \
					&& fix "$p 已装" || no "$p 安装失败（/tmp/apt-$p.log）"
			fi ;;
	esac
done

# 2b) udev —— minbase 根的头号坑（PITFALLS #681）：没有 systemd-udevd 时**任何**模块都不会
# 被 modalias 自动加载（fastrpc/ath12k/音频/DP bridge 全缺），DP 组件一直 defer 拖死 DPU
# 聚合 ⇒ 症状是「只有背光 + /sys/class/drm 里只有 version」，看起来像 DTB/DP 布线坏。
# 判据 = 服务 active + card0/fb0 在；不是「包装了」就算过（装了没启用照样零加载）。
echo "== 2b) udev / 模块自动加载（#681）=="
udev_st=$("${SSH[@]}" 'systemctl is-active systemd-udevd 2>/dev/null')
if [ "$udev_st" = active ]; then
	ok "systemd-udevd active"
elif [ "$MODE" = check ]; then
	no "systemd-udevd 非 active（模块不会自动加载 ⇒ 无 /dev/dri）"
else
	"${SSH[@]}" 'systemctl enable --now systemd-udevd >/dev/null 2>&1; systemctl is-active systemd-udevd' >/dev/null \
		&& fix "已 enable --now systemd-udevd" || no "起 systemd-udevd 失败"
fi
ndri=$("${SSH[@]}" 'ls /dev/dri/card0 /dev/fb0 2>/dev/null | wc -l' 2>/dev/null)
if [ "${ndri:-0}" -ge 2 ] 2>/dev/null; then
	ok "/dev/dri/card0 + /dev/fb0 在（GPU/显示已 bind）"
else
	no "缺 /dev/dri/card0 或 /dev/fb0（显示链没起来；查 dmesg 与 device_component）"
fi
# DPU 聚合 = 「显示到底通没通」的唯一结构性判据（#681 就是靠它定位的）。
dpu=$("${SSH[@]}" 'test -d /sys/kernel/debug/device_component || { echo NODEBUGFS; exit 0; }; \
	if grep -qs "aggregate not bound" /sys/kernel/debug/device_component/*display-controller; then echo NOTBOUND; else echo BOUND; fi')
case "$dpu" in
	BOUND)    ok "DPU 组件聚合已 bound（ae01000.display-controller）" ;;
	NOTBOUND) no "DPU 聚合 aggregate not bound（某组件在 defer；先看 dmesg | grep -c bound）" ;;
	*)        no "device_component debugfs 不可读，无法判定 DPU 聚合（挂 debugfs 后重跑）" ;;
esac

echo "== 3) 桌面用户 =="
if "${SSH[@]}" "getent passwd $DEV_USER >/dev/null"; then ok "$DEV_USER 存在"
elif [ "$MODE" = check ]; then no "缺桌面用户 $DEV_USER"
else
	"${SCP[@]}" "$ENSURE_USER" "$TAB:/tmp/ensure-desktop-user.sh" &&
		"${SSH[@]}" 'sh /tmp/ensure-desktop-user.sh >/tmp/ensure-user.log 2>&1' &&
		fix "已建 $DEV_USER（/tmp/ensure-user.log）" || no "建用户失败"
fi

echo "== 3b) 账户接入面（authorized_keys + sudo 免密）=="
# 为什么单列一节（PITFALLS #689）：重建最小根只恢复「包 + 桌面」，**账户接入面不属包**，
# 于是 root 有公钥、桌面用户没有 ⇒ 文档默认入口 `ssh elden` 直接 Permission denied，
# 表现为「ssh 不通 / 设备丢了」，而 root@ 一直好用。
PUBF=${PUBKEY:-$HOME/.ssh/id_rsa.pub}
if [ ! -f "$PUBF" ]; then
	ok "无 $PUBF（跳过接入面检查）"
else
	PUBH=$(sha256sum < "$PUBF" | cut -d' ' -f1)
	DEVH=$("${SSH[@]}" "sha256sum /home/$DEV_USER/.ssh/authorized_keys 2>/dev/null | cut -d' ' -f1")
	if [ "$DEVH" = "$PUBH" ]; then ok "$DEV_USER authorized_keys == 主机公钥（ssh elden 可用）"
	elif [ "$MODE" = check ]; then no "$DEV_USER 无主机公钥 ⇒ 文档默认入口 ssh elden 会被拒（只有 root@ 可登）"
	else
		"${SSH[@]}" "install -d -m700 -o $DEV_USER -g $DEV_USER /home/$DEV_USER/.ssh" &&
			"${SCP[@]}" "$PUBF" "$TAB:/tmp/elden-pub" &&
			"${SSH[@]}" "install -m600 -o $DEV_USER -g $DEV_USER /tmp/elden-pub /home/$DEV_USER/.ssh/authorized_keys && rm -f /tmp/elden-pub" &&
			fix "已把主机公钥装给 $DEV_USER" || no "装公钥失败"
	fi
	if [ "$("${SSH[@]}" "su -s /bin/sh $DEV_USER -c 'sudo -n true' >/dev/null 2>&1 && echo ok")" = ok ]; then
		ok "$DEV_USER sudo -n 免密可用"
	elif [ "$MODE" = check ]; then no "$DEV_USER sudo -n 不可用（桌面/维护脚本全靠它，会伴提密码卡住）"
	else
		"${SSH[@]}" "printf '%s\n' '$DEV_USER ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/010-$DEV_USER && chmod 440 /etc/sudoers.d/010-$DEV_USER && visudo -c >/dev/null && usermod -aG sudo $DEV_USER" &&
			fix "已加 sudo 免密 + sudo 组" || no "加 sudoers 失败"
	fi
fi

echo "== 4) 会话包装脚本 =="
if [ "$("${SSH[@]}" 'sha256sum /usr/local/sbin/elden-session-user 2>/dev/null | cut -d" " -f1')" = "$(sha256sum "$SESS_USER" | cut -d' ' -f1)" ]; then
	ok "elden-session-user 与仓内一致"
elif [ "$MODE" = check ]; then no "elden-session-user 缺/与仓内不一致"
else
	"${SCP[@]}" "$SESS_USER" "$TAB:/tmp/euser" &&
		"${SSH[@]}" 'sh -n /tmp/euser && install -m755 /tmp/euser /usr/local/sbin/elden-session-user' &&
		fix "已装 elden-session-user" || no "装 elden-session-user 失败"
fi

echo "== 4b) 时间同步脚本（RTC 写不了 ⇒ 每次冷起都要补时钟）=="
TSYNC=$ROOT/distro/packaging/elden-userland/files/usr/local/sbin/time-sync.sh
if [ -f "$TSYNC" ]; then
	if [ "$("${SSH[@]}" 'sha256sum /usr/local/sbin/time-sync.sh 2>/dev/null | cut -d" " -f1')" = "$(sha256sum "$TSYNC" | cut -d' ' -f1)" ]; then
		ok "time-sync.sh 与仓内一致"
	elif [ "$MODE" = check ]; then no "time-sync.sh 缺/与仓内不一致（冷起时钟不会补）"
	else
		"${SCP[@]}" "$TSYNC" "$TAB:/tmp/tsync" &&
			"${SSH[@]}" 'sh -n /tmp/tsync && install -m755 /tmp/tsync /usr/local/sbin/time-sync.sh' &&
			fix "已装 time-sync.sh" || no "装 time-sync.sh 失败"
	fi
fi

echo "== 5) greetd appliance 配置 =="
CFG=$(cat <<EOF
# /etc/greetd/config.toml — auto-login $DEV_USER, appliance mode.
# GENERATED by phosh/scripts/deploy-desktop-shell.sh — 覆盖 Debian 包默认的 agreety greeter。
[terminal]
vt = 7

[initial_session]
command = "/usr/local/sbin/elden-session-user"
user = "$DEV_USER"

[default_session]
command = "/usr/local/sbin/elden-session-user"
user = "$DEV_USER"
EOF
)
if [ "$("${SSH[@]}" 'grep -c "elden-session-user" /etc/greetd/config.toml 2>/dev/null')" -ge 2 ] 2>/dev/null; then
	ok "config.toml 已是 appliance 模式"
elif [ "$MODE" = check ]; then no "config.toml 不是 appliance 模式（会停在 agreety 文本 greeter）"
else
	printf '%s\n' "$CFG" | "${SSH[@]}" 'cat > /etc/greetd/config.toml' && fix "已写 config.toml" || no "写 config.toml 失败"
fi
# 覆盖 Debian greetd-phrog 的 drop-in（图形 greeter → phrog，本机要 phosh）
if "${SSH[@]}" 'test -f /etc/systemd/system/greetd.service.d/zz-elden.conf'; then ok "greetd drop-in 在"
elif [ "$MODE" = check ]; then no "缺 greetd drop-in（若装了 greetd-phrog 会只出登录界面）"
else
	"${SSH[@]}" 'mkdir -p /etc/systemd/system/greetd.service.d && printf "%s\n" "# GENERATED by phosh/scripts/deploy-desktop-shell.sh" "[Service]" "ExecStart=" "ExecStart=/usr/sbin/greetd --config /etc/greetd/config.toml" > /etc/systemd/system/greetd.service.d/zz-elden.conf' &&
		fix "已写 greetd drop-in" || no "写 drop-in 失败"
fi

echo "== 6) 软件合成开关（Mesa 不认 Adreno 830 时）=="
if "${SSH[@]}" 'test -e /etc/elden-soft-render'; then ok "/etc/elden-soft-render 在（pixman 软合成）"
elif "${SSH[@]}" 'journalctl -b -t phoc --no-pager 2>/dev/null | grep -q fd_pipe_new2'; then
	if [ "$MODE" = check ]; then no "phoc 起不来（fd_pipe_new2）但缺 /etc/elden-soft-render"
	else "${SSH[@]}" 'touch /etc/elden-soft-render' && fix "已 touch /etc/elden-soft-render" || no "touch 失败"; fi
else
	ok "无 fd_pipe_new2 证据（保持 GL 路径；若桌面仍黑屏再手动 touch 该开关）"
fi

echo "== 7) 网络前置（usb0 默认路由 + DNS）=="
# 设备侧 usb0 只有 192.168.7.1/24 静态地址、**不发也不设默认网关**（stage.sh 的 udhcpd 只发地址）。
# 主机侧配好 NAT（`iptables -t nat -A POSTROUTING -s 192.168.7.0/24 -j MASQUERADE`）后，
# 设备要自己把默认路由指向宿主 192.168.7.3，否则 apt/curl 全 `Network is unreachable`。
# 2026-11-19 实测两次踩坑：① 一次性 oneshot 在「宿主地址还没配好」时跑空就再也不补
#   （重启后 20 s 判据太短）；② 主机侧 `ip addr add` 会随 gadget 重建而消失 ⇒ 改成**常驻
#   自愈循环**（Type=simple，每 15 s 检查缺默认路由就补，宿主可达才补）。
ROUTE_UNIT=/etc/systemd/system/usb0-host-route.service
if [ "$MODE" = check ]; then
	"${SSH[@]}" "test -f $ROUTE_UNIT" && ok "usb0-host-route.service 已装" || no "缺 usb0-host-route.service（重启后默认路由会丢）"
else
	"${SSH[@]}" 'cat > /usr/local/sbin/usb0-host-route.sh <<"EOS"
#!/bin/sh
# usb0-host-route.sh — USB-NCM 设备侧「默认路由到宿主」的自愈循环（幂等、常驻）。
# 只在宿主 192.168.7.3 真可达时才加，避免把一台脱网设备搞得更脱网。
set -u
HOST=${HOST:-192.168.7.3}
DEV=${DEV:-usb0}
INTERVAL=${INTERVAL:-15}
while :; do
	if ! ip route show default 2>/dev/null | grep -q .; then
		if ip -4 addr show "$DEV" 2>/dev/null | grep -q "inet " && ping -c1 -W1 "$HOST" >/dev/null 2>&1; then
			ip route replace default via "$HOST" dev "$DEV" && echo "[usb0-route] default via $HOST dev $DEV"
			# 网络一来就补时钟（RTC 写不了 ⇒ 每次冷起系统时间都是镜像构建日，
			# 起来时若还没有默认路由，开机那次 time-sync 早已放弃；这里补跑一次）。
			if [ -x /usr/local/sbin/time-sync.sh ]; then
				setsid /usr/local/sbin/time-sync.sh >/dev/null 2>&1 &
			fi
		fi
	fi
	sleep "$INTERVAL"
done
EOS
chmod 755 /usr/local/sbin/usb0-host-route.sh
cat > /etc/systemd/system/usb0-host-route.service <<"EOS"
[Unit]
Description=USB-NCM host default route (192.168.7.3), self-healing
After=network.target
Wants=network.target

[Service]
Type=simple
ExecStart=/usr/local/sbin/usb0-host-route.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOS
systemctl daemon-reload
systemctl enable usb0-host-route.service >/dev/null 2>&1
systemctl restart usb0-host-route.service' && fix "已装/重启 usb0-host-route.service（自愈循环）" || no "装 usb0-host-route 失败"
fi
if "${SSH[@]}" 'ip route show default 2>/dev/null | grep -q .'; then
	ok "当前默认路由：$("${SSH[@]}" 'ip route show default | head -1')"
else
	no "当前无默认路由（宿主不可达？journalctl -u usb0-host-route）"
fi
# DNS：minbase 根只有 systemd-resolved stub，没有上游 ⇒ 解析全空（getent 返回空）。
if "${SSH[@]}" 'test -f /etc/systemd/resolved.conf.d/99-usb-dns.conf'; then ok "resolved 上游 DNS 已配"
elif [ "$MODE" = check ]; then no "缺 resolv 上游 DNS（resolvectl query 会失败）"
else
	"${SSH[@]}" 'mkdir -p /etc/systemd/resolved.conf.d && printf "[Resolve]\nDNS=223.5.5.5 202.38.64.18\nFallbackDNS=1.1.1.1\n" > /etc/systemd/resolved.conf.d/99-usb-dns.conf && systemctl restart systemd-resolved' \
		&& fix "已写 resolved DNS 上游" || no "写 DNS 配置失败"
fi

echo "== 8) GPU devfreq 固化（T19 首绘卡顿）=="
# daily-baseline.sh §5 只在跑的那一刻写 sysfs（重启即回默认 160 MHz / 50 ms）⇒
# 桌面每次冷起都先吃一段爬频延迟。这里固化成开机 oneshot。
GPU_UNIT=/etc/systemd/system/gpu-devfreq-tune.service
GPU_SCRIPT=/usr/local/sbin/gpu-devfreq-tune.sh
# 2026-11-20 实测坑（本脚本旧版）：只 `test -f $GPU_UNIT` 就报 ok ⇒ 出现「unit 在、
# 脚本被删掉、运行值仍是默认 160 MHz / 50 ms」的三处不一致，门照样绿。
# 现在四件一起验：脚本在 + unit enabled + min_freq>=525MHz + polling==10。
GPU_OK=$("${SSH[@]}" 's=0; [ -f /usr/local/sbin/gpu-devfreq-tune.sh ] || s=$((s+1)); systemctl is-enabled gpu-devfreq-tune.service >/dev/null 2>&1 || s=$((s+1)); m=$(cat /sys/class/devfreq/3d00000.gpu/min_freq 2>/dev/null || echo 0); p=$(cat /sys/class/devfreq/3d00000.gpu/polling_interval 2>/dev/null || echo 0); [ "${m:-0}" -ge 525000000 ] 2>/dev/null || s=$((s+1)); [ "${p:-0}" = 10 ] || s=$((s+1)); echo $s')
if [ "${GPU_OK:-9}" = 0 ]; then
	ok "gpu-devfreq-tune 已生效（脚本+unit+min_freq>=525MHz+polling=10）"
elif [ "$MODE" = check ]; then
	no "gpu-devfreq-tune 未真正生效（$GPU_OK/4 项不满足：脚本缺 / unit 未 enabled / min_freq<525MHz / polling!=10）"
else
	"${SSH[@]}" 'cat > /usr/local/sbin/gpu-devfreq-tune.sh <<"EOS"
#!/bin/sh
# gpu-devfreq-tune.sh — T19：把 msm GPU devfreq 调到「负载上升能被快速发现」。
# min_freq 525 MHz（默认 160 MHz）消灭首绘卡顿；polling_interval 10 ms（默认 50 ms）。
# 代价 = 空闲略耗电；要「完全不卡」可把 min_freq 抬到 1100000000（见 daily-baseline.sh §5）。
set -u
G=/sys/class/devfreq/3d00000.gpu
[ -d "$G" ] || { echo "[gpu-tune] $G missing" >&2; exit 0; }
echo 10 > "$G/polling_interval" 2>/dev/null || true
cur=$(cat "$G/min_freq" 2>/dev/null || echo 0)
[ "${cur:-0}" -ge 525000000 ] 2>/dev/null || echo 525000000 > "$G/min_freq" 2>/dev/null || true
EOS
chmod 755 /usr/local/sbin/gpu-devfreq-tune.sh
cat > /etc/systemd/system/gpu-devfreq-tune.service <<"EOS"
[Unit]
Description=Tune msm GPU devfreq (T19 first-paint jank)
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/gpu-devfreq-tune.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOS
systemctl daemon-reload; systemctl enable gpu-devfreq-tune.service >/dev/null 2>&1; systemctl restart gpu-devfreq-tune.service; systemctl is-active gpu-devfreq-tune.service; cat /sys/class/devfreq/3d00000.gpu/min_freq' \
		| tail -2 | paste -sd' ' - | { read -r act mn
		if [ "$act" = active ] && [ "${mn:-0}" -ge 525000000 ] 2>/dev/null; then
			fix "已装+启用 gpu-devfreq-tune.service（min_freq=$mn）"
		else
			no "装 gpu-devfreq-tune 后仍不达标（active=$act min_freq=$mn）"
		fi; }
fi

echo "== 8b) 启动队列不卡（#691：卡住的 job 会让桌面永远起不来，屏上停在开机服务日志）=="
# 2026-11-19 实测两次：重装后的最小根里，启动队列被两个「我们用不上的包」卡住时，
#   `systemctl is-system-running` = starting，graphical.target 永远 inactive，
#   greetd 卡在 `Job: … start waiting`，而屏幕就是 tty0 上那屏 systemd 输出。
#   ① droid-juicer.service（Debian-on-phone 的 Android 固件抽取：扫分区/解 super，会卡很久）
#   ② plymouth-quit-wait.service（plymouthd 退不掉 ⇒ boot 永不完结；我们没有 splash 需求）
# 判据 = 两个都 masked + graphical.target active；真跑模式直接 mask。
STUCK_UNITS='droid-juicer.service plymouth-start.service plymouth-quit.service plymouth-quit-wait.service plymouth-switch-root.service'
BAD=$("${SSH[@]}" 'n=0; for u in '$STUCK_UNITS'; do [ "$(systemctl is-enabled $u 2>/dev/null)" = masked ] || n=$((n+1)); done; echo $n')
if [ "${BAD:-9}" = 0 ]; then ok "启动队列阻塞件已全部 mask（$STUCK_UNITS）"
elif [ "$MODE" = check ]; then no "启动队列仍有 $BAD 个未 mask 的阻塞件 ⇒ graphical.target 可能永远 waiting（#691）"
else
	"${SSH[@]}" 'for u in '$STUCK_UNITS'; do systemctl disable --now $u >/dev/null 2>&1; systemctl mask $u >/dev/null 2>&1; done' &&
		fix "已 disable+mask droid-juicer / plymouth*（队列解锁，greetd 才能起）" || no "mask 阻塞件失败"
fi
if [ "$("${SSH[@]}" 'systemctl is-active graphical.target')" = active ]; then ok "graphical.target active（启动队列已走完）"
else no "graphical.target 未激活（queue 有 job 在跑/等；先看 systemctl list-jobs）"; fi

echo "== 9) 会话现态 =="

if [ "$MODE" = check ]; then
	"${SSH[@]}" 'systemctl is-active greetd; ps -eo comm 2>/dev/null | grep -cE "^(phoc|phosh|phosh-osk-st(ub|evi))$"' | paste -sd' ' - | {
		read -r act n
		[ "$act" = active ] && ok "greetd active" || no "greetd=$act"
		[ "${n:-0}" -ge 3 ] && ok "phoc/phosh/osk 三进程在（$n）" || no "会话进程数=$n（<3）"
	}
	# 2026-11-30：补截图判据（矛盾 1：本文件判据表/手册声称 --check 有 grim 字节门，实际没有）。
	# 只 warn 不 no：grab 失败可能只是屏已熄，不代表桌面坏；--check 的红色判据集不变。
	# 字节门只是「非黑底」的代理量（黑底转圈 ~33 KB 与正常 60–97 KB 有重叠区）⇒ 顶栏仍需人看。
	if timeout -k 5 120 "$ROOT/device/scripts/device-ctl" grab /tmp/desk-check.png >/dev/null 2>&1; then
		sz=$(wc -c </tmp/desk-check.png 2>/dev/null || echo 0)
		[ "${sz:-0}" -gt 20000 ] && ok "截图 ${sz}B（/tmp/desk-check.png；字节门只是代理，顶栏仍需人看）" \
			|| warn "截图过小（${sz}B）— 不代表桌面坏，但请人看"
	else
		warn "截图失败（grab 非 0）— 不代表桌面坏，但请人看"
	fi
else
	"${SSH[@]}" 'systemctl reset-failed greetd 2>/dev/null; systemctl enable greetd >/dev/null 2>&1; systemctl restart greetd; sleep 20; systemctl is-active greetd'
	# 2026-11-30：greetd 状态与三进程计数合成**一次往返**（写法同 --check 分支：远端先打 is-active
	# 再打计数，宿主侧 `paste -sd' '` 并成一行再 read）。原来是两条 ssh ⇒ 同一份「会话现态」两次取样的
	# 时间窗还不一致（进程可能在两次之间起落）。
	"${SSH[@]}" 'systemctl is-active greetd; ps -eo comm 2>/dev/null | grep -cE "^(phoc|phosh|phosh-osk-st(ub|evi))$"' | paste -sd' ' - | {
		read -r act n
		[ "$act" = active ] && ok "greetd active" || no "greetd=$act（journalctl -u greetd）"
		[ "${n:-0}" -ge 3 ] && ok "会话进程在（$n）" || no "会话进程数=$n（<3）"
	}
	# 截图通道走 device-ctl grab（内部已含「grim 失败 → ydotool mousemove 唤醒 → 重抓」+ timeout -k
	# + cmd.log）；判据仍是本地字节门 >20 KB，不变。字节门是代理量，非黑底转圈仍需人看。
	if timeout -k 5 120 "$ROOT/device/scripts/device-ctl" grab /tmp/desk-deploy.png; then
		sz=$(wc -c </tmp/desk-deploy.png 2>/dev/null || echo 0)
		[ "${sz:-0}" -gt 20000 ] && ok "截图 ${sz}B（/tmp/desk-deploy.png）" || no "grim 截图失败/过小（${sz}）"
	else
		no "grim 截图失败"
	fi
fi

echo "== 10) 音频（tplg + UCM2 + 路由；重建根必丢，2026-11-20 实测） =="
# 为什么要在本脚本里（2026-11-20）：重建的 minbase 根里 /lib/firmware/qcom/sm8750/
# 没有自编 tplg、UCM2 下标也没装 ⇒ 卡片能注删但 PipeWire 只有「虚拟输出」(auto_null)，
# dmesg 出 `MultiMedia1 Playback: no backend DAIs enabled … possibly missing … UCM profile`。
# 判据四件：tplg 在 + UCM 两文件在 + `wpctl` 的 Sink 名含 Speaker（不是虚拟输出）+ amixer 可用。
AUDIO_STATE=$("${SSH[@]}" 'set -e
c=0
[ -f /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin ] || c=$((c+1))
[ -f /usr/share/alsa/ucm2/Qualcomm/sm8750/Lenovo-Y700-Gen4/HiFi.conf ] || c=$((c+1))
[ -f /usr/share/alsa/ucm2/conf.d/sm8750/Lenovo-Y700-Gen4.conf ] || c=$((c+1))
command -v amixer >/dev/null 2>&1 || c=$((c+1))
echo $c')
SINK=$("${SSH[@]}" 'runuser -u '"$DEV_USER"' -- env XDG_RUNTIME_DIR=/run/user/'"$DEV_UID"' wpctl status 2>/dev/null | sed -n "/Sinks:/,/Sources:/p" | grep -vE "Sinks:|Sources:" | head -3 | tr -s " "' 2>/dev/null || true)
if [ "${AUDIO_STATE:-9}" = 0 ] && printf '%s' "$SINK" | grep -qi 'Speaker'; then
	ok "音频就绪（tplg + UCM2 + amixer，Sink=$(printf '%s' "$SINK" | tr -d '\n'))"
elif [ "$MODE" = check ]; then
	no "音频未就绪（缺件数=$AUDIO_STATE，Sink=$(printf '%s' "$SINK" | tr -d '\n')）"
else
	timeout -k 3 60 scp -r "$ROOT/kernel/audio/scripts/audio-ucm" "$TAB:/usr/local/sbin/audio-ucm" >/dev/null 2>&1 || true
	timeout -k 3 60 scp "$ROOT/kernel/audio/scripts/audio-tplg/out/Lenovo-Y700-Gen4-tplg.bin" "$TAB:/lib/firmware/qcom/sm8750/" >/dev/null 2>&1 || true
	timeout -k 3 60 scp "$ROOT/kernel/audio/scripts/audio-alsa-init.sh" "$TAB:/usr/local/sbin/audio-alsa-init.sh" >/dev/null 2>&1 || true
	"${SSH[@]}" 'set -e
chmod +x /usr/local/sbin/audio-ucm/install.sh /usr/local/sbin/audio-alsa-init.sh
sh /usr/local/sbin/audio-ucm/install.sh >/dev/null
command -v amixer >/dev/null 2>&1 || DEBIAN_FRONTEND=noninteractive apt-get install -y alsa-utils >/dev/null 2>&1 || true
sh /usr/local/sbin/audio-alsa-init.sh >/dev/null 2>&1 || true
runuser -u '"$DEV_USER"' -- env XDG_RUNTIME_DIR=/run/user/'"$DEV_UID"' systemctl --user restart wireplumber pipewire >/dev/null 2>&1 || true
sleep 4' 
	SINK=$("${SSH[@]}" 'runuser -u '"$DEV_USER"' -- env XDG_RUNTIME_DIR=/run/user/'"$DEV_UID"' wpctl status 2>/dev/null | sed -n "/Sinks:/,/Sources:/p" | grep -vE "Sinks:|Sources:" | head -3 | tr -s " "' 2>/dev/null || true)
	printf '%s' "$SINK" | grep -qi 'Speaker' \
		&& fix "音频已就绪（Sink=$(printf '%s' "$SINK" | tr -d '\n')）" \
		|| no "装了 tplg/UCM 但 Sink 仍不是 Speaker（$(printf '%s' "$SINK" | tr -d '\n')）"
fi

echo "== 11) 触觉（aw86927 FF 两个马达 + ffrumble 取证工具） =="
# 硬件 = AW86937（驱动为 aw86927 + 上游 haptics-v3 系列），内核注册两枚 input FF 设备。
# 判据：≥ 2 个 aw86927-haptics 的 event 节点 + /usr/local/bin/ffrumble 在（宿主基线工具）。
HAP=$("${SSH[@]}" 'n=0; for e in /sys/class/input/event*; do [ "$(cat $e/device/name 2>/dev/null)" = aw86927-haptics ] && n=$((n+1)); done; echo $n')
HAPTOOL=$("${SSH[@]}" 'test -x /usr/local/bin/ffrumble && echo 1 || echo 0')
if [ "${HAP:-0}" -ge 2 ] && [ "${HAPTOOL:-0}" = 1 ]; then
	ok "触觉就绪（aw86927-haptics ×$HAP + ffrumble）"
elif [ "$MODE" = check ]; then
	no "触觉未就绪（haptics 节点=$HAP，ffrumble=$HAPTOOL）"
else
	[ -x "$ROOT/device/out/ffrumble/ffrumble" ] || bash "$ROOT/gaming/scripts/build-ffrumble.sh" >/dev/null 2>&1 || true
	[ -x "$ROOT/device/out/ffrumble/ffrumble" ] && timeout -k 3 60 scp "$ROOT/device/out/ffrumble/ffrumble" "$TAB:/usr/local/bin/ffrumble" >/dev/null 2>&1 && "${SSH[@]}" 'chmod 755 /usr/local/bin/ffrumble' || true
	HAPTOOL=$("${SSH[@]}" 'test -x /usr/local/bin/ffrumble && echo 1 || echo 0')
	[ "${HAP:-0}" -ge 2 ] && [ "$HAPTOOL" = 1 ] && fix "触觉就绪（aw86927-haptics ×$HAP + ffrumble）" \
		|| no "触觉仍缺（haptics=$HAP ffrumble=$HAPTOOL）"
fi

echo "== 12) T9 资源采样器（重启根必丢：脚本 + timer + /var/lib/elden，2026-11-21 实测） =="
# 为什么在本脚本里：T9 = 「同一设备同一软件跨 suspend 周期」的资源趋势采样（用户 2026-11-13 口径，
# 不追精密电流）。它由 kernel/power/scripts/suspend-resource-sample.sh + 两枚手写单元
# （distro/rootfs/debian/units-extra/elden-resource-sample.{service,timer}）组成，**都不是包**：
# 11-19 重建根后脚本/单元/数据目录三样全无 ⇒ 设备上"没有数据"被读成"还没到下结论的时候"。
# 判据四件：脚本在且与仓内逐字节相同 + timer enabled + timer active + TSV ≥1 行（含表头）。
T9_TSV=/var/lib/elden/suspend-resource.tsv
T9_SHA_LOCAL=$(sha256sum "$ROOT/kernel/power/scripts/suspend-resource-sample.sh" 2>/dev/null | awk '{print $1}')
T9_STATE=$("${SSH[@]}" 'set -e
c=0
[ -x /usr/local/sbin/suspend-resource-sample.sh ] || c=$((c+1))
systemctl is-enabled elden-resource-sample.timer 2>/dev/null | grep -qx enabled || c=$((c+1))
systemctl is-active elden-resource-sample.timer 2>/dev/null | grep -qx active || c=$((c+1))
[ -s /var/lib/elden/suspend-resource.tsv ] || c=$((c+1))
echo $c' 2>/dev/null || echo 9)
T9_SHA_DEV=$("${SSH[@]}" 'sha256sum /usr/local/sbin/suspend-resource-sample.sh 2>/dev/null | awk "{print \$1}"' 2>/dev/null || true)
if [ "${T9_STATE:-9}" = 0 ] && [ -n "$T9_SHA_LOCAL" ] && [ "$T9_SHA_DEV" = "$T9_SHA_LOCAL" ]; then
	ok "T9 采样器就绪（timer active，表 $(ssh -o BatchMode=yes "$TAB" "wc -l < $T9_TSV" 2>/dev/null) 行）"
elif [ "$MODE" = check ]; then
	no "T9 采样器未就绪（缺件数=$T9_STATE，脚本 sha 设备=${T9_SHA_DEV:-无} 仓内=${T9_SHA_LOCAL:-无}）"
else
	timeout -k 3 60 scp "$ROOT/kernel/power/scripts/suspend-resource-sample.sh" "$TAB:/usr/local/sbin/suspend-resource-sample.sh" >/dev/null 2>&1 || true
	timeout -k 3 60 scp "$ROOT/distro/rootfs/debian/units-extra/elden-resource-sample.service" \
		"$ROOT/distro/rootfs/debian/units-extra/elden-resource-sample.timer" "$TAB:/etc/systemd/system/" >/dev/null 2>&1 || true
	"${SSH[@]}" 'set -e
chmod 755 /usr/local/sbin/suspend-resource-sample.sh
mkdir -p /var/lib/elden
systemctl daemon-reload
systemctl enable --now elden-resource-sample.timer >/dev/null 2>&1
# 立刻采一行，让判据当场有数（不等 10 min OnBootSec）
/bin/sh /usr/local/sbin/suspend-resource-sample.sh tick' \
		&& fix "T9 采样器已装（timer enabled+active，已采首行）" || no "T9 采样器安装失败"
	T9_STATE=$("${SSH[@]}" 'c=0
[ -x /usr/local/sbin/suspend-resource-sample.sh ] || c=$((c+1))
systemctl is-enabled elden-resource-sample.timer 2>/dev/null | grep -qx enabled || c=$((c+1))
systemctl is-active elden-resource-sample.timer 2>/dev/null | grep -qx active || c=$((c+1))
[ -s /var/lib/elden/suspend-resource.tsv ] || c=$((c+1))
echo $c')
	T9_SHA_DEV=$("${SSH[@]}" 'sha256sum /usr/local/sbin/suspend-resource-sample.sh 2>/dev/null | awk "{print \$1}"')
	[ "${T9_STATE:-9}" = 0 ] && [ "$T9_SHA_DEV" = "$T9_SHA_LOCAL" ] \
		&& fix "T9 采样器就绪（脚本 sha 与仓内一致，timer active）" \
		|| no "T9 采样器仍缺（缺件数=$T9_STATE）"
fi

echo "== 13) A/B 槽自动 mark-successful（重启体检；不置位 ~7 次重启卡 fastboot #181/#697） =="
# 为什么在本脚本里：SUCCESSFUL 位不置 ⇒ ABL 每次启动扣 tries_remaining，扣到 0 把槽标
# UNBOOTABLE，设备停在 fastboot（#181），11-20 的「重启又回 fastboot」正是这条（#697）。
# 件 = Android/scripts/fix-ab-mark-successful.sh（运行期 `--mark-once`，读回校验、不吞错）
#      + distro/rootfs/debian/units-extra/ab-mark-successful.service（oneshot，Authored 走 /bin/sh 前缀）。
# 判据五件（--check 只读）：脚本在且 sha 与仓内一致 / 单元在 / is-enabled=enabled /
#   上一次 Result≠failed / 当前 active 槽 `qbootctl -n` = marked successful。
# 与 distro 的 qbootctl.service 关系：同语义另一份实现，两者幂等（本单元先只读、已成功零写盘）。
ABC_SHA_LOCAL=$(sha256sum "$ROOT/Android/scripts/fix-ab-mark-successful.sh" 2>/dev/null | awk '{print $1}')
ABC_STATE=$("${SSH[@]}" 'c=0
[ -x /usr/local/sbin/ab-mark-successful ] || c=$((c+1))
[ -f /etc/systemd/system/ab-mark-successful.service ] || c=$((c+1))
[ "$(systemctl is-enabled ab-mark-successful.service 2>/dev/null)" = enabled ] || c=$((c+1))
[ "$(systemctl show -p Result --value ab-mark-successful.service 2>/dev/null)" != failed ] || c=$((c+1))
s=$(qbootctl -a 2>/dev/null | sed -n "s/.*_\([ab]\)[[:space:]]*$/\1/p" | head -1); s=${s:-b}
qbootctl -n "$s" 2>/dev/null | grep -q ": is marked successful" || c=$((c+1))
echo "$c"' 2>/dev/null || echo 9)
ABC_SHA_DEV=$("${SSH[@]}" 'sha256sum /usr/local/sbin/ab-mark-successful 2>/dev/null | awk "{print \$1}"' 2>/dev/null || true)
ABC_SLOT=$("${SSH[@]}" 'qbootctl -a 2>/dev/null | sed -n "s/.*_\([ab]\)[[:space:]]*$/\1/p" | head -1' 2>/dev/null || true)
if [ "${ABC_STATE:-9}" = 0 ] && [ -n "$ABC_SHA_LOCAL" ] && [ "$ABC_SHA_DEV" = "$ABC_SHA_LOCAL" ]; then
	ok "A/B mark-successful 就绪（单元 enabled、active 槽 _${ABC_SLOT:-?} successful、脚本 sha 与仓内一致）"
elif [ "$MODE" = check ]; then
	no "A/B mark-successful 未就绪（缺件数=$ABC_STATE，脚本 sha 设备=${ABC_SHA_DEV:-无} 仓内=${ABC_SHA_LOCAL:-无}，active 槽 _${ABC_SLOT:-?}）"
else
	_abc_rc=0
	put_file "$ROOT/Android/scripts/fix-ab-mark-successful.sh" /usr/local/sbin/ab-mark-successful 755 || { _abc_rc=1; no "§13 put 失败（脚本 sha 未对齐/0 字节；设备旧件未被破坏）"; }
	put_file "$ROOT/distro/rootfs/debian/units-extra/ab-mark-successful.service" /etc/systemd/system/ab-mark-successful.service 644 || { _abc_rc=1; no "§13 put 失败（unit 未落，后续 enable 一步全不做）"; }
	if [ "$_abc_rc" != 0 ]; then
		no "A/B mark-successful 落件失败（put 未通过 ⇒ 不 chmod / 不 daemon-reload / 不 enable）"
	else
	"${SSH[@]}" 'set -e
chmod 755 /usr/local/sbin/ab-mark-successful
systemctl daemon-reload
systemctl enable --now ab-mark-successful.service >/dev/null 2>&1
systemctl start ab-mark-successful.service >/dev/null 2>&1 || true
systemctl is-enabled ab-mark-successful.service
systemctl show -p Result --value ab-mark-successful.service' \
		&& fix "A/B mark-successful 已装（enable --now + 当场跑一次；日志 journalctl -u ab-mark-successful）" \
		|| no "A/B mark-successful 安装失败（journalctl -u ab-mark-successful）"
	fi
	ABC_SHA_DEV=$("${SSH[@]}" 'sha256sum /usr/local/sbin/ab-mark-successful 2>/dev/null | awk "{print \$1}"' 2>/dev/null || true)
	ABC_SLOT=$("${SSH[@]}" 'qbootctl -a 2>/dev/null | sed -n "s/.*_\([ab]\)[[:space:]]*$/\1/p" | head -1' 2>/dev/null || true)
	[ "$ABC_SHA_DEV" = "$ABC_SHA_LOCAL" ] \
		&& fix "A/B mark-successful 就绪（脚本 sha 与仓内一致，active 槽 _${ABC_SLOT:-?}）" \
		|| no "A/B mark-successful 装后仍缺（sha 设备=${ABC_SHA_DEV:-无} 仓内=${ABC_SHA_LOCAL:-无}）"
fi

# ---------------------------------------------------------------------------
# 14) 输入法候选后端（RIME / B 案件）—— PITFALLS #713
# 为什么要有：B 案 rime 件装好后「打字零候选」的**唯一**原因是
#   `mobi.phosh.osk.Completers.Rime user-data` 是空串 ⇒ 我们的 completer 把空值原样塞给
#   `RimeTraits.user_data_dir` ⇒ librime 每次 `deployment_tasks.cc:90 Error creating user data dir:`，
#   schema 从未建成。UI 上没有任何报错，只有 journal 里那一行（冒号后为空 = 空路径指纹）。
# 判据三件（缺一即 MISS）：
#   ① 用户目录存在且属主 = 会话用户（`~/.local` 在重建根后可能是 root，见 #713 连带项）
#   ② gsettings `user-data` = 该目录（dconf 持久化，冷启动存活）
#   ③ 部署产物在（`<user-data>/build/*.prism.bin` 至少一个）——这是「librime 真跑过」的痕迹，
#      只看 gsettings 会把「设了但一次没跑」当成好。
#   ④ **`org.gnome.desktop.a11y.applications screen-keyboard-enabled` = true**
#      （2026-11-24 实测：false 时 osk-stub 的 `set_surface_prop_surface_visible()` 无条件把
#       visible 置 FALSE ⇒ 收到 `zwp_input_method_v2.activate` 也不弹，用户报「键盘唤不起来」的
#       真根因；重建根后该项默认 false，所以必须进日常门）
# 注意：查 gsettings 必须用会话用户 + 会话总线；以 root 无总线查会得到假值（''）。
IME_RIME_USERDIR=""
IME_RIME_TAB=$("${SSH[@]}" 'echo "$(id -un 1001 2>/dev/null):$(id -u 1001 2>/dev/null)"' 2>/dev/null || true)
IME_RIME_U=${IME_RIME_TAB%%:*}; IME_RIME_UID=${IME_RIME_TAB##*:}
if [ -z "$IME_RIME_U" ] || [ -z "$IME_RIME_UID" ]; then
	ime_state=9; ime_dir=""; ime_set=""
else
	ime_dir="/home/$IME_RIME_U/.local/share/rime"
	# 2026-11-30：stevia 0.59 起没有 `Completers.Rime` 这个 schema（只有 `Completers` / `Completers.Pipe`），
	# 原判据① 会把「schema 不存在」当成「user-data 错」⇒ 永久 MISS=1。改为先探 schema：
	# 找不到就跳过 RIME 两项，只判目录/产物/键盘使能（N/A 不是坏）。
	ime_state=$("${SSH[@]}" "c=0; R=0
gsettings list-schemas 2>/dev/null | grep -qx 'mobi.phosh.osk.Completers.Rime' && R=1
[ -d '$ime_dir' ] && [ \"\$(stat -c %U '$ime_dir')\" = '$IME_RIME_U' ] || c=\$((c+1))
if [ \$R = 1 ]; then
  v=\$(su -l $IME_RIME_U -c 'XDG_RUNTIME_DIR=/run/user/$IME_RIME_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$IME_RIME_UID/bus gsettings get mobi.phosh.osk.Completers.Rime user-data' 2>/dev/null | tr -d \"'\")
  [ \"\$v\" = '$ime_dir' ] || c=\$((c+1))
fi
ls '$ime_dir'/build/*.prism.bin >/dev/null 2>&1 || c=\$((c+1))
ske=\$(su -l $IME_RIME_U -c 'XDG_RUNTIME_DIR=/run/user/$IME_RIME_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$IME_RIME_UID/bus gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled' 2>/dev/null | tr -d \"'\")
[ \"\$ske\" = true ] || c=\$((c+1))
echo \$c \$R" 2>/dev/null || echo 9 0)
	ime_set=$("${SSH[@]}" "su -l $IME_RIME_U -c 'XDG_RUNTIME_DIR=/run/user/$IME_RIME_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$IME_RIME_UID/bus gsettings get mobi.phosh.osk.Completers.Rime user-data' 2>/dev/null" 2>/dev/null || true)
fi
echo "== 14) 输入法候选后端（RIME；#713：user-data 空串 ⇒ 候选静默为空）=="
# 2026-11-30：ime_state 现在是「<缺件数> <rime_schema_present 0|1>」
IME_RIME_CNT=${ime_state%% *}
case "${ime_state:-9 0}" in *" 0") IME_RIME_NA=1 ;; *) IME_RIME_NA=0 ;; esac
if [ "$IME_RIME_NA" = 1 ]; then
	# stevia 0.59 起没有 Completers.Rime schema（只有 Completers / Completers.Pipe）⇒ 原判据① N/A。
	# 仍判三件：目录属主 / build 产物 / 键盘使能（#713 的实质）。
	if [ "${IME_RIME_CNT:-9}" = 0 ]; then
		[ "$MODE" = check ] && ok "RIME 后端 N/A（mobi.phosh.osk 无 Completers.Rime；旧名 sm.puri.phosh.osk.Completers.Rime 仍在但 0.59 不读）；目录/产物/键盘使能三件齐"
	elif [ "$MODE" = check ]; then
		no "RIME 相关件缺 ${IME_RIME_CNT} 项（目录属主 / kernel/cache/build/*.prism.bin / screen-keyboard-enabled，见 #713；Completers.Rime 已 N/A）"
	else
		"${SSH[@]}" "install -d -o $IME_RIME_U -g $IME_RIME_U '$ime_dir'
su -l $IME_RIME_U -c 'XDG_RUNTIME_DIR=/run/user/$IME_RIME_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$IME_RIME_UID/bus gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled true'
pkill -x phosh-osk-stevia || true" >/dev/null 2>&1 || true
		fix "RIME 后端已配（目录+属主+键盘使能；Completers.Rime 在 0.59 下 N/A）"
	fi
elif [ "${ime_state:-9}" = 0 ]; then
	ok "RIME 候选后端就绪（$ime_dir 属主正确、gsettings 指它、kernel/cache/build/*.prism.bin 在、screen-keyboard-enabled=true）"
elif [ "$MODE" = check ]; then
	no "RIME 候选后端未就绪（缺件数=${IME_RIME_CNT:-9}，gsettings user-data=${ime_set:-查不到}，应为 ${ime_dir:-?}）"
else
	"${SSH[@]}" "install -d -o $IME_RIME_U -g $IME_RIME_U '$ime_dir'
su -l $IME_RIME_U -c 'XDG_RUNTIME_DIR=/run/user/$IME_RIME_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$IME_RIME_UID/bus gsettings set mobi.phosh.osk.Completers.Rime user-data $ime_dir'
su -l $IME_RIME_U -c 'XDG_RUNTIME_DIR=/run/user/$IME_RIME_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$IME_RIME_UID/bus gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled true'
pkill -x phosh-osk-stevia || true" >/dev/null 2>&1 || true
	fix "RIME 候选后端已配（目录+属主+gsettings；osk-stub 已重启，phosh 按需重拉后 kernel/cache/build/ 会出现）"
fi

# ---------------------------------------------------------------------------
# 15) 「返回」关窗链（lisgd → uinput-back → KEY_BACK → wm close）—— 2026-11-25 实机验通
# 为什么要有：phoc 0.46 **没有**内置「返回」手势，关当前窗口的唯一入口是 gsettings
#   `org.gnome.desktop.wm.keybindings close`，而它的出厂默认值只有 `['<Alt>F4']`
#   （平板上没有 Alt+F4 这枚键 ⇒ 等于「关不掉」）。
#   链 = lisgd（边缘滑动，apt trixie `0.3.7-1+b1`）→ /usr/local/bin/uinput-back
#   （uinput 发 KEY_BACK）→ xkb 把 KEY_BACK 映射成 `XF86Back` → phoc 执行 close。
#   实测指纹：XF86Back **不在** close 里时同一次按键窗口不关；幂等并入后同一次按键 foot 1→0。
#   ⇒ 三件缺任何一件，「滑动返回关窗」都是静默失效（没有任何界面报错），所以进日常门。
# 判据三件（缺一即 MISS）：
#   ① close 绑定**解析后**含 'XF86Back'。判据读 gsettings 输出后用 python3 按 GVariant
#      **列表元素**比对；不做全文 grep：`['<Alt>F4']` 这类默认值/改写串很容易假命中，
#      而 `['<Control>XF86BackX']` 这种「字串里带 XF86Back 但按出来不是它」的也必须算 MISS。
#   ② `command -v lisgd`（手势事件源；运行态归会话管，本脚本只判「在位」）
#   ③ `command -v uinput-back`（真正发 KEY_BACK 的件；源件 = device/out/tools/uinput-back，
#      由 phosh/scripts/tools/uinput-back-build.sh 产出）
command -v python3 >/dev/null 2>&1 || { echo "缺主机 python3（§15 判据要解析 gsettings 输出）" >&2; exit 2; }

# close_has_xf86back — 判据①的纯函数：stdin 吃 `gsettings get … close` 的原始文本，
# 退出码 0=列表里有 XF86Back / 1=没有 / 2=读不懂（读不懂**不算**命中）。
close_has_xf86back() {
	python3 -c '
import ast, sys
raw = sys.stdin.read().strip()
if raw.startswith("@as "):        # gsettings 空数组会打成 `@as []`
    raw = raw[4:].strip()
try:
    val = ast.literal_eval(raw)
except Exception:
    sys.exit(2)
if not isinstance(val, (list, tuple)):
    sys.exit(2)
sys.exit(0 if "XF86Back" in [str(v) for v in val] else 1)
'
}

# xf86back_judge_selftest — 反例自检（对齐本仓「判据必须能被反例打红」的口径）：
# 合成样本、纯内存、临时变量，**不碰设备真值**。必须同时证明：
#   正例 `['<Alt>F4', 'XF86Back']` → 0；
#   反例 出厂默认 `['<Alt>F4']` / 空 `@as []` / 子串 `['<Control>XF86BackX']` → 1（=判据会报 MISS）；
#   垃圾输入 `not-a-list` → 2（读不懂不得当成命中）。
xf86back_judge_selftest() {
	local bad=0 s exp got
	while IFS='|' read -r s exp; do
		got=$(printf '%s' "$s" | close_has_xf86back >/dev/null 2>&1; echo $?)
		if [ "$got" != "$exp" ]; then
			printf '  FAIL 判据反例：样本=%s 期望退出码=%s 实得=%s\n' "$s" "$exp" "$got"
			bad=$((bad + 1))
		fi
	done <<'EOSELF'
['<Alt>F4', 'XF86Back']|0
['<Alt>F4']|1
@as []|1
['<Control>XF86BackX']|1
not-a-list|2
EOSELF
	echo "$bad"
}
JUDGE_BAD=$(xf86back_judge_selftest)
if [ "${JUDGE_BAD:-1}" = 0 ]; then
	ok "§15 判据反例自检通过（1 正例 + 4 反例：默认 ['<Alt>F4'] / 空 / 子串 / 垃圾都必须非 0）"
else
	no "§15 判据反例自检失败（$JUDGE_BAD 个样本判错 ⇒ close_has_xf86back 本身坏了，先修脚本）"
fi

# dev_gsettings — 以**会话用户 + 会话总线**查/写 gsettings（root 无会话总线会得到假值，见 §14）
dev_gsettings() {
	"${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$DEV_UID/bus gsettings $1'" 2>/dev/null || true
}
# WM_CLOSE_SH — 设备侧幂等写回件：已有 'XF86Back' 就**零写盘**，否则把默认值里的 `@as` 前缀
# 与方括号剥掉再追加一枚（不改写用户已有的其它绑定）。设备侧 POSIX sh（整文件写入后 `sh` 跑）。
# 写回口径（幂等）：`gsettings set org.gnome.desktop.wm.keybindings close "[<原有项>, 'XF86Back']"`。
WM_CLOSE_SH=$(cat <<'EOS'
#!/bin/sh
# /tmp/elden-wm-close-back.sh — 幂等：把 XF86Back 并入 org.gnome.desktop.wm.keybindings close。
set -eu
KEY=org.gnome.desktop.wm.keybindings
cur=$(gsettings get "$KEY" close)
case "$cur" in
	*"'XF86Back'") echo "already=1 $cur"; exit 0 ;;
esac
inner=$(printf '%s' "$cur" | sed -e 's/^@as //' -e 's/^\[//' -e 's/\]$//')
if [ -z "$inner" ]; then new="['XF86Back']"; else new="[$inner, 'XF86Back']"; fi
gsettings set "$KEY" close "$new"
echo "already=0 $new"
EOS
)
echo "== 15) 「返回」关窗链（§15：wm close 含 XF86Back + lisgd + uinput-back）=="

# ① close 绑定
CLOSE_RAW=$(dev_gsettings 'get org.gnome.desktop.wm.keybindings close')
printf '%s' "$CLOSE_RAW" | close_has_xf86back >/dev/null 2>&1; close_ok=$?
if [ "$close_ok" = 0 ]; then
	ok "wm close 解析后含 XF86Back（现 $CLOSE_RAW）"
elif [ "$MODE" = check ]; then
	no "wm close 解析后不含 XF86Back（现 ${CLOSE_RAW:-查不到}，close_ok=$close_ok）⇒ 返回键关不了窗"
else
	printf '%s\n' "$WM_CLOSE_SH" | "${SSH[@]}" 'cat > /tmp/elden-wm-close-back.sh' &&
		"${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$DEV_UID/bus sh /tmp/elden-wm-close-back.sh'" >/tmp/elden-wm-close-back.log 2>&1 || true
	CLOSE_RAW=$(dev_gsettings 'get org.gnome.desktop.wm.keybindings close')
	printf '%s' "$CLOSE_RAW" | close_has_xf86back >/dev/null 2>&1; close_ok=$?
	if [ "$close_ok" = 0 ]; then
		fix "已把 XF86Back 并入 wm close（现 $CLOSE_RAW；$(tail -1 /tmp/elden-wm-close-back.log 2>/dev/null)）"
	else
		no "并入 XF86Back 后仍不达标（现 ${CLOSE_RAW:-查不到}；主机 /tmp/elden-wm-close-back.log）"
	fi
fi

# ② lisgd（apt；trixie = 0.3.7-1+b1）
LISGD_BIN=$("${SSH[@]}" 'command -v lisgd 2>/dev/null' 2>/dev/null || true)
if [ -n "$LISGD_BIN" ]; then
	ok "lisgd 在位（$LISGD_BIN）"
elif [ "$MODE" = check ]; then
	no "缺 lisgd（滑动返回的事件源；apt 包 lisgd，trixie 0.3.7-1+b1）"
else
	"${SSH[@]}" 'DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends lisgd >/tmp/apt-lisgd.log 2>&1' || true
	LISGD_BIN=$("${SSH[@]}" 'command -v lisgd 2>/dev/null' 2>/dev/null || true)
	[ -n "$LISGD_BIN" ] && fix "已装 lisgd（$LISGD_BIN）" || no "装 lisgd 失败（设备 /tmp/apt-lisgd.log）"
fi

# ③ uinput-back（仓内自编件，不是包）
UIBC=$ROOT/device/out/tools/uinput-back
UIB_BIN=$("${SSH[@]}" 'command -v uinput-back 2>/dev/null' 2>/dev/null || true)
if [ -n "$UIB_BIN" ]; then
	ok "uinput-back 在位（$UIB_BIN）"
elif [ "$MODE" = check ]; then
	no "缺 uinput-back（发 KEY_BACK 的那一半；应由本脚本从 device/out/tools/uinput-back 装）"
elif [ ! -f "$UIBC" ]; then
	no "缺源件 $UIBC ⇒ 先跑 phosh/scripts/tools/uinput-back-build.sh 再重跑本脚本（拒绝装占位件）"
else
	"${SCP[@]}" "$UIBC" "$TAB:/usr/local/bin/uinput-back" &&
		"${SSH[@]}" 'chmod 755 /usr/local/bin/uinput-back && command -v uinput-back >/dev/null 2>&1' &&
		fix "已装 /usr/local/bin/uinput-back（源 $UIBC）" || no "装 uinput-back 失败"
fi

# ---------------------------------------------------------------------------
# 16) 「键盘设置」GUI（D18：震动时长/幅度 + 词库引擎切换）—— 2026-11-25 实机验通
# 为什么要有：这两项以前只存在于 README/会话里（改 /etc/environment 手写、gsettings 手敲），
#   用户侧没有入口；而 /etc/environment 是 root 文件，桌面用户改不了 ⇒ 面板 + 幂等 apply 分离。
# 三件判据（缺一即 MISS）：
#   ① 四个文件在位（app / apply / .desktop / conf），且 app 的 sha 与仓内一致（防半装）
#   ② `elden-keyboard-apply --check` rc=0（conf 可解析、能算出要写的键值）
#   ③ 应用 import 得动 GTK4 + Adw（缺 gir1.2-gtk-4.0 / gir1.2-adw-1 时界面起不来，且报错只在 stderr）
#   ⚠ 2026-12-01：本节的 .desktop（D18 v0）已 `NoDisplay=true`（网格入口让给 §23 的 v1：两代同 Name=键盘设置），
#   **件仍必须在位**（判据①不看可见性），可见性由 §23 ⑤ 断言。
KS_DIR=$ROOT/distro/packaging/elden-userland/files
KS_APP_SHA=$(sha256sum "$KS_DIR/usr/local/bin/elden-keyboard-settings" 2>/dev/null | awk '{print $1}')
_ks_bad=$("${SSH[@]}" 'for f in /usr/local/bin/elden-keyboard-settings /usr/local/sbin/elden-keyboard-apply /usr/share/applications/elden-keyboard-settings.desktop /etc/elden-keyboard.conf; do [ -e "$f" ] || echo "MISS $f"; done; command -v python3 >/dev/null || echo "MISS python3"' 2>/dev/null || true)
_ks_sha=$("${SSH[@]}" 'sha256sum /usr/local/bin/elden-keyboard-settings 2>/dev/null | awk "{print \$1}"' 2>/dev/null || true)
_ks_apply=$("${SSH[@]}" 'sh /usr/local/sbin/elden-keyboard-apply --check >/dev/null 2>&1; echo $?' 2>/dev/null || echo 1)
_ks_gi=$("${SSH[@]}" 'python3 -c "import gi;gi.require_version(\"Gtk\",\"4.0\");gi.require_version(\"Adw\",\"1\")" >/dev/null 2>&1; echo $?' 2>/dev/null || echo 1)
if [ -z "$_ks_bad" ] && [ "$_ks_sha" = "$KS_APP_SHA" ] && [ "$_ks_apply" = 0 ] && [ "$_ks_gi" = 0 ]; then
	ok "键盘设置就绪（四件在位 + app sha 一致 + apply --check rc=0 + GTK4/Adw 可导入）"
elif [ "$MODE" = check ]; then
	[ -n "$_ks_bad" ] && no "键盘设置缺件：$_ks_bad"
	[ "$_ks_sha" != "$KS_APP_SHA" ] && no "键盘设置 app 与仓内不一致（设备 ${_ks_sha:-空} / 仓内 ${KS_APP_SHA:-空}）⇒ 重跑本脚本"
	[ "$_ks_apply" != 0 ] && no "elden-keyboard-apply --check 失败（conf 语法或权限）"
	[ "$_ks_gi" != 0 ] && no "缺 GTK4/Adw 的 gir（apt install gir1.2-gtk-4.0 gir1.2-adw-1 python3-gi-cairo）"
else
	"${SSH[@]}" 'DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends gir1.2-gtk-4.0 gir1.2-adw-1 python3-gi-cairo >/tmp/apt-gtk4.log 2>&1' || true
	_ks_rc=0
	put_file "$KS_DIR/usr/local/bin/elden-keyboard-settings" /usr/local/bin/elden-keyboard-settings 755 || { _ks_rc=1; no "§16 app put 失败（sha 未对齐/0 字节；旧件未被破坏）"; }
	put_file "$KS_DIR/usr/local/sbin/elden-keyboard-apply" /usr/local/sbin/elden-keyboard-apply 755 || { _ks_rc=1; no "§16 apply put 失败"; }
	put_file "$KS_DIR/usr/share/applications/elden-keyboard-settings.desktop" /usr/share/applications/elden-keyboard-settings.desktop 644 || { _ks_rc=1; no "§16 .desktop put 失败"; }
	put_file "$KS_DIR/etc/elden-keyboard.conf" /etc/elden-keyboard.conf 644 || { _ks_rc=1; no "§16 conf put 失败"; }
	if [ "$_ks_rc" = 0 ]; then
		fix "已装键盘设置四件（app/apply/.desktop/conf；均经 put 两侧 sha256 对齐 + 原子 mv）"
	else
		no "装键盘设置失败（四件中至少一件 put 未通过，已落件的旧内容不受影响）"
	fi
fi


# ---------------------------------------------------------------------------
# 17) 充电链（ICL self-heal）—— 2026-11-26 实机定因（PITFALLS #734）
# 为什么要有：ADSP 对 SDP 默认 `input_current_limit = 100000`（100 mA），而系统负载 ≈0.8 A
#   ⇒ 「插着线净放电 −770 mA」。仓里早有 `charge-watch.sh`（轮询顶回 `current_max`）与
#   `charge-icl-fix.sh`（udev 事件一次性顶回），但并根到 Debian+systemd 后**没有任何 unit /
#   udev 规则接它们**（脚本在、接线丢）⇒ 默认状态就是净放电。本节点把接线补齐并加判据。
# 三件判据（缺一即 MISS）：
#   ① 两脚本在位且与仓内**逐字节相同**（防「半装旧版」：旧版没有洼地保护）
#   ② `charge-watch.service` = enabled + active（脚本存在 ≠ 服务在跑）
#   ③ online 时 `input_current_limit == current_max`（或已按洼地保护降到 floor 且日志有记录）
CW_DEV=/usr/local/sbin/charge-watch.sh
CICL_DEV=/usr/local/sbin/charge-icl-fix.sh
CWRULE=/etc/udev/rules.d/90-elden-charge.rules
CW_SHA=$(sha256sum "$ROOT/kernel/power/scripts/charge-watch.sh" | awk '{print $1}')
CICL_SHA=$(sha256sum "$ROOT/distro/rootfs/debian/usr-local-sbin/charge-icl-fix.sh" | awk '{print $1}')
echo "== 17) 充电链（#734：charge-watch + udev 事件路，缺一即净放电）=="
_cw_sha=$("${SSH[@]}" "sha256sum $CW_DEV 2>/dev/null | awk '{print \$1}'" 2>/dev/null || true)
_cicl_sha=$("${SSH[@]}" "sha256sum $CICL_DEV 2>/dev/null | awk '{print \$1}'" 2>/dev/null || true)
_cw_en=$("${SSH[@]}" 'systemctl is-enabled charge-watch.service 2>/dev/null' 2>/dev/null || true)
_cw_ac=$("${SSH[@]}" 'systemctl is-active charge-watch.service 2>/dev/null' 2>/dev/null || true)
_rule=$("${SSH[@]}" "[ -f $CWRULE ] && echo yes || echo no" 2>/dev/null || true)
_icl=$("${SSH[@]}" 'echo "$(cat /sys/class/power_supply/qcom-battmgr-usb/input_current_limit 2>/dev/null) $(cat /sys/class/power_supply/qcom-battmgr-usb/current_max 2>/dev/null) $(cat /sys/class/power_supply/qcom-battmgr-usb/online 2>/dev/null)"' 2>/dev/null || true)
set -- $_icl; ICL_NOW=${1:-}; ICL_MAX=${2:-}; USB_ONLINE=${3:-}
if [ "$MODE" = check ]; then
	[ "$_cw_sha" = "$CW_SHA" ] && ok "charge-watch.sh 与仓内一致（${CW_SHA%${CW_SHA#???????}}…）" || no "charge-watch.sh 与仓内不一致（设备 ${_cw_sha:-缺} / 仓内 $CW_SHA）⇒ 顶不回 ICL 或没有洼地保护"
	[ "$_cicl_sha" = "$CICL_SHA" ] && ok "charge-icl-fix.sh 与仓内一致" || no "charge-icl-fix.sh 缺或与仓内不一致（udev 事件路）"
	[ "$_rule" = yes ] && ok "$CWRULE 在位" || no "缺 udev 规则 $CWRULE（插拔后 1 s 内不会顶回）"
	if [ "$_cw_en" = enabled ] && [ "$_cw_ac" = active ]; then ok "charge-watch.service enabled+active"
	else no "charge-watch.service 状态 = ${_cw_en:-?}/${_cw_ac:-?}（脚本在但没人跑 = 就是 #734 的现场）"; fi
	if [ "$USB_ONLINE" = 1 ]; then
		if [ -n "$ICL_NOW" ] && [ -n "$ICL_MAX" ] && [ "$ICL_NOW" -ge 500000 ]; then
			ok "ICL=$ICL_NOW（max=$ICL_MAX）⇒ 插着线应净充电（>500 mA 档；100 mA 档必净放电）"
		else no "online 但 ICL=${ICL_NOW:-?} < 500000 ⇒ 净放电（见 kernel/usb/archive/20261219-reports-old/usb-charging-dualport-20261126.md）"; fi
	else ok "USB 未接（online=$USB_ONLINE），不判 ICL"; fi
else
	need_restart=0
	if [ "$_cw_sha" != "$CW_SHA" ]; then
		"${SCP[@]}" "$ROOT/kernel/power/scripts/charge-watch.sh" "$TAB:$CW_DEV" && \
			"${SSH[@]}" "chmod 755 $CW_DEV" && { fix "已更新 charge-watch.sh"; need_restart=1; } || no "更新 charge-watch.sh 失败"
	fi
	if [ "$_cicl_sha" != "$CICL_SHA" ]; then
		"${SCP[@]}" "$ROOT/distro/rootfs/debian/usr-local-sbin/charge-icl-fix.sh" "$TAB:$CICL_DEV" && \
			"${SSH[@]}" "chmod 755 $CICL_DEV" && fix "已更新 charge-icl-fix.sh" || no "更新 charge-icl-fix.sh 失败"
	fi
	if [ "$_rule" != yes ]; then
		"${SSH[@]}" 'mkdir -p /etc/udev/rules.d' &&
			"${SCP[@]}" "$ROOT/distro/rootfs/debian/udev/90-elden-charge.rules" "$TAB:$CWRULE" &&
			"${SSH[@]}" 'udevadm control --reload-rules >/dev/null 2>&1 || true' &&
			fix "已装 udev 规则 $CWRULE（源 distro/rootfs/debian/udev/）并 reload" || no "装 udev 规则失败"
	fi
	"${SSH[@]}" 'install -m 644 /dev/stdin /etc/systemd/system/charge-watch.service' <"$ROOT/distro/packaging/elden-userland/out/units/systemd/charge-watch.service" &&
		"${SSH[@]}" 'systemctl daemon-reload; systemctl enable charge-watch.service >/dev/null 2>&1; systemctl restart charge-watch.service' &&
		fix "charge-watch.service 已装/启用/重启（含洼地保护版）" || no "装/启用 charge-watch.service 失败"
	[ "$need_restart" = 0 ] || fix "（脚本已更新，服务已随上面 restart 生效）"
	sleep 3
	_icl=$("${SSH[@]}" 'echo "$(cat /sys/class/power_supply/qcom-battmgr-usb/input_current_limit 2>/dev/null) $(cat /sys/class/power_supply/qcom-battmgr-usb/current_max 2>/dev/null) $(cat /sys/class/power_supply/qcom-battmgr-usb/online 2>/dev/null)"' 2>/dev/null || true)
	set -- $_icl; ICL_NOW=${1:-}; ICL_MAX=${2:-}; USB_ONLINE=${3:-}
	if [ "$USB_ONLINE" = 1 ] && [ -n "$ICL_NOW" ] && [ "$ICL_NOW" -ge 500000 ]; then
		ok "ICL 已顶到 $ICL_NOW（max=$ICL_MAX）"
	else
		[ "$USB_ONLINE" = 1 ] && no "online 但 ICL 仍 ${ICL_NOW:-?}（查 /run/charge-watch.log）" || ok "USB 未接（online=$USB_ONLINE），不判 ICL"
	fi
fi

# ---------------------------------------------------------------------------
# 18) 面板唤醒通道（elden-wake.path / .service）—— 2026-11-27 立
# 为什么要有（kernel/display/archive/20261219-reports-old/panel-wake-service-20261126.md §4 的待办）：熄屏时 dpms=On / bl_power=0 /
#   status=connected 全是「亮」的假象（PITFALLS #735），唯一判据是合成器能不能出帧；
#   `ssh elden 'elden-wake'`（或 touch /run/elden-wake.trigger）是那条 SSH 唤醒通道的服务端。
#   2026-11-26 它是**手工 additive 装到设备**的：仓内唯一源件是 kernel/power/scripts/wake-screen.sh，
#   两个 unit **从未进仓** ⇒ 重建根后通道静默消失，而 deploy 门一路 ok。
# 本节把两个 unit 的逐字节内容收进本脚本（口径同 §15 的 WM_CLOSE_SH：仓内即 SSOT，
#   `grep -rn elden-wake distro/packaging/` 为空 = packaging 里根本没有它），判据才能拿 sha 直接比。
# 四件判据（缺一即 MISS）：
#   ① 两个 unit 在设备上且 sha 与本脚本 heredoc 渲染出的**逐字节相同**（防半装/手改）
#   ② `systemctl is-enabled elden-wake.path` = enabled（重开机能自动回来）
#   ③ `systemctl is-active elden-wake.path` = active——path unit 的 active 语义 = 「正在监控
#      PathExists」；服务本体 elden-wake.service 是 Type=oneshot ⇒ 平时 static/inactive 是**正确**
#      状态，不判它 active（判了就会永远假红）
#   ④ /usr/local/bin/elden-wake 在位、可执行，且 sha == 仓内 kernel/power/scripts/wake-screen.sh（源件唯一）
EW_PATH_UNIT=/etc/systemd/system/elden-wake.path
EW_SVC_UNIT=/etc/systemd/system/elden-wake.service
EW_BIN=/usr/local/bin/elden-wake
EW_SRC=$ROOT/kernel/power/scripts/wake-screen.sh
EW_BIN_SHA=$(sha256sum "$EW_SRC" 2>/dev/null | cut -d' ' -f1)
EW_TMP=$(mktemp -d)
trap 'rm -rf "$EW_TMP"' EXIT
cat >"$EW_TMP/elden-wake.path" <<'EOSEWPATH'
[Unit]
Description=Trigger elden-wake.service when /run/elden-wake.trigger is touched

[Path]
PathExists=/run/elden-wake.trigger
Unit=elden-wake.service

[Install]
WantedBy=paths.target
EOSEWPATH
cat >"$EW_TMP/elden-wake.service" <<'EOSEWSVC'
[Unit]
Description=Wake the panel from compositor idle blank (SSH-triggerable, one-shot)
After=graphical.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/elden-wake
# 触发文件必须由服务自己消费掉，否则 path unit 会立刻重触发（2026-11-26 实测 start-limit-hit）
ExecStartPost=-/bin/rm -f /run/elden-wake.trigger
RemainAfterExit=no
EOSEWSVC
EW_PATH_SHA=$(sha256sum "$EW_TMP/elden-wake.path" | cut -d' ' -f1)
EW_SVC_SHA=$(sha256sum "$EW_TMP/elden-wake.service" | cut -d' ' -f1)
echo "== 18) 面板唤醒通道（elden-wake.path/.service：SSH 触发熄屏唤醒）=="
_ew_path_sha=$("${SSH[@]}" "sha256sum $EW_PATH_UNIT 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
_ew_svc_sha=$("${SSH[@]}" "sha256sum $EW_SVC_UNIT 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
_ew_bin_sha=$("${SSH[@]}" "sha256sum $EW_BIN 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
_ew_bin_x=$("${SSH[@]}" "test -x $EW_BIN && echo yes || echo no" 2>/dev/null || true)
_ew_en=$("${SSH[@]}" 'systemctl is-enabled elden-wake.path 2>/dev/null' 2>/dev/null || true)
_ew_ac=$("${SSH[@]}" 'systemctl is-active elden-wake.path 2>/dev/null' 2>/dev/null || true)
if [ "$MODE" = check ]; then
	[ -z "$EW_BIN_SHA" ] && no "缺源件 $EW_SRC ⇒ 无法判定设备件 sha"
	[ "$_ew_path_sha" = "$EW_PATH_SHA" ] && ok "elden-wake.path 与仓内 §18 渲染一致（${EW_PATH_SHA%${EW_PATH_SHA#????????}}…）" \
		|| no "elden-wake.path 缺或与仓内不一致（设备 ${_ew_path_sha:-缺} / 仓内 ${EW_PATH_SHA:-?}）⇒ 重跑本脚本"
	[ "$_ew_svc_sha" = "$EW_SVC_SHA" ] && ok "elden-wake.service 与仓内 §18 渲染一致" \
		|| no "elden-wake.service 缺或与仓内不一致（设备 ${_ew_svc_sha:-缺} / 仓内 ${EW_SVC_SHA:-?}）⇒ 重跑本脚本"
	if [ "$_ew_en" = enabled ] && [ "$_ew_ac" = active ]; then
		ok "elden-wake.path enabled+active（监控 /run/elden-wake.trigger 中）"
	else
		no "elden-wake.path 状态 = ${_ew_en:-?}/${_ew_ac:-?}（要 enabled + active：enabled 保重启后回来，active 才是真在监控）"
	fi
	if [ "$_ew_bin_x" = yes ] && [ -n "$_ew_bin_sha" ] && [ "$_ew_bin_sha" = "$EW_BIN_SHA" ]; then
		ok "$EW_BIN 在位可执行且与 kernel/power/scripts/wake-screen.sh 一致"
	elif [ "$_ew_bin_x" != yes ]; then
		no "缺 $EW_BIN 或不可执行 ⇒ SSH 唤醒通道没落地"
	else
		no "$EW_BIN 与仓内不一致（设备 ${_ew_bin_sha:-缺} / 仓内 ${EW_BIN_SHA:-?}）⇒ 旧版唤醒脚本"
	fi
else
	if [ "$_ew_path_sha" != "$EW_PATH_SHA" ] || [ "$_ew_svc_sha" != "$EW_SVC_SHA" ]; then
		"${SCP[@]}" "$EW_TMP/elden-wake.path" "$TAB:$EW_PATH_UNIT" &&
		"${SCP[@]}" "$EW_TMP/elden-wake.service" "$TAB:$EW_SVC_UNIT" &&
			"${SSH[@]}" "chmod 644 $EW_PATH_UNIT $EW_SVC_UNIT; systemctl daemon-reload" &&
			fix "已装 elden-wake.path/.service（源 = 本脚本 §18 heredoc）" || no "装 elden-wake unit 失败"
	fi
	if [ -z "$EW_BIN_SHA" ]; then
		no "缺源件 $EW_SRC ⇒ 拒绝装占位件"
	elif [ "$_ew_bin_sha" != "$EW_BIN_SHA" ] || [ "$_ew_bin_x" != yes ]; then
		"${SCP[@]}" "$EW_SRC" "$TAB:$EW_BIN" &&
			"${SSH[@]}" "chmod 755 $EW_BIN" && fix "已装/更新 $EW_BIN（源 kernel/power/scripts/wake-screen.sh）" || no "装 $EW_BIN 失败"
	fi
	# enable --now 幂等：已 enabled 不改、已 active 不重启（不碰 /run/elden-wake.trigger）
	"${SSH[@]}" 'systemctl enable --now elden-wake.path >/dev/null 2>&1; systemctl is-enabled elden-wake.path; systemctl is-active elden-wake.path' >/dev/null 2>&1 \
		&& fix "elden-wake.path 已 enabled+active" || no "enable --now elden-wake.path 失败"
	_ew_path_sha=$("${SSH[@]}" "sha256sum $EW_PATH_UNIT 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_ew_svc_sha=$("${SSH[@]}" "sha256sum $EW_SVC_UNIT 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_ew_bin_sha=$("${SSH[@]}" "sha256sum $EW_BIN 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_ew_en=$("${SSH[@]}" 'systemctl is-enabled elden-wake.path 2>/dev/null' 2>/dev/null || true)
	_ew_ac=$("${SSH[@]}" 'systemctl is-active elden-wake.path 2>/dev/null' 2>/dev/null || true)
	{ [ "$_ew_path_sha" = "$EW_PATH_SHA" ] && [ "$_ew_svc_sha" = "$EW_SVC_SHA" ] \
		&& [ "$_ew_bin_sha" = "$EW_BIN_SHA" ] && [ "$_ew_en" = enabled ] && [ "$_ew_ac" = active ]; } \
		&& ok "面板唤醒通道就绪（两 unit sha 一致 + bin sha 一致 + enabled+active）" \
		|| no "装完仍不达标（${_ew_en:-?}/${_ew_ac:-?}；逐一对照 §18 四件判据）"
fi

# ---------------------------------------------------------------------------
# 19) 传感器出数后再起 iio-sensor-proxy（D16 开机竞态；2026-11-27 vk197 实测）
# 背景：`iio-sensor-proxy`(3.9 ssc) 先于 hexagonrpcd 的 SSC attach 起来 ⇒ HasAccelerometer
#   恒 false；手工 `systemctl restart iio-sensor-proxy` 才三属性 true。固化件 =
#   `distro/rootfs/debian/units-extra/elden-sensorproxy-sync.service` +
#   `distro/packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh`。
# 判据四件：脚本 sha 与仓内一致 / unit sha 与 units-extra 一致 / unit enabled / 三属性 true。
echo "== 19) 传感器出数后同步代理（elden-sensorproxy-sync）=="
SPS_SCRIPT=$ROOT/distro/packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh
SPS_UNIT=$ROOT/distro/rootfs/debian/units-extra/elden-sensorproxy-sync.service
SPS_DST=/usr/local/sbin/elden-sensorproxy-sync.sh
SPS_UNIT_DST=/etc/systemd/system/elden-sensorproxy-sync.service
for _f in "$SPS_SCRIPT" "$SPS_UNIT"; do
	[ -f "$_f" ] || { no "缺源件 $_f"; }
done
if [ -f "$SPS_SCRIPT" ] && [ -f "$SPS_UNIT" ]; then
	SPS_SHA=$(sha256sum "$SPS_SCRIPT" | cut -d' ' -f1)
	SPS_USHA=$(sha256sum "$SPS_UNIT" | cut -d' ' -f1)
	_sps_sha=$("${SSH[@]}" "sha256sum $SPS_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_sps_usha=$("${SSH[@]}" "sha256sum $SPS_UNIT_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_sps_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorproxy-sync.service 2>/dev/null' 2>/dev/null || true)
	_sps_type=$("${SSH[@]}" "systemctl show -p Type --value elden-sensorproxy-sync.service 2>/dev/null" 2>/dev/null || true)
	_ssd_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorspd.service 2>/dev/null' 2>/dev/null || true)
	_sps_acc=$("${SSH[@]}" "busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer 2>/dev/null | awk '{print \$2}'" 2>/dev/null || true)
	if [ "$MODE" = check ]; then
		[ "$_sps_sha" = "$SPS_SHA" ] && ok "elden-sensorproxy-sync.sh 与仓内一致" \
			|| no "elden-sensorproxy-sync.sh 缺或与仓内不一致（设备 ${_sps_sha:-缺}）⇒ 重跑本脚本"
		[ "$_sps_usha" = "$SPS_USHA" ] && ok "elden-sensorproxy-sync.service 与 units-extra 一致" \
			|| no "elden-sensorproxy-sync.service 缺或与 units-extra 不一致（设备 ${_sps_usha:-缺}）⇒ 重跑本脚本"
		[ "$_sps_en" = enabled ] && ok "elden-sensorproxy-sync enabled（重启后仍会跑）" \
			|| no "elden-sensorproxy-sync 状态 = ${_sps_en:-?}（要 enabled）"
		[ "$_sps_type" = simple ] && ok "sync Type=simple（不阻塞 multi-user/graphical 的 boot 队列）" \
			|| no "sync Type=${_sps_type:-?}（要 simple：oneshot 会在无 sensorspd 的 boot 阻塞最多 240 s 并 failed）"
		if [ "$_sps_acc" = true ]; then
			ok "HasAccelerometer=true（传感器链已在报数）"
		elif [ "$_ssd_en" = disabled ]; then
			warn "HasAccelerometer=${_sps_acc:-?}（elden-sensorspd=disabled 安全态：手工 start 后才会出数，非 MISS）"
		else
			no "HasAccelerometer=${_sps_acc:-?}（要 true：查 elden-sensorspd / SSC attach / 本单元 journal）"
		fi
	else
		if [ "$_sps_sha" != "$SPS_SHA" ]; then
			"${SCP[@]}" "$SPS_SCRIPT" "$TAB:$SPS_DST" && "${SSH[@]}" "chmod 755 $SPS_DST" && fix "已装 $SPS_DST" || no "装 $SPS_DST 失败"
		fi
		if [ "$_sps_usha" != "$SPS_USHA" ]; then
			"${SCP[@]}" "$SPS_UNIT" "$TAB:$SPS_UNIT_DST" && "${SSH[@]}" "chmod 644 $SPS_UNIT_DST; systemctl daemon-reload" && fix "已装 $SPS_UNIT_DST" || no "装 $SPS_UNIT_DST 失败"
		fi
		"${SSH[@]}" 'systemctl reset-failed elden-sensorproxy-sync.service 2>/dev/null; systemctl enable elden-sensorproxy-sync.service >/dev/null 2>&1; systemctl is-enabled elden-sensorproxy-sync.service' >/dev/null 2>&1 \
			&& fix "elden-sensorproxy-sync 已 enabled（不 --now：本轮的 restart 会打断正在用的键盘/旋转）" \
			|| no "enable elden-sensorproxy-sync 失败"
		if [ "$_sps_acc" != true ]; then
			"${SSH[@]}" 'systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service' >/dev/null 2>&1 \
				&& fix "已立即跑一次同步器（等到出数会自行 restart 代理）" || no "启动同步器失败"
		fi
		_sps_sha=$("${SSH[@]}" "sha256sum $SPS_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		_sps_usha=$("${SSH[@]}" "sha256sum $SPS_UNIT_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		_sps_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorproxy-sync.service 2>/dev/null' 2>/dev/null || true)
		_sps_type=$("${SSH[@]}" "systemctl show -p Type --value elden-sensorproxy-sync.service 2>/dev/null" 2>/dev/null || true)
		_ssd_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorspd.service 2>/dev/null' 2>/dev/null || true)
		_sps_acc=$("${SSH[@]}" "busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer 2>/dev/null | awk '{print \$2}'" 2>/dev/null || true)
		{ [ "$_sps_sha" = "$SPS_SHA" ] && [ "$_sps_usha" = "$SPS_USHA" ] && [ "$_sps_en" = enabled ] && [ "$_sps_type" = simple ]; } \
			&& ok "同步器就绪（两件 sha 一致 + enabled + Type=simple）" || no "装完仍不达标（${_sps_en:-?}/${_sps_type:-?}）"
		if [ "$_sps_acc" = true ]; then
			ok "HasAccelerometer=true"
		elif [ "$_ssd_en" = disabled ]; then
			warn "HasAccelerometer=${_sps_acc:-?}（elden-sensorspd=disabled 安全态：手工 start 后才会出数，非 MISS）"
		else
			no "HasAccelerometer=${_sps_acc:-?}（同步器要等 SSC 出数，最多 150 s）"
		fi
	fi
fi

# 20) 传感器 FastRPC 服务不许「每 190 s 被杀一次」（2026-11-29，PITFALLS #772）
#   现场：unit 用 Type=oneshot + TimeoutStartSec 把**长驻** hexagonrpcd 杀掉 → 逐次泄漏一个 DSP PD，
#   533 次后 ADSP 拒 attach（ENOSPC）、传感器静默死 ~33 h，而 `systemctl --failed` 与三属性判据当时都看不出。
#   判据五件：unit 与仓内逐字节一致 / Type=simple / RestartPreventExitStatus 含 4 / SubState=running 且 NRestarts=0 /
#   本 boot 无 "Could not attach to FastRPC node"。
echo "== 20) 传感器 FastRPC 服务不重启-loop（elden-sensorspd，#772）=="
SSD_UNIT=$ROOT/distro/packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service
SSD_DST=/etc/systemd/system/elden-sensorspd.service
if [ -f "$SSD_UNIT" ]; then
	SSD_SHA=$(sha256sum "$SSD_UNIT" | cut -d' ' -f1)
	_ssd_sha=$("${SSH[@]}" "sha256sum $SSD_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_ssd_type=$("${SSH[@]}" "systemctl show -p Type --value elden-sensorspd.service 2>/dev/null" 2>/dev/null || true)
	_ssd_rp=$("${SSH[@]}" "systemctl show -p RestartPreventExitStatus --value elden-sensorspd.service 2>/dev/null" 2>/dev/null || true)
	_ssd_sub=$("${SSH[@]}" "systemctl show -p SubState --value elden-sensorspd.service 2>/dev/null" 2>/dev/null || true)
	_ssd_nr=$("${SSH[@]}" "systemctl show -p NRestarts --value elden-sensorspd.service 2>/dev/null" 2>/dev/null || true)
	_ssd_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorspd.service 2>/dev/null' 2>/dev/null || true)
	_ssd_att=$("${SSH[@]}" 'journalctl -b -u elden-sensorspd.service --no-pager 2>/dev/null | grep -c "Could not attach to FastRPC node"' 2>/dev/null || true)
	if [ "$MODE" = check ]; then
		[ "$_ssd_sha" = "$SSD_SHA" ] && ok "elden-sensorspd.service 与仓内一致" \
			|| no "elden-sensorspd.service 缺或与仓内不一致（设备 ${_ssd_sha:-缺}）⇒ 重跑本脚本"
		[ "$_ssd_type" = simple ] && ok "Type=simple（常驻服务不该有启动超时判据）" \
			|| no "Type=${_ssd_type:-?}（要 simple：oneshot+TimeoutStartSec 会每 ~190 s 杀掉长驻 rpcd，PITFALLS #772）"
		case " $_ssd_rp " in *" 4 "*) ok "RestartPreventExitStatus 含 4（ENOSPC 不重试）" ;;
			*) no "RestartPreventExitStatus=${_ssd_rp:-?}（要含 4：DSP PD 耗尽时重试只会再漏一个 PD）" ;; esac
		if [ "$_ssd_sub" = running ] && [ "${_ssd_nr:-x}" = 0 ]; then
			ok "SubState=running 且 NRestarts=0（没有静默重启 loop）"
		elif [ "$_ssd_en" = disabled ] && [ "$_ssd_sub" = dead ] && [ "${_ssd_nr:-x}" = 0 ]; then
			ok "sensorspd disabled 安全态：SubState=dead 且 NRestarts=0（手工 start 才会 running，非 MISS）"
		else
			no "SubState=${_ssd_sub:-?} / NRestarts=${_ssd_nr:-?}（要 running / 0，或 disabled 安全态的 dead / 0）"
		fi
		[ "${_ssd_att:-x}" = 0 ] && ok "本 boot 无 'Could not attach to FastRPC node'" \
			|| no "本 boot 有 ${_ssd_att:-?} 条 attach 失败（ENOSPC ⇒ DSP PD 耗尽，只能 reboot，PITFALLS #773）"
	else
		if [ "$_ssd_sha" != "$SSD_SHA" ]; then
			"${SCP[@]}" "$SSD_UNIT" "$TAB:$SSD_DST" && "${SSH[@]}" "chmod 644 $SSD_DST; systemctl daemon-reload" && fix "已装 $SSD_DST" || no "装 $SSD_DST 失败"
		fi
		_ssd_sha=$("${SSH[@]}" "sha256sum $SSD_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		[ "$_ssd_sha" = "$SSD_SHA" ] && ok "elden-sensorspd.service 已与仓内一致" || no "装完仍不一致（${_ssd_sha:-?}）"
	fi
fi

# 21) 双击 .apk 的图形入口（T51：零终端装应用，2026-11-29）
#   依赖事实：`droidloomctl` 与 cell adb 只在**平板本机**可达 ⇒ 图形入口必须在设备侧跑；
#   设备已有 zenity + PyGObject GTK3（实测），故用 zenity 做「选包 → 确认 → 进度 → 结果」。
#   判据四件：三件 sha 与仓内一致 / .desktop 通过 desktop-file-validate（若有）/
#   MIME 默认处理器 = apk-install.desktop / 工具 --self-test 在设备上仍绿（纯本地，不联网）。
echo "== 21) 双击 .apk 图形入口（apk-install-gui + MIME 关联，#T51）=="
APK_TOOL_SRC=$ROOT/device/scripts/tools/apk-install/apk_install.py
APK_GUI_SRC=$ROOT/distro/packaging/elden-userland/files/usr/local/bin/apk-install-gui
APK_DESK_SRC=$ROOT/distro/packaging/elden-userland/files/usr/share/applications/apk-install.desktop
APK_MGR_SRC=$ROOT/distro/packaging/elden-userland/files/usr/share/applications/apk-manager.desktop
APK_TOOL_DST=/usr/lib/elden/apk-install/apk_install.py
APK_GUI_DST=/usr/local/bin/apk-install-gui
APK_DESK_DST=/usr/share/applications/apk-install.desktop
APK_MGR_DST=/usr/share/applications/apk-manager.desktop
if [ -f "$APK_TOOL_SRC" ] && [ -f "$APK_GUI_SRC" ] && [ -f "$APK_DESK_SRC" ] && [ -f "$APK_MGR_SRC" ]; then
	_t=$(sha256sum "$APK_TOOL_SRC" | cut -d' ' -f1)
	_g=$(sha256sum "$APK_GUI_SRC" | cut -d' ' -f1)
	_d=$(sha256sum "$APK_DESK_SRC" | cut -d' ' -f1)
	_rt=$("${SSH[@]}" "sha256sum $APK_TOOL_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_rg=$("${SSH[@]}" "sha256sum $APK_GUI_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_rd=$("${SSH[@]}" "sha256sum $APK_DESK_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_rm=$("${SSH[@]}" "sha256sum $APK_MGR_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_m=$([ -f "$APK_MGR_SRC" ] && sha256sum "$APK_MGR_SRC" | cut -d' ' -f1)
	_mime=$("${SSH[@]}" 'xdg-mime query default application/vnd.android.package-archive 2>/dev/null' 2>/dev/null || true)
	if [ "$MODE" = check ]; then
		[ "$_rt" = "$_t" ] && ok "apk_install.py 与仓内一致（$APK_TOOL_DST）" \
			|| no "apk_install.py 缺或与仓内不一致（设备 ${_rt:-缺}）⇒ 重跑本脚本"
		[ "$_rg" = "$_g" ] && ok "apk-install-gui 与仓内一致" \
			|| no "apk-install-gui 缺或与仓内不一致（设备 ${_rg:-缺}）⇒ 重跑本脚本"
		[ "$_rd" = "$_d" ] && ok "apk-install.desktop 与仓内一致" \
			|| no "apk-install.desktop 缺或与仓内不一致（设备 ${_rd:-缺}）⇒ 重跑本脚本"
		[ "$_rm" = "$_m" ] && ok "apk-manager.desktop 与仓内一致（应用网格入口）" \
			|| no "apk-manager.desktop 缺或与仓内不一致（设备 ${_rm:-缺}）⇒ 重跑本脚本"
		[ "$_mime" = apk-install.desktop ] && ok "MIME 默认处理器 = apk-install.desktop" \
			|| no "MIME 默认处理器 = ${_mime:-未设}（要 apk-install.desktop）"
		if "${SSH[@]}" 'python3 /usr/lib/elden/apk-install/apk_install.py --self-test >/tmp/apk-st.log 2>&1'; then
			_st=$("${SSH[@]}" "sed -n 's/^RESULT //p' /tmp/apk-st.log | head -1" 2>/dev/null || true)
			ok "设备上 --self-test 绿（${_st:-RESULT 未打印}）"
		else
			no "设备上 --self-test 红 ⇒ 看 /tmp/apk-st.log（判据自身坏了，入口绿也不算数）"
		fi
	else
		"${SSH[@]}" "install -d $(dirname $APK_TOOL_DST)" || no "建 $(dirname $APK_TOOL_DST) 失败"
		[ "$_rt" = "$_t" ] || { "${SCP[@]}" "$APK_TOOL_SRC" "$TAB:$APK_TOOL_DST" && "${SSH[@]}" "chmod 644 $APK_TOOL_DST" && fix "已装 $APK_TOOL_DST" || no "装 $APK_TOOL_DST 失败"; }
		[ "$_rg" = "$_g" ] || { "${SCP[@]}" "$APK_GUI_SRC" "$TAB:$APK_GUI_DST" && "${SSH[@]}" "chmod 755 $APK_GUI_DST" && fix "已装 $APK_GUI_DST" || no "装 $APK_GUI_DST 失败"; }
		[ "$_rd" = "$_d" ] || { "${SCP[@]}" "$APK_DESK_SRC" "$TAB:$APK_DESK_DST" && "${SSH[@]}" "chmod 644 $APK_DESK_DST" && fix "已装 $APK_DESK_DST" || no "装 $APK_DESK_DST 失败"; }
		[ "$_rm" = "$_m" ] || { "${SCP[@]}" "$APK_MGR_SRC" "$TAB:$APK_MGR_DST" && "${SSH[@]}" "chmod 644 $APK_MGR_DST" && fix "已装 $APK_MGR_DST" || no "装 $APK_MGR_DST 失败"; }
		"${SSH[@]}" 'update-desktop-database /usr/share/applications >/dev/null 2>&1 || true; xdg-mime default apk-install.desktop application/vnd.android.package-archive' \
			&& fix "已设 MIME 默认处理器（application/vnd.android.package-archive）" || no "设 MIME 默认处理器失败"
		_mime=$("${SSH[@]}" 'xdg-mime query default application/vnd.android.package-archive 2>/dev/null' 2>/dev/null || true)
		[ "$_mime" = apk-install.desktop ] && ok "装完 MIME 默认处理器已生效" || no "装完 MIME 仍是 ${_mime:-未设}"
	fi
fi

# 22) 语音输入一键入口（elden-voice-input，2026-11-30）
#   链路：pw-record / --wav → whisper.cpp（STT）→ wl-copy → ydotool Ctrl+V（详见 kernel/audio/archive/20261219-reports-old/voice-input-e2e-20261130.md）。
#   静音门：max_volume < -40 dB ⇒ exit 2 不上屏（防 whisper 静音幻觉「哦」）。
#   判据四件：两件源文件在 + sha 与仓内一致 / .desktop 通过 desktop-file-validate（主机侧）/
#   设备上 --selftest 绿（RESULT PASS）/ 不碰 phosh/OSK（本节零依赖改它们）。
echo "== 22) 语音输入一键入口（elden-voice-input + .desktop）=="
VI_BIN_SRC=$ROOT/distro/packaging/elden-userland/extra/usr/local/bin/elden-voice-input
VI_DESK_SRC=$ROOT/distro/packaging/elden-userland/extra/usr/share/applications/elden-voice-input.desktop
VI_BIN_DST=/usr/local/bin/elden-voice-input
VI_DESK_DST=/usr/share/applications/elden-voice-input.desktop
if [ -f "$VI_BIN_SRC" ] && [ -f "$VI_DESK_SRC" ]; then
	_b=$(sha256sum "$VI_BIN_SRC" | cut -d' ' -f1)
	_d=$(sha256sum "$VI_DESK_SRC" | cut -d' ' -f1)
	_rb=$("${SSH[@]}" "sha256sum $VI_BIN_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_rd=$("${SSH[@]}" "sha256sum $VI_DESK_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	if [ "$MODE" = check ]; then
		[ "$_rb" = "$_b" ] && ok "elden-voice-input 与仓内一致（$VI_BIN_DST）" \
			|| no "elden-voice-input 缺或与仓内不一致（设备 ${_rb:-缺}）⇒ 重跑本脚本"
		[ "$_rd" = "$_d" ] && ok "elden-voice-input.desktop 与仓内一致" \
			|| no "elden-voice-input.desktop 缺或与仓内不一致（设备 ${_rd:-缺}）⇒ 重跑本脚本"
		command -v desktop-file-validate >/dev/null 2>&1 \
			&& desktop-file-validate "$VI_DESK_SRC" && ok ".desktop 语法合法（desktop-file-validate）" \
			|| no ".desktop 语法不合法或缺 desktop-file-validate"
		# ★2026-11-30 实修：命令串必须整体引起来（同 §23 写法）。裸写 `su -l <u> -c /usr/local/bin/… --selftest`
		#   会让 su 把 --selftest 当成**自己的**选项 ⇒ 设备侧固定报 `su: 未识别的选项 "--selftest"`，
		#   本节永远 MISS（与部署无关，/tmp/voice-st.log 原文为证）。
		if "${SSH[@]}" "su -l $DEV_USER -c '/usr/local/bin/elden-voice-input --selftest' >/tmp/voice-st.log 2>&1"; then
			_st=$("${SSH[@]}" "sed -n 's/^RESULT //p' /tmp/voice-st.log | head -1" 2>/dev/null || true)
			ok "设备上 --selftest 绿（${_st:-RESULT 未打印}）"
		else
			no "设备上 --selftest 红 ⇒ 看 /tmp/voice-st.log（13 条里有 FAIL；2026-12-07 起第 8 条缺 fixture 会自动现造，红通常意味着 whisper-cli/模型/ffmpeg 或 Wayland socket 真缺）"
		fi
	else
		[ "$_rb" = "$_b" ] || { "${SCP[@]}" "$VI_BIN_SRC" "$TAB:$VI_BIN_DST" && "${SSH[@]}" "chmod 755 $VI_BIN_DST" && fix "已装 $VI_BIN_DST" || no "装 $VI_BIN_DST 失败"; }
		[ "$_rd" = "$_d" ] || { "${SCP[@]}" "$VI_DESK_SRC" "$TAB:$VI_DESK_DST" && "${SSH[@]}" "chmod 644 $VI_DESK_DST" && fix "已装 $VI_DESK_DST" || no "装 $VI_DESK_DST 失败"; }
		"${SSH[@]}" 'update-desktop-database /usr/share/applications >/dev/null 2>&1 || true' \
			&& fix ".desktop 数据库已刷新（应用网格应出现「语音输入」）" || no "刷新 desktop 数据库失败"
		_rb=$("${SSH[@]}" "sha256sum $VI_BIN_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		_rd=$("${SSH[@]}" "sha256sum $VI_DESK_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		{ [ "$_rb" = "$_b" ] && [ "$_rd" = "$_d" ]; } && ok "装完两件 sha 一致" || no "装完仍不一致（${_rb:-缺}/${_rd:-缺}）"
		"${SSH[@]}" "su -l $DEV_USER -c '/usr/local/bin/elden-voice-input --selftest' >/tmp/voice-st.log 2>&1" \
			&& ok "装完 --selftest 绿" || no "装完 --selftest 红 ⇒ 看 /tmp/voice-st.log"
	fi
fi

# >>> kbd-grid-dedup（§23 ⑤ 的工具；主机侧自测见下方注释，设备侧由 §23 ⑤ 调用）
#   「应用网格里有几个可见的『键盘设置』」= 扫 XDG 两个 applications 目录里这两个基名，跳过
#   NoDisplay=true 的件，输出 `VISIBLE<TAB>Name<TAB>路径`。背景（2026-12-01）：D18 v0
#   （`elden-keyboard-settings`，写 /etc/environment，已废）与 v1（`elden-kbd-settings`）两代 GUI
#   的 .desktop 都叫「键盘设置」⇒ 网格并排两个同名图标；v0 那份（files/…/elden-keyboard-settings.desktop）
#   置 NoDisplay=true 保留件不删（§16 仍靠它判四件在位），网格只留 v1。
#   自测（主机侧、无设备）：本段只吃 $KBD_GRID_DIRS ⇒ 造两棵临时树用同一段程序判红/绿：
#     eval "$(sed -n '/^KBD_GRID_DIRS=/,/^# <<< kbd-grid-dedup/p' phosh/scripts/deploy-desktop-shell.sh)"
#     out=$(printf '%s\n' "$KBD_GRID_PROG" | KBD_GRID_DIRS="<dirA> <dirB>" sh); kbd_grid_verdict "$out"; echo rc=$?
KBD_GRID_DIRS=${KBD_GRID_DIRS:-/usr/share/applications /usr/local/share/applications}
KBD_GRID_PROG='
for d in $KBD_GRID_DIRS; do
	for n in elden-kbd-settings elden-keyboard-settings; do
		f=$d/$n.desktop
		[ -f "$f" ] || continue
		nd=$(sed -n "s/^NoDisplay[[:space:]]*=[[:space:]]*//p" "$f" | tail -1)
		case "$nd" in [Tt]rue) continue ;; esac
		nm=$(sed -n "s/^Name[[:space:]]*=[[:space:]]*//p" "$f" | tail -1)
		printf "VISIBLE\t%s\t%s\n" "$nm" "$f"
	done
done'
# kbd_grid_verdict <KBD_GRID_PROG 的输出> ⇒ rc=0 且打印「可见 1 个：<路径>」，否则打印原因并 rc=1
kbd_grid_verdict() {
	local vis dup
	vis=$(printf '%s\n' "$1" | grep -c '^VISIBLE')
	dup=$(printf '%s\n' "$1" | awk -F'\t' '/^VISIBLE/{print $2}' | sort | uniq -d | paste -sd, -)
	if [ "$vis" = 1 ] && [ -z "$dup" ]; then
		printf '可见 1 个：%s\n' "$(printf '%s\n' "$1" | awk -F'\t' '/^VISIBLE/{print $3}')"
		return 0
	fi
	printf '可见 %s 个（要求恰好 1）；重复 Name=：%s\n' "$vis" "${dup:-无}"
	return 1
}
# <<< kbd-grid-dedup

# 23) 自研「键盘设置」GUI（D18 v1：震动强度 / 按键声音；2026-11-30）
#   ⚠️ 节号说明：同日另一 lane 的「语音输入」抢先占了 §22（本文件里已在其上方）⇒ 本节取 §23。
#   控制面事实（device/archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md §1）：Stevia 0.59 的按键反馈**只**走
#   libfeedback（`src/pos-input-surface.c:220-222` = lfb_event_new("button-pressed") +
#   set_important + trigger_feedback_async），0.59 二进制里 `ELDEN_OSK_*` **0 命中**
#   ⇒ /etc/environment 那套（0.46 osk-stub 自打补丁）已废；唯一活写入面 =
#   gsettings `org.sigxcpu.feedbackd`：max-haptic-strength（震动强度）/ profile（按键声音档位）。
#   两件是「设备上本来没有」的新增件，故源在 extra/（不进 files/ 逐字比对）。
#   判据五件：① 两件 sha 与仓内一致；② 设备上 `--selftest` 绿（改后必回滚，终态=原值）；
#   ③ .desktop 过 desktop-file-validate 且 update-desktop-database rc=0（应用网格识别）；
#   ④ `--dry-run` rc=0 且认出控制面 schema（schema 漂走 = 本件失效，必须先发现）；
#   ⑤ 应用网格里「键盘设置」**可见**条目恰好 1 个且可见条目 Name= 不撞（2026-12-01 加，见下方
#      kbd-grid-dedup 段：D18 v0/v1 两代 .desktop 同 Name，v0 已置 NoDisplay=true）。
echo "== 23) 自研「键盘设置」GUI（elden-kbd-settings，D18 v1）=="
KBD_SRC=$ROOT/distro/packaging/elden-userland/extra/usr/local/bin/elden-kbd-settings
KBD_DESK_SRC=$ROOT/distro/packaging/elden-userland/extra/usr/share/applications/elden-kbd-settings.desktop
KBD_DST=/usr/local/bin/elden-kbd-settings
KBD_DESK_DST=/usr/local/share/applications/elden-kbd-settings.desktop
if [ -f "$KBD_SRC" ] && [ -f "$KBD_DESK_SRC" ]; then
	_k=$(sha256sum "$KBD_SRC" | cut -d' ' -f1)
	_kd=$(sha256sum "$KBD_DESK_SRC" | cut -d' ' -f1)
	_rk=$("${SSH[@]}" "sha256sum $KBD_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_rkd=$("${SSH[@]}" "sha256sum $KBD_DESK_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	if [ "$MODE" = check ]; then
		[ "$_rk" = "$_k" ] && ok "elden-kbd-settings 与仓内一致（$KBD_DST）" \
			|| no "elden-kbd-settings 缺或与仓内不一致（设备 ${_rk:-缺}）⇒ 重跑本脚本"
		[ "$_rkd" = "$_kd" ] && ok "elden-kbd-settings.desktop 与仓内一致（应用网格入口）" \
			|| no "elden-kbd-settings.desktop 缺或与仓内不一致（设备 ${_rkd:-缺}）⇒ 重跑本脚本"
	else
		if [ "$_rk" != "$_k" ]; then
			"${SCP[@]}" "$KBD_SRC" "$TAB:$KBD_DST" && "${SSH[@]}" "chmod 755 $KBD_DST" && fix "已装 $KBD_DST" || no "装 $KBD_DST 失败"
		fi
		if [ "$_rkd" != "$_kd" ]; then
			"${SCP[@]}" "$KBD_DESK_SRC" "$TAB:$KBD_DESK_DST" && "${SSH[@]}" "chmod 644 $KBD_DESK_DST; update-desktop-database /usr/local/share/applications >/dev/null 2>&1 || true" \
				&& fix "已装 $KBD_DESK_DST 并刷新 desktop 数据库" || no "装 $KBD_DESK_DST 失败"
		fi
		_rk=$("${SSH[@]}" "sha256sum $KBD_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		_rkd=$("${SSH[@]}" "sha256sum $KBD_DESK_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		[ "$_rk" = "$_k" ] && ok "elden-kbd-settings 已与仓内一致" || no "装完仍不一致（${_rk:-?}）"
		[ "$_rkd" = "$_kd" ] && ok "elden-kbd-settings.desktop 已与仓内一致" || no "装完仍不一致（${_rkd:-?}）"
	fi
	# ② 设备上自检（会话用户 + 会话总线；--selftest 自己负责「改→回读→回滚」并打印终态=原值）
	_st=$("${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID HOME=/home/$DEV_USER $KBD_DST --selftest' 2>&1" 2>/dev/null || true)
	_stline=$(printf '%s\n' "$_st" | grep -E '^SELFTEST (PASS|FAIL)' | tail -1)
	case "$_stline" in
		"SELFTEST PASS"*) ok "设备上 --selftest 绿（${_stline#SELFTEST }）" ;;
		*) no "设备上 --selftest 红或未跑（${_stline:-无输出}）⇒ 输出：$(printf '%s' "$_st" | tail -3 | tr '\n' ' ')" ;;
	esac
	# ③ .desktop 被识别（desktop-file-validate 接受 + update-desktop-database rc=0）
	_dj=$("${SSH[@]}" "desktop-file-validate $KBD_DESK_DST >/tmp/kbd-dfv.log 2>&1; echo DFV=\$?; update-desktop-database /usr/local/share/applications >/dev/null 2>&1; echo UDD=\$?" 2>/dev/null || true)
	case "$_dj" in
		*DFV=0*UDD=0*) ok ".desktop 通过 desktop-file-validate 且 desktop 数据库刷新 rc=0" ;;
		*) no ".desktop 校验/入库失败（$(printf '%s' "$_dj" | tr '\n' ' ')）⇒ 看设备 /tmp/kbd-dfv.log" ;;
	esac
	# ④ 控制面 schema 还在（Stevia 升级到改 schema 名/删键时，本件会静默失效 ⇒ 必须先发现）
	_dr=$("${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID HOME=/home/$DEV_USER $KBD_DST --dry-run' 2>&1" 2>/dev/null || true)
	if printf '%s' "$_dr" | grep -q '控制面 = gsettings org.sigxcpu.feedbackd'; then
		ok "--dry-run 认出控制面（org.sigxcpu.feedbackd）"
	else
		no "--dry-run 未认出控制面（feedbackd schema 漂了 / 导入失败）⇒ $(printf '%s' "$_dr" | tail -2 | tr '\n' ' ')"
	fi
	# ⑤ 应用网格里「键盘设置」只有一个可见条目（两代 .desktop 同 Name；v0 已置 NoDisplay=true）
	_grid=$(printf '%s\n' "$KBD_GRID_PROG" | "${SSH[@]}" "KBD_GRID_DIRS='$KBD_GRID_DIRS' sh -s" 2>/dev/null || true)
	if _gv=$(kbd_grid_verdict "$_grid"); then
		ok "应用网格「键盘设置」可见条目唯一（$_gv）"
	else
		no "应用网格「键盘设置」重复或缺失（$_gv）⇒ 旧代 .desktop 应带 NoDisplay=true；改完重跑本脚本装新件"
	fi
fi

echo "== 24) 移动设置（phosh-mobile-settings：允许集 0.55.0-elden1 / 官方 0.59.0-1，T78：震动强度 UI 的唯一系统入口）=="
#   为什么是 0.55 而不是 0.59：pms 0.56+ 要求 gtk4>=4.22 / libadwaita>=1.9，trixie 只有 4.18.6/1.7.6，
#   且 0.59 用了 `AdwSidebar`/`GtkSvg`/`adw_view_stack_page_set_section_title` 等真 API（不是版本门误报）⇒
#   0.55.0 是最后一个与设备栈完全对齐的上游版本；它的 Feedback 面板与 0.59 是同一个
#   `AdwSpinRow#haptic_strenth_row`，写同一个 `org.sigxcpu.feedbackd max-haptic-strength`。
#   0.46（trixie 仓库版）**不可用**：绑 `sm.puri.phosh.plugins`，而 phosh 0.59 已改名 `mobi.phosh.shell.plugins` ⇒ 启动即 GLib-GIO-ERROR。
PMS_DEB=$ROOT/device/out/pms-0.55.0-elden1/phosh-mobile-settings_0.55.0-elden1_arm64.deb
PMS_VER=0.55.0-elden1
# 2026-12-07（第四十六轮）：允许集而非单值 —— 设备 2026-12 已随 phosh 栈对齐到**发行版官方包**
# `phosh-mobile-settings 0.59.0-1`（T88 裁决：长期基线 = 对齐发行版全量包）；只认自编 0.55.0-elden1
# 会让每日门永久假红（实测 --check MISS）。0.46（trixie 仓库版）仍不许：见上方注释的 plugins 前缀改名。
PMS_VER_OK="0.55.0-elden1 0.59.0-1"
pms_ver_ok() { # pms_ver_ok <dpkg Version> ⇒ 0 = 允许集内
	case " $PMS_VER_OK " in
		*" ${1:-} "*) [ -n "${1:-}" ] && return 0 ;;
	esac
	return 1
}
if [ -f "$PMS_DEB" ]; then
	_pv=$("${SSH[@]}" "dpkg-query -W -f='\${Version}' phosh-mobile-settings 2>/dev/null" || true)
	_pb=$("${SSH[@]}" "test -x /usr/bin/phosh-mobile-settings && echo yes" || true)
	_pd=$("${SSH[@]}" "test -f /usr/share/applications/mobi.phosh.MobileSettings.desktop && echo yes" || true)
	_pg=$("${SSH[@]}" "test -f /usr/share/glib-2.0/schemas/mobi.phosh.MobileSettings.gschema.xml && echo yes" || true)
	_ph=$("${SSH[@]}" "strings /usr/bin/phosh-mobile-settings 2>/dev/null | grep -c max-haptic-strength" || true)
	_pk=$("${SSH[@]}" "gsettings list-keys org.sigxcpu.feedbackd 2>/dev/null | grep -cx max-haptic-strength" || true)
	if [ "$MODE" = check ]; then
		pms_ver_ok "$_pv" && ok "phosh-mobile-settings 版本 = $_pv（允许集：$PMS_VER_OK）" \
			|| no "phosh-mobile-settings 版本 ${_pv:-未装}（期望 $PMS_VER_OK）⇒ 重跑本脚本"
		[ "$_pb" = yes ] && ok "二进制 /usr/bin/phosh-mobile-settings 在位" || no "/usr/bin/phosh-mobile-settings 缺"
		[ "$_pd" = yes ] && ok "应用网格入口 mobi.phosh.MobileSettings.desktop 在位" || no "MobileSettings.desktop 缺（应用网格看不到「移动设置」）"
		[ "$_pg" = yes ] && ok "gschema 件 mobi.phosh.MobileSettings 在位" || no "gschema 件缺（启动会 GLib-GIO-ERROR）"
		case "$_ph" in ''|0) no "二进制里 grep max-haptic-strength = ${_ph:-0}（Feedback 面板写入路径丢）";; *) ok "二进制含 max-haptic-strength（$_ph 处）";; esac
		case "$_pk" in ''|0) no "gsettings 缺 org.sigxcpu.feedbackd max-haptic-strength（feedbackd 降级/未装）";; *) ok "gsettings 有 max-haptic-strength 键";; esac
	else
		if ! pms_ver_ok "$_pv"; then
			"${SCP[@]}" "$PMS_DEB" "$TAB:/tmp/pms-elden.deb" \
				&& "${SSH[@]}" "dpkg -i /tmp/pms-elden.deb >/tmp/pms-install.log 2>&1 || apt-get -y -f install >>/tmp/pms-install.log 2>&1; glib-compile-schemas /usr/share/glib-2.0/schemas >/dev/null 2>&1; update-desktop-database /usr/share/applications >/dev/null 2>&1; rm -f /tmp/pms-elden.deb" \
				&& fix "已装 phosh-mobile-settings $PMS_VER" \
				|| no "装 pms 失败（看设备 /tmp/pms-install.log；回退 = apt-get remove phosh-mobile-settings）"
			_pv=$("${SSH[@]}" "dpkg-query -W -f='\${Version}' phosh-mobile-settings 2>/dev/null" || true)
		fi
		pms_ver_ok "$_pv" && ok "装完版本 = $_pv（允许集：$PMS_VER_OK）" || no "装完版本仍为 ${_pv:-缺}（期望 $PMS_VER_OK）"
	fi
	# 会话用户能看到它（Desktop 文件权限/前缀不是 root-only）；UI 是否真显示只能人眼（Screenshot 判据见 T78）
	# 注：上游 .desktop 的 `OnlyShowIn=Phosh;` 会被 desktop-file-validate 判「unregistered value」——那是上游用私有值，
	# 且正是我们要的行为（只在 Phosh 里显示）；只把它过滤掉，其余任何报错仍算 MISS。
	_rd=$("${SSH[@]}" "su -l $DEV_USER -c 'desktop-file-validate /usr/share/applications/mobi.phosh.MobileSettings.desktop 2>&1 | grep -v 'unregistered value \"Phosh\"' | head -3; echo RC=\${PIPESTATUS[0]:-0}'" || true)
	if printf '%s' "$_rd" | grep -qvE '^RC='; then
		no "MobileSettings.desktop 校验失败（$(printf '%s' "$_rd" | tr '\n' ' ' | cut -c1-200)）"
	else
		ok "MobileSettings.desktop 无致命校验错误（仅上游 OnlyShowIn=Phosh 私有值，已白名单）"
	fi
else
	no "缺 $PMS_DEB（先出件：源码与 0.55 构建配方见 phosh/archive/20261219-reports-old/pms-0.59-build-20261130.md）"
fi

echo "== 25) 语音链（Stevia 语音键 → elden-vosk-bridge → whisper，T58）=="
#   2026-11-30 三处设备侧手工改动必须能重放：① 桥件（段内 partial + 可 kill 子进程 + 默认 min(8,cpu) 线程）
#   ② user unit（ELDEN_VOSK_PARTIAL=1 / PARTIAL_MODEL=base-q8_0 / ELDEN_VOSK_MODEL=small-q8_0 / PARTIAL_INTERVAL=1.2）
#   ③ 三个模型件（终稿 small-q8_0、partial base-q8_0、对照 base-q5_1）—— 模型大件不进仓，只校验 sha。
VB_SRC=$ROOT/distro/packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge
VU_SRC=$ROOT/distro/packaging/elden-userland/extra/usr/lib/systemd/user/elden-vosk-bridge.service
VB_DST=/usr/local/bin/elden-vosk-bridge
VU_DST=/usr/lib/systemd/user/elden-vosk-bridge.service
VMD=/var/lib/elden/voice
# 期望模型 sha（父代理 2026-11-30 设备实测：small-q8_0 1670 ms / base-q8_0 577–608 ms / base-q5_1 900–963 ms）
VM_SMALL_Q8=49c8fb02b65e6049d5fa6c04f81f53b867b5ec9540406812c643f177317f779f
VM_BASE_Q8=c577b9a86e7e048a0b7eada054f4dd79a56bbfa911fbdacf900ac5b567cbb7d9
VM_BASE_Q5=422f1ae452ade6f30a004d7e5c6a43195e4433bc370bf23fac9cc591f01a8898
if [ -f "$VB_SRC" ] && [ -f "$VU_SRC" ]; then
	_vb=$(sha256sum "$VB_SRC" | cut -d' ' -f1)
	_vu=$(sha256sum "$VU_SRC" | cut -d' ' -f1)
	_rvb=$("${SSH[@]}" "sha256sum $VB_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	_rvu=$("${SSH[@]}" "sha256sum $VU_DST 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	if [ "$MODE" = check ]; then
		[ "$_rvb" = "$_vb" ] && ok "elden-vosk-bridge 与仓内一致（$VB_DST）" \
			|| no "elden-vosk-bridge 缺或与仓内不一致（设备 ${_rvb:-缺}）⇒ 重跑本脚本"
		[ "$_rvu" = "$_vu" ] && ok "elden-vosk-bridge.service 与仓内一致（含 partial 环境变量）" \
			|| no "unit 缺或与仓内不一致（设备 ${_rvu:-缺}）⇒ 重跑本脚本"
	else
		[ "$_rvb" = "$_vb" ] || { put_file "$VB_SRC" "$VB_DST" 755 && fix "已装 $VB_DST（put 两侧 sha 对齐）" || no "装 $VB_DST 失败（put 未过：旧件未被破坏）"; }
		[ "$_rvu" = "$_vu" ] || { put_file "$VU_SRC" "$VU_DST" 644 && "${SSH[@]}" "systemctl --user daemon-reload >/dev/null 2>&1 || su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID systemctl --user daemon-reload' >/dev/null 2>&1 || true" && fix "已装 $VU_DST 并 daemon-reload" || no "装 $VU_DST 失败"; }
	fi
	# ② 模型件：存在 + sha（缺哪个就把该模型补上；仓内不带 190–264 MB 二进制）
	_miss_models=""
	for _pair in "small-q8_0.bin:$VM_SMALL_Q8" "base-q5_1.bin:$VM_BASE_Q5"; do
		_mn=${_pair%%:*}; _ms=${_pair##*:}
		_rs=$("${SSH[@]}" "sha256sum $VMD/$_mn 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
		if [ "$_rs" = "$_ms" ]; then ok "模型 $VMD/$_mn sha 一致"; else _miss_models="$_miss_models $_mn"; no "模型 $VMD/$_mn 缺或 sha 不符（设备 ${_rs:-缺}）⇒ 从 kernel/cache/models/voice-20261130/ 推上去"; fi
	done
	_RBASEQ8=$("${SSH[@]}" "sha256sum $VMD/base-q8_0.bin 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	[ "$_RBASEQ8" = "$VM_BASE_Q8" ] && ok "模型 $VMD/base-q8_0.bin sha 一致（partial 用件）" \
		|| no "模型 $VMD/base-q8_0.bin 缺或 sha 不符（设备 ${_RBASEQ8:-缺}）⇒ partial 会退回 ELDEN_VOSK_MODEL 或禁用"
	# ③ 服务与配置面：active + --selftest + print-config 的四个关键值
	_st=$("${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID HOME=/home/$DEV_USER systemctl --user is-active elden-vosk-bridge'" 2>/dev/null || true)
	[ "$_st" = "active" ] && ok "elden-vosk-bridge 用户服务 active" || no "elden-vosk-bridge 用户服务非 active（现为 ${_st:-未知}）"
	_sv=$("${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID HOME=/home/$DEV_USER $VB_DST --selftest' 2>&1 | tail -1" 2>/dev/null || true)
	case "$_sv" in
		"RESULT PASS"*) ok "桥件 --selftest 绿（${_sv}）" ;;
		*) no "桥件 --selftest 红或未跑（${_sv:-无输出}）" ;;
	esac
	# 环境变量真源 = systemd unit（`--print-config` 只反映进程环境，用 su -l 跑会看不到 unit 的 Environment=）
	_pc=$("${SSH[@]}" "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID HOME=/home/$DEV_USER systemctl --user show elden-vosk-bridge -p Environment'" 2>/dev/null || true)
	for _kv in 'ELDEN_VOSK_PARTIAL=1' 'ELDEN_VOSK_MODEL=/var/lib/elden/voice/small-q8_0.bin' 'ELDEN_VOSK_PARTIAL_MODEL=/var/lib/elden/voice/base-q8_0.bin' 'ELDEN_VOSK_PARTIAL_INTERVAL=1.2'; do
		printf '%s' "$_pc" | grep -Fq "$_kv" && ok "unit Environment 含 $_kv" || no "unit Environment 缺 $_kv（unit 被改回默认？）"
	done
fi


# ---------------------------------------------------------------------------
# 26) droidloom cell「出网」保持件的**部署门**（D4/G2，2026-12-03）
#   取证 = droidloom/archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md（机制 + §12.5 安装/回退三条 + §12.6 残余风险）、
#          device/archive/20261219-reports-old/cell-net-deploy-gate-20261203.md（本节自身的口径与需上机部分）。
#   为什么要有这一节：`droidloom/scripts/droidloom-cell-net.sh` + `droidloom/scripts/systemd/droidloom-cell-net.service`
#   两件早就在仓，但**部署路径只写在报告 §12.5 的手工命令里**（`git grep -l droidloom-cell-net
#   -- scripts/` 对本节之前 = 只有那两件自身，门/部署脚本 0 命中）⇒ 与 §18 当年的「件在仓、接线丢」同形。
#   本节的**边界**（也是它与 §13/§17/§19/§20 的唯一区别）：
#     · 本节**连 `--check` 都不碰设备**——判的全部是**仓内（host 侧）**的两件：在仓非空 / 可执行位 +
#       shebang / 语法（`sh -n`、`systemd-analyze verify`）/ 语义锚点 / 脚本 `--selftest` /
#       **落位路径与 unit 内部路径逐字节一致（★本节的核心不变量）**。
#       ⇒ 设备不可达、设备被别的 agent 锁着、夜里无人值守，本节照样出结论。
#     · 本节**不写设备、不 scp、不 systemctl**：两种模式都只**打印** §12.5 那三条（唯一入口），绝不代跑。
#       原因 = unit 的 `ExecStart` 会在设备上**建/删 nft 表**（改内核态转发规则）且 `apply` 最长阻塞
#       480 s，而本脚本全程持有 device-lock ⇒ 设备写必须留在显式的设备窗里（口径同「上机先过 QEMU，
#       需要人眼/改内核态的留白天窗」）。
#   ★核心不变量为什么值得钉：unit 的 `ConditionPathExists=` 指的是**设备侧**落位路径。那个值一旦与
#     部署命令的目标路径漂开（改名 / 换目录 / 少写 .sh），systemd 只会**静默 skip** 本 unit：
#     `is-active`=inactive、`--failed` 里没有它、journal 一行错误都没有 = 又一例静默失败。
#     ⇒ 路径不写死成 bash 常量，而是从仓内 unit 里**读出来**再交叉比对（unit 改了本节才会跟着红）。
#   ★为什么用脚本自带的 `--selftest` 而不是本节自造内容哈希：它已有 92 例离线夹具（假 adb/nft/探针，
#     不碰设备、不碰内核），是「两件内容对不对」的超集；再抄一套 sha 常量只会漂移。
#   ★设备侧现态（unit 装没装 / active / nft 表 / state 文件 / DNS 探针）本节**故意不判**
#     ⇒ 逐条列在报告「需设备才能验的部分」，不由本门冒充绿。
# cn_field_paths — $1=ExecStart|ExecStop|ConditionPathExists $2=unit 全文 ⇒ 该字段引用的**设备侧**路径。
#   取值口径按字段分两档（这就是实测红出来的那条约束，不是过度设计）：
#     · ExecStart/ExecStop：`ExecStart=/bin/bash /usr/local/sbin/x.sh apply` ⇒ **丢掉第一个
#       token**（`/bin/bash` 是解释器、不是落位件）后取剩下的绝对路径；不丢就会多一个
#       `/bin/bash` 使「ExecStart == ExecStop == Condition」的三元交叉自洽判据永远假红。
#     · ConditionPathExists：它**本身**就是路径（systemd 用 `:` 分隔多个路径，不跳空格）
#       ⇒ 整值就是路径。两档共用一个函数名，靠字段名分支；改任一档都要跑下面的反例自检。
#   非零退出码不得外渗（本脚本 `set -uo pipefail` ⇒ 裸 `grep` 没命中会把空结果变成报错退出）。
cn_field_paths() {
	local cn_v
	if [ "$1" = ConditionPathExists ]; then
		cn_v=$(printf '%s\n' "$2" | tr -d '\r' \
			| sed -n 's/^[[:space:]]*ConditionPathExists=[[:space:]]*//p' \
			| tr ':' '\n' | grep '^/' | sort -u) || true
	else
		cn_v=$(printf '%s\n' "$2" | tr -d '\r' \
			| sed -n 's/^[[:space:]]*'"$1"'=[[:space:]]*//p' \
			| sed -E 's|^[[:blank:]]*[^[:blank:]]+[[:blank:]]+||' | tr ' \t' '\n' \
			| grep '^/' | sort -u) || true
	fi
	printf '%s\n' "$cn_v"
}
# cn_verdict_paths — 三字段路径交叉一致性（纯函数，$1 = 若干行「字段<TAB>路径」）：
#   rc=0 ⇔ ExecStart 集合与 ExecStop 集合**完全相同且非空**，且 ConditionPathExists 恰好就是它。
#   用「集合逐行比」而不是「paste 成一行比」：集合不等时也能给出确定答案，不靠字段出现顺序。
#   反例（必须 rc=1，见下方自检）：Condition 漂名 / Condition 缺失 / ExecStop 换件 / 字段多值。
cn_verdict_paths() {
	local es ec cond n
	es=$(printf '%s\n' "$1" | awk -F'\t' '$1=="ExecStart" && $2!=""{print $2}' | sort -u)
	ec=$(printf '%s\n' "$1" | awk -F'\t' '$1=="ExecStop" && $2!=""{print $2}' | sort -u)
	cond=$(printf '%s\n' "$1" | awk -F'\t' '$1=="ConditionPathExists" && $2!=""{print $2}' | sort -u)
	n=$(printf '%s\n' "$1" | awk -F'\t' '$1=="ConditionPathExists" && $2!=""' | wc -l)
	[ -n "$es" ] && [ "$es" = "$ec" ] && [ "$es" = "$cond" ] && [ "$n" = 1 ]
}
# cn_verdict_paths_selftest — 判据反例自检（口径同 §15 的 xf86back_judge_selftest）：
#   合成样本、纯内存、不读仓内件 ⇒ 必须 1 正例 rc=0 + 4 反例 rc=1，否则说明判据本身坏了。
cn_verdict_paths_selftest() {
	local bad=0 s exp got
	while IFS='|' read -r s exp; do
		[ -n "$s" ] || continue
		got=$(cn_verdict_paths "${s//;/$'\n'}" >/dev/null 2>&1; echo $?)
		[ "$got" = "$exp" ] || {
			printf '  FAIL 判据反例：样本=%s 期望 rc=%s 实得=%s\n' "$s" "$exp" "$got"
			bad=$((bad + 1)); }
	done <<'EOSELF'
ExecStart	/usr/local/sbin/droidloom-cell-net.sh;ExecStop	/usr/local/sbin/droidloom-cell-net.sh;ConditionPathExists	/usr/local/sbin/droidloom-cell-net.sh|0
ExecStart	/usr/local/sbin/droidloom-cell-net.sh;ExecStop	/usr/local/sbin/droidloom-cell-net.sh;ConditionPathExists	/usr/local/sbin/droidloom-cell-ne.sh|1
ExecStart	/usr/local/sbin/droidloom-cell-net.sh;ExecStop	/usr/local/sbin/droidloom-cell-net.sh|1
ExecStart	/usr/local/sbin/droidloom-cell-net.sh;ExecStop	/usr/local/bin/droidloom-cell-net.sh;ConditionPathExists	/usr/local/bin/droidloom-cell-net.sh|1
ExecStart	/usr/local/sbin/droidloom-cell-net.sh;ExecStop	/usr/local/sbin/x.sh;ConditionPathExists	/usr/local/sbin/droidloom-cell-net.sh;ConditionPathExists	/usr/local/sbin/x.sh|1
EOSELF
	echo "$bad"
}
echo "== 26) droidloom cell 出网保持件部署门（两件在仓 + 落位路径一致；**本节零设备访问**）=="
CN_JUDGE_BAD=$(cn_verdict_paths_selftest)
if [ "${CN_JUDGE_BAD:-1}" = 0 ]; then
	ok "§26 判据反例自检通过（1 正例 + 4 反例：Condition 漂名 / Condition 缺失 / ExecStop 换件 / Condition 多值）"
else
	no "§26 判据反例自检失败（$CN_JUDGE_BAD 个样本判错 ⇒ cn_verdict_paths 本身坏了，先修本节再看设备）"
fi

CN_SRC=$ROOT/droidloom/scripts/droidloom-cell-net.sh
CN_UNIT=$ROOT/droidloom/scripts/systemd/droidloom-cell-net.service
CN_REPORT=droidloom/archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md
# 落位目标**不在这里写死**：从仓内 unit 的 ConditionPathExists 读出来（下面⑤），
# unit 文件的设备目标路径只在本节第⑥条与 §12.5 的安装命令里各钉一次，两边一比就红。
CN_DST_UNIT=/etc/systemd/system/droidloom-cell-net.service
# ① 两件在仓且非空（同 device-ctl put 的 #800 源头闸：0 字节源文件落到设备上就是「静默写空」）
CN_OK=1
for _f in "$CN_SRC" "$CN_UNIT"; do
	[ -s "$_f" ] || { no "§26 缺源件或 0 字节：${_f#"$ROOT"/}（0 字节 ⇒ put 会拒绝，落到设备上就是空文件）"; CN_OK=0; }
done
if [ "$CN_OK" = 1 ]; then
	# ② 语法：`sh -n`。★脚本本体**不是** POSIX sh（`set -uo pipefail`），而部署目标 Debian trixie 的
	#    /bin/sh = dash ⇒ 这条检查的确切意义 = 「裸 `sh <件>` 不会在解析期就死」，
	#    **不等于**「无 bashism」；运行期解释器由 unit 的 `ExecStart=/bin/bash` 钉死（见⑤锚点）。
	if sh -n "$CN_SRC" 2>/tmp/elden-cn-shn.err; then
		ok "sh -n 通过：droidloom/scripts/droidloom-cell-net.sh（解析期对 dash 也安全；本体按 bash 写 = unit 用 /bin/bash 调）"
	else
		no "sh -n 不通过：droidloom/scripts/droidloom-cell-net.sh（$(head -1 /tmp/elden-cn-shn.err)）⇒ 设备上任何 \`sh $CN_DST_BIN\` 会在解析期就死"
	fi
	# ③ 可执行位 + shebang：仓内件 mode 755（= §12.5 安装命令的 `--mode 755`）；put 虽会 chmod，
	#    但「git 里就 755」才能保证设备窗之外有人直接 `./scripts/droidloom-cell-net.sh check` 也能跑。
	CN_SHEBANG=$(sed -n '1p' "$CN_SRC" | tr -d '\r')
	case "$CN_SHEBANG" in
		'#!/bin/bash') ok "脚本 shebang = $CN_SHEBANG（与 unit 的 ExecStart=/bin/bash 同一解释器）" ;;
		*) no "脚本 shebang 异常（首行=${CN_SHEBANG:-空}，期望 #!/bin/bash）⇒ 手工调用与 unit 用的解释器可能不一致" ;;
	esac
	if [ -x "$CN_SRC" ]; then
		ok "仓内件 mode=$(stat -c %a "$CN_SRC")（与 §12.5 的 --mode 755 一致）"
	else
		warn "仓内件 mode=$(stat -c %a "$CN_SRC")（期望 755）⇒ put 用 --mode 755 落位所以不阻塞设备，但 git 里的 exec 位丢了，建议 chmod 755"
	fi
	# ④ unit 语法：systemd-analyze verify（主机上有才判；没有就如实 SKIP=warn，不 no、不改退出码）。
	#    ★已知无害输出：ExecStart/ExecStop 引用的 /usr/local/sbin/droidloom-cell-net.sh 是**设备侧**路径，
	#    主机上不存在 ⇒ verify 可能报 `Command … is not executable`；本机 systemd 259 实测 rc=0（该情形
	#    不计入 rc，只有未知键/缺 ExecStart 这类才 rc=1）。换了 systemd 版本若变 rc=1，按本行口径读，
	#    **不要去改 unit 里的路径**（那是设备侧路径，本来就是对的）。
	if command -v systemd-analyze >/dev/null 2>&1; then
		if systemd-analyze verify "$CN_UNIT" >/tmp/elden-cn-verify.log 2>&1; then
			ok "systemd-analyze verify rc=0（systemd $(systemd-analyze --version 2>/dev/null | head -1 | awk '{print $2}')；主机侧可能提示设备路径不可执行，属预期）"
		else
			no "systemd-analyze verify 非 0：$(head -3 /tmp/elden-cn-verify.log | tr '\n' ' ' | cut -c1-200)（先看是否只是「设备侧路径主机上不存在」，见本节④口径）"
		fi
	else
		warn "systemd-analyze verify SKIP：主机无该命令 ⇒ unit 语法未机器校验（补判：设备上 systemd-analyze verify $CN_DST_UNIT）"
	fi
	# ⑤ unit 语义锚点（每一项都对应一次实测踩坑，理由在 unit 注释与报告 §12；「顺手删掉没用的行」= 红）：
	#    Type=oneshot + RemainAfterExit / 显式 Environment=DL_DNS_REDIRECT=1 / 等待预算 + TimeoutStartSec /
	#    **After=multi-user.target 且 Wants=ath12k-rescan.service**（18:3x 第四次重 boot 的互锁根因）/
	#    设备侧解释器 /bin/bash / Install 段。
	CN_ANCHOR_MISS=''
	CN_BODY=$(tr -d '\r' <"$CN_UNIT")
	printf '%s\n' "$CN_BODY" | grep -qx 'Type=oneshot'                || CN_ANCHOR_MISS="$CN_ANCHOR_MISS Type=oneshot"
	printf '%s\n' "$CN_BODY" | grep -qx 'RemainAfterExit=yes'         || CN_ANCHOR_MISS="$CN_ANCHOR_MISS RemainAfterExit=yes"
	printf '%s\n' "$CN_BODY" | grep -qx 'Environment=DL_DNS_REDIRECT=1' || CN_ANCHOR_MISS="$CN_ANCHOR_MISS Environment=DL_DNS_REDIRECT=1"
	printf '%s\n' "$CN_BODY" | grep -qx 'Environment=DL_WAIT_EGRESS=300' || CN_ANCHOR_MISS="$CN_ANCHOR_MISS Environment=DL_WAIT_EGRESS=300"
	printf '%s\n' "$CN_BODY" | grep -q '^TimeoutStartSec='            || CN_ANCHOR_MISS="$CN_ANCHOR_MISS TimeoutStartSec="
	printf '%s\n' "$CN_BODY" | grep -q '^After=.*multi-user.target'   || CN_ANCHOR_MISS="$CN_ANCHOR_MISS After=multi-user.target"
	printf '%s\n' "$CN_BODY" | grep -q '^Wants=.*ath12k-rescan.service' || CN_ANCHOR_MISS="$CN_ANCHOR_MISS Wants=ath12k-rescan.service"
	printf '%s\n' "$CN_BODY" | grep -q '^ExecStart=/bin/bash '        || CN_ANCHOR_MISS="$CN_ANCHOR_MISS ExecStart=/bin/bash"
	printf '%s\n' "$CN_BODY" | grep -q '^WantedBy=multi-user.target'  || CN_ANCHOR_MISS="$CN_ANCHOR_MISS WantedBy=multi-user.target"
	if [ -z "$CN_ANCHOR_MISS" ]; then
		ok "unit 语义锚点齐（oneshot+RemainAfterExit / DL_DNS_REDIRECT=1 / DL_WAIT_EGRESS=300+TimeoutStartSec / After=multi-user+Wants=ath12k-rescan / ExecStart=/bin/bash / WantedBy）"
	else
		no "unit 缺语义锚点：$CN_ANCHOR_MISS（每项对应一次实测踩坑，见 $CN_REPORT §12）"
	fi
	# ⑥ unit 内部路径自洽（★核心不变量）：ExecStart == ExecStop == ConditionPathExists，且只此一个。
	CN_DST_BIN=$(cn_field_paths ConditionPathExists "$CN_BODY" | head -1)
	CN_TRIP=$( { cn_field_paths ExecStart "$CN_BODY" | sed 's|^|ExecStart\t|'
		cn_field_paths ExecStop "$CN_BODY" | sed 's|^|ExecStop\t|'
		cn_field_paths ConditionPathExists "$CN_BODY" | sed 's|^|ConditionPathExists\t|' ; } | sed '/^[^[:blank:]]*[[:blank:]]*$/d')
	if cn_verdict_paths "$CN_TRIP"; then
		ok "unit 内部路径自洽（ExecStart == ExecStop == ConditionPathExists = ${CN_DST_BIN:-?}）"
	else
		no "unit 内部路径不自洽（$(printf '%s' "$CN_TRIP" | tr '\n' ' ' | cut -c1-200)）⇒ ConditionPathExists 与 ExecStart 漂开时 systemd **静默 skip** 本 unit（无 journal 线索）"
	fi
	# ⑦ 落位目标 == 报告 §12.5 安装命令的目标（安装命令的唯一入口 = 报告 §12.5；本节只打印不代跑）。
	#    改一边忘改另一边 = 设备上一个没人引用的文件 + 一个被静默 skip 的 unit。
	if [ -z "$CN_DST_BIN" ]; then
		no "unit 里读不到 ConditionPathExists ⇒ 无法确定脚本的设备落位路径（本节拒绝凭空猜路径）"
	elif [ "$CN_DST_BIN" != /usr/local/sbin/droidloom-cell-net.sh ]; then
		no "unit 的 ConditionPathExists=${CN_DST_BIN}（期望 /usr/local/sbin/droidloom-cell-net.sh = rootfs 的 /usr/local/sbin 口径，同 elden-start-adsp）"
	fi
	if [ -f "$ROOT/$CN_REPORT" ]; then
		_cn_src_cmd=0; _cn_unit_cmd=0
		grep -qF -- "put droidloom/scripts/droidloom-cell-net.sh $CN_DST_BIN --mode 755" "$ROOT/$CN_REPORT" && _cn_src_cmd=1
		grep -qF -- "put droidloom/scripts/systemd/droidloom-cell-net.service $CN_DST_UNIT --mode 644" "$ROOT/$CN_REPORT" && _cn_unit_cmd=1
		{ [ "$_cn_src_cmd" = 1 ] && [ "$_cn_unit_cmd" = 1 ]; } \
			&& ok "落位目标与 $CN_REPORT §12.5 的安装命令逐字一致（脚本 ${CN_DST_BIN:-?} --mode 755、unit $CN_DST_UNIT --mode 644）" \
			|| no "落位目标与 $CN_REPORT §12.5 不一致（脚本命令命中=${_cn_src_cmd}/unit 命令命中=${_cn_unit_cmd}）⇒ 一边改了另一边没改 = 静默 skip"
		grep -qE 'systemctl daemon-reload.*systemctl (enable --now|restart) droidloom-cell-net' "$ROOT/$CN_REPORT" \
			&& ok "设备窗第三条（daemon-reload + enable --now/restart）在 $CN_REPORT §12.5 有唯一入口 ⇒ 本节可直接引用" \
			|| no "$CN_REPORT §12.5 缺「daemon-reload + enable --now/restart」那条 ⇒ 本节给不出可复制的启用步骤"
	else
		no "缺 $CN_REPORT（§12.5 的安装/回退命令唯一入口；本节拒绝凭空打印安装命令）"
	fi
	# ⑧ 内容自检：跑脚本自带的离线夹具（假 adb/nft/探针 ⇒ **不碰设备、不碰内核、不建 nft 表**）。
	#    --selftest 自带 hermetic 隔离（2026-12-19）：不吃调用方 DL_* 控制变量，夹具默认预算
	#    30s/poll 1s ⇒ 本节直接裸调即可（原先传 DL_WAIT_EGRESS=1 会把未显式设预算的用例压到 1s，
	#    高负载下随机红；报告 reports/artifacts/selftest-flake-20261219/）。
	if [ -x "$CN_SRC" ]; then
		if timeout -k 5 240 "$CN_SRC" --selftest >/tmp/elden-cn-selftest.log 2>&1; then
			ok "脚本 --selftest 绿（$(grep -c '✓' /tmp/elden-cn-selftest.log) 通过 / $(grep -c '✗' /tmp/elden-cn-selftest.log) 失败；假 adb/nft 夹具，零设备访问）"
		else
			no "脚本 --selftest 红 ⇒ $(grep -E '✗|SELFTEST FAIL' /tmp/elden-cn-selftest.log | head -2 | tr '\n' ' ' | cut -c1-200)（内容坏了 ⇒ 部署它没有意义，先修两件再谈落位）"
		fi
	else
		no "脚本不可执行 ⇒ 无法跑 --selftest（chmod 755 droidloom/scripts/droidloom-cell-net.sh）"
	fi
fi
# ⑨ 设备窗三条：**只打印、绝不执行**（两种模式都一样，本节零设备写）。
printf '  INFO  设备窗三条（唯一入口 = %s §12.5；本节不代跑：unit 的 ExecStart 会建/删 nft 表，apply 最长阻塞 480 s）：\n' "$CN_REPORT"
printf '        ① device/scripts/device-ctl put droidloom/scripts/droidloom-cell-net.sh %s --mode 755\n' "${CN_DST_BIN:-/usr/local/sbin/droidloom-cell-net.sh}"
printf '        ② device/scripts/device-ctl put droidloom/scripts/systemd/droidloom-cell-net.service %s --mode 644 --owner root:root\n' "$CN_DST_UNIT"
printf '        ③ ssh root@192.168.7.1 '"'"'systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service && systemctl status droidloom-cell-net.service --no-pager | head -8'"'"'\n'
printf '        首跑判据 = active (exited) + 日志「裸 IP 探针 2/2 绿」+ 表 ip dl_dns_redirect 的 dnat 目标 + /run/droidloom-cell-net.state 首行 OK（尾行 CHECK 可能 red，见 §12.6）\n'
printf '        回退一条 = systemctl disable --now droidloom-cell-net.service && rm -f %s && systemctl daemon-reload（残留表另删：nft delete table ip dl_dns_redirect）\n' "$CN_DST_UNIT"
printf '        本节**不判**（需上机）：unit 是否已装/active、nft 表与 dnat 目标、state 文件、DNS 探针红绿、换网时 [skip] 行为、真 reboot 后的时序（§12.6 残余风险 1/2/3）\n'

echo "== 27) audio share 客户端常驻 + wireplumber 冷起自愈四件（清单·判据 = kernel/audio/reports/audio-share-and-sync-prep-20261219.md §A）=="
# 为什么有本节（2026-12-19）：12-18/19 重建 forky/sid 新根后，audio-share 客户端**整件丢失**
#（`as-client-deploy.sh --check` = 10 MISS：包/as-client/GUI/.desktop/图标/user unit/config.json 全无）
# 且冷起自愈四件（wait-alsa-card-ready + drop-in + selfheal 脚本 + unit）也全缺；两条都没有任何收敛门判。
# 本节只**调用既有幂等入口**（不复制它们的逻辑）：
#   · device/scripts/as-client-deploy.sh          —— 10 项体检（--check）/ 建 deb + dpkg -i + 写 config + enable 起服务
#   · kernel/audio/scripts/deploy-wireplumber-alsa-wait.sh —— 四件落位 + enable（--verify-only 自带判据）
# 不写死 `~/forks` 路径：建件真源回落规则在 as-client-deploy.sh 里（现役真源 = distro/rootfs/debian/audio-share/），
# 可用 AS_DEB=<deb> / FORK_DIR=<fork> 覆盖。
AS_DEPLOY=$ROOT/device/scripts/as-client-deploy.sh
AS_HEAL_DEPLOY=$ROOT/kernel/audio/scripts/deploy-wireplumber-alsa-wait.sh
# 自愈四件（真源 = 仓内；落位路径 = deploy-wireplumber-alsa-wait.sh 头注口径，是 /usr/local/sbin 不是 bin）
AS_HEAL_SRC=("$ROOT/kernel/audio/scripts/wait-alsa-card-ready.sh" "$ROOT/kernel/audio/scripts/wireplumber-alsa-selfheal.sh" "$ROOT/kernel/audio/scripts/systemd/wireplumber-alsa-wait.conf" "$ROOT/kernel/audio/scripts/systemd/wireplumber-alsa-selfheal.service")
AS_HEAL_DST=(/usr/local/sbin/wait-alsa-card-ready.sh /usr/local/sbin/wireplumber-alsa-selfheal.sh /etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf /etc/systemd/user/wireplumber-alsa-selfheal.service)
AS_HEAL_SHA=($(sha256sum "${AS_HEAL_SRC[@]}" | awk '{print $1}'))
AS_HEAL_MISS=0
for _i in 0 1 2 3; do
	_d=${AS_HEAL_DST[$_i]}
	_dev=$("${SSH[@]}" "sha256sum $_d 2>/dev/null | cut -d' ' -f1" 2>/dev/null || true)
	[ "$_dev" = "${AS_HEAL_SHA[$_i]:-}" ] || AS_HEAL_MISS=$((AS_HEAL_MISS + 1))
done
AS_HEAL_EN=$("${SSH[@]}" "runuser -u $DEV_USER -- env XDG_RUNTIME_DIR=/run/user/$DEV_UID systemctl --user is-enabled wireplumber-alsa-selfheal.service 2>/dev/null" 2>/dev/null || true)
AS_CHECK_OUT=$(bash "$AS_DEPLOY" --check 2>&1 || true)
AS_MISS=$( ( printf '%s\n' "$AS_CHECK_OUT" | grep -c '^MISS' ) || true )
AS_MISS=${AS_MISS:-0}
if [ "$MODE" = check ]; then
	if [ "$AS_MISS" -eq 0 ]; then
		ok "audio-share 客户端体检 0 MISS（as-client-deploy.sh --check：包/as-client/GUI/.desktop/图标/user unit/config/active/连接日志/pw-cat 流）"
	else
		no "audio-share 客户端体检 $AS_MISS MISS ⇒ $(printf '%s\n' "$AS_CHECK_OUT" | grep '^MISS' | head -3 | tr '\n' ';' | cut -c1-220)（修：bash device/scripts/as-client-deploy.sh）"
	fi
	[ "$AS_HEAL_MISS" -eq 0 ] && ok "wireplumber 冷起自愈四件与仓内一致（wait-alsa-card-ready / selfheal 脚本 / drop-in / unit）" \
		|| no "wireplumber 冷起自愈缺件或与仓内不一致（$AS_HEAL_MISS/4 件）⇒ 修：bash kernel/audio/scripts/deploy-wireplumber-alsa-wait.sh"
	[ "$AS_HEAL_EN" = enabled ] && ok "wireplumber-alsa-selfheal.service is-enabled=enabled" \
		|| no "wireplumber-alsa-selfheal.service 未 enabled（${AS_HEAL_EN:-未知}）⇒ 修：bash kernel/audio/scripts/deploy-wireplumber-alsa-wait.sh"
else
	if [ "$AS_MISS" -eq 0 ]; then
		ok "audio-share 客户端体检 0 MISS（无需重装）"
	elif bash "$AS_DEPLOY" >/tmp/dds-as-deploy.log 2>&1; then
		_as2=$( ( bash "$AS_DEPLOY" --check 2>&1 | grep -c '^MISS' ) || true)
		[ "${_as2:-0}" -eq 0 ] && fix "audio-share 客户端已装回（as-client-deploy.sh；装前 $AS_MISS MISS 归 0）" \
			|| no "装回后仍有 ${_as2:-?} MISS（/tmp/dds-as-deploy.log）"
	else
		no "as-client-deploy.sh 失败（/tmp/dds-as-deploy.log；建件真源缺就查 distro/rootfs/debian/audio-share/ 或用 FORK_DIR=/AS_DEB= 覆盖）"
	fi
	if [ "$AS_HEAL_MISS" -ne 0 ] || [ "$AS_HEAL_EN" != enabled ]; then
		if bash "$AS_HEAL_DEPLOY" >/tmp/dds-as-selfheal.log 2>&1; then
			fix "wireplumber 自愈四件已装回并 enable（deploy-wireplumber-alsa-wait.sh；第 5 步会 restart wireplumber）"
		else
			no "deploy-wireplumber-alsa-wait.sh 失败（/tmp/dds-as-selfheal.log）"
		fi
	else
		ok "wireplumber 冷起自愈四件与仓内一致 + unit enabled（无需重装）"
	fi
fi

echo "== 28) 持久化显示/电源状态日志（elden-display-state timer + journald drop-in） =="
# 2026-12-27 部署：30 s 采样 /var/lib/elden/display-state.tsv（17 列），journald 保留上限 2G/256 文件/2week。
# 判据五件：脚本 sha 对齐 / service+timer 在 / timer enabled+active / TSV 存在且每行 17 列 / drop-in sha 对齐。
DS_SCRIPT_SRC=$ROOT/kernel/power/scripts/elden-display-state.sh
DS_SERVICE_SRC=$ROOT/distro/rootfs/debian/units-extra/elden-display-state.service
DS_TIMER_SRC=$ROOT/distro/rootfs/debian/units-extra/elden-display-state.timer
DS_CONF_SRC=$ROOT/distro/rootfs/debian/systemd/journald.conf.d/journal-persist-elden.conf
DS_SHA_LOCAL=$(sha256sum "$DS_SCRIPT_SRC" 2>/dev/null | awk '{print $1}')
DS_CONF_SHA=$(sha256sum "$DS_CONF_SRC" 2>/dev/null | awk '{print $1}')
DS_SHA_DEV=$("${SSH[@]}" 'sha256sum /usr/local/sbin/elden-display-state.sh 2>/dev/null | awk "{print \$1}"' 2>/dev/null || true)
DS_CONF_DEV=$("${SSH[@]}" 'sha256sum /etc/systemd/journald.conf.d/journal-persist-elden.conf 2>/dev/null | awk "{print \$1}"' 2>/dev/null || true)
DS_STATE=$("${SSH[@]}" 'c=0
[ -f /etc/systemd/system/elden-display-state.service ] || c=$((c+1))
[ -f /etc/systemd/system/elden-display-state.timer ] || c=$((c+1))
[ "$(systemctl is-enabled elden-display-state.timer 2>/dev/null)" = enabled ] || c=$((c+1))
[ "$(systemctl is-active elden-display-state.timer 2>/dev/null)" = active ] || c=$((c+1))
[ -s /var/lib/elden/display-state.tsv ] || c=$((c+1))
[ -z "$(awk -F"\t" "NF!=17" /var/lib/elden/display-state.tsv 2>/dev/null)" ] || c=$((c+1))
echo $c' 2>/dev/null || echo 9)
if [ "${DS_STATE:-9}" = 0 ] && [ -n "$DS_SHA_LOCAL" ] && [ "$DS_SHA_DEV" = "$DS_SHA_LOCAL" ] && [ "$DS_CONF_DEV" = "$DS_CONF_SHA" ]; then
	ok "display-state 采样器就绪（timer active，TSV 17 列，脚本/drop-in sha 与仓内一致）"
elif [ "$MODE" = check ]; then
	no "display-state 未就绪（缺件数=$DS_STATE，脚本 sha 设备=${DS_SHA_DEV:-无} 仓内=${DS_SHA_LOCAL:-无}，drop-in sha 设备=${DS_CONF_DEV:-无} 仓内=${DS_CONF_SHA:-无}）"
else
	put_file "$DS_SCRIPT_SRC" /usr/local/sbin/elden-display-state.sh 755 \
	&& put_file "$DS_SERVICE_SRC" /etc/systemd/system/elden-display-state.service 644 \
	&& put_file "$DS_TIMER_SRC" /etc/systemd/system/elden-display-state.timer 644 \
	&& put_file "$DS_CONF_SRC" /etc/systemd/journald.conf.d/journal-persist-elden.conf 644 || no "display-state 落件失败"
	"${SSH[@]}" 'set -e
systemctl daemon-reload
systemctl enable --now elden-display-state.timer >/dev/null 2>&1
/bin/sh /usr/local/sbin/elden-display-state.sh tick
systemctl restart systemd-journald' \
		&& fix "display-state 已装（timer enabled+active，已采首行，journald 已重启）" || no "display-state 安装失败"
fi

echo
if [ "$WARN" -gt 0 ]; then echo "提醒: $WARN 条 WARN（不影响达标判定与退出码；多为需人看的代理判据）"; fi
if [ "$missing" -eq 0 ]; then echo "结果: 达标（MISS=0）"; exit 0; fi
echo "结果: 未达标（MISS=$missing）"; exit 1
