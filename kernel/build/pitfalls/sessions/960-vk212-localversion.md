# #960 生产 vk212 的 LOCALVERSION 仍写着 vk189

2027-01-01 复核：[GPU 冷却档](../../../reliability-next/gpu-thermal/reports/artifacts/gpu-bindings-20261231/vk189.tsv#L1)、[闪光灯](../../../reliability-next/flash/reports/artifacts/flash-stop-20261231/vk189.tsv#L1)、[板级供电](../../../reliability-next/board-power/reports/artifacts/rails-20270101/vk212.txt#L1)和 [Iris](../../../daily-next/media/reports/artifacts/iris-vk212-20270101/info.txt#L1) 的 UTS 均为 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。前两份记录沿用文件名中的 vk189 作构建号，误指向[旧 7.3.1 构建](../../versions/vk-registry.tsv#L300)。完整串对应[版本账 vk212](../../versions/vk-registry.tsv#L322)，纠正正文和入口，不重命名或改写原件。GPU 仍为 32/32 个绑定；灯控仍缺 io-channels。

[离线回归](../../scripts/test-vk212-snapshots.py)以四份固定样本首行核对完整 UTS 和版本账，另查两篇误标报告与其入口的构建标签。直接搜索短号还会误判含短号的路径和明确否定旧号的文字，已纳入反例。这是采集记录归属核对，不是镜像认证；同串也可能有不同构建，二进制身份仍按[载荷摘要](../../scripts/vk-identity.py)核对。
