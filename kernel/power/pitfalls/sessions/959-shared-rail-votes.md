# #959 共享轨的 use/open 和 schema 都不能识别使能者

Elden 两颗 eUSB2 转接器均绑定，L5B use/open 1/2，L15B 4/5。只看[这两行](../../../reliability-next/board-power/reports/artifacts/rails-20270101/vk212.txt#L114-L130)无法判断谁在使用，L15B 还有三票来自音频。把两颗转接器的两组消费者计数互换，总数不变，结论却恰好反转。另一个[反例](../../../reliability-next/board-power/reports/artifacts/rails-20270101/linux.txt)：指向错误电压轨的合法 phandle 也能通过 repeater 绑定检查；增量还会改变无关 UFS 的 phandle 数字。

[快照核对](../../../reliability-next/board-power/scripts/rails.py)按驱动、OF 路径、供电属性解引用、缩进父链和消费者 enable_count 配对，数据路由单独看 PHY 的 phys。[回归](../../../reliability-next/board-power/scripts/test-rails.py)拒绝错轨、对调票数和残缺快照，接受一致重编号。使能计数不是电流，不能用断开共享轨来核实推断。
