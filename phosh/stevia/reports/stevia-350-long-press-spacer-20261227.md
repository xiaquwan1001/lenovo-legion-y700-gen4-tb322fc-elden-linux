# stevia !350 长按 central spring 断言分叉：采 B①（t-20261227-b7259d）— 2026-12-27

- 性质：**host-only 落地 + 单测**。设备窗口验证非必需，**未上机**；未部署；未外发（无 push/评论/issue/MR 改动）。
- 基线：!350 现 head `0079e0375fa38e5cdf8f2ae330293088093a61d9`；源码工作树 `/tmp/stevia-followup-b`。
- 补丁/日志：`phosh/stevia/stevia-350/drafts/stevia-350-followup-20261227/`。
- 状态词仅用：**未解 / 未证实 / 未上机 / 未部署**。

## 0. 裁决与结论（数字先行）

| 项 | 结论 | 状态 |
|---|---|---|
| 形态裁决 | 按任务/acceptance 推荐采 **B①**：`on_long_pressed()` 入口 `if (key == NULL) return;`（并把 `g_debug` 放到 guard 之后，否则调试行仍求值 getter 触发断言） | 已落地（host） |
| host 单测 | 新增 `/pos/osk-widget/long_press_spacer`（us-split 布局，长按 row0 中央 spring：无弹窗/无输入/mode=KEYBOARD）+ 阳性对照（长按 `e` 仍弹候选） | PASS（`logs/green-test-osk-widget.log`） |
| 修前对照 | 只加测试不改源码：`not ok … pos-osk-key-FATAL-CRITICAL: pos_osk_key_get_label: assertion 'POS_IS_OSK_KEY (self)' failed` → `Bail out!` rc=134 | 已复现（`logs/red-test-osk-widget.log`） |
| 断言级别口径 | `g_return_val_if_fail` = **`G_LOG_LEVEL_CRITICAL`**（host 既有复现 + 本次 `g_test` FATAL-CRITICAL）；设备 journal 文本不含 `"critical"` 字样，夹具按字符串计数是盲区；设备 raw journal `PRIORITY` 字段仍**未证实** | 未上机 / 未证实 |
| 设备窗口 | T3 长按 central spring 的 `pos_osk_key=20` 期望应归零；夹具观察项升硬判（`pos_osk_key==0`）与按 `PRIORITY` 计数 **未部署**（脚本升级待下一窗口，当前未改） | **未上机 / 未部署** |
| 上游 issue/评论 | 本轮不决策、不外发（外发前需用户批准） | 未外发 |

## 1. 根因与补丁

- 长按手势挂在 `PosOskWidget`（`GTK_TYPE_GESTURE_LONG_PRESS`，capture phase），键不是 widget，无法按 key 禁用；
  按下路径对 spacer 有 `if (key == NULL) return` guard（`key_press()`），但长按回调 `on_long_pressed()` 没有。
  `locate_key()` 对 spacer 返回 NULL 后，`g_debug`/`get_symbol`/`get_use`/`get_symbols` 连续调 5 个
  `pos_osk_key_get_*`，每个 `g_return_val_if_fail(POS_IS_OSK_KEY(self), …)` 打一条 critical（每朝向 1 次
  长按 spring × 5 条、四朝向共 20 条，与 `checks-T3.tsv:94` `pos_osk_key=20` 吻合）。
- 补丁：`phosh/stevia/stevia-350/drafts/stevia-350-followup-20261227/0004-osk-widget-Ignore-long-presses-on-spacers.patch`
  - `src/pos-osk-widget.c` `on_long_pressed()`：取 `key = locate_key(...)` 后、`g_debug` 前加
    `if (key == NULL) return;`（spacer/不可按位置 => no-op，与 `key_press` 的 guard 对齐）。
  - `tests/test-osk-widget.c`：`SlideFixture` setup 抽出 `slide_fixture_init()` 以支持 us-split；
    新增 `split_slide_fixture_setup()` 与 `/pos/osk-widget/long_press_spacer`。
- 语义：正常键长按（space 光标模式、caps shift caps lock、带音标字符候选）路径不变；spacer 长按由 5 条 critical
  变 0 条；无新 API/schema/行为变更。

## 2. 验证记录（host；aarch64 交叉 + qemu-aarch64 + Xvfb）

```sh
meson setup /tmp/svbuild/_f2 --cross-file=/tmp/svbuild/cross-aarch64-test.ini \
  -Dtests=true -Dgtk_doc=false -Dman=false -Dbuildtype=debugoptimized
ninja -C /tmp/svbuild/_f2
cd /tmp/svbuild/_f2 && xvfb-run -a meson test --print-errorlogs
```

- 修前（源码回退、测试保留）：`logs/red-test-osk-widget.log`：
  `not ok /pos/osk-widget/long_press_spacer - pos-osk-key-FATAL-CRITICAL: pos_osk_key_get_label: assertion 'POS_IS_OSK_KEY (self)' failed`，rc=134。
- 修后：`logs/green-test-osk-widget.log` 5/5 OK（含 `long_press_spacer`），rc=0；
  全量 `logs/meson-test-f2b.log` **14/14 OK**（rc=0，含 0003+0004 联合状态）。
- 单独应用 0004 到 `0079e03`：`git apply --check` rc=0；与 0003 互不影响。

## 3. 未解 / 未证实 / 未上机（下一步设备窗口）

- **未上机**：未重跑 T3/T4；`pos_osk_key==0` 只是 host 单测证明；设备 raw journal `PRIORITY` 字段**未证实**。
- 下一设备窗口建议（未部署/未改脚本）：
  1. 部署带 0004 的构建物，重跑 T3 四朝向长按 central spring，确认 `pos_osk_key=0`、无输入/无弹窗/无 critical；
  2. 把夹具 `journal-pos-osk-key-assertion-observation` 从观察项（SKIP）升硬判 `pos_osk_key == 0`；
  3. `journal_counts()` 的 critical 计数改按 `journalctl -o json` 的 `PRIORITY <= 2`（或 `journalctl -p crit`），
     并落盘 raw journal 行，纠正“文本无 critical 字样”的盲区；
  4. 重跑 T4 须等用户对 `t-20261227-9896f4` 的裁决；本补丁不改 `KEY_DRAG` 逐键提交语义。
- **未解**：`on_long_pressed()` 的其他 NULL 来源（如 `locate_key` 出界）也被同一 guard 吞掉为 no-op，对长按合理。
