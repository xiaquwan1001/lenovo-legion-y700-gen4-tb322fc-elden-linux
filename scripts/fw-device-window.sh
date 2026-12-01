#!/bin/bash
# fw-device-window.sh — T83 三件固件的「设备窗执行预案」（2026-12-03）
#
# 对象（真源 = 下方 item_rows()；产物在 reports/artifacts/t83-fwgen/，
#       登记 sha/size 与该目录 MANIFEST.txt 逐字一致）：
#   ① haptic  awinic/y700-gen4-haptic.bin     ← haptic-gen-sine4.bin（4 条波形）
#   ② BDF     ath12k/PEACH/hw2.0/board-2.bin  ← board-2-peach-110e{,-novariant}.bin（按取证名字选）
#   ③ ACF     awinic/y700-gen4-speakers.bin   ← tools/fwgen/aw88461-acf.py 的 emit(reg)（现场生成）
#
# ★ 三条判据（写进脚本而不是只写报告，因为它们直接决定脚本形态）
#
#   ① **BDF 的第一步是取证，不是写。** ath12k_core_parse_bd_ie_board() 对 board 名做
#      `board_ie_len != strlen(boardname)` + `memcmp`（build/elden-tree/drivers/net/wireless/ath/ath12k/core.c:353-361）
#      ⇒ 名字差一个字符就 -ENOENT，静默回落 api1 的 board.bin（core.c:596-610）⇒ **换了件也「看起来没变化」**。
#      容器里 25 条原名全是 `device=1107`（WCN7850），本机 PCI 是 `17cb:110e`（PITFALLS #811）
#      ⇒ `--apply bdf` **必须**带 `--board-name '<驱动在 dmesg 里打出来的名字>'`；名字与两个已备容器的名字
#      不逐字相等时脚本拒绝执行（rc=2），并指回 tools/fwgen/board2-trim.sh --set-name 重新生成。
#      另：只有目标内核走 api_n 才会读这个容器 —— 7.3.1 口径
#      `wifi7/hw.c:822 .board_api1_only = true` 必须改 false 并重编；7.4.0（build/elden-tree）已无该字段，
#      `ath12k_core_fetch_bdf()` 恒先试 api_n（core.c:558-575）⇒ 那棵树不需要这一步。
#
#   ② **haptic 的 DT 是 `awinic,ram-waveform-index = <4>`**（sm8750-lenovo-elden.dts 的 i2c6 两路：
#      haptic-controller@5a/0x5b，两路都是 <4>）⇒ **只有 ≥4 条波形的 profile 能不动 DT 直接用**。
#      本项点名的候选 = **sine4**（4 × 102 采样，峰值 0.25/0.5/0.75/1.0；DT 选中的第 4 条 = 1.0 峰值）。
#      `haptic-gen-sine.bin`（1 条）**不能**直接换：aw86927_ram_load() 用
#      `waveform_index > (first - base - 1) / 4` 卡表长（build/elden-tree/drivers/input/misc/aw86927.c:792）
#      ⇒ probe 里 -EINVAL，input 设备根本不出现。
#      「不动 DT」的理由：改 DT 要重编 dtb + 走部署/重启窗口，而 4 条波形已经把「选哪条手感」留在 DT
#      一句数字里（要换手感只改那一句，不换件）——本件用 429 B 换掉一个重编窗口。
#
#   ③ **ACF 的 emit(reg) 只保证字节等价，不证明音色/保护行为。** 本机实测 emit(reg) 与厂家原件
#      逐字节相同（1792 B / sha 9f2a14b4…；原件本来就是 REG-only，4 条 DDE 全 data_type=4）
#      ⇒ 它能证明的只是「我方生成路径与原件一致」，证明不了音色、也证明不了保护参数
#      （保护参数不在这 1792 B 里，在芯片侧 + 驱动运行时 monitor）⇒ 上机必须**两侧 dmesg 对照 + 一次真播放**。
#
# 用法：
#   scripts/fw-device-window.sh --plan [item]           # 默认。离线打印每件：步骤/备份/回滚点/判据命令/阴性对照
#   scripts/fw-device-window.sh --apply  <item> [--dry-run]   # 备份(两侧sha)→put 候选→回读校验；失败自动回滚
#   scripts/fw-device-window.sh --verify <item>         # 功能判据（只读 + haptic 的一次 rebind）
#   scripts/fw-device-window.sh --rollback <item>       # 按备份复位并复核 sha
#   scripts/fw-device-window.sh --selftest              # mktemp 夹具（不碰设备、不联网）
#
#   item = haptic | bdf | acf
#   --apply bdf 必须带 --board-name '<取证到的名字>'（见判据 ①）；ACF 的 emit 输入 = FW_VENDOR_ROOT 下的厂家原件。
#
# 退出码：0 = 成功/判据全绿；1 = 判据红或（已）自动回滚；2 = 用法/取证名字不合法；3 = 需要人先做一件事
#         （重启后重跑，或先取证）；77 = 设备不可达（诚实 SKIP，不当 PASS）。
#
# 不变量：
#   · 设备写文件只走 scripts/device-ctl put|get（scp→.dctl-new→两侧 sha256→原子 mv→复核，PITFALLS #800）；
#     本脚本不裸 ssh 写文件、不 `ssh 'cat > f'`。
#   · 备份目录固定 FW_BACKUP_DIR（默认 /root/fw-backup-20261203/，与 T83 前一批 20261201 分开），
#     备份动作 = get 原件到宿主 → put 到备份目录 → 复核设备侧备份 sha == 原件 sha；并写 ledger.tsv。
#   · 任一步失败（上传 sha 不符 / 落位后回读不符）⇒ 立即用备份把该件复位并复核，再返回 rc=1。
#   · BDF 的重新 probe **不用 unbind**（本机实测 unbind 活设备会挂内核，scripts/ath12k-retry.sh 头注）；
#     一律靠重启，所以 --verify bdf|acf 先查「件比内核启动时间新 ⇒ 还没被读过」并 rc=3。
#
# 环境变量：FW_DEV_ROOT（默认 /lib/firmware）、FW_VENDOR_ROOT（默认 /opt/elden/mobian-rootfs/lib/firmware）、
#           FW_ARTIFACT_DIR、FW_BACKUP_DIR、FW_ACF_TOOL、FW_ACF_CARD_LINES（声卡行数基线，默认 2）、
#           FW_WORK_DIR（宿主暂存）、FW_SSH（默认 elden-root）、FW_ITEM_TABLE（覆盖件表，仅 selftest）、
#           FW_DEV_STUB=1（设备侧命令改本机执行，仅 selftest）、FW_DEV_STUB_CORRUPT=1（模拟写坏，仅 selftest）。

set -u

SELFDIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELFDIR/.." && pwd)
DCTL="$SELFDIR/device-ctl"

FW_DEV_ROOT=${FW_DEV_ROOT:-/lib/firmware}
FW_VENDOR_ROOT=${FW_VENDOR_ROOT:-/opt/elden/mobian-rootfs/lib/firmware}
FW_ARTIFACT_DIR=${FW_ARTIFACT_DIR:-$REPO/reports/artifacts/t83-fwgen}
FW_BACKUP_DIR=${FW_BACKUP_DIR:-/root/fw-backup-20261203}
FW_ACF_TOOL=${FW_ACF_TOOL:-$REPO/tools/fwgen/aw88461-acf.py}
FW_ACF_CARD_LINES=${FW_ACF_CARD_LINES:-2}
FW_SSH=${FW_SSH:-elden-root}
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
WORK=${FW_WORK_DIR:-$REPO/out/fw-device-window/$STAMP}

info() { printf '[info] %s\n' "$*"; }
pass() { printf '[ ok ] %s\n' "$*"; }
warn() { printf '[warn] %s\n' "$*"; }
fail() { printf '[FAIL] %s\n' "$*"; }
note() { printf '[note] %s\n' "$*"; }

shq() { # 单引号包裹（设备侧命令里嵌路径/名字用）
	local s=$1
	s=${s//\'/\'\\\'\'}
	printf "'%s'" "$s"
}

# ---------- 件表（真源）----------
# 列：item|rel(相对 FW_DEV_ROOT)|候选件|size|sha256|reload(rebind|reboot)
item_rows() {
	if [ -n "${FW_ITEM_TABLE:-}" ]; then
		cat "$FW_ITEM_TABLE"
		return 0
	fi
	cat <<'EOF'
haptic|awinic/y700-gen4-haptic.bin|haptic-gen-sine4.bin|429|7f81d4b16e5b5a0c473b8c6abbd6fef6fb463f614b5b311796f81211a3f74440|rebind
bdf|ath12k/PEACH/hw2.0/board-2.bin|board-2-peach-110e.bin|113328|e9fabace716e62ca9f62caa3ebc7b54ffeb395a97c38ac3007230c70336e6da6|reboot
acf|awinic/y700-gen4-speakers.bin|acf:emit-reg|1792|9f2a14b4148c7dc4bc54f3a38d859a4939101e0e32387a626d62237b88074bb4|reboot
EOF
}

item_row() { item_rows | awk -F'|' -v i="$1" '$1==i{print;exit}'; }
item_field() { item_row "$1" | awk -F'|' -v n="$2" '{print $n}'; }
item_exists() { [ -n "$(item_row "$1")" ]; }
item_list() { item_rows | cut -d'|' -f1 | tr '\n' ' '; }

# BDF 的两个已备容器名（= 容器里 BoardNames[0] 的原文；驱动侧精确 memcmp，所以这里也精确比）
BDF_NAME_VARIANT='bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger'
BDF_NAME_NOVARIANT='bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255'

# ---------- 设备访问（唯一入口 device-ctl；stub 时改本机执行，仅 selftest）----------
dev_sh() { # dev_sh '<sh code>'
	# </dev/null：ssh -n 不转发 stdin，且会吞掉调用方 while-read 的 stdin
	if [ "${FW_DEV_STUB:-}" = 1 ]; then
		sh -c "$1" </dev/null
	else
		"$DCTL" ssh "$1" </dev/null
	fi
}

dev_require() {
	[ "${FW_DEV_STUB:-}" = 1 ] && return 0
	if ! "$DCTL" wait-ssh 20 >/dev/null 2>&1; then
		fail "设备不可达（$FW_SSH）——按项目口径诚实 SKIP（77），不当 PASS"
		return 77
	fi
	return 0
}

dev_sha() { dev_sh "sha256sum -- $(shq "$1") 2>/dev/null | cut -c1-64" | tr -d '[:space:]'; }
dev_size() { dev_sh "stat -c %s -- $(shq "$1") 2>/dev/null" | tr -d '[:space:]'; }

dev_push() { # <local> <dev abs> —— 真机走 device-ctl put（内部已做两侧 sha + 原子 mv）
	if [ "${FW_DEV_STUB:-}" = 1 ]; then
		mkdir -p "$(dirname "$2")" || return 1
		cp -- "$1" "$2" || return 1
		# selftest 专用：模拟「写进去的字节与本地不同」。只作用于**设备件**那一次（备份目录的 put 不扰动），
		# 且只发一次，这样「检测到不符 → 用备份复位」这条路径能被真正走到。
		if [ "${FW_DEV_STUB_CORRUPT:-}" = 1 ] &&
			[ ! -e "${FW_WORK_DIR:-/nonexistent}/.corrupt-used" ]; then
			case "$2" in
			"${FW_BACKUP_DIR:?}"/*) : ;;
			*)
				mkdir -p "$FW_WORK_DIR" 2>/dev/null
				: >"$FW_WORK_DIR/.corrupt-used" 2>/dev/null
				printf 'X' >>"$2"
				;;
			esac
		fi
		return 0
	fi
	"$DCTL" put "$1" "$2" </dev/null || return 1
}

dev_pull() { # <local> <dev abs> —— 真机走 device-ctl get（内部比对两侧 sha 后才算成功）
	if [ "${FW_DEV_STUB:-}" = 1 ]; then
		cp -- "$2" "$1" || return 1
		return 0
	fi
	"$DCTL" get "$2" "$1" </dev/null || return 1
}

local_sha() { sha256sum -- "$1" 2>/dev/null | cut -c1-64; }
local_size() { wc -c <"$1" 2>/dev/null | tr -d '[:space:]'; }

# ---------- 候选件解析 ----------
CAND=""
CAND_SHA=""
CAND_SIZE=""

acf_generate() { # <out>  —— 由厂家原件 emit(reg) 现场生成（判据 ③：只证字节等价）
	local src="$FW_VENDOR_ROOT/awinic/y700-gen4-speakers.bin"
	if [ ! -f "$src" ]; then
		fail "缺 ACF 厂家原件 $src（emit(reg) 的输入；可用 FW_VENDOR_ROOT 覆盖）"
		return 1
	fi
	[ -f "$FW_ACF_TOOL" ] || {
		fail "缺 $FW_ACF_TOOL"
		return 1
	}
	mkdir -p "$WORK" || return 1
	python3 "$FW_ACF_TOOL" emit "$src" --sections reg -o "$1" >/dev/null || {
		fail "aw88461-acf.py emit 失败"
		return 1
	}
	return 0
}

cand_resolve() { # <item> → CAND / CAND_SHA / CAND_SIZE
	local item=$1 cand
	CAND_SHA=$(item_field "$item" 5)
	CAND_SIZE=$(item_field "$item" 4)
	cand=$(item_field "$item" 3)
	case "$cand" in
	acf:*)
		CAND="$WORK/aw88461-emit-reg.bin"
		acf_generate "$CAND" || return 1
		;;
	*)
		CAND="$FW_ARTIFACT_DIR/$cand"
		;;
	esac
	return 0
}

vendor_sha_expected() { # <item> → 厂家原件 sha（与 reports/artifacts/t83-fwgen/MANIFEST.txt 同源）
	case "$1" in
	haptic) printf '%s' 6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3 ;;
	bdf) printf '%s' 1abee7132dbccb523cca44a8de4e8968aa7bf5a5fcc032c338f687f94ea5bf4e ;;
	acf) printf '%s' 9f2a14b4148c7dc4bc54f3a38d859a4939101e0e32387a626d62237b88074bb4 ;;
	esac
}

cand_check() { # 登记值校验：候选件存在、sha/size 与件表一致（否则 rc=1，--apply 拒绝执行）
	[ -n "$CAND" ] || { fail "候选件未解析"; return 1; }
	[ -f "$CAND" ] || { fail "候选件缺失：$CAND"; return 1; }
	local s z
	s=$(local_sha "$CAND")
	z=$(local_size "$CAND")
	if [ "$s" != "$CAND_SHA" ]; then
		fail "候选件 sha 与登记值不符：$CAND cand=$s table=$CAND_SHA"
		return 1
	fi
	if [ "$z" != "$CAND_SIZE" ]; then
		fail "候选件 size 与登记值不符：$CAND cand=$z table=$CAND_SIZE"
		return 1
	fi
	return 0
}

bdf_pick() { # <取证到的 board 名> → 改写 bdf 行的候选/size/sha（两个容器名逐字匹配）
	case "$1" in
	"$BDF_NAME_VARIANT")
		CAND="$FW_ARTIFACT_DIR/board-2-peach-110e.bin"
		CAND_SHA=e9fabace716e62ca9f62caa3ebc7b54ffeb395a97c38ac3007230c70336e6da6
		CAND_SIZE=113328
		;;
	"$BDF_NAME_NOVARIANT")
		CAND="$FW_ARTIFACT_DIR/board-2-peach-110e-novariant.bin"
		CAND_SHA=c498684099052ed1b6b2f2e28d1d2b3fd24db6885b910695e64e0de9cea0b038
		CAND_SIZE=113372
		;;
	*)
		fail "取证名字与两个已备容器都不逐字相等，拒绝执行（判据 ①：驱动是 strlen+memcmp 精确匹配）"
		printf '  收到 : %s\n' "$1"
		printf '  已备 :\n    %s\n    %s\n' "$BDF_NAME_VARIANT" "$BDF_NAME_NOVARIANT"
		printf '  下一步：若名字里 qmi-chip-id / qmi-board-id / variant 任一段与上面不同，说明容器缺这条，\n'
		printf '          回宿主用 tools/fwgen/board2-trim.sh --set-name 生成新容器（载荷不动）后重跑。\n'
		return 2
		;;
	esac
	return 0
}

# ---------- --plan（离线：设备状态一律用「运行时再测」的占位说法，不连设备）----------
plan_item() {
	local item=$1 rel cand reload
	rel=$(item_field "$item" 2)
	cand=$(item_field "$item" 3)
	reload=$(item_field "$item" 6)
	case "$cand" in acf:*) cand='(emit(reg) 现场生成：tools/fwgen/aw88461-acf.py emit <厂家原件> --sections reg) 1792 B' ;; esac
	printf '\n================ %s · %s ================\n' "$item" "$rel"
	printf '设备路径 : %s/%s\n' "$FW_DEV_ROOT" "$rel"
	printf '候选件   : %s\n' "$cand"
	printf '登记     : size=%s sha=%s\n' "$(item_field "$item" 4)" "$(item_field "$item" 5)"
	printf '备份目录 : %s/%s（apply 的第一步 = get 原件→put 到备份目录→复核备份 sha == 原件 sha）\n' \
		"$FW_BACKUP_DIR" "$rel"
	printf '回滚点   : 上述备份文件 + %s/ledger.tsv 的 items 行；回滚命令 = %s --rollback %s\n' \
		"$FW_BACKUP_DIR" "scripts/fw-device-window.sh" "$item"
	printf '重载方式 : %s\n' "$reload"
	case "$item" in
	haptic) plan_haptic ;;
	bdf) plan_bdf ;;
	acf) plan_acf ;;
	esac
}

plan_haptic() {
	cat <<EOF
判据 ②（为什么是 sine4）：DT \`awinic,ram-waveform-index = <4>\`（i2c6 haptic-controller@5a/@5b 两路都是 <4>）
  ⇒ 只有 ≥4 条波形的 blob 能不动 DT 直接用。sine4 = 4×102 采样（峰值 0.25/0.5/0.75/1.0），
  DT 选中的第 4 条 = 1.0 峰值。\`haptic-gen-sine.bin\`（1 条）直接换 ⇒ aw86927.c:792 表长检查 ⇒ -EINVAL，
  probe 失败、input 设备不出现。不动 DT 的理由 = 改 DT 要重编 dtb + 部署/重启窗口；
  4 条波形把「选哪条手感」留在 DT 一句数字里，想换手感改数字即可，不用换件。

步骤（设备窗，逐条跑）：
  1) scripts/fw-device-window.sh --apply haptic      # 备份 + put + 回读校验（失败自动回滚）
  2) scripts/fw-device-window.sh --verify haptic     # 自动跑下面判据 + 打印人工一步

判据命令（--verify 内联；可手敲复核）：
  ssh $FW_SSH 'dmesg | wc -l'                        # 先记行数 n
  ssh $FW_SSH 'for a in 6-005a 6-005b; do echo \$a > /sys/bus/i2c/drivers/aw86927-haptics/unbind; \\
              echo \$a > /sys/bus/i2c/drivers/aw86927-haptics/bind; done; sleep 2; dmesg | tail -n +n+1'
  ssh $FW_SSH 'ls -l /sys/bus/i2c/drivers/aw86927-haptics/6-005a /sys/bus/i2c/drivers/aw86927-haptics/6-005b'
  ssh $FW_SSH 'for f in /sys/class/input/input*/name; do cat \$f; done | grep -cx aw86927-haptics'

通过（全绿才算过）：
  · 新增 dmesg 无 \`Failed to init aw86927 sram\`（aw86927.c:1123；回读不一致返回 -EILSEQ=-84，
    驱动不回显 "EILSEQ" 字样，所以判据只能按这句 + 附加码认：\`-84\` 或 \`-22\` 都算红）
  · /sys/bus/i2c/drivers/aw86927-haptics/6-005a 与 6-005b 都在（rebind 真的成功）
  · input 设备 name == aw86927-haptics 的个数 == 2
人工一步（自动化判据不覆盖手感）：fftest /dev/input/eventN 选 aw86927-haptics，左右各发一次 FF_RUMBLE，
  两路都要有可感震动；手感很弱/发麻 = 幅度未标定（预期内，不是失败）。

阴性对照（证明这组判据会红）：
  把候选换成 reports/artifacts/t83-fwgen/haptic-gen-sine.bin（1 条波形，111 B）再跑同一条判据 ⇒
  probe 必打 \`Failed to init aw86927 sram: -22\`、input 个数 0 ⇒ 判据红。
  若阴性对照也是绿的，说明判据没生效（多半是 rebind 没成功/看的是旧 dmesg 段），先修判据再谈结论。
EOF
}

plan_bdf() {
	cat <<EOF
判据 ①（第一步是取证，不是写）：ath12k_core_parse_bd_ie_board() 用 \`board_ie_len != strlen(boardname)\`
  + \`memcmp\`（core.c:353-361）做**精确**匹配 ⇒ 名字差一个字符就 -ENOENT，静默回落 api1 的 board.bin
  （core.c:596-610）。容器里原 25 条名字全是 \`device=1107\`（WCN7850），本机 PCI = \`17cb:110e\`
  （PITFALLS #811）⇒ 名字不对时换件与不换件在功能上观察不到差别。

步骤（设备窗，顺序不可换）：
  0) 取证（只读，不改任何东西）：让驱动把**它真正想要的名字**打出来 ——
       ssh $FW_SSH 'dmesg | grep -iE "ath12k.*board|failed to fetch board data" | tail -20'
     冷起首探常伴 \`failed to start mhi: -110\`（既有噪声，scripts/ath12k-retry.sh 兜底重探）；
     真正的判据在第二次 probe 之后。拿到形如
       bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255[,variant=...]
     的那一行；与已备的两个容器名逐字比对（variant=LE_Eiger ↔ board-2-peach-110e.bin；
     无 variant ↔ board-2-peach-110e-novariant.bin）。都不相等 ⇒ 停，回宿主用
     tools/fwgen/board2-trim.sh --set-name 重新生成容器（载荷不动），不要猜着装。
  1) scripts/fw-device-window.sh --apply bdf --board-name '<取证到的名字>'
     不带 --board-name ⇒ 脚本拒绝执行（rc=2）——这是判据 ① 的机器形态。
  2) 重启（板子对活 ath12k 设备 unbind 会挂内核，scripts/ath12k-retry.sh 头注；所以不热重载）
  3) scripts/fw-device-window.sh --verify bdf      # 件比启动新 ⇒ 直接 rc=3 让你先重启

内核前置（否则容器进了也读不到 api_n）：
  · 7.3.1 口径：wifi7/hw.c:822 \`.board_api1_only = true\` 必须改 false 并重编（scripts/build-kernel.sh）
  · 7.4.0（build/elden-tree）：已无 board_api1_only 字段，ath12k_core_fetch_bdf() 恒先试 api_n
    （core.c:558-575）⇒ 那棵树不需要这一步。上机前先确认在跑哪个口径（uname -r）。

判据命令：
  ssh $FW_SSH 'stat -c %Y /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin; awk "/^btime/{print \\\$2}" /proc/stat'
  ssh $FW_SSH 'dmesg | grep -icE "failed to fetch board data|failed to fetch board.bin|qmi failed to load board data file"'
  ssh $FW_SSH 'grep -acF "$BDF_NAME_VARIANT" /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin'
  ssh $FW_SSH 'ip -br link show wlan0; iw dev wlan0 link'

通过：
  · 件 mtime ≤ 内核 btime（= 这次 probe 真读过它；否则 rc=3 要求重启）
  · dmesg 全文 0 条 \`failed to fetch board data\` / \`failed to fetch board.bin\` /
    \`qmi failed to load board data file\`（\`failed to start mhi: -110\` 不算，那是既有噪声）
  · 装的容器里含取证名字（grep -acF 命中 1）
  · wlan0 在、\`iw dev wlan0 link\` 里有 \`Connected to\`；顺带记 \`iw reg get\`（api_n 后 regdb 来自容器那份 24310 B）

阴性对照（证明判据会红）：装 reports/artifacts/t83-fwgen/board-2-le-eiger.bin（名字保持 device=1107）
  重启后跑同一组判据 ⇒ 必出现 \`failed to fetch board data for bus=pci,...,device=110e,...\` 且回落 board.bin
  ⇒ 判据红、WiFi 仍「能用」（这正是 #811 说的静默回落），两者同时成立才算判据有效。
EOF
}

plan_acf() {
	cat <<EOF
判据 ③（emit(reg) 的边界）：本机实测 emit(reg) 与厂家原件**逐字节相同**（1792 B / sha 9f2a14b4…；
  原件本来就 REG-only，4 条 DDE 全 data_type=4）⇒ 它证明「我方生成路径 == 原件」，**不证明**音色、
  也不证明保护行为（保护参数不在这 1792 B 里，在芯片侧 + 驱动运行时 monitor）。
  因此本件的验收不是「换完能出声」，而是「两侧 dmesg 对照 + 一次真播放」。
  ⇒ 因为字节等价，--apply acf 在设备件仍是厂家原件时是**恒等操作**（sha 相同会直接报 same），
     这是预期结果；本件的价值 = 把生成链与上机基线固定下来，供以后改 REG 值时比对。

步骤（设备窗）：
  1) scripts/fw-device-window.sh --apply acf         # 生成 emit(reg) → 比对设备件 sha → 备份/落位/回读
  2) scripts/fw-device-window.sh --verify acf        # 件比启动新 ⇒ rc=3 要求重启（aw88461 在 probe 时读 ACF）

判据命令：
  ssh $FW_SSH 'dmesg | grep -icE "amplifier profile load failed|CheckSum Fail|act_crc8|parse reg bin with hdr failed|unexpected chip ID"'
  ssh $FW_SSH 'readlink /sys/bus/i2c/devices/9-0034/driver; readlink /sys/bus/i2c/devices/9-0037/driver'
  ssh $FW_SSH 'aplay -l 2>/dev/null | grep -c "^card "'

通过：
  · 上述 dmesg 计数 == 0（aw88461.c:513 / aw88395 的 crc8、字节和、reg_num 三个失败点都不出现）
  · 9-0034 与 9-0037 都绑在 aw88461 驱动下
  · aplay -l 的 card 行数 == $FW_ACF_CARD_LINES（2026-12-01 实机基线 2 行；改了硬件口径用 FW_ACF_CARD_LINES 覆盖）
人工一步（判据 ③ 的另一半，自动化不覆盖）：
  speaker-test -c2 -twav -l1（或播放同一段音频）；通过 = 左右两路都出声、连播数分钟无突然静音/异常发热
  （HMUTE 保护误触发 = 红），音量调节连续可闻无跳变。

阴性对照（证明判据会红）：用 tools/fwgen/aw88461-acf.py emit --sections dsp 生成 80 B 空容器
  （sec_num == 0）换上并重启 ⇒ dmesg 必打 \`amplifier profile load failed\`（驱动拒载）⇒ 判据红。
  若装上后 dmesg 仍 0 条，说明判据读错了面（比如看的是旧启动的 dmesg），先修判据再谈结论。
EOF
}

cmd_plan() {
	local item=${ITEM:-}
	if [ -n "$item" ]; then
		item_exists "$item" || {
			fail "未知件 '$item'（可选：$(item_list)）"
			return 2
		}
		plan_item "$item"
	else
		note "件表：$(item_list)｜备份目录 $FW_BACKUP_DIR｜本命令离线，不连设备"
		local i
		for i in $(item_list); do plan_item "$i"; done
	fi
	return 0
}

# ---------- --apply ----------
cmd_apply() {
	local item=${ITEM:-}
	item_exists "$item" || {
		fail "--apply 需要一个件名（可选：$(item_list)）"
		return 2
	}
	local rel reload devpath
	rel=$(item_field "$item" 2)
	reload=$(item_field "$item" 6)
	devpath="$FW_DEV_ROOT/$rel"

	if [ "$item" = bdf ]; then
		if [ -z "$BOARD_NAME" ]; then
			fail "--apply bdf 必须带 --board-name '<dmesg 取证到的 board 名>'（判据 ①：第一步是取证不是写）"
			printf '  取证：ssh %s '\''dmesg | grep -iE "ath12k.*board|failed to fetch board data" | tail -20'\''\n' "$FW_SSH"
			return 2
		fi
		bdf_pick "$BOARD_NAME" || return 2
	else
		cand_resolve "$item" || return 1
	fi
	cand_check || return 1

	if [ "$DRY" = 1 ]; then
		printf '[dry-run] 将执行（件 %s）：\n' "$item"
		printf '  1) device-ctl get  %s  %s/before.%s\n' "$devpath" "$WORK" "$(basename "$rel")"
		printf '  2) device-ctl ssh  '\''mkdir -p %s/%s'\''\n' "$FW_BACKUP_DIR" "$(dirname "$rel")"
		printf '  3) device-ctl put  %s/before.%s  %s/%s\n' "$WORK" "$(basename "$rel")" "$FW_BACKUP_DIR" "$rel"
		printf '  4) 复核设备侧备份 sha == 原件 sha\n'
		printf '  5) device-ctl put  %s  %s\n' "$CAND" "$devpath"
		printf '  6) device-ctl get  %s  %s/after.%s  → 比对 sha == %s\n' "$devpath" "$WORK" "$(basename "$rel")" "$CAND_SHA"
		printf '  7) 失败则 device-ctl put 备份 → %s 复位并复核\n' "$devpath"
		printf '  8) 追加 %s/ledger.tsv\n' "$FW_BACKUP_DIR"
		return 0
	fi

	dev_require || return $?

	# 0) 现状
	local before_sha before_size
	before_sha=$(dev_sha "$devpath")
	if [ -z "$before_sha" ]; then
		fail "设备上读不到 $devpath（路径/权限不对？）——不动任何东西"
		return 1
	fi
	before_size=$(dev_size "$devpath")
	info "$item：设备件 $before_sha（$before_size B）→ 候选 $CAND_SHA（$CAND_SIZE B）"
	local vsha
	vsha=$(vendor_sha_expected "$item")
	if [ -n "$vsha" ] && [ "$before_sha" != "$vsha" ]; then
		warn "$item：设备件既不是候选件也不是已知厂家原件（$vsha）——先查为什么，别把未知字节覆盖掉"
	fi

	if [ "$before_sha" = "$CAND_SHA" ]; then
		pass "$item：设备件与候选件的 sha 相同（$CAND_SHA）——无需换装（nothing to do）"
		if [ "$item" = acf ]; then
			note 'ACF 的 emit(reg) 与厂家原件逐字节等价 ⇒ 恒等操作是预期结果（判据 ③）；判据仍要跑。'
		fi
		return 0
	fi

	if [ "$item" = bdf ]; then
		warn 'BDF 前置：目标内核必须走 api_n（7.3.1 需 wifi7/hw.c:822 .board_api1_only=false；7.4.0 天然走 api_n），否则换件读不到'
	fi

	mkdir -p "$WORK" || return 1
	local bl
	bl="$WORK/before.$(basename "$rel")"

	# 1) 备份：get 原件（两侧 sha 由 device-ctl get 校验）→ put 到备份目录 → 复核备份 sha
	info "备份：$devpath → $FW_BACKUP_DIR/$rel"
	if ! dev_pull "$bl" "$devpath"; then
		fail "$item：取原件失败（device-ctl get）；未写任何东西"
		return 1
	fi
	local bl_sha
	bl_sha=$(local_sha "$bl")
	if [ "$bl_sha" != "$before_sha" ]; then
		fail "$item：宿主副本 sha（$bl_sha）≠ 设备件 sha（$before_sha）"
		return 1
	fi
	if ! dev_sh "mkdir -p -- $(shq "$FW_BACKUP_DIR/$(dirname "$rel")")"; then
		fail "$item：建备份目录失败 $FW_BACKUP_DIR"
		return 1
	fi
	if ! dev_push "$bl" "$FW_BACKUP_DIR/$rel"; then
		fail "$item：备份落位失败（device-ctl put → $FW_BACKUP_DIR/$rel）"
		return 1
	fi
	local bk_sha
	bk_sha=$(dev_sha "$FW_BACKUP_DIR/$rel")
	if [ "$bk_sha" != "$before_sha" ]; then
		fail "$item：备份复核不符 backup=$bk_sha 原件=$before_sha"
		return 1
	fi
	pass "$item：备份 OK → $FW_BACKUP_DIR/$rel（$bk_sha）"

	# 2) 落位候选件（device-ctl put 内部：scp→两侧 sha→原子 mv→复核）
	info "落位：$CAND → $devpath"
	if ! dev_push "$CAND" "$devpath"; then
		fail "$item：落位失败；用备份复位"
		restore_item "$item" "$bl"
		return 1
	fi

	# 3) 写后回读校验（不信「命令没报错」）
	local after_sha al
	al="$WORK/after.$(basename "$rel")"
	after_sha=$(dev_sha "$devpath")
	if [ "$after_sha" = "$CAND_SHA" ] && dev_pull "$al" "$devpath"; then
		if [ "$(local_sha "$al")" = "$CAND_SHA" ]; then
			pass "$item：写后回读 OK（两侧 == $CAND_SHA）"
		else
			fail "$item：回读 sha 不符（宿主 $(local_sha "$al") ≠ $CAND_SHA）；自动回滚"
			restore_item "$item" "$bl"
			return 1
		fi
	else
		fail "$item：落位后设备侧 sha=${after_sha:-<空>} ≠ $CAND_SHA；自动回滚"
		restore_item "$item" "$bl"
		return 1
	fi

	ledger_add "$item" "$rel" "$before_sha" "$CAND_SHA" apply
	pass "$item：apply 完成（before=$before_sha after=$CAND_SHA）"
	case "$reload" in
	reboot)
		printf '[next] 该件在 probe 时一次性读取 ⇒ 重启后再跑：scripts/fw-device-window.sh --verify %s\n' "$item"
		;;
	*)
		printf '[next] 跑判据：scripts/fw-device-window.sh --verify %s\n' "$item"
		;;
	esac
	return 0
}

restore_item() { # <item> <本地原件副本>
	local item=$1 src=$2 rel devpath
	rel=$(item_field "$item" 2)
	devpath="$FW_DEV_ROOT/$rel"
	info "$item：回滚 → $devpath"
	if dev_push "$src" "$devpath"; then
		local s
		s=$(dev_sha "$devpath")
		if [ "$s" = "$(local_sha "$src")" ]; then
			pass "$item：已复位（$s）"
			ledger_add "$item" "$rel" "$s" '-' rollback-auto
			return 0
		fi
		fail "$item：复位后 sha 仍不符（$s）——人工介入：$FW_BACKUP_DIR/$rel"
		return 1
	fi
	fail "$item：复位上传播失败——人工介入：$FW_BACKUP_DIR/$rel"
	return 1
}

ledger_add() { # <item> <rel> <sha_a> <sha_b> <action>
	dev_sh "printf '%s\t%s\t%s\t%s\t%s\t%s\n' $(shq "$1") $(shq "$2") $(shq "$3") $(shq "$4") $(shq "$STAMP") $(shq "$5") >> $(shq "$FW_BACKUP_DIR/ledger.tsv")" >/dev/null || {
		warn "ledger 追加失败（$FW_BACKUP_DIR/ledger.tsv）"
		return 1
	}
	return 0
}

# ---------- --rollback ----------
cmd_rollback() {
	local item=${ITEM:-}
	item_exists "$item" || {
		fail "--rollback 需要一个件名（可选：$(item_list)）"
		return 2
	}
	local rel devpath
	rel=$(item_field "$item" 2)
	devpath="$FW_DEV_ROOT/$rel"
	dev_require || return $?

	local bsha
	bsha=$(dev_sha "$FW_BACKUP_DIR/$rel")
	if [ -z "$bsha" ]; then
		fail "$item：备份不存在（$FW_BACKUP_DIR/$rel）——没 --apply 过，或备份目录被清理"
		return 1
	fi
	info "$item：备份 $FW_BACKUP_DIR/$rel（$bsha）"
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl get %s %s/restore.%s → device-ctl put → %s → 复核 sha == %s\n' \
			"$FW_BACKUP_DIR/$rel" "$WORK" "$(basename "$rel")" "$devpath" "$bsha"
		return 0
	fi
	mkdir -p "$WORK" || return 1
	local rl
	rl="$WORK/restore.$(basename "$rel")"
	if ! dev_pull "$rl" "$FW_BACKUP_DIR/$rel"; then
		fail "$item：取备份失败"
		return 1
	fi
	if [ "$(local_sha "$rl")" != "$bsha" ]; then
		fail "$item：备份副本 sha 与设备侧备份不符"
		return 1
	fi
	if ! dev_push "$rl" "$devpath"; then
		fail "$item：回滚落位失败"
		return 1
	fi
	local s
	s=$(dev_sha "$devpath")
	if [ "$s" != "$bsha" ]; then
		fail "$item：回滚后 sha 不符（disk=$s expect=$bsha）"
		return 1
	fi
	ledger_add "$item" "$rel" "$bsha" '-' rollback
	pass "$item：已回滚（$s）"
	case "$(item_field "$item" 6)" in
	reboot) printf '[next] 重启后跑 scripts/fw-device-window.sh --verify %s 确认回到基线\n' "$item" ;;
	*) printf '[next] 跑 scripts/fw-device-window.sh --verify %s 确认回到基线\n' "$item" ;;
	esac
	return 0
}

# ---------- --verify ----------
need_reboot() { # <dev abs> → 0 = 件比内核启动新（还没被 probe 读过）
	local out mtime btime
	out=$(dev_sh "stat -c %Y -- $(shq "$1") 2>/dev/null; awk '/^btime/{print \$2}' /proc/stat 2>/dev/null")
	mtime=$(printf '%s\n' "$out" | sed -n 1p | tr -d '[:space:]')
	btime=$(printf '%s\n' "$out" | sed -n 2p | tr -d '[:space:]')
	case "$mtime" in ''|*[!0-9]*) return 1 ;; esac
	case "$btime" in ''|*[!0-9]*) return 1 ;; esac
	[ "$mtime" -gt "$btime" ]
}

dmesg_count() { # <ERE> → 命中行数
	dev_sh "dmesg 2>/dev/null | grep -icE $(shq "$1")" | tr -d '[:space:]'
}

verify_common_sha() { # <item> <devpath> → 设备件 == 候选件？（stub 下这是唯一判据面）
	local item=$1 devpath=$2 cur
	cur=$(dev_sha "$devpath")
	if [ "$cur" = "$CAND_SHA" ]; then
		pass "$item：设备件 sha == 候选件（$CAND_SHA）"
		return 0
	fi
	fail "$item：设备件 sha=$cur ≠ 候选件 $CAND_SHA（没换成功，或已被回滚）"
	return 1
}

verify_haptic() {
	local rel devpath rc=0 n delta cnt
	rel=$(item_field haptic 2)
	devpath="$FW_DEV_ROOT/$rel"
	cand_resolve haptic || return 1
	verify_common_sha haptic "$devpath" || rc=1
	if [ "${FW_DEV_STUB:-}" = 1 ]; then
		note 'stub 模式：不做 rebind/dmesg/sysfs 判据（那是硬件面）'
		return $rc
	fi
	n=$(dev_sh 'dmesg 2>/dev/null | wc -l' | tr -d '[:space:]')
	case "$n" in ''|*[!0-9]*) n=0 ;; esac
	info "rebind 两路控制器（6-005a / 6-005b）"
	dev_sh 'for a in 6-005a 6-005b; do printf "%s\n" "$a" > /sys/bus/i2c/drivers/aw86927-haptics/unbind 2>/dev/null; printf "%s\n" "$a" > /sys/bus/i2c/drivers/aw86927-haptics/bind 2>/dev/null; done; sleep 2' >/dev/null
	delta=$(dev_sh "dmesg 2>/dev/null | tail -n +$((n + 1))")
	if printf '%s\n' "$delta" | grep -q 'Failed to init aw86927 sram'; then
		fail 'haptic：probe 里出现 `Failed to init aw86927 sram`（-84 = 回读不一致/-22 = 校验链没过）'
		printf '%s\n' "$delta" | grep -E 'aw86927|sram' | tail -5 | sed 's/^/       | /'
		rc=1
	else
		pass 'haptic：本次 rebind 无 `Failed to init aw86927 sram`'
	fi
	cnt=$(dev_sh 'for f in /sys/class/input/input*/name; do cat "$f"; done 2>/dev/null | grep -cx aw86927-haptics' | tr -d '[:space:]')
	if [ "$cnt" = 2 ]; then
		pass 'haptic：两个 input 设备（aw86927-haptics ×2）都在'
	else
		fail "haptic：input 设备个数=$cnt ≠ 2（两路控制器都该在）"
		rc=1
	fi
	local b
	for b in 6-005a 6-005b; do
		if [ -n "$(dev_sh "ls -d /sys/bus/i2c/drivers/aw86927-haptics/$b 2>/dev/null")" ]; then
			pass "haptic：$b 已绑 aw86927-haptics"
		else
			fail "haptic：$b 未绑定"
			rc=1
		fi
	done
	printf '[manual] 手感：fftest /dev/input/eventN（选 aw86927-haptics）左右各发一次 FF_RUMBLE；弱/发麻 = 幅度未标定，预期内\n'
	return $rc
}

verify_bdf() {
	local rel devpath rc=0 c name="" card
	rel=$(item_field bdf 2)
	devpath="$FW_DEV_ROOT/$rel"
	cand_resolve bdf || return 1
	if need_reboot "$devpath"; then
		fail 'bdf：件比内核启动时间新 ⇒ 这次启动没读过它；先重启再跑 --verify'
		return 3
	fi
	verify_common_sha bdf "$devpath" || rc=1
	if [ "${FW_DEV_STUB:-}" = 1 ]; then
		note 'stub 模式：不做 dmesg/WiFi 判据（那是硬件面）'
		return $rc
	fi
	# 装的容器里到底叫哪个名字（驱动是精确 memcmp，所以这里也精确认）
	c=$(dev_sh "grep -acF $(shq "$BDF_NAME_VARIANT") $(shq "$devpath")" | tr -d '[:space:]')
	if [ "$c" = 1 ]; then
		name="$BDF_NAME_VARIANT"
	elif [ "$(dev_sh "grep -acF $(shq "$BDF_NAME_NOVARIANT") $(shq "$devpath")" | tr -d '[:space:]')" = 1 ]; then
		name="$BDF_NAME_NOVARIANT"
	fi
	if [ -n "$name" ]; then
		pass "bdf：容器里的 board 名 = $name"
	else
		fail 'bdf：容器里既无 variant=LE_Eiger 名也无无 variant 名（装错件了？）'
		rc=1
	fi
	card=$(dmesg_count 'failed to fetch board data|failed to fetch board.bin|qmi failed to load board data file')
	if [ "$card" = 0 ]; then
		pass 'bdf：dmesg 无 `failed to fetch board data|board.bin|qmi failed to load board data file`'
	else
		fail "bdf：dmesg 命中 $card 条（名字不对 ⇒ 静默回落 api1，见 PITFALLS #811）"
		dev_sh "dmesg 2>/dev/null | grep -iE \"failed to fetch board data|qmi failed to load board data file\" | tail -3" | sed 's/^/       | /'
		rc=1
	fi
	local link
	link=$(dev_sh 'ip -br link show wlan0 2>/dev/null; iw dev wlan0 link 2>/dev/null')
	if printf '%s\n' "$link" | grep -q 'wlan0'; then
		pass 'bdf：wlan0 在'
	else
		fail 'bdf：wlan0 不在（probe 没成功）'
		rc=1
	fi
	if printf '%s\n' "$link" | grep -q 'Connected to'; then
		pass 'bdf：wlan0 已关联'
	else
		fail 'bdf：wlan0 未关联（`iw dev wlan0 link` 无 Connected to）'
		rc=1
	fi
	printf '[note] 顺带记法规域（api_n 后 regdb 来自容器那份 24310 B）：ssh %s iw reg get\n' "$FW_SSH"
	return $rc
}

verify_acf() {
	local rel devpath rc=0 c lines b
	rel=$(item_field acf 2)
	devpath="$FW_DEV_ROOT/$rel"
	cand_resolve acf || return 1
	if need_reboot "$devpath"; then
		fail 'acf：件比内核启动时间新 ⇒ 这次启动没读过它；先重启再跑 --verify'
		return 3
	fi
	verify_common_sha acf "$devpath" || rc=1
	if [ "${FW_DEV_STUB:-}" = 1 ]; then
		note 'stub 模式：不做 dmesg/声卡判据（那是硬件面）'
		return $rc
	fi
	c=$(dmesg_count 'amplifier profile load failed|CheckSum Fail|act_crc8|parse reg bin with hdr failed|unexpected chip ID')
	if [ "$c" = 0 ]; then
		pass 'acf：dmesg 无 profile/crc8/字节和/reg_num 类错误'
	else
		fail "acf：dmesg 命中 $c 条 ACF 相关错误"
		dev_sh 'dmesg 2>/dev/null | grep -iE "aw88461|aw88395|profile" | tail -5' | sed 's/^/       | /'
		rc=1
	fi
	for b in 9-0034 9-0037; do
		if dev_sh "readlink /sys/bus/i2c/devices/$b/driver" | grep -q aw88461; then
			pass "acf：$b → aw88461"
		else
			fail "acf：$b 未绑 aw88461"
			rc=1
		fi
	done
	lines=$(dev_sh 'aplay -l 2>/dev/null | grep -c "^card "' | tr -d '[:space:]')
	if [ "${lines:-0}" = "$FW_ACF_CARD_LINES" ]; then
		pass "acf：aplay -l card 行 = $FW_ACF_CARD_LINES（基线）"
	else
		fail "acf：aplay -l card 行 = ${lines:-0} ≠ 基线 $FW_ACF_CARD_LINES"
		rc=1
	fi
	printf '[manual] 判据 ③ 的另一半：speaker-test -c2 -twav -l1 左右两路都出声、连播数分钟不静音/不过热\n'
	return $rc
}

cmd_verify() {
	local item=${ITEM:-}
	item_exists "$item" || {
		fail "--verify 需要一个件名（可选：$(item_list)）"
		return 2
	}
	dev_require || return $?
	case "$item" in
	haptic) verify_haptic ;;
	bdf) verify_bdf ;;
	acf) verify_acf ;;
	esac
}

# ---------- --selftest ----------
case_pass=0
case_fail=0
st_pass() { case_pass=$((case_pass + 1)); printf '[selftest] %s PASS\n' "$1"; }
st_fail() { case_fail=$((case_fail + 1)); printf '[selftest] %s FAIL %s\n' "$1" "${2:-(}"; }

cmd_selftest() {
	local T
	T=$(mktemp -d /tmp/fwdevwin-selftest.XXXXXX) || {
		fail 'mktemp 失败'
		return 2
	}
	# shellcheck disable=SC2064
	trap "rm -rf '$T'" EXIT INT TERM
	local FW="$T/fw" ART="$T/art" BAK="$T/backup" TAB="$T/table.tsv" W="$T/work"
	mkdir -p "$FW/awinic" "$ART" "$T/work"

	printf 'fixture-vendor-old\n' >"$FW/awinic/y700-gen4-haptic.bin"
	printf 'fixture-gensine4-4-profiles\n' >"$ART/haptic-gen-sine4.bin"
	local osha csz csha
	osha=$(local_sha "$FW/awinic/y700-gen4-haptic.bin")
	csz=$(local_size "$ART/haptic-gen-sine4.bin")
	csha=$(local_sha "$ART/haptic-gen-sine4.bin")
	printf 'haptic|awinic/y700-gen4-haptic.bin|haptic-gen-sine4.bin|%s|%s|rebind\n' "$csz" "$csha" >"$TAB"

	# 子进程跑真 CLI（环境变量在加载时读出，所以必须走新进程）。
	# 负例需要换件表/打开「写坏」开关：调用方写成 `FW_ITEM_TABLE=... run ...`，这里显式转交。
	run() {
		FW_DEV_STUB=1 FW_DEV_ROOT="$FW" FW_ARTIFACT_DIR="$ART" FW_BACKUP_DIR="$BAK" \
			FW_ITEM_TABLE="${FW_ITEM_TABLE:-$TAB}" \
			FW_DEV_STUB_CORRUPT="${FW_DEV_STUB_CORRUPT:-0}" \
			FW_WORK_DIR="$W" bash "$SELFDIR/$(basename "$0")" "$@" </dev/null
	}

	echo '--- 正例 1：--plan（离线，必须有回滚点与阴性对照）'
	local out rc
	out=$(run --plan haptic)
	rc=$?
	[ "$rc" = 0 ] && st_pass 'plan rc=0' || st_fail 'plan rc=0' "rc=$rc"
	printf '%s\n' "$out" | grep -q '阴性对照' && st_pass 'plan 含阴性对照' || st_fail 'plan 含阴性对照' '输出缺'
	printf '%s\n' "$out" | grep -q '回滚点' && st_pass 'plan 含回滚点' || st_fail 'plan 含回滚点' '输出缺'

	echo '--- 正例 2：--apply（stub：备份 + 落位 + 回读校验 + ledger）'
	out=$(run --apply haptic)
	rc=$?
	[ "$rc" = 0 ] && st_pass 'apply rc=0' || st_fail 'apply rc=0' "rc=$rc"
	[ "$(local_sha "$FW/awinic/y700-gen4-haptic.bin")" = "$csha" ] && st_pass 'apply 后设备件 == 候选件' ||
		st_fail 'apply 后设备件 == 候选件' "实得 $(local_sha "$FW/awinic/y700-gen4-haptic.bin")"
	[ "$(local_sha "$BAK/awinic/y700-gen4-haptic.bin")" = "$osha" ] && st_pass '原件已备份到备份目录' ||
		st_fail '原件已备份到备份目录' '备份缺/不符'
	grep -q 'haptic' "$BAK/ledger.tsv" 2>/dev/null && st_pass 'ledger 有 apply 行' || st_fail 'ledger 有 apply 行' '缺'

	echo '--- 正例 3：--verify（stub 只判 sha 面：装的是候选件 ⇒ 绿）'
	run --verify haptic >/dev/null 2>&1
	[ $? = 0 ] && st_pass 'verify（装对件）rc=0' || st_fail 'verify（装对件）rc=0' "rc=$?"

	echo '--- 正例 4：--rollback（原件复位）'
	out=$(run --rollback haptic)
	rc=$?
	[ "$rc" = 0 ] && st_pass 'rollback rc=0' || st_fail 'rollback rc=0' "rc=$rc"
	[ "$(local_sha "$FW/awinic/y700-gen4-haptic.bin")" = "$osha" ] && st_pass 'rollback 后 == 原件' ||
		st_fail 'rollback 后 == 原件' "实得 $(local_sha "$FW/awinic/y700-gen4-haptic.bin")"

	echo '--- 正例 5：回滚后 --verify 必须红（判据不是摆设）'
	out=$(run --verify haptic 2>&1)
	rc=$?
	[ "$rc" = 1 ] && st_pass 'verify（原件在位）rc=1' || st_fail 'verify（原件在位）rc=1' "rc=$rc"

	echo '--- 负例 1：候选件 sha 与登记值不符 ⇒ apply 必红且设备件不动'
	local TAB2="$T/table-bad.tsv" before
	before=$(local_sha "$FW/awinic/y700-gen4-haptic.bin")
	sed 's/|'"$csha"'|/|0000000000000000000000000000000000000000000000000000000000000000|/' "$TAB" >"$TAB2"
	FW_ITEM_TABLE="$TAB2" run --apply haptic >"$T/neg1.log" 2>&1
	rc=$?
	[ "$rc" = 1 ] && st_pass '错 sha ⇒ apply rc=1' || st_fail '错 sha ⇒ apply rc=1' "rc=$rc"
	grep -q '候选件 sha 与登记值不符' "$T/neg1.log" && st_pass '错 sha 报出原因' || st_fail '错 sha 报出原因' '输出缺'
	[ "$(local_sha "$FW/awinic/y700-gen4-haptic.bin")" = "$before" ] && st_pass '错 sha 时设备件未动' ||
		st_fail '错 sha 时设备件未动' '设备件被动过'

	echo '--- 负例 2：写后回读不匹配 ⇒ 自动回滚（设备件回到原件）'
	FW_DEV_STUB_CORRUPT=1 run --apply haptic >"$T/neg2.log" 2>&1
	rc=$?
	[ "$rc" = 1 ] && st_pass '回读不符 ⇒ apply rc=1' || st_fail '回读不符 ⇒ apply rc=1' "rc=$rc"
	[ "$(local_sha "$FW/awinic/y700-gen4-haptic.bin")" = "$osha" ] && st_pass '回读不符 ⇒ 已自动回滚到原件' ||
		st_fail '回读不符 ⇒ 已自动回滚到原件' "实得 $(local_sha "$FW/awinic/y700-gen4-haptic.bin")"
	grep -q '自动回滚' "$T/neg2.log" && st_pass '回读不符 打出「自动回滚」' || st_fail '回读不符 打出「自动回滚」' '输出缺'
	grep -q 'rollback-auto' "$BAK/ledger.tsv" 2>/dev/null && st_pass 'ledger 记了 rollback-auto' ||
		st_fail 'ledger 记了 rollback-auto' '缺'

	echo
	printf '== selftest: %d PASS / %d FAIL ==\n' "$case_pass" "$case_fail"
	[ "$case_fail" = 0 ] || return 1
	echo '[selftest] SELFTEST PASS'
	return 0
}

# ---------- main ----------
usage() { sed -n '2,60p' "$SELFDIR/$(basename "$0")"; }

MODE=plan
ITEM=""
DRY=0
BOARD_NAME=""

while [ $# -gt 0 ]; do
	case "$1" in
	--plan | --apply | --verify | --rollback | --selftest)
		MODE=${1#--}
		shift
		;;
	--item)
		ITEM=${2:?--item 需要值}
		shift 2
		;;
	--board-name)
		BOARD_NAME=${2:?--board-name 需要值}
		shift 2
		;;
	--dry-run)
		DRY=1
		shift
		;;
	-h | --help)
		usage
		exit 0
		;;
	-*)
		fail "未知参数 $1（--plan/--apply/--verify/--rollback/--selftest/--dry-run/--board-name）"
		exit 2
		;;
	*)
		if [ -z "$ITEM" ]; then
			ITEM=$1
		else
			fail "多余参数 $1"
			exit 2
		fi
		shift
		;;
	esac
done

case "$MODE" in
selftest)
	cmd_selftest
	exit $?
	;;
plan)
	cmd_plan
	exit $?
	;;
apply)
	cmd_apply
	exit $?
	;;
verify)
	cmd_verify
	exit $?
	;;
rollback)
	cmd_rollback
	exit $?
	;;
esac
exit 2
