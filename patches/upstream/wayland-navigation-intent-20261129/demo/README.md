# mininav — 最小 `xdg_nav_v1` 客户端 demo

用途：证明 `xdg-nav-v1.xml` 的协议形状可实现——绑 global、建 1 个 xdg surface、
上报 `back` 可用性、收到 `navigation_intent`（phase = end）时向 stderr 打 3 行并退出。

## 编译

先在 `/tmp` 用 `wayland-scanner` 生成三个产物（对 XML 的第二道机判）：

```sh
mkdir -p /tmp/mininav-gen && cd /tmp/mininav-gen
cp <repo>/patches/upstream/wayland-navigation-intent-20261129/demo/xdg-nav-v1.xml .
wayland-scanner client-header xdg-nav-v1.xml xdg-nav-client-protocol.h
wayland-scanner server-header xdg-nav-v1.xml xdg-nav-protocol.h
wayland-scanner private-code  xdg-nav-v1.xml xdg-nav-protocol.c
p=$(pkg-config --variable=pkgdatadir wayland-protocols)
wayland-scanner client-header $p/stable/xdg-shell/xdg-shell.xml xdg-shell-client-protocol.h
wayland-scanner private-code  $p/stable/xdg-shell/xdg-shell.xml xdg-shell-protocol.c
```

编译（注意：源文件必须写在 `-l` 之前，直接用一条 `$(pkg-config --cflags --libs)`
放前面会链接失败）：

```sh
gcc $(pkg-config --cflags wayland-client) -I/tmp/mininav-gen \
    mininav.c /tmp/mininav-gen/xdg-nav-protocol.c /tmp/mininav-gen/xdg-shell-protocol.c \
    $(pkg-config --libs wayland-client) -o mininav
```

## 运行

在有 `xdg_nav_v1` global 的合成器（打上 `0001-phoc-*.patch` 的 phoc）里：

```sh
WAYLAND_DISPLAY=... ./mininav
```

预期 stderr：

```
mininav: mapped, back=available, waiting for intents
mininav: navigation_intent kind=0 phase=... serial=...
mininav: intent committed -> navigating back
mininav: done, exiting
```

（第 1 行后若从屏幕左/右/底 32 px 边缘内起手势、且焦点 view 没绑导航对象，
什么都不会发生——服务端按可用性把 end 降级为 cancelled。）

实测环境：本机 x86_64 Debian trixie + phoc 0.59~rc1 补丁树（编译验证）。
上机联调（Y700 真机手势触发）未做，属显式超出本任务范围。
