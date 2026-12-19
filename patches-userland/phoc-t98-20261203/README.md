# phoc T98 本地补丁：按下文本区即重新 activate 输入法（2026-12-03）

> 基线 = `~/elden-cache/wt/phoc-059-rebase-20261202`（phoc **v0.59.0** + 在役 7 枚本地 commit，
> HEAD `0edc953`；= 在役件 `out/phoc-059-rebase-20261203/phoc` `9e422d7b…` 的源码树）。
> 配套 stevia 件 = `../stevia-059-rebase-20261202/13-ime-activate-on-press.patch`（两件缺一不可）。
> 立项 = `TASKS/next/T98.md`；判定链与上机验收见 `archive/20261219-reports-old/t98-ime-deactivate-20261203.md`。

## 1 为什么改 phoc（而不是只改 stevia）

用户链路：foot 里**下滑收起 OSK → 再点输入区，OSK 不回**；切窗口再切回来（真焦点变化）才回。

源码事实（三处，行号现查）：

| 环节 | 读数 |
|---|---|
| 客户端 | foot 1.28.0 `ime.c:55-81 enter()` → 无条件 `ime_enable()` → 发 `enable()+commit()`；`leave()` → `disable()`。**焦点不变就不会再发 enable** |
| compositor | phoc `input-method-relay.c:269-292 handle_text_input_enable` 是唯一由客户端触发的 `activate_osk()` 入口（另一处 = `show_input_panel`，text-input-v3 无此请求） |
| 协议 | `zwp_input_method_v2` **没有** deactivate 请求 ⇒ IM（stevia）无法自己结束会话；`deactivate`/`activate` 只能由 compositor 发 |

⇒ 「隐藏时逼客户端重发 enable」在 IM 侧不可实现。唯一能发出「输入意图刷新」的实体是 **compositor**：
本补丁让 phoc 在**按到「输入法已启用」的 surface** 时重发一次 `activate`（复用现成 `activate_osk()`：`send_activate` + `im_done` + `elevate_osk`）。

## 2 补丁清单

| 文件 | 改动 |
|---|---|
| `src/input-method-relay.c` | 新函数 `phoc_input_method_relay_im_activate()`：`input_method` 存在 **且** `phoc_input_method_relay_is_enabled(self, surface)`（该 surface 的根 surface == 已聚焦 text-input 的 focused_surface **且** `current_enabled`）才 `activate_osk()`；否则 `g_debug` 后直接返回 |
| `src/input-method-relay.h` | 导出声明 |
| `src/cursor.c` | 两处按下路径各一行调用：`phoc_cursor_press_button()`（仅 `state == WLR_BUTTON_PRESSED` **且** 该事件没被 shell-reveal 手势吃掉；`phoc_handle_shell_reveal()` 的结果提成一个局部变量，语义不变）、`phoc_cursor_handle_touch_down()`（与 `im_submit` 同处） |

**阴性对照（硬要求）**：`phoc_input_method_relay_is_enabled()` 是既有函数（`input-method-relay.c:687-705`），
它要求 `focused_surface` 的根 surface 与按下 surface 相同 **并且** `text_input->input->current_enabled`；
不满足则本补丁的调用在 `activate_osk()` 之前返回。⇒ 按非输入区 / 客户端自己 disable 了 text-input（如视频播放器控制条）都不弹键盘。
`verify.sh` 把这条结构钉死（含变异测试，见 §4）。

## 3 落法 / 编译

```sh
cd ~/elden-cache/wt/phoc-059-rebase-20261202
git apply --check /home/xuqianhui/y700-elden/patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch   # rc=0
git apply        …同路径…
export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64
ninja -C /tmp/phoc059-abi21-build -j12        # 7/7（重编 relay+cursor，重链 libphoc.a/.so + 两个可执行）
patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059' src/phoc
```

- **编环境坑（本轮新增，PITFALLS 候选）**：`build/tools/cc-aarch64-trixie.sh` 里 `--sysroot` 取 `$ELDEN_AARCH64_SYSROOT`，
  **不导出时默认 `out/sysroot-trixie-arm64`** ⇒ 链接期报 `libglib-2.0.so: undefined reference to pcre2_match_8@PCRE2_10.47`
  等一大堆（trixie 层的 pcre2/libwacom 比 sid 层旧），看着像「sysroot 不自洽」，实际只是没给 env。
  导出 env 后**不需要** `-Wl,--allow-shlib-undefined`。
- 产物 `out/phoc-t98-20261203/phoc`：839 608 B、`sha256 82c0c595…`、max GLIBC **2.38**、`NEEDED` 17 项与在役件**逐项相同**、
  `preinstall-soname-check.sh` = `NEEDED 17 项全部可在设备解析`。`libwlroots-0.20.so` 未变（在役 `49eaa821…` 继续用）。

## 4 `verify.sh`（静态自检 + 变异测试）

```console
$ sh patches-userland/phoc-t98-20261203/verify.sh
OK   存在 0001-input-method-activate-on-press.patch (123 行)
OK   phoc_input_method_relay_im_activate 存在
OK   guard(第 11 行) 先于 activate_osk(第 19 行)
OK   is_enabled() 要求 text_input->input->current_enabled
OK   cursor.c 调用点 = 2（pointer-press + touch-down）
OK   pointer 调用点位于 state == WLR_BUTTON_PRESSED 之后
OK   input-method-relay.c 里 activate_osk 引用 = 4（无多余调用点）
OK   handle_activate：信号在早退之前（重复 activate 也能被看见）
OK   on_input_method_activate 含判据 pos_input_method_get_active / …get_visible / input_surface_can_show
OK   pos-app 已连接 input-method::activate
== 结论：静态自检全部通过
```

变异测试（都能被判死）：删掉 `is_enabled` 那道 guard ⇒ `FAIL guard 不在 activate_osk 之前`；
在 `cursor.c` 加一处无 guard 调用 ⇒ `FAIL cursor.c 调用点 = 3（期望 2）`；
删 stevia 的 `pos_input_method_get_active` 判据 ⇒ `FAIL 缺判据 …`。

## 5 部署 / 回滚

部署归父代理（`scripts/phoc-059-rebase-install.sh` 已在用，同一 `elden-phoc-059-override` divert + `apt-mark hold phoc` 面）：

- 装：把 `out/phoc-t98-20261203/phoc` 与 `out/phoc-059-rebase-20261203/libwlroots-0.20.so`（在役同一件 `49eaa821…`）
  scp 到设备同一目录后 `sh phoc-059-rebase-install.sh --install ./phoc ./libwlroots-0.20.so`（脚本要两个参数）。
- 回滚：`out/phoc-059-rebase-20261203/phoc`（在役 `9e422d7b…`）或 `/usr/bin/phoc.dpkg-dist`（Debian 原件 `0f2b6bd8…`）。
- 卸载/回滚后**必须**同时回滚 stevia（`out/stevia-059-rebase-20261202/phosh-osk-stevia`）—— stevia 那半单独存在时行为与今天相同（无回归），
  但 phoc 那半单独存在时会反复发 `activate`（stevia 忽略之，同样无回归）：两半各自单边都不会坏，只是不生效。
