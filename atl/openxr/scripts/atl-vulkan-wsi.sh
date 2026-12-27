#!/usr/bin/env bash
# atl-vulkan-wsi.sh — 真墙③「Vulkan WSI」的复现夹具 + 5 枚矩阵（2026-12-05 第十九轮 lane b）
#
# 墙的原文（T105 第六枚 APK，`device/out/atl-p1-20261204/sample_unity_app/raw/atl.log`）：
#   E/CRASH: signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x968   (rdi=0 rsi=0)
#   E/CRASH: #00 /usr/lib/x86_64-linux-gnu/libX11.so.6.4.0 (XGetWindowAttributes+21)
#   E/CRASH:     at libandroid.bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR(...:46)
#              ← libnvidia-glcore ← libGLX_nvidia ← libX11
#
# 定因（ATL 源码 `device/out/atl-20261204/src/android_translation_layer`，只读引用）：
#   src/libandroid/native_window.c:299 `if (!getenv("ATL_DIRECT_EGL")) { // nothing to do }`
#     ⇒ 默认档 native_window 的 x11_display/egl_window（Wayland 档是 wayland_display/wayland_surface）全是 0
#   src/libandroid/native_window.c:417-423 `bionic_vkCreateAndroidSurfaceKHR` 把这两个 0 **无条件**填进
#     VkXlibSurfaceCreateInfoKHR 且不校验 ⇒ vkCreateXlibSurfaceKHR 仍返回 VK_SUCCESS（loader 只存指针）
#   src/libandroid/native_window.c:458 vkGetPhysicalDeviceSurfaceCapabilitiesKHR 直接转给 ICD
#     ⇒ libnvidia-glcore → libGLX_nvidia → XGetWindowAttributes(dpy=NULL, 0) 取 dpy->xdefaults（偏移 0x968）→ SIGSEGV
#   阳性对照（ATL_DIRECT_EGL=1：native_window.c:335-383 造出真 X11 子窗）⇒ 同一个 caps 调用 VK_SUCCESS。
#
# 三件事：
#   1) --probe：把上面 3 步拆成最小 C 桩（src/vk_wsi_probe.c，只用宿主已有 libvulkan/libX11 头，不装包）：
#        null        = dpy=NULL/window=0（ATL 默认档形状）→ 期待 SIGSEGV、fault addr 0x968
#        valid       = 真 dpy + 真窗口（ATL_DIRECT_EGL=1 形状）→ 期待 VK_SUCCESS + 实数 extent
#        xattr-null  = 裸调 XGetWindowAttributes(NULL,0)（不含 Vulkan）→ 证明崩点就在这一层
#   2) --matrix：**5 枚**（4 枚第十八轮基线 + 新增 sample_unity）；sample_unity 走 ATL_DIRECT_EGL=1，
#      其余 4 枚沿用第十八轮口径（不设该变量）⇒ 回归可比。
#      ATL 前缀固定 = 第十八轮夹具的 ~/.local/atl-wrap-20261205（**不是** atl-sandbox.sh 默认的 atl-20261204）：
#      wrap 表是 tunnel/pthread_* 那条链的前提，换成 atl-20261204 时 tunnel 会掉回 3-native/native_symbol
#      （本轮实测：native=6 service=4 signal=1，atl_rc=134）。两种前缀都只读挂，不改任何前缀内容。
#   3) --neg：`ndk_sample_endless_tunnel` 去掉 OpenSLES shim 的阴性对照（仍须 3-native/native_symbol）。
#
# ★ 显示隔离：本脚本不碰显示变量，一切 GUI 走 `vscreen exec <profile> -- <cmd>`；禁 `:0`、不起常驻 Xvfb。
#   真正跑 ATL 的那层由 atl/runtime/scripts/atl-sandbox.sh / atl-run.sh 自己剥 WAYLAND_DISPLAY 并断言。
#
# 用法：
#   atl/openxr/scripts/atl-vulkan-wsi.sh --help
#   atl/openxr/scripts/atl-vulkan-wsi.sh --probe [null|valid|xattr-null|all]
#   atl/openxr/scripts/atl-vulkan-wsi.sh --run <stem|APK 路径> [--no-direct-egl] [-t 秒]
#   atl/openxr/scripts/atl-vulkan-wsi.sh --matrix [-t 秒]
#   atl/openxr/scripts/atl-vulkan-wsi.sh --neg [-t 秒]
#   atl/openxr/scripts/atl-vulkan-wsi.sh --self-test          离线自检（不建窗、不起 vscreen；含 NEG）
#
# 产物根 = device/out/atl-t109-20261205/（ATL_VKW_OUT 可覆盖）：
#   matrix-20261205.tsv            5 枚读数（产物树里**唯一**的 .tsv；各枚 stages.tsv 跑完即改名 stages.txt）
#   evidence/{null,valid,xattr-null}.txt    桩的原始输出（崩的那几行在落盘里）
#   device/runs/<stem>.log                沙箱那一层的完整输出
#   <stem>/{stages.txt,verdict.txt,raw/atl.log,...}   逐枚原始件（atl-sandbox.sh 落的）
#   src/vk_wsi_probe.c  bin/vk_wsi_probe              桩源码与二进制（删目录即净）
#
# 退出码：0 = 读数符合预期；1 = 有判据不成立；2 = 环境不可用（缺 gcc/头/vscreen/profile/APK）。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${ATL_VKW_OUT:-$REPO_ROOT/device/out/atl-t109-20261205}"
SRC="$OUT/src"
BIN="$OUT/bin"
EVID="$OUT/evidence"
PROBE="$BIN/vk_wsi_probe"
MATRIX_TSV="$OUT/matrix-20261205.tsv"
PROFILE="${ATL_VKW_PROFILE:-lob-remake}"
TIMEOUT=60
ATL_TEST_APKS="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-wrap-20261205}"
ATL_SRC="${ATL_SRC:-$REPO_ROOT/device/out/atl-20261204/src/android_translation_layer}"
# 5 枚：4 枚第十八轮基线（不设 ATL_DIRECT_EGL）+ sample_unity（设 ATL_DIRECT_EGL=1 才越过 WSI 墙）
MATRIX_APKS="${ATL_VKW_APKS:-demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel sample_unity_app}"
DIRECT_EGL_APKS="${ATL_VKW_DIRECT_APKS:-sample_unity_app}"
# 报告与自检共用的锚点行号（ATL 克隆 b87f045 上现查值；漂了自检要红，因为报告引的就是这些行）
NATIVE_WINDOW_C="$ATL_SRC/src/libandroid/native_window.c"
ANCHOR_DEFAULT_BRANCH=299
ANCHOR_XLIB_FILL=417

die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
log() { echo "[$SELF] $*"; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

vs_display() { cat "/tmp/vscreen/$PROFILE/display" 2>/dev/null; }

require_profile() {
	command -v vscreen >/dev/null || die_env "缺 vscreen（headless 显示入口）"
	[ -n "$(vs_display)" ] || die_env "profile $PROFILE 未起（先 vscreen start $PROFILE）"
}

# ---------- 桩 ----------
build_probe() {
	[ -f "$SRC/vk_wsi_probe.c" ] || die_env "缺桩源码 $SRC/vk_wsi_probe.c"
	command -v gcc >/dev/null || die_env "缺 gcc（桩要现编，不装包）"
	mkdir -p "$BIN" || die_env "建不了 $BIN"
	if [ ! -x "$PROBE" ] || [ "$SRC/vk_wsi_probe.c" -nt "$PROBE" ]; then
		gcc -O2 -g -Wall -Wextra -rdynamic -o "$PROBE" "$SRC/vk_wsi_probe.c" -lvulkan -lX11 \
			|| die_env "vk_wsi_probe 编译失败（缺 libvulkan/libX11 头时先报父代理，不装包）"
	fi
}

# 桩输出的判据（自检拿同一函数跑合成样本，NEG 靠它才有牙）
#   null / xattr-null：必须崩在 caps/xattr 这一步，且 fault addr = 0x968（与 T105 tombstone 对表）
#   valid：必须 VK_SUCCESS 且给出实数 extent
probe_verdict() { # $1 = 输出文件 $2 = 模式；stdout = ok|bad:<原因>
	local f=$1 mode=$2
	[ -s "$f" ] || { echo "bad:空输出"; return 0; }
	case "$mode" in
		null)
			grep -q 'SIGNAL 11 at stage=caps si_addr=0x968' "$f" && { echo ok; return 0; }
			if grep -q 'SIGNAL' "$f"; then echo "bad:崩了但不在 caps 或 fault addr 不是 0x968"; else echo "bad:没崩（预期 SIGSEGV）"; fi ;;
		xattr-null)
			grep -q 'SIGNAL 11 at stage=xattr si_addr=0x968' "$f" && { echo ok; return 0; }
			if grep -q 'SIGNAL' "$f"; then echo "bad:崩了但 fault addr 不是 0x968"; else echo "bad:没崩（预期 SIGSEGV）"; fi ;;
		valid)
			grep -q '\[valid\] → VK_SUCCESS' "$f" && grep -q 'currentExtent=[0-9]*x[0-9]*' "$f" \
				&& { echo ok; return 0; }
			grep -q 'VK_ERROR\|VkResult(' "$f" && { echo "bad:caps 返回错误"; return 0; }
			echo "bad:没有 VK_SUCCESS 读数" ;;
		*) echo "bad:未知模式 $mode" ;;
	esac
}

probe_one() { # $1 = 模式；输出落 $EVID/<mode>.txt，返回判据结果
	local mode=$1 txt="$EVID/$1.txt" disp v
	mkdir -p "$EVID"
	case "$mode" in
		null|xattr-null) timeout -k 5 60 vscreen exec "$PROFILE" -- "$PROBE" --mode "$mode" >"$txt" 2>&1 ;;
		valid)
			disp="$(vs_display)"
			[ -n "$disp" ] || die_env "profile $PROFILE 没有 display 号（先 vscreen start $PROFILE）"
			timeout -k 5 60 vscreen exec "$PROFILE" -- "$PROBE" --mode valid --display "$disp" >"$txt" 2>&1 ;;
		*) die_env "未知 probe 模式 $mode" ;;
	esac
	# 崩了的桩 rc 是 139，属预期，不看 rc 只看判据
	v="$(probe_verdict "$txt" "$mode")"
	log "probe $mode → $v（$txt）"
	[ "$v" = ok ]
}

do_probe() {
	local which="${1:-all}" rc=0 m
	build_probe
	require_profile
	case "$which" in
		all) for m in xattr-null null valid; do probe_one "$m" || rc=1; done ;;
		*) probe_one "$which" || rc=1 ;;
	esac
	return "$rc"
}

# ---------- 单枚 / 矩阵 ----------
read_stage_field() { # $1 = stages.txt $2 = 列号（1-based）
	awk -F'\t' -v c="$2" 'NR==2{print $c}' "$1" 2>/dev/null
}

run_apk() { # $1 = stem 或 apk 路径 $2 = direct_egl(0/1)；成功时往 MATRIX_TSV 追加一行
	local arg=$1 direct=$2 apk stem run_log rc=0
	case "$arg" in
		*/*.apk) apk=$arg ;;
		*.apk) apk="$ATL_TEST_APKS/$arg" ;;
		*) apk="$ATL_TEST_APKS/$arg.apk" ;;
	esac
	[ -f "$apk" ] || die_env "APK 不存在: $apk"
	stem="$(basename "${apk%.apk}")"
	mkdir -p "$OUT/runs"
	run_log="$OUT/runs/$stem.log"
	local -a envs=(ATL_P2_OUT="$OUT" ATL_PREFIX="$ATL_PREFIX")
	[ "$direct" = 1 ] && envs+=(ATL_DIRECT_EGL=1)
	env "${envs[@]}" timeout -k 20 $((TIMEOUT + 60)) \
		bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run "$apk" -t "$TIMEOUT" >"$run_log" 2>&1 || rc=$?
	# 产物树只留一个 .tsv（矩阵表）：各枚的 stages.tsv 改名 stages.txt（与 atl-gles-surface.sh 同形）
	[ -f "$OUT/$stem/stages.tsv" ] && mv -f "$OUT/$stem/stages.tsv" "$OUT/$stem/stages.txt"
	local st="$OUT/$stem/stages.txt" stage attrib wh counters atl_rc
	if [ -f "$st" ]; then
		stage="$(read_stage_field "$st" 2)"
		attrib="$(read_stage_field "$st" 3)"
		counters="$(read_stage_field "$st" 4)"
		atl_rc="$(read_stage_field "$st" 5)"
		wh="$(read_stage_field "$st" 7)"
	fi
	[ -n "${stage:-}" ] || { stage=no-reading; attrib=""; counters=""; atl_rc="$rc"; wh=""; }
	printf '%s.apk\t%s\t%s\t%s\t%s\t%s\t%s\n' "$stem" "$stage" "$attrib" "${wh:-0}" \
		"${counters:-}" "${atl_rc:-$rc}" "$direct" >>"$MATRIX_TSV"
	log "  $stem → stage=$stage attribution=${attrib:-?} window_hit=${wh:-?} direct_egl=$direct runner_rc=$rc"
	[ "$stage" != no-reading ]
}

wants_direct() { local s; for s in $DIRECT_EGL_APKS; do [ "$s" = "$1" ] && return 0; done; return 1; }

do_matrix() {
	printf 'apk\tstage\tattribution\twindow_hit\tcounters\tatl_rc\tdirect_egl\n' >"$MATRIX_TSV"
	mkdir -p "$OUT"
	local rc=0 stem d
	for stem in $MATRIX_APKS; do
		d=0; wants_direct "$stem" && d=1
		run_apk "$stem" "$d" || rc=1
	done
	column -t -s $'\t' "$MATRIX_TSV" 2>/dev/null || cat "$MATRIX_TSV"
	return "$rc"
}

# 阴性对照：tunnel 去掉 OpenSLES shim 必须仍判 3-native/native_symbol（判据不能被 fix 吞掉）
do_neg() {
	mkdir -p "$OUT/neg-noshim/runs"
	local apk="$ATL_TEST_APKS/ndk_sample_endless_tunnel.apk" rc=0
	[ -f "$apk" ] || die_env "APK 不存在: $apk"
	ATL_P2_OUT="$OUT/neg-noshim" ATL_PREFIX="$ATL_PREFIX" timeout -k 20 $((TIMEOUT + 60)) \
		bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run "$apk" -t "$TIMEOUT" --no-opensles \
		>"$OUT/neg-noshim/runs/ndk_sample_endless_tunnel.log" 2>&1 || rc=$?
	local st="$OUT/neg-noshim/ndk_sample_endless_tunnel/stages.tsv"
	local stage attrib
	[ -f "$st" ] || { log "neg: 缺 $st"; return 1; }
	stage="$(read_stage_field "$st" 2)"; attrib="$(read_stage_field "$st" 3)"
	log "neg(no-opensles) tunnel → stage=$stage attribution=$attrib runner_rc=$rc"
	[ "$stage" = 3-native ] && [ "$attrib" = native_symbol ] && { log "neg: 仍 native_symbol（判据有牙）"; return 0; }
	log "neg: 期望 3-native/native_symbol，实得 $stage/$attrib"
	return 1
}

# ---------- 离线自检 ----------
ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS + 1)); echo "  PASS: $*"; }
st_fail() { ST_FAIL=$((ST_FAIL + 1)); echo "  FAIL: $*"; }

# 矩阵表的判据（--matrix 的收尾与自检共用；自检用合成表跑 NEG）
matrix_verdict() { # $1 = tsv；stdout = ok|bad:<原因>
	local f=$1 n stem row
	[ -s "$f" ] || { echo "bad:表为空"; return 0; }
	n=$(($(wc -l <"$f") - 1))
	[ "$n" -ge 5 ] || { echo "bad:只有 $n 枚（<5）"; return 0; }
	grep -qE '^sample_unity(_app)?\.apk' "$f" || { echo "bad:缺 sample_unity 行"; return 0; }
	# sample_unity 必须真跑到 5-window/ran_ok：只写行不给读数（仍是 3-native/vulkan）不算越过 WSI 墙
	row="$(grep -E '^sample_unity(_app)?\.apk' "$f" | head -1)"
	case "$row" in
		*ran_ok*) ;;
		*) echo "bad:sample_unity 仍不是 ran_ok"; return 0 ;;
	esac
	for stem in demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel; do
		row="$(grep -E "^$stem(_app)?\.apk" "$f" | head -1)"
		[ -n "$row" ] || { echo "bad:缺 $stem 行"; return 0; }
		case "$row" in
			*ran_ok*) ;;
			*) echo "bad:$stem 不再 ran_ok"; return 0 ;;
		esac
	done
	echo ok
}

anchor_line() { grep -n -F "$1" "$2" 2>/dev/null | head -1 | cut -d: -f1; }

do_self_test() {
	local tmp rc
	tmp="$(mktemp -d)"
	log "S0 自检物料 $tmp"

	if build_probe >/dev/null 2>&1; then st_ok "S1 vk_wsi_probe 编译 + 就位"; else st_fail "S1 桩编译失败"; fi

	bash "$0" --help >/dev/null 2>&1; rc=$?
	[ "$rc" = 0 ] && st_ok "S2 --help rc=0" || st_fail "S2 --help rc=$rc"
	bash "$0" --definitely-not-an-option >/dev/null 2>&1; rc=$?
	[ "$rc" = 2 ] && st_ok "S2 未知参数 rc=2" || st_fail "S2 未知参数 rc=$rc（不是 2）"

	# S3 桩判据：阳性样本必须 ok
	printf '[vk-wsi] [null] 调 vkGetPhysicalDeviceSurfaceCapabilitiesKHR(surface=0x1) …\n[vk-wsi] SIGNAL 11 at stage=caps si_addr=0x968 (fault addr)\n' >"$tmp/null-ok.txt"
	[ "$(probe_verdict "$tmp/null-ok.txt" null)" = ok ] && st_ok "S3 null 档崩在 caps/0x968 → ok" || st_fail "S3 null 阳性样本被判错"
	printf '[vk-wsi] [valid] → VK_SUCCESS  minImageCount=3 maxImageCount=8 currentExtent=320x240 supportedTransforms=0x1\n' >"$tmp/valid-ok.txt"
	[ "$(probe_verdict "$tmp/valid-ok.txt" valid)" = ok ] && st_ok "S3 valid 档 VK_SUCCESS → ok" || st_fail "S3 valid 阳性样本被判错"

	# S4 NEG：桩判据不能「崩了就 ok」——换 fault addr / 换阶段 / 不崩 都必须红
	printf '[vk-wsi] SIGNAL 11 at stage=caps si_addr=0x8 (fault addr)\n' >"$tmp/null-badaddr.txt"
	case "$(probe_verdict "$tmp/null-badaddr.txt" null)" in bad:*) st_ok "S4 NEG fault addr 不是 0x968 → 红" ;; *) st_fail "S4 NEG1 失效" ;; esac
	printf '[vk-wsi] SIGNAL 11 at stage=surface si_addr=0x968 (fault addr)\n' >"$tmp/null-badstage.txt"
	case "$(probe_verdict "$tmp/null-badstage.txt" null)" in bad:*) st_ok "S4 NEG 崩在别的阶段 → 红" ;; *) st_fail "S4 NEG2 失效" ;; esac
	printf '[vk-wsi] 没崩？status=0\n' >"$tmp/null-nocrash.txt"
	case "$(probe_verdict "$tmp/null-nocrash.txt" null)" in bad:*) st_ok "S4 NEG 没崩 → 红" ;; *) st_fail "S4 NEG3 失效" ;; esac
	printf '[vk-wsi] [valid] → VkResult(-1)\n' >"$tmp/valid-err.txt"
	case "$(probe_verdict "$tmp/valid-err.txt" valid)" in bad:*) st_ok "S4 NEG valid 档返回错误 → 红" ;; *) st_fail "S4 NEG4 失效" ;; esac

	# S5 矩阵判据：5 枚 + 4 枚基线 ran_ok + sample_unity 在表
	{
		printf 'apk\tstage\tattribution\twindow_hit\tcounters\tatl_rc\tdirect_egl\n'
		for s in demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel sample_unity_app; do
			printf '%s.apk\t5-window\tran_ok\t1\tlifecycle=3\t124\t%s\n' "$s" "$([ "$s" = sample_unity_app ] && echo 1 || echo 0)"
		done
	} >"$tmp/matrix-ok.tsv"
	[ "$(matrix_verdict "$tmp/matrix-ok.tsv")" = ok ] && st_ok "S5 合格矩阵 → ok" || st_fail "S5 合格矩阵被判错"

	# S6 NEG：少一枚 / 基线回归 / sample_unity 没跑起来 都必须红
	head -5 "$tmp/matrix-ok.tsv" >"$tmp/matrix-4.tsv"
	case "$(matrix_verdict "$tmp/matrix-4.tsv")" in bad:*) st_ok "S6 NEG 只有 4 枚 → 红" ;; *) st_fail "S6 NEG1 失效" ;; esac
	sed 's/^demo_app.apk\t5-window\tran_ok/demo_app.apk\t3-native\tgl/' "$tmp/matrix-ok.tsv" >"$tmp/matrix-regr.tsv"
	case "$(matrix_verdict "$tmp/matrix-regr.tsv")" in bad:*) st_ok "S6 NEG demo_app 回归 → 红" ;; *) st_fail "S6 NEG2 失效" ;; esac
	sed 's/^sample_unity_app.apk\t5-window\tran_ok/sample_unity_app.apk\t3-native\tvulkan/' "$tmp/matrix-ok.tsv" >"$tmp/matrix-uni.tsv"
	case "$(matrix_verdict "$tmp/matrix-uni.tsv")" in bad:*) st_ok "S6 NEG sample_unity 仍在 vulkan 档（只写行不给读数不算过）" ;; *) st_fail "S6 NEG3 失效（vulkan 档样本被判 ok）" ;; esac

	# S7 定因锚点：报告引的 file:line 必须现查对得上（漂了就红，免得报告引用过期行号）
	if [ -f "$NATIVE_WINDOW_C" ]; then
		local l1 l2
		l1="$(anchor_line 'if (!getenv("ATL_DIRECT_EGL"))' "$NATIVE_WINDOW_C")"
		l2="$(anchor_line 'VkXlibSurfaceCreateInfoKHR x11_create_info' "$NATIVE_WINDOW_C")"
		{ [ "$l1" = "$ANCHOR_DEFAULT_BRANCH" ] && [ "$l2" = "$ANCHOR_XLIB_FILL" ]; } \
			&& st_ok "S7 ATL 锚点 native_window.c:$l1（默认档空实现）/:$l2（无条件填 xlib 句柄）" \
			|| st_fail "S7 ATL 锚点漂了：默认档=$l1（报告写 $ANCHOR_DEFAULT_BRANCH）xlib 填充=$l2（报告写 $ANCHOR_XLIB_FILL）"
		grep -q 'vkCreateXlibSurfaceKHR(instance, &x11_create_info' "$NATIVE_WINDOW_C" \
			&& st_ok "S7 bionic_vkCreateAndroidSurfaceKHR 仍把 x11_create_info 直送（未校验 dpy/window）" \
			|| st_fail "S7 x11_create_info 送法变了（可能上游已修，报告需重写）"
	else
		echo "  SKIP: S7 缺 $NATIVE_WINDOW_C（ATL 克隆不在，跳过锚点核对）"
	fi

	# S8 显示隔离硬线不得被本脚本碰
	grep -q 'env -u WAYLAND_DISPLAY' "$REPO_ROOT/atl/runtime/scripts/atl-run.sh" \
		&& st_ok "S8 atl-run.sh 的 :0 隔离断言仍在" || st_fail "S8 atl-run.sh 隔离断言消失"
	[ "$(grep -cE 'Xvfb :[0-9]|DISPLAY=:[0-9]' "$REPO_ROOT/atl/openxr/scripts/atl-vulkan-wsi.sh")" = 0 ] \
		&& st_ok "S8 本脚本不写死 :N / 不起 Xvfb" || st_fail "S8 本脚本出现写死显示号"

	rm -rf "$tmp"
	echo "self-test: PASS=$ST_PASS FAIL=$ST_FAIL"
	[ "$ST_FAIL" = 0 ]
}

# ---------- 参数 ----------
ACTION=""
APK_ARG=""
PROBE_MODE=""
SINGLE_DIRECT=1
while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) usage; exit 0 ;;
		--probe) ACTION=probe; shift ;;
		--run) ACTION=run; APK_ARG="${2:?--run 需要 APK 路径或 stem}"; shift 2 ;;
		--matrix) ACTION=matrix; shift ;;
		--neg) ACTION=neg; shift ;;
		--self-test) ACTION=selftest; shift ;;
		--no-direct-egl) SINGLE_DIRECT=0; shift ;;
		-t|--timeout) TIMEOUT="${2:?}"; shift 2 ;;
		-p|--profile) PROFILE="${2:?}"; shift 2 ;;
		-o|--out) OUT="${2:?}"; SRC="$OUT/src"; BIN="$OUT/bin"; EVID="$OUT/evidence"; PROBE="$BIN/vk_wsi_probe"
			MATRIX_TSV="$OUT/matrix-20261205.tsv"; shift 2 ;;
		-*) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
		*)
			if [ "$ACTION" = probe ] && [ -z "${PROBE_MODE:-}" ]; then PROBE_MODE="$1"; shift; else
				echo "[usage] 多余参数: $1（--help 看用法）" >&2; exit 2; fi ;;
	esac
done

[ -n "$ACTION" ] || { usage >&2; exit 2; }

printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only ATL vscreen/headless display（不碰平板 Linux 面板）\n'
case "$ACTION" in
	probe) do_probe "${PROBE_MODE:-all}" ;;
	run) require_profile; mkdir -p "$OUT"
		printf 'apk\tstage\tattribution\twindow_hit\tcounters\tatl_rc\tdirect_egl\n' >"$MATRIX_TSV"
		run_apk "$APK_ARG" "$SINGLE_DIRECT" ;;
	matrix) require_profile; do_matrix ;;
	neg) require_profile; do_neg ;;
	selftest) do_self_test ;;
esac
