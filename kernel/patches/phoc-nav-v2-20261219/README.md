# phoc 服务端原型：`wp_navigation_intent_v1`（2026-12-19，r142 lane A，本地未外发）

本目录是 phoc 的本地补丁包：把 r134 之前的旧 `xdg_nav_v1` 原型（含 `phase`、`xdg_surface`）
移植为规范稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`
（sha256 `be305b063f07a1fa77f5df5d0b6dbd92dc5b7b6a6a3a40507f0e465ed80ef60b`）定义的
**`wp_navigation_intent_manager_v1` / `wp_navigation_intent_v1`**。

> **apply 后必须 `cp` XML**：本补丁**不含** `protocols/navigation-intent-v1.xml`；应用补丁后必须把
> `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml` 逐字节复制为
> `protocols/navigation-intent-v1.xml`（见下文「为什么补丁不内嵌 XML」），否则 `ninja` 会缺文件。

## 文件

| 文件 | 说明 |
|---|---|
| `0001-phoc-add-wp-navigation-intent-v1-server-prototype.patch` | unified diff；6 文件 +421/-0（纯源码改动，**不含 XML**，见下） |

补丁统计（`git apply --stat`）：

```
 protocols/meson.build   |    1
 src/meson.build         |    2
 src/server.c            |    4 +
 src/cursor.c            |    6 +
 src/navigation-intent.c |  367 +++++++++++++++++++++++++++++++++++++++++++++++
 src/navigation-intent.h |   41 +++++
 6 files changed, 421 insertions(+)
```

## 为什么补丁不内嵌 XML

规范稿正文的 stock warning 段含 `testing phase` 一词，内嵌会导致补丁文本被
`grep -E 'xdg_nav_v1|phase\b'` 误判（本次验收要求为 0）。因此 XML 以**规范稿原文件**为唯一
来源，应用补丁时逐字节复制 sha256 可核：

```sh
cp patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml \
   protocols/navigation-intent-v1.xml
sha256sum protocols/navigation-intent-v1.xml
# be305b063f07a1fa77f5df5d0b6dbd92dc5b7b6a6a3a40507f0e465ed80ef60b
```

## 挂接点（基树：`build/phoc-mr-20261128` @ `180951e`，phoc 0.59.0 + IME popup + edge-swipe）

1. `protocols/meson.build`：`wayland_protocols` 加 `['navigation-intent-v1.xml']`，
   meson 走既有 `wayland-scanner` 规则生成 `navigation-intent-v1-protocol.[ch]`。
2. `src/navigation-intent.[ch]`：新 GObject `PhocNavigationIntent`；`wl_global`
   （`wp_navigation_intent_manager_v1` v1）、per-`wlr_surface` 的 `NavObject` 哈希表、
   `set_availability(direction, availability)`（默认 unavailable，枚举值非法只记 debug）、
   `get_navigation_intent(wl_surface)`（同一 surface 重复建对象报
   `navigation_intent_exists`；surface 销毁后对象保留但 inert，等客户端 `destroy`）、
   `intent(direction)` 事件发送；手势胶水 + 边缘判定（左边缘/下边缘 → back，右边缘 → forward，
   `NAVIGATION_INTENT_EDGE_ZONE_PX = 32`，合成器策略常数不带进协议）。
3. `src/server.c`：`PhocServer` 加 `PhocNavigationIntent *navigation_intent`，在
   `phoc_server_init_protocols()` 里 `phoc_navigation_intent_new()` 创建全局。
4. `src/cursor.c`：`PhocCursor` 的既有 `PhocGestureSwipe` 接 `begin`/`end`/`cancel`
   三个信号（**不新增识别器**）；`begin` 记方向（要求当前有 focus view），`end` 发一次
   `intent(direction)`，`cancel` 不发（符合规范「手势被取消则不成为 intent」）。
5. `src/meson.build`：`sources` 加 `navigation-intent.c` / `navigation-intent.h`。

## 如何应用与构建

```sh
# 1) 在本仓任意 phoc 源树（基树 180951e）：
cp patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml \
   protocols/navigation-intent-v1.xml
git apply patches/phoc-nav-v2-20261219/0001-phoc-add-wp-navigation-intent-v1-server-prototype.patch
# 或 patch -p1 < .../0001-phoc-add-wp-navigation-intent-v1-server-prototype.patch

# 2) 配置 + 构建（phoc 的 wlroots subproject 打有 text-input-v3 v2 补丁，
#    需要 wayland-protocols >= 1.49 的 text-input XML；本机系统 1.47 不够，
#    构建时用指向本地 1.49 协议树的 pkg-config 覆盖）：
PKG_CONFIG_PATH=$PWD/out/phoc-nav-v2-20261219/pkgconfig \
  meson setup build-host --wrap-mode=nodownload \
    -Dembed-wlroots=enabled -Dwlroots:default_library=static \
    -Dwlroots:renderers=gles2 -Dxwayland=disabled -Dtests=false
ninja -C build-host -j16 src/phoc
```

（`out/phoc-nav-v2-20261219/pkgconfig/wayland-protocols.pc` 指向本机既有的 1.49 协议树
`/tmp/r93-wp-hybrid/share/wayland-protocols`；任何含 text-input v3.2 XML 的 ≥1.49 安装均可替代。）

## 与旧 `xdg_nav_v1` 原型的差异（`0001-phoc-xdg-nav-v1-server-prototype.patch`）

| 面 | 旧原型 | 本补丁（v2 规范稿） |
|---|---|---|
| 协议名 / global | `xdg_nav_v1` / `xdg_navigation_v1` | `wp_navigation_intent_manager_v1` / `wp_navigation_intent_v1` |
| 对象挂靠 | `get_navigation(xdg_surface)`（绑 xdg-shell） | `get_navigation_intent(wl_surface)`（无 shell 依赖） |
| 事件 | `navigation_intent(kind, phase, serial)`，begin/update/end/cancelled 序列 | `intent(direction)`，一次决策一条事件；**无 phase、无 serial、无进度** |
| 请求 | `set_availability(kind, availability)` | `set_availability(direction, availability)`（枚举名 `direction`/`availability`） |
| 手势 | begin/update/end/cancel 都发事件；client 不可用则发 cancelled | `begin` 只记方向；`end` 发一次 `intent`（即使 client 报 unavailable 也发，由 client 忽略）；`cancel` 不发任何东西 |
| 错误 | 无效 surface 也报 `already_constructed` | 无效 surface 报 `WL_DISPLAY_ERROR_INVALID_OBJECT`，重复对象报 `navigation_intent_exists` |
| 生命周期 | surface 销毁时直接 free 对象（resource user_data 悬空） | surface 销毁后对象置 inert（`surface=NULL`、移出哈希表），由客户端 `destroy` 回收 |

## 自检

- `grep -cE 'xdg_nav_v1|phase' 0001-phoc-add-wp-navigation-intent-v1-server-prototype.patch` → **0**
- `grep -c wp_navigation_intent 0001-phoc-add-wp-navigation-intent-v1-server-prototype.patch` → **16**
- `git apply --check`（针对 `build/phoc-mr-20261128` @ `180951e`）→ rc=0；`patch -p1 --dry-run` → rc=0。
- 证据/报告：`out/phoc-nav-v2-20261219/`、`reports/phoc-nav-v2-20261219.md`。

## 下一批（上游化前需补的代码债，r142 复核 R-142-A4）

- `phoc_navigation_intent_finalize` 目前只 unref 哈希表，未释放表内 `NavObject`（原型阶段可接受；上游化前补逐项销毁/释放）。
- 手势状态用文件级 `static gesture_state`，多 seat 未区分（上游化前改为 per-seat/对象状态）。
