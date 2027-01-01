# B02 5/5 · 真机窗口复验

[清单](modules.txt) SHA-256 c75eea8396bed10c6eae4ff2c0b746bbccc216a995abb494dcbd0cd7e6fe0b28。新包 tar -tzf 与原顺序一致；逐件回读 ELF 和 modinfo 的 name、vermagic、depends 与[审计表](../../daily-elden-20261230T044140Z/B02/module-audit.tsv) 1522/1522 相等，1033 条依赖无缺失或环。

[成品](../B01/identity.tsv)解包三件 cmp、cmdline、DT 152 项与原一致；check-elden-daily-image.py 对 vk214、vk215 及 libfdt 单改 chip ID、zap、touch 三项重新执行，rc=1/0/1/1/1，失败行数 9/0/1/1/1，五件 SHA 及逐行原文与[原始五臂](../../daily-elden-20261230T044140Z/B02/negative.tsv)一致。未上机。
