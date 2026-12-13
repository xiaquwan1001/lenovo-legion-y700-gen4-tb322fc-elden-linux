#!/bin/bash
# fetch-aosp.sh — 拉取编译 sensors HAL 需要的 AOSP 稀疏源（只读参考，约 100 MB）
#
# 分支: android17-release（= 在役 cell 的 API 37；aidl_api 的 current = sensors V3，
#       与设备 /system/lib64/android.hardware.sensors-V3-ndk.so 一致）
# 产物: $HERE/aosp/{hw,fmq,core,base,log,native,libcxx} 七个符号链接 → /tmp/aosp-*
# 用法: ./fetch-aosp.sh [镜像]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
MIRROR=${1:-https://mirrors.tuna.tsinghua.edu.cn/git/AOSP/platform}
BR=android17-release
clone() { # <repo> <dest> <sparse dirs...>
  local repo=$1 dest=$2; shift 2
  [ -d "$dest/.git" ] && { echo "已存在 $dest"; return 0; }
  timeout 900 git clone --depth 1 --filter=blob:none --sparse -b "$BR" "$MIRROR/$repo" "$dest"
  ( cd "$dest" && timeout 600 git sparse-checkout set "$@" )
}
clone hardware/interfaces /tmp/hwi-sensors sensors/aidl common/aidl common/fmq/aidl
clone prebuilts/build-tools /tmp/bt-pre linux-x86/bin linux-x86/lib64
clone system/libfmq /tmp/aosp-fmq include base
clone system/core /tmp/aosp-core libcutils/include libutils/include libutils/binder/include libsystem/include
clone system/libbase /tmp/aosp-base include
clone system/logging /tmp/aosp-log liblog/include
clone frameworks/native /tmp/aosp-native libs/binder/include \
      libs/binder/ndk/include_ndk libs/binder/ndk/include_platform libs/binder/ndk/include_cpp
clone external/libcxx /tmp/aosp-libcxx include src/support
mkdir -p "$HERE/aosp"
ln -sfn /tmp/aosp-fmq      "$HERE/aosp/fmq"
ln -sfn /tmp/aosp-core     "$HERE/aosp/core"
ln -sfn /tmp/aosp-base     "$HERE/aosp/base"
ln -sfn /tmp/aosp-log      "$HERE/aosp/log"
ln -sfn /tmp/aosp-native   "$HERE/aosp/native"
ln -sfn /tmp/aosp-libcxx   "$HERE/aosp/libcxx"
echo "OK：AIDL 源在 /tmp/hwi-sensors，编译器 /tmp/bt-pre/linux-x86/bin/aidl"
