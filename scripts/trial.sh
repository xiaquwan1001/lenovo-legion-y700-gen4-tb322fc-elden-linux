#!/bin/bash
# trial.sh — 统一的「一次设备实验」闸门与记录（无 record 不得写 verdict）。
#
# 解决的既有事故（PITFALLS #150–#168 一类）：
#   - 设备健康前置门缺位 → boot_b `succ=0` 静默进入倒计时（#152）
#   - 复位类型不声明 → 暖复位粘 NOCARD 污染 A/B（#166）
#   - 结论不落盘 → 样本无原始证据、事后不可复核（DOSSIER §g-3）
#
# 子命令：
#   gate [--slot a|b]             设备健康门（只读）：读 boot_<slot> succ/retry/unbootable
#                                 （默认 b；--a-slot 线必须用 --slot a，否则门形同虚设）
#                                 退码 0=OK，3=WARN，1=FAIL；--fix 则先 mark-successful <slot>
#   record --label L --image IMG --reset por|cold|warm --verdict V
#          [--deploy D] [--probe P] [--logdir DIR] [--note ...]
#                                 写一条机器可读 record（JSON + index.tsv），不碰设备
#   run --label L --image IMG --reset T [--deploy none|fastboot-boot] [--probe q28|raw]
#          [--note ...] [--force] [--a-slot] [--max-wait SEC]
#                                 门 → 部署 → 探针 → 落 record（完整编排）
#                                 --a-slot：目标 = a 槽（UEFI/flashed 形态）⇒ 前置「a 槽 dtbo 清零」门：
#                                 先跑 scripts/uefi-a-slot-prepare.sh --check（只读）；非 READY 则**幂等调用**
#                                 uefi-a-slot-prepare.sh（备份 + 写 32 MiB 全 0 + 读回校验）再复检；
#                                 --no-a-slot-prep 关掉自动修复（回到旧行为：非 READY 即中止）
#                                 （真 dtbo_a 合 overlay 会卡 logo，reports/uefi-dtbo-a-rootcause-20261110.md）
#                                  --max-wait：部署后等 SSH 回来的预算（秒，默认 300）；
#                                  超时判 NOROUTE 时会把 fastboot 侧槽属性/getvar/lsusb 落成
#                                  LOGDIR/fastboot-site.txt（判读现场，不再只有一句 README）
#   selftest                      离线自测（不碰设备）
#
# 约定：reset 必须显式声明；verdict 只允许在 record 里出现。
# Env: TAB(root@192.168.7.1) OUT(=<repo>/out) TRIALS_DIR(=<repo>/reports/trials)
set -uo pipefail
ROOT=${ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
OUT=${OUT:-$ROOT/out}
TAB=${TAB:-root@192.168.7.1}
TDIR=${TRIALS_DIR:-$ROOT/reports/trials}
INDEX=$TDIR/index.tsv
SSH="ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 $TAB"
S() { timeout "${2:-25}" $SSH "$1" 2>/dev/null; }
ts() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# ★ O_DIRECT 硬门（PITFALLS #513；2026-11-23 D5 批 4 / reports/scripts-hardening-4-20261123.md §3）
# record 里的 image_sha256 是「同一发/同一个件」的身份字段（后续报告/台账靠它认件）⇒
# buffered 读可能给「稳定但错」的页缓存副本 ⇒ 拿不到 O_DIRECT 就**不写 record**（rc=90）。
# 降级取证：ODIRECT_SHA_ALLOW_BUFFERED=1（告警 + buffered 值，只当线索）。
ODIRECT_SHA=${ODIRECT_SHA:-$ROOT/scripts/odirect-sha.py}
sha_direct() {   # sha_direct <文件> → 64 位 sha256；文件不存在 → 空；拿不到真值 → rc=90
	local f=$1 v
	[ -n "$f" ] && [ -e "$f" ] || return 0
	v=$(timeout -k 10 1800 python3 "$ODIRECT_SHA" --tsv --require-odirect "$f" 2>/dev/null \
		| awk -F'\t' 'NR==1{print $3}')
	if [ -z "$v" ] || [ "${#v}" -ne 64 ]; then
		if [ "${ODIRECT_SHA_ALLOW_BUFFERED:-0}" = 1 ]; then
			v=$(sha256sum "$f" | cut -d' ' -f1)
			echo "WARN sha_direct: $f 未走 O_DIRECT ⇒ buffered 值 $v（ODIRECT_SHA_ALLOW_BUFFERED=1；判据不可信，#513）" >&2
		else
			echo "REFUSE sha_direct: $f 拿不到 O_DIRECT 结果 ⇒ 不作判据（#513：buffered 可能是稳定但错的页缓存副本）" >&2
			echo "        降级取证：ODIRECT_SHA_ALLOW_BUFFERED=1 重跑（值只能当线索）" >&2
			return 90
		fi
	fi
	printf '%s\n' "$v"
}
# 测试接缝：ODIRECT_SHA_LIB_ONLY=1 ⇒ 只定义函数、不进主流程（反例用例不碰设备）
[ "${ODIRECT_SHA_LIB_ONLY:-0}" = 1 ] && { return 0 2>/dev/null || exit 0; }

usage() { sed -n '2,26p' "$0"; }

require_reset() {
	case "${1:-}" in
		por|cold|warm) return 0 ;;
		*) echo "[trial] ❌ --reset 必须是 por|cold|warm（暖复位样本对复位敏感问题无效，见 PITFALLS #166）" >&2; exit 2 ;;
	esac
}

# 从 manifest 取字段（值里可能含 '='，用 sub 剥掉键）
mfval() { awk -F= -v k="$1" '$1==k{sub(/^[^=]*=/,""); print; exit}' "$2" 2>/dev/null; }

# 设备健康门；回显一行 GATE=...，退码 0/3/1
device_gate() {
	local fix=${1:-0} slot=${2:-b}
	local reach
	reach=$(S 'echo up' 12)
	if [ "$reach" != "up" ]; then
		echo "[trial] GATE=FAIL 设备不可达（$TAB）——先起 SSH 通道（elden-net.sh）" >&2
		return 1
	fi
	if [ "$fix" = 1 ]; then
		echo "[trial] --fix：mark-successful $slot（写槽属性）"
		S "python3 /usr/local/sbin/slot-attr.py mark-successful $slot" 40 || true
	fi
	local show
	show=$(S 'python3 /usr/local/sbin/slot-attr.py show' 25)
	local line succ retry unboot
	line=$(printf '%s\n' "$show" | grep -E "boot_$slot " | head -1)
	succ=$(printf '%s' "$line" | grep -oE 'succ=[0-9]+' | head -1 | cut -d= -f2)
	retry=$(printf '%s' "$line" | grep -oE 'retry=[0-9]+' | head -1 | cut -d= -f2)
	unboot=$(printf '%s' "$line" | grep -oE 'unbootable=[0-9]+' | head -1 | cut -d= -f2)
	if [ -z "$retry" ]; then
		echo "[trial] GATE=WARN 读不到 boot_$slot 槽属性（slot-attr.py 缺失？）line='$line'" >&2
		return 3
	fi
	echo "[trial] boot_$slot: succ=${succ:-?} retry=${retry} unbootable=${unboot:-?}"
	if [ "${unboot:-0}" = 1 ]; then
		echo "[trial] GATE=FAIL boot_$slot 已 UNBOOTABLE——先救援（fastboot --set-active=<另一槽>，或清 bit7）并 mark-successful $slot" >&2
		return 1
	fi
	if [ "${succ:-0}" = 1 ]; then
		echo "[trial] GATE=OK"
		return 0
	fi
	if [ "${retry:-0}" -ge 3 ]; then
		echo '[trial] GATE=WARN succ=0（每次真开机倒计时）→ 建议先 trial.sh gate --fix' >&2
		return 3
	fi
	echo "[trial] GATE=FAIL succ=0 且 retry=${retry}<3——再几次真开机将置 UNBOOTABLE；停止循环、先救援" >&2
	return 1
}

write_record() {
	# 由 env 传字段：LABEL IMAGE RESET DEPLOY PROBE VERDICT LOGDIR NOTE
	mkdir -p "$TDIR"
	# manifest 命名 = 镜像 basename 去 .img（不依赖 vk 号：m1-baseline-f3 / armA-nobonded
	# 等描述性镜像名同样有 manifest，旧的 "$(_vk …)" 推导会得到空名 ⇒ 身份字段全丢）
	local mf="${IMAGE%.img}.manifest"
	local img_sha kernel_uts kernel_payload config_sha dtb_sha
	img_sha=""
	if [ -e "$IMAGE" ]; then
		# #513 硬门：身份字段必须 O_DIRECT；拿不到就拒绝写 record（不要一个可能错的 sha 进台账）
		img_sha=$(sha_direct "$IMAGE") || exit 90
		[ -n "$img_sha" ] || { echo "REFUSE trial: $IMAGE 读不到 sha ⇒ 不写 record" >&2; exit 90; }
	else
		img_sha="(absent)"
	fi
	if [ -f "$mf" ]; then
		kernel_uts=$(mfval kernel_uts "$mf")
		kernel_payload=$(mfval kernel_payload_sha256 "$mf")
		config_sha=$(mfval config_sha256 "$mf")
		dtb_sha=$(mfval dtb_packed_sha256 "$mf")
	else
		mf=""; kernel_uts=""; kernel_payload=""; config_sha=""; dtb_sha=""
	fi
	local stamp json rec
	stamp=$(date -u +%Y%m%dT%H%M%SZ)
	rec="$TDIR/${stamp}-${LABEL}.json"
	json=$(LABEL="$LABEL" TS="$(ts)" VK="$(_vk "$IMAGE")" IMAGE="$IMAGE" IMG_SHA="$img_sha" \
		MANIFEST="$mf" UTS="$kernel_uts" KPAYLOAD="$kernel_payload" CONFIG_SHA="$config_sha" \
		DTB_SHA="$dtb_sha" RESET="$RESET" DEPLOY="$DEPLOY" PROBE="$PROBE" VERDICT="$VERDICT" \
		LOGDIR="$LOGDIR" NOTE="$NOTE" python3 - <<'PY'
import json, os
k = {k.lower(): v for k, v in os.environ.items()}
print(json.dumps({
    "label": k["label"], "ts": k["ts"], "vk": k["vk"],
    "image": k["image"], "image_sha256": k["img_sha"], "manifest": k["manifest"],
    "kernel_uts": k["uts"], "kernel_payload_sha256": k["kpayload"],
    "config_sha256": k["config_sha"], "dtb_packed_sha256": k["dtb_sha"],
    "reset_type": k["reset"], "deploy": k["deploy"], "probe": k["probe"],
    "verdict": k["verdict"], "log_dir": k["logdir"], "note": k["note"],
}, ensure_ascii=False, indent=2))
PY
)
	printf '%s\n' "$json" > "$rec"
	[ -s "$rec" ] || { echo "[trial] ❌ record 写入失败：$rec" >&2; return 1; }
	# index 追加（时间倒序阅读用 tail；TSV 便于 rg/awk）
	[ -s "$INDEX" ] || printf 'ts\tlabel\tvk\treset\tdeploy\tverdict\timage_sha\tlog_dir\n' > "$INDEX"
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$(ts)" "$LABEL" "$(_vk "$IMAGE")" "$RESET" "$DEPLOY" "$VERDICT" "${img_sha:0:12}" "$LOGDIR" >> "$INDEX"
	echo "[trial] RECORD=$rec"
	echo "[trial] VERDICT=$VERDICT  reset=$RESET vk=$(_vk "$IMAGE")"
}

_vk() { basename "${1:-}" .img | grep -oE 'vk[0-9]+[A-Za-z0-9._-]*' | head -1; }

# ---------------------------------------------------------------- subcommands
cmd=${1:-}; shift || true
case "$cmd" in
	gate)
		# 设备锁：gate 只读槽属性，但两个 agent 同时 gate 会与刷写/实验互相踩（reports/device-ctl-integration-20261130.md
		# 候选 #8）。已持锁时库自己跳过（看 lib 导出的持锁标记；run 子命令在下面同一库取的锁）；
		# 退码映射不变：gate 仍只用 0/3/1 表 OK/WARN/FAIL（不换成 device-ctl 的 0/1/2/3）。
		. "$ROOT/scripts/lib-device-lock.sh"; device_lock_acquire
		fix=0; gslot=b
		while [ $# -gt 0 ]; do case "$1" in
			--fix) fix=1 ;;
			--slot) gslot=${2:-b}; shift ;;
			--slot=*) gslot=${1#--slot=} ;;
		esac; shift; done
		device_gate "$fix" "$gslot"; exit $? ;;

	record)
		LABEL=""; IMAGE=""; RESET=""; VERDICT=""; DEPLOY="none"; PROBE="none"; LOGDIR=""; NOTE=""
		while [ $# -gt 0 ]; do
			case "$1" in
				--label) LABEL=$2; shift ;;
				--image) IMAGE=$2; shift ;;
				--reset) RESET=$2; shift ;;
				--verdict) VERDICT=$2; shift ;;
				--deploy) DEPLOY=$2; shift ;;
				--probe) PROBE=$2; shift ;;
				--logdir) LOGDIR=$2; shift ;;
				--note) NOTE=$2; shift ;;
			esac
			shift
		done
		[ -n "$LABEL" ] || { echo "[trial] ❌ record 需要 --label" >&2; exit 2; }
		[ -n "$VERDICT" ] || { echo "[trial] ❌ record 需要 --verdict" >&2; exit 2; }
		require_reset "$RESET"
		write_record ;;

	run)
		LABEL=""; IMAGE=""; RESET=""; DEPLOY="none"; PROBE="none"; NOTE=""; FORCE=0; ASLOT=0; ASLOT_PREP=1
		MAXWAIT=${MAXWAIT:-300}   # 等 SSH 回来的预算（秒）；--max-wait 覆盖
		while [ $# -gt 0 ]; do
			case "$1" in
				--label) LABEL=$2; shift ;;
				--image) IMAGE=$2; shift ;;
				--reset) RESET=$2; shift ;;
				--deploy) DEPLOY=$2; shift ;;
				--probe) PROBE=$2; shift ;;
				--note) NOTE=$2; shift ;;
				--force) FORCE=1 ;;
				--a-slot) ASLOT=1 ;;
				--no-a-slot-prep) ASLOT_PREP=0 ;;
				--max-wait) MAXWAIT=$2; shift ;;
				--max-wait=*) MAXWAIT=${1#--max-wait=} ;;
			esac
			shift
		done
		[ -n "$LABEL" ] && [ -n "$IMAGE" ] || { echo "[trial] ❌ run 需要 --label 与 --image" >&2; exit 2; }
		require_reset "$RESET"
		if [ "$ASLOT" = 1 ]; then
			st=$(bash "$ROOT/scripts/uefi-a-slot-prepare.sh" --check 2>/dev/null | grep -oE 'STATUS=[A-Z_]+' | head -1)
			if [ "$st" != "STATUS=READY" ] && [ "$ASLOT_PREP" = 1 ]; then
				# B13 §3：分派入口幂等修复（脚本自带备份 + 写后读回；需要 SER 锁定目标）
				echo "[trial] a 槽 dtbo 非 READY（${st:-?}）⇒ 调 uefi-a-slot-prepare.sh（备份+写后读回）"
				SER=${SER:-} bash "$ROOT/scripts/uefi-a-slot-prepare.sh" || {
					echo "[trial] ❌ a 槽前置脚本失败：先 SER=<SN> scripts/uefi-a-slot-prepare.sh 人工过一遍，或改 --deploy fastboot-boot 零写盘路径" >&2
					exit 1; }
				st=$(bash "$ROOT/scripts/uefi-a-slot-prepare.sh" --check 2>/dev/null | grep -oE 'STATUS=[A-Z_]+' | head -1)
			fi
			if [ "$st" != "STATUS=READY" ]; then
				echo "[trial] ❌ a 槽前置不满足（${st:-?}）：先跑 scripts/uefi-a-slot-prepare.sh（幂等，带备份+读回），或改 --deploy fastboot-boot 零写盘路径" >&2
				exit 1
			fi
			echo "[trial] a 槽前置 OK（dtbo_a 已清零）"
		fi
		. "$ROOT/scripts/lib-device-lock.sh"; device_lock_acquire

		gslot=b; [ "$ASLOT" = 1 ] && gslot=a
		device_gate 0 "$gslot"; gate_rc=$?
		if [ "$gate_rc" = 1 ] && [ "$FORCE" != 1 ]; then
			echo "[trial] gate FAIL —— 中止（--force 可越权，但请先处理槽位）" >&2; exit 1
		fi

		case "$DEPLOY" in
			none) : ;;
			fastboot-boot)
				# PITFALLS #371：必须是显式目标；#584：输出不进管道（SIGPIPE 会打断 bulk 通道）；
				# #658：先证通道独占（孤儿 fastboot + 5 s getvar）。
				[ -n "${SER:-}" ] || { echo "[trial] ❌ --deploy fastboot-boot 需显式 SER=<SN>（禁止裸 fastboot）" >&2; exit 1; }
				. "$ROOT/scripts/lib-fastboot.sh"
				orph=$(fborphans)
				[ "$orph" = 0 ] || { echo "[trial] ❌ 本机有 $orph 个 fastboot 进程（#658）" >&2; exit 1; }
				fbprobe || {
					echo "[trial] ❌ 不在可用 fastboot（5 s getvar 无回显）。冷起需物理 POR + 按键（用户动作）。" >&2
					echo "        若只是想在已启动设备上取证，用 --deploy none。" >&2; exit 1; }
				IMGSZ=$(stat -c%s "$IMAGE" 2>/dev/null || echo 0)
				echo "[trial] fastboot boot $IMAGE (${IMGSZ} B)"
				fbx boot "$IMAGE"; rc=$?
				printf '%s\n' "$_FB_OUT" | tail -3
				[ "$rc" = 0 ] || echo "[trial] ⚠ fastboot boot rc=$rc（继续判 SSH 是否回来，不据此下结论）"
				;;
			*) echo "[trial] ❌ 未知 --deploy $DEPLOY" >&2; exit 2 ;;
		esac

		# 等 SSH 回来（部署后）
		# 2026-11-18 审计 R2 P2-9：旧版写死 30×5 s，忽略 --max-wait；冷起/RAM 变体常被判 NOROUTE。
		# P2-10：NOROUTE 分支只写 README，不留槽属性/getvar 现场 ⇒ 判读缺一半。
		# 2026-11-30：等 SSH 回来改走 device-ctl wait-ssh（统一设备锁 + timeout -k + cmd.log；
		# reports/device-ctl-integration-20261130.md 候选 #1）。本 run 已持锁并 export
		# 已持锁标记由 lib 导出（:242 的 device_lock_acquire）⇒ device-ctl 继承后不自锁；rc 语义不变：0=up，非 0=NOROUTE。
		_wait=${MAXWAIT:-300}
		ok=0
		timeout -k 5 $(( _wait + 60 )) "$ROOT/scripts/device-ctl" wait-ssh "$_wait" && ok=1
		if [ "$ok" != 1 ]; then
			VERDICT="NOROUTE"; LOGDIR="$TDIR/$(date -u +%Y%m%dT%H%M%SZ)-$LABEL"; mkdir -p "$LOGDIR"
			echo "[trial] 设备未起 SSH（预算 ${_wait}s，--max-wait 可调）" > "$LOGDIR/README.txt"
			# 现场：fastboot 侧槽属性 + getvar（有 SER 才发，避免猜设备）
			{
				echo "## fastboot devices"; timeout -k 2 10 fastboot devices 2>&1
				if [ -n "${SER:-}" ]; then
					for k in current-slot slot-unbootable:a slot-unbootable:b slot-retry-count:a slot-retry-count:b slot-successful:a slot-successful:b; do
						printf '%s: ' "$k"; timeout -k 2 10 fastboot -s "$SER" getvar "$k" 2>&1 | head -1
					done
				fi
				echo "## lsusb"; lsusb 2>/dev/null | grep -E '18d1:|17ef:|05c6:' || true
			} > "$LOGDIR/fastboot-site.txt" 2>&1
			echo "[trial] 现场见 $LOGDIR/fastboot-site.txt（槽属性/getvar/lsusb）" >&2
			write_record; exit 1
		fi

		LOGDIR="$TDIR/$(date -u +%Y%m%dT%H%M%SZ)-$LABEL"; mkdir -p "$LOGDIR"
		S 'uname -a; cat /proc/uptime; cat /proc/cmdline' >"$LOGDIR/env.txt" 2>&1
		S 'dmesg' >"$LOGDIR/dmesg.txt" 2>&1
		VERDICT="RAW"
		case "$PROBE" in
			q28)
				$SSH 'sh -s' < "$ROOT/scripts/q28-devprobe.sh" >"$LOGDIR/probe.txt" 2>&1 || true
				VERDICT=$(grep -oE 'VERDICT=[A-Z]+' "$LOGDIR/probe.txt" | head -1 | cut -d= -f2)
				[ -n "$VERDICT" ] || VERDICT="UNKNOWN"
				;;
			none) : ;;
			*) echo "[trial] 未知 --probe $PROBE（按 raw 记录）" >&2 ;;
		esac
		write_record ;;

	selftest)
		tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
		if ! TRIALS_DIR=$tmp bash "$0" record --label selftest --image "$OUT/boot-elden-vk64.img" \
			--reset por --verdict GOOD --note selftest >/dev/null; then
			echo "selftest FAIL: record 失败"; exit 1
		fi
		f1=$(ls "$tmp"/*.json 2>/dev/null | head -1)
		[ -n "$f1" ] || { echo "selftest FAIL: 无 JSON"; exit 1; }
		python3 -c "import json; d=json.load(open('$f1')); assert d['reset_type']=='por' and d['verdict']=='GOOD', d; print('selftest OK json:', d['label'], d['vk'])" || exit 1
		[ -s "$tmp/index.tsv" ] && echo "selftest OK index: $(wc -l < "$tmp/index.tsv") 行" || { echo "selftest FAIL index"; exit 1; }
		if TRIALS_DIR=$tmp bash "$0" record --label x --image i --reset bogus --verdict GOOD >/dev/null 2>&1; then
			echo "selftest FAIL: 非法 reset 未被拒"; exit 1
		fi
		echo "selftest PASS" ;;

	*)
		usage; exit 2 ;;
esac
