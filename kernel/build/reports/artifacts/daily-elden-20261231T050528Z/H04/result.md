# H04 1/1

elden-20261231T050528Z · a5148e0bf9 · [vk218](../B01/identity.tsv) · 主机，无设备 boot_id。

23 路径，原 H04 加 [PERI 诊断](../../../../../wifi-bt/patches/candidate-wcn7861-peri-timeout-diag.patch)，仅 hci_qca.c +23/-5。与上轮诊断对象 SHA 一致，WCN pwrseq 同 vk217。主机[故障注入](control.tsv) 14/14，三个短等待各有标签，未改重试、波特率、超时或供电。仅真机能判断是否复现。

[原适配](../../daily-elden-20261230T044140Z/H04/result.md) · [本轮复核与日志摘要](../recheck.txt)。
