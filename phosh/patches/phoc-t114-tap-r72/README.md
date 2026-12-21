# phoc T114 本地补丁：输入法 activate 只在「tap」上发，拖拽滚动不再弹 OSK（2026-12-10）

> 基线源码树 = `~/elden-cache/wt/phoc-059-rebase-20261202`（phoc **v0.59.0** + 在役本地补丁，HEAD `0edc953`，
> `git diff --stat` 基线 = 4 文件/99 行）。
> 前置补丁 = `../phoc-t98-20261203/0001-input-method-activate-on-press.patch`（本补丁是它**之后**的增量，不替代它）。
> 定因 = `reports/ux-ime-line-r72-20261210.md` §① 第 1 行 / §② 第 1 条；本轮落地报告 = `reports/phoc-t114-tap-r72-20261210.md`。

## 1 问题（一行）

T98 让 phoc 在**按到「输入法已启用」的 surface** 时重发 `activate`，目的 = 收起 OSK 后再点输入框能弹回来。
但触摸路径那次调用挂在 **touch down**（`src/cursor.c` `phoc_cursor_handle_touch_down()`）——
**一次拖拽滚动的 touch-down 和一次点击在协议层没有区别** ⇒ 焦点在输入框的页面上，用户「滚一下就弹键盘」（T114）。

## 2 改法（只改 phoc 侧，不动 stevia、不动上游语义）

| 位置（改前行号，以 `reports/ux-ime-line-r72-20261210.md` 口径） | 改动 |
|---|---|
| `src/cursor.c:37` 后 | 加两个阈值宏：`PHOC_TAP_MAX_DISTANCE 10.0`（逻辑 px）、`PHOC_TAP_MAX_DURATION_MS 400` |
| `PhocCursorPrivate` | 加 `tap` 记录：`pending / touch_id / x / y / time_msec` |
| `phoc_cursor_handle_touch_down()`（改前 `:1654`） | **不再**调 `phoc_input_method_relay_im_activate()`，改为记录 `(touch_id, lx, ly, time_msec)`；进入本函数先把上一条记录清掉（多指场景以最后一指为准） |
| `phoc_cursor_handle_touch_up()`（改前 `:1650-1672`） | 抬手时判 `(Δx²+Δy²) ≤ 10² 逻辑 px` **且** `Δt ≤ 400 ms` 才调 `phoc_input_method_relay_im_activate()`；判完立刻清 `pending`（触摸被 cancel 的早退分支也算清掉） |
| `phoc_cursor_press_button()`（改前 `:1444`） | **不动**：鼠标按下即明确意图，保持原样 |

**不碰**：`activate_osk()` 本体、`phoc_input_method_relay_im_activate()` 本体（含它的 `is_enabled()` 阴性对照）、
`relay_disable_text_input()`、`im_submit()` 调用点、焦点/状态机其它语义。

**为什么阈值取 10 px / 400 ms**：10 逻辑 px ≈ 3 物理 px @ scale 3 —— 落在 libinput 的 touch 抖动范围内，
又远小于任何一次有意的滚动位移（一次翻页 ≥ 数十 px）；400 ms 是「点一下」的上限，长按（≥ 500 ms）不算 tap。

## 3 途中修掉的一个自伤 bug（必须记）

第一版在 `send_touch_up()` **之后**读 `point->surface`。`send_touch_up()` → `wlr_seat_touch_notify_up()`
在 `subprojects/wlroots-0.20.x/types/seat/wlr_seat_touch.c:216-228` 里 **`touch_point_destroy(point)`** ⇒
`point` 已释放，`point->surface` 是 use-after-free。上机后表现为会话静默死亡（phoc 无任何错误行就退出）。
定版改为**先取 `struct wlr_surface *surface = point->surface;` 再发 up**（与 `phoc_cursor_press_button()` 的用法一致）。

## 4 落法 / 编译

```sh
cd ~/elden-cache/wt/phoc-059-rebase-20261202
git apply --check /home/xuqianhui/y700-elden/patches-userland/phoc-t114-tap-r72/0001-cursor-only-activate-im-on-tap.patch  # rc=0
git apply        …同路径…
export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64
ninja -C /tmp/phoc059-abi21-build -j8      # 7/7，rc=0，0 warning（只重编 cursor.c + 重链）
patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059' src/phoc
```

产物：`out/phoc-t114-tap-r72/phoc`（839 656 B，`sha256 345d1e64…`）。

## 5 部署 / 回滚（同一 divert 面 `elden-phoc-059-override` + `apt-mark hold phoc`，PITFALLS #654）

- 装：`sh scripts/phoc-059-rebase-install.sh --install <phoc> <libwlroots-0.20.so>`（脚本要两个参数；libwlroots 在役件 `49eaa821…` 未变，可原样再装一次）。
- 一键回滚（设备上，root；备份件 = 上一版自编件 T98 `82c0c595…`）：
  ```sh
  install -m 0755 /root/bak-ux-r72/phoc-82c0c595-20261203 /usr/bin/phoc && systemctl restart greetd
  ```
- 彻底回 Debian 原件：`cp -a /usr/bin/phoc.dpkg-dist /usr/bin/phoc && systemctl restart greetd`。
