#!/usr/bin/env bash
# atl-func-mediacodec.sh — ATL 功能面：MediaCodec「解码可见性」判据（T105 决策④ 的兑现场）
#
# 判据口径（任务 T105 §2 决策 4 原文 = 「目标 App 首帧 < N 秒且无 MediaCodec 相关 UnsatisfiedLinkError」）：
#   PASS = ① 探针打出 `PROBE first_frame_ms=X` 且 X <= --first-frame-max-ms（默认 5000）
#          ② 日志里没有 UnsatisfiedLinkError / cannot locate symbol / dlopen failed / failed to link lib
#          ③ 无头屏上抓到的窗口像素**不是空白**（不同颜色数 >= --min-colors，默认 500）
#            阈值标定（2026-12-14 实测）：空白窗口 = 67 色（GTK 背景 0x1a1b20 铺满 960x493 + 边框抗锯齿），
#            解出一帧 testsrc = 3030 色（全量 17 793）；取 500 = 7.5× 空白下限、6× 低于真画面。
#          三条全绿才算 PASS；任一条红 ⇒ FAIL 并给出原因。
#   ⚠ `first_frame_ms` 的**口径**（字段名为探针既有输出，不改名以免动读数）：它是**单帧解码+出队耗时
#     上界** —— 计时起点 t0 在 `codec.start()` 之后取，`receive_frame` 在 `native_dequeueOutputBuffer`
#     内同步完成，**不含** App 启动、DEX 载入、codec 创建、Surface attach 的时延。所以它**不衡量首帧时延**，
#     只证明「解封装 + 软解 + 送 Surface 单帧链路通」；本判据的判别力全在 colors③ + 阴性对照臂。
#   判据有牙的证明 = **阴性对照臂**：同一份源码编出的 `no-decode` 变体（不调用 MediaCodec）必须
#   「没有首帧行 + 窗口空白」；它一旦出帧或出像素，说明判据在自证（vacuous），本脚本判 FAIL 而不是 PASS。
#
# 为什么 N 取 5 s：见 `reports/atl-func-<date>.md` §3（实测单帧解码耗时 × 留量），N 是**可覆盖参数**，
# 默认值只是本机当前的判据口径，不是物理常数；N 卡的是「单帧链路通不通」而非「首帧快不快」。
#
# 证据保全：同一 `run-<arm>/` 目录在 PASS 轮照旧覆盖写；上一轮判 **FAIL** 的目录在下一轮**重写前先另存
#   `run-<arm>-fail-<UTC ts>/`**（否则失败轮的 `capture-*.log` / `raw/atl.log` 会被后来的 PASS 轮覆盖掉，
#   报告里的失败证据就不可复核了 —— 2026-12-14 实际发生过一次）。
#
# APK 配套：`--run` 不重建 APK，所以 `run_one()` 必须比对 `probe-apks.sha256`（`--build` 的产出清单）；
#   实际 sha 与清单不一致 ⇒ rc=2 并点名（陈旧 APK 不许静默出判据），实际 sha 同时落进 verdict.txt/summary.tsv。
#
# 臂（`--arms "<列表>"`，默认 `decode no-decode`；每个臂一枚同名 APK + 一个 run-<臂>/ 目录）：
#   decode    = ProbeData.DECODE=true, FLIP=true  ⇒ 必须绿（单帧链路通）
#   no-decode = ProbeData.DECODE=false            ⇒ 必须无帧 + 窗口空白（阴性对照）
#   aosp      = ProbeData.DECODE=true, FLIP=false ⇒ **不 flip 的 AOSP 惯用写法**；
#               ATL 的 `queueInputBuffer` 忽略 (offset,size) 时它必须红（libav 收到零填充 ⇒
#               `No start code is found` / AVERROR_INVALIDDATA），打了 offsetsize 补丁后必须绿。
#               它测的是 ATL 忽略 (offset,size) 那条上游 bug，不改变 decode/no-decode 两臂的判据。
#
# 用法：
#   atl/api-impl/scripts/atl-func-mediacodec.sh --build                 # 编两枚探针 APK（decode / no-decode）到 device/out/
#   atl/api-impl/scripts/atl-func-mediacodec.sh --run                   # 跑判据（先 --build 过；产物落 device/out/atl-func-<date>/）
#   atl/api-impl/scripts/atl-func-mediacodec.sh --all                   # build + run
#   atl/api-impl/scripts/atl-func-mediacodec.sh --self-test             # 判据自检（全离线：合成日志进 verdict_of，含阴性控制）
#   选项：-o/--out <目录>  --profile <vscreen profile>  -t/--timeout <秒>  --arms "<臂列表>"
#         --first-frame-max-ms <N>  --min-colors <N>  --atl-prefix <前缀>  --keep
#   退出码：0 = 判据 PASS / 1 = 判据 FAIL（读数照落盘）/ 2 = 环境不可用（缺件，或 APK 与
#           probe-apks.sha256 不配套；此时未产出判据）
#
# 依赖（全部本机已有，不装包）：ffmpeg + java/javac + Android SDK build-tools(d8/aapt2) + android.jar
# + gcc + libXcomposite（抓窗口像素）+ vscreen（无头屏）。APK 的构建与运行都在宿主侧，零设备写。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
PROBE_DIR="$REPO_ROOT/atl/api-impl/probes/atl-mediacodec"
OUT="${ATL_FUNC_OUT:-$REPO_ROOT/device/out/atl-func-$UTC_DATE}"
ATL_PREFIX="${ATL_PREFIX:-$REPO_ROOT/device/out/atl-r96/prefix}"
SDK="${ATL_PROBE_SDK:-$HOME/android-dev/sdk}"
# build-tools 取**最高版本**：34.0.0 的 R8 8.2 在本机 JDK 25 上 `d8` 直接 NPE
# （实测 2026-12-14：`Cannot invoke "String.length()" because "<parameter1>" is null`），
# 36.0.0（R8 8.10）正常。同一条链不换工具、只换版本。
pick_build_tools() {
  local d best=""
  for d in "$SDK"/build-tools/*/; do
    [ -x "${d}d8" ] && [ -x "${d}aapt2" ] || continue
    best="${d%/}"
  done
  printf '%s' "$best"
}
BUILD_TOOLS="${ATL_PROBE_BUILD_TOOLS:-$(pick_build_tools)}"
PLATFORM_JAR="${ATL_PROBE_PLATFORM_JAR:-$SDK/platforms/android-35/android.jar}"
PROFILE=lob-remake
TIMEOUT=60
FIRST_FRAME_MAX_MS=5000
MIN_COLORS=500
ARMS="decode no-decode"
DO_BUILD=0
DO_RUN=0
DO_SELF_TEST=0

log() { echo "[$SELF] $*" >&2; }   # stdout 只留给 build_variant 的 APK 路径与 verdict 行
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# ---------- 判据（纯函数：输入 = 日志 + 像素色数 + 臂别，输出 = 一行 verdict） ----------
# 输出格式：<PASS|FAIL>\t<reason>\t<detail>
# 注：读的字段名 `first_frame_ms` 是探针既有输出，保持不改名（改名会动已落盘读数）；
# 但它的口径是**单帧解码+出队耗时上界**（t0 在 codec.start() 之后取，不含 App 启动/Surface attach），
# 所以 reason `slow-first-frame` / 阈值 `--first-frame-max-ms` 只能当「单帧链路是否跑通」的上界用，
# **不是首帧时延判据**；判据的判别力在 colors + 阴性对照臂。
verdict_of() { # $1=log 文件 $2=窗口不同颜色数 $3=decode|no-decode
  local log="$1" colors="${2:-0}" mode="$3"
  local first ule fail
  first="$(LC_ALL=C grep -aoE '^PROBE first_frame_ms=[0-9]+' "$log" 2>/dev/null | tail -1 | cut -d= -f2)"
  ule="$(LC_ALL=C grep -acE 'UnsatisfiedLinkError|cannot locate symbol|dlopen failed|failed to link lib' "$log" 2>/dev/null)"
  ule=$((ule + 0))
  fail="$(LC_ALL=C grep -a '^PROBE FAIL ' "$log" 2>/dev/null | tail -1)"

  if [ "$mode" = no-decode ]; then
    # 阴性对照：必须没有首帧、且窗口空白；任何一条不成立都说明判据在自证
    if [ -n "$first" ]; then
      printf 'FAIL\tcriterion-vacuous\tnegative control produced a frame (first_frame_ms=%s)\n' "$first"; return 0
    fi
    if [ "$colors" -ge "$MIN_COLORS" ]; then
      printf 'FAIL\tcriterion-vacuous\tnegative control window not blank (colors=%s >= %s)\n' "$colors" "$MIN_COLORS"; return 0
    fi
    printf 'PASS\tnegative-control-ok\tno frame, colors=%s < %s\n' "$colors" "$MIN_COLORS"; return 0
  fi

  if [ -n "$fail" ]; then
    printf 'FAIL\tprobe-fail\t%s\n' "${fail#PROBE FAIL }"; return 0
  fi
  if [ -z "$first" ]; then
    printf 'FAIL\tno-first-frame\tno PROBE first_frame_ms line in log\n'; return 0
  fi
  if [ "$first" -gt "$FIRST_FRAME_MAX_MS" ]; then
    printf 'FAIL\tslow-first-frame\tfirst_frame_ms=%s > %s\n' "$first" "$FIRST_FRAME_MAX_MS"; return 0
  fi
  if [ "$ule" -gt 0 ]; then
    printf 'FAIL\tmedia-ule\t%s native-load hard-failure lines\n' "$ule"; return 0
  fi
  if [ "$colors" -lt "$MIN_COLORS" ]; then
    printf 'FAIL\tblank-window\tcolors=%s < %s (frame解出来了但没贴到窗口)\n' "$colors" "$MIN_COLORS"; return 0
  fi
  printf 'PASS\tdecode-ok\tfirst_frame_ms=%s colors=%s\n' "$first" "$colors"
}

# ---------- 像素：xwin_capture（与 atl-gles-surface.sh 同一份源码，走 Composite 窗口 pixmap） ----------
vs_display() {
  local d=""
  d="$(cat "/tmp/vscreen/$PROFILE/display" 2>/dev/null || true)"
  [ -n "$d" ] || d="$(vscreen status "$PROFILE" 2>/dev/null | sed -n 's/.*DISPLAY=\(:[0-9]*\).*/\1/p' | head -1)"
  printf '%s' "$d"
}

pixels_colors() { # $1 = ppm；stdout = 不同颜色数（读不到就 0）
  python3 - "$1" <<'PYEOF'
import sys
try:
    data = open(sys.argv[1], 'rb').read()
except OSError:
    print(0); raise SystemExit(0)
tokens, i = [], 0
while len(tokens) < 4:
    while i < len(data) and data[i:i+1].isspace():
        i += 1
    if i >= len(data):
        print(0); raise SystemExit(0)
    if data[i:i+1] == b'#':
        while i < len(data) and data[i:i+1] not in (b'\n', b'\r'):
            i += 1
        continue
    s = i
    while i < len(data) and not data[i:i+1].isspace():
        i += 1
    tokens.append(data[s:i])
i += 1
w, h = int(tokens[1]), int(tokens[2])
body = data[i:]
n = min(w * h, len(body) // 3)
if n <= 0:
    print(0); raise SystemExit(0)
step = max(1, n // 40000)
seen = set()
for k in range(0, n, step):
    o = k * 3
    seen.add(body[o:o+3])
print(len(seen))
PYEOF
}

build_capture() {
  local bin="$OUT/bin/xwin_capture"
  [ -f "$PROBE_DIR/src/xwin_capture.c" ] || die_env "缺 $PROBE_DIR/src/xwin_capture.c"
  command -v gcc >/dev/null || die_env "缺 gcc（抓窗口像素的桩要现编）"
  mkdir -p "$OUT/bin" || die_env "建不了 $OUT/bin"
  if [ ! -x "$bin" ] || [ "$PROBE_DIR/src/xwin_capture.c" -nt "$bin" ]; then
    gcc -O2 -Wall -Wextra -o "$bin" "$PROBE_DIR/src/xwin_capture.c" -lXcomposite -lX11 \
      || die_env "xwin_capture 编译失败（缺 libXcomposite/libX11 头时先报父代理，不要装包）"
  fi
  printf '%s' "$bin"
}

# ---------- 构建：一段 1 帧 H.264 + 两枚 APK ----------
gen_stream() {
  local b="$OUT/build"
  mkdir -p "$b" || die_env "建不了 $b"
  command -v ffmpeg >/dev/null || die_env "缺 ffmpeg（生成 1 帧裸流）"
  # testsrc = 彩色图案 ⇒ 解码成功时窗口色数远高于空白阈值（判据③才有分辨力）
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "testsrc=size=320x240:rate=10:duration=0.1" -frames:v 1 \
    -c:v libx264 -pix_fmt yuv420p -x264-params "keyint=1:bframes=0:repeat-headers=1" \
    -f h264 "$b/stream.h264" || die_env "ffmpeg 生成裸流失败"
  [ -s "$b/stream.h264" ] || die_env "裸流是空的: $b/stream.h264"
  base64 -w0 "$b/stream.h264" > "$b/stream.b64" || die_env "base64 失败"
  local nals
  nals="$(python3 - "$b/stream.h264" <<'PY'
import sys
d = open(sys.argv[1], 'rb').read()
i, types = 0, []
while True:
    j = d.find(b'\x00\x00\x01', i)
    if j < 0:
        break
    if j + 3 < len(d):
        types.append(d[j + 3] & 0x1f)
    i = j + 3
print(' '.join(str(t) for t in types))
PY
)"
  printf '%s\n' "$nals" > "$b/nal-types.txt"
  log "裸流 $b/stream.h264（$(stat -c%s "$b/stream.h264") B，NAL types: $nals）"
}

gen_probe_data() { # $1 = decode|no-decode|aosp   $2 = 输出目录
  local variant="$1" dir="$2"
  local flag=false flip=true
  case "$variant" in
    decode|aosp) flag=true ;;
    no-decode) flag=false ;;
    *) die_env "未知变体 $variant（只认 decode | no-decode | aosp）" ;;
  esac
  [ "$variant" = aosp ] && flip=false
  mkdir -p "$dir" || die_env "建不了 $dir"
  {
    echo "package com.example.atlmediacodecprobe;"
    echo ""
    echo "final class ProbeData {"
    echo "	static final boolean DECODE = $flag;"
    # FLIP=true = 探针自己 flip（decode 臂）；false = AOSP 惯用写法、不 flip（aosp 臂）
    echo "	static final boolean FLIP = $flip;"
    echo "	static final String CODEC_NAME = \"h264\";"
    printf '	static final String STREAM_B64 = ""'
    # 常量池字面量上限 65535 B，按 8000 B 切块拼接（javac 会把相邻常量折叠，不用管）
    split -b 8000 -d -a 3 "$OUT/build/stream.b64" "$OUT/build/chunk."
    local first=1 c
    for c in "$OUT"/build/chunk.*; do
      if [ "$first" = 1 ]; then
        first=0
        printf '\n\t\t+ "%s"' "$(cat "$c")"
      else
        printf '\n\t\t+ "%s"' "$(cat "$c")"
      fi
    done
    printf ';\n}\n'
  } > "$dir/ProbeData.java" || die_env "写 ProbeData.java 失败"
  rm -f "$OUT"/build/chunk.*
}

build_variant() { # $1 = decode|no-decode|aosp；stdout = apk 路径
  local variant="$1"
  local work="$OUT/build/$variant"
  mkdir -p "$work/classes" || die_env "建不了 $work/classes"
  command -v javac >/dev/null || die_env "缺 javac"
  [ -x "$BUILD_TOOLS/d8" ] || die_env "缺 $BUILD_TOOLS/d8（Android SDK build-tools）"
  [ -x "$BUILD_TOOLS/aapt2" ] || die_env "缺 $BUILD_TOOLS/aapt2"
  [ -f "$PLATFORM_JAR" ] || die_env "缺 $PLATFORM_JAR（android.jar 存根）"

  gen_probe_data "$variant" "$work/src/gen/com/example/atlmediacodecprobe"
  javac -nowarn -source 8 -target 8 -bootclasspath "$PLATFORM_JAR" \
    -d "$work/classes" \
    "$PROBE_DIR/java/com/example/atlmediacodecprobe/MediaCodecProbeActivity.java" \
    "$work/src/gen/com/example/atlmediacodecprobe/ProbeData.java" \
    > "$work/javac.log" 2>&1 || { sed 's/^/  /' "$work/javac.log" >&2; die_env "javac 失败（$variant）"; }

  mkdir -p "$work/dex" || die_env "建不了 $work/dex"
  "$BUILD_TOOLS/d8" --min-api 19 --lib "$PLATFORM_JAR" --output "$work/dex" \
    $(find "$work/classes" -name '*.class') > "$work/d8.log" 2>&1 \
    || { sed 's/^/  /' "$work/d8.log" >&2; die_env "d8 失败（$variant）"; }
  [ -s "$work/dex/classes.dex" ] || die_env "d8 没产出 classes.dex（$variant）"

  "$BUILD_TOOLS/aapt2" link -o "$work/base.apk" --manifest "$PROBE_DIR/AndroidManifest.xml" \
    -I "$PLATFORM_JAR" > "$work/aapt2.log" 2>&1 \
    || { sed 's/^/  /' "$work/aapt2.log" >&2; die_env "aapt2 link 失败（$variant）"; }

  local apk="$OUT/atl-mediacodec-probe-$variant.apk"
  cp "$work/base.apk" "$apk" || die_env "拷 base.apk 失败"
  ( cd "$work/dex" && zip -q -X "$apk" classes.dex ) || die_env "zip 注入 classes.dex 失败（$variant）"
  command -v unzip >/dev/null && unzip -Z1 "$apk" | grep -qx 'classes.dex' || die_env "APK 里没有 classes.dex"
  printf '%s' "$apk"
}

do_build() {
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  gen_stream
  local arm apks="" a
  for arm in $ARMS; do
    apks="$apks $(build_variant "$arm")" || exit 2
  done
  {
    printf '# 探针 APK（%s 构建，sha256）\n' "$UTC_DATE"
    for a in $apks; do
      printf '%s  %s\n' "$(sha256sum "$a" | cut -d' ' -f1)" "$(basename "$a")"
    done
  } > "$OUT/probe-apks.sha256"
  log "APK: $(for a in $apks; do basename "$a"; done | tr '\n' ' ')（sha256 见 $OUT/probe-apks.sha256）"
  cp -f "$OUT/build/stream.h264" "$OUT/stream.h264" 2>/dev/null || true
  printf '%s\n' $apks
}

# ---------- 运行：atl-run 跑探针 + 并发抓窗口像素 → verdict_of ----------
capture_loop() { # $1 = 目录 $2 = 抓取秒点列表
  local dir="$1" pts="$2" t colors best=0 ppm cap bin
  local t0 now wait_s
  bin="$OUT/bin/xwin_capture"
  mkdir -p "$dir"
  t0="$(date +%s)"
  for t in $pts; do
    # 秒点是**相对起跑的真实时刻**：必须真睡到点。原先只当标签 ⇒ 四个点在同一秒内跑完，
    # 那时 APK 的窗口还没建 ⇒ xwin_capture 全报 not found、colors 恒 0（判据自伤，2026-12-14 实测
    # 四份 capture-*.log 的 mtime 跨度只有 91 ms）。
    now="$(date +%s)"; wait_s=$((t - (now - t0)))
    [ "$wait_s" -gt 0 ] && sleep "$wait_s"
    ppm="$dir/window-$t.ppm"
    if timeout -k 5 30 vscreen exec "$PROFILE" -- "$bin" "$(vs_display)" "@any" "$ppm" > "$dir/capture-$t.log" 2>&1; then
      colors="$(pixels_colors "$ppm")"
    else
      colors=0
    fi
    printf '%s\t%s\n' "$t" "$colors" >> "$dir/capture.tsv"
    [ "${colors:-0}" -gt "$best" ] && best="$colors"
  done
  printf '%s\n' "$best"
}

# ---------- APK 配套与证据保全 ----------
APK_SHA=""
verify_apk_sha() { # $1 = apk 路径；成功时设 APK_SHA；rc=2 = 算不出 sha / 清单缺该 APK / 与实际不符
  local apk="$1" manifest="$OUT/probe-apks.sha256" want
  APK_SHA="$(sha256sum "$apk" 2>/dev/null | cut -d' ' -f1)"
  [ -n "$APK_SHA" ] || { log "算不出 $(basename "$apk") 的 sha256"; return 2; }
  [ -f "$manifest" ] || { log "缺 $manifest（APK 与清单不配套 ⇒ 先 --build）；实际 sha256=$APK_SHA"; return 2; }
  want="$(awk -v b="$(basename "$apk")" '$2 == b { print $1; exit }' "$manifest")"
  [ -n "$want" ] || { log "清单 $manifest 里没有 $(basename "$apk")（先 --build）；实际 sha256=$APK_SHA"; return 2; }
  if [ "$want" != "$APK_SHA" ]; then
    log "陈旧 APK: $(basename "$apk") 实际 sha256=$APK_SHA ≠ 清单 $want（APK 未随源码重建 ⇒ 重跑 --build，不用陈旧件出判据）"
    return 2
  fi
  return 0
}

archive_prev_fail() { # $1 = arm；上一轮同一 rundir 判 FAIL ⇒ 重写前先另存 run-<arm>-fail-<UTC ts>/
  local arm="$1"
  local rundir="$OUT/run-$arm" ts dest n=1
  [ -d "$rundir" ] || return 0
  [ "$(sed -n 's/^verdict=//p' "$rundir/verdict.txt" 2>/dev/null)" = FAIL ] || return 0
  # ts 取失败轮 verdict.txt 的 mtime（= 那一轮的产物时刻），读不到才退回当前时刻
  ts="$(date -u -r "$rundir/verdict.txt" +%Y%m%dT%H%M%SZ 2>/dev/null)"
  [ -n "$ts" ] || ts="$(date -u +%Y%m%dT%H%M%SZ)"
  dest="$OUT/run-$arm-fail-$ts"
  while [ -e "$dest" ]; do n=$((n + 1)); dest="$OUT/run-$arm-fail-$ts-$n"; done
  mv "$rundir" "$dest" || { log "另存 FAIL 轮失败: $rundir → $dest（本轮仍继续）"; return 0; }
  log "上一轮 $arm 判 FAIL：失败证据已另存 $dest（不再被本轮覆盖）"
}

run_one() { # $1 = arm 标签（decode|no-decode|aosp）
  local arm="$1"
  local apk="$OUT/atl-mediacodec-probe-$arm.apk"
  local rundir="$OUT/run-$arm"
  [ -f "$apk" ] || { log "缺 APK: $apk（先 --build）"; return 2; }
  # --run 不重建 APK ⇒ 必须先证 APK 与 probe-apks.sha256 配套，否则陈旧件会静默出判据
  verify_apk_sha "$apk" || return 2
  command -v vscreen >/dev/null || die_env "找不到 vscreen（无头显示入口）"
  local bin; bin="$(build_capture)" || return 2

  archive_prev_fail "$arm"
  rm -rf "$rundir"; mkdir -p "$rundir" || die_env "建不了 $rundir"
  log "跑 $arm（profile=$PROFILE, timeout=${TIMEOUT}s）→ $rundir"
  ( ATL_PREFIX="$ATL_PREFIX" timeout -k 10 $((TIMEOUT + 60)) \
      bash "$REPO_ROOT/atl/runtime/scripts/atl-run.sh" -t "$TIMEOUT" -o "$rundir" "$apk" \
      > "$rundir/atl-run.out" 2>&1 ) &
  local run_pid=$!
  local colors
  colors="$(capture_loop "$rundir/pixels" "8 14 20 26")"
  wait "$run_pid" 2>/dev/null
  local run_rc=$?

  local logf; logf="$(find "$rundir" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
  [ -n "$logf" ] || logf="$rundir/atl-run.out"
  local verdict reason detail
  IFS=$'\t' read -r verdict reason detail <<<"$(verdict_of "$logf" "$colors" "$arm")"
  local runner; runner="$(find "$rundir" -name verdict.txt 2>/dev/null | head -1)"
  {
    printf 'arm=%s\n' "$arm"
    printf 'verdict=%s\n' "$verdict"
    printf 'reason=%s\n' "$reason"
    printf 'detail=%s\n' "$detail"
    printf 'capture_colors_max=%s\n' "$colors"
    printf 'first_frame_ms=%s\n' "$(LC_ALL=C grep -aoE '^PROBE first_frame_ms=[0-9]+' "$logf" 2>/dev/null | tail -1 | cut -d= -f2)"
    printf 'first_frame_ms_semantics=单帧解码/出队耗时上界（t0 在 codec.start() 之后取；不含 App 启动/Surface attach），非首帧时延\n'
    printf 'apk_sha256=%s\n' "$APK_SHA"
    printf 'atl_prefix=%s\n' "${ATL_PREFIX:-<unset>}"
    printf 'atl_run_rc=%s\n' "$run_rc"
    printf 'atl_run_log=%s\n' "$logf"
    [ -n "$runner" ] && sed 's/^/atl-run-verdict: /' "$runner"
  } > "$rundir/verdict.txt"
  log "$arm → $verdict/$reason（$detail；colors=$colors）"
  [ "$verdict" = PASS ]
}

do_run() {
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  local arm rc_arm envfail=0 anyfail=0
  for arm in $ARMS; do
    run_one "$arm"; rc_arm=$?
    [ "$rc_arm" -ge 2 ] && envfail=1
    [ "$rc_arm" = 1 ] && anyfail=1
  done
  {
    printf 'criterion\tmedia-codec-decode-visibility\n'
    printf 'first_frame_max_ms\t%s\n' "$FIRST_FRAME_MAX_MS"
    # 这一行卡的阈值读的是探针 first_frame_ms = 单帧解码/出队耗时上限，不是首帧时延（见 verdict.txt 同名字段）
    printf 'first_frame_max_ms_semantics\t单帧解码/出队耗时上界（t0=codec.start() 之后；不含 App 启动/Surface attach），非首帧时延\n'
    printf 'min_colors\t%s\n' "$MIN_COLORS"
    printf 'arms\t%s\n' "$ARMS"
    # 默认两臂的旧键名保持不变（已落盘读数与报告靠它）；每个跑的臂另有一行 arm_<名>
    printf 'decode\t%s\n' "$(sed -n 's/^verdict=//p' "$OUT/run-decode/verdict.txt" 2>/dev/null)"
    printf 'decode_apk_sha256\t%s\n' "$(sed -n 's/^apk_sha256=//p' "$OUT/run-decode/verdict.txt" 2>/dev/null)"
    printf 'negative_control\t%s\n' "$(sed -n 's/^verdict=//p' "$OUT/run-no-decode/verdict.txt" 2>/dev/null)"
    printf 'negative_control_apk_sha256\t%s\n' "$(sed -n 's/^apk_sha256=//p' "$OUT/run-no-decode/verdict.txt" 2>/dev/null)"
    for arm in $ARMS; do
      printf 'arm_%s\t%s\n' "$arm" "$(sed -n 's/^verdict=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)"
      printf 'arm_%s_atl_prefix\t%s\n' "$arm" "$(sed -n 's/^atl_prefix=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)"
      printf 'arm_%s_apk_sha256\t%s\n' "$arm" "$(sed -n 's/^apk_sha256=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)"
    done
  } > "$OUT/summary.tsv"
  cat "$OUT/summary.tsv"
  if [ "$envfail" = 1 ]; then
    log "环境不可用（臂 $ARMS；APK 陈旧或缺件，未产出判据）"
    return 2
  fi
  if [ "$anyfail" = 0 ]; then
    log "判据 PASS（跑的臂 $ARMS 都符合契约）"
    return 0
  fi
  log "判据 FAIL（跑的臂 $ARMS 里有不符合契约的；读数见 $OUT）"
  return 1
}

# ---------- 自检（全离线；阴性控制必须红） ----------
self_test() {
  local tmp n_pass=0 n_fail=0 fails=""
  tmp="$(mktemp -d)" || die_env "建不了临时目录"
  chk() { # $1=名字 $2=期望 $3=实际
    if [ "$2" = "$3" ]; then n_pass=$((n_pass + 1)); printf '  PASS  %-28s %s\n' "$1" "$3"
    else n_fail=$((n_fail + 1)); fails="$fails $1"; printf '  FAIL  %-28s 期望=%s 实际=%s\n' "$1" "$2" "$3"; fi
  }
  printf 'PROBE first_frame_ms=1200 size=8\nPROBE rendered frame#1\n' > "$tmp/good.log"
  printf 'PROBE first_frame_ms=9000 size=8\n' > "$tmp/slow.log"
  printf 'PROBE codec_started\nPROBE FAIL no_frame_in_20s\n' > "$tmp/fail.log"
  printf 'PROBE stream_bytes=10\n' > "$tmp/noframe.log"
  printf 'PROBE first_frame_ms=800 size=8\njava.lang.UnsatisfiedLinkError: dlopen failed\n' > "$tmp/ule.log"
  printf 'PROBE mode=no-decode (negative control): MediaCodec not called\n' > "$tmp/negctl.log"

  # 合成色数：显式给 12，测的是函数逻辑，不是默认阈值（默认看上面的标定）
  FIRST_FRAME_MAX_MS=5000 MIN_COLORS=12
  chk "good+colors=400"      "PASS	decode-ok"        "$(verdict_of "$tmp/good.log" 400 decode | cut -f1-2)"
  chk "good+colors=1(空白)"  "FAIL	blank-window"     "$(verdict_of "$tmp/good.log" 1 decode | cut -f1-2)"
  chk "slow(9000>5000)"      "FAIL	slow-first-frame" "$(verdict_of "$tmp/slow.log" 400 decode | cut -f1-2)"
  chk "probe-fail"           "FAIL	probe-fail"       "$(verdict_of "$tmp/fail.log" 400 decode | cut -f1-2)"
  chk "no-first-frame"       "FAIL	no-first-frame"   "$(verdict_of "$tmp/noframe.log" 400 decode | cut -f1-2)"
  chk "ule"                  "FAIL	media-ule"        "$(verdict_of "$tmp/ule.log" 400 decode | cut -f1-2)"
  chk "negctl(空白/无帧)"     "PASS	negative-control-ok" "$(verdict_of "$tmp/negctl.log" 1 no-decode | cut -f1-2)"
  chk "negctl 有像素⇒自证"    "FAIL	criterion-vacuous"   "$(verdict_of "$tmp/negctl.log" 400 no-decode | cut -f1-2)"
  chk "negctl 出帧⇒自证"      "FAIL	criterion-vacuous"   "$(verdict_of "$tmp/good.log" 1 no-decode | cut -f1-2)"
  # 阈值可覆盖：把 N 收到 1000，同一份 good.log 必须转红（证明判据读的是参数，不是写死的绿）
  chk "N=1000 时 good 转红"  "FAIL	slow-first-frame" "$(FIRST_FRAME_MAX_MS=1000 verdict_of "$tmp/good.log" 400 decode | cut -f1-2)"
  chk "MIN_COLORS=500 转红"  "FAIL	blank-window"     "$(MIN_COLORS=500 verdict_of "$tmp/good.log" 400 decode | cut -f1-2)"

  # 环境阴性：APK 与 probe-apks.sha256 不配套时必须 rc=2（陈旧 APK 不许静默出判据）
  local rc=0
  printf 'not-an-apk\n' > "$tmp/atl-mediacodec-probe-decode.apk"
  printf 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef  atl-mediacodec-probe-decode.apk\n' \
    > "$tmp/probe-apks.sha256"
  ( OUT="$tmp" ; run_one decode ) > "$tmp/run_one_sha.log" 2>&1 || rc=$?
  chk "APK sha 不符⇒rc=2"   "2" "$rc"
  rm -f "$tmp/atl-mediacodec-probe-decode.apk" "$tmp/probe-apks.sha256"

  # 环境阴性：APK 不存在时 run_one 必须 rc=2（不产出判据，而不是假绿）
  rc=0
  ( OUT="$tmp" ; run_one decode ) > "$tmp/run_one.log" 2>&1 || rc=$?
  chk "APK 缺失⇒rc=2"        "2" "$rc"

  rm -rf "$tmp"
  local total=$((n_pass + n_fail))
  if [ "$n_fail" -eq 0 ]; then
    echo "SELF-TEST PASS: $n_pass/$total 对照符合契约（9 条判据对照 + 2 条阈值可覆盖真值 + 1 条 APK sha 配套 + 1 条存在性阴性）"
    return 0
  fi
  echo "SELF-TEST FAIL: $n_pass/$total 通过；不符:$fails（rc=1）"
  return 1
}

# ---------- 主 ----------
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -o|--out) OUT="${2:?--out 需要值}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    --first-frame-max-ms) FIRST_FRAME_MAX_MS="${2:?--first-frame-max-ms 需要值}"; shift 2 ;;
    --min-colors) MIN_COLORS="${2:?--min-colors 需要值}"; shift 2 ;;
    --atl-prefix) ATL_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
    --arms) ARMS="${2:?--arms 需要值}"; shift 2 ;;
    --build) DO_BUILD=1; shift ;;
    --run) DO_RUN=1; shift ;;
    --all) DO_BUILD=1; DO_RUN=1; shift ;;
    --self-test) DO_SELF_TEST=1; shift ;;
    --keep) shift ;;
    *) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

if [ "$DO_SELF_TEST" = 1 ]; then self_test; exit $?; fi
[ "$DO_BUILD" = 1 ] && { do_build >/dev/null || exit 2; }
if [ "$DO_RUN" = 1 ]; then do_run; exit $?; fi
[ "$DO_BUILD" = 1 ] && exit 0
echo "[usage] 什么都没有做（--build / --run / --all / --self-test 选一个）" >&2
exit 2
