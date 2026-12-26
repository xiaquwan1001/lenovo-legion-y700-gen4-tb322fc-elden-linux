#!/bin/bash
# build-hoststub.sh — 构建「宿主桩版」Sensors HAL（单文件实现，数据来自 /droidloom/sensors/sensors.sock）
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
NDK=${NDK:-$HOME/android-dev/sdk/ndk/28.2.13676358}
CXX=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android35-clang++
OUT=${OUT:-$HERE/out-hoststub}
SYS=$HERE/sysroot
LIBCXX=${LIBCXX:-/tmp/aosp-libcxx/include}
INC="-I$HERE/gen-aidl -I$HERE/libcxx
 -I$HERE/aosp/fmq/include -I$HERE/aosp/fmq/base -I$HERE/aosp/core/libcutils/include
 -I$HERE/aosp/core/libutils/include -I$HERE/aosp/core/libutils/binder/include
 -I$HERE/aosp/base/include -I$HERE/aosp/log/liblog/include
 -I$HERE/aosp/native/libs/binder/ndk/include_cpp -I$HERE/aosp/native/libs/binder/ndk/include_ndk
 -I$HERE/aosp/native/libs/binder/ndk/include_platform"
CFLAGS="--target=aarch64-linux-android35 -std=gnu++17 -O2 -fPIE -pie -fno-exceptions -fno-rtti
 -Wno-deprecated-declarations -DANDROID -D_LIBCPP_ABI_VERSION=1 -D_LIBCPP_ABI_NAMESPACE=__1
 -nostdinc++ -isystem $LIBCXX"
mkdir -p "$OUT/obj"
rm -f "$OUT"/obj/*.o
$CXX $CFLAGS $INC -c "$HERE/src/hoststub_main.cpp" -o "$OUT/obj/hoststub_main.o"
for s in $(find "$HERE/gen-aidl-src" -name '*.cpp' | LC_ALL=C sort); do
  $CXX $CFLAGS $INC -c "$s" -o "$OUT/obj/aidl_$(echo "$s" | tr '/' '_').o"
done
LIBS="-L$SYS -lbinder_ndk -lfmq -lbase -lutils -lcutils -llog -lc++ -ldl -lm -lc"
$CXX $CFLAGS "$OUT"/obj/*.o $LIBS -Wl,--allow-shlib-undefined \
  -Wl,-rpath,/vendor/lib64:/system/lib64 -o "$OUT/android.hardware.sensors-service"
file "$OUT/android.hardware.sensors-service"
readelf -d "$OUT/android.hardware.sensors-service" | grep NEEDED
echo BUILD_OK
