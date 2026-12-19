# nav-toy-qt — wp_navigation_intent_v1 Qt 6 toy client（本地，未外发）

用途：规范稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml` 的最小 Qt 6 客户端验证件
（与 `patches-userland/wayland-nav-toy-gtk-20261219/` 并列）。**不改 Qt / QtWayland**：只在 Qt 自己的
`wl_display` 连接上加第二个 `wl_registry` listener，用 Qt 6 原生接口拿 `wl_display` / `wl_surface`：
`QNativeInterface::QWaylandApplication::display()` 与
`QNativeInterface::Private::QWaylandWindow::surface()` / `surfaceCreated()` / `surfaceDestroyed()`。

## 内容
- `main.cpp`：两页（两个 `QWindow`，只显示当前页）状态机
  - page 0: back=unavailable, forward=available；page 1: back=available, forward=unavailable
  - 切页（收到 `intent` 或 `setPage()`）对所有已挂 nav 对象发 `set_availability(direction, availability)`；
  - 收到 `intent(direction)` 改页并 `qInfo()`；当前方向不可用的 intent 被忽略（协议要求）；
  - 无 `Q_OBJECT`/moc；`--check-ms N`（默认 1500）打一次 `post-start check: manager=... nav_object=...`；
    `--exit-after-ms N` 到点退出（冒烟用，默认 0 = 一直跑）。
- `build.sh`：`wayland-scanner` 从规范稿生成 `nav-client.h`/`nav-code.c`，用 `g++` 直接编译链接。

## 前置：Qt 6 dev 头（用户态解包，不写系统目录）
系统只有 qt6-wayland 运行库（无 Qt dev/private 头、pkg-config 无 Qt6Core）。本轮用：
```sh
cd out/wayland-nav-toy-qt-20261219/debs
apt-get download 'qt6-base-dev=6.10.2+dfsg-7' 'qt6-base-private-dev=6.10.2+dfsg-7'   # 注：版本写作 +dfsg-7
mkdir -p ../qt-dev && for d in *.deb; do dpkg-deb -x "$d" ../qt-dev; done
```
（默认候选版本在 esm 源、apt download 401；用镜像源版本 `6.10.2+dfsg-7` 可直接下。）
头路径：`out/wayland-nav-toy-qt-20261219/qt-dev/usr/include/x86_64-linux-gnu/qt6/`；链接用系统
`/usr/lib/x86_64-linux-gnu/libQt6Core.so.6`、`libQt6Gui.so.6`（运行库已装）。若想系统安装：
`sudo apt install qt6-base-dev qt6-base-private-dev qt6-wayland-dev`（未执行，本轮禁 sudo）。

## 构建 / 运行
```sh
sh patches-userland/wayland-nav-toy-qt-20261219/build.sh
# 在 headless Wayland（sway）里：显式 XDG_RUNTIME_DIR 并动态取 socket
# （不要写死 wayland-0：它可能解析到 /run/user/1000 的真实桌面会话）
RUN=/tmp/vscreen/lob-render/run
WD=$(sed -n "s/.*Running compositor on wayland display .\(wayland-[0-9]*\).*/\1/p" /tmp/vscreen/lob-render/sway.log|tail -1)
XDG_RUNTIME_DIR=$RUN WAYLAND_DISPLAY=$WD QT_QPA_PLATFORM=wayland out/wayland-nav-toy-qt-20261219/nav-toy-qt --exit-after-ms 3000
```
无可识别合成器时 1.5 s 后日志 `post-start check: manager=absent nav_object=unbound (bound=0/2)`，3 s 后正常退出 rc=0。
有实现该协议的合成器时应看到 `compositor offers wp_navigation_intent_manager_v1`、
`bound wp_navigation_intent_v1 for page ...`，切页/收 intent 日志。

## 已知未做
- 未与实现了 `wp_navigation_intent_v1` 的合成器对跑（需 phoc 原型分支；本轮 lane A 在做）。
- 未引入 `QWindow` 公开 API / patch Qt（那是选项 B 的 patch 工作，见 `reports/qt-nav-hook-surface-20261219.md`）。
