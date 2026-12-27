#!/bin/bash
# stage.sh — 组装 Debian/Mobian 目标根的 **overlay 树**（`out/stage-debian/`），免 root、可重复
#
# 它把「换发行版时我们自己要加的东西」全部落成**一棵可直接 rsync 到目标根上的树**：
#   1. 固件：`out/debian/elden-firmware_<ver>_all.deb` 解包（/lib/firmware + /usr/share/qcom）
#   2. 模块树：`out/modstage-<vk>/lib/modules/<UTS>` + `depmod -b`（无需 chroot/root）
#   3. 用户态：`packaging/elden-userland/MANIFEST.tsv` 里 repo_src != "-" 的行（脚本/配置/二进制）
#   4. systemd 单元：`packaging/elden-userland/out/units/systemd/*.service`
#   5. 发行版单元覆盖（drop-in）：hexagonrpcd（SSC 传感器入口，见下）
#   6. `/init` + `/etc/elden-init-mode=systemd`（pre-systemd 恢复通道，见 init 注释）
#
# 为什么是 overlay 而不是完整 rootfs：完整 rootfs 要 root（chroot 里跑 dpkg），
# 而 overlay 的全部内容都能免 root 组装+门禁。完整 rootfs 由 `--rootfs` 走 sudo 那条路（未实现）。
#
# 用法：
#   bash rootfs/debian/stage.sh                 # 全量组装 + 全部门禁
#   bash rootfs/debian/stage.sh --check         # 只跑门禁（要求已组装过）
#   VER=<deb 版本> MODSTAGE=device/out/modstage-<vk> UTS=... bash distro/rootfs/debian/stage.sh
#
# 门禁（任一 FAIL 即 rc=1）：
#   A 固件：deb 内 `sm8750` 的 DT 固件名全在（复用 elden-firmware 的门禁）+ 传感器 DSP 树在
#   B 模块：每条 3 个抽样 `.ko` 的 vermagic **逐字等于** UTS；`modules.dep` 非空且无 "not found"
#   C 用户态：MANIFEST 每行 sha256 与 files/ 副本一致（与 verify.sh 同源判据）
#   D 单元：systemd-analyze verify 全绿；单元里不得出现 `rc-service`/`apk`（跨 init 污染）
#   E 语义红线：qbootctl 默认 enable、greetd 有 Restart、wifi-scan <180s、hapticd amp=255
#   F 初始化：/init 可 `sh -n`；`/etc/elden-init-mode` = systemd；init 里三个模式分支齐全
#   G 单元启用状态 / H 单元依赖名可解析 / I 磁盘根 /init 工具链（防「root 被判不完整」）
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../.." && pwd)
ROOT=$REPO/distro
DEVROOT=$REPO/device
CHROOT=${CHROOT:-/opt/elden/arm64-sid}            # 依赖闭包模拟根（minbase，含 build-essential）
# PKGROOT = 「包自带的二进制」去哪查：chroot 是依赖模拟根，**不含** greetd/qbootctl 这些
# 只在目标根里才有的包；真正的 833 包完整根在 /opt/elden/mobian-rootfs（T18 产物）。
PKGROOT=${PKGROOT:-/opt/elden/mobian-rootfs}
[ -d "$PKGROOT" ] || PKGROOT=$CHROOT
STAGE=${STAGE:-$DEVROOT/out/stage-debian}
if [ -z "${MODSTAGE:-}" ]; then
	MODSTAGE=$(ls -dt "$DEVROOT"/out/modstage-* 2>/dev/null | head -1)
fi
MODSTAGE=${MODSTAGE:-$DEVROOT/out/modstage-<vk>}
UNITS=$ROOT/packaging/elden-userland/out/units/systemd
HOOKS=$ROOT/packaging/elden-userland/hooks
OVERRIDES=$HERE/overrides.tsv                        # 有意改写的 MANIFEST 路径（见文件头）
MANIFEST=$ROOT/packaging/elden-userland/MANIFEST.tsv
USERLAND=$ROOT/packaging/elden-userland
QCOM_ROOT=/usr/share/qcom/sm8750/LENOVO/TB322FC

MODE=all
for a in "$@"; do case "$a" in
	--check) MODE=check ;;
	-h|--help) sed -n '2,26p' "$0"; exit 0 ;;
	*) echo "未知参数 $a" >&2; exit 2 ;;
esac; done

fail=0; warn=0
ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; fail=$((fail+1)); }
warnf(){ printf '  WARN  %s\n' "$*"; warn=$((warn+1)); }
sec()  { printf '\n[%s]\n' "$*"; }
die()  { printf 'FATAL  %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- 选版本/UTS
UTS=${UTS:-$(ls -1 "$MODSTAGE/lib/modules" 2>/dev/null | head -1)}
[ -n "${UTS:-}" ] || die "找不到模块树：$MODSTAGE/lib/modules/*（先跑 scripts/build-kernel.sh / modules_install）"
DEB=${DEB:-$(ls -1t "$DEVROOT"/out/debian/elden-firmware_*.deb 2>/dev/null | head -1)}
[ -n "${DEB:-}" ] || die "找不到固件 deb：out/debian/elden-firmware_*.deb（先跑 rootfs/debian/elden-firmware/build.sh --all）"

printf 'stage   : %s\n' "${STAGE#$DEVROOT/}"
printf 'modules : %s\n' "${MODSTAGE#$DEVROOT/}/lib/modules/$UTS"
printf 'firmware: %s\n' "${DEB#$DEVROOT/}"

# ---------------------------------------------------------------- 组装
if [ "$MODE" != check ]; then
	sec "组装 overlay"
	rm -rf "$STAGE"
	mkdir -p "$STAGE"

	printf '  1/6 固件 deb 解包\n'
	dpkg-deb -x "$DEB" "$STAGE" || die "dpkg-deb -x 失败"

	printf '  2/6 模块树 + depmod -b（免 root）\n'
	mkdir -p "$STAGE/lib/modules"
	rsync -a "$MODSTAGE/lib/modules/$UTS" "$STAGE/lib/modules/" || die "rsync 模块树失败"
	depmod -b "$STAGE" "$UTS" || die "depmod -b 失败"

	printf '  3/6 用户态文件（MANIFEST）\n'
	while IFS=$'\t' read -r dst kind sha size mode repo_src; do
		[ "$dst" = dst ] && continue
		[ -n "${dst:-}" ] || continue
		[ "${repo_src:-}" = - ] && continue          # 设备侧 ELF：迁移时用 sources.tsv 的 host 产物
		case "$kind" in
			openrc-initd|locald) continue ;;           # Debian 侧不需要 OpenRC/local.d
		esac
		src="$USERLAND/$repo_src"
		[ -f "$src" ] || { bad "MANIFEST 副本缺失: $repo_src"; continue; }
		install -D -m "${mode:-644}" "$src" "$STAGE$dst" || bad "install 失败: $dst"
	done < "$MANIFEST"

	printf '  4/6 systemd 单元\n'
	mkdir -p "$STAGE/usr/lib/systemd/system"
	for u in "$UNITS"/*.service; do
		install -D -m 644 "$u" "$STAGE/usr/lib/systemd/system/$(basename "$u")"
	done

	# 4d/6 额外手写单元（`rootfs/debian/units-extra/`，不走 render.py）
	# 为什么单独一条路：render.py 的 class 只有 longrun/oneshot/shutdown，没有「timer 对」语义；
	# T9 采样器 = timer + oneshot 两枚单元（2026-11-21 补：重建根后 T9 采样器整个消失，
	# /var/lib/elden 不存 ⇒ 「没数据」看起来像「还没到下结论的时候」，实际是资产丢了）。
	_extra=$HERE/units-extra
	if [ -d "$_extra" ]; then
		_ne=0
		for u in "$_extra"/*; do
			[ -f "$u" ] || continue
			install -D -m 644 "$u" "$STAGE/usr/lib/systemd/system/$(basename "$u")"
			_ne=$((_ne + 1))
		done
		# 默认启用的 timer：建 timers.target.wants 软链（与 systemctl enable 等价、可离线做）
		for t in "$_extra"/*.timer; do
			[ -f "$t" ] || continue
			_bn=$(basename "$t")
			mkdir -p "$STAGE/etc/systemd/system/timers.target.wants"
			ln -sfn "/usr/lib/systemd/system/$_bn" "$STAGE/etc/systemd/system/timers.target.wants/$_bn"
		done
		# 4e/6 额外手写 **service** 的启用软链（2026-11-21 加）
		# 为何（daily-linux-deploy 复核）：4d 只给 *.timer 建 wants 软链，
		# `units-extra/*.service` 会「装了但不启用」—— ab-mark-successful.service 就是这样静默失效的。
		# 口径 = 只按单元自己的 `WantedBy=` 走（没声明的不凭空启用）。
		_ns=0
		for s in "$_extra"/*.service; do
			[ -f "$s" ] || continue
			_bn=$(basename "$s")
			for _tgt in $(sed -n 's/^WantedBy=//p' "$s" | tr ' ' '\n' | sed '/^$/d'); do
				mkdir -p "$STAGE/etc/systemd/system/$_tgt.wants"
				ln -sfn "/usr/lib/systemd/system/$_bn" "$STAGE/etc/systemd/system/$_tgt.wants/$_bn"
				_ns=$((_ns + 1))
			done
		done
		ok "额外手写单元: $_ne 个（含 timer 启用软链）→ /usr/lib/systemd/system/"
		[ "$_ns" -gt 0 ] && ok "额外手写 service 启用软链: $_ns 条（按各单元 WantedBy=）"
	fi

	# 4b/6 启动前置 hook（ExecStartPre 的目标文件）
	# 为什么必须有这一步（2026-10-26 Debian 根实测）：render.py 把 hooks/<svc>.pre 的**内容**
	# 内联进 OpenRC initd（Alpine 侧不用额外文件），但系统给 systemd 渲染的是
	# `ExecStartPre=/usr/local/libexec/elden/<svc>.pre` —— 那个文件此前**没有人安装**
	# ⇒ greetd / elden-hapticd / net-selfheal / wifi-scan-refresh 全是 status=203/EXEC，
	# 现象 = 系统起来了但**没有桌面**（greetd 起不来）。
	mkdir -p "$STAGE/usr/local/libexec/elden"
	nhook=0
	for h in "$HOOKS"/*.pre; do
		[ -f "$h" ] || continue
		dest="$STAGE/usr/local/libexec/elden/$(basename "$h")"
		mkdir -p "$(dirname "$dest")"
		# ⚠️ hook 文件本体是**片段**（无 shebang）——它被 render.py 内联进 OpenRC initd 的函数体。
		# 作为 systemd 的 ExecStartPre 独立脚本时必须自带 shebang，否则 execve → ENOEXEC
		# → systemd 报 `status=203/EXEC`，与"文件不存在"长得一模一样（2026-10-26 实测踩到）。
		if head -n1 "$h" | grep -q '^#!'; then
			cat "$h" > "$dest"
		else
			{ echo '#!/bin/sh'; cat "$h"; } > "$dest"
		fi
		chmod 755 "$dest"
		nhook=$((nhook+1))
	done
	ok "启动前置 hook: $nhook 个 → /usr/local/libexec/elden/"

	# 4b/6b 停止 hook（ExecStop 的目标文件，如 greetd.stop）
	# 2026-12-26 修复：此前只安装 hooks/*.pre，导致 render.py 渲染的
	# ExecStop=-/usr/local/libexec/elden/greetd.stop 实际是空操作（文件不存在），
	# greetd 只能靠 TimeoutStopSec=5 兜底（实测仍是 Failed with result 'timeout'）。
	# 与 *.pre 同理：片段可能无 shebang，安装时补齐；有 shebang 则原样保留。
	nstop=0
	for h in "$HOOKS"/*.stop; do
		[ -f "$h" ] || continue
		dest="$STAGE/usr/local/libexec/elden/$(basename "$h")"
		mkdir -p "$(dirname "$dest")"
		if head -n1 "$h" | grep -q '^#!'; then
			cat "$h" > "$dest"
		else
			{ echo '#!/bin/sh'; cat "$h"; } > "$dest"
		fi
		chmod 755 "$dest"
		nstop=$((nstop+1))
	done
	ok "停止 hook: $nstop 个 → /usr/local/libexec/elden/"

	# 4b/6c 关机停等上限（2026-12-26 从 12-08 设备侧修法回收到可重建打包链）：
	# gnome-session-init-worker 不响应 SIGTERM ⇒ session-c1.scope 默认卡 DefaultTimeoutStopSec=90s。
	# 三个 drop-in 一起装：system 默认 15s + user 默认 15s + user@ 服务上限 20s（Debian 包内是 120s）。
	for _f in /etc/systemd/system.conf.d/99-elden-timeout.conf \
	          /etc/systemd/user.conf.d/99-elden-timeout.conf \
	          /etc/systemd/system/user@.service.d/99-elden-faststop.conf; do
		[ -f "$STAGE$_f" ] || bad "缺关机超时配置 $_f（MANIFEST 未铺出？）"
	done
	grep -q '^DefaultTimeoutStopSec=15s$' "$STAGE/etc/systemd/system.conf.d/99-elden-timeout.conf" \
		&& ok "关机超时上限：system DefaultTimeoutStopSec=15s" \
		|| bad "system.conf.d 缺 DefaultTimeoutStopSec=15s（或行内注释让解析回落 90s）"

	# 4c/6 Debian 专属覆盖：greetd 的 greeter 与 appliance 模式冲突
	# 为什么：Debian 包 `greetd-phrog` 装了
	#   /usr/lib/systemd/system/greetd.service.d/phrog.conf
	# 把 ExecStart 改成 `--config /etc/greetd/phrog.toml`（图形登录界面 phrog）。
	# 本项目是 appliance：auto-login xuqianhui1001 → phosh（/etc/greetd/config.toml 的
	# initial_session）。不覆盖就会**只停在登录界面**（实测：phoc 带 `--session=phrog` 起来，
	# 没有 phosh）。/etc 下的 drop-in 优先级高于 /usr/lib，且必须先用空 `ExecStart=` 清列表。
	mkdir -p "$STAGE/etc/systemd/system/greetd.service.d"
	cat > "$STAGE/etc/systemd/system/greetd.service.d/zz-elden.conf" <<-EOF
	# GENERATED by rootfs/debian/stage.sh — DO NOT EDIT
	# 覆盖 Debian `greetd-phrog` 包的 phrog.conf（把 ExecStart 指向图形 greeter）。
	[Service]
	ExecStart=
	ExecStart=/usr/sbin/greetd --config /etc/greetd/config.toml
	EOF
	# EnvironmentFile 不吃 shell 的 `export` 前缀（会打 "Ignoring invalid environment assignment"
	# 然后**整条变量丢失**）——而 OpenRC 侧用 `. 文件` 读同一份，非 export 又传不进子进程。
	# ⇒ Debian 侧单独写一份不含 export 的（这里在 MANIFEST 铺设之后写，故按顺序覆盖）。
	install -d -m 755 "$STAGE/etc/conf.d"
	cat > "$STAGE/etc/conf.d/greetd" <<-EOF
	# GENERATED by rootfs/debian/stage.sh — DO NOT EDIT
	# 与 Alpine 的 /etc/conf.d/greetd 同义，但**不带 export**（systemd EnvironmentFile 语法）。
	LIBSEAT_BACKEND=seatd
	EOF
	ok "greetd 覆盖：phrog drop-in 失效 + EnvironmentFile 去 export"


	# 4c/6b journald 保留上限 drop-in（2026-12-27）：默认 SystemMaxFiles=100 被 RTC 归零轮转触顶，
	# 旧 boot journal 被清空 ⇒ 跨夜 DPMS 取证丢失。命名必须排在 journal-max-retention.conf 之后。
	if [ -d "$HERE/systemd/journald.conf.d" ]; then
		mkdir -p "$STAGE/etc/systemd/journald.conf.d"
		for _j in "$HERE/systemd/journald.conf.d"/*.conf; do
			[ -f "$_j" ] || continue
			install -D -m 644 "$_j" "$STAGE/etc/systemd/journald.conf.d/$(basename "$_j")"
		done
		ok "journald drop-in: $(ls "$HERE/systemd/journald.conf.d"/*.conf 2>/dev/null | wc -l) 个 → /etc/systemd/journald.conf.d/"
	fi

	# usb0 lifeline 的 DHCP 配置。为什么值得放进 overlay（2026-10-26 实测）：
	#   缺它 ⇒ /init 只能回落到 /run 里的内联配置（也能用），但更关键的是**主机侧拿不到地址**时
	#   人会以为"USB 网卡坏了"。内容与 Alpine 侧一致：**不发默认网关**（发了宿主机就把上网
	#   流量丢给平板）。Debian 的 busybox 有 udhcpd applet 但没有符号链接，由 /init 的
	#   usb0_dhcp() 回退调用（见 initramfs/init）。
	cat > "$STAGE/etc/udhcpd.conf" <<-EOF
	# GENERATED by rootfs/debian/stage.sh — DO NOT EDIT
	# usb0 上的 DHCP：只发地址，不发默认网关（否则宿主上网流量会走进平板）
	start 192.168.7.2
	end 192.168.7.20
	interface usb0
	lease_file /run/udhcpd.leases
	option subnet 255.255.255.0
	option lease 86400
	EOF
	ok "usb0 DHCP 配置：/etc/udhcpd.conf（无默认网关）"

	# accounts-daemon：开机竞态导致的 226/NAMESPACE（2026-10-26 实测）
	#   accounts-daemon.service: Failed to set up mount namespacing: /run/systemd/seats: No such file or directory
	#   status=226/NAMESPACE
	# `/run/systemd/seats` 由 **systemd-logind** 创建，而 Debian 的 accounts-daemon 单元只写
	# `After=nss-user-lookup.target systemd-tmpfiles-setup.service` ⇒ 与 logind 无先后关系，
	# 冷起时抢先 ⇒ 命名空间绑定失败。加 drop-in 排到 logind 之后，并允许它重试。
	mkdir -p "$STAGE/etc/systemd/system/accounts-daemon.service.d"
	cat > "$STAGE/etc/systemd/system/accounts-daemon.service.d/zz-elden.conf" <<-EOF
	# GENERATED by rootfs/debian/stage.sh — DO NOT EDIT
	# /run/systemd/seats 由 logind 创建；不排到它之后就会 226/NAMESPACE（挂载命名空间绑定失败）。
	[Unit]
	After=systemd-logind.service
	Wants=systemd-logind.service
	[Service]
	Restart=on-failure
	RestartSec=3
	EOF
	ok "accounts-daemon 排到 logind 之后（修 226/NAMESPACE 冷起竞态）"

	# 4d/6 hexagonrpcd 的服务根路径映射（SSC 传感器链）
	# 为什么（2026-10-26 实测）：hexagonrpcd `-R <root>` 提供文件服务，但 **SSC 固件在 DSP 侧
	# 请求的是 Android 绝对路径** `/vendor/etc/sensors/config/*.json` 与
	# `/mnt/vendor/persist/sensors/registry`（前者只读、后者要可写）。我们的固件包把同一批文件
	# 放在 `$QCOM_ROOT/sensors/{config,registry}` ⇒ 在 served root 里补两条**相对/绝对符号链接**
	# 就够，不必复制 800 KB 配置，也不必伪造整套 /vendor 树。
	# 效果：hexagonrpcd 从「起来就退出」变成 `active`（常驻），iio-sensor-proxy 能看到传感器。
	mkdir -p "$STAGE$QCOM_ROOT/vendor/etc/sensors" \
	         "$STAGE$QCOM_ROOT/mnt/vendor/persist/sensors" \
	         "$STAGE/var/lib/elden-sensors-registry"
	ln -sfn ../../../sensors/config \
		"$STAGE$QCOM_ROOT/vendor/etc/sensors/config"
	ln -sfn /var/lib/elden-sensors-registry \
		"$STAGE$QCOM_ROOT/mnt/vendor/persist/sensors/registry"
	ok "hexagonrpcd 根映射：/vendor/etc/sensors/config + persist registry（可写）"

	printf '  5/6 hexagonrpcd drop-in（SSC 传感器入口）\n'
	# 为什么是 drop-in 而不是自建 unit / 自建包：
	#   Debian 的 hexagonrpcd 0.4.0 **没有** hexagonrpcd-adsp-sensorspd 二进制；
	#   同一个 /usr/bin/hexagonrpcd 用 `-s` 就是 attach sensorspd，路径用 -R 指到
	#   /usr/share/qcom/sm8750/LENOVO/TB322FC（本仓库 elden-firmware 包提供）。
	#   ¥ 变量名/默认值取自包内 /usr/share/doc/hexagonrpcd/README.Debian（实测）。
	mkdir -p "$STAGE/etc/systemd/system/hexagonrpcd.service.d"
	# 别名：这是**必要**的，不是美化。render.py 把 services.tsv 的 `iio-sensor-proxy after
	# hexagonrpcd-adsp-sensorspd` 渲染成 `After=hexagonrpcd-adsp-sensorspd.service`，而 Debian
	# 侧根本没这个单元名（只有 hexagonrpcd.service）—— 不加别名就是「依赖静默失效」，
	# 与本项目已踩过的 `Requires=localmount` 同一类（render.py 注释里的那段）。
	ln -sfn /usr/lib/systemd/system/hexagonrpcd.service \
		"$STAGE/etc/systemd/system/hexagonrpcd-adsp-sensorspd.service"
	# ⚠️ P0-2（2026-11-20）：hexagonrpcd **不 enable，改 mask**。此前这里建
	# default.target.wants 链接预启用；但 `-s` attach ADSP sensorspd 实测硬崩整机
	# （无 Oops/pstore，journal 截断，~1 min 自动回 Linux，PITFALLS #692），#694 掉电链
	# 顶上来的就是它（高置信）。设备侧已 `systemd.mask=` 救援 + mask 兜底
	# （/etc/systemd/system/hexagonrpcd.service -> /dev/null）；构建期同义：
	# 包也不再装（pkgmap.tsv drop 行 + apt-list 门禁），这里无条件落 mask，
	# 即使依赖把它带进来也起不来。drop-in/别名保留：等崩因定位后恢复只差删一条 symlink。
	mkdir -p "$STAGE/etc/systemd/system"
	ln -sfn /dev/null "$STAGE/etc/systemd/system/hexagonrpcd.service"
	ok "已 mask: hexagonrpcd.service（attach ADSP 硬崩，PITFALLS #692/#694）"
	# upower：**电量显示的整条链**。驱动侧 `qcom-battmgr-bat` 一直有（sysfs capacity/status 正常），
	# 但 phosh 顶栏的电量走 UPower over D-Bus ⇒ 包不在就完全没有电量 UI（2026-10-26 实测）。
	# Debian 的 upower.service 是 D-Bus 激活型，postinst **不会** enable；这里显式挂进
	# graphical.target.wants（目标根里的单元文件由包提供，overlay 只建链接，systemd 允许目标稍后出现）。
	mkdir -p "$STAGE/etc/systemd/system/graphical.target.wants"
	ln -sfn /usr/lib/systemd/system/upower.service \
		"$STAGE/etc/systemd/system/graphical.target.wants/upower.service"
	# 第二个别名：`elogind.service` → `systemd-logind.service`。
	# services.tsv 给 greetd 写的是 `after seatd elogind`（Alpine 侧真是 elogind），
	# 渲染成 `After=elogind.service`；Debian 侧 logind 由 systemd 提供（systemd-logind.service）
	# ⇒ 不给别名就又是一条「依赖静默失效」（gate H 实测抓到，2026-10-26）。
	ln -sfn /usr/lib/systemd/system/systemd-logind.service \
		"$STAGE/etc/systemd/system/elogind.service"
	cat > "$STAGE/etc/systemd/system/hexagonrpcd.service.d/elden.conf" <<-EOF
	# GENERATED by rootfs/debian/stage.sh — DO NOT EDIT
	# 语义真源：packaging/elden-userland/services.tsv 的 hexagonrpcd-adsp-sensorspd 行
	# Alpine 侧等价物：/etc/init.d/hexagonrpcd-adsp-sensorspd
	#   command_args="-f /dev/fastrpc-adsp -d adsp -s" + -R \$hexagonrpcd_fw_dir
	[Service]
	Environment=hexagonrpcd_device=/dev/fastrpc-adsp
	Environment=hexagonrpcd_dsp=adsp
	Environment=hexagonrpcd_extra=-s
	Environment=hexagonrpcd_fw_dir=$QCOM_ROOT
	# Debian 包的单元默认把沙箱拧到最紧：`RestrictAddressFamilies=none`（任何 socket 都不许建）
	# + `PrivateNetwork=yes`。hexagonrpcd 必须建 **AF_QIPCRTR** socket 才能和 ADSP 上的 SSC 说话
	# ⇒ 不改就是「服务起不来 / 立刻退出」（2026-10-26 实测）。
	RestrictAddressFamilies=AF_UNIX AF_NETLINK AF_QIPCRTR AF_INET AF_INET6
	PrivateNetwork=no
	# 传感器注册表/固件不在 Android 的 /mnt/vendor 与 /vendor 下（那是 stock Android 路径）
	Environment=hexagonrpcd_registry_dir=$QCOM_ROOT/sensors
	EOF

	printf '  6/7 init 模式标记\n'
	install -D -m 755 "$USERLAND/files/init" "$STAGE/init"
	mkdir -p "$STAGE/etc"
	printf 'systemd\n' > "$STAGE/etc/elden-init-mode"

	printf '  7/7 离线 enable 单元（systemctl --root，不需 root）\n'
	# 为什么不用“装完再 systemctl enable”：目标根里的首次启动就可能因为 qbootctl 未启用
	# 而让 AB 槽 retry 递减（PITFALLS #181，~7 次开机卡 fastboot）。把启用状态直接烘进 overlay，
	# 就不依赖“人在场记住跑 enable”这一步。
	enabled=0
	# ⚠️ 不能用 `IFS=$'\t' read` 直接读 services.tsv：tab 是 **IFS whitespace**，
	# 连续两个 tab（空列，如 before 列为空）会被当成**一个**分隔符吃掉 ⇒ 字段错位、
	# 取到空的 enabled（2026-10-26 实测：13 个该启用的单元只 enable 了 1 个）。
	# 与 check-pkgmap.sh 同一个坑：先用 awk 换成分隔符 \x1f 再 read。
	# （注意 awk 必须写 `{$1=$1; print}`：裸 `print` 直接输出 $0，OFS 不生效。）
	while IFS=$'\x1f' read -r name init class desc exec args env log respawn need after before wantedby en; do
		[ "${en:-0}" = 1 ] || continue
		[ "${init:-}" = package ] && continue  # 单元由 Debian 包自带，由包自己的 postinst 启用
		[ -f "$STAGE/usr/lib/systemd/system/$name.service" ] || continue
		systemctl --root="$STAGE" enable "$name.service" >/dev/null 2>&1 </dev/null \
			&& enabled=$((enabled+1)) || bad "systemctl --root enable 失败: $name"
	done < <(awk -F'\t' 'BEGIN{OFS="\x1f"} !/^#/ && NF {$1=$1; print}' "$USERLAND/services.tsv")
	ok "已烘入 enable: $enabled 个单元"

	# Waydroid 有自己的 `waydroid-net.sh`（建 waydroid0 网桥 + dnsmasq）；Debian 的 lxc-net 在本机
	# **必然失败**（`ip6tables ... Could not fetch rule set generation id`，2026-10-26/27 两次实测），
	# 失败单元会污染启动判定。用 **mask**（symlink → /dev/null）连 D-Bus 激活也挡掉；
	# 单元文件由 `lxc-net` 包提供（不在 stage 里），所以**无条件**建 mask —— 指向 /dev/null 的
	# 悬空 symlink 对 systemd 也是合法 mask。
	mkdir -p "$STAGE/etc/systemd/system"
	ln -sfn /dev/null "$STAGE/etc/systemd/system/lxc-net.service"
	ok "已 mask: lxc-net.service（Waydroid 自带 waydroid0，无需 lxc-net）"

	# P0-2（2026-11-20）危险单元构建期 mask（device 侧同义清单 = scripts/deploy-desktop-shell.sh STUCK_UNITS）：
	#   droid-juicer      死循环 + kill -9 无效，live 停它 ~40 s 整机掉电（PITFALLS #693/#694）
	#   plymouth-quit-wait plymouthd 退不掉 ⇒ boot 永不完结（#693）；我们没有 splash 需求
	# 这批单元**不在任何基线清单里**（repo grep 零命中），是依赖/现场带入的 ⇒ 不装拦不住，
	# 必须在 stage 里 mask 落盘（/dev/null 悬空 symlink 对不存在的单元也合法，幂等无害）。
	# ⚠️ 只 mask、不 rm 包文件：masked 单元首启 `systemctl is-enabled` = masked，
	# `is-active` = inactive，queue 不会被它们卡住。
	_nu=0
	for _u in droid-juicer plymouth-start plymouth-quit plymouth-quit-wait plymouth-switch-root; do
		ln -sfn /dev/null "$STAGE/etc/systemd/system/$_u.service" && _nu=$((_nu+1))
	done
	ok "已 mask 危险单元 ${_nu}/5（droid-juicer + plymouth×4，PITFALLS #692/#693/#694）"
fi

# ---------------------------------------------------------------- 门禁
have_path() { # have_path <root> <name> —— 八个标准 bin 目录里找可执行名
	for _d in usr/local/sbin usr/local/bin usr/sbin usr/bin sbin bin; do
		[ -e "$1/$_d/$2" ] && return 0
	done
	return 1
}
sec "A. 固件（DT 名 + 传感器 DSP 树）"
# 复用 elden-firmware 的 DTS 门禁：它自带「每条 firmware-name 都要在」的逻辑，这里只做包内复核。
# 注意：**不要**写 `dpkg-deb -c | grep -q` —— grep -q 提前关闭管道会让 tar 吃 SIGPIPE，
# 在 `set -o pipefail` 下把「文件其实在」误判成 FAIL（本项已踩：2026-10-26）。
# 先把清单落到临时文件再 grep。
DEB_LIST=$(mktemp); dpkg-deb -c "$DEB" > "$DEB_LIST" 2>/dev/null || die "dpkg-deb -c 失败"
trap 'rm -f "$DEB_LIST"' EXIT
for must in lib/firmware/qcom/sm8750/adsp.mdt \
            lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin;
 do
	if grep -qF "./$must" "$DEB_LIST"; then ok "包内: $must"
	else bad "包内缺 $must"; fi
done
for must in sns_reg.conf config registry; do
	if [ -e "$STAGE$QCOM_ROOT/sensors/$must" ]; then ok "传感器 DSP: sensors/$must"
	else bad "传感器 DSP 缺 sensors/$must（SSC 传感器链必死）"; fi
done

sec "B. 模块树（vermagic / modules.dep）"
if [ -d "$STAGE/lib/modules/$UTS" ]; then ok "模块树在: lib/modules/$UTS（$(find "$STAGE/lib/modules/$UTS" -name '*.ko' | wc -l) 个 .ko）"
else bad "模块树缺失: lib/modules/$UTS"; fi
n=0
while read -r ko; do
	[ -n "$ko" ] || continue
	vm=$(modinfo -F vermagic "$ko" 2>/dev/null | awk '{print $1}')
	if [ "$vm" = "$UTS" ]; then ok "vermagic 逐字: $(basename "$ko")"
	else bad "vermagic 不符: $(basename "$ko") → '$vm' ≠ '$UTS'"; fi
	n=$((n+1))
done < <(find "$STAGE/lib/modules/$UTS" -name 'ath12k.ko' -o -name 'snd-q6apm.ko' -o -name 'novatek-nvt36xxx-spi.ko' 2>/dev/null | head -3)
[ "$n" -gt 0 ] || warnf "抽到 0 个 .ko 做 vermagic 比对（驱动名变了？）"
if [ -s "$STAGE/lib/modules/$UTS/modules.dep" ]; then
	if grep -q "not found" "$STAGE/lib/modules/$UTS/modules.dep"; then bad "modules.dep 有 not found 依赖"
	else ok "modules.dep 非空且无 not found"; fi
else bad "modules.dep 缺失/为空（depmod 没跑？）"; fi

sec "C. 用户态清单自洽（MANIFEST sha）"
nc=0; novr=0
while IFS=$'\t' read -r dst kind sha size mode repo_src; do
	[ "$dst" = dst ] && continue
	[ -n "${dst:-}" ] || continue
	[ "${repo_src:-}" = - ] && continue
	case "$kind" in openrc-initd|locald) continue ;; esac
	[ -f "$STAGE$dst" ] || { bad "overlay 缺 $dst"; continue; }
	# 有意覆盖（overrides.tsv）的路径不比对 sha：那正是"内容本就该不同"的地方。
	if [ -f "$OVERRIDES" ] && awk -F'\t' -v p="$dst" '$1==p{found=1} END{exit !found}' "$OVERRIDES"; then
		novr=$((novr+1)); continue
	fi
	got=$(sha256sum "$STAGE$dst" | cut -d' ' -f1)
	[ "$got" = "$sha" ] && nc=$((nc+1)) || bad "$dst sha 不符（$got ≠ $sha）"
done < "$MANIFEST"
[ "$nc" -gt 0 ] && ok "$nc 个文件 sha 一致"
[ "$novr" -gt 0 ] && ok "$novr 个文件按 rootfs/debian/overrides.tsv 有意改写（Debian 侧不同内容）"

sec "D. systemd 单元（结构 + 跨 init 污染）"
have_verify=0; command -v systemd-analyze >/dev/null && have_verify=1
for u in "$STAGE"/usr/lib/systemd/system/*.service; do
	b=$(basename "$u")
	if grep -qE '\b(rc-service|rc-update|apk)\b' "$u"; then bad "$b 含 OpenRC/apk 调用（跨 init 污染）"; fi
	if [ "$have_verify" = 1 ]; then
		# 过滤三类**预期**噪声（overlay 不是完整根，故 ExecStart 目标大多不在主机上）：
		#   · "Command /usr/... is not executable" —— 目标根才有那个二进制（greetd/qbootctl/自研脚本）
		#   · "Unit ... not found" / "Failed to ..." —— 依赖单元由 Debian 包提供（dbus/NetworkManager…）
		# 只留真正的语法/键错误（如 Unknown key / Invalid ...）
		out=$(systemd-analyze verify "$u" 2>&1 \
			| grep -vE "is not executable|Failed to (load|find|resolve)|not found|could not be found" || true)
		[ -z "$out" ] || bad "$b systemd-analyze verify: $(echo "$out" | head -2 | tr '\n' ' ')"
	fi
done
nunits=$(ls "$STAGE"/usr/lib/systemd/system/*.service 2>/dev/null | wc -l)
ok "$nunits 个单元已核（systemd-analyze=$have_verify）"
# D2：单元引用的**绝对路径可执行文件**必须真的在（overlay ∪ Debian chroot）。
# 为什么单列（2026-10-26）：`systemd-analyze verify` 对「目标根才有那个二进制」是**预期噪声**，
# 我们把它过滤掉了 ⇒ 真正的幽灵路径（ExecStartPre 指向从不存在的 libexec 文件）也一起被滤掉，
# 表现为开机后 status=203/EXEC、服务自杀、无桌面，而门禁全绿。
for u in "$STAGE"/usr/lib/systemd/system/*.service; do
	b=$(basename "$u")
	for path in $(grep -hoE '^(ExecStartPre|ExecStart|ExecStartPost|ExecStop|ExecReload)=[^ ]+' "$u" \
			| sed 's/^[A-Za-z]*=//' | sort -u); do
		case "$path" in -*) continue ;; esac      # 形如 `-/bin/kill` 的可忽略前缀
		[ "${path#/}" = "$path" ] && continue      # 相对路径/裸命令名不管（由 systemd 查 PATH）
		[ -e "$STAGE$path" ] && continue           # path 是绝对路径：直接拼根，不能走 have_path
		[ -e "$PKGROOT$path" ] && continue
		# 已知债务：MANIFEST 里 repo_src="-" 的行 = 设备侧二进制、仓库无副本（T14 剩余三步之一）。
		# 这不是"幽灵路径"而是"仓库里根本没有这个文件"，故只 WARN 并点名，不阻断 stage。
		if awk -F'\t' -v p="$path" '$1==p && $6=="-" {found=1} END{exit !found}' "$MANIFEST"; then
			warnf "D2 $b 的可执行文件 $path 是设备侧二进制（MANIFEST repo_src=-，T14 债务）⇒ Debian 根没有它"
			continue
		fi
		bad "D2 $b 引用不存在的可执行文件: $path"
	done
done
for h in "$STAGE"/usr/local/libexec/elden/*.pre "$STAGE"/usr/local/libexec/elden/*.stop; do
	[ -f "$h" ] || continue
	head -n1 "$h" | grep -q '^#!' || bad "D2 $(basename "$h") 没有 shebang（Exec*Pre/Stop 会 203/EXEC）"
done
ok "D2 单元引用的可执行文件均已解析（overlay ∪ PKGROOT），hook 均带 shebang"
grep -q "hexagonrpcd_extra=-s" "$STAGE/etc/systemd/system/hexagonrpcd.service.d/elden.conf" \
	&& ok "hexagonrpcd drop-in: -s + fw_dir 指向 $QCOM_ROOT" \
	|| bad "hexagonrpcd drop-in 缺 -s/fw_dir"
# P0-2 危险单元必须全部 mask（构建期防线；设备侧由 deploy-desktop-shell.sh 运行时兜底）
for _du in hexagonrpcd droid-juicer plymouth-start plymouth-quit plymouth-quit-wait plymouth-switch-root; do
	[ "$(readlink "$STAGE/etc/systemd/system/$_du.service" 2>/dev/null)" = /dev/null ] \
		&& ok "mask 在: $_du.service -> /dev/null" \
		|| bad "缺 mask: $_du.service（PITFALLS #692/#693/#694，构建器不得放行）"
done

sec "E. 语义红线"
grep -q "WantedBy=multi-user.target" "$STAGE/usr/lib/systemd/system/qbootctl.service" \
	&& ok "qbootctl 会被 enable（PITFALLS #181：否则 ~7 次重启卡 fastboot）" \
	|| bad "qbootctl 缺 WantedBy（槽位会 retry 归零）"
grep -q "^Restart=always" "$STAGE/usr/lib/systemd/system/greetd.service" \
	&& ok "greetd Restart=always（PITFALLS #318：崩=无桌面）" \
	|| bad "greetd 无 Restart=always"
grep -qE "WIFI_SCAN_INTERVAL=1[0-7][0-9]|WIFI_SCAN_INTERVAL=[0-9]{1,2}$" "$STAGE/usr/lib/systemd/system/wifi-scan-refresh.service" \
	&& ok "wifi-scan-refresh 间隔 <180s（PITFALLS #354）" \
	|| warnf "wifi-scan-refresh 间隔未在 1–179s 区间（人工核）"
grep -q "amp-a 0xffff" "$STAGE/usr/lib/systemd/system/elden-hapticd.service" \
	&& ok "elden-hapticd amplitude=255（C10）" \
	|| bad "elden-hapticd amplitude 不是 255"

sec "F. init 模式（pre-systemd 恢复通道）"
if [ -f "$STAGE/init" ]; then
	sh -n "$STAGE/init" && ok "/init 语法通过" || bad "/init 语法错误"
	[ "$(cat "$STAGE/etc/elden-init-mode" 2>/dev/null)" = systemd ] \
		&& ok "/etc/elden-init-mode = systemd" || bad "/etc/elden-init-mode 不是 systemd"
	grep -q 'init_mode" = legacy' "$STAGE/init" && grep -q 'init_mode" != legacy' "$STAGE/init" \
		&& ok "init 三值分支（legacy / openrc / systemd）齐全" \
		|| bad "init 模式分支不全（改坏了 openrc/legacy 语义？）"
	# 关键性质：lifeline 必须在交接之前（恢复通道先于 PID1 服务）
	l=$(grep -n 'usb0 up: 192.168.7.1' "$STAGE/init" | head -1 | cut -d: -f1)
	h=$(grep -n 'handing PID1' "$STAGE/init" | head -1 | cut -d: -f1)
	if [ -n "$l" ] && [ -n "$h" ] && [ "$l" -lt "$h" ]; then ok "lifeline(usb0/sshd) 在交接之前（第 $l 行 < 第 $h 行）"
	else bad "lifeline 顺序可疑（usb0=$l handoff=$h）"; fi
else bad "overlay 缺 /init"; fi

sec "G. 单元启用状态（烘进 overlay，不靠首启人工 enable）"
# 目标 === enable.tsv 的 systemd-target 列（render.py 生成，services.tsv 为真源）。
# 这里**不再写死 multi-user.target**：2026-10-27 实测 iio-sensor-proxy 必须挂在
# graphical.target（hexagonrpcd 自带 `After=multi-user.target`，两个都挂 multi-user
# 就成 ordering cycle ⇒ iio-sensor-proxy 在冷起时**根本不启动**，传感器全灭，
# 且日志只有一行 cycle 警告）。写死目标名的门禁认不出这种回归。
# 直接读 services.tsv（真源）而不是写死清单：旧版把 7 个服务名硬编码在
# `multi-user.target` 下，于是 2026-10-27 实测的这条回归（iio-sensor-proxy 必须挂在
# graphical.target：hexagonrpcd 自带 `After=multi-user.target`，两者都挂 multi-user
# 就成 ordering cycle ⇒ iio-sensor-proxy 冷起**根本不启动**、传感器全灭，日志只有一行
# cycle 警告）不会被任何门禁抓到。
#   - init=package 的行由发行版自己启用/建别名，不要求我们放链接（只登记一行 ok）；
#   - wantedby 可以是多个 target（如 elden-powerlog 的三个关机 target），逐个查。
# ⚠ 不要用 `while IFS=$'\t' read -r f1 … f14` 解析 services.tsv：它有一个**真空字段**
# （`before` 列），而 tab 属 POSIX IFS 空白 ⇒ bash 会**折叠连续 tab**，后面所有列左移一列
# （实测 `elden-powerlog` 的 wantedby 被读成 enabled 的 "1"）。用 awk 按 -F'\t' 取列，
# 输出 `name|init|wantedby` 三列再读。
SVC_TSV="$USERLAND/services.tsv"
[ -f "$SVC_TSV" ] || bad "缺 $SVC_TSV"
while IFS='|' read -r _name _init _wantedby; do
	[ -n "$_name" ] || continue
	if [ "$_init" = package ]; then
		ok "package: $_name（由发行版启用，不在 overlay 里建链接）"
		continue
	fi
	if [ -z "$_wantedby" ]; then
		warnf "W $_name enabled=1 但 wantedby 为空（无处挂 ⇒ 不会启动）"
		continue
	fi
	_miss=""
	for _t in $_wantedby; do
		[ -L "$STAGE/etc/systemd/system/$_t.wants/$_name.service" ] || _miss="$_miss $_t"
	done
	[ -z "$_miss" ] && ok "已 enable: $_name（$_wantedby）" \
		|| bad "未 enable: $_name（缺${_miss} 的 .wants 链接 ⇒ 首启会自己恢复/跳步）"
done < <(awk -F'\t' 'NR>1 && $1 !~ /^#/ && $14==1 {print $1"|"$2"|"$13}' "$SVC_TSV")
[ -L "$STAGE/etc/systemd/system/lxc-net.service" ] \
	&& ok "lxc-net 已 mask（否则每启一条失败单元）" \
	|| bad "lxc-net 未 mask ⇒ Debian 上必失败（ip6tables legacy）"
[ -L "$STAGE/etc/systemd/system/display-manager.service" ] \
	&& ok "display-manager.service → greetd（桌面由 greetd 起）" \
	|| bad "display-manager 别名缺失（greetd 不会被当作显示管理器）"
[ -L "$STAGE/etc/systemd/system/graphical.target.wants/upower.service" ] \
	&& ok "upower 已挂进 graphical.target（phosh 电量显示依赖它）" \
	|| bad "upower 未 enable ⇒ phosh 顶栏没有电量（驱动正常也没用）"

sec "H. 单元依赖名可解析（防「依赖静默失效」）"
# 为什么单列一段：render.py 的 UNIT_MAP 就是因为 `Requires=localmount` 静默失效而存在的；
# Debian 侧还有一批单元名由**包**提供（dbus/NetworkManager/bluetooth/lxc/waydroid/hexagonrpcd…），
# 一旦我们把 services.tsv 的依赖名渲染成一个两边都不存在的名字，systemd 只会默默忽略。
# 判据：每个 After=/Requires=/Before=/Wants= 里的单元名，必须属于下列之一，否则 WARN 点名。
KNOWN_UNITS="dbus.service NetworkManager.service bluetooth.service seatd.service rtkit-daemon.service
 udisks2.service polkit.service lxc.service waydroid-container.service hexagonrpcd.service
 hexagonrpcd-adsp-sensorspd.service elogind.service systemd-logind.service
 local-fs.target multi-user.target network-pre.target
 systemd-modules-load.service systemd-udevd.service systemd-sysusers.service systemd-tmpfiles-setup.service
 systemd-udev-settle.service systemd-udev-trigger.service systemd-hwclock.service systemd-hostnamed.service
 systemd-sysctl.service shutdown.target poweroff.target reboot.target halt.target default.target
 greetd.service elden-local.service sshd.service chronyd.service"
for u in "$STAGE"/usr/lib/systemd/system/*.service; do
	b=$(basename "$u")
	deps=$(grep -hoE '^(After|Requires|Before|Wants|Requisite)=.*' "$u" 2>/dev/null \
		| sed 's/^[A-Za-z]*=//' | tr ' ' '\n' | grep -v '^$' | sort -u)
	for d in $deps; do
		case " $(echo $KNOWN_UNITS) " in
			*" $d "*) : ;;
			*) warnf "H $b 依赖 $d —— 既不在 overlay 也不在已知 Debian 单元清单里（systemd 会静默忽略）" ;;
		esac
	done
done
ok "依赖名解析完毕（$nunits 个单元）"

sec "I. 磁盘根 /init 工具链（overlay ∪ Debian chroot）"
# 2026-10-26 M6 事故（`archive/20261219-reports-old/m6-switch-root-breakpoint-resolved-20261026.md`）：
# Debian 根的 /init 在 preflight **第一屏**把自己判成「根不完整」→ rescue shell；
# PID 1 无 tty ⇒ 全静默，看起来像「卡在 switch_root 内部」。真因只是一个
# **磁盘阶段根本用不到的命令** `switch_root`（Debian 的 busybox 包只装 /bin/busybox，
# 不装 applet 链接）。所以这一段守两件事：
#   ① /init 按阶段取工具清单（磁盘阶段不得要求 switch_root）；
#   ② 磁盘阶段真正要用的工具，在 overlay 或 Debian chroot 里真实存在。
if grep -q 'tools_need="sh mount umount mkdir cat sleep grep"' "$STAGE/init" \
   && grep -q 'SWITCH_ROOT_CMD=switch_root' "$STAGE/init"; then
	ok "/init 按阶段取工具清单（磁盘阶段不要求 switch_root）"
else
	bad "/init 仍是旧口径（一律要求 switch_root ⇒ Debian 根必落 rescue shell）"
fi
miss=
for t in sh mount umount mkdir cat sleep grep; do
	have_path "$STAGE" "$t" || have_path "$CHROOT" "$t" || miss="$miss $t"
done
if ! have_path "$STAGE" findfs && ! have_path "$CHROOT" findfs \
   && ! have_path "$STAGE" blkid && ! have_path "$CHROOT" blkid; then
	miss="$miss root-resolver(findfs|blkid)"
fi
[ -z "$miss" ] && ok "磁盘阶段工具全在（overlay ∪ chroot: $CHROOT）" \
	|| bad "磁盘阶段缺工具:$miss（磁盘 /init 会落 rescue shell）"
# 行为回归：直接跑 /init preflight 的 4 个用例（离线、<1 s）
if sh "$ROOT/scripts/test-init-preflight.sh" >/tmp/stage-init-preflight.$$ 2>&1; then
	ok "init preflight 回归 4/4（scripts/test-init-preflight.sh）"
else
	bad "init preflight 回归失败：$(tail -3 /tmp/stage-init-preflight.$$ | tr '\n' ' ')"
fi
rm -f /tmp/stage-init-preflight.$$

printf '\n==== stage: FAIL=%d WARN=%d  （产物 %s）\n' "$fail" "$warn" "${STAGE#$DEVROOT/}"
[ "$fail" -eq 0 ] || exit 1
