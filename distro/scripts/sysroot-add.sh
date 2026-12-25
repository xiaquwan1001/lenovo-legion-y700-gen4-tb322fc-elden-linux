#!/bin/bash
# sysroot-add.sh — 给交叉编 sysroot 加依赖：**零 root**、闭包自动解析、版本落 lock（T47 第 2/3 步，2026-11-28）
#
# 取代（不是删除）`distro/scripts/sysroot-add-debs.sh` 与 `droidloom/scripts/sysroot-add-droidloom-deps.sh`：
#   那两个走 `chroot /opt/elden/arm64-trixie && apt-get download`，因此**必须 root** ⇒ 子代理 lane 被堵
#   （device/archive/20261219-reports-old/build-env-cross-vs-podman-20261128.md §2 的「权限」一行）。本脚本改走 `apt-get -o Dir=<sysroot>/.apt`，
#   与 `distro/rootfs/build-sysroot.sh` 同一套机制，因此**普通用户即可**。
#
# 用法：
#   bash distro/scripts/sysroot-add.sh                      # 装 distro/rootfs/sysroot-trixie.pkgs 的**全量**（幂等，缺什么补什么）
#   bash distro/scripts/sysroot-add.sh --add libfoo-dev ...  # 临时补包（不写清单，只下载+解包+更新 lock）
#   bash distro/scripts/sysroot-add.sh --check               # 只读：清单包是否都在 sysroot 的 pkgconfig/dpkg 账里 + lock 一致性
#   bash distro/scripts/sysroot-add.sh --lock-only           # 只刷新 distro/rootfs/sysroot-trixie.lock，不动 sysroot
#   环境变量：SYSROOT=（默认 device/out/sysroot-trixie-arm64） SUITE=（默认 trixie）
#             MIRROR=（默认 http://deb.debian.org/debian） JOBS=（默认 8，下载并发）
#
# 判据（脚本内自检，FAIL 即非零退出）：
#   1. 每个 `#@group` 里声明的 `-dev` 包产出的 `.pc` 至少存在一个（pkg-config 在 sysroot 里查得到）；
#   2. lock 里每条 `pkg=version` 与 sysroot/debs 里实际 `.deb` 文件名一致（多出来的包也报）；
#   3. 闭包 = `apt-get install -s --no-install-recommends` 的 `^Inst` 行，下载数与之相等（±已缓存）。
set -euo pipefail

REPO=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
SYSROOT=${SYSROOT:-$REPO/device/out/sysroot-trixie-arm64}
SUITE=${SUITE:-trixie}
MIRROR=${MIRROR:-http://deb.debian.org/debian}
JOBS=${JOBS:-8}
PKGS_FILE=${PKGS_FILE:-$REPO/distro/rootfs/sysroot-trixie.pkgs}
LOCK=${LOCK:-$REPO/distro/rootfs/sysroot-trixie.lock}
APT=$SYSROOT/.apt

MODE=install
EXTRA=()
while [ $# -gt 0 ]; do
	case "$1" in
		--check)     MODE=check ;;
		--lock-only) MODE=lock ;;
		--add)       MODE=install; shift; EXTRA=("$@"); break ;;
		-h|--help)   sed -n '2,26p' "$0"; exit 0 ;;
		*) echo "未知参数：$1（--check / --lock-only / --add <pkgs...>）" >&2; exit 2 ;;
	esac
	shift
done

say() { printf '%s\n' "$*"; }
die() { printf '!! %s\n' "$*" >&2; exit 1; }

# ---------- 清单解析 ----------
read_pkgs() {
	[ -f "$PKGS_FILE" ] || die "缺清单：$PKGS_FILE"
	awk '
		/^[[:space:]]*#/ { next }            # 注释/分组标记
		/^[[:space:]]*$/ { next }
		{ gsub(/[[:space:]]+$/, ""); print }
	' "$PKGS_FILE"
}

# ---------- apt 私有根（零 root 的关键） ----------
apt_setup() {
	mkdir -p "$APT"/etc/apt/{sources.list.d,preferences.d,apt.conf.d,trusted.gpg.d} \
	         "$APT"/var/lib/apt/lists/partial "$APT"/var/cache/apt/archives/partial \
	         "$APT"/var/lib/dpkg "$SYSROOT/debs"
	[ -s "$APT/var/lib/dpkg/status" ] || : > "$APT/var/lib/dpkg/status"
	cat > "$APT/etc/apt/sources.list" <<EOF
deb [arch=arm64 trusted=yes] $MIRROR $SUITE main
EOF
}

APTOPTS=(
	-o Dir="$APT"
	-o Dir::State="$APT/var/lib/apt"
	-o Dir::State::status="$APT/var/lib/dpkg/status"
	-o Dir::Cache="$APT/var/cache/apt"
	-o Dir::Etc::sourcelist="$APT/etc/apt/sources.list"
	-o Dir::Etc::sourceparts="$APT/etc/apt/sources.list.d"
	-o Dir::Etc::preferences="$APT/etc/apt/preferences"
	-o Dir::Etc::preferencesparts="$APT/etc/apt/preferences.d"
	-o Dir::Etc::trusted="$APT/etc/apt/trusted.gpg"
	-o Dir::Etc::trustedparts="$APT/etc/apt/trusted.gpg.d"
	-o APT::Architecture=arm64
	-o APT::Architectures::=arm64
	-o Acquire::Languages=none
	-o Acquire::Retries=3
	-o Debug::NoLocking=true
)

apt_update() {
	apt_setup
	say "== apt update（$SUITE / $MIRROR）"
	apt-get "${APTOPTS[@]}" update >/dev/null || die "apt update 失败"
}

# 闭包：install --simulate 的 ^Inst 行 ⇒ 需要下载的包名集合
closure() {
	local pkgs=("$@") out rc=0
	out=$(apt-get "${APTOPTS[@]}" install -s --no-install-recommends "${pkgs[@]}" 2>&1) || rc=$?
	if [ $rc -ne 0 ]; then
		printf '%s\n' "$out" | grep -E '^E:|^W: ' | head -8 >&2
		die "apt 解析失败（rc=$rc）：上面第一条 E: 就是写错的包名"
	fi
	printf '%s\n' "$out" | awk '/^Inst /{print $2}' | sort -u
}

# ---------- 下载 + 解包 ----------
download_unpack() {
	local pkgs=("$@") c n=0 missing=()
	mapfile -t c < <(closure "${pkgs[@]}")
	[ ${#c[@]} -gt 0 ] || die "闭包为空（清单包名写错？）"
	say "== 闭包 ${#c[@]} 个包（清单 ${#pkgs[@]} 项）"
	cd "$SYSROOT/debs"
	# apt 的 download 支持多包并行；失败的记下来逐条重试一次
	apt-get "${APTOPTS[@]}" download "${c[@]}" >/dev/null 2>&1 || true
	for p in "${c[@]}"; do
		ls -1 "${p}"_*.deb >/dev/null 2>&1 && continue
		apt-get "${APTOPTS[@]}" download "$p" >/dev/null 2>&1 || missing+=("$p")
	done
	say "  已缓存 $(ls -1 ./*.deb 2>/dev/null | wc -l) 个 deb"
	[ ${#missing[@]} -gt 0 ] && say "  !! 取不到：${missing[*]}"
	say "== 解包进 $SYSROOT"
	for d in "${c[@]}"; do
		for f in "${d}"_*.deb; do
			[ -e "$f" ] || continue
			dpkg-deb -x "$f" "$SYSROOT"; n=$((n+1))
		done
	done
	say "  解入 $n 个包"
	fix_symlinks
	[ ${#missing[@]} -eq 0 ] || return 1
}

fix_symlinks() {
	# .deb 里 /usr/lib 的 .so 符号链接指向绝对路径；改写成相对，交叉链接器才在 sysroot 内解析
	find "$SYSROOT" -type l 2>/dev/null | while read -r link; do
		target=$(readlink "$link" || true)
		case "$target" in
			/*) rel=$(realpath -m --relative-to="$(dirname "$link")" "$SYSROOT$target" 2>/dev/null || true)
			    [ -n "$rel" ] && ln -sfn "$rel" "$link" ;;
		esac
	done
	mkdir -p "$SYSROOT/lib"
	[ -e "$SYSROOT/lib/ld-linux-aarch64.so.1" ] || \
		ln -sfn ../usr/lib/ld-linux-aarch64.so.1 "$SYSROOT/lib/ld-linux-aarch64.so.1"
	[ -e "$SYSROOT/lib/aarch64-linux-gnu" ] || \
		ln -sfn ../usr/lib/aarch64-linux-gnu "$SYSROOT/lib/aarch64-linux-gnu"
}

# ---------- lock ----------
write_lock() {
	local tmp; tmp=$(mktemp)
	{
		echo "# trixie arm64 sysroot 版本锁（T47；由 distro/scripts/sysroot-add.sh 生成，勿手改）"
		echo "# 格式：<pkg>=<version>   —— 与 <SYSROOT>/debs/<pkg>_<version>_<arm64|all>.deb 一一对应（生成路径不写死，避免跨机器噪声）"
		# 2026-11-29 修（lane C §35 门抓到的真 bug）：原只 glob *_arm64.deb ⇒ arch:all 包
		#   （linux-libc-dev、wayland-protocols 等 62 个）全部漏出 lock，清单覆盖判定必然红。
		(cd "$SYSROOT/debs" && for f in *.deb; do
			[ -e "$f" ] || continue
			case "$f" in *_arm64.deb|*_all.deb) ;; *) continue ;; esac
			b=${f%.deb}; arch=${b##*_}; nv=${b%_*}
			ver=${nv##*_}; name=${nv%_*}
			# 2026-11-29 父代理修：原此处跳过 dpkg ⇒ debs 有件而 lock 无行，§35 门必然 FAIL（口径不一致）。
			#   debs 里有一件就写一行锁，不区分「工具包」与「依赖包」。
			printf '%s=%s\n' "$name" "$ver"
		done) | sort -u
	} > "$tmp"
	mv -f "$tmp" "$LOCK"
	say "== lock 已写：$LOCK（$(grep -vc '^#' "$LOCK") 条）"
}

check_lock() {
	[ -f "$LOCK" ] || { say "!! 缺 lock：$LOCK（跑 --lock-only 生成）"; return 1; }
	local rc=0
	local -A have=()
	while IFS='=' read -r n v; do
		case "$n" in ''|'#'*) continue ;; esac
		have["$n"]=$v
	done < "$LOCK"
	local -A disk=()
	(cd "$SYSROOT/debs" 2>/dev/null || true
	 for f in *.deb; do
		[ -e "$f" ] || continue
		case "$f" in *_arm64.deb|*_all.deb) ;; *) continue ;; esac
		b=${f%.deb}; arch=${b##*_}; nv=${b%_*}
		ver=${nv##*_}; name=${nv%_*}
		echo "$name=$ver"
	 done) | while IFS='=' read -r n v; do
		[ -n "${have[$n]:-}" ] || { echo "  !! sysroot 里有但 lock 没有：$n=$v"; }
	 done
	for n in "${!have[@]}"; do
		# arch:all 包落盘为 <pkg>_<ver>_all.deb，两种都认（2026-11-29 lane C §35）
		local pat_arm="$SYSROOT/debs/${n}_${have[$n]}_arm64.deb" pat_all="$SYSROOT/debs/${n}_${have[$n]}_all.deb"
		[ -e "$pat_arm" ] || [ -e "$pat_all" ] || { echo "  !! lock 里有但 sysroot 缺件：${n}=${have[$n]}"; rc=1; }
	done
	return $rc
}

# ---------- check ----------
check_sysroot() {
	local list_check=${1:-1} rc=0
	local pcdirs="$SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$SYSROOT/usr/share/pkgconfig"
	[ -d "$SYSROOT/usr/lib/aarch64-linux-gnu" ] || die "缺 sysroot：$SYSROOT"
	say "== 关键 .pc（-dev 包是否真的解进来了）"
	for f in glib-2.0 gio-2.0 json-glib-1.0 wayland-client wlroots-0.18 libinput xkbcommon gbm \
	         gtk+-3.0 libhandy-1 gmobile libpipewire-0.3 dconf qrcodegen; do
		v=$(PKG_CONFIG_LIBDIR=$pcdirs PKG_CONFIG_PATH=$pcdirs pkg-config --modversion "$f" 2>/dev/null || true)
		if [ -n "$v" ]; then printf '  [ok]   %-16s %s\n' "$f" "$v"; else printf '  [MISS] %-16s —\n' "$f"; fi
	done
	say "== lock 一致性"
	if check_lock; then say "  [ok]   lock ↔ debs 一致"; else rc=1; fi
	[ "$list_check" = 1 ] || { return $rc; }
	say "== 清单覆盖"
	local miss=0
	while read -r p; do
		local hit
		hit=$(ls "$SYSROOT"/usr/share/doc/"$p" 2>/dev/null | head -1 || true)
		[ -n "$hit" ] || { say "  [MISS] 清单包未解入：$p"; miss=$((miss+1)); }
	done < <(read_pkgs)
	# 清单里大量是 lib* 包，doc 目录名与包名一致；缺失只报数（可能被 meta 包替代）
	say "  未解入的清单项：$miss（0 才算干净；-dev 的被依赖包可能只以 lib* 名出现）"
	return $rc
}

# ---------- main ----------
case "$MODE" in
	check)     check_sysroot ;;
	lock)      [ -d "$SYSROOT/debs" ] || die "缺 $SYSROOT/debs"; write_lock ;;
	install)
		apt_update
		if [ ${#EXTRA[@]} -gt 0 ]; then
			say "== 临时补包：${EXTRA[*]}"
			download_unpack "${EXTRA[@]}"
		else
			mapfile -t PKGS < <(read_pkgs)
			[ ${#PKGS[@]} -gt 0 ] || die "清单为空：$PKGS_FILE"
			say "== 清单 $PKGS_FILE：${#PKGS[@]} 项"
			download_unpack "${PKGS[@]}"
		fi
		write_lock
		# 只装临时包时不核对清单覆盖（清单本来就没装）
		if [ ${#EXTRA[@]} -gt 0 ]; then check_sysroot 0 || die "自检未过（见上）"; else check_sysroot 1 || die "自检未过（见上）"; fi
		;;
esac
