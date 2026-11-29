# TESTPLAN — phoc `zwp_input_popup_surface_v2`（T28 P2）

可复跑清单。除 T0（阴性对照，纯视觉）外均可用 `WAYLAND_DEBUG=1` 抓协议行作客观证据。
环境：设备窗（未上机前全部 BLOCKED），phoc = 本补丁包产物；IM = 任一实现了
input-method-unstable-v2 且创建 popup 的客户端（squeekboard 0.59+/stevia 侧目；
最小可用探针 = 自写 20 行 C 用 `zwp_input_method_v2` 建popup，见 §T5）。

| # | 用例 | 步骤 | 期望 | 阴性对照 |
|---|---|---|---|---|
| T0 | **不打补丁的 phoc 上 popup 必须不出现** | 刷回 0.59.0 原版 phoc（dpkg-divert 原件），同一 IM 客户端连接并 activate，请求 popup surface | `zwp_input_popup_surface_v2` **global 不存在**：客户端 `wl_registry.bind` 得到 protocol error / 客户端探测无此 interface；屏幕无候选窗 | 本条即阴性对照 |
| T1 | popup global 出现 | 打补丁 phoc；`wayland-info`（或 `WAYLAND_DEBUG=1` 抓 registry） | 列出 `zwp_input_popup_surface_v2` | T0 |
| T2 | popup 创建 + 映射 | IM active 后 `get_popup` 并 attach/commit buffer | `xwl_input_popup_surface_v2` 客户端收到 configure 序列，surface mapped，屏幕出现 popup 内容 | T0 |
| T3 | 定位跟随 cursor rectangle | 应用设 `set_cursor_rectangle` 于输入框处；IM activate | popup 锚在 cursor rect 下方（越下边界翻转到上方），`WAYLAND_DEBUG` 里 IM 收到 `text_input_rectangle` 且值 = cursor rect − popup 原点 | T0（无 rectangle 事件） |
| T4 | 夹在输出内 | 把输入框放到屏幕最底部/最右，再激活 IM | popup 完整落在输出可见区内，无越屏裁切 | — |
| T5 | IM deactivate 后 popup 消失、不留空 surface、不抢焦点 | 提交文本后 deactivate IM（或让 IM 断开） | popup surface unmapped/destroyed（`WAYLAND_DEBUG` 有 destroy）；`wlr-ddc`/`wayland-info` surface 树无残留空 popup；键盘焦点仍在原文本框（继续打字直接上屏） | — |
| T6 | 位置随光标移动刷新 | 多行输入框中换行/移动光标后 IM commit | 下一次 IM commit 后 popup 平移到新 cursor rect（`text_input_rectangle` 值变化） | — |
| T7 | 无 IM 时零影响 | 不连接 input-method 客户端，正常触屏操作 | phoc 不崩、无 g_warning；`G_MESSAGES_DEBUG=phoc-input-method-relay` 无异常刷屏 | — |
| T8 | **screencopy 不回归** | 前置：`wlr-randr`（同会话用户 env）确认 `DSI-1 … Enabled: yes`（屏灭后 output 会 off，此时 grim 必然 `failed to copy output DSI-1`，**这是屏态不是补丁**；不要用 `wlr-randr --off` 制造，会直接搞挂 phoc/greetd）。然后 `grim` 连拍 3 次（间隔 ≥10 s）；再起一个聚焦的文本输入客户端（如 `foot --working-directory=/tmp`），屏上有窗口后再拍 1 次 | 4 张全部 >60 KB，且第 4 张与无窗口帧内容不同 | 屏灭（output off）时同命令失败——阴性对照是屏态不是构建 |

回归口径：T1–T4 为 P2 主判据；T5 对应任务书「popup 关闭后不留空 surface /
不抢焦点」；T0 为阴性对照（不打补丁 ⇒ popup 不出现）。
