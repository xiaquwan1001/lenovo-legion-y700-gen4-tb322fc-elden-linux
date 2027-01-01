# #961 SCMI 注册结果不能代替逐簇初始化和带宽读回

[vk215 归档启动](../../reports/artifacts/scmi-20270101/order.txt)中 SCMI 注册报 -19，但前面的首项 OPP 警告没打印 errno。不要按 -19 查不存在的固件，也不要把稍后的通用驱动缺 clk 当作首错。[QEMU 两簇都依赖 ICC](../../reports/artifacts/scmi-20270101/guests.txt#L254-L310)时 8 个 -517 变成一个 -19；[只让大簇依赖](../../reports/artifacts/scmi-20270101/guests.txt#L412-L451)则注册返回 0，却仍少一个策略，两种都不自动重试。

[机械回归](../../scripts/test-scmi.py)分查首项返回、注册、供给端绑定后重试、两簇掩码、逐档频率和 ICC 回调。预查路径放开注册后仍没有非零投票；不能用 provider 有用户、存在静态峰值、节点总量或释放路径触发的零写替代请求。实机首错仍未证实，见[实验与边界](../../reports/scmi-decision-20270101.md)。
