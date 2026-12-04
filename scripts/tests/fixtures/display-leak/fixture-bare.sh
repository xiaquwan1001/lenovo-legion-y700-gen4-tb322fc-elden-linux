#!/bin/bash
# fixture-bare.sh — §45 阴性控制夹具：**裸跑** ATL（PITFALLS #833 的真实形状）。
#
# 期望判决 = 红。`scripts/doctor/45-user-display-leak.py` 的 B2 必须在本文件里抓到
# `$ATL_PREFIX/bin/android-translation-layer` 这条命令位（同行 ±3 行没有 vscreen /
# env -u WAYLAND_DISPLAY / unset / xvfb-run）。
#
# 这是一份**文本夹具**，不要执行它：执行就等于在用户会话上建窗（正是 #833 的事故）。
# 唯一入口是虚拟屏：vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY <cmd>
# （正确形状见同目录 fixture-wrapped.sh）
ATL_PREFIX=${ATL_PREFIX:-$HOME/.local/atl-20261204}
APK=${1:?usage: fixture-bare.sh <apk>}
timeout -k 5 40 "$ATL_PREFIX/bin/android-translation-layer" "$APK"
