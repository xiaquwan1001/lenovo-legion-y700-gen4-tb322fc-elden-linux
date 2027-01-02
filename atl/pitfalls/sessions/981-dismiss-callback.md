# #981 首次应答掩盖重复关闭：按钮和 listener 要在同实例分别计数

[旧 D4](../../reports/atl-dialog-click-closure-20261226.md#L93-L112)中 OK 会先确认，Cancel 与关闭 listener 都取消；JsResult 只认第一次应答。看到 JS 分支正确、没有超时、甚至两行 dismiss 方法入口，都不能判断 listener 是否收到一次通知。无按钮关闭走的是另一条路径。

2027-01-02 [arm64 同件实测](../../reports/atl-dialog-dismiss-device-20270102.md)：两个独立弹窗各只触发一次按钮，先收到一次同实例 onClick，随后均收到两次同实例 onDismiss。首个通知即判通过会漏掉 2/2 的重复。[另一窗的 arm64 插桩](../../reports/atl-dialog-dismiss-device-20270102.md#arm64-三臂实录)显示，两个按钮都是首次原生关闭尚未返回，同实例重入第二次 dismiss，两个请求各派发一次。无按钮 hide 只通过原生回入派发一次。不能将此窗倒推到首窗或认定由 !383 引入。

[回执检查器](../../api-impl/probes/dismiss-383/check-events.py)要看完整窗口与迟到事件，逐臂核按钮、引用相等、先后和次数。对[本轮原始事件](../../reports/artifacts/atl-dialog-dismiss-device-20270102/events.txt)返回 10；不许去重后重算。[三臂回归](../../api-impl/probes/dismiss-383/trace/test.py)核对 [55 行实录](../../reports/artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt)与窗口摘要，并分别判 `window_rc=0`、检查器 `10`。探针退出 0、恢复 0 和每个弹窗回调恰好一次是三件事。

**一次回调也不保证已关窗。** [宿主候选 B](../../reports/artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L7-L13)首关后复用同一实例，第二次收到通知但 1.5 秒后仍可见。原版也有该现象，不归因为候选。[生命周期回归](../../api-impl/probes/dismiss-383/candidate/test.py)同时核对原对象的累计次数和可见性，不能改用新实例或截断尾段来签收。

[独立 GTK4 首关](../../reports/atl-dialog-dismiss-device-20270102.md#独立-gtk4-首关与再显示中止)后，强引用、子控件仍在，但窗口退出顶层登记。第二轮 `present` 日志在调用**之前**打印；其后进程异常退出，缺 `realize` 及第二次关闭读数。[检查器](../../api-impl/probes/dismiss-383/gtk-lifetime/check.py)在第 12 行拒收，不能从预设事件序列补齐实测，也不能把失去登记等同于对象释放。

[离线诊断](../../reports/atl-dialog-dismiss-device-20270102.md#离线异常诊断和清场)将首错和清场分开。探针替身退出 0 但事件不全，叠加服务退出时的异常输出，曾因服务计数缺失而漏判先前的缺行。[组合回归](../../api-impl/probes/dismiss-383/gtk-lifetime/test.py#L184)要求保留事件拒收和服务诊断两项，禁止发布成功尾据。这不是对原中止的复现。
