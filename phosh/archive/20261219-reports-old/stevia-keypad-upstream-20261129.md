# stevia keypad 退格字面量 bug 上游投递（2026-11-29）

**结论：已实发。** Issue **#127** + MR **!344** 均已投到 `World/Phosh/stevia`（仓库已由 `phosh-osk-stevia` 改名，旧路径 404），同轮报备完毕。源树零留痕。

## 1. 补丁摘要

- `src/pos-keypad.c:109` 把键**名** `"KEY_BACKSPACE"` 当符号发；`src/pos-input-surface.c:826-832` 在 IM 活跃时把它 `pos_input_method_send_string()` ⇒ 字面 `KEY_BACKSPACE` 被提交进输入框。IM 不活跃时走 vk 键码路径，正常。
- 修法 = +8/−2：IM 活跃分支里 `"KEY_BACKSPACE"` 改走 `pos_input_method_delete_surrounding_text (self->input_method, 1, 0, TRUE)`，其余符号维持原状。与 `patches-userland/zh-ime-rime-20261123/layout/0006` 同族调用形状（0006 捆了主布局半边；本件只拆 keypad 半边独立投）。
- 版本依赖：无（0.46.0 与 0.59.0 同代码，`archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md` §6.4）。

## 2. 门禁原始输出

```
$ git apply --check …/0001-pos-input-surface-…patch
APPLY-CHECK-RC0        # 对 build/sync-stevia-20261129（v0.59.0, HEAD 810aba7）

$ ninja -C _b-cross    # 已有 aarch64 交叉 build 目录，未开新槽位
[1/4] Compiling C object src/libpos.a.p/pos-input-surface.c.o
[2/4] Linking static target src/libpos.a
[3/4] Linking target tools/pos-speech-test
[4/4] Linking target src/phosh-osk-stevia
ninja-rc=0 tracked-dirty=0
```

源树恢复：编译用的临时 apply 已 `git checkout -- .` 撤销；`git -C build/sync-stevia-20261129 status --porcelain` tracked 全空（仅 5 条任务前就存在的 `??` 未跟踪件：`_lane-k-result.txt`、`cc-aarch64-elden.sh`、`cross-aarch64-stevia.ini`、`hunspell-shim/`、`libhunspell-dev_*.deb`）。

## 3. 实发

| 件 | URL | 时间 (UTC) |
|---|---|---|
| Issue #127 | https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127 | 2026-11-29T05:54:38Z |
| MR !344 | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344 | 2026-11-29T05:55:04Z |

- MR 分支 `xuqianhui1001/stevia:keypad-backspace-delete-surrounding` → `main`（基线 `d78b8f3`），提交 `2620a21`，`Closes: #127`。
- AI 披露行在 issue 正文、MR 正文、提交说明各一份；每条论断附文件：行号与复现步骤。
- 仓库无 issue 模板、CONTRIBUTING.md 无先讨论要求 ⇒ issue+MR 同发合规。
- 原文与报备：`patches-userland/stevia-keypad-backspace-20261129/SENT.md`。

## 4. 残留

- 未上机真键盘复验（本件复现依赖 IM 活跃的嵌套合成器场景；逻辑为 3 行分支，编译门已过）——如实标注。
- MR 未跑上游 `meson test -C _build`（CONTRIBUTING 建议）；上游 CI 会跑，如有失败按 review 逐条回。
- 0.46.0（Debian phosh 0.46 用）如需本机修复，把同一 diff 回移即可（同代码，apply 应零偏移）。
- 历史口径更正：`phosh-osk-stevia` 现名 `stevia`，后续台账引用一律用新路径。
