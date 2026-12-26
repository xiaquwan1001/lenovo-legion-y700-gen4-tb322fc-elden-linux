#!/bin/bash
# denial-rootfs-build.sh — build Debian 13 (trixie) arm64 rootfs with Denial mobile shell + vk212 overlay,
# then emit an ext4 image directly writable via qdl (LUN0 linux17 @LBA 73277435).
# Runs as root via pi-root run-script (root copy).
# Usage: denial-rootfs-build.sh [all|build|postinstall|image] [--background]
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
MODE=${1:-all}
if [ "${2:-}" = "--background" ]; then
	LOG_DIR=$ROOT/device/out/denial-rootfs
	mkdir -p "$LOG_DIR"
	LOG=$LOG_DIR/build.log
	echo "=== started $(date -Is) mode=$MODE ===" > "$LOG"
	setsid nohup bash "$0" "$MODE" >>"$LOG" 2>&1 </dev/null &
	echo "started pid=$! log=$LOG"
	exit 0
fi
[ "$(id -u)" = 0 ] || { echo "need root" >&2; exit 2; }
LOG_DIR=$ROOT/device/out/denial-rootfs
R=/opt/elden/denial-rootfs
STAGE=$ROOT/device/out/stage-debian
APTLIST=$LOG_DIR/apt-list-denial.txt
REPO=$ROOT
say() { printf '[denial-rootfs %s] %s\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '[denial-rootfs] FATAL %s\n' "$*" >&2; exit 1; }

# chown(2) 会清掉非目录文件的 SUID/SGID 位与 security.capability（即使是 root 对同主同组 chown，
# 2026-12-19 在设备上实测：`chown root:root` 后 4755 → 0755）。对已有 distro/rootfs/overlay 做 chown 时，
# 先快照 s 位模式与 file caps，chown 后再原样恢复。
chown_keep_bits() {
	local owner=$1 dir=$2 snap capsnap mode p caps line
	snap=$(mktemp) || return 1
	capsnap=$(mktemp) || { rm -f "$snap"; return 1; }
	find "$dir" -xdev ! -type l -perm /6000 -printf '%m\t%p\0' > "$snap" 2>/dev/null || true
	getcap -r "$dir" 2>/dev/null > "$capsnap" || true
	if ! chown -R "$owner" "$dir"; then rm -f "$snap" "$capsnap"; return 1; fi
	while IFS=$'\t' read -r -d '' mode p; do
		[ -e "$p" ] && chmod "$mode" "$p" 2>/dev/null || true
	done < "$snap"
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		p=${line% *}; caps=${line##* }
		[ -e "$p" ] && setcap "$caps" "$p" 2>/dev/null || true
	done < "$capsnap"
	rm -f "$snap" "$capsnap"
}

do_build() {
	local from=${1:-0}
	say "stage build: debootstrap trixie + apt install $(grep -c . "$APTLIST") pkgs (from=$from)"
	# build-rootfs rsync --keep-dirlinks hits ELOOP on /lib symlink with host rsync 3.5;
	# merge overlay lib/ into usr/lib/ so target /lib symlink is never in the rsync path.
	local SM=$LOG_DIR/stage-merged
	rm -rf "$SM"; mkdir -p "$SM"
	rsync -a "$STAGE/" "$SM/" || die "stage copy failed"
	if [ -d "$SM/lib" ]; then
		mkdir -p "$SM/usr/lib"
		cp -a "$SM/lib/." "$SM/usr/lib/" || die "merge lib failed"
		rm -rf "$SM/lib"
	fi
	chown_keep_bits root:root "$SM" || die "chown stage failed"
	# /init truth = distro/initramfs/init (MANIFEST files/init is stale)
	cp -a "$ROOT/distro/initramfs/init" "$SM/init" || die "copy init failed"
	# drop build symlink pointing at host kernel tree (fails build gate)
	find "$SM/usr/lib/modules" -maxdepth 2 -name build -type l -delete 2>/dev/null || true
	export SUITE=trixie MIRROR=https://mirrors.ustc.edu.cn/debian ROOTDIR=$R STAGE=$SM \
	       APTLIST=$APTLIST ROOTSPEC=LABEL=linux SKIP_DESKTOP=0 GATE_MIN=1 OUT=$LOG_DIR \
	       SSH_PUB=/home/xuqianhui/.ssh/id_rsa.pub
	unset IMG_MIB
	bash "$ROOT/distro/rootfs/debian/build-rootfs.sh" --from="$from" || die "build-rootfs failed"
}

do_postinstall() {
	say "stage postinstall"
	[ -x "$R/bin/sh" ] || die "rootfs missing at $R"
	local _m=()
	cleanup() {
		local d
		for d in proc sys dev/pts dev; do umount "$R/$d" 2>/dev/null || true; done
	}
	trap cleanup EXIT
	local m
	for m in proc sys dev dev/pts; do
		mkdir -p "$R/$m"
		mountpoint -q "$R/$m" || { mount --bind "/$m" "$R/$m" && _m+=("$R/$m"); }
	done
	cp -f /etc/resolv.conf "$R/etc/resolv.conf"

	# Denial repo key + sources
	mkdir -p "$R/etc/apt/keyrings" "$R/etc/apt/sources.list.d"
	curl -fsSL --max-time 30 https://packages.denialwm.org/denial-repo-key.asc -o "$R/etc/apt/keyrings/denial.asc" || die "key download failed"
	local fpr
	fpr=$(gpg --show-keys --with-colons "$R/etc/apt/keyrings/denial.asc" | awk -F: '$1=="fpr"{print $10; exit}')
	[ "$fpr" = "AE4108FA5E91E26BE0EE331E0F5B3AD16E023091" ] || die "key fingerprint mismatch: $fpr"
	cat > "$R/etc/apt/sources.list" <<EOF
deb https://mirrors.ustc.edu.cn/debian trixie main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian trixie-updates main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian trixie-backports main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian-security trixie-security main contrib non-free non-free-firmware
EOF
	cat > "$R/etc/apt/sources.list.d/denial.sources" <<EOF
Types: deb
URIs: https://packages.denialwm.org/apt
Suites: trixie
Components: main
Architectures: arm64
Signed-By: /etc/apt/keyrings/denial.asc
EOF

	say "chroot apt: denial + mesa 26.1.6 (trixie-backports)"
	chroot "$R" /bin/sh -c '
		set -e
		export DEBIAN_FRONTEND=noninteractive
		apt-get update -qq
		apt-get install -y -qq --no-install-recommends denial
		apt-get install -y -qq --no-install-recommends -t trixie-backports \
			mesa-libgallium libgl1-mesa-dri libegl-mesa0 libglx-mesa0 libgbm1 \
			mesa-vulkan-drivers libglapi-mesa libosmesa6
		apt-get clean
	' || die "apt install denial/mesa failed"

	# overlay extras not copied by stage.sh
	say "extra userland scripts/units"
	[ -d "$REPO/distro/packaging/elden-userland/extra/usr" ] && cp -a "$REPO/distro/packaging/elden-userland/extra/usr/." "$R/usr/"
	[ -d "$REPO/distro/packaging/elden-userland/extra/etc" ] && cp -a "$REPO/distro/packaging/elden-userland/extra/etc/." "$R/etc/"
	install -m 755 "$REPO/Android/scripts/fix-ab-mark-successful.sh" "$R/usr/local/sbin/ab-mark-successful"
	install -m 755 "$REPO/hostnet/scripts/elden-time-baseline.sh" "$R/usr/local/sbin/elden-time-baseline.sh"
	install -m 755 "$REPO/kernel/power/scripts/suspend-resource-sample.sh" "$R/usr/local/sbin/suspend-resource-sample.sh"
	# greetd stop hook (stage.sh only installs hooks/*.pre; missing .stop logs 203/EXEC)
	if [ -f "$REPO/distro/packaging/elden-userland/out/units/hooks/greetd.stop" ]; then
		install -m 755 "$REPO/distro/packaging/elden-userland/out/units/hooks/greetd.stop" "$R/usr/local/libexec/elden/greetd.stop"
	fi
	# audio UCM + WirePlumber wait/selfheal + haptics (2026-12-18：重建根实测这些 overlay 之外件会丢)
	mkdir -p "$R/usr/share/alsa/ucm2/Qualcomm/sm8750/Lenovo-Y700-Gen4" \
		"$R/usr/share/alsa/ucm2/conf.d/sm8750" \
		"$R/etc/systemd/user/wireplumber.service.d" \
		"$R/usr/local/bin" \
		"$R/home/xuqianhui1001/.config/systemd/user/default.target.wants"
	install -m 644 "$REPO/kernel/audio/scripts/audio-ucm/HiFi.conf" "$R/usr/share/alsa/ucm2/Qualcomm/sm8750/Lenovo-Y700-Gen4/HiFi.conf"
	install -m 644 "$REPO/kernel/audio/scripts/audio-ucm/Lenovo-Y700-Gen4.conf" "$R/usr/share/alsa/ucm2/conf.d/sm8750/Lenovo-Y700-Gen4.conf"
	install -m 755 "$REPO/kernel/audio/scripts/wait-alsa-card-ready.sh" "$R/usr/local/sbin/wait-alsa-card-ready.sh"
	install -m 644 "$REPO/kernel/audio/scripts/systemd/wireplumber-alsa-wait.conf" "$R/etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf"
	install -m 755 "$REPO/kernel/audio/scripts/wireplumber-alsa-selfheal.sh" "$R/usr/local/sbin/wireplumber-alsa-selfheal.sh"
	install -m 644 "$REPO/kernel/audio/scripts/systemd/wireplumber-alsa-selfheal.service" "$R/etc/systemd/user/wireplumber-alsa-selfheal.service"
	ln -sfn /etc/systemd/user/wireplumber-alsa-selfheal.service \
		"$R/home/xuqianhui1001/.config/systemd/user/default.target.wants/wireplumber-alsa-selfheal.service"
	[ -x "$REPO/device/out/hapticd/elden-hapticd" ] && install -m 755 "$REPO/device/out/hapticd/elden-hapticd" "$R/usr/local/bin/elden-hapticd"
	[ -x "$REPO/device/out/ffrumble/ffrumble" ] && install -m 755 "$REPO/device/out/ffrumble/ffrumble" "$R/usr/local/bin/ffrumble"
	rm -f "$R/etc/systemd/system/elden-hapticd.service"

	# Denial session wrapper + greetd config
	say "write Denial session wrapper + greetd config"
	cat > "$R/usr/local/sbin/elden-session-denial" <<'EOS'
#!/bin/sh
# greetd session target: Denial mobile shell for xuqianhui1001.
export LIBSEAT_BACKEND=seatd
export XDG_CURRENT_DESKTOP=Denial
export XDG_SESSION_DESKTOP=denial
export XDG_SESSION_TYPE=wayland
export GDK_BACKEND=wayland
export MOZ_ENABLE_WAYLAND=1
export QT_QPA_PLATFORM="wayland;xcb"
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
unset GTK_IM_MODULE 2>/dev/null || true
export MESA_EXTENSION_OVERRIDE="-EGL_EXT_image_dma_buf_import_modifiers${MESA_EXTENSION_OVERRIDE:+ $MESA_EXTENSION_OVERRIDE}"
export GSK_RENDERER=gl
[ -n "$XDG_RUNTIME_DIR" ] || export XDG_RUNTIME_DIR=/run/user/$(id -u)
mkdir -p "$XDG_RUNTIME_DIR" 2>/dev/null || true
chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true
exec /usr/bin/denial-session --no-sim-pin
EOS
	chmod 755 "$R/usr/local/sbin/elden-session-denial"
	cat > "$R/etc/greetd/config.toml" <<'EOS'
# /etc/greetd/config.toml — appliance auto-login xuqianhui1001 -> Denial mobile shell
[terminal]
vt = 7

[initial_session]
command = "/usr/local/sbin/elden-session-denial"
user = "xuqianhui1001"

[default_session]
command = "/usr/local/sbin/elden-session-denial"
user = "xuqianhui1001"
EOS
	mkdir -p "$R/etc/denial"
	cat > "$R/etc/denial/session.conf" <<'EOS'
# Denial machine configuration — mobile shell profile
export DENIAL_SHELL_PROFILE=mobile
export DENIAL_NO_SIM_PIN=1
export DENIAL_DISPLAY_WAIT=30
# Adreno 830 + Mesa 26.1.6: default Stagecraft/Vulkan path segfaults right after Impeller init
# (deniald exit 139 -> greetd respawn loop); GLES path (NO_VULKAN) runs stable.
export DENIAL_NO_VULKAN=1
EOS

	# usb0-host-route + DNS (from deploy-desktop-shell §7)
	say "usb0-host-route + resolved DNS"
	# 主机地址由设备侧 udhcpd 租约分配（.2-.20 池，实测出现 .3/.9 两种）⇒ 动态发现，不写死 .3。
	cat > "$R/usr/local/sbin/usb0-host-route.sh" <<'EOS'
#!/bin/sh
set -u
HOST=${HOST:-}
DEV=${DEV:-usb0}
INTERVAL=${INTERVAL:-15}

probe() { ping -c1 -W1 "$1" >/dev/null 2>&1; }

find_host() {
	if [ -n "$HOST" ] && probe "$HOST"; then printf '%s\n' "$HOST"; return 0; fi
	for cand in $(ip neigh show dev "$DEV" 2>/dev/null | awk '/^192\.168\.7\./{print $1}'); do
		probe "$cand" && { printf '%s\n' "$cand"; return 0; }
	done
	if [ -r /run/udhcpd.leases ]; then
		for cand in $(awk '{for(i=1;i<=NF;i++) if ($i ~ /^192\.168\.7\.[0-9]+$/) print $i}' /run/udhcpd.leases 2>/dev/null | sort -u); do
			probe "$cand" && { printf '%s\n' "$cand"; return 0; }
		done
	fi
	i=2
	while [ "$i" -le 20 ]; do
		probe "192.168.7.$i" && { printf '%s\n' "192.168.7.$i"; return 0; }
		i=$((i + 1))
	done
	return 1
}

while :; do
	if ! ip route show default 2>/dev/null | grep -q .; then
		gw=$(find_host || true)
		if [ -n "$gw" ] && ip -4 addr show "$DEV" 2>/dev/null | grep -q "inet "; then
			# metric 700: WiFi(DHCP metric 600) 优先；USB 只作宿主可达时的兜底
			ip route replace default via "$gw" dev "$DEV" metric 700 && echo "[usb0-route] default via $gw dev $DEV metric 700"
			if [ -x /usr/local/sbin/time-sync.sh ]; then
				setsid /usr/local/sbin/time-sync.sh >/dev/null 2>&1 &
			fi
		fi
	fi
	sleep "$INTERVAL"
done
EOS
	chmod 755 "$R/usr/local/sbin/usb0-host-route.sh"
	cat > "$R/etc/systemd/system/usb0-host-route.service" <<'EOS'
[Unit]
Description=USB-NCM host default route (auto-discovered), self-healing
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
	mkdir -p "$R/etc/systemd/resolved.conf.d"
	cat > "$R/etc/systemd/resolved.conf.d/99-usb-dns.conf" <<'EOS'
[Resolve]
DNS=223.5.5.5 202.38.64.18
FallbackDNS=1.1.1.1
EOS

	# user home / keys / groups
	say "fix user home, ssh keys, groups"
	local U=xuqianhui1001
	mkdir -p "$R/home/$U/.ssh" "$R/home/$U/.config" "$R/home/$U/.local/share"
	[ -f "$R/root/.ssh/authorized_keys" ] && install -m 600 "$R/root/.ssh/authorized_keys" "$R/home/$U/.ssh/authorized_keys"
	chown -R 1001:1001 "$R/home/$U"
	chmod 700 "$R/home/$U/.ssh"
	chroot "$R" usermod -aG sudo,video,render,audio,input,plugdev,netdev,bluetooth "$U" >/dev/null 2>&1 || true
	chroot "$R" usermod -p '' "$U" >/dev/null 2>&1 || true
	mkdir -p "$R/etc/sudoers.d"
	cat > "$R/etc/sudoers.d/90-elden-desktop" <<EOF2
# elden desktop user: greetd autologin + no password account => NOPASSWD
$U ALL=(ALL:ALL) NOPASSWD: ALL
EOF2
	chmod 440 "$R/etc/sudoers.d/90-elden-desktop"

	# enable units offline
	say "enable units"
	local u
	for u in ssh.service greetd.service qbootctl.service systemd-udevd.service usb0-host-route.service ab-mark-successful.service elden-time-baseline.service elden-sensorproxy-sync.service; do
		systemctl --root="$R" enable "$u" >/dev/null 2>&1 || echo "[denial-rootfs] WARN enable $u failed"
	done
	ln -sfn /usr/lib/systemd/system/greetd.service "$R/etc/systemd/system/display-manager.service"

	# 非 root ping：Debian 靠 linux-sysctl-defaults 提供 ping_group_range；本根未装该包，直接落 sysctl.d
	mkdir -p "$R/etc/sysctl.d"
	printf 'net.ipv4.ping_group_range = 0 2147483647\n' > "$R/etc/sysctl.d/99-elden-ping.conf"

	# drop host-specific state
	rm -f "$R/etc/elden-soft-render"
	chroot "$R" /bin/sh -c 'rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/* /tmp/* /var/tmp/*' || true
	sync
	cleanup; trap - EXIT
}

do_fixown() {
	say "fix ownership: overlay uid/gid 1000 -> root:root (keep suid/sgid/caps and system groups)"
	[ -d "$R" ] || die "rootfs missing"
	# 不能 `chown -R root:root "$R"`：会让 sudo/su/passwd/... 的 s 位全丢、清掉 gst-ptp-helper 的
	# file caps，还会盖掉 shadow/mail/messagebus/_ssh/systemd-journal 等系统属组。
	# 只修宿主 overlay 带进来的 uid/gid 1000；先快照全树 s 位与 caps，修完恢复。
	local snap capsnap mode p caps line
	snap=$(mktemp) || die "mktemp failed"
	capsnap=$(mktemp) || die "mktemp failed"
	find "$R" -xdev ! -type l -perm /6000 -printf '%m\t%p\0' > "$snap" 2>/dev/null || true
	getcap -r "$R" 2>/dev/null > "$capsnap" || true
	local -a bad=()
	while IFS= read -r -d '' p; do bad+=("$p"); done < <(
		find "$R" -xdev -path "$R/home" -prune -o \( -uid 1000 -o -gid 1000 \) -print0 2>/dev/null
	)
	if [ "${#bad[@]}" -gt 0 ]; then
		chown root:root "${bad[@]}" || { rm -f "$snap" "$capsnap"; die "chown root files failed"; }
	fi
	if [ -d "$R/home/xuqianhui1001" ]; then chown -R 1001:1001 "$R/home/xuqianhui1001" || true; fi
	# keep user-owned runtime dir if any
	[ -d "$R/var/lib/elden-sensors-registry" ] && chown 1001:1001 "$R/var/lib/elden-sensors-registry" || true
	while IFS=$'\t' read -r -d '' mode p; do
		[ -e "$p" ] && chmod "$mode" "$p" 2>/dev/null || true
	done < "$snap"
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		p=${line% *}; caps=${line##* }
		[ -e "$p" ] && setcap "$caps" "$p" 2>/dev/null || true
	done < "$capsnap"
	rm -f "$snap" "$capsnap"
}

do_image() {
	say "stage image"
	local d
	for d in proc sys dev/pts dev; do umount "$R/$d" 2>/dev/null || true; done
	# 门：出镜像前核 setuid/setgid 与关键属组/模式（2026-12-19 实测被 chown 清过一轮）
	local _bad=0 _spec _wm _wu _wg _rel _uid _gid _gm _gu _gg
	uid_of() { awk -F: -v n="$1" '$1==n{print $3; exit}' "$R/etc/passwd"; }
	gid_of() { awk -F: -v n="$1" '$1==n{print $3; exit}' "$R/etc/group"; }
	for _spec in \
		"4755 root root usr/bin/sudo" \
		"4755 root root usr/bin/su" \
		"4755 root root usr/bin/passwd" \
		"4755 root root usr/bin/mount" \
		"4755 root root usr/bin/umount" \
		"4755 root root usr/bin/chsh" \
		"4755 root root usr/bin/chfn" \
		"4755 root root usr/bin/gpasswd" \
		"4755 root root usr/bin/newgrp" \
		"4755 root root usr/bin/fusermount3" \
		"4755 root root usr/libexec/lxc/lxc-user-nic" \
		"4755 root root usr/lib/polkit-1/polkit-agent-helper-1" \
		"4755 root root usr/lib/openssh/ssh-keysign" \
		"4754 root messagebus usr/lib/dbus-1.0/dbus-daemon-launch-helper" \
		"2755 root shadow usr/bin/chage" \
		"2755 root shadow usr/bin/expiry" \
		"2755 root shadow usr/sbin/unix_chkpwd" \
		"2755 root _ssh usr/bin/ssh-agent" \
		"640 root shadow etc/shadow" \
		"2775 root mail var/mail"; do
		read -r _wm _wu _wg _rel <<<"$_spec"
		[ -e "$R/$_rel" ] || continue
		_uid=$(uid_of "$_wu"); _gid=$(gid_of "$_wg")
		read -r _gm _gu _gg <<<"$(stat -c '%a %u %g' "$R/$_rel")"
		if [ "$_gm" != "$_wm" ] || [ "$_gu" != "$_uid" ] || [ "$_gg" != "$_gid" ]; then
			echo "[denial-rootfs] GATE-FAIL $_rel: $_gm $_gu:$_gg != $_wm $_uid:$_gid ($_wu:$_wg)" >&2
			_bad=$((_bad + 1))
		fi
	done
	[ "$_bad" = 0 ] || die "rootfs 属性门失败（$_bad 项）：查是否有 chown/rsync 吃掉 setuid/setgid/属组"
	local used_mb img_mb img
	used_mb=$(du -sm --exclude=proc --exclude=sys --exclude=dev "$R" | cut -f1)
	# headroom 2 GiB, round up to 1 GiB, min 6 GiB
	img_mb=$(( (used_mb + 2048 + 1023) / 1024 * 1024 ))
	[ "$img_mb" -lt 6144 ] && img_mb=6144
	img=$LOG_DIR/rootfs-denial-trixie-$(date -u +%Y%m%d).ext4.img
	rm -f "$img"
	command -v mke2fs >/dev/null || die "mke2fs missing"
	mke2fs -q -t ext4 -b 4096 -L linux -d "$R" "$img" "${img_mb}M" || die "mke2fs failed (img_mb=$img_mb used=$used_mb)"
	e2fsck -fy "$img" 2>&1 | tail -3
	sha256sum "$img" > "$img.sha256"
	chown xuqianhui:xuqianhui "$img" "$img.sha256"
	say "image=$img size=${img_mb}MiB used=${used_mb}MiB sha=$(cut -c1-16 "$img.sha256")"
}

case "$MODE" in
	build) do_build 0 ;;
	resume) do_build 4 ;;
	postinstall) do_postinstall ;;
	fixown) do_fixown ;;
	image) do_image ;;
	all) do_build 0; do_postinstall; do_fixown; do_image ;;
	resumeall) do_build 4; do_postinstall; do_fixown; do_image ;;
	finish) do_fixown; do_image ;;
	*) die "unknown mode $MODE" ;;
esac
say "done mode=$MODE"
