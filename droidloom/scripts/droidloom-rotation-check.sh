#!/usr/bin/env bash
# droidloom-rotation-check.sh — 「宿主旋转后 Android 是否被非等比拉伸 / 是否留旧方向窗口」的判据脚本
#   （T73 判据脚本化，第六十九轮 lane c；供 lane e 与下一轮直接复跑）
#
# 判据口径全部抄自两份报告，不新造语义：
#   droidloom/archive/20261219-reports-old/droidloom-rotation-20261130.md  §1.1（extent 偏小 ⇒ 放大并裁切；宽高比不同 ⇒ 拉伸）、
#                                           §1.3（合成空间被首个 configure 钉死 vs SF 跟最新 configure）、
#                                           §4.1 J1/J2/J3/J4 四条数值判据
#   droidloom/archive/20261219-reports-old/droidloom-7479-device-20261204.md §3（旋转后 xdg_toplevel.configure 计数 = 0 ⇒ 窗口留在旧 bounds）、
#                                           §2（window-policy 必须是 fit_output，否则 R3 把现象掩盖成方块）
#
# 一句话：脚本只读一段「读数目录」，判 5 件事（C1..C5）。它自己不上机、不 ssh、不写设备。
#
# 用法：
#   droidloom/scripts/droidloom-rotation-check.sh --check <读数目录>   判 <目录>/expr.env（键见 --template）
#   droidloom/scripts/droidloom-rotation-check.sh --selftest           合成样本自测：造绿 + 逐条造红 + 数据不足 SKIP
#   droidloom/scripts/droidloom-rotation-check.sh --template <目录>     生成 expr.env 骨架（含取值来源注释）
#   droidloom/scripts/droidloom-rotation-check.sh --help
#
# 退出码（三态）：
#   0 = 绿（无 RED；允许出现「N/A」项）
#   1 = 红（至少一条判据命中）
#   2 = 用法错，或数据不足（缺键/取值不可解析 ⇒ SKIP）。数据不足绝不当 PASS。
#
# 环境变量：DRLC_TOL（宽高比相对容差，默认 0.02 = 2%）
#
# 分级说明：本脚本判的是「读数之间是否自相矛盾」，不判「根因属哪一层」。读数为空的地方一律 SKIP。

set -uo pipefail

TOL=${DRLC_TOL:-0.02}
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")

usage() {
	cat <<'EOF'
droidloom-rotation-check.sh — droidloom 旋转判据（T73 脚本化）

用法：
  --check <读数目录>    读 <目录>/expr.env，判 5 条判据；退出码 0 绿 / 1 红 / 2 用法错或数据不足(SKIP)
  --selftest            合成样本自测（1 个绿样本 + 3 个造坏样本 + 1 个缺数据样本）；rc=0 表示自测全过
  --template <目录>      生成 <目录>/expr.env 骨架
  --help                本页

判据（逐条见 droidloom/reports/droidloom-rotation-criteria-r69-20261209.md）：
  C1 显示区跟随旋转      oriented(MODE, TRANSFORM_AFTER) 必须逐像素等于 ANDROID_DISPLAY_AFTER   [J1]
  C2 已开窗口被重配      CONFIGURE_COUNT_AFTER > CONFIGURE_COUNT_BEFORE                       [J3]
  C3 窗口↔画布比例一致   |aspect(WINDOW_BOUNDS_AFTER)/aspect(canvas_after) - 1| <= TOL        [J4]
                         （仅 POLICY=fit_output 时判；windowed 下 bounds≠canvas 属预期 ⇒ N/A）
  C4 合成除数等比        aspect(COMPOSITION_CONFIGURE_1) 必须 ≈ aspect(ANDROID_DISPLAY_AFTER)  [J2/R1]
                         不同 ⇒ 非等比拉伸；相同但不等于 1 只作 INFO（= 等比放大后裁切）
  C5 viewport 等比       BUFFER_SIZE_AFTER : VIEWPORT_DESTINATION_AFTER 两轴比例必须相等        [可选]
 
读数来源（键 → 命令，均在设备上取；本脚本不执行）：
  RELEASE                         grep -o '"release": [0-9]*' /usr/share/droidloom/package.json
  MODE_W/MODE_H/SCALE/TRANSFORM_* wlr-randr --json（transform before/after 各取一次）
  ANDROID_DISPLAY_BEFORE/AFTER    adb shell 'dumpsys window displays | sed -n 3p'（取 init=/cur= 的 WxH）
  WINDOW_BOUNDS_BEFORE/AFTER      adb shell 'dumpsys window windows | grep -o "mBounds=Rect([^)]*)"'（同一 App）
  CONFIGURE_COUNT_BEFORE/AFTER    旋转前后 journalctl --user -b | grep -c xdg_toplevel
  COMPOSITION_CONFIGURE_1/_2      journalctl --user -b | grep "composition targets"（同一任务前两条）
  BUFFER_SIZE_AFTER               WAYLAND_DEBUG 里 zwp_linux_buffer_params_v1.create(W,H,…)   [可选]
  VIEWPORT_DESTINATION_AFTER      WAYLAND_DEBUG 里 wp_viewport.set_destination(W,H)            [可选]
  POLICY                          droidloomctl inspect window policy / window-policy-v1.json 的 default（fit_output|windowed）
EOF
}

die_usage() { echo "用法错：$*" >&2; usage >&2; exit 2; }

# ---------- 取值工具 ---------------------------------------------------------
declare -A KV=()

load_env() { # $1 = 目录
	local f=$1/expr.env line k v
	[ -f "$f" ] || return 1
	while IFS= read -r line || [ -n "$line" ]; do
		line=${line%$'\r'}
		case "$line" in ''|'#'*) continue ;; esac
		[[ $line == *=* ]] || continue
		k=${line%%=*}; v=${line#*=}
		k=${k//[[:space:]]/}
		# 去行尾注释（形如 `KEY=value   # 说明`；值本身不允许含 #）
		if [[ $v == *[[:space:]]#* ]]; then v=${v%%[[:space:]]#*}; fi
		if [[ $v == '#'* ]]; then v=''; fi
		v=${v#"${v%%[![:space:]]*}"}; v=${v%"${v##*[![:space:]]}"}
		v=${v%\"}; v=${v#\"}
		KV[$k]=$v
	done < "$f"
	return 0
}

get() { printf '%s' "${KV[${1}]:-}"; }

have() { # 全部键非空 ⇒ 0
	local k
	for k in "$@"; do [ -n "$(get "$k")" ] || { MISSING="$k"; return 1; }; done
	return 0
}

# dims <"WxH" | "x1,y1-x2,y2" | "Rect(x1,y1-x2,y2)" | "WxH"> ⇒ "W H"（失败 rc=1）
dims() {
	local s=${1:-} w h
	s=${s//[[:space:]]/}; s=${s//Rect(/}; s=${s//)/}
	if [[ $s =~ ^([0-9]+)[xX]([0-9]+)$ ]]; then
		echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"; return 0
	fi
	if [[ $s =~ ^([0-9]+),([0-9]+)-([0-9]+),([0-9]+)$ ]]; then
		w=$((BASH_REMATCH[3]-BASH_REMATCH[1])); h=$((BASH_REMATCH[4]-BASH_REMATCH[2]))
		if [ "$w" -gt 0 ] && [ "$h" -gt 0 ]; then echo "$w $h"; return 0; fi
	fi
	return 1
}

aspect() { awk -v a="$1" -v b="$2" 'BEGIN{ if (b==0) exit 1; printf "%.4f", a/b }'; }

# ratio_ok a b tol ⇒ 0 = 相对差 <= tol
ratio_ok() {
	awk -v x="$1" -v y="$2" -v t="$3" 'BEGIN{
		d = (x>y)? x-y : y-x; m = (x>y)? x : y;
		if (m == 0) exit 2;
		exit (d/m <= t) ? 0 : 1
	}'
}

# orient <W> <H> <transform> ⇒ "W H"（旋转 90/270 交换宽高；不认识 ⇒ rc=1）
orient() {
	local w=$1 h=$2 t=${3,,}
	case "$t" in
		normal|0|180|flipped|"180 flipped") echo "$w $h"; return 0 ;;
		90|270|"90 flipped"|"270 flipped") echo "$h $w"; return 0 ;;
	esac
	return 1
}

# ---------- 判据 -------------------------------------------------------------
PASS=0; RED=0; SKIP=0; NA=0; MISSING=""

ok()  { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad() { printf '  RED   %s\n' "$*"; RED=$((RED+1)); }
skip(){ printf '  SKIP  %s（数据不足 ⇒ 不当 PASS）\n' "$*"; SKIP=$((SKIP+1)); }
na()  { printf '  N/A   %s\n' "$*"; NA=$((NA+1)); }
info(){ printf '  INFO  %s\n' "$*"; }

check_dir() { # $1 = 目录
	local dir=$1
	PASS=0; RED=0; SKIP=0; NA=0; MISSING=""
	KV=()
	echo "== droidloom 旋转判据 · 读数目录：$dir（TOL=$TOL）=="
	if ! load_env "$dir"; then
		echo "  SKIP  缺 $dir/expr.env ⇒ 数据不足，不判"
		printf '\n== 汇总：PASS=0 RED=0 SKIP=1 N/A=0 ==\nRESULT: SKIP（数据不足）\n'
		return 2
	fi
	info "release=$(get RELEASE)  policy=$(get POLICY)"

	local cw ch cw_b ch_b
	# ---- 画布（宿主侧）----
	cw=""; ch=""; cw_b=""; ch_b=""
	if have MODE_W MODE_H TRANSFORM_AFTER; then
		local o
		if ! o=$(orient "$(get MODE_W)" "$(get MODE_H)" "$(get TRANSFORM_AFTER)"); then
			skip "C0 无法解析 TRANSFORM_AFTER=$(get TRANSFORM_AFTER)（接受 normal/0/90/180/270/flipped）"
		else
			cw=${o% *}; ch=${o#* }
			info "C0 画布(after)=${cw}x${ch}（MODE=$(get MODE_W)x$(get MODE_H) × transform=$(get TRANSFORM_AFTER) × scale=$(get SCALE)）"
		fi
	else
		skip "C0 缺 MODE_W/MODE_H/TRANSFORM_AFTER"
	fi
	if have MODE_W MODE_H TRANSFORM_BEFORE; then
		local ob
		if ob=$(orient "$(get MODE_W)" "$(get MODE_H)" "$(get TRANSFORM_BEFORE)"); then
			cw_b=${ob% *}; ch_b=${ob#* }
			info "C0 画布(before)=${cw_b}x${ch_b}（transform=$(get TRANSFORM_BEFORE)）"
		fi
	fi

	# ---- C1：显示区跟随旋转（J1）----
	if have MODE_W MODE_H TRANSFORM_BEFORE TRANSFORM_AFTER ANDROID_DISPLAY_BEFORE ANDROID_DISPLAY_AFTER; then
		local eb ea db da
		if ! eb=$(orient "$(get MODE_W)" "$(get MODE_H)" "$(get TRANSFORM_BEFORE)") \
		   || ! ea=$(orient "$(get MODE_W)" "$(get MODE_H)" "$(get TRANSFORM_AFTER)"); then
			skip "C1 transform 取值不认识（$(get TRANSFORM_BEFORE)/$(get TRANSFORM_AFTER)）"
		elif ! db=$(dims "$(get ANDROID_DISPLAY_BEFORE)") || ! da=$(dims "$(get ANDROID_DISPLAY_AFTER)"); then
			skip "C1 ANDROID_DISPLAY_* 不可解析（$(get ANDROID_DISPLAY_BEFORE) / $(get ANDROID_DISPLAY_AFTER)）"
		else
			if [ "$db" = "$eb" ] && [ "$da" = "$ea" ]; then
				ok "C1 显示区跟随旋转：before=${db// /x}=画布before；after=${da// /x}=画布after"
			else
				bad "C1 显示区没跟随旋转：期望 before=${eb// /x} after=${ea// /x}，实读 before=${db// /x} after=${da// /x}（J1 否证 ⇒ 旋转没传到 Android）"
			fi
		fi
	else
		skip "C1 缺键 ${MISSING}"
	fi

	# ---- C2：已开窗口被重配（J3）。判据本身只看 configure 计数：旋转后必须出现新的 configure 行；
	#      mBounds 只作旁证（有则一并打印），没取到不算「数据不足」——计数本身就是判据。
	if have CONFIGURE_COUNT_BEFORE CONFIGURE_COUNT_AFTER; then
		local nb na2 b_after ab ac
		nb=$(get CONFIGURE_COUNT_BEFORE); na2=$(get CONFIGURE_COUNT_AFTER)
		if ! [[ $nb =~ ^[0-9]+$ && $na2 =~ ^[0-9]+$ ]]; then
			skip "C2 CONFIGURE_COUNT_* 不是整数（$nb / $na2）"
		elif [ "$na2" -gt "$nb" ]; then
			ok "C2 旋转后出现新 configure：$nb → $na2（>0 条 ⇒ 窗口按新方向重配）"
		else
			ab=""; ac=""
			if b_after=$(dims "$(get WINDOW_BOUNDS_AFTER)") && [ -n "$cw" ]; then
				ab=$(aspect ${b_after% *} ${b_after#* }); ac=$(aspect "$cw" "$ch")
			fi
			if [ -n "$ab" ] && [ -n "$ac" ] && ratio_ok "$ab" "$ac" "$TOL"; then
				na "C2 configure 计数未增（$nb→$na2），但窗口比例 aspect=$ab 已与新画布 $ac 一致 ⇒ 读数自相矛盾（需 journal 原文），不判"
			elif [ -n "$ab" ]; then
				bad "C2 旧方向窗口残留：旋转后 configure 计数 $nb → $na2（未增，J3 否证）且窗口 aspect=$ab ≠ 新画布 aspect=$ac（R2）"
			else
				bad "C2 旧方向窗口残留：旋转后 configure 计数 $nb → $na2（未增，J3 否证）；mBounds 未取证，只凭计数判（R2）"
			fi
		fi
	else
		skip "C2 缺键 ${MISSING}"
	fi

	# ---- C3：窗口↔画布比例（J4；仅 fit_output 下成立）----
	local pol
	pol=$(get POLICY)
	if [ -z "$pol" ]; then
		skip "C3 缺 POLICY（fit_output|windowed）"
	elif [ "${pol,,}" = "windowed" ]; then
		na "C3 POLICY=windowed：bounds≠canvas 属预期（R3 判据只在 fit_output 下成立）"
	elif have WINDOW_BOUNDS_AFTER MODE_W MODE_H TRANSFORM_AFTER; then
		local b ca ab
		if ! b=$(dims "$(get WINDOW_BOUNDS_AFTER)"); then
			skip "C3 WINDOW_BOUNDS_AFTER 不可解析（$(get WINDOW_BOUNDS_AFTER)）"
		elif [ -z "$cw" ]; then
			skip "C3 画布不可解析"
		else
			ab=$(aspect ${b% *} ${b#* }); ca=$(aspect "$cw" "$ch")
			if ratio_ok "$ab" "$ca" "$TOL"; then
				ok "C3 窗口比例与画布一致：bounds=${b// /x} aspect=${ab} vs canvas=${cw}x${ch} aspect=${ca}"
			else
				bad "C3 非等比（旧方向/方块）：bounds=${b// /x} aspect=${ab} vs canvas=${cw}x${ch} aspect=${ca}（相对差 $(awk -v x="$ab" -v y="$ca" 'BEGIN{d=(x>y)?x-y:y-x;printf "%.1f%%", 100*d/((x>y)?x:y)}')）"
			fi
		fi
	else
		skip "C3 缺键 ${MISSING}"
	fi

	# ---- C4：合成除数（extent）与 Android 显示空间等比（J2/R1）----
	if have COMPOSITION_CONFIGURE_1 ANDROID_DISPLAY_AFTER; then
		local e dd ae ad
		if ! e=$(dims "$(get COMPOSITION_CONFIGURE_1)") || ! dd=$(dims "$(get ANDROID_DISPLAY_AFTER)"); then
			skip "C4 合成除数/显示空间不可解析（$(get COMPOSITION_CONFIGURE_1) / $(get ANDROID_DISPLAY_AFTER)）"
		else
			ae=$(aspect ${e% *} ${e#* }); ad=$(aspect ${dd% *} ${dd#* })
			if ratio_ok "$ae" "$ad" "$TOL"; then
				ok "C4 合成除数等比：configure#1=${e// /x} aspect=${ae} vs Android 显示空间=${dd// /x} aspect=${ad}"
				if ! ratio_ok "$(awk -v a="${e% *}" -v b="${dd% *}" 'BEGIN{printf "%.6f", a/b}')" 1 "$TOL"; then
					info "C4 注：除数与显示空间差 $(awk -v a="${e% *}" -v b="${dd% *}" 'BEGIN{printf "%.3f", a/b}') 倍（等比 ⇒ 放大/裁切，不是拉伸；见 20261130 §1.1）"
				fi
			else
				bad "C4 非等比拉伸：合成除数 configure#1=${e// /x} aspect=${ae} ≠ Android 显示空间=${dd// /x} aspect=${ad}（相对差 $(awk -v x="$ae" -v y="$ad" 'BEGIN{d=(x>y)?x-y:y-x;printf "%.1f%%", 100*d/((x>y)?x:y)}')；R1/首帧钉死）"
			fi
		fi
		if have COMPOSITION_CONFIGURE_2; then
			local e2 ae2
			if e2=$(dims "$(get COMPOSITION_CONFIGURE_2)") && ae2=$(aspect ${e2% *} ${e2#* }) && [ -n "${ae:-}" ]; then
				if ratio_ok "$ae" "$ae2" "$TOL"; then
					info "C4 注：configure#1→#2 = ${e// /x} → ${e2// /x}（宽高比同，仅线性 $(awk -v a="${e2% *}" -v b="${e% *}" 'BEGIN{ if (b>0) printf "%.3f", a/b; else print "?" }') 倍）"
				else
					info "C4 注：configure#1→#2 宽高比也变了（${ae} → ${ae2}），scale 时序另有问题"
				fi
			fi
		fi
	else
		skip "C4 缺键 ${MISSING}"
	fi

	# ---- C5：viewport 目的尺寸与 buffer 等比（可选）----
	if have BUFFER_SIZE_AFTER VIEWPORT_DESTINATION_AFTER; then
		local bu vp bw bh dw dh sx sy
		if ! bu=$(dims "$(get BUFFER_SIZE_AFTER)") || ! vp=$(dims "$(get VIEWPORT_DESTINATION_AFTER)"); then
			skip "C5 BUFFER/VIEWPORT 不可解析（$(get BUFFER_SIZE_AFTER) / $(get VIEWPORT_DESTINATION_AFTER)）"
		else
			bw=${bu% *}; bh=${bu#* }; dw=${vp% *}; dh=${vp#* }
			if [ "$dw" -eq 0 ] || [ "$dh" -eq 0 ]; then
				skip "C5 VIEWPORT 有 0 分量（${vp// /x}）"
			else
				sx=$(awk -v a="$bw" -v b="$dw" 'BEGIN{printf "%.4f", a/b}')
				sy=$(awk -v a="$bh" -v b="$dh" 'BEGIN{printf "%.4f", a/b}')
				if ratio_ok "$sx" "$sy" "$TOL"; then
					ok "C5 viewport 等比：buffer=${bu// /x} → dest=${vp// /x}，sx=${sx} sy=${sy}"
				else
					bad "C5 非等比拉伸：buffer=${bu// /x} → dest=${vp// /x}，sx=${sx} ≠ sy=${sy}（相对差 $(awk -v x="$sx" -v y="$sy" 'BEGIN{d=(x>y)?x-y:y-x;printf "%.1f%%", 100*d/((x>y)?x:y)}')）"
				fi
			fi
		fi
	else
		na "C5 未提供 BUFFER_SIZE_AFTER / VIEWPORT_DESTINATION_AFTER（可选判据，跳过）"
	fi

	printf '\n== 汇总：PASS=%d RED=%d SKIP=%d N/A=%d ==\n' "$PASS" "$RED" "$SKIP" "$NA"
	if [ "$RED" -gt 0 ]; then
		echo "RESULT: RED（$RED 条判据命中）"
		return 1
	elif [ "$SKIP" -gt 0 ]; then
		echo "RESULT: SKIP（$SKIP 项数据不足 ⇒ 不当 PASS）"
		return 2
	fi
	echo "RESULT: GREEN（$PASS 条判据通过，$NA 项 N/A）"
	return 0
}

# ---------- 模板 -------------------------------------------------------------
write_template() { # $1 = 目录
	local d=$1
	mkdir -p "$d" || die_usage "无法创建 $d"
	local f=$d/expr.env
	if [ -e "$f" ] && [ "${2:-}" != "--force" ]; then
		echo "已存在 $f（要覆盖加 --force）" >&2; exit 2
	fi
	cat > "$f" <<'EOF'
# droidloom 旋转读数骨架（droidloom/scripts/droidloom-rotation-check.sh --check <本目录>）
# 每项都写「取值命令」；拿不到就留空 —— 留空 = SKIP，不是 PASS。
RELEASE=                          # grep -o '"release": [0-9]*' /usr/share/droidloom/package.json
MODE_W=                           # wlr-randr --json  → 输出 mode 的 width（未旋转的物理宽）
MODE_H=                           # wlr-randr --json  → 输出 mode 的 height
SCALE=                            # wlr-randr --json  → scale（如 3.0）
TRANSFORM_BEFORE=                 # wlr-randr --json  → 旋转前 transform（normal/90/180/270）
TRANSFORM_AFTER=                  # wlr-randr --json  → 旋转后 transform
ANDROID_DISPLAY_BEFORE=           # adb shell 'dumpsys window displays | sed -n 3p' → 旋转前 cur=WxH
ANDROID_DISPLAY_AFTER=            # 同上，旋转后（等 2 s 再读）
CONFIGURE_COUNT_BEFORE=           # journalctl --user -b | grep -c xdg_toplevel（旋转前基线）
CONFIGURE_COUNT_AFTER=            # 同上，旋转后（差值 = 已开窗口是否被重配；7479 实测差=0）
WINDOW_BOUNDS_BEFORE=             # adb shell 'dumpsys window windows | grep -o "mBounds=Rect([^)]*)"'（同一 App）
WINDOW_BOUNDS_AFTER=              # 同上，旋转后
COMPOSITION_CONFIGURE_1=          # journalctl --user -b | grep "composition targets"（同一任务第 1 条 = 被 pin 的 extent）
COMPOSITION_CONFIGURE_2=          # 同上第 2 条
POLICY=                           # window-policy-v1.json 的 default：fit_output | windowed
BUFFER_SIZE_AFTER=                # 可选：WAYLAND_DEBUG zwp_linux_buffer_params_v1.create(W,H,…)
VIEWPORT_DESTINATION_AFTER=       # 可选：WAYLAND_DEBUG wp_viewport.setDestination(W,H)
EOF
	echo "已写 $f（$(grep -c '=' "$f") 行键值；留空项 = SKIP）"
}

# ---------- 自测 -------------------------------------------------------------
mk_case() { # $1=dir $2..=KV 行
	local d=$1; shift
	mkdir -p "$d" || return 1
	printf '%s\n' "$@" > "$d/expr.env"
}

selftest() {
	local tmp; tmp=$(mktemp -d "${TMPDIR:-/tmp}/drlc-selftest.XXXXXX") || { echo "mktemp 失败" >&2; exit 2; }
	local sp=0 sf=0 out rc
	st_ok()  { printf '  PASS  %s\n' "$*"; sp=$((sp+1)); }
	st_bad() { printf '  FAIL  %s\n' "$*"; sf=$((sf+1)); }

	echo "== droidloom-rotation-check.sh --selftest（合成样本；含造坏/阴性控制）=="
	echo "[selftest] 临时样本目录 = $tmp"

	# --- 绿样本：修好后的形态（旋转传播 + 窗口重配 + 除数跟随 + viewport 等比）---
	mk_case "$tmp/green" \
		'RELEASE=63' 'MODE_W=1904' 'MODE_H=3040' 'SCALE=3.0' \
		'TRANSFORM_BEFORE=90' 'TRANSFORM_AFTER=normal' \
		'ANDROID_DISPLAY_BEFORE=3040x1904' 'ANDROID_DISPLAY_AFTER=1904x3040' \
		'CONFIGURE_COUNT_BEFORE=8' 'CONFIGURE_COUNT_AFTER=9' \
		'WINDOW_BOUNDS_BEFORE=0,0-3040,1904' 'WINDOW_BOUNDS_AFTER=0,0-1904,3040' \
		'COMPOSITION_CONFIGURE_1=1904x3040' 'COMPOSITION_CONFIGURE_2=1904x3040' \
		'POLICY=fit_output' \
		'BUFFER_SIZE_AFTER=1904x3040' 'VIEWPORT_DESTINATION_AFTER=634x1013'
	out=$(bash "$SELF" --check "$tmp/green" 2>&1); rc=$?
	if [ "$rc" -eq 0 ] && ! printf '%s' "$out" | grep -q 'RED ' && printf '%s' "$out" | grep -q 'RESULT: GREEN'; then
		st_ok "样本 green（造绿）rc=$rc 期望 0；RESULT: GREEN"
	else
		st_bad "样本 green（造绿）rc=$rc 期望 0：$(printf '%s' "$out" | tail -3 | tr '\n' ' ')"
	fi

	# --- 红样本①：2026-12-04 7479 真读数（display 翻、configure 0、除数 634x634）---
	mk_case "$tmp/red-stale-window" \
		'RELEASE=55' 'MODE_W=1904' 'MODE_H=3040' 'SCALE=3.0' \
		'TRANSFORM_BEFORE=90' 'TRANSFORM_AFTER=normal' \
		'ANDROID_DISPLAY_BEFORE=3040x1904' 'ANDROID_DISPLAY_AFTER=1904x3040' \
		'CONFIGURE_COUNT_BEFORE=6' 'CONFIGURE_COUNT_AFTER=6' \
		'WINDOW_BOUNDS_BEFORE=0,0-1902,1902' 'WINDOW_BOUNDS_AFTER=0,0-1902,1902' \
		'COMPOSITION_CONFIGURE_1=634x634' 'COMPOSITION_CONFIGURE_2=1902x1902' \
		'POLICY=fit_output' \
		'BUFFER_SIZE_AFTER=3039x1902' 'VIEWPORT_DESTINATION_AFTER=1013x634'
	out=$(bash "$SELF" --check "$tmp/red-stale-window" 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'RED   C2' \
		&& printf '%s' "$out" | grep -q 'RED   C3' \
		&& printf '%s' "$out" | grep -q 'RED   C4' \
		&& printf '%s' "$out" | grep -q 'RESULT: RED'; then
		st_ok "样本 red-stale-window（用 droidloom/archive/20261219-reports-old/droidloom-7479-device-20261204.md §3 真读数造坏 = 阴性控制）rc=1 期望 1；命中 C2/C3/C4"
	else
		st_bad "样本 red-stale-window rc=$rc 期望 1 且命中 C2/C3/C4：$(printf '%s' "$out" | tail -4 | tr '\n' ' ')"
	fi
	if printf '%s' "$out" | grep -q 'PASS  C5'; then
		st_ok "样本 red-stale-window 的 C5 判绿（buffer 3039x1902 → dest 1013x634 两轴都是 3.000×）⇒ 该样本证的是「空间错」不是「拉伸」"
	else
		st_bad "样本 red-stale-window 的 C5 应判绿（等比 3×），实际：$(printf '%s' "$out" | grep 'C5' | tr '\n' ' ')"
	fi

	# --- 红样本②：只坏 C4（注入非等比合成除数 634x1904），其余全绿 ---
	mk_case "$tmp/red-divisor" \
		'RELEASE=63' 'MODE_W=1904' 'MODE_H=3040' 'SCALE=3.0' \
		'TRANSFORM_BEFORE=90' 'TRANSFORM_AFTER=normal' \
		'ANDROID_DISPLAY_BEFORE=3040x1904' 'ANDROID_DISPLAY_AFTER=1904x3040' \
		'CONFIGURE_COUNT_BEFORE=8' 'CONFIGURE_COUNT_AFTER=9' \
		'WINDOW_BOUNDS_BEFORE=0,0-3040,1904' 'WINDOW_BOUNDS_AFTER=0,0-1904,3040' \
		'COMPOSITION_CONFIGURE_1=634x1904' 'COMPOSITION_CONFIGURE_2=1904x3040' \
		'POLICY=fit_output' \
		'BUFFER_SIZE_AFTER=1904x3040' 'VIEWPORT_DESTINATION_AFTER=634x1013'
	out=$(bash "$SELF" --check "$tmp/red-divisor" 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'RED   C4' \
		&& ! printf '%s' "$out" | grep -q 'RED   C1' \
		&& ! printf '%s' "$out" | grep -q 'RED   C2' \
		&& ! printf '%s' "$out" | grep -q 'RED   C3'; then
		st_ok "样本 red-divisor（只注入 C4 坏值）rc=1 期望 1；只 C4 红（单判据隔离）"
	else
		st_bad "样本 red-divisor 未做到单判据隔离：rc=$rc $(printf '%s' "$out" | grep 'RED ' | tr '\n' ' ')"
	fi

	# --- 红样本③：只坏 C1（旋转没传到显示区）---
	mk_case "$tmp/red-display" \
		'RELEASE=63' 'MODE_W=1904' 'MODE_H=3040' 'SCALE=3.0' \
		'TRANSFORM_BEFORE=90' 'TRANSFORM_AFTER=normal' \
		'ANDROID_DISPLAY_BEFORE=3040x1904' 'ANDROID_DISPLAY_AFTER=3040x1904' \
		'CONFIGURE_COUNT_BEFORE=8' 'CONFIGURE_COUNT_AFTER=9' \
		'WINDOW_BOUNDS_BEFORE=0,0-3040,1904' 'WINDOW_BOUNDS_AFTER=0,0-1904,3040' \
		'COMPOSITION_CONFIGURE_1=3040x1904' 'COMPOSITION_CONFIGURE_2=3040x1904' \
		'POLICY=fit_output'
	# 合成除数与「实读显示空间」一致（3040x1904）= 让 C4 保持绿，从而只暴露 C1 这一条坏值
	out=$(bash "$SELF" --check "$tmp/red-display" 2>&1); rc=$?
	if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'RED   C1' && ! printf '%s' "$out" | grep -q 'RED   C4'; then
		st_ok "样本 red-display（只注入 C1 坏值）rc=1 期望 1；只 C1 红"
	else
		st_bad "样本 red-display rc=$rc 期望只 C1 红：$(printf '%s' "$out" | grep 'RED ' | tr '\n' ' ')"
	fi

	# --- SKIP 样本：缺 ANDROID_DISPLAY_AFTER ⇒ 必须 rc=2，绝不当 PASS ---
	mk_case "$tmp/skip-missing" \
		'RELEASE=61' 'MODE_W=1904' 'MODE_H=3040' 'SCALE=3.0' \
		'TRANSFORM_BEFORE=90' 'TRANSFORM_AFTER=normal' \
		'ANDROID_DISPLAY_BEFORE=3040x1904' \
		'WINDOW_BOUNDS_AFTER=0,0-1904,3040' 'POLICY=fit_output'
	out=$(bash "$SELF" --check "$tmp/skip-missing" 2>&1); rc=$?
	if [ "$rc" -eq 2 ] && printf '%s' "$out" | grep -q 'RESULT: SKIP'; then
		st_ok "样本 skip-missing（缺键造 SKIP = 阴性控制）rc=$rc 期望 2；未把数据不足当 PASS"
	else
		st_bad "样本 skip-missing rc=$rc 期望 2：$(printf '%s' "$out" | tail -2 | tr '\n' ' ')"
	fi

	# --- 空目录（连 expr.env 都没有）⇒ 也必须 rc=2 ---
	mkdir -p "$tmp/empty"
	out=$(bash "$SELF" --check "$tmp/empty" 2>&1); rc=$?
	if [ "$rc" -eq 2 ]; then st_ok "空目录 rc=$rc 期望 2（无 expr.env ⇒ SKIP）"; else st_bad "空目录 rc=$rc 期望 2"; fi

	# --- 用法错 ⇒ rc=2；--help ⇒ rc=0 ---
	out=$(bash "$SELF" --check 2>&1); rc=$?
	if [ "$rc" -eq 2 ]; then st_ok "缺参数 rc=$rc 期望 2（用法错）"; else st_bad "缺参数 rc=$rc 期望 2"; fi
	out=$(bash "$SELF" --bogus 2>&1); rc=$?
	if [ "$rc" -eq 2 ]; then st_ok "未知参数 rc=$rc 期望 2"; else st_bad "未知参数 rc=$rc 期望 2"; fi
	out=$(bash "$SELF" --help 2>&1); rc=$?
	if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q 'C4 合成除数等比'; then
		st_ok "--help rc=$rc 期望 0 且含判据表"
	else
		st_bad "--help rc=$rc 期望 0"
	fi

	# --- 模板可生成且能被自己解析 ---
	out=$(bash "$SELF" --template "$tmp/tpl" 2>&1); rc=$?
	if [ "$rc" -eq 0 ] && [ -f "$tmp/tpl/expr.env" ]; then
		out2=$(bash "$SELF" --check "$tmp/tpl" 2>&1); rc2=$?
		if [ "$rc2" -eq 2 ]; then
			st_ok "--template 造骨架 rc=0；空骨架被 --check 判 SKIP（rc=$rc2），不当 PASS"
		else
			st_bad "--template 空骨架应判 rc=2，实际 $rc2"
		fi
	else
		st_bad "--template rc=$rc 期望 0"
	fi

	# --- 容差：把 C3 的偏差做到容差内应转绿（证明不是恒红）---
	sed -e 's/^WINDOW_BOUNDS_AFTER=.*/WINDOW_BOUNDS_AFTER=0,0-1890,3040/' "$tmp/green/expr.env" > "$tmp/near.txt"
	mkdir -p "$tmp/near" && mv "$tmp/near.txt" "$tmp/near/expr.env"
	out=$(bash "$SELF" --check "$tmp/near" 2>&1); rc=$?
	if [ "$rc" -eq 0 ]; then
		st_ok "容差内样本（bounds 1890x3040 对 canvas 1904x3040，偏差 0.7% < TOL 2%）rc=$rc 期望 0 ⇒ 不是恒红"
	else
		st_bad "容差内样本 rc=$rc 期望 0：$(printf '%s' "$out" | grep 'RED ' | tr '\n' ' ')"
	fi

	printf '\n[selftest] PASS=%d FAIL=%d（造绿 1 + 造坏 3 + SKIP/用法/模板/容差 6；阴性控制 = 真读数样本必须判红）\n' "$sp" "$sf"
	if [ "$sf" -gt 0 ]; then
		echo "[selftest] RESULT: 红（自测未全过）；样本留在 $tmp"
		return 1
	fi
	echo "[selftest] RESULT: 全绿（FAIL=0）"
	rm -rf "$tmp"
	return 0
}

# ---------- 入口 -------------------------------------------------------------
case "${1:-}" in
	--help|-h) usage; exit 0 ;;
	--check)   [ $# -ge 2 ] || die_usage "--check 需要 <读数目录>"; echo "screen_teardown=N/A (host-only readout checker: 不连设备/无 Linux 面板)"; check_dir "$2"; exit $? ;;
	--selftest) echo "screen_teardown=N/A (host-only selftest: 无 Linux 面板)"; selftest; exit $? ;;
	--template) [ $# -ge 2 ] || die_usage "--template 需要 <目录>"; shift; write_template "$@"; exit $? ;;
	*) die_usage "未知参数：${1:-<空>}" ;;
esac
