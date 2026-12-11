# stevia「接了外接键盘 ⇒ 屏幕键盘收敛成只剩候选词一栏」（第七十七轮，2026-12-11）

> 基线 = 在役件的源状态（源树 `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`，
> `git diff` 未暂存部分 = T116/T117 那几枚；该状态 `ninja -C _b-059-rebase` 出件 =
> `dd0e9ac34dcae10e…` 2 278 216 B = 设备上在役的 `/usr/bin/phosh-osk-stevia`，本轮实测）。
> 定因/口径来源 = `reports/ux-extkbd-candidate-bar-r77-20261211.md`（检测通道对比、热插拔时间线、
> 「无实体键盘不误判」论证、上机与回滚步骤）。

| # | 补丁 | 改什么 | 行数 |
|---|---|---|---|
| 01 | `01-0017-gschema-ext-kbd-candidate-bar.patch` | 新增 `mobi.phosh.osk ext-kbd-candidate-bar`（`b`，**默认 `false` = 现行为**） | 10+/0− |
| 02 | `02-0018-ext-kbd-candidate-bar.patch` | `PosHwTracker` 新增 `has-hw-kb` / `candidate-bar-only` 两个只读属性，并在该键打开时不再抑制 OSK（`allow-active`）；`PosInputSurface` 新增 `candidate-bar-only` 属性（隐藏 `deck`、取消 `min-height` 地板）；`PosApp` 把两者 bind 起来 | 132+/4− |

**顺序**：01 → 02（02 的代码读 01 的键；文本上互不依赖，可分别 `--check`）。

## 为什么不是「手动开关」重开 T118

`../stevia-T118-candidate-only-r72/`（`candidate-bar-only` 键 + 隐藏 deck）已经证明「只剩候选栏」这个
**画面**可以做到，且已验证 schema 缺键会让进程在 `main()` 早期 abort（`PITFALLS #903`）。本组补丁把它
接上**自动检测**（`zphoc_device_state_v1` 的 KEYBOARD 能力位，stevia 早已绑定并消费该协议），
默认关闭，因此对现有行为零影响。

## 与 `ignore-hw-keyboards` 的关系（语义表）

| `ignore-hw-keyboards` | `ext-kbd-candidate-bar` | 有外接键盘时 OSK | `has-hw-kb` |
|---|---|---|---|
| false（默认） | false（默认） | **不显示**（上游现行为） | 真 |
| true | false | 完整显示（上游现行为） | 真 |
| * | true | **只显示候选栏**（本补丁新增） | 真 |
| 任意 | 任意 | 无外接键盘：完整键盘（不变） | 假 |

即：新键**接管**「有外接键盘」这一分支，两条老分支的语义逐条保持不变。

## 验证

```console
$ cd ~/elden-cache/wt/stevia-rebase-20261202      # 工作树 = 在役件源状态
$ git apply --check <本目录>/01-…                 01 CHECK OK
$ git apply --check <本目录>/02-…                 02 CHECK OK
$ git apply <本目录>/01-… && git apply <本目录>/02-…
$ sha256sum src/pos-input-surface.c src/pos-hw-tracker.c src/pos-hw-tracker.h src/pos-app.c data/mobi.phosh.osk.gschema.xml
41223a40… 29387264… f934b615… b52e3456… d6cdc639…      # 与出件树的五个文件逐字节相同
$ slots run elden:stevia-extkbd --mb 4000 -- ninja -C _b-059-rebase
[13/13] Linking target src/phosh-osk-stevia             rc=0（唯一告警 purpose_wants_keypad 未用，既有）
```

产物（`out/stevia-extkbd-r77/`）：

| 件 | sha256 | 尺寸 |
|---|---|---|
| `phosh-osk-stevia` | `bbd507ef1912372b0acfdb0dbc902b626872dd079701ddde1ac465d6342bce2c` | 2 281 728 B（在役件 +3 512 B，分解见报告 §5.3） |
| `mobi.phosh.osk.gschema.xml` | `d6cdc6398a524f2c3d1dccdd4d582986fbe8229bd7580a3f437b0750bb9f93ef` | 5 630 B |

schema 已离线验证：`glib-compile-schemas --strict` 绿、`gsettings get mobi.phosh.osk ext-kbd-candidate-bar` = `false`。
**未部署**（设备仍是 `dd0e9ac3…` + `7c0efb72…` 旧 schema）。

## 纪律

- **schema 与二进制必须同批装**（`PITFALLS #903`）：新件启动时就会读这个键，旧 schema 下会
  `GLib-GIO-ERROR: Settings schema 'mobi.phosh.osk' does not contain a key named 'ext-kbd-candidate-bar'` ⇒
  OSK 进程直接 abort（本轮用独立小程序在宿主复现，rc=134，见报告 §5.4）。
- 出件后**把补丁从构建树撤掉再编一次**核对回 `dd0e9ac3…`，避免工作树残留未部署改动（同上 #903）。
- 本机开这个键**之前**必须先装 `../phoc-extkbd-virtual-kbd-20261211/`：本机 `ydotoold` 的 uinput
  虚拟键盘被 phoc 算作「物理键盘」，不修就是「永远只剩候选栏」（报告 §3.2）。
