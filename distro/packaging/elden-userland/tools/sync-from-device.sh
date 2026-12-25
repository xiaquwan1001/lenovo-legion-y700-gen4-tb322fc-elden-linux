#!/bin/bash
# sync-from-device.sh — 把设备上的用户态「自研」文件逐字采回仓库（**只读设备**）
#
# 做什么
#   1. 从设备拉文本文件（脚本 / initd / local.d / conf.d / config）到 files/<dst>
#   2. 对 ELF 只记 sha256/size（二进制不进 git，靠 sources.tsv 重建）
#   3. 生成 MANIFEST.tsv（dst / kind / sha256 / size / mode / repo_src）
#
# 不做：不写设备、不 ssh 到容器、不改任何 rootfs。
#
# ⚠️ 2026-11-27：`files/` **不只是设备快照**，它同时是装机源（MANIFEST.tsv 的 repo_src 全指向它）。
#   13 组同名不同内容已逐组裁定（reports/userland-mirror-adjudication-20261127.md），其中
#   方向 A 的 8 件（scale.sh / slot-attr.py / ath12k-load.sh / charge-watch.sh / openrc-enable.sh /
#   q28-watchdog.sh / sleep-{bisect,cumulative}.sh）+ usb-gadget 是「权威源更新、设备待部署」。
#   ⇒ 本脚本全量重拉会把这些件**拉回设备旧版**、把权威源的新修法丢掉。
#   跑之前先 `bash scripts/check-userland-mirror.sh --check`：若那几件是 WARN「设备待部署」，
#   要么先部署再拉，要么按报告 §5 U1 跳过它们。
#
# ⚠️ 2026-12-14（T134 收尾时实测）：**当前设备已从 OpenRC/Alpine 换到 Debian+systemd**，本件那份显式
#   采集清单（`etc/init.d/*`、`etc/local.d/*`）在设备上大面积已不存在 ⇒ 全量重拉会把 MANIFEST
#   152 行砍到 49 行（丢 103 行），还会把仓库里的**打过补丁的** `files/etc/init.d/greetd`（2026-10-18 修）
#   回退成设备 2026-08-17 的原版。⇒ 内建**收缩闸**：新 MANIFEST 行数 < 现有就拒绝（要真收缩得显式
#   `--allow-shrink`），并对「设备副本比仓库旧」逐件打 ⚠。修正清单本身是另一件事（见 TASKS 台账）。
#
# 用法：bash tools/sync-from-device.sh [--drop-absent] [--allow-shrink] [--list-uncovered] [user@host]
#
# 2026-12-14（T135）三条硬化，解决「设备换到 Debian/systemd 后重拉会丢行」：
#   * **profile 感知**：探测设备 init 画像（`/etc/elden-init-mode` → `/run/systemd/system`，与 verify.sh 同口径）；
#     systemd 根上 `etc/init.d/*`、`etc/local.d/*` 属**预期不存在**，只打 `skip (profile)`，**不再**当「设备上没有」。
#   * **合并语义（默认）**：设备上不存在的件，其 MANIFEST 行与 `files/` 副本**保留**（它们仍是 openrc 画像的装机源）；
#     要真删得显式 `--drop-absent`（那时收缩闸才生效）。
#   * **`--list-uncovered`**：只读巡检 —— 设备上「我们的」systemd 单元里，哪些既不在 MANIFEST、也不是 render 产物、
#     也不在 `extra/`（= 没有仓库源）。分类靠数据，不靠人记。
#
# 2026-12-14（T135 余项 ②）：`--list-uncovered --check` 接成**门** —— 判据 = 输出为空，或每条都有
#   登记理由（`tools/uncovered-allow.tsv`，一行一条 path<TAB>理由）；有任一条未登记 ⇒ rc=1。
#   `--selftest` 用合成夹具自证判据非空性（登记/未登记/空输入/注释四态），不需要设备。
set -uo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
ALLOW_SHRINK=0
DROP_ABSENT=0
LIST_UNCOVERED=0
CHECK_UNCOVERED=0
SELFTEST=0
UPDATE_ELF=0
FORCE_OLD_DEVICE=0
args=()
for a in "$@"; do
	case "$a" in
		--allow-shrink) ALLOW_SHRINK=1 ;;
		--drop-absent) DROP_ABSENT=1 ;;
		--list-uncovered) LIST_UNCOVERED=1 ;;
		--check) LIST_UNCOVERED=1; CHECK_UNCOVERED=1 ;;
		--selftest) SELFTEST=1 ;;
		--update-elf-sha) UPDATE_ELF=1 ;;
		--force-old-device) FORCE_OLD_DEVICE=1 ;;
		*) args+=("$a") ;;
	esac
done
set -- "${args[@]:-}"
SSH_TARGET=${1:-${SSH_TARGET:-root@192.168.7.1}}
OUT_FILES="$HERE/files"
MANIFEST="$HERE/MANIFEST.tsv"
UNCOVERED_ALLOW=${UNCOVERED_ALLOW:-"$HERE/tools/uncovered-allow.tsv"}   # env 可覆写（阴性对照用）

SSH="ssh -o BatchMode=yes -o ConnectTimeout=8 $SSH_TARGET"

# --- 采集清单（显式枚举，不用通配；通配会把 .bak-* 一起拖进来） ---------------
TEXT_PATHS=(
  # 自研 /usr/local/sbin 脚本
  usr/local/sbin/ath12k-load.sh        usr/local/sbin/ath12k-retry.sh
  usr/local/sbin/audio-alsa-init.sh    usr/local/sbin/bt-up.sh
  usr/local/sbin/charge-ctl.sh         usr/local/sbin/charge-watch.sh
  usr/local/sbin/dpms-watch.sh         usr/local/sbin/net-selfheal.sh
  usr/local/sbin/net-up.sh             usr/local/sbin/net-up-manual.sh
  usr/local/sbin/start-desktop.sh      usr/local/sbin/time-sync.sh
  usr/local/sbin/usb-gadget            usr/local/sbin/slot-attr.py
  usr/local/sbin/openrc-enable.sh      usr/local/sbin/fix-logind-poweroff.sh
  usr/local/sbin/blankspy.sh           usr/local/sbin/kmsgspy.sh
  usr/local/sbin/camera-modules-load.sh usr/local/sbin/cam-mode.sh
  usr/local/sbin/q28-boot-watchdog.sh  usr/local/sbin/q28-watchdog.sh
  usr/local/sbin/wifi-scan-refresh.sh  usr/local/sbin/elden-backlight-floor.sh
  usr/local/sbin/sleep-bisect.sh       usr/local/sbin/sleep-cumulative.sh
  usr/local/sbin/elden-session-root    usr/local/sbin/elden-session-user
  usr/local/sbin/greetd-initial-session.sh usr/local/sbin/setup-session-greetd.sh
  usr/local/sbin/waydroid-ipv6          usr/local/sbin/waydroid-session.sh
  usr/local/sbin/waydroid-ui.sh         usr/local/sbin/wd-ctl.sh usr/local/sbin/wd-restart.sh
  usr/local/sbin/elden-powerlog.initd   usr/local/sbin/99-unmanaged.conf
  usr/local/sbin/elden-kdump-load.sh     # T134 ② kdump 装载（每次开机一次）
  etc/default/kdump-tools               # kdump-tools 已停用，仅留 USE_KDUMP=0 的说明
  # 自研 /usr/local/bin 脚本
  usr/local/bin/elden-ime-mode         usr/local/bin/elden-ime-toggle
  usr/local/bin/eldroid-bootctl        usr/local/bin/ssc-udp-relay.py
  usr/local/bin/slot-attr.py           usr/local/bin/bwrap
  usr/local/bin/feedback               usr/local/bin/vibrate
  usr/local/bin/q28-race-hunt.sh       usr/local/bin/scale.sh
  # 自研 / 打过补丁的 initd（OpenRC 语义的唯一现存位置）
  etc/init.d/elden-hapticd             etc/init.d/elden-powerlog
  etc/init.d/greetd                    etc/init.d/iio-sensor-proxy
  etc/init.d/qbootctl                  etc/init.d/wifi-scan-refresh
  etc/init.d/pstore-catch              etc/init.d/ssc-udp-relay
  etc/init.d/waydroid-ipv6             etc/init.d/backlight-floor
  # 参数与一次性启动逻辑
  etc/conf.d/elden-hapticd             etc/conf.d/wifi-scan-refresh
  etc/conf.d/backlight-floor           etc/conf.d/greetd
  etc/local.d/elden-bringup.start      etc/local.d/elden-bootlog.start
  etc/local.d/50-gunyah.start
  etc/greetd/config.toml
  etc/udev/rules.d/99-elden.rules
  # 根 init（真源在 initramfs/init，这里只记录设备副本 sha 以便发现漂移）
  init
)

# ELF：不采内容，只记 sha（重建见 sources.tsv）
ELF_PATHS=(
  usr/local/bin/elden-hapticd
  usr/local/bin/elden-ime-focusd
  usr/local/bin/eldroid-sensord
  usr/local/bin/ffrumble
  usr/local/bin/waydroid-sensord
  usr/local/bin/waydroid-sensord-udp
  usr/local/sbin/reboot2
)

die() { printf 'sync: FATAL: %s\n' "$*" >&2; exit 1; }

is_openrc_only() { case "$1" in etc/init.d/*|etc/local.d/*) return 0 ;; *) return 1 ;; esac; }

probe_profile() {   # → systemd | openrc（与 verify.sh 同口径）
	case "${ROOT_PROFILE:-}" in systemd|openrc) echo "$ROOT_PROFILE"; return 0 ;; esac
	$SSH 'cat /etc/elden-init-mode 2>/dev/null || { [ -d /run/systemd/system ] && echo systemd || echo openrc; }' 2>/dev/null
}

OWN_UNIT_PREFIXES='elden-|droidloom|pstore-catch|iio-sensor-proxy|qbootctl|kdump-load'

# classify_uncovered — stdin: 绝对路径（每行一个）；$1 = 登记表
#   stdout: "登记<TAB>path<TAB>理由" / "未登记<TAB>path"；有未登记 ⇒ rc=1
#   登记表格式：path<TAB>理由，`#` 开头与空行忽略（理由里的 TAB 不允许，理由可含空格）
classify_uncovered() {
	local allow=$1 p why rc=0
	while IFS= read -r p; do
		[ -n "$p" ] || continue
		why=""
		if [ -f "$allow" ]; then
			why=$(awk -F'\t' -v p="$p" 'BEGIN{FS="\t"} /^#/ || NF<2 {next} $1==p {print $2; exit}' "$allow")
		fi
		if [ -n "$why" ]; then
			printf '登记\t%s\t%s\n' "$p" "$why"
		else
			printf '未登记\t%s\n' "$p"; rc=1
		fi
	done
	return "$rc"
}

selftest_uncovered() {  # 自证：判据遇坏必红、空输入不得算绿，且只读
	local t rc n_pass=0 n_all=0
	t=$(mktemp -d) || { echo 'selftest: FATAL mktemp' >&2; exit 1; }
	printf '#!/bin/false\n' >"$t/not-used"
	printf '/etc/systemd/system/registered.service\tsome reason\n# /etc/systemd/system/commented.service\t注释行不算登记\n' >"$t/allow.tsv"
	: >"$t/empty.tsv"
	chk() { # $1=名字 $2=期望 rc $3=got rc
		n_all=$((n_all + 1))
		if [ "$2" = "$3" ]; then n_pass=$((n_pass + 1)); printf '  ok    %s（rc=%s）\n' "$1" "$3"
		else printf '  FAIL  %s：期望 rc=%s，实得 rc=%s\n' "$1" "$2" "$3"; fi
	}
	printf '/etc/systemd/system/registered.service\n' | classify_uncovered "$t/allow.tsv" >"$t/o1" 2>&1
	chk '已登记单元 → 通过' 0 $?
	printf '/etc/systemd/system/rogue.service\n' | classify_uncovered "$t/allow.tsv" >"$t/o2" 2>&1
	chk '未登记单元 → 拒（判据非空性）' 1 $?
	printf '' | classify_uncovered "$t/allow.tsv" >"$t/o3" 2>&1
	chk '空输入 → 通过（空夹具不是红）' 0 $?
	printf '/etc/systemd/system/commented.service\n' | classify_uncovered "$t/allow.tsv" >"$t/o4" 2>&1
	chk '只在注释里出现 ≠ 登记' 1 $?
	printf '/etc/systemd/system/rogue.service\n' | classify_uncovered "$t/empty.tsv" >"$t/o5" 2>&1
	chk '登记表为空 → 未登记即拒' 1 $?
	grep -q '^未登记' "$t/o2" && { n_all=$((n_all + 1)); n_pass=$((n_pass + 1)); printf '  ok    未登记行有可读输出\n'; } \
		|| { n_all=$((n_all + 1)); printf '  FAIL  未登记行没有输出\n'; }
	grep -q 'some reason' "$t/o1" && { n_all=$((n_all + 1)); n_pass=$((n_pass + 1)); printf '  ok    登记行回显理由\n'; } \
		|| { n_all=$((n_all + 1)); printf '  FAIL  登记行没回显理由\n'; }
	[ -f "$t/not-used" ] && { n_all=$((n_all + 1)); n_pass=$((n_pass + 1)); printf '  ok    只读（未删/未写夹具外文件）\n'; }
	rm -rf "$t"
	printf 'selftest: %s/%s ok\n' "$n_pass" "$n_all"
	[ "$n_pass" = "$n_all" ]
}

list_uncovered() {  # 只读：设备上「我们的」单元 − MANIFEST − render 产物 − extra/
	#   CHECK_UNCOVERED=1 时再过 classify_uncovered（登记表），有未登记 ⇒ 函数 rc=1
	local d n f out rc=0
	local -A known=()
	while IFS=$'\t' read -r dst _; do [ "$dst" = dst ] && continue; known["$dst"]=1; done <"$MANIFEST"
	for f in "$HERE"/out/units/systemd/*.service; do
		[ -f "$f" ] || continue
		known["/etc/systemd/system/$(basename "$f")"]=1
	done
	for f in "$HERE"/extra/etc/systemd/system/* "$HERE"/extra/usr/lib/systemd/system/*; do
		[ -e "$f" ] || continue
		d=${f#"$HERE"/extra}
		known["$d"]=1
	done
	out=$(mktemp) || die 'mktemp（uncovered）'
	printf '== 设备上我们的单元（MANIFEST/render/extra 都不覆盖）==\n'
	for dir in /etc/systemd/system /usr/lib/systemd/system; do
		$SSH "ls -1 $dir 2>/dev/null | grep -E '$OWN_UNIT_PREFIXES' || true" | while read -r n; do
			[ -n "$n" ] || continue
			d="$dir/$n"
			[ -n "${known[$d]:-}" ] && continue
			printf '  %-60s %s\n' "$d" "$($SSH "sha256sum $d 2>/dev/null | cut -c1-16")"
			printf '%s\n' "$d"
		done >>"$out"
	done
	# 上一步把「人读行」和「纯路径行」写进同一文件；后者才是判据输入。
	sed -n '/^\//p' "$out" | LC_ALL=C sort -u >"$out.paths"
	sed -n '/^  /p' "$out"
	if [ "$CHECK_UNCOVERED" = 1 ]; then
		printf '\n== 登记判据（tools/uncovered-allow.tsv）==\n'
		classify_uncovered "$UNCOVERED_ALLOW" <"$out.paths" || rc=$?
		if [ "$rc" = 0 ]; then
			printf '== 判据：通过（%s 条，全部有源或有登记理由）==\n' "$(wc -l <"$out.paths" | tr -d ' ')"
		else
			printf '== 判据：拒 —— 有未登记单元；给 tools/uncovered-allow.tsv 加一行 path<TAB>理由，或补仓库源 ==\n'
		fi
	else
		printf '== 结束（只读巡检，未写任何文件；加 --check 走门）==\n'
	fi
	rm -f "$out" "$out.paths"
	return "$rc"
}

[ "$SELFTEST" = 1 ] && { selftest_uncovered; exit $?; }

$SSH true 2>/dev/null || die "设备不可达：$SSH_TARGET（本脚本只读设备，不需要 fastboot）"

tmp=$(mktemp -d) || die "mktemp"
trap 'rm -rf "$tmp"' EXIT

# --- 1. 文本文件：设备侧 tar 流（保 mtime/mode），主机侧解到 files/ -----------
[ "$LIST_UNCOVERED" = 1 ] && { list_uncovered; exit $?; }

PROFILE=$(probe_profile); [ -n "$PROFILE" ] || PROFILE=openrc
printf 'sync: 设备根画像 = %s（openrc 专属路径在 systemd 根上属预期不存在）\n' "$PROFILE"

present=()
for p in "${TEXT_PATHS[@]}"; do
  if [ "$PROFILE" = systemd ] && is_openrc_only "$p"; then
    printf 'sync: skip (profile=systemd) /%s\n' "$p"; continue
  fi
  $SSH "[ -f /$p ]" && present+=("$p") || printf 'sync: skip (absent) /%s\n' "$p"
done
[ "${#present[@]}" -gt 0 ] || die "设备上没有任何可采文本文件"

# --- 1.5 行数台账 + 收缩闸（只在 --drop-absent 快照档生效；默认合并档不会丢行）----
# 现有 MANIFEST 行数 vs 本次设备上真有的行数（present 文本 + 设备上存在的 ELF）
existing=0
[ -f "$MANIFEST" ] && existing=$(( $(wc -l <"$MANIFEST") - 1 ))
elf_present=0
for p in "${ELF_PATHS[@]}"; do $SSH "[ -f /$p ]" && elf_present=$((elf_present + 1)); done
would=$(( ${#present[@]} + elf_present ))
printf 'sync: 现有 MANIFEST %s 行，本次将会写出 %s 行（text=%s elf=%s）\n' \
  "$existing" "$would" "${#present[@]}" "$elf_present"
if [ "$DROP_ABSENT" = 1 ] && [ "$would" -lt "$existing" ] && [ "$ALLOW_SHRINK" != 1 ]; then
	die "拒绝：本次会丢 $((existing - would)) 行 MANIFEST（设备状态变了，采集清单已过期？）
  先看会覆盖什么（把本脚本复制到 /tmp 的副本里跑，别在原地跑）；确认要收缩再显式加 --allow-shrink。"
fi

# 逐件比对：设备副本比仓库副本旧 ⇒ **默认不覆盖**（保留仓库副本，等部署），显式 --force-old-device 才回退
fresh=(); stale=()
for p in "${present[@]}"; do
	loc="$OUT_FILES/$p"
	if [ -f "$loc" ] && [ "${FORCE_OLD_DEVICE:-0}" != 1 ]; then
		d=$(stat -c %Y "$loc" 2>/dev/null || echo 0)
		r=$($SSH "stat -c %Y /$p" 2>/dev/null || echo 0)
		if [ "${d:-0}" -gt "${r:-0}" ]; then
			printf 'sync: ⚠ 设备副本比仓库旧 %s（设备 %s < 仓库 %s）⇒ 保留仓库副本（设备待部署；--force-old-device 才回退）\n' "$p" "$r" "$d"
			stale+=("$p"); continue
		fi
	fi
	fresh+=("$p")
done
present=("${fresh[@]}")
if [ "${#stale[@]}" -gt 0 ]; then
	printf 'sync: 跳过 %s 件「设备比仓库旧」的文件（它们的 MANIFEST 行走合并语义保留）\n' "${#stale[@]}"
fi
[ "${#present[@]}" -gt 0 ] || die "设备上没有任何可采文本文件（全部被 profile/日期规则挡掉？）"

# 注意：**不** `rm -rf files/` —— 合并语义下，设备上不存在的件仍要留在 files/（它们是装机源）。
# 只叠加解包本次采到的件；要真删走 --drop-absent 的末尾剪枝。
mkdir -p "$OUT_FILES"
$SSH "tar -cf - -C / ${present[*]}" | tar -xf - -C "$OUT_FILES" \
  || die "tar 流失败（busybox tar / 权限？）"

# --- 2. 元数据：kind / sha256 / size / mode ----------------------------------
meta="$tmp/meta.tsv"
: >"$meta"
for p in "${present[@]}"; do
  case "$p" in
    *.py)  kind=python ;;
    init)  kind=init ;;
    etc/init.d/*) kind=openrc-initd ;;
    etc/local.d/*) kind=locald ;;
    *.toml|*.rules|etc/conf.d/*) kind=config ;;
    *)     kind=script ;;
  esac
  read -r h sz mode < <($SSH "sha256sum /$p | cut -d' ' -f1; stat -c '%s %a' /$p" | tr '\n' ' ')
  printf '%s\t%s\t%s\t%s\t%s\tfiles/%s\n' "/$p" "$kind" "$h" "$sz" "$mode" "$p" >>"$meta"
done

# 设备上有、但不是 we own 的 initd 覆盖（防止「设备改了、我们不知道」）
for p in "${ELF_PATHS[@]}"; do
  if $SSH "[ -f /$p ]"; then
    read -r h sz mode < <($SSH "sha256sum /$p | cut -d' ' -f1; stat -c '%s %a' /$p" | tr '\n' ' ')
    prev_h=$(awk -F'\t' -v d="/$p" 'NR>1 && $1==d {print $3}' "$MANIFEST" 2>/dev/null | head -1)
    if [ -n "${prev_h:-}" ] && [ "$prev_h" != "$h" ] && [ "$UPDATE_ELF" != 1 ]; then
      printf 'sync: ⚠ ELF 设备 sha 与清单不一致 %s（设备 %s ≠ 清单 %s）⇒ 保留清单行（设备可能重编；--update-elf-sha 才改）\n' \
        "/$p" "${h:0:16}" "${prev_h:0:16}"
      continue
    fi
    printf '%s\t%s\t%s\t%s\t%s\t-\n' "/$p" elf "$h" "$sz" "$mode" >>"$meta"
  else
    printf 'sync: skip (absent) /%s\n' "$p"
  fi
done

# --- 3. MANIFEST.tsv（合并语义：设备上不存在的旧行默认保留）---------------------
# 为什么合并而不是重写：`files/` 同时是**装机源**（repo_src 全指向它），一台设备上不存在的件
# （例 openrc 画像的 /etc/init.d/*、暂时没部署的件）仍是另一画像的装机源 ⇒ 重写会把它们从装机源里删掉。
# 要真删必须显式 --drop-absent（那才回到「快照」语义，收缩闸也只在那一档生效）。
if [ "$DROP_ABSENT" = 1 ]; then
  printf 'sync: --drop-absent：设备上不存在的旧行会被删除（快照语义）\n'
  printf 'dst\tkind\tsha256\tsize\tmode\trepo_src\n' >"$MANIFEST.tmp"
  LC_ALL=C sort -k1,1 "$meta" >>"$MANIFEST.tmp"
  mv "$MANIFEST.tmp" "$MANIFEST"
  # 快照语义：把 files/ 里不在新 MANIFEST 的副本也剪掉（否则留下无清单的孤儿件）
  : >"$tmp/keep.txt"
  awk -F'\t' 'NR>1 && $6!="-" {sub(/^files\//,"",$6); print $6}' "$MANIFEST" | LC_ALL=C sort -u >"$tmp/keep.txt"
  ( cd "$OUT_FILES" && find . -type f | sed 's|^\./||' | LC_ALL=C sort -u ) >"$tmp/have.txt"
  LC_ALL=C comm -13 "$tmp/keep.txt" "$tmp/have.txt" | while read -r f; do
    printf 'sync: --drop-absent 剪掉孤儿副本 files/%s\n' "$f"; rm -f "$OUT_FILES/$f"
  done
  find "$OUT_FILES" -type d -empty -delete 2>/dev/null || true
else
  old="$tmp/manifest-old.tsv"; : >"$old"
  if [ -f "$MANIFEST" ]; then
    cut -f1 "$meta" | LC_ALL=C sort -u >"$tmp/pulled.txt"
    awk -F'\t' 'NR==1{next} {print $1}' "$MANIFEST" | LC_ALL=C sort -u >"$tmp/prev-dst.txt"
    LC_ALL=C comm -13 "$tmp/pulled.txt" "$tmp/prev-dst.txt" >"$tmp/keep-dst.txt"
    awk -F'\t' 'NR==1{next} {print}' "$MANIFEST" | while IFS=$'\t' read -r dst kind sha size mode repo_src; do
      grep -qxF "$dst" "$tmp/keep-dst.txt" && printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$dst" "$kind" "$sha" "$size" "$mode" "$repo_src"
    done >"$old"
    printf 'sync: 合并语义：保留设备上不存在的旧行 %s 条（用 --drop-absent 改成快照语义）\n' "$(wc -l <"$old")"
  fi
  {
    printf 'dst\tkind\tsha256\tsize\tmode\trepo_src\n'
    LC_ALL=C sort -k1,1 "$meta" "$old"
  } >"$MANIFEST"
fi

printf '\nsync: %s 条已采（text=%s elf=%s）→ %s\n' \
  "$(($(wc -l <"$MANIFEST") - 1))" "${#present[@]}" "${#ELF_PATHS[@]}" "${MANIFEST#$HERE/}"

# --- 4. 提示：哪些 ELF 还没有重建源 ---------------------------------------
if [ -f "$HERE/sources.tsv" ]; then
  awk -F'\t' 'NR>1 && $2=="elf" && $6=="-" {print $1}' "$MANIFEST" | while read -r d; do
    grep -qP "^\Q$d\E\t" "$HERE/sources.tsv" || printf 'sync: ⚠ 无重建源（sources.tsv 缺项）：%s\n' "$d"
  done
fi
