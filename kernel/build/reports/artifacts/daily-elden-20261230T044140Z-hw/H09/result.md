# H09 48/48 · 真机窗口前隔离复测

[执行器](window.sh) SHA-256 `467bbe50fc9ca59f4a0d6ba2fe5a6113124e37216a0a1599dfe7f2469d384568`。原判据忽略大小写匹配 BUG 和 fault，误报正常的 printk: debug: 与 iommu: Default。增加单词边界，仍拦截 BUG:、WARNING: 和 SMMU context fault。其余行为同[接口](../../daily-elden-20261230T044140Z/H09/interface.md)。UI 探针是[宿主交叉编译版本](../../daily-elden-20261230T044140Z/parent/review.md)，本轮 --build-only 再核 ELF AArch64 静态，无平板编译。

bash -n 与 TASK=H09 RUN=elden-20261230T044140Z-hw bash run-mock.sh 返回 0。[48 路](mock.tsv) SHA-256 d8463c403daa161140767efec4406b9ee5a0723720d74191681569a8423da207；原 46 行逐字一致，新增 2 路错误均拒绝，0 真实客户端。只验执行器，未上机。
