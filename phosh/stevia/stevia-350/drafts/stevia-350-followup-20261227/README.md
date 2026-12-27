# stevia !350 follow-up 补丁备料（2026-12-27）— **未外发、未上机、未部署**

基线：!350 现 head `0079e0375fa38e5cdf8f2ae330293088093a61d9`（本地 `/tmp/stevia-rework-2626`
`mr350-rework`；其中 `src/pos-osk-widget.c` 与上机件 `1e2295d` blob 相同 `f4dd8ad3…`）。
本目录只有 host 侧补丁与单测；**未 push、未评论 MR、未发 issue、未上机、未部署任何件**。
状态词仅用：**未解 / 未证实 / 未上机 / 未部署**。

## 1 目录内容

| 文件 | 对应任务 | 说明 |
|---|---|---|
| `0003-osk-widget-Ignore-key-lookups-outside-the-keyboard.patch` | `t-20261227-56c1d8` | `locate_key()` 补垂直越界（`y < off_y`、`row_num >= layer->n_rows`）；`button_release_event()` NULL 改 `cancel_press`；`test-osk-split-layout.c` 增 2 个单测 + 修既有 spacer 测试的 key_height 假设 |
| `0004-osk-widget-Ignore-long-presses-on-spacers.patch` | `t-20261227-b7259d` | 采 **B①**：`on_long_pressed()` 入口 `if (key == NULL) return;`（并把 `g_debug` 放到 guard 之后）；`test-osk-widget.c` 增 `/pos/osk-widget/long_press_spacer` |
| `logs/red-*.log` | 两任务 | 修前（只加测试、不改源码）qemu-aarch64 下实测失败原输出 |
| `logs/green-*.log` | 两任务 | 修后两测试可执行文件 TAP 原输出 |
| `logs/meson-setup-f2.log` | — | aarch64 交叉配置（`--cross-file=/tmp/svbuild/cross-aarch64-test.ini`） |
| `logs/meson-test-f2b.log` | — | 两补丁同时应用后 `meson test` 全量 14/14 OK |

两枚补丁均针对 `0079e03` 生成，**可独立或按序 `git apply`**（本机校验）：

```sh
# 在 0079e03 的干净 worktree 上：
git apply --check 0003-*.patch                 # rc=0
git apply --check 0004-*.patch                 # rc=0
git apply 0003-*.patch && git apply --check 0004-*.patch   # rc=0（A 后 B）
```

## 2 host 构建 / 测试命令（既有 stevia 模式：aarch64 交叉 + qemu）

```sh
# 源树：/tmp/stevia-followup-b（0079e03 + 0003 + 0004）
meson setup /tmp/svbuild/_f2 --cross-file=/tmp/svbuild/cross-aarch64-test.ini \
  -Dtests=true -Dgtk_doc=false -Dman=false -Dbuildtype=debugoptimized
ninja -C /tmp/svbuild/_f2
cd /tmp/svbuild/_f2 && xvfb-run -a meson test --print-errorlogs   # rc=0, 14/14 OK
```

单测原命令（`S=/home/xuqianhui/y700-elden/device/out/sysroot-sid-arm64`）：

```sh
QEMU_LD_PREFIX=$S GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR=/tmp/svbuild/_f2/data \
  NO_AT_BRIDGE=1 G_DEBUG=gc-friendly,fatal-warnings MALLOC_CHECK_=2 GDK_BACKEND=x11 \
  xvfb-run -a qemu-aarch64 /tmp/svbuild/_f2/tests/test-osk-split-layout
# ok 1..6（含 locate-key-out-of-bounds、button-release-on-spacer），rc=0

QEMU_LD_PREFIX=$S GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR=/tmp/svbuild/_f2/data \
  NO_AT_BRIDGE=1 G_DEBUG=gc-friendly,fatal-warnings MALLOC_CHECK_=2 GDK_BACKEND=x11 \
  xvfb-run -a qemu-aarch64 /tmp/svbuild/_f2/tests/test-osk-widget
# ok 1..5（含 long_press_spacer），rc=0
```

修前对照（同测试、同构建，仅回退源码两处修复）：

- `logs/red-test-osk-split-layout.log`：`ok 3 spacer-not-pressable` 后
  `not ok /pos/osk-split-layout/locate-key-out-of-bounds … 'pos_osk_widget_locate_key (… off_y - 1)' should be NULL`
  （`off_y - 1` 被截断映射到 row 0 返回 `q`）；此前只测负 row 时同处会命中
  `pos-osk-widget-FATAL-CRITICAL: pos_osk_widget_locate_key: assertion 'row_num < self->layout.n_rows' failed`。
- `logs/red-test-osk-widget.log`：`not ok /pos/osk-widget/long_press_spacer -
  pos-osk-key-FATAL-CRITICAL: pos_osk_key_get_label: assertion 'POS_IS_OSK_KEY (self)' failed` → `Bail out!` rc=134。
- 修后：`logs/green-*.log` 全 OK（rc=0）；`logs/meson-test-f2b.log` 14/14 OK。

## 3 与 !350 / 未决 T4 的关系

- `0003` 只改 `locate_key` 出界返回值与 `button_release_event` 的 NULL 分支；**不改** `KEY_DRAG` 逐键提交语义，
  不替 `t-20261227-9896f4`（T4 key-drag A1/A2 裁决）做任何决定。若后续用户选 A1（释放键=落点键），
  `locate_key` 出界返回 NULL 正好可直接用于“松在键盘外=取消”。
- `0004` 只给 `on_long_pressed` 加 `key == NULL` 早退；正常键（space cursor / caps shift / 带音标字符）路径不变。
- 两补丁不含新 API/schema/布局数据变更；不改 `fixture-draft-20261226.md` 的 T4 期望文字。
- 设备窗口动作（**未上机**）：重跑 T3（长按 central spring）验 `pos_osk_key` 计数=0 并把夹具该观察项升硬判；
  raw journal `PRIORITY` 字段仍**未证实**（夹具 `journal_counts()` 按文本 `"critical"` 计数是盲区）；
  T4 按用户对 `t-20261227-9896f4` 的裁决再跑。
