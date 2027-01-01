# #968 GTK 输入框清空后，不能只凭焦点指针判屏幕键盘已经收起

在[隔离测试面](../../scripts/d02-surface.py)上，虚拟指针两次点击 Stevia，GTK 读到固定串，按下清空按钮。按钮默认在按下时接焦、有机会在释放触发 `clicked` 前先出现 `Visible=false`。改成 `focus_on_click=False` 避免抢焦，但在 `clicked` 里先清空、禁用输入框和按钮、再 `window.set_focus(None)`，出现文本已空、OSK 仍显示的反例。关闭窗口也会让输入法失活，不能拿关窗后的 `deactivate` 当作在窗口内成功收起。

[负对照 old-focus](../../scripts/test-d02-surface.py)在同一窗口、同一输入法上重放先禁用的顺序。清空后保持窗口，独立查 `sm.puri.OSK0.Visible` 仍为真，服务端当前采样段尚无 `zwp_text_input_v3.disable()`；3 秒限时届满仍不能给出 `empty-hidden`。正常路径在输入框和按钮仍可用时由按钮显式 `grab_focus()`，再禁用两者。核文本为空、连续至少 1 秒采样为隐藏，再关窗；沙箱另核同段服务端 `disable`、`deactivate` 和 OSK 角色销毁。空闲抑制释放失败也拒收。

服务端也不能只数 `ack_configure`。启动后每臂 4 个键盘角色另有 25 条 xdg 窗口确认，[同一轮里角色号 62 还会复用](../../../daily-next/display-input/reports/artifacts/d02-surface-20270102/runs.txt#L461-L474)。按用例分段，从该段唯一 osk 的创建到销毁核对协议接口、角色和序号。异常关窗后可能仍有退场动画，另等销毁再开始下一段。

另一个反例 `empty-row`：均分的 `Gtk.Grid` 留一整行空白，靶点实际中心可偏离预期。用无交互占位保留五行五列，按 `compute_bounds()` 复核中心，不能用行列编号替代坐标。以上是 GTK 4.22.4、隔离 Phoc/Stevia 的[程序对照](../../../daily-next/display-input/reports/d02-touch-20270101.md#隔离测试面与屏幕键盘)，不是对 GTK 通用缺陷、面板观感或真机键盘可用性的判定。
