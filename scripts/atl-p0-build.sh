#!/usr/bin/env bash
# T105 ATL P0 自编链（2026-12-04，lane D）
# 用法: atl-p0-build.sh [--step 1..4]   （无 --step = 全跑 1→4）
# 每步日志: out/atl-20261204/logs/step<N>-*.log
# 产物前缀: ~/.local/atl-20261204 （不入系统路径）
set -euo pipefail

DATE=20261204
PREFIX="$HOME/.local/atl-$DATE"
OUT="out/atl-$DATE"
LOGS="$OUT/logs"
SLOT=y700-elden:T105-p0
WORK="$OUT/src"
JOBS=8

export WORK PREFIX JOBS ATL_PKGROOT ATL_PKGROOT_INC
mkdir -p "$LOGS" "$WORK"
cd "$(dirname "$0")/.."

log() { echo "[$(date -Is)] $*"; }

# 每步公共包装: run_step <n> <名字> <命令...>
run_step() {
  local n="$1" name="$2"; shift 2
  local lf="$LOGS/step$n-$name.log"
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
    A="$WORK/art_standalone"; cd "$A"
    JAVA="$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64"
    export JAVA_HOME="$JAVA"
    export PATH="$JAVA/bin:$PREFIX/pkgroot/usr/bin:$PATH"
    export LD_LIBRARY_PATH="$JAVA/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    # libwolfssl(jni) 在 $PREFIX, libunwind/libcap 在 pkgroot; 系统包兜底
    export PKG_CONFIG_PATH="$PREFIX/lib/x86_64-linux-gnu/pkgconfig:$ATL_PKGROOT/pkgconfig:$ATL_PKGROOT/../pkgconfig:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    export ANDROID_BUILD_TOP="$A"
    # pkgroot 的 /usr/include 与 libcap 等非 multiarch 头/库走 gcc 的 CPATH/LIBRARY_PATH
    export CPATH="$PREFIX/pkgroot/usr/include:$PREFIX/include"
    export LIBRARY_PATH="$PREFIX/lib:$ATL_PKGROOT"
    # dex2oat/dalvikvm 链接需要 rpath-link 找到 bio 系列; 链进 build 中间库目录（不入系统路径）
    mkdir -p "$A/out/host/linux-x86/obj/lib"
    for s in "$PREFIX"/lib/x86_64-linux-gnu/lib*_bio.so*; do ln -sfn "$s" "$A/out/host/linux-x86/obj/lib/"; done
    make -j"$JOBS" ____PREFIX="$PREFIX" ____LIBDIR=lib/x86_64-linux-gnu' || return $?
  run_step 3 art-install bash -ec '
    A="$WORK/art_standalone"; cd "$A"
    make install ____PREFIX="$PREFIX" ____LIBDIR=lib/x86_64-linux-gnu' || return $?
  # 判据: dalvikvm64 --help 有输出
  local crit
  crit=$(ANDROID_DATA=/tmp/dalvik-data \
    LD_LIBRARY_PATH="$PREFIX/lib/x86_64-linux-gnu/art:$PREFIX/lib/x86_64-linux-gnu/java/dex/art/natives" \
    "$PREFIX/bin/dalvikvm64" --help 2>&1 | head -3) || true
  if [ -z "$crit" ]; then
    log "step3 判据失败: dalvikvm64 --help 无输出"; return 1
  fi
  log "step3 判据 dalvikvm64 --help 前几行:"
  log "$crit"
}
step4_atl()     { :; }   # D3 worker 填充

main() {
  local steps
  if [ "${1:-}" = "--step" ]; then steps="$2"; else steps="1 2 3 4"; fi
  local rc=0
  for s in $steps; do
    case "$s" in
      1) step1_wolfssl || rc=$? ;;
      2) step2_bionic  || rc=$? ;;
      3) step3_art     || rc=$? ;;
      4) step4_atl     || rc=$? ;;
      *) echo "未知 step: $s"; exit 90 ;;
    esac
  done
  exit $rc
}

main "$@"
