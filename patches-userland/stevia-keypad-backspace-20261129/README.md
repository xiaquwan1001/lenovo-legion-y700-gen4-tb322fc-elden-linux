# stevia keypad backspace → upstream 备料（2026-11-29）

## 判据（真 bug，上游 0.59.0 现存）

- `src/pos-keypad.c:109`：`on_backspace_clicked()` 把键**名**当**符号**发：`symbol_clicked (self, "KEY_BACKSPACE");`
- `src/pos-input-surface.c:826-832`：`on_keypad_symbol_pressed()` 在 IM 活跃时 `pos_input_method_send_string (self->input_method, symbol, TRUE)` ⇒ 字面字符串 `"KEY_BACKSPACE"` 被提交进输入框；IM 不活跃时才走 `pos_vk_driver_*`（键码路径，正常）。
- 真因报告：`archive/20261219-reports-old/t38-keypad-rootcause-20261128.md`（配合 `archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md` §6.4，0.46.0 与 0.59.0 同代码，无版本依赖）。

## 受影响版本

- v0.59.0（`build/sync-stevia-20261129`，HEAD `810aba7` Merge 'rel-0.59.0'）：`src/pos-keypad.c:109`
- v0.46.0：同代码（`src/pos-keypad.c:106`），见 §6.4 矩阵。

## 复现步骤

1. phosh-osk-stevia 0.59.0，任意输入法活跃（IM-based completer，或嵌套合成器走 text-input）。
2. OSK 切到数字键盘，输入框已有一个字符。
3. 按数字面板的退格键。
4. 输入框出现字面 `KEY_BACKSPACE`，而不是删掉一个字符。

## 修法（v2，2026-11-29 11-29 用户转来 CI 红后改）

`on_keypad_symbol_pressed()` 的 IM 活跃分支里，`"KEY_BACKSPACE"` 改走**共用的提交路径**
`pos_input_surface_submit_symbol (self, symbol)`（该路径内 `is_bs` 分支 → `pos_input_surface_handle_backsapce()`
→ 真 `KEY_BACKSPACE` 键事件，并继承长按整词删除），其余符号维持 `send_string`。

**v1 为什么作废**：v1 直接调 `pos_input_method_delete_surrounding_text (self, 1, 0, TRUE)`，
但该请求的长度**以字节计**（`text-input-unstable-v3.xml`）⇒ 只能删 ASCII 一字节，CJK 会删半个字符。
v2 无此问题。⇒ `PITFALLS #775`。

同族参照：`patches-userland/zh-ime-rime-20261123/layout/0006-*.patch`（本机 0.46 口径，主布局 + keypad 捆一起，仍有效）。

## 文件

- `0001-pos-input-surface-Don-t-submit-KEY_BACKSPACE-as-text-from-the-keypad.patch`
- `SENT.md`（实发记录：issue URL + 原文 + 时间戳）

## 门禁

见 `archive/20261219-reports-old/stevia-keypad-upstream-20261129.md`（apply --check / meson 编译原始输出）。
