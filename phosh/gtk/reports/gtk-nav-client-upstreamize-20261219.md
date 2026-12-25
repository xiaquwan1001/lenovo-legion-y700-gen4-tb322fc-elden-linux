# GTK 新 API 客户端 + GDK 补丁上游化整理（2026-12-19，r142 lane B）

- 性质：主机侧；**零外发**、**零设备动作**、未在仓内 git commit/push；未碰 `:0` 可见窗口（headless 全程 `vscreen exec lob-render --transient`）。
- 承接：`reports/wayland-toolkit-design-20261219.md` §2/§4 的 **A3（GTK 新 API 客户端）** 与 **A4（GTK 补丁上游化整理）**。
- 写面：`patches-userland/wayland-nav-gdk-client-20261219/**`、`patches-userland/wayland-nav-gdk-20261219/**`（补丁改为 format-patch 形态 + README；原 diff 留 `preformat/`）、
  `out/wayland-nav-gdk-client-20261219/**`、本报告。临时 git worktree 建在 `/tmp/gtk-nav-main-wt`（origin/main 分离头），用完已 `git worktree remove`，未改 `~/src/gtk10010` 的历史/工作树。
- 关键输入：本地 GTK 树 `~/src/gtk10010/gtk`（4.25.2，HEAD `856140ec`，分支 `rebase10010`；`origin/main` = `b1bd0fe6`）；
  已编 host 构建 `out/wayland-nav-gdk-20261219/build-host`（`gtk/libgtk-4.so.1.2502.0`）；规范稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`。

---

## §0 结论先行（读数）

| 项 | 结果 | 读数 / 证据 |
|---|---|---|
| **A3 客户端编译** | **PASS** | `sh patches-userland/wayland-nav-gdk-client-20261219/build.sh` → rc=0，0 warning；产物 `out/wayland-nav-gdk-client-20261219/nav-gdk-client`（21944 B，sha256 `17ac7f4f…4bb9`） |
| **A3 链接面** | **PASS（补丁 GDK）** | `nm -D` 有未定义符号 `gdk_surface_set_navigation_availability`；`ldd` → `libgtk-4.so.1 => out/wayland-nav-gdk-20261219/build-host/gtk/libgtk-4.so.1`（以及 build-host 的 subproject glib/pango）；非系统 GTK 4.22.4 |
| **A3 无协议 headless 冒烟** | **PASS（no-op，不崩）** | headless sway（vscreen `lob-render --transient`）：`inner_rc=124 elapsed_ms=4037`（124 = `timeout -k 5 4` 超时，非崩溃）；attach 在 21:44:51.921，`post-start check` 在 21:44:53.422（**+1.501 s**）；`set_availability_calls=1 intent_events=0`；WAYLAND_DEBUG 列出 52 个 global，**`wp_navigation_intent_manager_v1` 出现 0 次**，线上 `set_availability`/`get_navigation_intent` 请求 **0 条** |
| **A3 与 A1 v2 合成器真往返** | **未做（诚实边界）** | 本 lane 不依赖 A1 完成；A1 phoc v2 原型若可用时复用同一二进制即可（代码不绑定特定合成器） |
| **A4 format-patch 形态** | **PASS** | `From:`（行 2）/`Date:`（行 3）/`Subject: [PATCH] gdk: Add navigation-intent support on GdkSurface`（行 4）/`Signed-off-by:`（行 18）；`grep -c '^Assisted-by:'` = **0**；`git format-patch -1 --stdout` 生成（`-- \n2.53.0` 尾签） |
| **A4 对干净 origin/main apply** | **PASS** | 干净 detached worktree（`origin/main` = `b1bd0fe6d4fa…ebda`，`git status --short` 0 行）上 `git apply --check <新补丁>` → **rc=0**；对仓内最终补丁文件再跑一次 rc=0 |
| **A4 改动规模** | **10 文件 +347/-0 不变** | `git apply --numstat`: 9 个 C/头/meson 文件 +161，`gdk/wayland/protocol/navigation-intent-v1.xml` +186；唯一正文差异 = `gdk/wayland/meson.build` hunk 由 r134 fork 基线的 `@@ -126,6` 校正为 origin/main 的 `@@ -124,6`（index 行随之变），其余 diff 字节一致 |
| **A4 编译回归** | **PASS（增量）** | `ninja -C out/wayland-nav-gdk-20261219/build-host gtk/libgtk-4.so.1.2502.0` rc=0（只重跑 profile_conf.h 生成，libgtk 目标无重编；全量 1673/1673 见 r134 报告） |

---

## §1 A3：使用打补丁 GDK 公开 API 的最小 GTK4 客户端

### 1.1 产物

- `patches-userland/wayland-nav-gdk-client-20261219/main.c`（252 行）
- `patches-userland/wayland-nav-gdk-client-20261219/build.sh`（41 行）
- `patches-userland/wayland-nav-gdk-client-20261219/README.md`（49 行）
- 构建输出/证据：`out/wayland-nav-gdk-client-20261219/{build.log,nav-gdk-client,smoke-noprotocol.log,globals-noprotocol.txt,upstreamize/}`

### 1.2 为什么不用旧 toy

r134 的 `patches-userland/wayland-nav-toy-gtk-20261219/main.c`（:117-122）自己绑定 `wp_navigation_intent_manager_v1` 并对 GDK 的
`wl_surface` 调 `get_navigation_intent()`。在打补丁的 GDK 上 GDK 已为同一 `wl_surface` 建过 per-surface 对象，按协议 XML
会触发 `error.navigation_intent_exists`（通常断连）。因此本客户端**只调用补丁 GDK 的公开 API**，不建任何 wl object、不碰
`gdk_wayland_*` 访问器。

### 1.3 API 使用映射（client 行 ↔ 补丁公开面）

| 补丁 API（`0001-gdk-wayland-add-wp-navigation-intent-v1.patch`） | client 使用点 | 运行读数 |
|---|---|---|
| `GdkSurface::navigation-intent` signal（`GdkNavigationDirection` 参数，`gdk/gdksurface.c` `g_signal_new`） | `main.c:143` `g_signal_connect (surface, "navigation-intent", …)`；回调 `main.c:111-126`（按 direction 切页） | 连接成功日志 `attached GdkSurface … and connected ::navigation-intent`；无协议时 `intent_events=0`（预期） |
| `gdk_surface_set_navigation_availability(surface, direction, availability)`（`gdk/gdksurface.c` 公开函数，`gdk/gdksurface.h` `GDK_AVAILABLE_IN_4_26`） | `main.c:82-88`（切页/attach 时对 back/forward 各调一次） | `set_navigation_availability: back=unavailable forward=available (call #1)`；无协议时 GDK 走 no-op（`GdkWaylandSurface.display_server.navigation_intent == NULL` → return） |
| `GdkNavigationDirection`（`GDK_NAVIGATION_DIRECTION_BACK/FORWARD`，`gdk/gdkenums.h`，Since 4.26） | `main.c:40,83,86,123` | 编译/链接通过；`nm -D` 未定义符号由 libgtk-4 提供 |
| `GdkNavigationAvailability`（`GDK_NAVIGATION_AVAILABILITY_UNAVAILABLE/AVAILABLE`） | `main.c:46,77-80` | 同上；`gdkenumtypes.h` 生成 `GDK_TYPE_NAVIGATION_DIRECTION/AVAILABILITY` |
| `GtkNative::get_surface` 取窗口 `GdkSurface`（GTK 公开 API，非补丁面） | `main.c:134`（`map` 信号 + 100 ms 重试） | `surface=attached` |

页面语义：page 0 = back unavailable / forward available；page 1 = back available / forward unavailable；收 intent 按方向换页并重报 availability。

### 1.4 构建读数

```
$ sh patches-userland/wayland-nav-gdk-client-20261219/build.sh
built out/wayland-nav-gdk-client-20261219/nav-gdk-client
rc=0
```
（`out/wayland-nav-gdk-client-20261219/build.log` 仅此一行；`-std=c11 -Wall -Wextra -Werror=implicit-function-declaration -O2` 无 warning。）

build.sh 用 `BUILD=out/wayland-nav-gdk-20261219/build-host` 的 `meson-uninstalled/gtk4-uninstalled.pc`（GTK 4.25.2 + build-host
subproject glib/pango），并在 ELF 写 rpath（`$BUILD/gtk` + subproject glib/pango/fontconfig）；同时断言 GTK 源码树
`gdk/gdksurface.h` 含 `gdk_surface_set_navigation_availability`（拒绝未打补丁树）。`ldd` 实证 libgtk 来自 build-host 而非系统
4.22.4。

### 1.5 无协议 headless 冒烟读数（命令 / 日志 / rc / timeout 语义）

命令（实际执行）：
```sh
timeout -k 10 90 vscreen exec lob-render --transient -- sh -c 'unset DISPLAY; RUN=/tmp/vscreen/lob-render/run; \
  WD=$(sed -n "s/.*Running compositor on wayland display .\(wayland-[0-9]*\).*/\1/p" /tmp/vscreen/lob-render/sway.log | tail -1); \
  export XDG_RUNTIME_DIR="$RUN" WAYLAND_DISPLAY="$WD" GDK_BACKEND=wayland WAYLAND_DEBUG=1; \
  t0=$(date +%s%N); timeout -k 5 4 out/wayland-nav-gdk-client-20261219/nav-gdk-client; rc=$?; t1=$(date +%s%N); \
  echo "inner_rc=$rc elapsed_ms=$(( (t1-t0)/1000000 )) wayland_socket=$WD"'
```
- 发现点：vscreen 的 sway 在共享 `XDG_RUNTIME_DIR` 里因既有 `wayland-1` lock，实际 socket 是 **`wayland-1`**（不是 `wayland-0`）；
  本次从 `sway.log` 的 `Running compositor on wayland display 'wayland-1'` 动态取 socket。**未 source 真实桌面环境、未碰 :0**
  （内层 `unset DISPLAY` + `GDK_BACKEND=wayland`）。
- 结果：`inner_rc=124 elapsed_ms=4037 wayland_socket=wayland-1`（`timeout -k 5 4` 在 4 s 发 TERM，进程此前一直存活；
  **124 = timeout，非崩溃**）。
- 应用日志（`smoke-noprotocol.log` 末）：
```
** Message: 21:44:51.921: attached GdkSurface 0x5bf20a3bf000 and connected ::navigation-intent
** Message: 21:44:51.921: set_navigation_availability: back=unavailable forward=available (surface=0x5bf20a3bf000, call #1)
** Message: 21:44:51.921: GTK 4.25.2, GDK backend=GdkWaylandDisplay
** Message: 21:44:53.422: post-start check: page=0 surface=attached set_availability_calls=1 intent_events=0 (GDK setter is a no-op when the compositor lacks wp_navigation_intent_manager_v1)
inner_rc=124 elapsed_ms=4037 wayland_socket=wayland-1
```
- no-op 判据：`WAYLAND_DEBUG=1` 抓到的 52 个 global（`out/.../globals-noprotocol.txt`）中无 `wp_navigation_intent_manager_v1`；
  线上 `set_availability`/`get_navigation_intent` 请求 0 条（grep `^\[时间戳\]` 协议行）。setter 在 `call #1` 被调用但无线上消息，
  与 GDK 代码路径一致（manager 未绑 → `display_server.navigation_intent == NULL` → return）。
- 另注：未用 `G_MESSAGES_DEBUG=all`（会淹没日志）；`WAYLAND_DEBUG=1` 日志 30121 B。

---

## §2 A4：GTK 补丁整理为可投递的 `git format-patch` 形态

### 2.1 基线与生成方式

- 在 `~/src/gtk10010` 上 `git worktree add --detach /tmp/gtk-nav-main-wt origin/main`（HEAD = `b1bd0fe6d4faef72825064661db0b873c108ebda`）。
- 先验证 r134 原补丁 `git apply --check` → rc=0（有 offset 容忍）；`git apply` 后 `git status --short` 显示 9 modified + 1 untracked（XML）。
- `git add -A && git commit -s`（author/committer = `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`，detached HEAD 提交 `f7f44a7e`，**不在任何分支、未 push**），
  提交信息：
  - 主题：`gdk: Add navigation-intent support on GdkSurface`
  - 正文：说明 `wp_navigation_intent_v1` 两方向（`navigation-intent` signal + `set_navigation_availability()`）、Wayland 后端绑定/建销对象、非 Wayland 后端 no-op。
  - trailer：仅 `Signed-off-by:`；**无 `Assisted-by:`**（按 GTK 政策，且 gate 检查）。
- `git format-patch -1 --stdout` → 覆盖写入 `patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`
  （同一文件名，r134 报告引用不断）；r134 原 unified diff 逐字节保存在
  `patches-userland/wayland-nav-gdk-20261219/preformat/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`。
- 生成后 `git reset --hard origin/main && git clean -fd` 回到干净基线验证；worktree 用完 `git worktree remove --force`（`git worktree list` 只余 `~/src/gtk10010`）。

### 2.2 格式与 apply 读数

- 头部（`out/wayland-nav-gdk-client-20261219/upstreamize/apply-check-new.log`）：
```
1:From f7f44a7e8a3981650b28887dfa05c9c2323c0478 Mon Sep 17 00:00:00 2001
2:From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
3:Date: Sat, 19 Dec 2026 21:45:40 +0800
4:Subject: [PATCH] gdk: Add navigation-intent support on GdkSurface
18:Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```
  `grep -c '^Assisted-by:'` = 0。
- apply 检查（干净 origin/main worktree，`git status --short` 为 0 行）：
  - `git apply --check <新旧两版>` 均 **rc=0**；对仓内最终文件 `patches-userland/wayland-nav-gdk-20261219/0001-…patch` 再跑 `git apply --check` **rc=0**。
  - 命令与输出见 `out/.../upstreamize/apply-check-new.log`（含 `rc=0`、`git apply --stat`、`git apply --numstat`）。
- diff stat（10 文件 +347/-0，与 r134 一致）：
```
 gdk/gdkenums.h                                |  29 ++++
 gdk/gdksurface.c                              |  61 ++++++++
 gdk/gdksurface.h                              |   5 +
 gdk/gdksurfaceprivate.h                       |   6 +
 gdk/wayland/gdkdisplay-wayland.c              |   9 ++
 gdk/wayland/gdkdisplay-wayland.h              |   2 +
 gdk/wayland/gdksurface-wayland-private.h      |   1 +
 gdk/wayland/gdksurface-wayland.c              |  43 ++++++
 gdk/wayland/meson.build                       |   5 +
 gdk/wayland/protocol/navigation-intent-v1.xml | 186 ++++++++++++++++++++++++++
 10 files changed, 347 insertions(+)
```
- 与 r134 补丁正文的差异（复核 `diff` 结果）：仅 `gdk/wayland/meson.build` 一处——
  `@@ -126,6 +126,11 @@` → `@@ -124,6 +124,11 @@` 且 `index cb23a6d1..948580f7` → `e6af6e7d..880e95fa`。
  原因：r134 补丁是在含 gtk!10010 改动的本地 fork 基线生成的（该文件基线多 2 行）；新补丁基于干净 origin/main，行号校正正确，
  其余 526/527 行 diff 字节一致。`meson` 表项本身未变（仍插在 `fractional-scale` 之后）。

### 2.3 meson private XML 表项与 GIR/API 注释检查

- `gdk/wayland/meson.build`：`proto_sources` 表项 `{'name': 'navigation-intent', 'stability': 'private', 'version': 1}`，插在
  `fractional-scale`（origin/main 行 122-126）之后；按该文件 loop 规则（private + version → `protocol/navigation-intent-v1.xml`）路径正确。
  实证：build-host 已生成 `gdk/wayland/navigation-intent-v1-client-protocol.h` 与 `.c`，链接进 `libgdk-wayland.a`；
  `gdk/wayland/gdkdisplay-wayland.h` 包含该头。
- 公开 enum：`gdk/gdkenums.h` 中 `GdkNavigationDirection` / `GdkNavigationAvailability` 带完整 gtk-doc（逐枚举值说明 + `Since: 4.26`），
  枚举值带 `GDK_AVAILABLE_ENUMERATOR_IN_4_26`；`gdk/meson.build` `gnome.mkenums_simple` 自动生成
  `GDK_TYPE_NAVIGATION_DIRECTION/AVAILABILITY`（build-host `gdk/gdkenumtypes.h:96-101`）；`gdk/gdk.h:57` 包含 `gdkenums.h`。
- 函数与信号文档：`gdk/gdksurface.c:2102-2126` `gdk_surface_set_navigation_availability` 有 gtk-doc（`@surface/@direction/@availability`、`Since: 4.26`、
  非 Wayland no-op 说明），声明在 `gdk/gdksurface.h:112-115` 带 `GDK_AVAILABLE_IN_4_26`（build-host `gdk/version/gdkversionmacros.h:216` 有该宏）；
  signal 文档 `gdk/gdksurface.c:804-822` 有 `GdkSurface::navigation-intent:` 说明、对 `[method@Gdk.Surface.set_navigation_availability]` 的交叉引用与 `Since: 4.26`。
- GIR 扫描面：`gtk/meson.build:1102` 起 `gdk_gir = gnome.generate_gir(... sources: gdk_public_headers + … + gdk_public_sources + … + [gdkenum_h])`；
  `gdksurface.c` 在 `gdk_public_sources`（`gdk/meson.build:68`），`gdkenums.h` 在 `gdk_public_headers`（:108）且作为 `gdkenum_h` 显式加入；
  新符号/枚举/信号都在扫描输入内，注释符合 gi-docgen 格式。**未实际生成 GIR**（见边界）。

---

## §3 诚实边界 / 未做

1. **未做与 A1 v2 合成器真往返**：本 lane 冒烟只在无 `wp_navigation_intent_manager_v1` 的 headless sway 上验证 no-op 不崩；
   `intent` 事件收包、`set_availability` 上线顺序、真往返切页**未实测**（依赖 A1 phoc v2 原型完成；同一二进制可直接复用）。
2. **GIR 未实际重生成**：build-host 配置 `-Dintrospection=disabled`，且宿主机无 `g-ir-scanner`/`gi-docgen`；本报告只做静态核对
   （sources 表 + 注释格式 + 生成的 enums header），未验证 `Gdk-4.0.gir` 实际输出/gi-docgen 构建。
3. **仅 x86_64 host**：未做 arm64 交叉构建；未编译 x11/broadway 后端（r134 已禁），新增 vfunc 为可选、默认 no-op。
4. **协议未上游**：`navigation-intent-v1.xml` 是规范稿 vendored 为 private protocol；GTK 上游可能要求等 wayland-protocols
   接受后再合，或改用其它 stability/命名。这是投递前待维护者拍板的点（A5 草稿已有三问），本轮不替维护者决定。
5. **未 push/未评论/未发信**；`f7f44a7e` 只在 `~/src/gtk10010` 的本地对象库里（worktree 已删、不在分支上）；仓内零 commit。
6. 客户端只在 page 0 启动路径调用了一次 setter（`set_availability_calls=1`）；无协议下无按键注入，未做 GUI 按钮/切页交互冒烟
   （切页逻辑与回调路径为纯 GTK 代码，已编译）。
7. 首次冒烟尝试因假定 `WAYLAND_DISPLAY=wayland-0` 遇到 `Failed to open display`（实际 socket 为 `wayland-1`），已改为从 `sway.log`
   动态取 socket 后成功；失败尝试未留作证据。

---

## §4 复现

```sh
cd /home/xuqianhui/y700-elden
# A3 构建
sh patches-userland/wayland-nav-gdk-client-20261219/build.sh
nm -D out/wayland-nav-gdk-client-20261219/nav-gdk-client | grep navigation
ldd out/wayland-nav-gdk-client-20261219/nav-gdk-client | grep gtk-4
# A3 headless 无协议冒烟（rc=124 为 timeout，非崩溃）
timeout -k 10 90 vscreen exec lob-render --transient -- sh -c 'unset DISPLAY; \
  RUN=/tmp/vscreen/lob-render/run; \
  WD=$(sed -n "s/.*Running compositor on wayland display .\(wayland-[0-9]*\).*/\1/p" /tmp/vscreen/lob-render/sway.log | tail -1); \
  export XDG_RUNTIME_DIR="$RUN" WAYLAND_DISPLAY="$WD" GDK_BACKEND=wayland WAYLAND_DEBUG=1; \
  timeout -k 5 4 out/wayland-nav-gdk-client-20261219/nav-gdk-client'
# A4：干净 origin/main worktree 上 apply --check（任意时刻可重跑）
git -C ~/src/gtk10010 worktree add --detach /tmp/gtk-nav-main-check origin/main
cd /tmp/gtk-nav-main-check && git apply --check /home/xuqianhui/y700-elden/patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch; echo rc=$?
git -C ~/src/gtk10010 worktree remove --force /tmp/gtk-nav-main-check
# 自检 gate
cd /home/xuqianhui/y700-elden && bash .pi/plans/2026-12-19-r142.gate.sh --lane B; echo rc=$?
```

## §5 产物与哈希

- 新补丁：`patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`（sha256 `25e21400…2c971`）
- 原补丁备份：`patches-userland/wayland-nav-gdk-20261219/preformat/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`
- 更新：`patches-userland/wayland-nav-gdk-20261219/README.md`（说明 format-patch 形态与 hunk 校正）
- 客户端：`patches-userland/wayland-nav-gdk-client-20261219/{main.c,build.sh,README.md}`（main.c sha256 `088336f1…a1897`）
- 证据：`out/wayland-nav-gdk-client-20261219/{build.log,nav-gdk-client,smoke-noprotocol.log,globals-noprotocol.txt}`
  （smoke 日志 sha256 `61b1a7fc…31ed`，二进制 `17ac7f4f…4bb9`）、`out/wayland-nav-gdk-client-20261219/upstreamize/{apply-check-orig.log,apply-check-new.log,ninja-recheck.log}`
