# #849 `device-ctl tap X Y` 的坐标系是错的：`uinput-touch` 只认 `VS_W/VS_H` 环境变量，命令行 W/H 被静默忽略 ⇒ 落点全偏

> 发现：2026-12-06 第二十七轮 lane e（G1-38 OSK 上机取证）。代价 = 当天所有「点了没反应」的判断都不可信。

## 现象

在解锁的 phosh 会话里，`scripts/device-ctl tap 1515 999`（意图 = 点 zenity 对话框的输入框）毫无效果；
再 `tap 1680 1215`（意图 = 点「确定(O)」）窗口也没关。看起来像「注入触摸无效」。

## 根因（两层，都是静默的）

- **（一层）`tools/uinput-touch.c` 的虚拟触摸屏声明范围只从环境变量取**：`VS_W` / `VS_H`，
  默认 **1904×3042**（面板竖屏原生分辨率）。用法注释里写着 `tap X Y [W H]`，但 `main()` 只把
  `argv[2]/argv[3]` 当坐标，`argv[4]/argv[5]` **只在 swipe 分支**被读 ⇒ `tap 1515 999 3040 1902` 的 W/H **被静默丢掉**。
- **（二层）`scripts/device-ctl tap X Y` 从不设 `VS_W/VS_H`**，调用方给的却是**逻辑横屏**坐标
  （本机 `sm.puri.OSK0`/a11y extents = **1013×634**，`grim` 出 3040×1902 = ×3）。

## 判据（怎么当场看穿，不用猜）

让一个 Wayland 客户端把**它收到的** touch 坐标打出来（本轮用 stevia 的 `WAYLAND_DEBUG=1`）：

```
wl_touch#35.down(253, 48818960, wl_surface#59, 0, 365.91796875, 3.47265625)
```

意图 `(560,405)`（逻辑，zenity「确定」）实际落在 `(365.9, 3.47)` ⇒ 纵坐标被压到屏幕底边，
点到的是 OSK 那条 layer surface。换 `VS_W=1013 VS_H=634 uinput-touch tap 560 405` 也同样落到 `y≈3.5`
⇒ 声明范围不是唯一变量，**output transform 也参与映射**；坐标换算必须实测标定，不能按比例推。

## 现在怎么做

- **任何基于 tap 的判据先标定**：先用一次 `wl_touch`/`wl_pointer` 读回落地坐标，或用「点一个会明显变化的控件」
  （关窗按钮、切换开关）做验收；没标定前 tap 只能当示意。
- 已知**不能**当判据的旧结论：`PITFALLS #755`/`#799` 里「注入触摸点不动宿主 OSK / GTK4 行」那类，
  有一部分可能只是**打偏**，重开这些结论前先按上面标定一次。
- 修法（下一轮，低风险）：`device-ctl tap` 收逻辑坐标 → 读 `wlr-randr` 的 mode/transform + scale 换算成
  面板原生坐标 → 显式以 `VS_W/VS_H` 传给 `uinput-touch`；验收 = 「点确定按钮真能关窗」。

## 相关

- OSK 自动弹出的协议层取证（本轮主账）：`reports/g1-38-osk-autoshow-relay-20261206.md`（§7 规范分支、§8 本节）
- 解锁口径：`device-ctl unlock` 只看 `LockedHint`/`ScreenSaver.GetActive`，在真锁屏上**误报 already unlocked**
  ⇒ 远程解锁 = `systemctl restart greetd` + `device-ctl key space`（本轮实测），判据 = 截图/a11y 里 `phosh lockscreen` 消失

## 2026-12-06 修复（第二十八轮 lane g）

- `scripts/device-ctl` 的 `tap/swipe/arc` 改为**逻辑坐标语义**（与 AT-SPI/grim 逻辑布局一致）：读 `wlr-randr` 的 mode/transform/scale 换到面板原生坐标，并显式传 `VS_W/VS_H`，越界 rc=2（不静默点偏）。
- 判据：`device-ctl --selftest` **87/87**；设备实点正控 `CLICKS 0→1→2`、空白负控 `2→2→2`（`out/acceptance-r28-20261206/touch.log`）。
- 兼容：历史按「面板坐标」手敲的旧命令需按逻辑坐标换算；`acceptance-automation.sh touch` 已用新语义。
