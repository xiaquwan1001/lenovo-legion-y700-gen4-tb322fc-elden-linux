# PREFLIGHT-r65 — 三枚 ime-popup 补丁对 phoc 0.59 的 apply/编译预检（第六十五轮 lane b）

> 性质：**预检记录**（2026-12-08）。补丁本体与本目录其余文件**未改一字**；本文件只记读数。
> 基线树 = `phoc` `v0.59.0-8-g5180895`（`51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`），
> 由 `build/phoc-mr-20261128` 的 git 仓 `git worktree add --detach` 到 `out/phoc-stack-r65/phoc-src`。
> 完整读数（含 versiongate 并入、产物检验、日志路径）= `reports/phoc-stack-r65-20261208.md`。

## 1. 逐枚 `git apply --check`（对干净 `5180895`）

| # | rc | 备注 |
|---|---|---|
| 0001 input-method | **0** | 5 文件（`input-method-relay.{c,h}`、新 `input-popup.{c,h}`、`src/meson.build`） |
| 0002 output/render | **0** | 3 文件（`output.{c,h}`、`render.c`） |
| 0003 surface-iteration | **0** | 1 文件；**偏移 -65 行**（它按「0002 已应用」的上下文写的） |

偏移 = 少了 0002 加进来的 65 行。文字上能打上，但**打上的位置不等于它要的语义位置**：
0003 单独打后 `src/output.c` 只剩一个调用点，`phoc_output_input_popups_for_each_surface`
在 `output.c`/`output.h` 里**既无定义也无声明** ⇒ gcc 15（C23）下是隐式声明错误。
实测见 `out/phoc-stack-r65/logs/06-patch-dependency-check.log`。

## 2. 相对顺序（结论）

- **0001 → 0002 → 0003 是编译级严格顺序，不可交换**：
  0002 调用 0001 的 `phoc_input_method_relay_for_each_popup()` 与 `relay->popups`（干净树
  `grep -c popups src/input-method-relay.h` = **0**）；0003 调用 0002 的
  `phoc_output_input_popups_for_each_surface()`。
- **versiongate（`patches/phoc-osk-versiongate-20261111/0001`）与此系列无顺序耦合**：
  它只改 `handle_text_input_enable()`，与 0001 在 relay 里的改动不重叠。两种顺序都 rc=0，
  且 `diff -r src/` **IDENTICAL**（实测）。

## 3. wlroots 兼容性

本树嵌入 `subprojects/wlroots-0.20.x` = **0.20.2**（meson setup 确认 "wlroots as subproject: YES"）。
补丁只用到两个 wlroots 接口，二者在 0.20.2 均在位：

- `wlr_input_method_v2::events.new_popup_surface`（`include/wlr/types/wlr_input_method_v2.h:52`）
- `wlr_input_popup_surface_v2_send_text_input_rectangle()`（声明 `:134`、定义 `types/wlr_input_method_v2.c:153`）

同一头文件在仓内 wlroots **0.18.2** 树上也有这三处（`build/phoc046-edge-swipe/subprojects/wlroots`）
⇒ 补丁**没有**用只有 ≥0.20 才有的 wlroots API；真正的版本约束是 **phoc 0.59 自身内部**
（`phoc_output_for_each_surface`、`render.c` 的层序），不是 wlroots。

## 4. 编译

`meson setup` rc=0（cross aarch64，`-Dembed-wlroots=enabled --default-library=static -Dtests=false`）
→ `ninja -j8 src/phoc` **rc=0，559/559**。

3 条 warning，全部来自本系列自有代码，非 `-Werror`：

```
src/input-popup.h:45:18: warning: redundant redeclaration of 'phoc_input_popup_create' [-Wredundant-decls]
```

原因：`input-popup.h` 与 `input-method-relay.h:63` 各声明一次。**投上游前应删一处**
（属文字整理，不改语义；本 lane 不动补丁）。
