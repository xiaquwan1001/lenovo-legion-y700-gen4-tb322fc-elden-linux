#!/usr/bin/env bash
# atl-sandbox.sh — T105 P2：把 ATL 跑进 bwrap 沙箱（2026-12-05，第十六轮 lane c）
#
# 上游没有隔离层（决策⑦：bwrap 自建，不用 Flatpak），这个脚本只做「包一层沙箱 + 判出窗」，
# 不碰 ATL 源码、不改 ~/.local/atl-20261204（只 **只读** 绑定它）。
#
# 沙箱形状（每一行都是可核对的约束，--dry-run 会把它逐行打出来）：
#   · 根只来自 --ro-bind /usr /etc（+ /lib /lib64 /bin /sbin 四个 usr 软链），
#     不绑定宿主 / 根 ⇒ 用户 HOME 整棵树在沙箱里看不见（这不是机密性沙箱，见报告「已知缺口」）；
#   · ATL 前缀、art 产物、APK 三者 --ro-bind ⇒ 沙箱内对前缀的写入必然 EROFS；
#   · per-apk 可写目录只有三个：appdata（ANDROID_APP_DATA_DIR）、art-cache（ANDROID_DATA/dex2oat）、
#     home（沙箱内 HOME），再加一个 per-apk 的 /tmp ⇒ 卸载 = 删这三个目录；
#   · --dev-bind /dev + --proc /proc（GTK/EGL 要 /dev/dri 与 /proc/self）；
#   · 宿主 socket 共享：/tmp/.X11-unix（X11）、$XDG_RUNTIME_DIR（wayland socket + dbus + portal）、
#     vscreen 的 runtime 目录（wayland-1 在 /tmp/vscreen/<profile>/run 下）；
#   · 网络默认**不隔离**（与 P1 基线可比）；加 --net 才 `--unshare-net`（断网档）。
#     ★ 2026-12-05 落定（第十七轮 lane a）：就保持这个方向 —— 默认档 = 沿用宿主网络，`--net` 才断网。
#     理由一句话：本面研究的变量是 APK 的 ATL 能力，不是网络策略，默认档必须与 P1/P2 历史读数同构，
#     否则每换一次默认值，stages.tsv 就少一个可比基线。
#   · OpenSLES shim（第十七轮 lane a）：本脚本按需把 `device/out/atl-t107-20261205/lib/libopensles_shim.so`
#     `--ro-bind` 进沙箱并 `--setenv LD_PRELOAD`（默认自动探测：**前缀已装真库 `libOpenSLES.so.1` 就不挂**，
#     没装才退回 shim —— 否则 shim 会盖住真库，见 atl/opensles-audio/scripts/atl-opensles-install.sh），不 install、不写前缀。
#     `--opensles` 强制挂（产物缺 ⇒ 退出码 2），`--no-opensles` 关掉（对照跑）。
#
# ★ 显示隔离（照 atl/runtime/scripts/atl-run.sh 的既有硬约束，2026-12-04 事故后写死）：
#   外层自己 `env -u WAYLAND_DISPLAY -u DISPLAY` 剥掉宿主桌面变量，只认 vscreen profile（默认 lob-remake），
#   内层再断言一次：`WAYLAND_DISPLAY` 必须为空、`DISPLAY` 不得等于宿主桌面（默认 :0）。
#   断言不过 ⇒ 打 `REFUSE` 并 exit 2，一个窗口都不会建。
#
# 退出码：0 = ran_ok（生命周期跑到 + 无头屏上真出窗）；1 = 归因到某个失败阶段；2 = 环境不可用
#          （缺 bwrap/vscreen/ATL/art、APK 不存在、显示隔离断言失败）。
#
# 用法：
#   atl/runtime/scripts/atl-sandbox.sh --help
#   atl/runtime/scripts/atl-sandbox.sh --list                       列出 APK 物料（原生库数/ABI）
#   atl/runtime/scripts/atl-sandbox.sh --dry-run <apk> [--net]      只自检 + 打印将执行的 argv（不启 vscreen、不跑 APK）
#   atl/runtime/scripts/atl-sandbox.sh --run <apk> [--net] [-t 秒] [--opensles|--no-opensles] [--atl-arg ARG]…
#                                                       真跑：vscreen exec <profile> 里 bwrap 跑 ATL + 出窗采样
#   atl/runtime/scripts/atl-sandbox.sh --self-test                  离线自检（不建 GUI 窗、不起 vscreen）
#   选项：-t/--timeout <秒> 单次上限（默认 60）；--net = --unshare-net；-p/--profile（默认 lob-remake）；
#         --opensles / --no-opensles = 挂/不挂 OpenSLES shim（默认自动探测产物是否存在）；
#         --atl-arg ARG = 原样透传给 ATL 二进制的一个参数（可重复，按给出顺序，排在 APK 之前），
#                         例：`--atl-arg --sdk-int --atl-arg 30`；只改本次运行的 argv，不改任何前缀（r74）
#                         dry-run 的 bwrap argv 会把它打出来；verdict.txt 记一行 atl_args=… 留痕
#         --__inner <apk>（内部用）vscreen exec 里重新进入本脚本、真正 bwrap 的那一层
#
# 产物：device/out/atl-p2-20261205/<apk>/ 下 stages.tsv / verdict.txt / bwrap-argv.txt /
#       raw/{atl.log,inner.log,sway-watch.jsonl} + appdata/ art-cache/ home/ tmp/（可写区，删即净）。
#       （第十七轮 lane a 的产物根用 ATL_P2_OUT=device/out/atl-t107-20261205 覆盖；矩阵 = atl/runtime/scripts/atl-sandbox-matrix.sh）
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

# 前缀探测（2026-12-05 r25）：未显式设 ATL_PREFIX 时，优先用带 libandroid 补丁的 wrap 前缀；
# 否则会跑旧机器翻译层、得到 native_symbol 一类假阴性（见 PITFALLS #841 的上游坑）。
if [ -z "${ATL_PREFIX:-}" ]; then
	for _p in "$HOME/.local/atl-wrap-20261205" "$HOME/.local/atl-20261204"; do
		[ -x "$_p/bin/android-translation-layer" ] && { ATL_PREFIX="$_p"; break; }
	done
	ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-20261204}"
fi
ATL_ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
ATL_BIN="$ATL_PREFIX/bin/android-translation-layer"
ATL_TEST_APKS="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
RUNNER="$REPO_ROOT/atl/runtime/scripts/atl-run.sh"   # 只读复用它的窗口采样器（--__swaywatch），不改它

PROFILE=lob-remake
OUT_ROOT="${ATL_P2_OUT:-$REPO_ROOT/device/out/atl-p2-20261205}"
TIMEOUT=60
NET_ISOLATE=0
# OpenSLES shim：auto = 前缀里已装真库就用真库、否则产物在就挂 shim；on = 强制挂（缺则退出码 2）；off = 不挂
# ★ 2026-12-06（第三十六轮 lane ATL）：auto 档不再无脑 preload —— `LD_PRELOAD` 会盖住前缀里的真库。
#   `atl/opensles-audio/scripts/atl-opensles-install.sh` 把上游 `libopensles-standalone` 装成前缀一等件后，正确做法就是让它走
#   bionic_translation 的 cfg.d 映射；只有在真库缺席时才退回 shim。
OPENSLES_REAL_LIB="${ATL_OPENSLES_REAL_LIB:-$ATL_PREFIX/lib/x86_64-linux-gnu/libOpenSLES.so.1}"
# ★ 必须能从环境继承：--__inner 那层是重新进入本脚本、不带外层的开关，全靠这个变量传下去
#   （否则外层 --no-opensles 跑出的是「挂了 shim」的结果，bwrap-argv.txt 也就成了假账）。
OPENSLES_MODE="${OPENSLES_MODE:-auto}"
OPENSLES_SHIM="${ATL_OPENSLES_SHIM:-$REPO_ROOT/device/out/atl-t107-20261205/lib/libopensles_shim.so}"
MODE=""
APK=""
# 原样透传给 ATL 的额外参数（r74）：--__inner 那层要重新解析，靠同一串参数再传一遍（见 do_run 的内层调用）
ATL_EXTRA_ARGS=()

die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
log() { echo "[$SELF] $*"; }

usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

# 本次运行到底挂不挂 shim ⇒ 打印 "1 <path>" 或 "0"
opensles_resolve() {
  case "$OPENSLES_MODE" in
    off) echo 0; return 0 ;;
    on)  [ -f "$OPENSLES_SHIM" ] || die_env "--opensles 但 shim 产物不存在：$OPENSLES_SHIM（先 atl/opensles-audio/scripts/atl-opensles-shim.sh --build）"
         echo "1 $OPENSLES_SHIM"; return 0 ;;
    *)   # auto：前缀装了真库 ⇒ 不 preload（否则 shim 会盖住真库）；没装 ⇒ 有 shim 就挂
         [ -f "$OPENSLES_REAL_LIB" ] && { echo 0; return 0; }
         [ -f "$OPENSLES_SHIM" ] && { echo "1 $OPENSLES_SHIM"; return 0; }
         echo 0; return 0 ;;
  esac
}

# ---- bwrap argv 构造（--dry-run 打印的就是内层真正 exec 的那一串） ----
bwrap_base_argv() {
  printf '%s\n' \
    --die-with-parent --unshare-pid \
    --ro-bind /usr /usr --ro-bind /etc /etc \
    --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
    --symlink usr/bin /bin --symlink usr/sbin /sbin \
    --dev-bind /dev /dev --proc /proc
  [ "$NET_ISOLATE" = 1 ] && printf '%s\n' --unshare-net
  return 0
}

# 需要 SB_TMP / SB_APP_DATA / SB_ART_CACHE / SB_HOME / APK 已定义
bwrap_run_argv() {
  bwrap_base_argv
  printf '%s\n' \
    --ro-bind "$ATL_PREFIX" "$ATL_PREFIX" \
    --ro-bind "$ATL_ART_OUT" "$ATL_ART_OUT"
  # 先铺 /tmp（per-apk），再把 X11 socket / 运行时目录挂回去；APK 的 ro-bind 放在最后，免得被 /tmp 遮住
  # ★ 宿主 TMPDIR 不 bound 进沙箱（例如 TMPDIR=~/.cache/xxx）：继承进去指向不存在的路径会让
  #   GdkPixbuf 解码失败（gdk_texture_new_for_pixbuf(NULL) ⇒ `<bitmap> needs a valid src`），
  #   multitouch 因此从 ran_ok 跌到 system_service（本轮 A/B 实证）。故沙箱内固定 TMPDIR=/tmp（= SB_TMP）。
  printf '%s\n' --bind "$SB_TMP" /tmp
  [ -d /tmp/.X11-unix ] && printf '%s\n' --bind /tmp/.X11-unix /tmp/.X11-unix
  [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "${XDG_RUNTIME_DIR:-}" ] \
    && printf '%s\n' --bind "$XDG_RUNTIME_DIR" "$XDG_RUNTIME_DIR"
  [ -n "${VSCREEN_RUN_DIR:-}" ] && [ -d "${VSCREEN_RUN_DIR:-}" ] \
    && printf '%s\n' --bind "$VSCREEN_RUN_DIR" "$VSCREEN_RUN_DIR"
  # OpenSLES shim：只读挂到原路径 + LD_PRELOAD（沙箱内唯一生效面；宿主与系统路径都不写）
  local os_on os_path
  read -r os_on os_path <<<"$(opensles_resolve)"
  if [ "$os_on" = 1 ]; then
    printf '%s\n' --ro-bind "$os_path" "$os_path" --setenv LD_PRELOAD "$os_path"
  fi
  printf '%s\n' \
    --ro-bind "$APK" "$APK" \
    --bind "$SB_APP_DATA" "$SB_APP_DATA" \
    --bind "$SB_ART_CACHE" "$SB_ART_CACHE" \
    --bind "$SB_HOME" "$SB_HOME" \
    --setenv HOME "$SB_HOME" \
    --setenv TMPDIR /tmp \
    -- "$ATL_BIN" ${ATL_EXTRA_ARGS[@]+"${ATL_EXTRA_ARGS[@]}"} "$APK"
}

print_argv() { printf '  bwrap'; while IFS= read -r a; do printf ' %q' "$a"; done; printf '\n'; }

# ---- 归因：与 atl/runtime/scripts/atl-run.sh 的 cnt()/attribute() 逐字一致（抄写，不改原脚本） ----
# 抄写而不是抽函数的好处 = 沙箱档与 P1 的 stages.tsv 读数可直接对表；两处若分叉，以 atl-run.sh 为准。
cnt() { local n; n="$(LC_ALL=C grep -aciE "$1" "$2" 2>/dev/null)"; echo "$((n + 0))"; }

attribute() {
  local log="$1"
  local nj nn ng nv nw ns nl nx
  nj="$(cnt 'ClassNotFoundException|NoClassDefFoundError|NoSuchMethodError|NoSuchFieldError|AbstractMethodError' "$log")"
  nn="$(cnt 'failed to link lib|Unable to load native library|undefined symbol:|cannot locate symbol|dlopen failed' "$log")"
  nw="$(cnt 'android\.webkit\.WebView|WebViewFactory|ChromiumWebViewDelegate|WebViewLoader' "$log")"
  # 与 atl-run.sh 同步（2026-12-05）：GSK/GTK 的 `vkQueuePresentKHR(): … (VK_SUBOPTIMAL_KHR)` 是良性
  # 呈现提示，不清掉会把带原生库的 APK 一律误判成 vulkan（`swapchain` 命中）。
  # 2026-12-05 第二十一轮收口补：GSK 在宿主显存紧张时会打 `Gdk-WARNING **: Vulkan: Loader Message:
  # terminator_CreateDevice … vkCreateDevice … VK_ERROR_INITIALIZATION_FAILED`，App 照常出窗；
  # 按「谁打印的」整行剥掉（App 行从不带 Gdk-/Gtk- 前缀）。
  nv="$(LC_ALL=C grep -avE 'VK_SUBOPTIMAL_KHR|vkQueuePresentKHR|Gdk-WARNING|Gtk-WARNING' "$log" \
        | LC_ALL=C grep -acE 'vkCreate[A-Za-z]*|VK_ERROR_[A-Z_]+|libvulkan\.so|vkGetPhysicalDevice|swapchain' 2>/dev/null || true)"
  nv=$((nv + 0))
  # 与 atl-run.sh 同步（2026-12-05 第十八轮 lane c）：GLThread 的 `waiting … mHaveEglContext: false …
  # mWaitingForSurface: true` 是 surface 到手之前的**正常等待态**，不是 GL 失败（gles3jni 随后就
  # egl createSurface → onSurfaceCreated → onSurfaceChanged(960,493) 并真渲染，窗口像素抓取为证）。
  # 真失败信号换成：EGL_BAD_*/eglCreate* failed/eglMakeCurrent failed/eglSwapBuffers failed/mSurfaceIsBad: true。
  # 2026-12-08 第五十轮口径修（与 atl-run.sh 同步，证据 = device/out/atl-gl-noise-r50-20261208/）：
  # ① `glGetError` 改 `(^|[^A-Za-z_])` 显式边界：`eglGetError: 12288`（= EGL_SUCCESS）是 `glGetError` 的
  #    前缀超串，宽正则会把 Moonlight 的成功读回误归 gl（\b 也不行，e 是词字符）。
  # ② GSK 自打的 `gdk_gl_context_make_current() failed`（带 `(android-translation-layer:N): Gdk-WARNING`
  #    前缀，sdl2 实测 5 行）按「谁打印的」剥离，不计 gl；App 的 GL 失败行从不带 Gdk-/Gtk- 前缀。
  # ③ 2026-12-28 第 137 轮：ATL 自己打的 GLES1 回退提示行
  #    `HACK: eglCreateContext failed for GLES1; Creating desktop GL compatibility context instead, …`
  #    （`src/api-impl-jni/egl/com_google_android_gles_jni_EGLImpl.c:72`）是**良性回退**（随后建桌面 GL 兼容
  #    上下文、App 照常出窗，Moonlight 实测 `window_hit=1`/`lifecycle=3`），却命中 `eglCreate[A-Za-z]* failed`
  #    ⇒ 把 Moonlight 误归 `3-native/gl`（r51 前缀不打印该行所以没命中；r127 树打印 ⇒ r137 重基线首现）。
  #    按「谁打印的」整行剥掉（只认行首的 HACK 原文，不放过真实的 eglCreate* failed 失败行）。
  # GSK 自打行 / ATL 良性回退行按「谁打印的」剥离后在干净流上计数（cnt() 第二参是文件名，过滤内容必须走管道）
  ng="$(LC_ALL=C grep -avE 'Gdk-WARNING.*gdk_gl_context_make_current' "$log" 2>/dev/null \
        | LC_ALL=C grep -avE '^HACK: eglCreateContext failed for GLES1' 2>/dev/null \
        | LC_ALL=C grep -aciE 'EGL_BAD_|eglCreate[A-Za-z]* failed|eglMakeCurrent failed|eglSwapBuffers failed|mSurfaceIsBad: true|GLESv[23]|GLUtils|(^|[^A-Za-z_])glGetError' 2>/dev/null)"
  ng=$((ng + 0))
  ns="$(cnt 'system_server|systemservice|Pending exception |JNI DETECTED ERROR IN APPLICATION|NotificationManager|AccountManager|TelephonyManager|/sys/bus/iio|PackageParser.*(Unable|Unknown element)' "$log")"
  nl="$(cnt 'onResume - yay!|onWindowFocusChanged - yay!|entering main loop' "$log")"
  nx="$(cnt 'Fatal signal [0-9]+|SIGSEGV|SIGABRT' "$log")"

  local stage attribution
  if [ "$nj" -gt 0 ]; then stage=4-framework; attribution=java_class
  elif [ "$nw" -gt 0 ]; then stage=4-framework; attribution=webview
  elif [ "$nv" -gt 0 ]; then stage=3-native; attribution=vulkan
  elif [ "$ng" -gt 0 ]; then stage=3-native; attribution=gl
  elif [ "$nn" -gt 0 ]; then stage=3-native; attribution=native_symbol
  elif [ "$ns" -gt 0 ] && [ "$nl" -eq 0 ]; then stage=4-framework; attribution=system_service
  elif [ "$nl" -gt 0 ] && [ "${ATL_WINDOW_HIT:-0}" -gt 0 ]; then stage=5-window; attribution=ran_ok
  elif [ "$nl" -gt 0 ]; then stage=4-framework; attribution=ran_nowindow
  elif [ "$nx" -gt 0 ]; then stage=4-framework; attribution=unclear
  else stage=2-art-boot; attribution=unclear
  fi
  printf '%s\t%s\tjava=%s native=%s gl=%s vulkan=%s webview=%s service=%s lifecycle=%s signal=%s\n' \
    "$stage" "$attribution" "$nj" "$nn" "$ng" "$nv" "$nw" "$ns" "$nl" "$nx"
}

# ---- vscreen 小工具（与 atl-run.sh 同形：display 号要自己读回，exec 的 export 只进它自己的 subshell） ----
vs_display() {
  local d; d="$(cat "/tmp/vscreen/$PROFILE/display" 2>/dev/null || true)"
  [ -n "$d" ] || d="$(vscreen status "$PROFILE" 2>/dev/null | sed -n 's/.*DISPLAY=\(:[0-9]*\).*/\1/p' | head -1)"
  printf '%s' "$d"
}
vs_swaysock() {
  local pid="$1" base="/tmp/vscreen/$PROFILE/run"
  ls -t "$base/sway-ipc.$(id -u).$pid.sock" 2>/dev/null | head -1
}

# ---- 内层：vscreen exec 里执行，唯一真正建 bwrap 的地方 ----
inner_main() {
  local apk="$1"
  if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    echo "REFUSE: 继承了 WAYLAND_DISPLAY=${WAYLAND_DISPLAY}（GTK 会打到用户真实桌面）" >&2
    exit 2
  fi
  if [ -n "${DISPLAY:-}" ] && [ "${DISPLAY}" = "${ATL_HOST_DISPLAY:-:0}" ]; then
    echo "REFUSE: DISPLAY=${DISPLAY} 是宿主桌面，拒绝建可见窗口" >&2
    exit 2
  fi
  export GDK_BACKEND=x11
  local req
  for req in SB_HOME SB_APP_DATA SB_ART_CACHE SB_TMP RAW ATL_BIN ATL_ART_OUT; do
    [ -n "${!req:-}" ] || die_env "内层缺环境变量 $req（应由外层导出）"
  done
  echo "inner: DISPLAY=${DISPLAY:-unset} WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset} profile=${VSCREEN_PROFILE:-?} host_display=${ATL_HOST_DISPLAY:-?}"
  mkdir -p "$SB_HOME" "$SB_APP_DATA" "$SB_ART_CACHE" "$SB_TMP" "$RAW" || die_env "建不了沙箱可写区"
  local rc=0
  # 沙箱 argv ⇒ 数组（逐行；不 eval，避免空格/引号二次解释）
  local -a argv=()
  while IFS= read -r a; do argv+=("$a"); done < <(bwrap_run_argv)
  LD_LIBRARY_PATH="$ATL_LD" PATH="$ATL_ART_OUT/bin:$PATH" \
  ANDROID_DATA="$SB_ART_CACHE" ANDROID_APP_DATA_DIR="$SB_APP_DATA" \
  timeout -k 5 "$TIMEOUT" bwrap "${argv[@]}" > "$RAW/atl.log" 2>&1 || rc=$?
  echo "atl_rc=$rc" >> "$RAW/atl.log"
  exit "$rc"
}

# ---- 物料清单 ----
do_list() {
  [ -d "$ATL_TEST_APKS" ] || die_env "找不到测试 APK 目录: $ATL_TEST_APKS"
  command -v unzip >/dev/null || die_env "缺 unzip"
  printf '%-46s %10s %5s  %s\n' APK BYTES N_SO ABIS
  local f n_so abis
  for f in "$ATL_TEST_APKS"/*.apk; do
    n_so="$(unzip -Z1 "$f" 2>/dev/null | grep -c '\.so$')"
    abis="$(unzip -Z1 "$f" 2>/dev/null | sed -n 's|^lib/\([^/]*\)/.*|\1|p' | sort -u | tr '\n' ',')"
    printf '%-46s %10s %5s  %s\n' "$(basename "$f")" "$(stat -c%s "$f")" "${n_so:-0}" "${abis%,}"
  done
}

# ---- 静态环境自检（--dry-run / --run 共用；dry-run 不启 vscreen） ----
resolve_apk() {
  [ -n "$APK" ] || { echo "[usage] 缺 APK 路径（--help）" >&2; exit 2; }
  case "$APK" in /*) ;; *) APK="$PWD/$APK" ;; esac
  [ -f "$APK" ] || die_env "APK 不存在: $APK"
}
sandbox_paths() {
  APK_NAME="$(basename "$APK")"
  STEM="${APK_NAME%.apk}"
  RUN_DIR="$OUT_ROOT/$STEM"
  RAW="$RUN_DIR/raw"
  SB_APP_DATA="$RUN_DIR/appdata"
  SB_ART_CACHE="$RUN_DIR/art-cache"
  SB_HOME="$RUN_DIR/home"
  SB_TMP="$RUN_DIR/tmp"
  export RAW SB_APP_DATA SB_ART_CACHE SB_HOME SB_TMP
}
check_env() {
  command -v bwrap >/dev/null   || die_env "缺 bwrap（决策⑦ 的沙箱层）"
  command -v timeout >/dev/null || die_env "缺 timeout"
  command -v unzip >/dev/null   || die_env "缺 unzip"
  [ -x "$ATL_BIN" ] || die_env "ATL 二进制不可执行: $ATL_BIN（先 atl/runtime/scripts/atl-p0-build.sh --step 4）"
  [ -d "$ATL_ART_OUT/lib64" ] || die_env "art 产物目录不存在: $ATL_ART_OUT"
}

do_dry_run() {
  resolve_apk
  sandbox_paths
  check_env
  log "环境自检 OK：ATL=$ATL_BIN bwrap=$(bwrap --version) profile=$PROFILE"
  log "沙箱可写区（per-apk）：appdata=$SB_APP_DATA art-cache=$SB_ART_CACHE home=$SB_HOME tmp=$SB_TMP"
  log "网络隔离：$([ "$NET_ISOLATE" = 1 ] && echo 'unshare-net（断网）' || echo '关（沿用宿主网络）')"
  local os_line; os_line="$(opensles_resolve)" || exit 2
  log "OpenSLES shim：$(printf '%s' "$os_line" | sed 's/^0$/关/; s/^1 /挂（LD_PRELOAD） /')"
  log "bwrap argv："
  bwrap_run_argv | print_argv
  log "外层将执行：env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY=<profile> vscreen exec $PROFILE -- \\"
  log "              env -u WAYLAND_DISPLAY DISPLAY=<profile> $0 --__inner $APK"
  log "（--dry-run 不起 vscreen、不跑 APK、不写任何目录）"
  exit 0
}

# ---- 真跑 ----
do_run() {
  resolve_apk
  sandbox_paths
  check_env
  command -v vscreen >/dev/null || die_env "找不到 vscreen（没有它就无法在不碰 :0 的前提下判出窗）"
  [ -x "$RUNNER" ] || die_env "缺窗口采样器 $RUNNER（只读复用，不要改）"

  mkdir -p "$RAW" "$SB_APP_DATA" "$SB_ART_CACHE" "$SB_HOME" "$SB_TMP" || die_env "无法创建输出目录 $RUN_DIR"
  # 每次清空可写区 ⇒ 读数可复现（要留现场就自己先 cp 走）
  rm -rf "${SB_APP_DATA:?}"/* "${SB_ART_CACHE:?}"/* "${SB_HOME:?}"/* "${SB_TMP:?}"/* 2>/dev/null || true
  bwrap_run_argv > "$RUN_DIR/bwrap-argv.txt"

  # headless 屏必须活着（否则没有 WM ⇒ 出窗判据无从谈起）
  local pidfile="/tmp/vscreen/$PROFILE/sway.pid" spid=""
  if [ -s "$pidfile" ] && kill -0 "$(cat "$pidfile" 2>/dev/null || echo 0)" 2>/dev/null; then
    spid="$(cat "$pidfile")"
  else
    log "vscreen profile $PROFILE 未起，先 start"
    vscreen start "$PROFILE" > "$RUN_DIR/vscreen-start.log" 2>&1 || die_env "vscreen start $PROFILE 失败（见 $RUN_DIR/vscreen-start.log）"
    spid="$(cat "$pidfile" 2>/dev/null || true)"
  fi
  [ -n "$spid" ] || die_env "找不到 $pidfile ⇒ 无法在 headless 屏上判窗口"
  local swayipc; swayipc="$(vs_swaysock "$spid")"
  [ -n "$swayipc" ] && [ -S "$swayipc" ] || die_env "找不到 profile $PROFILE 的 sway ipc socket ⇒ 出窗判据无从谈起"
  local vsdisp; vsdisp="$(vs_display)"
  [ -n "$vsdisp" ] || die_env "读不到 profile $PROFILE 的 display ⇒ 无头屏不可用"

  export ATL_HOST_DISPLAY="${ATL_HOST_DISPLAY:-${DISPLAY:-:0}}"
  export VSCREEN_PROFILE="$PROFILE"
  export SWAYSOCK="$swayipc"
  export TIMEOUT
  local watch="$RAW/sway-watch.jsonl"
  : > "$watch"
  log "跑 $APK_NAME（sandbox=bwrap profile=$PROFILE timeout=${TIMEOUT}s 宿主 DISPLAY=${ATL_HOST_DISPLAY} 已剥离）→ $RUN_DIR"
  local os_state; os_state="$(opensles_resolve)" || die_env "OpenSLES shim 解析失败"
  log "OpenSLES shim：$(printf '%s' "$os_state" | sed 's/^0$/关（对照档）/; s/^1 /挂（LD_PRELOAD） /')"

  # 采样器与 ATL 并行（GTK 建窗异步，跑完再抓树必然是空树）：只读复用 atl-run.sh 的 --__swaywatch
  env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY="$vsdisp" \
    vscreen exec "$PROFILE" -- env -u WAYLAND_DISPLAY DISPLAY="$vsdisp" \
    "$RUNNER" --__swaywatch --__swaywatch-out "$watch" -t "$TIMEOUT" > "$RAW/sway-watch.err" 2>&1 &
  local wpid=$!
  # 透传参数必须重新包成 --atl-arg 对：内层是本脚本自己，会把裸参数当未知选项拒掉
  local -a fwd_args=()
  local _a
  for _a in ${ATL_EXTRA_ARGS[@]+"${ATL_EXTRA_ARGS[@]}"}; do fwd_args+=(--atl-arg "$_a"); done
  env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY="$vsdisp" \
    vscreen exec "$PROFILE" -- env -u WAYLAND_DISPLAY DISPLAY="$vsdisp" \
    "$0" --__inner "$APK" ${fwd_args[@]+"${fwd_args[@]}"} > "$RAW/inner.log" 2>&1
  local run_rc=$?
  local wait_end=$(( $(date +%s) + 25 ))
  while [ "$(date +%s)" -lt "$wait_end" ] && ! LC_ALL=C grep -q '^WATCH_DONE$' "$watch" 2>/dev/null; do sleep 1; done
  wait "$wpid" 2>/dev/null || true
  log "内层 rc=$run_rc（REFUSE ⇒ 2）"

  if [ "$run_rc" = 2 ] && LC_ALL=C grep -q '^REFUSE' "$RAW/inner.log" 2>/dev/null; then
    sed 's/^/  /' "$RAW/inner.log" >&2
    die_env "显示隔离断言失败 ⇒ 未跑 APK（这道闸就是要拦住 :0 泄漏）"
  fi

  # 出窗判据：采样期间任何一帧出现实窗（带 app_id 或非 swaybg 名字）即命中
  local window_hit=0 window_hits=""
  if [ -s "$watch" ]; then
    window_hits="$(python3 - "$watch" <<'PY'
import json, sys
seen = set()
for line in open(sys.argv[1], encoding='utf-8', errors='replace'):
    line = line.strip()
    if not line or line == 'WATCH_DONE':
        continue
    try:
        rec = json.loads(line)
    except Exception:
        continue
    if not isinstance(rec, dict):
        continue
    for _typ, aid, nm, pid in rec.get('win', []):
        a, n = (aid or ''), (nm or '')
        if a == '' and (n == '' or n == 'swaybg'):
            continue
        seen.add((a, n, str(pid)))
print(';'.join(f'{a}|{n}|{p}' for a, n, p in sorted(seen)))
PY
)"
    [ -n "$window_hits" ] && window_hit=1
  fi

  local atl_rc attr stage attribution counters
  # 不锚行首：ART 的日志常以 NUL/无换行收尾，atl_rc 可能黏在最后一行尾部
  atl_rc="$(LC_ALL=C grep -aoE 'atl_rc=[0-9]+' "$RAW/atl.log" 2>/dev/null | tail -1 | cut -d= -f2)"
  [ -n "$atl_rc" ] || atl_rc="inner_rc=$run_rc/no-atl-rc"
  attr="$(ATL_WINDOW_HIT="$window_hit" attribute "$RAW/atl.log")"
  stage="$(printf '%s' "$attr" | cut -f1)"
  attribution="$(printf '%s' "$attr" | cut -f2)"
  counters="$(printf '%s' "$attr" | cut -f3)"

  printf 'apk\tstage\tattribution\tcounters\tatl_rc\tinner_rc\twindow_hit\tsandbox\n' > "$RUN_DIR/stages.tsv"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\tbwrap\n' "$APK_NAME" "$stage" "$attribution" \
    "$counters" "$atl_rc" "$run_rc" "$window_hit" >> "$RUN_DIR/stages.tsv"
  {
    echo "apk=$APK_NAME"
    echo "stage=$stage"
    echo "attribution=$attribution"
    echo "counters=$counters"
    echo "atl_rc=$atl_rc inner_rc=$run_rc window_hit=$window_hit"
    echo "window_hits=${window_hits:-none}"
    echo "sandbox=bwrap(ro: /usr /etc $ATL_PREFIX $ATL_ART_OUT; rw: $SB_APP_DATA $SB_ART_CACHE $SB_HOME $SB_TMP)"
    echo "opensles=$(case "$os_state" in 0) echo off ;; *) echo "shim:${os_state#1 }" ;; esac)"
    echo "net_isolate=$NET_ISOLATE"
    echo "atl_args=$( [ ${#ATL_EXTRA_ARGS[@]} -eq 0 ] && echo none || printf '%s' "${ATL_EXTRA_ARGS[*]}" )"
    echo "profile=$PROFILE host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=${ATL_HOST_DISPLAY}) GDK_BACKEND=x11"
    echo "raw=$RAW"
  } > "$RUN_DIR/verdict.txt"
  cat "$RUN_DIR/verdict.txt"
  [ "$attribution" = ran_ok ] && exit 0
  exit 1
}

# ---- 自检（离线、非 GUI、≤60 s） ----
ST_PASS=0; ST_FAIL=0
st_ok()   { ST_PASS=$((ST_PASS+1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

# 沙箱探针：在最小 bwrap 根里跑一条命令（离线、不建窗）
probe_bwrap() { # probe_bwrap <shell 命令> [追加的 bwrap 挂载参数...]
  local cmd="$1"; shift
  local -a argv=()
  while IFS= read -r a; do argv+=("$a"); done < <(bwrap_base_argv)
  bwrap "${argv[@]}" "$@" -- /bin/sh -c "$cmd"
}

do_self_test() {
  echo "== $SELF --self-test（离线；不启 vscreen、不建 GUI 窗）"
  local tmp; tmp="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT
  # 2026-12-15（r104）：自检要离线可跑 —— 历史默认前缀不在盘上时造一个最小可执行假前缀
  # （仅满足 --dry-run 的 [ -x "$ATL_BIN" ] 与 S4 的 ro-bind 只读断言；不碰真实前缀/APK）。
  if [ ! -x "$ATL_BIN" ]; then
    mkdir -p "$tmp/fake-prefix/bin"
    printf '#!/bin/sh\nexit 0\n' > "$tmp/fake-prefix/bin/android-translation-layer"
    chmod +x "$tmp/fake-prefix/bin/android-translation-layer"
    export ATL_PREFIX="$tmp/fake-prefix"
    ATL_BIN="$ATL_PREFIX/bin/android-translation-layer"
    log "self-test: 默认前缀不可用，改用临时假前缀（仅 dry-run）"
  fi
  local demo="$ATL_TEST_APKS/demo_app.apk"

  # S1 接口自证
  if bash "$0" --help > "$tmp/help.txt" 2>&1 && grep -q -- '--run' "$tmp/help.txt" \
     && grep -q -- '--dry-run' "$tmp/help.txt" && grep -q -- '--self-test' "$tmp/help.txt"; then
    st_ok "S1 --help 列出 --run/--dry-run/--self-test"
  else
    st_fail "S1 --help 契约不全"
  fi

  # S2 --list 能读到物料（unzip 路径真跑）；先落盘再判，避免 pipefail 把 grep 的早退算成 SIGPIPE
  if bash "$0" --list > "$tmp/list.txt" 2>&1 && grep -q 'demo_app.apk' "$tmp/list.txt"; then
    st_ok "S2 --list 命中 demo_app.apk"
  else
    st_fail "S2 --list 未列出 demo_app.apk"
  fi

  # S3 --dry-run 的 argv：前缀只读绑定、可写区按 per-apk 落点、不启 vscreen
  local argv="$tmp/argv.txt"
  if [ -f "$demo" ] && bash "$0" --dry-run "$demo" > "$argv" 2>&1; then
    if grep -qF -- "--ro-bind $ATL_PREFIX $ATL_PREFIX" "$argv" \
       && ! grep -qF -- "--bind $ATL_PREFIX $ATL_PREFIX" "$argv" \
       && grep -qF -- "--dev-bind /dev /dev" "$argv" \
       && grep -qF -- "--proc /proc" "$argv" \
       && grep -qF -- "atl-p2-20261205" "$argv" \
       && ! grep -qF -- "--unshare-net" "$argv"; then
      st_ok "S3 --dry-run argv：前缀 ro-bind、无 rw 前缀、dev-bind /dev、proc、per-apk appdata、默认不断网"
    else
      st_fail "S3 --dry-run argv 契约不全（见 $argv）"
    fi
  else
    st_fail "S3 --dry-run 非零退出（见 $argv）"
  fi

  # S4 NEG：沙箱内写只读前缀必须失败（判据会红，不是摆设）
  local roout
  if command -v bwrap >/dev/null; then
    roout="$(probe_bwrap "touch '$ATL_PREFIX/__atl_sandbox_probe' 2>&1; echo rc=\$?" \
      --ro-bind "$ATL_PREFIX" "$ATL_PREFIX" 2>&1)"
    if printf '%s' "$roout" | grep -q 'rc=[1-9]' && [ ! -e "$ATL_PREFIX/__atl_sandbox_probe" ]; then
      st_ok "S4 NEG: 沙箱内写只读前缀被拒（$(printf '%s' "$roout" | tr '\n' ' ')）"
    else
      st_fail "S4 NEG 失效：只读前缀竟可写 ⇒ $roout"
    fi
  else
    st_fail "S4 缺 bwrap，无法验证只读前缀"
  fi

  # S5 正断言：per-apk 可写区在沙箱内确实可写（否则就是「什么都没跑」的假绿）
  local wrout
  mkdir -p "$tmp/writable"
  if command -v bwrap >/dev/null; then
    wrout="$(probe_bwrap "echo hi > '$tmp/writable/probe' 2>&1; echo rc=\$?" \
      --bind "$tmp/writable" "$tmp/writable" 2>&1)"
    if printf '%s' "$wrout" | grep -q 'rc=0' && [ -s "$tmp/writable/probe" ]; then
      st_ok "S5 沙箱内 per-apk 可写区可写"
    else
      st_fail "S5 可写区写不进：$wrout"
    fi
  else
    st_fail "S5 缺 bwrap，无法验证可写区"
  fi

  # S6 NEG：内层见到 WAYLAND_DISPLAY ⇒ REFUSE + rc=2（显示隔离闸必须会红）
  local o6 rc6
  o6="$(env WAYLAND_DISPLAY=wayland-0 DISPLAY=:3 bash "$0" --__inner "$demo" 2>&1)"; rc6=$?
  if [ "$rc6" = 2 ] && printf '%s' "$o6" | grep -q '^REFUSE'; then
    st_ok "S6 NEG: WAYLAND_DISPLAY 非空 ⇒ REFUSE rc=2（$(printf '%s' "$o6" | head -1)）"
  else
    st_fail "S6 NEG 失效：WAYLAND_DISPLAY 非空时 rc=$rc6 且无 REFUSE"
  fi

  # S7 NEG：内层见到宿主 DISPLAY ⇒ REFUSE + rc=2
  local o7 rc7
  o7="$(env -u WAYLAND_DISPLAY DISPLAY=:0 ATL_HOST_DISPLAY=:0 bash "$0" --__inner "$demo" 2>&1)"; rc7=$?
  if [ "$rc7" = 2 ] && printf '%s' "$o7" | grep -q '^REFUSE'; then
    st_ok "S7 NEG: DISPLAY=:0（宿主桌面）⇒ REFUSE rc=2（$(printf '%s' "$o7" | head -1)）"
  else
    st_fail "S7 NEG 失效：DISPLAY=:0 时 rc=$rc7 且无 REFUSE"
  fi

  # S8 正断言：--opensles 时 bwrap argv 真的把 shim 只读挂进来并设 LD_PRELOAD（不是「--help 里写了」的假绿）
  local a8="$tmp/argv-opensles.txt"
  if [ -f "$OPENSLES_SHIM" ] && [ -f "$demo" ] \
     && bash "$0" --dry-run "$demo" --opensles > "$a8" 2>&1; then
    if grep -qF -- "--ro-bind $OPENSLES_SHIM $OPENSLES_SHIM" "$a8" \
       && grep -qF -- "--setenv LD_PRELOAD $OPENSLES_SHIM" "$a8" \
       && ! grep -qF -- "--bind $OPENSLES_SHIM $OPENSLES_SHIM" "$a8"; then
      st_ok "S8 --opensles：shim ro-bind + LD_PRELOAD 进 argv（$(basename "$OPENSLES_SHIM")）"
    else
      st_fail "S8 --opensles argv 契约不全（见 $a8）"
    fi
  else
    st_fail "S8 --dry-run --opensles 非零退出或 shim/APK 不在（见 $a8）"
  fi

  # S9 NEG：--no-opensles 时 argv 里不得出现 LD_PRELOAD（否则「关」是假的）
  local a9="$tmp/argv-no-opensles.txt"
  if [ -f "$demo" ] && bash "$0" --dry-run "$demo" --no-opensles > "$a9" 2>&1; then
    if ! grep -qF -- "--setenv LD_PRELOAD" "$a9"; then
      st_ok "S9 NEG: --no-opensles 的 argv 无 LD_PRELOAD"
    else
      st_fail "S9 NEG 失效：--no-opensles 竟然还带 LD_PRELOAD"
    fi
  else
    st_fail "S9 --dry-run --no-opensles 非零退出（见 $a9）"
  fi

  # S10 传播断言：开关必须能从环境继承到 --__inner 那层（内层不带外层选项，全靠 env）
  #     2026-12-05 实测过的真 bug：不 export ⇒ 内层按 auto 跑，外层 --no-opensles 的 argv 成了假账。
  local a10="$tmp/argv-env-off.txt"
  if [ -f "$demo" ] && OPENSLES_MODE=off bash "$0" --dry-run "$demo" > "$a10" 2>&1 \
     && ! grep -qF -- "--setenv LD_PRELOAD" "$a10"; then
    st_ok "S10 OPENSLES_MODE=off 经环境传播到 argv（无 LD_PRELOAD）"
  else
    st_fail "S10 环境传播失效：OPENSLES_MODE=off 仍挂 shim（见 $a10）"
  fi

  # S11/S12（2026-12-06 新增）：auto 档必须按「前缀有没有真库」分叉 —— 真库在就不许 preload
  #     （否则 shim 盖住真库，T107 的「装库即解」在沙箱里被假绿掩盖）；真库缺席才退回 shim。
  local a11="$tmp/argv-auto-reallib.txt" fakelib="$tmp/fake-prefix/lib/x86_64-linux-gnu/libOpenSLES.so.1"
  mkdir -p "$(dirname "$fakelib")" && : > "$fakelib"
  if [ -f "$demo" ] && OPENSLES_MODE=auto ATL_OPENSLES_REAL_LIB="$fakelib" bash "$0" --dry-run "$demo" > "$a11" 2>&1 \
     && ! grep -qF -- "--setenv LD_PRELOAD" "$a11"; then
    st_ok "S11 auto：前缀有 libOpenSLES.so.1 ⇒ 不 preload shim（让真库走 cfg.d 映射）"
  else
    st_fail "S11 失效：前缀装了真库，auto 档仍 preload shim（见 $a11）"
  fi
  local a12="$tmp/argv-auto-shimonly.txt"
  if [ -f "$demo" ] && [ -f "$OPENSLES_SHIM" ] \
     && OPENSLES_MODE=auto ATL_OPENSLES_REAL_LIB="$tmp/absent/libOpenSLES.so.1" bash "$0" --dry-run "$demo" > "$a12" 2>&1 \
     && grep -qF -- "--setenv LD_PRELOAD $OPENSLES_SHIM" "$a12"; then
    st_ok "S12 auto NEG 控制：真库缺席 + shim 在 ⇒ 退回 preload shim"
  else
    st_fail "S12 失效：真库缺席时 auto 档没有退回 shim（见 $a12）"
  fi

  # S13–S15（2026-12-08 第五十轮）：GL 归因正则的 NEG/POS 自检（离线，直接仿 attribute() 的计数口径）。
  # NEG ≥2：① `eglGetError: 12288`（EGL_SUCCESS，glGetError 的前缀超串）不算 gl；
  #         ② GSK 自打的 `gdk_gl_context_make_current() failed`（带 Gdk-WARNING 前缀）不算 gl；
  # POS ≥1：真失败（GLESv2/eglMakeCurrent failed 等）仍算 gl。
  local gl_pat='EGL_BAD_|eglCreate[A-Za-z]* failed|eglMakeCurrent failed|eglSwapBuffers failed|mSurfaceIsBad: true|GLESv[23]|GLUtils|(^|[^A-Za-z_])glGetError'
  local f13="$tmp/gl-neg-egl.txt" f14="$tmp/gl-neg-gsk.txt" f15="$tmp/gl-pos.txt"
  printf 'EGL::: eglGetError: 12288\n' > "$f13"
  printf '(android-translation-layer:999): Gdk-WARNING **: 12:00:00.000: gdk_gl_context_make_current() failed\n' > "$f14"
  printf 'GLESv2: eglMakeCurrent failed (EGL_BAD_ALLOC)\n' > "$f15"
  local n13 n14 n15
  n13="$(LC_ALL=C grep -aciE "$gl_pat" "$f13" 2>/dev/null)"; n13=$((n13+0))
  n14="$(LC_ALL=C grep -avE 'Gdk-WARNING.*gdk_gl_context_make_current' "$f14" 2>/dev/null | LC_ALL=C grep -aciE "$gl_pat" 2>/dev/null)"; n14=$((n14+0))
  n15="$(LC_ALL=C grep -aciE "$gl_pat" "$f15" 2>/dev/null)"; n15=$((n15+0))
  if [ "$n13" = 0 ]; then st_ok "S13 NEG: eglGetError: 12288 不计 gl（gl=0）"; else st_fail "S13 失效：eglGetError: 12288 被计 gl（gl=$n13）"; fi
  if [ "$n14" = 0 ]; then st_ok "S14 NEG: GSK 自打 gdk_gl_context 行不计 gl（gl=0）"; else st_fail "S14 失效：GSK 自打行被计 gl（gl=$n14）"; fi
  if [ "$n15" -gt 0 ]; then st_ok "S15 POS: 真失败（eglMakeCurrent failed）仍计 gl（gl=$n15）"; else st_fail "S15 失效：真失败没被计 gl"; fi

  # S18/S19（2026-12-28 第 137 轮）：ATL 自己的 GLES1 回退提示行不算 gl；真 eglCreateContext 失败仍算。
  # NEG：`HACK: eglCreateContext failed for GLES1; …`（行首 HACK，历史前缀不打印 ⇒ r137 重基线首现）
  # POS（控制）：去掉 HACK 前缀的真失败行（`eglCreateContext failed`）仍必须计 gl（防过滤面过宽）。
  local f18="$tmp/gl-neg-gles1-hack.txt" f19="$tmp/gl-pos-eglcreate.txt"
  printf 'HACK: eglCreateContext failed for GLES1; Creating desktop GL compatibility context instead, which should be mostly compatible. If possible switch to a GLES1 supporting driver. (eg. Mesa build with '\''-D gles1=enabled'\'')\n' > "$f18"
  printf 'eglCreateContext failed for GLES1 (EGL_BAD_CONFIG)\n' > "$f19"
  local n18 n19
  n18="$(LC_ALL=C grep -avE '^HACK: eglCreateContext failed for GLES1' "$f18" 2>/dev/null | LC_ALL=C grep -aciE "$gl_pat" 2>/dev/null)"; n18=$((n18+0))
  n19="$(LC_ALL=C grep -avE '^HACK: eglCreateContext failed for GLES1' "$f19" 2>/dev/null | LC_ALL=C grep -aciE "$gl_pat" 2>/dev/null)"; n19=$((n19+0))
  if [ "$n18" = 0 ]; then st_ok "S18 NEG: ATL 良性 HACK eglCreateContext failed for GLES1 行不计 gl（gl=0）"; else st_fail "S18 失效：ATL 良性 GLES1 回退行被计 gl（gl=$n18）"; fi
  if [ "$n19" -gt 0 ]; then st_ok "S19 POS: 真 eglCreateContext failed（无 HACK 前缀）仍计 gl（gl=$n19）"; else st_fail "S19 失效：真 eglCreateContext 失败没被计 gl"; fi

  # S16/S17（2026-12-15 第 104 轮）：沙箱内 TMPDIR 必须固定到 /tmp（= SB_TMP），不得继承宿主
  # TMPDIR（宿主 TMPDIR 可能指向未 bound 的目录 ⇒ GdkPixbuf 解码失败 ⇒ multitouch 掉到
  # 4-framework/system_service；A/B 见 atl/runtime/reports/atl-func-r104-20261215.md）。
  local a16="$tmp/argv-tmpdir.txt" a17="$tmp/argv-tmpdir-host.txt"
  if [ -f "$demo" ] && bash "$0" --dry-run "$demo" > "$a16" 2>&1 \
     && grep -qF -- "--setenv TMPDIR /tmp" "$a16" \
     && ! grep -qF -- "--setenv TMPDIR $HOME" "$a16"; then
    st_ok "S16 dry-run argv：沙箱内 --setenv TMPDIR /tmp（不继承宿主 TMPDIR）"
  else
    st_fail "S16 argv 缺 --setenv TMPDIR /tmp（见 $a16）"
  fi
  if [ -f "$demo" ] && TMPDIR="$tmp/does-not-exist" bash "$0" --dry-run "$demo" > "$a17" 2>&1 \
     && grep -qF -- "--setenv TMPDIR /tmp" "$a17" \
     && ! grep -qF -- "--setenv TMPDIR $tmp/does-not-exist" "$a17"; then
    st_ok "S17 NEG: 宿主 TMPDIR 指向不存在目录时 argv 仍固定 TMPDIR=/tmp"
  else
    st_fail "S17 NEG 失效：宿主 TMPDIR 泄漏进沙箱 argv（见 $a17）"
  fi

  echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="
  [ "$ST_FAIL" = 0 ]
}

# ---------- 参数解析 ----------
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) MODE=help; shift ;;
    --list) MODE=list; shift ;;
    --dry-run) MODE=dry; shift ;;
    --run) MODE=run; shift ;;
    --self-test) MODE=selftest; shift ;;
    --__inner) MODE=inner; shift ;;
    --net) NET_ISOLATE=1; shift ;;
    --opensles) OPENSLES_MODE=on; shift ;;
    --no-opensles) OPENSLES_MODE=off; shift ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    --atl-arg) ATL_EXTRA_ARGS+=("${2:?--atl-arg 需要值}"); shift 2 ;;
    -*) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
    *) [ -z "$APK" ] || { echo "[usage] 只接受一枚 APK" >&2; exit 2; }; APK="$1"; shift ;;
  esac
done

# 相对路径要在这里就地绝对化（2026-12-06 实测缺陷）：OUT_ROOT / APK 都会被塞进 bwrap 的
# --bind 参数与 APP_DATA 路径；给相对路径时内层（工作目录可能不同）会在
# "can't create app data dir …" 上失败，而报错文本完全看不出是相对路径的锅。
case "$OUT_ROOT" in /*) ;; *) OUT_ROOT="$PWD/$OUT_ROOT" ;; esac
if [ -n "${APK:-}" ]; then
	case "$APK" in /*) ;; *) APK="$PWD/$APK" ;; esac
fi

# 内层需要的库路径（见 atl/archive/20261219-reports-old/t105-atl-p0-20261204.md §6.1）。
# 第四段 java/dex/…/natives 是必需的：ATL 二进制的 RUNPATH 硬编码了构建时的前缀
# （atl/reports/atl-native-wrap-20261205.md §6），换前缀（如 atl-wrap-20261205）时 RUNPATH 指向不存在的路径，
# 只能靠 LD_LIBRARY_PATH 把 libtranslation_layer_main.so 找回来。
ATL_LIBDIR="$ATL_PREFIX/lib/x86_64-linux-gnu"
ATL_LD="$ATL_LIBDIR/art:$ATL_LIBDIR:$ATL_LIBDIR/java/dex/android_translation_layer/natives:$ATL_ART_OUT/lib64:$ATL_ART_OUT/lib:$ATL_PREFIX/lib"
# vscreen 的 runtime 目录（wayland-1 在它下面）⇒ 沙箱里也挂回去：dry-run 打印的 argv 与内层实际 exec 的必须同一串
export VSCREEN_RUN_DIR="${VSCREEN_RUN_DIR:-/tmp/vscreen/$PROFILE/run}"
export ATL_LD ATL_ART_OUT ATL_BIN TIMEOUT NET_ISOLATE OPENSLES_MODE OPENSLES_SHIM

case "${MODE:-}" in
  help) usage; exit 0 ;;
  list) do_list; exit 0 ;;
  selftest) do_self_test; exit $? ;;
  dry) do_dry_run ;;
  run) do_run ;;
  inner) inner_main "$APK" ;;
  "") echo "[usage] 缺模式：--help / --list / --dry-run <apk> / --run <apk> / --self-test" >&2; exit 2 ;;
esac
