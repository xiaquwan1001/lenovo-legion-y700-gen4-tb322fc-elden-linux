#!/bin/bash
# 一键复跑第三十一轮 lane A（纯主机离线，<60 s）
set -eu
cd "$(dirname "$0")/../../.."
./fdiff/surface.sh > fdiff/surface.txt
./fdiff/calls.sh   > fdiff/calls-diff.txt
P=_RNvMs1_Cs53BvO5gIhaC_18droidloom_composerNtB5_8Composer15present_display
A=_RNvMs1_Cs53BvO5gIhaC_18droidloom_composerNtB5_8Composer22accept_display_changes
R=_RNvMCs53BvO5gIhaC_18droidloom_composerNtB2_13TaskWindowSet7reserve
for pr in "P:$P" "A:$A" "R:$R"; do k=${pr%%:*}; s=${pr#*:}
  ./fdiff/extract2.sh composer-55.dylib.so "$s" fdiff/n55-$k.s
  ./fdiff/extract2.sh composer-61.dylib.so "$s" fdiff/n61-$k.s
  printf '%s: insns %s/%s exact=%s shape=%s\n' "$k" "$(wc -l <fdiff/n55-$k.s)" "$(wc -l <fdiff/n61-$k.s)" \
    "$(diff fdiff/n55-$k.s fdiff/n61-$k.s | grep -c '^[<>]')" \
    "$(diff <(sed -E 's/#(0x[0-9a-f]+|[0-9]+)/#N/g' fdiff/n55-$k.s) <(sed -E 's/#(0x[0-9a-f]+|[0-9]+)/#N/g' fdiff/n61-$k.s) | grep -c '^[<>]')"
done
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only static disassembly diff（不碰设备/无 Linux 面板）\n'
