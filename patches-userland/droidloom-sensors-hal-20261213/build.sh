#!/bin/bash
# build.sh — 交叉编译 droidloom cell 的 AIDL Sensors HAL（V3）
#
# 形状: AOSP android17-release 的 hardware/interfaces/sensors/aidl/default 参考实现
#       + 本地 hardware_legacy/power.h shim（no-op wake lock）
#       + AIDL 生成源码（--lang=ndk）静态编入 ⇒ 不依赖 /system 的 interface .so
# 目标: aarch64 Android 35（在役 cell = API 37 / droidloom 61 镜像，libbinder_ndk 为 LLNDK）
# 运行时依赖: libbinder_ndk(LLNDK) + libfmq/liblog(需随镜像补) + vendor 自带 libbase/libutils/libcutils/libc++
# 用法: ./build.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
NDK=${NDK:-$HOME/android-dev/sdk/ndk/28.2.13676358}
CXX=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android35-clang++
API=35
OUT=${OUT:-$HERE/out}
OBJ=$OUT/obj
SYS=$HERE/sysroot
LIBCXX=${LIBCXX:-/tmp/aosp-libcxx/include}
AIDL_H=$HERE/gen-aidl
AIDL_SRC=$HERE/gen-aidl-src
[ -x "$CXX" ] || { echo "缺 clang++: $CXX" >&2; exit 1; }

INC="-I$AIDL_H -I$HERE/include -I$HERE/libcxx
 -I$HERE/aosp/fmq/include -I$HERE/aosp/fmq/base -I$HERE/aosp/core/libcutils/include
 -I$HERE/aosp/core/libutils/include -I$HERE/aosp/core/libutils/binder/include
 -I$HERE/aosp/base/include -I$HERE/aosp/log/liblog/include
 -I$HERE/aosp/native/libs/binder/ndk/include_cpp -I$HERE/aosp/native/libs/binder/ndk/include_ndk
 -I$HERE/aosp/native/libs/binder/ndk/include_platform"

CFLAGS="--target=aarch64-linux-android$API -std=gnu++17 -O2 -fPIE -pie -fno-exceptions -fno-rtti
 -Wno-deprecated-declarations -DANDROID -D_LIBCPP_ABI_VERSION=1 -D_LIBCPP_ABI_NAMESPACE=__1
 -nostdinc++ -isystem $LIBCXX"

rm -rf "$OBJ"; mkdir -p "$OBJ"
for s in "$HERE"/src/main.cpp "$HERE"/src/Sensors.cpp "$HERE"/src/Sensor.cpp; do
  $CXX $CFLAGS $INC -c "$s" -o "$OBJ/$(basename "${s%.cpp}").o"
done
for s in $(find "$AIDL_SRC" -name '*.cpp' | LC_ALL=C sort); do
  $CXX $CFLAGS $INC -c "$s" -o "$OBJ/aidl_$(echo "$s" | tr '/' '_').o"
done

LIBS="-L$SYS -lbinder_ndk -lfmq -lbase -lutils -lcutils -llog -lc++ -ldl -lm -lc"
$CXX $CFLAGS "$OBJ"/*.o $LIBS -Wl,--allow-shlib-undefined \
  -Wl,-rpath,/vendor/lib64:/system/lib64 -o "$OUT/android.hardware.sensors-service"
file "$OUT/android.hardware.sensors-service"
echo "=== NEEDED ==="
readelf -d "$OUT/android.hardware.sensors-service" | grep NEEDED
echo "=== 导出的 descriptor ==="
grep -ac "android.hardware.sensors.ISensors" "$OUT/android.hardware.sensors-service"
echo BUILD_OK
