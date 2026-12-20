## #788 droidloom 旋转后画面被（非等比）拉伸：先看合成空间是否被「首个 configure」钉死

**日期**：2026-11-30（父代理 + lane 上机取证）

- **现象**：宿主 `wlr-randr --transform` 旋转后，Android 内容被拉伸/压扁（横竖比例错），重启 cell 才恢复；`dumpsys window displays` 却显示 Android 显示尺寸**已实时翻转** ⇒ 容易被误判成「Android 没转」。
- **判据**：`graphics/droidloom-composer-aidl/src/denial.rs:1187` = `extent.get_or_insert((w,h))`（首帧钉死，`:1206` 有单测断言该行为）；
  而 `service.rs:962-982` 的 `getDisplayAttribute` 与 `:697-720` 的 `refresh()`（每次 configure 变化重发 hotplug）跟**最新** configure ⇒ 两套坐标系分道扬镳。
  消费点 = `gles.rs:281-332`（把钉死的 extent 当 `target_width/height` 传给 `draw_layer`）+ `gles.rs:591-617`（按 x/y 各自归一化 ⇒ 宽高比一变就非等比拉伸）。
- **另**：旋转不会重配已开窗口（`graphics/droidloom-wayland/src/main.rs:2497` `transform_changed` 空实现），`window-policy windowed 1904x3040` 在横屏被钳成 1902x1902。
- **上游**：`denialwm/droidloom` **#79**（2026-11-30 发）。
- **指针**：`archive/20261219-reports-old/droidloom-rotation-20261130.md`、`TASKS/next/T73.md`。
