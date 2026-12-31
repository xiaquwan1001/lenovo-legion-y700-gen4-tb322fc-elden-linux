# 板级供电

- [USB 转接器、UFS 四路输入与 S4G](reports/rails-decision-20270101.md) · [生产核逐消费者读数](reports/artifacts/rails-20270101/votes.tsv) · [仅补 PMIH0108 两路输入的对照](patches/0001-elden-pmih0108-supplies.patch)
- [WL2868C 相机电源输入](reports/wl2868c-input-rails-20261216.md)：未证实各组 VIN 的物理来源，保留占位。

[快照重放](scripts/rails.py)和[反例](scripts/test-rails.py)只需 Python；[设备树对照](scripts/rail_trees.py)另需固定源码或原厂包。只读采集走[租约入口](scripts/collect-rails.sh)，不要单独运行[设备探针](scripts/read-rails.sh)。不从总计数推断消费者，也不通过关电试探共享轨。
