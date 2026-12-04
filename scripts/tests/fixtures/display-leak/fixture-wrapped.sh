#!/bin/bash
# fixture-wrapped.sh — §45 阳性控制夹具：同一条 ATL 命令，**套虚拟屏**。
#
# 期望判决 = 绿。B3 的隔离手段判据必须在同行 ±3 行内看到
# `vscreen exec` 与 `env -u WAYLAND_DISPLAY`，从而放行这一条。
#
# 与 fixture-bare.sh 的**唯一**差别就是隔离那两行 —— 这一对是 §45 判别力的证明：
# 如果两份都判绿 = 隔离判据恒真（门没在守）；如果两份都判红 = 放行分支失配（门会被关掉）。
#
# 同目录 README.md：本目录整体在 §45 的 ALLOW 允许清单里（夹具不当现场）。
ATL_PREFIX=${ATL_PREFIX:-$HOME/.local/atl-20261204}
APK=${1:?usage: fixture-wrapped.sh <apk>}
timeout -k 5 40 vscreen exec lob-remake -- \
    env -u WAYLAND_DISPLAY -u DISPLAY \
    "$ATL_PREFIX/bin/android-translation-layer" "$APK"
