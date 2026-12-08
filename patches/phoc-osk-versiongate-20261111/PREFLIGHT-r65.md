# PREFLIGHT-r65 — activate_osk on enable（G-E3a 版本门）并入 0.59 栈

> 性质：**并入记录**（2026-12-08，第六十五轮 lane b）。补丁本体未改。
> 定因与上游表态见 `reports/g-e3a-gtk3-text-input-upstream-20261208.md`；
> 本文件只回答「并进 phoc 0.59 + ime-popup 栈后是否仍然成立」。

## 1. 并入对象

- 基线 `phoc` `5180895`（v0.59.0-8），前置 = `patches-userland/phoc-ime-popup-20261129/0001..0003`。
- 本补丁 1 hunk：`src/input-method-relay.c` `handle_text_input_enable()`，
  删掉上游 `832125ad` 引入的
  `if (wl_resource_get_version (...) >= ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION) return;`。

## 2. apply 读数

| 场景 | rc | 备注 |
|---|---|---|
| 对干净 `5180895` | **0** | 偏移 +1 行 |
| 前置 popup 0001..0003（本轮主链） | **0** | 偏移 +28 行（0001 在 relay 上方加的内容） |
| 放在 popup 系列**之前** | **0** | 之后 0001..0003 也全部 rc=0；`diff -r src/` 与主链 **IDENTICAL** |

⇒ 与 popup 系列**无顺序耦合**，同一棵树随便先谁；本轮取「popup 0001..0003 → versiongate」
（便于把 popup 系列当作可整体投上游的单元）。

## 3. 编译与生效证据

`ninja -j8 src/phoc` rc=0（559/559）。二进制里该门**确实消失了**：

```
$ aarch64-linux-gnu-objdump -d --disassemble='handle_text_input_enable' out/phoc-stack-r65/bundle/phoc
00000000000595e8 <handle_text_input_enable>:
   ...
   59604: mov x0, x1
   59608: b   59264 <activate_osk>      ← enable 直接跳 activate_osk
$ ... | grep -c wl_resource_get_version  →  0
```

（完整输出 = `out/phoc-stack-r65/logs/07-artifact-analysis.log`。）

## 4. 上机前须知

- 本补丁**是行为改动**（focus 到输入框即发 `activate`），与 ime-popup 栈叠加后
  「先 activate/done → popup 拿到 `client_active` 再 map」的时序更有利，但**同一条上机判据必须
  同时判两件事**（键盘弹 + popup 位置），清单见 `reports/phoc-stack-r65-20261208.md` §4。
- 本补丁无上游对应 commit，属本地策略；随栈上机件不带 `Signed-off-by`，投递面另议。
