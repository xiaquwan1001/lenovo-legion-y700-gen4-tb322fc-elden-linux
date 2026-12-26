#!/usr/bin/env bash
# T105 ATL P0 自编链（2026-12-04，lane D）
# 用法: atl-p0-build.sh [--step 1..4|5]   （无 --step = 全跑 1→5）
# 每步日志: device/out/atl-20261204/logs/step<N>-*.log
# 产物前缀: ~/.local/atl-20261204 （不入系统路径）
# ATL_P0_DRYRUN=1 = 离线接缝：每步只打印将执行的命令（[dry-run] 前缀）就成功返回，
#                   不克隆/不编译/不安装/不写前缀（判据同样跳过）。
set -euo pipefail

DATE=20261204
PREFIX="$HOME/.local/atl-$DATE"
OUT="device/out/atl-$DATE"
LOGS="$OUT/logs"
SLOT=y700-elden:T105-p0
WORK="$OUT/src"
JOBS=8

export WORK PREFIX JOBS ATL_PKGROOT ATL_PKGROOT_INC OUT
DRYRUN="${ATL_P0_DRYRUN:-0}"
[ "$DRYRUN" = 1 ] || mkdir -p "$LOGS" "$WORK"
cd "$(dirname "$0")/../../.."

log() { echo "[$(date -Is)] $*"; }

# 每步公共包装: run_step <n> <名字> <命令...>
run_step() {
  local n="$1" name="$2"; shift 2
  local lf="$LOGS/step$n-$name.log"
  if [ "$DRYRUN" = 1 ]; then
    printf '[dry-run] step %s (%s):' "$n" "$name"; printf ' %q' "$@"; echo
    return 0
  fi
  log "step $n ($name) 开始，日志 $lf"
  if "$@" >"$lf" 2>&1; then
    log "step $n ($name) rc=0"
  else
    local rc=$?
    log "step $n ($name) 失败 rc=$rc（见 $lf）"
    return $rc
  fi
}

# libunwind-dev 以 dpkg-deb 解包进前缀内 pkgroot（不 apt install，不入系统路径），
# meson 经 PKG_CONFIG_PATH / c(cpp)_(link_)args 指到它。
ATL_PKGROOT="$PREFIX/pkgroot/usr/lib/x86_64-linux-gnu"
ATL_PKGROOT_INC="$PREFIX/pkgroot/usr/include/x86_64-linux-gnu"

step1_wolfssl() {
  local W="$WORK/wolfssl"
  if [ ! -d "$W/.git" ]; then
    run_step 1 wolfssl-clone timeout -k 60 1800 \
      git clone --depth 1 --branch v5.8.2-stable \
      https://github.com/wolfSSL/wolfssl.git "$W" || return $?
  fi
  run_step 1 wolfssl-build bash -ec '
    W="$WORK/wolfssl"; cd "$W"
    [ -f configure ] || autoreconf -i
    ./configure --prefix="$PREFIX" --enable-jni
    make -j"$JOBS"; make install' || return $?
  if [ "$DRYRUN" = 1 ]; then return 0; fi
  grep -q '^#define WOLFSSL_JNI' "$PREFIX/include/wolfssl/options.h" || {
    log "step1 判据失败: options.h 无 WOLFSSL_JNI"; return 1; }
  log "step1 判据: $(grep '^#define WOLFSSL_JNI' "$PREFIX/include/wolfssl/options.h")"
}

step2_bionic() {
  local B="$WORK/bionic_translation"
  if [ ! -d "$B/.git" ]; then
    run_step 2 bionic-clone timeout -k 60 1800 \
      git clone --depth 1 \
      https://gitlab.com/android_translation_layer/bionic_translation.git "$B" || return $?
  fi
  # libunwind-dev 只有 .so 软链; 缺 runtime(libunwind8) 时 ld 会静默改链静态库,
  # 导致 libdl_bio 带未解析的 lzma_* 符号 → 运行时 dlopen 失败。两包都要。
  run_step 2 unw-runtime bash -ec '
    P="$PREFIX/pkgroot"; mkdir -p /tmp/atl-unw8 && cd /tmp/atl-unw8
    apt-get download libunwind8
    for f in libunwind8_*.deb; do dpkg-deb -x "$f" "$P"; done
    [ -e "$P/usr/lib/x86_64-linux-gnu/libunwind.so.8.2.0" ]' || return $?
  run_step 2 bionic-build bash -ec '
    B="$WORK/bionic_translation"; cd "$B"
    if [ ! -d build ]; then
      PKG_CONFIG_PATH="$ATL_PKGROOT/pkgconfig" \
        meson setup build --prefix="$PREFIX"
      PKG_CONFIG_PATH="$ATL_PKGROOT/pkgconfig" meson configure build \
        -Dc_args="-I$ATL_PKGROOT_INC" -Dcpp_args="-I$ATL_PKGROOT_INC" \
        -Dc_link_args="-L$ATL_PKGROOT" -Dcpp_link_args="-L$ATL_PKGROOT"
    fi
    PKG_CONFIG_PATH="$ATL_PKGROOT/pkgconfig" ninja -C build install' || return $?
  if [ "$DRYRUN" = 1 ]; then return 0; fi
  find "$PREFIX" -name 'libdl_bio*' | grep -q . || {
    log "step2 判据失败: 未找到 libdl_bio"; return 1; }
  log "step2 判据: $(find "$PREFIX" -name 'libdl_bio*' | head -1)"
}
step3_art() {
  local A="$WORK/art_standalone"
  # 依赖补件: libcap-dev/libunwind-dev/python-is-python3/openjdk-25-jdk(-jre)-headless
  # 以 D1 模式 apt-get download + dpkg-deb -x 解进前缀 pkgroot（不入系统路径）
  if [ ! -x "$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64/bin/javac" ] || \
     [ ! -f "$ATL_PKGROOT/libcap.so" ] || [ ! -x "$PREFIX/pkgroot/usr/bin/python" ]; then
    run_step 3 art-deps bash -ec '
      P="$PREFIX/pkgroot"; mkdir -p /tmp/atl-d2-debs && cd /tmp/atl-d2-debs
      apt-get download libcap-dev libunwind-dev python-is-python3 \
        openjdk-25-jre-headless openjdk-25-jdk-headless
      for f in *.deb; do dpkg-deb -x "$f" "$P"; done' || return $?
  fi
  if [ ! -d "$A/.git" ]; then
    run_step 3 art-clone timeout -k 60 1800 \
      git clone --depth 1 \
      https://gitlab.com/android_translation_layer/art_standalone.git "$A" || return $?
  fi
  run_step 3 art-build bash -ec '
    # $WORK 是相对路径，必须在 cd 前先算出绝对路径（否则 mkdir/ln 落到嵌套错目录）
    A="$PWD/$WORK/art_standalone"; cd "$A"
    JAVA="$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64"
    export JAVA_HOME="$JAVA"
    export PATH="$JAVA/bin:$PREFIX/pkgroot/usr/bin:$PATH"
    export LD_LIBRARY_PATH="$JAVA/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    # libwolfssl(jni) 在 $PREFIX, libunwind/libcap 在 pkgroot; 系统包兜底
    export PKG_CONFIG_PATH="$PREFIX/lib/x86_64-linux-gnu/pkgconfig:$ATL_PKGROOT/pkgconfig:$ATL_PKGROOT/../pkgconfig:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    export ANDROID_BUILD_TOP="$A"
    # pkgroot 的 /usr/include 与 libcap 等非 multiarch 头/库走 gcc 的 CPATH/LIBRARY_PATH
    export CPATH="$PREFIX/pkgroot/usr/include:$PREFIX/include"
    # libdl_bio/libc_bio 等装在 multiarch 目录; 链接器搜索路径必须含它
    export LIBRARY_PATH="$PREFIX/lib/x86_64-linux-gnu:$PREFIX/lib:$ATL_PKGROOT"
    # dex2oat/dalvikvm 链接需要 rpath-link 找到 bio 系列; 链进 build 中间库目录（不入系统路径）
    mkdir -p "$A/out/host/linux-x86/obj/lib"
    for s in "$PREFIX"/lib/x86_64-linux-gnu/lib*_bio.so*; do ln -sfn "$s" "$A/out/host/linux-x86/obj/lib/"; done
    make -j"$JOBS" ____PREFIX="$PREFIX" ____LIBDIR=lib/x86_64-linux-gnu' || return $?
  run_step 3 art-install bash -ec '
    A="$WORK/art_standalone"; cd "$A"
    make install ____PREFIX="$PREFIX" ____LIBDIR=lib/x86_64-linux-gnu' || return $?
  if [ "$DRYRUN" = 1 ]; then return 0; fi
  # 判据: dalvikvm64 --help 有输出
  local crit
  crit=$(for b in dalvikvm64 dalvikvm; do [ -x "$PREFIX/bin/$b" ] && b="$b" break; done; \
    ANDROID_DATA=/tmp/dalvik-data \
    LD_LIBRARY_PATH="$PREFIX/lib/x86_64-linux-gnu/art:$PREFIX/lib/x86_64-linux-gnu:$PREFIX/lib/x86_64-linux-gnu/java/dex/art/natives" \
    "$PREFIX/bin/$b" --help 2>&1 | head -5) || true
  if [ -z "$crit" ]; then
    log "step3 判据失败: dalvikvm64 --help 无输出"; return 1
  fi
  log "step3 判据 dalvikvm64 --help 前几行:"
  log "$crit"
}
# 本仓自己的 ATL 源码补丁（atl/patches/atl-*）：P0 链必须带上，否则前缀里的 libandroid 少了
# `AKeyEvent_getAction` / `AInputEvent_getDeviceId` 两枚导出 ⇒ `ndk_sample_endless_tunnel` 回到
# `3-native/native_symbol`（2026-12-07 第四十七轮实测：源树打过补丁但没重编，`--help` 判据抓不到）。
# 幂等：`git apply --check` 过了才打；打不上就跳过（已被判据 `atl-wrap-repro --check` 兜住）。
apply_local_atl_patches() {
  local T="$1" p f first
  for p in "$PWD"/atl/patches/atl-*/*.patch; do
    [ -f "$p" ] || continue
    # 幂等判据必须是「内容已在」而不是「补丁还能 apply」：实测对一个已打过的树 `git apply --check`
    # 仍会成功（上下文照旧匹配）⇒ 二次打补丁会在同一文件里**重复定义函数**（2026-12-07 真踩，构建报
    # duplicate definition）。这里取补丁第一行新增内容，在它作用到的文件里 grep，命中即跳过。
    f=$(sed -n 's|^+++ b/||p' "$p" | head -1)
    first=$(sed -n '/^+[^+]/p' "$p" | head -1 | sed 's/^+//')
    if [ -n "$f" ] && [ -n "$first" ] && [ -f "$T/$f" ] && grep -Fq -- "$first" "$T/$f"; then
      log "step4 跳过本地补丁 ${p#"$PWD"/}（内容已在 $f）"
      continue
    fi
    if git -C "$T" apply --check "$p" 2>/dev/null; then
      git -C "$T" apply "$p" && log "step4 已打本地补丁 ${p#"$PWD"/}"
    else
      log "step4 跳过本地补丁 ${p#"$PWD"/}（上下文不符；判据在 atl-wrap-repro --check 与 step4 第二条判据）"
    fi
  done
}

step4_atl() {
  local T="$OUT/src/android_translation_layer"
  if [ ! -d "$T/.git" ]; then
    run_step 4 atl-clone timeout -k 60 1800 \
      git clone --depth 1 \
      https://gitlab.com/android_translation_layer/android_translation_layer.git "$T" || return $?
  fi
  if [ "$DRYRUN" = 1 ]; then echo '[dry-run] step 4 (atl-patches): git apply atl/patches/atl-*/*.patch'; else apply_local_atl_patches "$T"; fi
  # 补件: 缺的 -dev 包(libportal/libsecret/libspeechd/libopenxr/libgcrypt/libgpg-error)
  # + jni_upcall_gen 的三个 jar(asm/asm-tree/java-getopt) + jni.pc(指 pkgroot 内 JVM)
  if [ ! -f "$ATL_PKGROOT/libportal.so" ] || [ ! -f "$PREFIX/share/atl-java-tools/asm-9.8.jar" ] || [ ! -f "$PREFIX/lib/pkgconfig/jni.pc" ]; then
    run_step 4 atl-deps bash -ec '
      P="$PREFIX"; PR="$P/pkgroot"; mkdir -p /tmp/atl-d4-debs && cd /tmp/atl-d4-debs
      apt-get download libportal-dev libsecret-1-dev libspeechd-dev libopenxr-dev \
        libgcrypt20-dev libgpg-error-dev
      for f in *.deb; do dpkg-deb -x "$f" "$PR"; done
      # dev 包 pc 的 prefix=/usr 在 pkgroot 布局下指向错位, 统一改指 pkgroot
      grep -rl "^prefix=/usr$" "$PR/usr/lib/x86_64-linux-gnu/pkgconfig" \
        "$PR/usr/lib/pkgconfig" "$PR/usr/share/pkgconfig" 2>/dev/null | while read -r f; do
          sed -i "s|^prefix=/usr$|prefix=$PR/usr|" "$f"; done
      # dev 包只带 .so 上层软链, 运行时 .so.N 在宿主: 补齐软链链
      cd "$PR/usr/lib/x86_64-linux-gnu"
      for l in libsecret-1.so.0 libportal.so.1 libspeechd.so.2.6.0 \
               libgcrypt.so.20.7.0 libgpg-error.so.0.41.0; do
        [ -e "$l" ] || ln -s "/usr/lib/x86_64-linux-gnu/$l" "$l"; done
      # libspeechd.a 非 PIC, ld 会误选静态库致链接失败; 移出搜索路径
      mkdir -p "$P/share/atl-java-tools-nonpic"
      mv -f libspeechd.a libspeechd_module.a "$P/share/atl-java-tools-nonpic/" 2>/dev/null || true
      # jni.pc: meson dependency("jni"), JVM 在 pkgroot 内
      mkdir -p "$P/lib/pkgconfig"
      cat > "$P/lib/pkgconfig/jni.pc" <<EOF
prefix=$PR/usr/lib/jvm/java-25-openjdk-amd64
Name: jni
Description: Java Native Interface headers (local JVM, not system-installed)
Version: 25
Cflags: -I\${prefix}/include -I\${prefix}/include/linux
Libs:
EOF
      T="$P/share/atl-java-tools"; mkdir -p "$T"; cd "$T"
      for u in https://repo1.maven.org/maven2/org/ow2/asm/asm/9.8/asm-9.8.jar \
               https://repo1.maven.org/maven2/org/ow2/asm/asm-tree/9.8/asm-tree-9.8.jar \
               https://repo1.maven.org/maven2/gnu/getopt/java-getopt/1.0.13/java-getopt-1.0.13.jar; do
        [ -f "${u##*/}" ] || timeout -k 15 120 aria2c -x4 -s4 -q "$u"
      done
      [ -f "$T/asm-9.8.jar" ] && [ -f "$T/java-getopt-1.0.13.jar" ]' || return $?
  fi
  run_step 4 atl-build timeout -k 60 2700 bash -ec '
    T="$PWD/'"$OUT"'/src/android_translation_layer"; cd "$T"
    JVM="$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64"
    export PATH="$JVM/bin:$PREFIX/bin:$PREFIX/pkgroot/usr/bin:'"$PWD"'/'"$OUT"'/src/art_standalone/out/host/linux-x86/bin:$PATH"
    export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig:$PREFIX/lib/x86_64-linux-gnu/pkgconfig:$ATL_PKGROOT/pkgconfig:$PREFIX/pkgroot/usr/lib/pkgconfig:$PREFIX/pkgroot/usr/share/pkgconfig:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    # cc.find_library(dl_bio/c_bio) 与 -lsecret 等靠 LDFLAGS 找到前缀内库
    export LDFLAGS="-L$PREFIX/lib/x86_64-linux-gnu -L$ATL_PKGROOT"
    # pkgroot 的 openxr 头(无系统 -dev)靠 c_args 兜底
    if [ ! -d build ]; then
      TOOL="$PREFIX/share/atl-java-tools" meson setup build --prefix="$PREFIX" \
        -Dc_args="-I$PREFIX/pkgroot/usr/include" -Dcpp_args="-I$PREFIX/pkgroot/usr/include" \
        -Dasm_jar_path="$TOOL/asm-9.8.jar" \
        -Dasm_tree_jar_path="$TOOL/asm-tree-9.8.jar" \
        -Dgetopt_jar_path="$TOOL/java-getopt-1.0.13.jar"
    fi
    ninja -C build
    ninja -C build install' || return $?
  if [ "$DRYRUN" = 1 ]; then return 0; fi
  # 判据: android-translation-layer --help 有输出
  local crit
  crit=$(D="$PWD/$OUT/src/art_standalone/out/host/linux-x86" \
    LD_LIBRARY_PATH="$PWD/$D/lib64:$PWD/$D/lib:$PREFIX/lib:$PREFIX/lib/x86_64-linux-gnu" \
    "$PREFIX/bin/android-translation-layer" --help 2>&1 | head -5) || true
  if [ -z "$crit" ]; then
    log "step4 判据失败: android-translation-layer --help 无输出"; return 1
  fi
  log "step4 判据 android-translation-layer --help 前 5 行:"
  log "$crit"
  # 第二条判据（2026-12-07 加）：前缀里的 libandroid 要真导出那两枚访问器 —— `--help` 抓不到这个，
  # 而它决定 OpenSLES 那枚 NativeActivity 能不能起来。
  local miss
  miss=$(bash atl/runtime/scripts/atl-wrap-repro.sh --check -p "$PREFIX" 2>&1 | sed -n 's/^== 缺项 = \([0-9][0-9]*\).*/\1/p' | head -1)
  if [ "${miss:-}" = 0 ]; then
    log "step4 判据 libandroid 面: 缺项 = 0"
  else
    log "step4 判据失败: 前缀缺项 = ${miss:-?}（`atl/runtime/scripts/atl-wrap-repro.sh --check -p $PREFIX` 现查）"
    bash atl/runtime/scripts/atl-wrap-repro.sh --check -p "$PREFIX" 2>&1 | sed -n '2,6p' | sed 's/^/       /'
    return 1
  fi
}

# step 5（2026-12-07，第四十五轮 lane b）：上游 libopensles-standalone → P0 前缀的一等件。
# 定因见 atl/reports/atl-opensles-r36-20261206.md：缺的是整块 libOpenSLES.so.1，上游子项目就是它。
# 只编+装，判据复用 atl/opensles-audio/scripts/atl-opensles-install.sh（装/判在该脚本，不在这里重写）。
step5_opensles() {
  local S="$WORK/libopensles-standalone"
  local STAGE_ABS="$PWD/$OUT/opensles-stage"
  # 源树 = ATL 树内子项目；本轮已克隆（device/out/atl-20261204/src/...）就直接复用，不在才克隆
  if [ ! -d "$S/.git" ]; then
    run_step 5 opensles-clone timeout -k 60 1800 \
      git clone --depth 1 \
      https://gitlab.com/android_translation_layer/libopensles-standalone.git "$S" || return $?
  fi
  # meson 依赖 jni.pc（step4 的 atl-deps 写进 $PREFIX/lib/pkgconfig）+ sdl2/sndfile（宿主 -dev）
  run_step 5 opensles-build timeout -k 60 1800 bash -ec '
    S="$PWD/$WORK/libopensles-standalone"; cd "$S"
    export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig:$PREFIX/lib/x86_64-linux-gnu/pkgconfig:$ATL_PKGROOT/pkgconfig:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    [ -d build ] || meson setup build --prefix=/usr --libdir=lib/x86_64-linux-gnu
    ninja -C build' || return $?
  # 落到 staging（prefix=/usr + destdir ⇒ $STAGE/usr/lib/x86_64-linux-gnu/）；前缀本身由 install 脚本落
  run_step 5 opensles-stage bash -ec '
    ST="$PWD/$OUT/opensles-stage"; rm -rf "$ST"
    meson install -C "$PWD/$WORK/libopensles-standalone/build" --destdir "$ST"' || return $?

  local so
  so=$(find "$STAGE_ABS" -name 'libOpenSLES.so.1.0.1' 2>/dev/null | head -1)
  [ -n "$so" ] || so="$STAGE_ABS/usr/lib/x86_64-linux-gnu/libOpenSLES.so.1.0.1"
  if [ ! -f "$so" ] && [ "$DRYRUN" != 1 ]; then
    log "step5 判据失败: staging 里没有 libOpenSLES.so.1.0.1（见 $STAGE_ABS）"; return 1
  fi
  run_step 5 opensles-install bash atl/opensles-audio/scripts/atl-opensles-install.sh \
    --prefix "$PREFIX" --lib "$so" || return $?
  # 判据：--check rc=0 才算过（文件 + SONAME + 7/7 符号 + cfg.d 映射），不许「编过就算过」
  run_step 5 opensles-check bash atl/opensles-audio/scripts/atl-opensles-install.sh \
    --prefix "$PREFIX" --check || {
    log "step5 判据失败: atl-opensles-install.sh --check rc≠0（缺库/SONAME/符号/cfg.d 映射，见 $LOGS/step5-opensles-check.log）"
    return 1; }
}

main() {
  local steps
  if [ "${1:-}" = "--step" ]; then steps="$2"; else steps="1 2 3 4 5"; fi
  local rc=0
  for s in $steps; do
    case "$s" in
      1) step1_wolfssl || rc=$? ;;
      2) step2_bionic  || rc=$? ;;
      3) step3_art     || rc=$? ;;
      4) step4_atl     || rc=$? ;;
      5) step5_opensles || rc=$? ;;
      *) echo "未知 step: $s"; exit 90 ;;
    esac
  done
  exit $rc
}

main "$@"
