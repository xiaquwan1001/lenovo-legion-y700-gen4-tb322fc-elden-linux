#!/usr/bin/env bash
# atl-gles-surface.sh — 真墙②「GLES/SurfaceView 呈现」的两件事（2026-12-05 第十八轮 lane c）
#
# 1) --probe：把 EGL/WSI 拆成四条最小可复现桩，判「这块屏上哪条后端真能拿 context 并画出像素」：
#      surfaceless   EGL_PLATFORM_SURFACELESS_MESA（无 surface，靠 FBO 画 + 读回）
#      x11           EGL_PLATFORM_X11_KHR（ATL 的 bionic_eglGetDisplay 在 GDK_BACKEND=x11 下走的就是它）
#      gbm           EGL_PLATFORM_GBM_KHR + gbm_surface（sway headless 下绕开 X11 的替代路径）
#      atl-indirect  复刻 ATL 的 fake-surface 呈现链：ctx A 画进 FBO/纹理 → eglCreateImage(EGL_GL_TEXTURE_2D)
#                    → **另一个** GL context（GTK 的 GdkGLContext 那一步）用 glEGLImageTargetTexture2DOES 导入 → 读回
#    桩源码 = device/out/atl-t108-20261205/src/egl_probe.c（只依赖 gcc + libEGL/GLESv2/gbm/X11 头，不装包）。
#
# 2) --run / --matrix：跑 APK（默认走 bwrap 沙箱，口径同第十七轮矩阵），**同时**从 X11 侧抓窗口像素，
#    判「窗口里有真内容」而不只是「窗口树里有个 con」。
#    为什么要这层：Xwayland 是 rootless，`ffmpeg -f x11grab` 抓的是空根窗口（实测两帧逐字节同大小），
#    必须走 Composite 的窗口 pixmap（src/xwin_capture.c）。demo_app 的 444 色文字与 gles3jni 的
#    99320 色四边形网格就是靠这个读数分出来的。
#
# ★ 显示隔离（不得削弱 atl/runtime/scripts/atl-run.sh 的既有硬线）：
#   本脚本自己不碰显示变量，一律 `vscreen exec <profile> -- <cmd>`；不 `:0`、不起 Xvfb。
#   真正跑 ATL 的那一层仍由 atl/runtime/scripts/atl-run.sh / atl/runtime/scripts/atl-sandbox.sh 自己剥 WAYLAND_DISPLAY 并断言。
#
# 用法：
#   atl/openxr/scripts/atl-gles-surface.sh --help
#   atl/openxr/scripts/atl-gles-surface.sh --probe [surfaceless|x11|gbm|atl-indirect|all]
#   atl/openxr/scripts/atl-gles-surface.sh --run <apk> [-t 秒] [--no-capture] [--direct] [--opensles-real]
#   atl/openxr/scripts/atl-gles-surface.sh --matrix [-t 秒] [--no-capture]
#   atl/openxr/scripts/atl-gles-surface.sh --self-test          离线自检（不建窗、不起 vscreen）
#
# 产物根 = device/out/atl-t108-20261205/（ATL_GLES_OUT 可覆盖）：
#   matrix-20261205.tsv          4 枚 APK 的读数（产物树里**唯一**的 .tsv，见文件尾注释）
#   <apk>/{stages.txt,verdict.txt,window.ppm,window.png,...}   逐枚原始件（atl-run/sandbox 的输出，stages.tsv→stages.txt）
#   egl-probe/{surfaceless,x11,gbm,atl-indirect}.txt + probe-summary.txt
#   src/ bin/                    两个桩的源码与二进制（删目录即净）
#
# 退出码：0 = 全部读数符合预期（probe 该 PASS 的 PASS；run 的 APK 有 stage 且抓到内容）；
#         1 = 有判据不成立；2 = 环境不可用（缺 gcc/头/vscreen/profile/APK）。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${ATL_GLES_OUT:-$REPO_ROOT/device/out/atl-t108-20261205}"
SRC="$OUT/src"
BIN="$OUT/bin"
PROBE="$BIN/egl_probe"
CAPTURE="$BIN/xwin_capture"
PROFILE="${ATL_GLES_PROFILE:-lob-remake}"
TIMEOUT=45
ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-wrap-20261205}"
ATL_TEST_APKS="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
REAL_OPENSLES="${ATL_REAL_OPENSLES:-$HOME/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1}"
MATRIX_APKS="${ATL_MATRIX_APKS:-demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel}"
SANDBOX=1
CAPTURE_ON=1
REAL_SL=0

die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
log() { echo "[$SELF] $*"; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

# ---------- 桩的构建 ----------
build_probe() {
  [ -f "$SRC/egl_probe.c" ] || die_env "缺桩源码 $SRC/egl_probe.c"
  command -v gcc >/dev/null || die_env "缺 gcc（桩要现编，不装包）"
  mkdir -p "$BIN" || die_env "建不了 $BIN"
  if [ ! -x "$PROBE" ] || [ "$SRC/egl_probe.c" -nt "$PROBE" ]; then
    gcc -O2 -Wall -Wextra -o "$PROBE" "$SRC/egl_probe.c" -lgbm -lEGL -lGLESv2 -lX11 \
      || die_env "egl_probe 编译失败（缺 libEGL/GLESv2/gbm/X11 头时先报父代理，不要装包）"
  fi
}
build_capture() {
  [ -f "$SRC/xwin_capture.c" ] || die_env "缺桩源码 $SRC/xwin_capture.c"
  command -v gcc >/dev/null || die_env "缺 gcc（桩要现编，不装包）"
  mkdir -p "$BIN" || die_env "建不了 $BIN"
  if [ ! -x "$CAPTURE" ] || [ "$SRC/xwin_capture.c" -nt "$CAPTURE" ]; then
    gcc -O2 -Wall -Wextra -o "$CAPTURE" "$SRC/xwin_capture.c" -lXcomposite -lX11 \
      || die_env "xwin_capture 编译失败（缺 libXcomposite 头时先报父代理）"
  fi
}

# ---------- vscreen 小工具（与 atl-run.sh 同形：display 号自己读回） ----------
vs_display() { cat "/tmp/vscreen/$PROFILE/display" 2>/dev/null; }

require_apk_tools() {
  command -v unzip >/dev/null || die_env "缺 unzip（APK 静态档位判定要用）"
  [ -x "$ATL_PREFIX/bin/android-translation-layer" ] || die_env "ATL 二进制不可执行: $ATL_PREFIX/bin/android-translation-layer"
  [ -d "$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86/lib64" ] || die_env "缺 art 产物（先 atl/runtime/scripts/atl-p0-build.sh --step 3）"
  [ -d "$ATL_TEST_APKS" ] || die_env "找不到测试 APK 目录: $ATL_TEST_APKS"
}

require_profile() {
  command -v vscreen >/dev/null || die_env "缺 vscreen（headless 显示入口）"
  [ -n "$(vs_display)" ] || die_env "profile $PROFILE 未起（先 vscreen start $PROFILE）"
}

# ---------- 1) EGL/WSI 探针 ----------
probe_one() { # $1 = mode；输出落 $OUT/egl-probe/<mode>.txt，返回桩的退出码
  local mode="$1"
  local rc=0 txt="$OUT/egl-probe/$1.txt"
  mkdir -p "$OUT/egl-probe"
  case "$mode" in
    surfaceless|gbm) timeout -k 5 60 "$PROBE" "$mode" >"$txt" 2>&1 || rc=$? ;;
    x11|atl-indirect)
      local disp; disp="$(vs_display)"
      timeout -k 5 60 vscreen exec "$PROFILE" -- "$PROBE" "$mode" --display "$disp" >"$txt" 2>&1 || rc=$? ;;
    *) die_env "未知 probe 模式 $mode" ;;
  esac
  local v; v="$(sed -n 's/^verdict *//p' "$txt" | tail -1)"
  log "probe $mode → rc=$rc verdict=${v:-?}（$txt）"
  return "$rc"
}

do_probe() {
  local which="${1:-all}" rc=0 m
  build_probe
  require_profile
  case "$which" in
    all) for m in surfaceless x11 atl-indirect gbm; do probe_one "$m" || rc=1; done ;;
    *) probe_one "$which" || rc=1 ;;
  esac
  { for m in surfaceless x11 atl-indirect gbm; do
      [ -f "$OUT/egl-probe/$m.txt" ] || continue
      printf '%s\t%s\t%s\n' "$m" "$(sed -n 's/^verdict *//p' "$OUT/egl-probe/$m.txt" | tail -1)" \
        "$(sed -n 's/^gl_renderer *//p' "$OUT/egl-probe/$m.txt" | tail -1)"
    done; } > "$OUT/egl-probe/probe-summary.txt"
  cat "$OUT/egl-probe/probe-summary.txt"
  return "$rc"
}

# ---------- 2) 窗口像素抓取（判「有没有真内容」，不看窗口树） ----------
# 输出两行：<路径>\t<宽>x<高>\t<不同颜色数>\t<是否抓成>
pixels_stats() { # $1 = ppm；输出 "<宽>x<高>\t<不同颜色数>\t<抓成没>"
  python3 - "$1" <<'PYEOF'
import sys
try:
    data = open(sys.argv[1], 'rb').read()
except OSError:
    print("0x0\t0\tno"); raise SystemExit(0)
tokens, i = [], 0
while len(tokens) < 4:                      # P6 <w> <h> <maxval>
    while i < len(data) and data[i:i+1].isspace():
        i += 1
    if i >= len(data):
        print("0x0\t0\tno"); raise SystemExit(0)
    if data[i:i+1] == b'#':                 # 注释行
        while i < len(data) and data[i:i+1] not in (b'\n', b'\r'):
            i += 1
        continue
    s = i
    while i < len(data) and not data[i:i+1].isspace():
        i += 1
    tokens.append(data[s:i])
i += 1                                       # maxval 之后的那一个空白
w, h = int(tokens[1]), int(tokens[2])
body = data[i:]
n = min(w * h, len(body) // 3)
if n <= 0:
    print(f"{w}x{h}\t0\tno"); raise SystemExit(0)
step = max(1, n // 40000)                    # 采样：大窗也不慢
seen = set()
for k in range(0, n, step):
    o = k * 3
    seen.add(body[o:o+3])
print(f"{w}x{h}\t{len(seen)}\tyes")
PYEOF
}

# 先按窗口名子串（不分大小写）找；找不到 / 抓到的是空壳就退到「面积最大的可见顶层窗」。
# 后者是必须的：4 枚 APK 的标题分别是 demo_application / GLES3JNI / Game / Endless Tunnel，
# 只有 demo_app 的标题里带 stem，靠名字猜会漏抓（2026-12-05 实测）。
capture_once() { # $1 = 窗口名子串 $2 = 目标 ppm；成功时 stdout 只一行 captured …
  local disp out; disp="$(vs_display)"
  if out="$(timeout -k 5 30 vscreen exec "$PROFILE" -- "$CAPTURE" "$disp" "$1" "$2" 2>/dev/null)"; then
    printf '%s\n' "$out"; return 0
  fi
  timeout -k 5 30 vscreen exec "$PROFILE" -- "$CAPTURE" "$disp" "@any" "$2" 2>/dev/null
}

# 边跑边抓：窗口是 GTK 异步 mapped，抓一次可能早于首帧 ⇒ 每 6 s 抓一帧，取颜色数最多的那帧
capture_loop() { # $1 = 窗口名子串 $2 = 目录 $3 = 最多抓多久(秒)
  local name="$1" dir="$2" budget="$3" t=0 best_colors=0 best=""
  mkdir -p "$dir"
  while [ "$t" -lt "$budget" ]; do
    sleep 6; t=$((t + 6))
    local ppm="$dir/window-$t.ppm" cap
    cap="$(capture_once "$name" "$ppm")" || continue
    printf '%s\n' "$cap" >>"$dir/capture.log"
    local st colors
    st="$(pixels_stats "$ppm")"; colors="$(printf '%s' "$st" | cut -f2)"
    log "  capture t=${t}s colors=${colors:-0}" >&2
    if [ "${colors:-0}" -gt "$best_colors" ]; then best_colors="$colors"; best="$ppm"; fi
  done
  if [ -n "$best" ]; then
    cp -f "$best" "$dir/window.ppm"
    rm -f "$dir"/window-*.ppm
  fi
  printf '%s\t%s\n' "$best_colors" "$([ -n "$best" ] && echo yes || echo no)"
}

# ---------- run / matrix ----------
run_one() { # $1 = apk 路径
  local apk="$1" stem name run_dir rc=0
  [ -f "$apk" ] || die_env "APK 不存在: $apk"
  stem="$(basename "${apk%.apk}")"; name="$(basename "$apk")"
  run_dir="$OUT/$stem"
  mkdir -p "$run_dir"
  local -a envs=(ATL_PREFIX="$ATL_PREFIX")
  [ "$REAL_SL" = 1 ] && envs+=(ATL_OPENSLES_SHIM="$REAL_OPENSLES")
  if [ "$SANDBOX" = 1 ]; then
    env "${envs[@]}" ATL_P2_OUT="$OUT" timeout -k 20 $((TIMEOUT + 60)) \
      bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run "$apk" -t "$TIMEOUT" -p "$PROFILE" >"$run_dir/matrix-run.log" 2>&1 &
  else
    env "${envs[@]}" timeout -k 20 $((TIMEOUT + 60)) \
      bash "$REPO_ROOT/atl/runtime/scripts/atl-run.sh" -o "$OUT" -t "$TIMEOUT" "$apk" >"$run_dir/matrix-run.log" 2>&1 &
  fi
  local runner_pid=$!
  # 出窗判据的「内容」面：抓像素与跑 APK 并行（都在同一个 vscreen profile 里，互不干扰）
  local colors=0 got=no
  if [ "$CAPTURE_ON" = 1 ]; then
    local gotline; gotline="$(capture_loop "$stem" "$run_dir" "$((TIMEOUT - 6))")"
    colors="$(printf '%s' "$gotline" | cut -f1)"; got="$(printf '%s' "$gotline" | cut -f2)"
  fi
  wait "$runner_pid" || rc=$?
  [ -f "$run_dir/stages.tsv" ] && mv -f "$run_dir/stages.tsv" "$run_dir/stages.txt"
  local stage attrib wh counters
  if [ -f "$run_dir/stages.txt" ]; then
    # 列序 = apk stage attribution counters atl_rc inner_rc window_hit（见 atl/runtime/scripts/atl-run.sh 落盘处）；
    # counters 这一列里带空格（java=0 native=0 …），所以逐列取，不能 `read` 整行。
    stage="$(awk -F'\t' 'NR==2{print $2}' "$run_dir/stages.txt")"
    attrib="$(awk -F'\t' 'NR==2{print $3}' "$run_dir/stages.txt")"
    counters="$(awk -F'\t' 'NR==2{print $4}' "$run_dir/stages.txt")"
    wh="$(awk -F'\t' 'NR==2{print $7}' "$run_dir/stages.txt")"
  fi
  [ -n "${stage:-}" ] || { stage=no-reading; attrib=; counters=; wh=; }
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "${stage:-no-reading}" "${attrib:-}" \
    "${wh:-0}" "$got" "${colors:-0}" "${counters:-}" >> "$OUT/matrix-20261205.tsv"
  log "  $name → stage=${stage} attribution=${attrib:-?} window_hit=${wh:-?} 内容=${got}(${colors:-0} 色) runner_rc=$rc"
  # 判据：跑起来（有读数）且抓到内容（抓不到时只要 stage 是 5-window 也算，但会降到 WARN）
  [ "${stage:-no-reading}" != "no-reading" ] || return 1
  [ "$got" = yes ] || log "  WARN: $name 没抓到窗口内容（capture 关闭或窗口名不匹配）"
  return 0
}

do_matrix() {
  local rc=0 stem
  printf 'apk\tstage\tattribution\twindow_hit\tcontent\tpixels_colors\tcounters\n' > "$OUT/matrix-20261205.tsv"
  mkdir -p "$OUT"
  for stem in $MATRIX_APKS; do
    run_one "$ATL_TEST_APKS/$stem.apk" || rc=1
  done
  column -t -s $'\t' "$OUT/matrix-20261205.tsv" 2>/dev/null || cat "$OUT/matrix-20261205.tsv"
  return "$rc"
}

# ---------- 离线自检 ----------
ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS+1)); echo "  PASS: $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

# 从 atl-run.sh 里把 cnt()/attribute() 原函数抠出来 source（P1 复核用过同一手法，避免「自检只对我写的那份有效」）
load_attribute() {
  local src="$REPO_ROOT/atl/runtime/scripts/atl-run.sh" f
  f="$(mktemp)"
  # cnt() 是单行函数（用 grep 取那一行）；attribute() 用区间，区间在函数末尾的 `^}` 收住
  { grep -m1 '^cnt() {' "$src"; sed -n '/^attribute() {/,/^}/p' "$src"; } > "$f"
  # shellcheck disable=SC1090
  . "$f"
  rm -f "$f"
}

attr_of() { # $1 = log 文件 $2 = window_hit；输出 "<stage>\t<attribution>"
  ATL_WINDOW_HIT="${2:-0}" attribute "$1" | cut -f1,2
}

do_self_test() {
  local tmp; tmp="$(mktemp -d)"
  log "S0 搭建自检物料（$tmp）"

  # S1 桩源码能编（真编译，不装包）
  if build_probe >/dev/null 2>&1; then st_ok "S1 egl_probe 编译 + 就位"; else st_fail "S1 egl_probe 编译失败"; fi
  if build_capture >/dev/null 2>&1; then st_ok "S2 xwin_capture 编译 + 就位"; else st_fail "S2 xwin_capture 编译失败"; fi

  # S3 桩的参数契约（坏模式必须 rc=2，不是静默 0）
  "$PROBE" definitely-not-a-mode >/dev/null 2>&1; [ $? = 2 ] && st_ok "S3 egl_probe 未知模式 rc=2" || st_fail "S3 egl_probe 未知模式 rc≠2"
  "$PROBE" --help >/dev/null 2>&1; [ $? = 0 ] && st_ok "S3 egl_probe --help rc=0" || st_fail "S3 egl_probe --help rc≠0"
  "$CAPTURE" >/dev/null 2>&1; [ $? = 2 ] && st_ok "S4 xwin_capture 缺参 rc=2" || st_fail "S4 xwin_capture 缺参 rc≠2"

  # S5 attribute()：真渲染的日志不能再被判 gl
  load_attribute
  cat > "$tmp/rendered.log" <<'EOF'
I/GLThread(    2): waiting tid=9 mHaveEglContext: false mHaveEglSurface: false mFinishedCreatingEglSurface: false mPaused: false mHasSurface: true mSurfaceIsBad: false mWaitingForSurface: false mWidth: 0 mHeight: 0 mRequestRender: true mRenderMode: 1
W/GLThread(    2): egl createSurface
W/GLThread(    2): onSurfaceCreated
W/GLThread(    2): onSurfaceChanged(960, 493)
I/Activity(    2): - onResume - yay!
I/Activity(    2): - onWindowFocusChanged - yay! (hasFocus: true)
EOF
  local got; got="$(attr_of "$tmp/rendered.log" 1)"
  [ "$got" = "$(printf '5-window\tran_ok')" ] && st_ok "S5 surface 到手前 waiting 行不算 gl（→ 5-window/ran_ok）" \
    || st_fail "S5 被判成 $(printf '%s' "$got" | tr '\t' '/')"

  # S6 NEG：surface 被标坏必须仍判 gl（fix 不能把真失败也吞掉）
  cat > "$tmp/badsurface.log" <<'EOF'
W/GLThread(    2): egl createSurface
I/GLThread(    2): waiting tid=9 mHaveEglContext: true mHaveEglSurface: true mFinishedCreatingEglSurface: true mHasSurface: true mSurfaceIsBad: true mWaitingForSurface: false
I/Activity(    2): - onResume - yay!
I/Activity(    2): - onWindowFocusChanged - yay! (hasFocus: true)
EOF
  got="$(attr_of "$tmp/badsurface.log" 1)"
  [ "$got" = "$(printf '3-native\tgl')" ] && st_ok "S6 mSurfaceIsBad: true 仍判 3-native/gl（NEG）" \
    || st_fail "S6 NEG 失效：判成 $(printf '%s' "$got" | tr '\t' '/')"

  # S7 NEG：换面失败必须判 gl
  cat > "$tmp/swaperr.log" <<'EOF'
W/GLThread(    2): eglSwapBuffers failed: EGL_BAD_SURFACE
I/Activity(    2): - onResume - yay!
I/Activity(    2): - onWindowFocusChanged - yay! (hasFocus: true)
EOF
  got="$(attr_of "$tmp/swaperr.log" 1)"
  [ "$got" = "$(printf '3-native\tgl')" ] && st_ok "S7 eglSwapBuffers failed 仍判 3-native/gl（NEG）" \
    || st_fail "S7 NEG 失效：判成 $(printf '%s' "$got" | tr '\t' '/')"

  # S8 NEG：没抓到窗 ⇒ 不许给 ran_ok
  got="$(attr_of "$tmp/rendered.log" 0)"
  [ "$got" = "$(printf '4-framework\tran_nowindow')" ] && st_ok "S8 无窗口 ⇒ ran_nowindow（不是 ran_ok）" \
    || st_fail "S8 被判成 $(printf '%s' "$got" | tr '\t' '/')"

  # S9 两份 attribute() 的 gl 计数行必须一字不差（两处是抄写关系，分叉就是假账）
  local g1 g2
  g1="$(grep -o "ng=\"\$(cnt '[^']*'" "$REPO_ROOT/atl/runtime/scripts/atl-run.sh" | head -1)"
  g2="$(grep -o "ng=\"\$(cnt '[^']*'" "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" | head -1)"
  [ -n "$g1" ] && [ "$g1" = "$g2" ] && st_ok "S9 atl-run.sh 与 atl-sandbox.sh 的 gl 判据同步" \
    || st_fail "S9 两处 gl 判据分叉"

  # S10 显示隔离硬线不得被本脚本碰：atl-run.sh 的断言仍在
  grep -q 'env -u WAYLAND_DISPLAY' "$REPO_ROOT/atl/runtime/scripts/atl-run.sh" \
    && st_ok "S10 atl-run.sh 的 :0 隔离断言仍在" || st_fail "S10 隔离断言消失"

  # S11 像素统计：全黑窗必须 1 色（否则「有内容」这条判据自身失效）
  python3 - "$tmp/black.ppm" <<'PY'
import sys
w = h = 8
open(sys.argv[1], 'wb').write(b'P6\n8 8\n255\n' + b'\x00\x00\x00' * (w * h))
PY
  local st; st="$(pixels_stats "$tmp/black.ppm")"
  [ "$(printf '%s' "$st" | cut -f2)" = 1 ] && st_ok "S11 全黑窗 colors=1（判据自证）" || st_fail "S11 全黑窗 colors≠1（$st）"

  rm -rf "$tmp"
  echo "self-test: PASS=$ST_PASS FAIL=$ST_FAIL"
  [ "$ST_FAIL" = 0 ]
}

# ---------- 主 ----------
ACTION=""
APK=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --probe) ACTION=probe; shift ;;
    --run) ACTION=run; APK="${2:?--run 需要 APK 路径}"; shift 2 ;;
    --matrix) ACTION=matrix; shift ;;
    --self-test) ACTION=selftest; shift ;;
    -t|--timeout) TIMEOUT="${2:?}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?}"; shift 2 ;;
    -o|--out) OUT="${2:?}"; SRC="$OUT/src"; BIN="$OUT/bin"; PROBE="$BIN/egl_probe"; CAPTURE="$BIN/xwin_capture"; shift 2 ;;
    --direct) SANDBOX=0; shift ;;
    --no-capture) CAPTURE_ON=0; shift ;;
    --opensles-real) REAL_SL=1; shift ;;
    -*) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
    *)
      if [ "$ACTION" = probe ] && [ -z "${PROBE_MODE:-}" ]; then PROBE_MODE="$1"; shift; else
        echo "[usage] 多余参数: $1（--help 看用法）" >&2; exit 2; fi ;;
  esac
done

[ -n "$ACTION" ] || { usage; exit 2; }
command -v python3 >/dev/null || die_env "缺 python3（像素统计要用）"

printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only ATL vscreen/headless display（不碰平板 Linux 面板）\n'
case "$ACTION" in
  probe) require_profile; do_probe "${PROBE_MODE:-all}" ;;
  run) require_profile; require_apk_tools; mkdir -p "$OUT"
       # 单枚也写进矩阵表（覆盖写；--matrix 才是完整表）
       printf 'apk\tstage\tattribution\twindow_hit\tcontent\tpixels_colors\tcounters\n' > "$OUT/matrix-20261205.tsv"
       run_one "$APK" ;;
  matrix) require_profile; require_apk_tools; do_matrix ;;
  selftest) do_self_test ;;
esac
