# #973 不建窗口，导入 GTK 也会让只读观察进程等待 Wayland

在宿主 PyGObject 3.56.2、GTK 4.22.4 上，旧版 `baf7b5b607` 的 `--observe` 在分派参数前导入 Gtk。默认兼容初始化会调用 Gtk.init_check。私有 Wayland 监听端立即断开时，四次 D-Bus 检查都收到了回复，但实际接受过 1 个连接。改为接受后不回复，按控制器同样的 3 秒等待，[两次均停在 initial](../../../daily-next/display-input/reports/artifacts/d02-production-20270101/seat.txt#L39)，三项桌面服务合计收到 0 次请求。这不是 D-Bus 服务处理慢的证据。

[观察进程](../../scripts/d02-surface.py#L18)仅导入 Gio、GLib，仍须核对私有套接字和服务身份；GTK 留给窗口进程。[回归](../../scripts/test-d02-seat-audit.py)每次启动一个真正的观察进程，监听套接字直到它退出，要求零连接、四次完整回复和正常退出。两次各 0.065、0.064 秒。仅宿主对照；不代表目标 3.58.1 存在同样现象，也不能推断旧关窗时总线报错的原因。见[范围和复跑](../../../daily-next/display-input/reports/d02-touch-20270101.md#观察进程不连接-wayland)。
