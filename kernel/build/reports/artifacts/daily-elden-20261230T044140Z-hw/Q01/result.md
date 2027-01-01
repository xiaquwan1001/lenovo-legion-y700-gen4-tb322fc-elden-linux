# Q01 10/10 · 同输入复跑

[原验收命令](../../daily-elden-20261230T044140Z/Q01/replay-commands.sh)核原 SHA 后以原 RUN 和新临时目录复跑 rc=0。IMAGE、NEG、SLIM 与[现场身份](../B01/identity.tsv)逐字一致，虚机不使用传输包。[逐臂实测](matrix.tsv) SHA-256 4f743b6215b0f415e1148caee63de33968e364e8ff8511249a5b711dc771d023：[全链](replay.txt) 4/4，重叠拒绝 5/5，非重叠正常注册，NEG invalid magic 后 panic，kdump 预留 671088640/0。检查了每份串口 UTS 和计数，未代替真机验证。
