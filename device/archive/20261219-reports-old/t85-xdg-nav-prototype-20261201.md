# T85 第三步：xdg_nav_v1 服务端原型 + 最小客户端 demo（2026-12-01）

> 范围：只证协议形状可实现。不投递、不上设备、不发邮件、不派二级代理。
> 输入：`xdg-nav-v1.xml`（父代理已删 global 的 `destroy` event）、`archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md`、
> phoc 源码 `build/phoc-src-0.59~rc1/phoc-0.59.rc1/`。

## 产物

- `patches/upstream/wayland-navigation-intent-20261129/0001-phoc-xdg-nav-v1-server-prototype.patch`
- `patches/upstream/wayland-navigation-intent-20261129/demo/{mininav.c,README.md,xdg-nav-v1.xml}`

## 验证结果（全部本机实测）

1. **wayland-scanner 三连**：`client-header` / `server-header` / `private-code` 全绿
   （/tmp/xdgnav-proto，产物 11.7 KB / 11.4 KB / 2.5 KB，`xdg_navigation_v1_send_navigation_intent` 等符号按预期生成）。
2. **`git apply --check`**：在 `build/phoc-src-0.59~rc1/phoc-0.59.rc1` 树上干净（7 个文件逐个通过）。
3. **demo**：`gcc` 完整编过并链接成功（137 行，`-Wall -Wextra` 仅 unused-parameter）。
4. **phoc 编译**：见下「编译状态」。

## 补丁内容（7 文件，+601 行）

| 文件 | 内容 |
|---|---|
| `protocols/xdg-nav-v1.xml` | 与父目录同一份协议 XML |
| `protocols/meson.build` | 加入 `wayland_protocols` 列表 |
| `src/xdg-nav.c` / `src/xdg-nav.h` | `PhocXdgNav` GObject：global + per-surface 导航对象；`set_availability` 存储（按 wlr_surface 哈希）；`send_intent()`；手势 glue（begin/update/end/cancel 四个回调） |
| `src/server.c` | `PhocServer` 持有 `xdg_nav`，在 `phoc_server_init_protocols` 创建（wl_global_create，版本 1） |
| `src/cursor.c` | 在**已有** swipe 手势上多接 4 个 base-class 信号（begin/update/end/cancel），未新增手势识别器 |
| `src/meson.build` | 加 xdg-nav.c/h |

设计要点：

- **三阶段投递**：`begin`（起点在输出左/右/底 32 px 边缘带内）→ `update`（每次手势 update）→
  `end`（若客户端上报了该 kind 可用）或 `cancelled`（不可用 = 合成器 fallback 策略，演示 `set_availability`
  的消费方）或手势 `cancel` 信号 → `cancelled`。serial 用 `wl_display_get_serial`。
- **阈値/几何不进协议**：`XDG_NAV_EDGE_ZONE_PX = 32` 是 phoc 内的 compositor policy。
- `xdg_surface` 资源 → `wlr_xdg_surface_from_resource()` → `->surface` → 以 `wlr_surface` 指针为 key 建
  per-surface 对象；重复 `get_navigation` 按 XML 的 `already_constructed` error 报错。
- 已知简化（原型级，写死在代码注释/本报告）：单座位单活动手势的文件级 static 状态；不做双缓冲可用性；
  nav 资源在 surface destroy 时释放。

## 编译状态（诚实记录）

本机可对 0.59~rc1 树做**原生 x86_64** meson 配置（`-Dtests=false -Dxwayland=disabled
-Dwlroots:xwayland=disabled`，wlroots 走 subprojects/wlroots-0.20.x）：

- `src/xdg-nav.c.o`、`src/cursor.c.o`、`src/server.c.o` **单独编译全部通过**（补丁相关代码零编译错误/警告）。
- 全量 `ninja` 卡在**与本补丁无关的存量失败**：`desktop.c`（`wlr_text_input_manager_v3_create` 参数数不符）和
  `input-method-relay.c`（`ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION` 等缺失）——即 vendored
  `subprojects/wlroots-0.20.x` 与该 phoc 快照的 text-input-v3 API 版本不匹配，属源树/子工程 pin 问题，
  不是本补丁引入。交叉编路径见 `archive/20261219-reports-old/build-env-cross-vs-podman-20261128.md`（其 sysroot 是 wlroots-0.18，
  对 0.59~rc1 不适用），需另行解决子工程版本后再全量链接。

## demo 链接注意

`gcc $(pkg-config --cflags --libs wayland-client) mininav.c …` 会把 `-lwayland-client` 排在目标文件之前
而链接失败；正确顺序见 `demo/README.md`（源文件在前、`--libs` 在后），且需同时编入
`xdg-nav-protocol.c` 与 `xdg-shell-protocol.c` 的 private-code。

## 未做（显式）

- 上机（Y700）联调、QEMU 对照：本步为纯源码级原型，协议形状已由 scanner 三连 + 编译 + apply --check 覆盖。
- 投递上游 / 发 issue / 发邮件：按任务约束不做。
