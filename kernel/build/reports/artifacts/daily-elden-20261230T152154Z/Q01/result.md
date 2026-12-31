# Q01 10/10

elden-20261230T152154Z · vk216 · [成品身份](../B01/identity.tsv) · [本次重放与编译复核](../recheck.txt) · 无真机 boot_id（主机项）。

[复跑](replay-commands.sh) rc=0，[十臂](matrix.tsv) 核 UTS 和串口，4/4 全链，guard 5/5，separate 注册，NEG 先 invalid magic 后 Oops（16 条不是 16 个实验），kdump 正负 671088640/0。bootconfig 19 bytes 3 nodes。仅 virt，外设、功耗、真实启动需上机。
