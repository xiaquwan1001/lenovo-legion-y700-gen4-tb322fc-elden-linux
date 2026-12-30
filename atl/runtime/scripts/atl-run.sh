#!/usr/bin/env bash
# atl-run.sh — T105 P1：单个 APK 在 ATL 上的「到哪一阶段」夹具（2026-12-04，lane C）
#
# 它做三件事：
#   1) 环境自检（ATL 前缀 / art 产物 / vscreen profile / unzip），不可用 ⇒ 退出码 2
#   2) 在 **headless 合成器**（vscreen profile，默认 lob-remake）里跑一枚 APK，
#      原始输出全部落 device/out/atl-p1-<date>/<apk>/，同时抓 sway 窗口树（出窗判据）
#   3) 按六类归因给出「到哪一阶段」的结构化判据（stages.tsv + verdict.txt + first-errors.txt）
#
# 退出码三态：
#   0 = 跑起来了（Activity 生命周期跑到 onResume/onWindowFocusChanged）
#   1 = 归因到某个失败阶段（六类之一，见下面归因表）
#   2 = 环境不可用（缺二进制 / vscreen 起不来 / 显示隔离断言失败 / APK 不存在）—— 不产出归因结论
#
# ★ 显示隔离（2026-12-04 事故后写死；背景见 atl/archive/20261219-reports-old/t105-atl-p1-20261204.md「隔离事故与纠正」）：
#   ATL 是 GTK4 程序，只要环境里留着 WAYLAND_DISPLAY（或指向 :0 的 DISPLAY），
#   它就把窗口弹到**用户真实桌面**并抢焦点。所以：
#     · 运行一律走 `vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY <本脚本> --__inner …`
#       （vscreen 的 exec 自己会剥掉这两个变量、再 export 它自己那块屏的 DISPLAY，例如 :3）
#     · 内层在启动 ATL 之前再断言一次：
#         - WAYLAND_DISPLAY 必须为空（否则 GTK 直连用户 wayland 会话）；
#         - DISPLAY 不得等于宿主桌面（ATL_HOST_DISPLAY，默认取外层调用方的 DISPLAY，兜底 :0）。
#       断言不过 ⇒ 打 REFUSE 并 exit 2，一个窗口都不会建。
#
# 用法：
#   atl/runtime/scripts/atl-run.sh [选项] <apk 路径>
# 选项：
#   -h, --help                本帮助
#   -a, --activity <类名>      传给 ATL 的 -l（形如 com/foo/BarActivity；不给就用 APK 自带 main activity）
#   -W, --no-window            不出窗档：断言「不得有任何可见窗」（ATL_DISABLE_WINDOW_DECORATIONS=0 无关，
#                              这里靠不启合成器 + 断言 sway 树无窗来判），用于纯启动阶段取证
#   -o, --out <目录>           输出根目录（默认 device/out/atl-p1-<UTC 日期>）
#   -p, --profile <profile>    vscreen profile（默认 lob-remake = headless sway）
#   -t, --timeout <秒>         单次 ATL 运行上限（默认 60）
#       --list                 列出 APK 物料与 ABI/原生库档位（不跑任何 APK）
#       --dry-run              只做环境自检 + 打印将执行的命令，不跑 APK
#       --keep-data            复用 app 数据目录（默认每次清空，保证可复现）
#       --env-out <文件>       把本次运行用的环境变量写进该文件（调试用）
#       --self-test            脚本自身契约的对照自检（沙箱 hermetic、零窗口、零设备写）：
#                              4 条阴性对照（APK 不存在⇒rc=2 / WAYLAND_DISPLAY 非空⇒REFUSE rc=2 /
#                              DISPLAY=宿主桌面⇒REFUSE rc=2 / 未知选项⇒rc≠0）+ 1 条阳性
#                              （好参数 --dry-run⇒rc=0，证明不是恒红）；末行一行 PASS/FAIL 汇总。
#                              rc 三态：0=全部对照符合契约 / 1=有对照不符 / 2=自检自己起不来
#   --__inner                 （内部用）vscreen exec 里重新进入本脚本、真正跑 ATL 的那一层
#
# 六类归因（stages.tsv 的 attribution 列）：
#   java_class      缺 Java 类/方法/字段（ClassNotFoundException / NoClassDefFoundError / NoSuchMethodError）
#   native_symbol   缺原生符号 / 原生库装载失败（bionic_linker ERROR、Unable to load native library、
#                   undefined symbol、"symbol may need to be wrapped"）
#   gl              GLES/EGL 面（EGL_BAD_*、eglCreate* failed、GLESv2/3、glGetError）
#   vulkan          Vulkan/WSI 面（vkCreate*、VK_ERROR_*、libvulkan.so、swapchain）
#   webview         WebView 面（android.webkit.WebView、WebViewFactory、ChromiumWebViewDelegate）
#   system_service  系统服务/框架实现缺口（Pending exception + JNI DETECTED ERROR、system_server、
#                   NotificationManager/AccountManager/TelephonyManager、/sys/bus/iio、PackageParser 拒绝）
#   另有两个收尾值：ran_ok（跑起来**且**无头屏上真出窗，退出码 0）/
#   ran_nowindow（生命周期跑到了但没抓到窗，退出码 1）；unclear（异常退出且六类都没命中，留原始日志人读）。
#   ★ 噪声不算归因（2026-12-04 实测）：bionic_linker 的「is not a prelinked library」与
#     「symbol may need to be wrapped: pthread_*」是 bionic_translation 的良性告警 ——
#     出窗跑起来的 APK 里也一样成堆出现，所以只数硬失败（failed to link lib / Unable to load
#     native library / undefined symbol / dlopen failed）。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"

ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-20261204}"
ATL_ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
ATL_BIN="$ATL_PREFIX/bin/android-translation-layer"

PROFILE=lob-remake
OUT_ROOT="$REPO_ROOT/device/out/atl-p1-$UTC_DATE"
ACTIVITY=""
NO_WINDOW=0
TIMEOUT=60
KEEP_DATA=0
DRY_RUN=0
DO_LIST=0
DO_INNER=0
INNER_PASSTHRU=""
DO_SWAY_WATCH=0
DO_SELF_TEST=0
WATCH_OUT=""
WINDOW_HITS_FILE=""
ENV_OUT=""
APK=""

die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
log() { echo "[$SELF] $*"; }
# vscreen 是 zsh 脚本；exec 内部会 `unset WAYLAND_DISPLAY XDG_SESSION_TYPE` 然后
# **重新** export 自己那块屏的 DISPLAY。但 export 只进 exec 自己的 subshell，
# 所以调用方必须自己拿 display（读 profile 的 display 文件）并显式传给内层，
# 否则内层拿到的是「两个都没」⇒ GTK: Failed to open display。
vs_display() {
  local d="$(cat "/tmp/vscreen/$1/display" 2>/dev/null || true)"
  [ -n "$d" ] || d="$(vscreen status "$1" 2>/dev/null | sed -n 's/.*DISPLAY=\(:[0-9]*\).*/\1/p' | head -1)"
  printf '%s' "$d"
}
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# ATL 的库路径（三段缺一不可：art 自己的 lib64 缺 ⇒ libnativehelper.so 找不到，
# 见 atl/archive/20261219-reports-old/t105-atl-p0-20261204.md §6.1）；dex2oat 必须在 PATH，否则 ATL 只 WARN 后退回解释器。
ATL_LIBDIR="$ATL_PREFIX/lib/x86_64-linux-gnu"
ATL_LD="$ATL_LIBDIR/art:$ATL_LIBDIR:$ATL_ART_OUT/lib64:$ATL_ART_OUT/lib:$ATL_PREFIX/lib"

# 归因计数器：grep -c 在异常路径下可能返回空，一律先归一成整数再比较
cnt() { local n; n="$(LC_ALL=C grep -aciE "$1" "$2" 2>/dev/null)"; echo "$((n + 0))"; }

# 输出："<stage>\t<attribution>\t<计数器>"
attribute() {
  local log="$1"
  local nj nn ng nv nw ns nl nx
  nj="$(cnt 'ClassNotFoundException|NoClassDefFoundError|NoSuchMethodError|NoSuchFieldError|AbstractMethodError' "$log")"
  # 「symbol may need to be wrapped」与「is not a prelinked library」是 bionic_translation 的
  # **良性噪声**（库照常装载、App 照常跑：demo/gles3jni/sdl2 都有，且都出窗），
  # 只有硬失败才计入 native_symbol 归因，否则任何带原生库的 APK 都会被误判成缺符号。
  nn="$(cnt 'failed to link lib|Unable to load native library|undefined symbol:|cannot locate symbol|dlopen failed' "$log")"
  nw="$(cnt 'android\.webkit\.WebView|WebViewFactory|ChromiumWebViewDelegate|WebViewLoader' "$log")"
  # GSK/GTK 自己会打 `vkQueuePresentKHR(): … (VK_SUBOPTIMAL_KHR)`：那是**良性**呈现提示
  # （窗口照常出、App 照常跑），2026-12-05 第十七轮实测：不清掉它会把 gles3jni/sdl2/tunnel
  # 一律误判成 vulkan 归因（`swapchain` 命中）。故 vulkan 计数在过滤后的行上做。
  # 2026-12-05 第二十一轮收口补：`(android-translation-layer:N): Gdk-WARNING **: Vulkan: Loader
  # Message: terminator_CreateDevice … vkCreateDevice … VK_ERROR_INITIALIZATION_FAILED` 也是 GSK
  # 打印的（宿主显存紧张时必现，App 照常出窗），按「谁打印的」整行剥掉（App 行从不带 Gdk-/Gtk- 前缀）。
  nv="$(grep -avE 'VK_SUBOPTIMAL_KHR|vkQueuePresentKHR|Gdk-WARNING|Gtk-WARNING' "$log" \
        | grep -acE 'vkCreate[A-Za-z]*|VK_ERROR_[A-Z_]+|libvulkan\.so|vkGetPhysicalDevice|swapchain' || true)"
  # GLThread 的 `waiting … mHaveEglContext: false mHaveEglSurface: false mWaitingForSurface: true` 是
  # **surface 到手之前的正常等待态**（gles3jni 在 surfaceCreated 之前连打 3~4 行，随后就 egl createSurface
  # → onSurfaceCreated → onSurfaceChanged(960,493) 并真渲染；2026-12-05 窗口像素抓取为证）。把它当失败
  # 会让「已经出图」的 APK 永远停在 3-native/gl（与 2026-12-05 修掉的 GSK `VK_SUBOPTIMAL_KHR` 误判同类）。
  # 真失败信号：EGL_BAD_* / eglCreate* failed / eglMakeCurrent failed / eglSwapBuffers failed（GLSurfaceView
  # 在 createSurface 或 swap 失败时打的那两条）/ mSurfaceIsBad: true（surface 被标坏）/ gdk_gl_context_make_current() failed。
  # 2026-12-08 第五十轮口径修（两条噪声，前后证据 = device/out/atl-gl-noise-r50-20261208/）：
  # ① `glGetError` 用 `(^|[^A-Za-z_])` 词边界而非 `\b`：`\b` 仍会命中 `eglGetError: 12288`（= EGL_SUCCESS，
  #    Moonlight 实测被误归 gl）；`e` 是词字符，\b 在 eglGetError 的 g 前不成立，但前缀子串匹配照样中，
  #    故必须用「前一字符非字母/下划线/行首」的显式边界。
  # ② `gdk_gl_context_make_current() failed` 只在**行首前缀带 `(android-translation-layer:N): Gdk-WARNING`**
  #    时才算 gl —— GSK 自己也会打这行（sdl2 实测 5 行全带该前缀，App 照常出窗跑通）；口径 =「谁打印的」：
  #    App 的 GL 失败行从不带 Gdk-/Gtk- 日志前缀，带前缀的按良性噪声不计。
  # ③ 2026-12-28 第 137 轮（与 atl-sandbox.sh 同步）：ATL 自己打的 GLES1 回退提示行
  #    `HACK: eglCreateContext failed for GLES1; …`（com_google_android_gles_jni_EGLImpl.c:72）是良性回退，
  #    命中 `eglCreate[A-Za-z]* failed` 会把 Moonlight 误归 `3-native/gl`（r137 重基线首现）。只认行首 HACK 原文。
  # GSK 自打的 gdk_gl_context_make_current 行 + ATL 良性回退行已按「谁打印」剥离（见上注），只在干净流上计数
  # （注意：cnt() 的第二参是文件名，过滤后的内容必须走管道，不能当参数传）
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

# ---------- sway 窗口采样器（在 vscreen exec 里后台跑，专治「GTK 异步建窗早于抓树」）----------
# 输出一行一个 JSON 数组：[[app_id, name, pid], ...]；末尾 WATCH_DONE。
# sway 窗口采样器：每行一个 JSON 对象 {"t":..,"con":[[app_id,name,pid],..]}
# 之所以要采样而不是「跑完再抓一次树」：ATL 的窗口是 GTK 异步 mapped、超时后随进程一起收尸，
# 跑完再抓必然是空树（2026-12-04 实测：demo_app 生命周期日志齐了、树里零 con）。
sway_watch_main() {
  local dur="$1" out="$2"
  : > "$out"
  local end=$(( $(date +%s) + dur ))
  # 用 swaymsg（与 vscreen/P0 判据同一工具）取树，python 只负责压成一行方便后处理
  while [ "$(date +%s)" -lt "$end" ]; do
    timeout -k 3 5 swaymsg -t get_tree 2>/dev/null \
      | python3 -c '
import json,sys
try:
    t=json.load(sys.stdin)
except Exception:
    print(json.dumps({"err":"parse"})); sys.exit()
win=[]
def w(n):
    # sway/Xwayland 的 X11 窗口落在 floating_nodes，类型字符串不固定（con/floating_con/view）→
    # 只要节点带 app_id/name/pid 且不是 root/output/workspace 就算实窗，不按 type 字面量判。
    if n.get("type") not in ("root", "output", "workspace", "dockarea"):
        if n.get("app_id") or (n.get("name") and n.get("name") != "swaybg") or n.get("pid"):
            win.append([n.get("type"), n.get("app_id"), n.get("name"), n.get("pid")])
    for k in ("nodes", "floating_nodes"):
        for c in n.get(k) or []:
            w(c)
w(t)
print(json.dumps({"win": win}, ensure_ascii=False))
' >> "$out" 2>/dev/null
    sleep 0.4
  done
  echo WATCH_DONE >> "$out"
}

# ---------- --self-test：脚本自身行为契约的对照（r96，2026-12-13）----------
# 立此原因：收工门有一条腿 = `bash atl/runtime/scripts/atl-run.sh --self-test`，而脚本原先没有这个选项
# （`[usage] 未知选项` ⇒ rc=2 ⇒ 门永远红）。这里把四条行为契约 + 一条「好参数能过」钉成对照：
#   ① APK 不存在 ⇒ rc=2（环境不可用，不得产出归因结论）
#   ② 内层继承 WAYLAND_DISPLAY ⇒ REFUSE rc=2（不碰用户真实 wayland 会话）
#   ③ 内层 DISPLAY = 宿主桌面 ⇒ REFUSE rc=2（不在 :0 上建可见窗）
#   ④ 未知选项 ⇒ rc≠0（打 usage，不静默吞）
#   ⑤ 阳性：好参数 --dry-run ⇒ rc=0（证明自检不是恒红；dry-run 不跑 APK、不建窗）
# 沙箱 hermetic：临时目录里造 stub `vscreen`（只 echo）与最小 ATL 前缀/art 骨架，
# 所以对照不依赖真实无头屏是否在跑，且**不会有任何窗口被建出来**（内层断言在启动 ATL 之前就 exit 2）。
# 退出码三态：0 = 全部符合契约；1 = 有对照不符（脚本行为漂了）；2 = 自检自身不可用（沙箱/ bash 不在）。
self_test() {
  local sb rc n_pass=0 n_fail=0 fails=""
  sb="$(mktemp -d "${TMPDIR:-/tmp}/atl-selftest.XXXXXX" 2>/dev/null)" || { echo "SELF-TEST FAIL: 建不了临时沙箱（自检不可用，rc=2）"; return 2; }
  [ -d "$sb" ] || { echo "SELF-TEST FAIL: 沙箱路径异常（rc=2）"; return 2; }
  local self_path bash_bin
  self_path="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
  bash_bin="${BASH:-}"; [ -x "${bash_bin:-}" ] || bash_bin="$(command -v bash 2>/dev/null)"
  [ -n "$bash_bin" ] || { rm -rf "$sb"; echo "SELF-TEST FAIL: 找不到 bash（rc=2）"; return 2; }
  if ! mkdir -p "$sb/bin" "$sb/prefix/bin" "$sb/prefix/lib/x86_64-linux-gnu" "$sb/art/lib64" "$sb/art/bin" "$sb/out" 2>/dev/null; then
    rm -rf "$sb"; echo "SELF-TEST FAIL: 沙箱骨架建不起（rc=2）"; return 2
  fi
  printf '#!/bin/sh\necho "[stub-vscreen] $*"\n' > "$sb/bin/vscreen"; chmod +x "$sb/bin/vscreen"
  printf '#!/bin/sh\nexit 0\n' > "$sb/prefix/bin/android-translation-layer"; chmod +x "$sb/prefix/bin/android-translation-layer"
  printf '#!/bin/sh\nexit 0\n' > "$sb/art/bin/dex2oat"; chmod +x "$sb/art/bin/dex2oat"
  : > "$sb/good.apk"   # --dry-run 只要求「文件在」，不解析内容

  local -a baseenv=(env PATH="$sb/bin:$PATH" ATL_PREFIX="$sb/prefix" ATL_ART_OUT="$sb/art")
  # 内层对照要的六个环境变量（内层只做断言：断言不过就直接 exit 2，不碰 ATL、不建窗）
  local -a innerenv=(env -i PATH="$PATH" HOME="${HOME:-/tmp}" ATL_BIN="$sb/prefix/bin/android-translation-layer"
    ATL_LD="$sb/prefix/lib/x86_64-linux-gnu" ATL_ART_OUT="$sb/art"
    RAW="$sb/raw" APK_DATA_ROOT="$sb/appdata" ART_CACHE_DIR="$sb/artcache" VSCREEN_PROFILE=lob-remake)

  chk_case() { # <名字> <期望> <1=符/0=不符> <实际细节>
    if [ "$3" = 1 ]; then n_pass=$((n_pass+1)); printf '  PASS  %-20s %s\n' "$1" "$2"
    else n_fail=$((n_fail+1)); fails="$fails $1"; printf '  FAIL  %-20s 期望 %s；实际 %s\n' "$1" "$2" "$4"; fi
  }

  # ① APK 不存在 ⇒ rc=2
  "${baseenv[@]}" "$bash_bin" "$self_path" "$sb/nope-such-app.apk" > "$sb/c1.log" 2>&1; rc=$?
  chk_case apk-missing 'rc=2' "$([ "$rc" = 2 ] && echo 1 || echo 0)" "rc=$rc | $(head -1 "$sb/c1.log")"

  # ② 未知选项 ⇒ rc≠0（契约 = rc=2 + usage；这里只硬要求 rc≠0）
  "${baseenv[@]}" "$bash_bin" "$self_path" --definitely-not-an-option > "$sb/c2.log" 2>&1; rc=$?
  chk_case unknown-option 'rc≠0' "$([ "$rc" != 0 ] && echo 1 || echo 0)" "rc=$rc | $(head -1 "$sb/c2.log")"

  # ③ 内层继承 WAYLAND_DISPLAY ⇒ REFUSE rc=2
  "${innerenv[@]}" WAYLAND_DISPLAY=wayland-selftest DISPLAY=:0 ATL_HOST_DISPLAY=:0 \
    "$bash_bin" "$self_path" --__inner -l com/example/SelfTestActivity > "$sb/c3.log" 2>&1; rc=$?
  chk_case wayland-refuse 'rc=2 且 REFUSE:WAYLAND_DISPLAY' \
    "$([ "$rc" = 2 ] && grep -q '^REFUSE.*WAYLAND_DISPLAY' "$sb/c3.log" && echo 1 || echo 0)" "rc=$rc | $(head -1 "$sb/c3.log")"

  # ④ 内层 DISPLAY = 宿主桌面 ⇒ REFUSE rc=2
  "${innerenv[@]}" DISPLAY=:0 ATL_HOST_DISPLAY=:0 \
    "$bash_bin" "$self_path" --__inner -l com/example/SelfTestActivity > "$sb/c4.log" 2>&1; rc=$?
  chk_case host-display-refuse 'rc=2 且 REFUSE:宿主桌面' \
    "$([ "$rc" = 2 ] && grep -q '^REFUSE.*宿主桌面' "$sb/c4.log" && echo 1 || echo 0)" "rc=$rc | $(head -1 "$sb/c4.log")"

  # ⑤ 阳性：好参数 --dry-run ⇒ rc=0（不是恒红）
  "${baseenv[@]}" "$bash_bin" "$self_path" --dry-run -o "$sb/out" "$sb/good.apk" > "$sb/c5.log" 2>&1; rc=$?
  chk_case dry-run-ok 'rc=0' "$([ "$rc" = 0 ] && echo 1 || echo 0)" "rc=$rc | $(head -1 "$sb/c5.log")"

  rm -rf "$sb"
  local total=$((n_pass + n_fail))
  if [ "$n_fail" -eq 0 ]; then
    echo "SELF-TEST PASS: $n_pass/$total 对照符合契约（阴性 4 + 阳性 1；rc 三态 0=全符/1=不符/2=自检不可用）"
    return 0
  fi
  echo "SELF-TEST FAIL: $n_pass/$total 通过；不符:$fails（rc=1）"
  return 1
}

# ---------- 内层（vscreen exec 里执行；真正碰 ATL 的唯一地方）----------
inner_main() {
  # 显示隔离断言：见文件头。vscreen exec 会先剥掉宿主两个变量，再 export 自己屏的 DISPLAY。
  if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    echo "REFUSE: 继承了 WAYLAND_DISPLAY=${WAYLAND_DISPLAY}（GTK 会打到用户真实桌面）" >&2
    exit 2
  fi
  if [ -n "${DISPLAY:-}" ] && [ "${DISPLAY}" = "${ATL_HOST_DISPLAY:-:0}" ]; then
    echo "REFUSE: DISPLAY=${DISPLAY} 是宿主桌面，拒绝建可见窗口" >&2
    exit 2
  fi
  # GTK 选后端的另一条路：GDK_BACKEND 默认先试 wayland 再试 x11。
  # 锁成 x11 ⇒ 只可能用 vscreen 那块屏的 X 显示器，不可能回头碰用户的 wayland 会话。
  export GDK_BACKEND=x11
  echo "inner: DISPLAY=${DISPLAY:-unset} WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset} profile=${VSCREEN_PROFILE:-?} host_display=${ATL_HOST_DISPLAY:-?}"
  mkdir -p "$RAW" "$APK_DATA_ROOT" "$ART_CACHE_DIR" || { echo "REFUSE: 建不了 $RAW" >&2; exit 2; }
  [ "$KEEP_DATA" = 1 ] || rm -rf "${APK_DATA_ROOT:?}"/* 2>/dev/null
  local rc=0
  LD_LIBRARY_PATH="$ATL_LD" PATH="$ATL_ART_OUT/bin:$PATH" \
  ANDROID_DATA="$ART_CACHE_DIR" ANDROID_APP_DATA_DIR="$APK_DATA_ROOT" \
  timeout -k 5 "$TIMEOUT" "$ATL_BIN" "$@" > "$RAW/atl.log" 2>&1 || rc=$?
  echo "atl_rc=$rc" >> "$RAW/atl.log"
  # 留一份收尾树供人看（出窗判据在上层的 sway-watch.jsonl 采样里）
  if [ -n "${SWAYSOCK:-}" ]; then
    timeout -k 5 10 swaymsg -t get_tree > "$RAW/sway-tree.json" 2>"$RAW/sway-tree.err" || true
  fi
  exit "$rc"
}

INNER_ATL_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -a|--activity) ACTIVITY="${2:?--activity 需要值}"; shift 2 ;;
    -W|--no-window) NO_WINDOW=1; shift ;;
    -o|--out) OUT_ROOT="${2:?--out 需要值}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    --list) DO_LIST=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --keep-data) KEEP_DATA=1; shift ;;
    --env-out) ENV_OUT="${2:?--env-out 需要值}"; shift 2 ;;
    --__swaywatch) DO_SWAY_WATCH=1; shift ;;
    --__swaywatch-out) WATCH_OUT="${2:?--__swaywatch-out 需要值}"; shift 2 ;;
    --__inner) DO_INNER=1; shift ;;
    --self-test) DO_SELF_TEST=1; shift ;;
    # 内层专用：外层拼好的 ATL 本体参数，原样透传，不在这里解析
    -l) INNER_PASSTHRU="$INNER_PASSTHRU $(printf '%q' "$1") $(printf '%q' "${2:-}")"; shift 2 ;;
    -*) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
    *) if [ "$DO_INNER" = 1 ]; then
         INNER_PASSTHRU="$INNER_PASSTHRU $(printf '%q' "$1")"; shift
       else
         [ -z "$APK" ] || { echo "[usage] 只接受一枚 APK" >&2; exit 2; }
         APK="$1"; shift
       fi ;;
  esac
done

# --self-test：在解析完参数、碰到任何物料/显示之前就分流（自检零窗口、零设备、零出件）
if [ "$DO_SELF_TEST" = 1 ]; then
  self_test
  exit $?
fi

if [ "$DO_SWAY_WATCH" = 1 ]; then
  [ -n "${SWAYSOCK:-}" ] || die_env "采样器需要 SWAYSOCK"
  [ -n "$WATCH_OUT" ] || die_env "采样器缺输出路径(--__swaywatch-out)"
  sway_watch_main "$((TIMEOUT + 8))" "$WATCH_OUT"
  exit 0
fi

# 内层只需要少数几个来自环境的外层结论（外层用环境变量传进来），不重复物料检查
if [ "$DO_INNER" = 1 ]; then
  for req in RAW APK_DATA_ROOT ART_CACHE_DIR ATL_BIN ATL_LD ATL_ART_OUT; do
    [ -n "${!req:-}" ] || die_env "内层缺环境变量 $req（应由外层导出）"
  done
  [ -n "$INNER_PASSTHRU" ] || die_env "内层没收到 ATL 本体参数"
  eval "set -- $INNER_PASSTHRU"
  while [ $# -gt 0 ]; do INNER_ATL_ARGS+=("$1"); shift; done
  inner_main "${INNER_ATL_ARGS[@]}"
  exit 1 # 不可达：inner_main 自己 exit
fi

# ---------- 物料清单 ----------
if [ "$DO_LIST" = 1 ]; then
  apks_dir="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
  [ -d "$apks_dir" ] || die_env "找不到测试 APK 目录: $apks_dir"
  command -v unzip >/dev/null || die_env "缺 unzip"
  printf '%-46s %10s %5s  %s\n' APK BYTES N_SO ABIS
  for f in "$apks_dir"/*.apk; do
    n_so="$(unzip -Z1 "$f" 2>/dev/null | grep -c '\.so$')"
    abis="$(unzip -Z1 "$f" 2>/dev/null | sed -n 's|^lib/\([^/]*\)/.*|\1|p' | sort -u | tr '\n' ',')"
    printf '%-46s %10s %5s  %s\n' "$(basename "$f")" "$(stat -c%s "$f")" "${n_so:-0}" "${abis%,}"
  done
  exit 0
fi

# ---------- 外层：环境自检 ----------
[ -n "$APK" ] || { echo "[usage] 缺 APK 路径（--help）" >&2; exit 2; }
case "$APK" in /*) ;; *) APK="$PWD/$APK" ;; esac
[ -f "$APK" ] || die_env "APK 不存在: $APK"
command -v vscreen >/dev/null || die_env "找不到 vscreen（headless 显示入口）；没有它就无法在不碰 :0 的前提下判出窗"
command -v timeout >/dev/null || die_env "缺 timeout"
command -v unzip >/dev/null || die_env "缺 unzip（APK 静态档位判定要用）"
[ -x "$ATL_BIN" ] || die_env "ATL 二进制不可执行: $ATL_BIN（先 atl/runtime/scripts/atl-p0-build.sh --step 4）"
[ -d "$ATL_ART_OUT/lib64" ] || die_env "art 产物目录不存在: $ATL_ART_OUT"
[ -x "$ATL_ART_OUT/bin/dex2oat" ] || log "WARN: $ATL_ART_OUT/bin/dex2oat 不在 ⇒ ATL 会退回解释器（P0 报告 §7 已知非阻塞项①）"

APK_NAME="$(basename "$APK")"
STEM="${APK_NAME%.apk}"
RUN_DIR="$OUT_ROOT/$STEM"
RAW="$RUN_DIR/raw"
APK_DATA_ROOT="$RUN_DIR/appdata"
ART_CACHE_DIR="$RUN_DIR/art-cache"
export RAW APK_DATA_ROOT ART_CACHE_DIR ATL_BIN ATL_LD ATL_ART_OUT KEEP_DATA TIMEOUT

# 静态档位（不跑 APK 就能拿到的读数：原生库数量/ABI、dex 里的 WebView/Vulkan/MediaCodec 引用）
static_profile() {
  local apk="$1" out="$2" so_list abis dex
  so_list="$(unzip -Z1 "$apk" 2>/dev/null | grep '\.so$' || true)"
  abis="$(printf '%s\n' "$so_list" | sed -n 's|^lib/\([^/]*\)/.*|\1|p' | sort -u | tr '\n' ',')"
  dex="$(mktemp)" ; unzip -p "$apk" classes.dex > "$dex" 2>/dev/null || : > "$dex"
  {
    printf 'apk_bytes=%s\n' "$(stat -c%s "$apk")"
    printf 'native_lib_count=%s\n' "$(printf '%s\n' "$so_list" | grep -c '\.so$')"
    printf 'native_abis=%s\n' "${abis%,}"
    printf 'x86_64_native_count=%s\n' "$(printf '%s\n' "$so_list" | grep -c '^lib/x86_64/')"
    # 无反编译器的最小判据：dex 字符串里是否出现这些符号名
    for pat in 'android/webkit/WebView' 'libvulkan.so' 'vkCreateSwapchainKHR' \
               'android/media/MediaCodec' 'eglSwapBuffers' 'android/app/NativeActivity' \
               'android/content/pm/PackageManager' 'multiprocess'; do
      local hit; hit="$(LC_ALL=C grep -aom1 "$pat" "$dex" 2>/dev/null || true)"
      printf 'dex_ref[%s]=%s\n' "$pat" "${hit:-none}"
    done
  } > "$out" 2>&1
  rm -f "$dex"
}

ATL_ARGS=("$APK")
[ -n "$ACTIVITY" ] && ATL_ARGS+=(-l "$ACTIVITY")

if [ -n "$ENV_OUT" ]; then
  {
    printf 'export ATL_BIN=%q\n' "$ATL_BIN"
    printf 'export LD_LIBRARY_PATH=%q\n' "$ATL_LD"
    printf 'export ANDROID_DATA=%q\n' "$ART_CACHE_DIR"
    printf 'export ANDROID_APP_DATA_DIR=%q\n' "$APK_DATA_ROOT"
    printf 'export VSCREEN_PROFILE=%q\n' "$PROFILE"
  } > "$ENV_OUT" || die_env "--env-out 写不了: $ENV_OUT"
fi

if [ "$DRY_RUN" = 1 ]; then
  log "环境自检 OK：ATL=$ATL_BIN profile=$PROFILE out=$RUN_DIR"
  log "将执行: env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY=<$(vs_display "$PROFILE")> vscreen exec $PROFILE -- env -u WAYLAND_DISPLAY DISPLAY=<同上> $0 --__inner ${ATL_ARGS[*]}"
  exit 0
fi

mkdir -p "$RAW" "$APK_DATA_ROOT" "$ART_CACHE_DIR" || die_env "无法创建输出目录 $RUN_DIR"
static_profile "$APK" "$RUN_DIR/static.txt"

# headless 屏必须活着（否则没有 WM ⇒ 出窗判据无从谈起，也算环境不可用）
SWAY_PID_FILE="/tmp/vscreen/$PROFILE/sway.pid"
SWAY_IPC=""
if [ "$NO_WINDOW" != 1 ]; then
  if [ ! -s "$SWAY_PID_FILE" ] || ! kill -0 "$(cat "$SWAY_PID_FILE" 2>/dev/null || echo 0)" 2>/dev/null; then
    log "vscreen profile $PROFILE 未起，先 start"
    vscreen start "$PROFILE" > "$RUN_DIR/vscreen-start.log" 2>&1 || die_env "vscreen start $PROFILE 失败（见 $RUN_DIR/vscreen-start.log）"
  fi
  [ -s "$SWAY_PID_FILE" ] || die_env "找不到 $SWAY_PID_FILE ⇒ 无法在 headless 屏上判窗口"
  SWAY_IPC="$(dirname "$(cat "/tmp/vscreen/$PROFILE/display" 2>/dev/null || echo /dev/null)")/run/sway-ipc.$(id -u).$(cat "$SWAY_PID_FILE").sock"
  [ -S "$SWAY_IPC" ] || SWAY_IPC="$(ls -t "/tmp/vscreen/$PROFILE/run/"sway-ipc.*."$(cat "$SWAY_PID_FILE")".sock 2>/dev/null | head -1)"
  [ -n "$SWAY_IPC" ] && [ -S "$SWAY_IPC" ] || die_env "找不到 profile $PROFILE 的 sway ipc socket ⇒ 出窗判据无从谈起"
  export SWAYSOCK="$SWAY_IPC"
else
  log "--no-window：不起合成器，只判启动阶段（出窗判据记为 n/a）"
fi
# 宿主桌面 display（调用方继承到的那个），内层据此拒绝 :0
export ATL_HOST_DISPLAY="${ATL_HOST_DISPLAY:-${DISPLAY:-:0}}"
export VSCREEN_PROFILE="$PROFILE"
WINDOW_HITS_FILE="$RAW/sway-watch.jsonl"
VS_DISP="$(vs_display "$PROFILE")"

log "跑 $APK_NAME（profile=$PROFILE, timeout=${TIMEOUT}s, 宿主 DISPLAY=${ATL_HOST_DISPLAY} 已剥离, SWAYSOCK=${SWAYSOCK:-n/a}）→ $RUN_DIR"
# ★ 这一步的形状不能错（2026-12-04 实测）：
#   · `env -u WAYLAND_DISPLAY -u DISPLAY` 先把宿主桌面两个变量剥掉（就算忘套 vscreen 也不会去 :0）
#   · vscreen exec 会再 export 它自己那块屏的 DISPLAY，但只进它自己的 subshell ⇒ 拿不到
#   · 所以这里从 profile 的 display 文件显式读回来，用 `DISPLAY=$d` 强制给内层（内层仍会断言 !=:0）
VS_DISP="$(vs_display "$PROFILE")"
[ -n "$VS_DISP" ] || die_env "读不到 profile $PROFILE 的 display ⇒ 无头屏不可用"
if [ "$NO_WINDOW" = 1 ]; then
  env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY="$VS_DISP" \
    vscreen exec "$PROFILE" -- env -u WAYLAND_DISPLAY DISPLAY="$VS_DISP" \
    "$0" --__inner "${ATL_ARGS[@]}" > "$RAW/inner.log" 2>&1
else
  # 同时开一个 sway 采样器（也跑在同一块无头屏的 env 里，只读 get_tree）：
  # GTK 建窗是异步的，采样比“跑完再抓一次树”可靠（实测 demo_app 跑完时窗口已收）。采样器比 ATL 多跑几秒。
  env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY="$VS_DISP" \
    vscreen exec "$PROFILE" -- env -u WAYLAND_DISPLAY DISPLAY="$VS_DISP" \
    "$0" --__swaywatch --__swaywatch-out "$WINDOW_HITS_FILE" > "$RAW/sway-watch.err" 2>&1 &
  WATCH_PID=$!
  env -u WAYLAND_DISPLAY -u DISPLAY DISPLAY="$VS_DISP" \
    vscreen exec "$PROFILE" -- env -u WAYLAND_DISPLAY DISPLAY="$VS_DISP" \
    "$0" --__inner "${ATL_ARGS[@]}" > "$RAW/inner.log" 2>&1
  RUN_RC=$?
  WAIT_END=$(( $(date +%s) + 25 ))
  while [ "$(date +%s)" -lt "$WAIT_END" ] && ! LC_ALL=C grep -q '^WATCH_DONE$' "$WINDOW_HITS_FILE" 2>/dev/null; do sleep 1; done
  wait "$WATCH_PID" 2>/dev/null || true
  INNER_RC="$RUN_RC"
fi
INNER_RC=${INNER_RC:-$?}
log "内层 rc=$INNER_RC（REFUSE ⇒ 2）"

if [ "$INNER_RC" = 2 ] && LC_ALL=C grep -q '^REFUSE' "$RAW/inner.log" 2>/dev/null; then
  sed 's/^/  /' "$RAW/inner.log" >&2
  die_env "显示隔离断言失败 ⇒ 未跑 APK（这道闸就是要拦住 :0 泄漏）"
fi

ATL_RC="$(LC_ALL=C grep -aoE '^atl_rc=[0-9]+' "$RAW/atl.log" 2>/dev/null | tail -1 | cut -d= -f2)"
if [ -z "$ATL_RC" ]; then
  # 两种「内层没写完」：(a) 内层早期 REFUSE/建目录失败（inner.log 里有话）；
  # (b) ATL 直接被信号打死（ATL 在 main() 开头就 gtk_application_new ⇒ 早期段错误也是零日志）。
  if LC_ALL=C grep -q '^REFUSE' "$RAW/atl.log" "$RAW/inner.log" 2>/dev/null; then
    sed 's/^/  /' "$RAW/inner.log" "$RAW/atl.log" 2>/dev/null >&2
    die_env "显示隔离断言失败 ⇒ 未跑 APK（这道闸就是要拦住 :0 泄漏）"
  fi
  case "$INNER_RC" in
    134) ATL_RC="134/SIGABRT" ;;
    139) ATL_RC="139/SIGSEGV" ;;
    133) ATL_RC="133/SIGTRAP" ;;
    *)   ATL_RC="inner_rc=$INNER_RC/no-atl-rc" ;;
  esac
  log "atl.log 里没有 rc ⇒ 用内层退出码归因：ATL_RC=$ATL_RC"
fi

# 出窗判据：采样期间任何一帧出现「不是 swaybg / 不是 null app_id」的实窗就算命中
WINDOW_HIT=0
WINDOW_HITS=""
if [ -s "$WINDOW_HITS_FILE" ]; then
  WINDOW_HITS="$(python3 - "$WINDOW_HITS_FILE" <<'PY'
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
    for typ, aid, nm, pid in rec.get('win', []):
        a, n = (aid or ''), (nm or '')
        # 无头合成器自己的东西不算：swaybg、无名无 app_id 的容器
        if a == '' and (n == '' or n == 'swaybg'):
            continue
        seen.add((a, n, str(pid)))
print(';'.join(f'{a}|{n}|{p}' for a, n, p in sorted(seen)))
PY
)"
  [ -n "$WINDOW_HITS" ] && WINDOW_HIT=1
fi

# 归因要用到出窗判据（区分 ran_ok / ran_nowindow），所以必须在采样解析之后算
ATTR="$(ATL_WINDOW_HIT="$WINDOW_HIT" attribute "$RAW/atl.log")"
# 内层被信号打死时 ATL 来不及写任何日志：六类正则都没料可用。
# 这类只能标 unclear（并且不算「环境不可用」——APK 确实跑了，只是崩在早期）。
if [ ! -s "$RAW/atl.log" ]; then
  STAGE=2-art-boot; ATTRIBUTION=unclear; COUNTERS="empty-log inner_rc=$INNER_RC"
elif [ ! -f "$RAW/atl.log" ]; then
  STAGE=1-env; ATTRIBUTION=unclear; COUNTERS="no-log"
else
  STAGE="$(printf '%s' "$ATTR" | cut -f1)"
  ATTRIBUTION="$(printf '%s' "$ATTR" | cut -f2)"
  COUNTERS="$(printf '%s' "$ATTR" | cut -f3)"
fi

printf 'apk\tstage\tattribution\tcounters\tatl_rc\tinner_rc\twindow_hit\n' > "$RUN_DIR/stages.tsv"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$APK_NAME" "$STAGE" "$ATTRIBUTION" \
  "$COUNTERS" "$ATL_RC" "$INNER_RC" "$WINDOW_HIT" >> "$RUN_DIR/stages.tsv"
[ -n "$WINDOW_HITS" ] && printf 'window_hits=%s\n' "$WINDOW_HITS" >> "$RUN_DIR/verdict.hits" || true

# 崩在 ATL 自己里（零 app 日志）时，用 coredumpctl 补一行信号/可执行名（有就记，没有就空）
if [ ! -s "$RAW/atl.log" ] && command -v coredumpctl >/dev/null; then
  timeout -k 10 30 coredumpctl list --no-pager --output=, 2>/dev/null \
    | LC_ALL=C grep -a 'android-translation-layer' | tail -3 > "$RUN_DIR/coredump.txt" || true
fi

# 六类各取首条原始报错（不做改写，便于人工复核归因是否站得住）
: > "$RUN_DIR/first-errors.txt"
for pat in 'ClassNotFoundException|NoClassDefFoundError|NoSuchMethodError|NoSuchFieldError|AbstractMethodError' \
           'failed to link lib|Unable to load native library|undefined symbol|cannot locate symbol|dlopen failed' \
           'symbol may need to be wrapped|is not a prelinked library' \
           'eglMakeCurrent failed|eglSwapBuffers failed|mSurfaceIsBad: true' \
           'not implemented yet|STUB:' \
           'EGL_BAD_|eglCreate|GLESv|glGetError' \
           'vkCreate|VK_ERROR_|libvulkan|swapchain' \
           'android\.webkit\.WebView|WebViewFactory|ChromiumWebViewDelegate' \
           'Pending exception |JNI DETECTED ERROR|Fatal signal|system_server|/sys/bus/iio' ; do
  LC_ALL=C grep -am1 -E "$pat" "$RAW/atl.log" 2>/dev/null >> "$RUN_DIR/first-errors.txt" || true
  printf -- '---\n' >> "$RUN_DIR/first-errors.txt"
done
# 去掉 ART 的 boot class path 噪声后的末段 = 人读的第一现场
LC_ALL=C grep -av 'is in boot class path but is not in a known location' "$RAW/atl.log" 2>/dev/null | tail -40 > "$RUN_DIR/tail-clean.txt" || true

# 退出码三态：ran_ok（跑起来 + 出窗）= 0；其余（含 ran_nowindow / unclear）= 1；环境不可用 = 2（前面已 exit）
if [ "$ATTRIBUTION" = ran_ok ]; then RC=0; else RC=1; fi

{
  echo "apk=$APK_NAME"
  echo "stage=$STAGE"
  echo "attribution=$ATTRIBUTION"
  echo "counters=$COUNTERS"
  echo "atl_rc=$ATL_RC inner_rc=$INNER_RC window_hit=$WINDOW_HIT"
  echo "window_hits=${WINDOW_HITS:-none}"
  echo "profile=$PROFILE host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=${ATL_HOST_DISPLAY}) GDK_BACKEND=x11"
  echo "raw=$RAW"
} > "$RUN_DIR/verdict.txt"

cat "$RUN_DIR/verdict.txt"
exit "$RC"
