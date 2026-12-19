# 用户验收反馈处理（H1/H2/C8/P5 + 符号层空白 + foot 焦点）· 2026-12-03 08:0x–08:4x

> 用户已在场（图形会话已登录 ⇒ keyring 解锁）。本轮六条反馈逐条落地，结论在前、证据在后。

## 0 六条反馈 → 结论

| # | 用户反馈 | 结论 |
|---|---|---|
| 1 | H1 验收通过 | ✅ 记录（中文/Rime 布局切换 + 候选条，真手指通过） |
| 2 | **找不到 9 键数字键盘入口** | ✅ **已修**：`Keypad` 入口原只在 numeric 用途时出现在布局菜单（T49 设计），现改为**始终出现**；新补丁 `patches-userland/stevia-059-rebase-20261202/11-0009-keypad-entry-always.patch`，件 `7d3291b3…` 已上机 |
| 3 | C8 验收通过 | ✅ 记录（每键震动链在位） |
| 4 | P5 可以跑 | ✅ **P5 PASS**（`GESTURE_APK_FLOWS_TEST_LISGD=1` route ①） |
| 5 | 不要更正 #1329 | ✅ 记录为用户裁定（`TASKS/next/T95.md`） |
| 6 | 符号键盘左右出现意义不明空白 | 🟡 **静态取证：不是我们的本地补丁**（见 §2），需一次 A/B 目视或上游确认 |
| 7 | foot 下滑收起后再点输入框不回调 | 🟡 **协议层已澄清**（见 §3）：foot 支持 text-input-v3，缺的是「焦点未变时客户端不会再发 enable」这条链 |

## 1 H2（9 键数字键盘入口）——修法

- 原因：T49 的 `menu_add_keypad()` 被 `pos_input_surface_purpose_wants_keypad()` 门控（只有 NUMBER/DIGITS/PIN/PHONE 用途才出现在布局菜单）；
  用户从普通输入框找不到入口。**这是设计口子太窄，不是件没编进去**（`strings` 里 `purpose_wants_keypad`/`on_keypad_layout_menu_requested` 都在）。
- 改：① 布局菜单里**无条件**加 `Keypad`；② `select-layout "keypad"` 不再要求 numeric 用途（numeric 用途仍会自动选中 keypad，行为不变）。
- 件：`out/stevia-059-rebase-20261202/phosh-osk-stevia.keypad-entry` = `7d3291b30b106b30f32cf38889a72d22f4ca8b14ecf84948e08d563cfb2f8a53`（2 275 632 B）；
  已装到 `/usr/bin/phosh-osk-stevia`（divert/hold 仍在位，回滚件 `.dpkg-dist` = `23b83b5b…`），`systemctl --user restart mobi.phosh.OSK` 后进程在。
- 编译注记：`out/sysroot-sid-arm64` 在 lane H5 刷新 gnome-desktop 后**库不自洽**（链接报 `pcre2_*@PCRE2_10.47`、`gly_loader_set_sandbox_selector` 未定义），
  本轮用 `meson configure -Dc_link_args="-Wl,--allow-shlib-undefined"` 过链接（设备侧库是自洽的）；**sysroot 需要一次整包刷新**，见 §5。

## 2 #6 符号层左右空白——静态取证（我们的补丁不碰这一层）

- 符号层几何由 **`src/pos-osk-widget.c`** 决定（`add_common_keys_pre/post`：每层在首/尾行插入 `123`/`{=<`/`ABC`/⌫/⏎，并用 `row->width` 记账）。
- 我们这 11 枚补丁改的文件（`git apply` 后逐枚统计）：`src/pos-input-surface.c` ×7、`src/ui/keypad.ui`、`src/ui/input-surface.ui`、
  `src/pos-vk-driver.c`、`src/pos-keypad.c`、`src/layouts/terminal.json`、`src/completers/pos-completer-pipe.c`、`po/*`、`meson.build`。
  **`src/pos-osk-widget.c` 一行未改**；符号层的键表数据来自包内 `/usr/share/phosh-osk-stevia/layouts.json`（与 Debian 件同源、未改）。
- ⇒ 「左右空白」不是本地补丁残留。两种可能：① 上游 0.59 该层行宽记账本身留白（`row->width` 与列数不整除时两侧摊平）；
  ② 用户看到的是 **keypad 的符号视图**（`pos_keypad_set_symbols_visible()` 那套），其按键在 `src/ui/keypad.ui` 里是固定 `left-attach/width` 网格
  —— 而**我们在线 patch 里给 keypad 加过一枚 `btn_layout_menu`（row 4，width 4）**，若符号视图隐藏了该行却没有回收空间，就会留出一条空白。
- 分辨办法（一条命令，10 分钟内可跑完）：装回 `.dpkg-dist`（Debian 0.59.0-1）后做同一操作截图对比 ——
  同样留白 ⇒ ①上游；无留白 ⇒ ②我们的 keypad.ui patch，按「只在数字行显示该键 / 让它跟随视图一起隐藏」修。

## 3 #7 foot 焦点——协议层事实

- 设备上 `wayland-info` 现测（见 §4 的工具坑）：`zwp_text_input_manager_v3` v2、`zwp_input_method_manager_v2` v1 **都在**；
  `foot 1.28.0 +pgo +ime …` 的二进制里有 `zwp_text_input_manager_v3`/`zwp_text_input_v3` 字符串 ⇒ **foot 不是「不支持 text-input」**。
- 现象链：foot 只在**焦点进入**时发 `enable`；用户下滑收起 OSK 是 stevia 侧自己隐藏，**foot 的焦点没变** ⇒ 再点输入框不会重发 `enable/commit` ⇒
  stevia 收不到新的输入意图，OSK 不回来。这正是用户的猜测「foot 始终被判定为输入焦点 ⇒ 输入意图不刷新」。
- 归属：**上游 gap**（foot 侧不发、或 stevia 隐藏后应主动 `deactivate` 让客户端重发）。本机可验证的判据 = 在 foot 里用「切窗口再切回来」制造一次真焦点变化 ⇒ OSK 应回来（真手指 1 次即可）。
- 记录：`TASKS/next/T98.md`（新开，含修法候选：stevia 隐藏时发 `deactivate` / foot 在 pointer 事件后重发 enable）。

## 4 顺带修正的两个假红（都因设备上工具/路径变了）

1. **`wayland-info` 在 forky 迁移后不在设备上**（`env: "wayland-info": 没有那个文件或目录`）⇒ 之前「`wayland-info | grep -c wp_linux_drm_syncobj_manager_v1` = 0」被当成了「syncobj 没广告」，
   据此立的 **T97 前提不成立**。装回 `wayland-utils 1.3.0-1` 后现测：**58 个 globals，`wp_linux_drm_syncobj_manager_v1` = 1**（patch 生效），
   `zwp_text_input_manager_v3` / `zwp_input_method_manager_v2` 也在。T97 已按「前提不成立」结项。
2. **AT-SPI 探针取错 bus 名**：设备上是 `/run/user/1001/at-spi/bus_0`（at-spi2 新版），探针只找 `…/at-spi/bus` ⇒ rc=5「no at-spi bus」。
   已改 `scripts/atspi-probe.py` 按序试 `bus`/`bus_0`/`bus_1`。
   另：stevia 默认不注册 AT-SPI，给它加 `GTK_A11Y=1`（`/etc/systemd/user/mobi.phosh.OSK.service.d/10-a11y.conf`，已上机）后 `a11y-dump --app phosh-osk-stevia` 能列出按键名（digits/`ABC`/`#`/`∗`）。

## 5 待办（按优先级）

1. `out/sysroot-sid-arm64` 整包刷新到自洽（现在混了 forky/trixie 的 pcre2/gly/pixbuf）—— 否则每次重编都要 `-Wl,--allow-shlib-undefined`。
2. #6 的一次 A/B 目视（上面 §2 的分辨办法）；若确认是 keypad.ui patch ⇒ 按「跟随视图隐藏」修。
3. #7：stevia 隐藏时补 `deactivate`（本机补丁，先看上游 0.59 是否有意为之）。
4. H2 的用户复验（布局菜单里现在应始终有 `Keypad`）。
