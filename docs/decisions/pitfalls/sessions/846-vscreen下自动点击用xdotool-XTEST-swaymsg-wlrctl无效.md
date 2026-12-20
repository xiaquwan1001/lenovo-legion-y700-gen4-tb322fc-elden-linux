# #846 vscreen 下给 X11/GTK 客户端自动点击：用 xdotool（XTEST），swaymsg/wlrctl 无效；首次点击常被焦点吞

> 发现：2026-12-05 第二十五轮 lane a（`reports/atl-input-r25-20261205.md` §3）。

## 现象与判据

| 手段 | 结果 |
|---|---|
| `swaymsg seat … cursor set/press/release` | headless sway 无实体指针设备 ⇒ GTK 收不到 ButtonEvent |
| `wlrctl pointer` | 每次新建虚拟指针、落点恒 (0,0) ⇒ 两次注入采集逐字节相同 |
| 管道直注（绕过 GTK） | 能测 App 逻辑，但测不到 GTK 路径；且易写错 fd/长度（见 #845） |
| **`xdotool`（XTEST，经 XWayland）** | **有效**：`on_event gdk_type=2/3` → `action=0/1`，App 真收到 |

- 窗口发现：`xdotool search --class android-translation-layer` 会同时列出 GTK 的 1×1 辅助窗，
  必须按 `getwindowgeometry` 取**面积 ≥100×100** 的那枚（`atl-audio-probe.sh --tap` 已按此实现）。
- **第一次点击常被窗管拿去给窗口焦点**（只产生 MOVE、无 BUTTON）⇒ tap 序列要把中心点重复一次。
- 按钮坐标：`UiScene::UpdateTouchFocus` 用 `x/H`、`(H-y)/H` 折算 ⇒ 事件坐标是**像素**；
  `WelcomeScene` 的 `Play!` 按钮中心 = 归一化 `(0.5*aspect, 0.5)` ⇒ 窗口中心 `(W/2, H/2)`。

## 规则

- vscreen 里做「真实点击」一律 `vscreen exec <profile> -- xdotool mousemove --window <wid> X Y mousedown 1 sleep 0.12 mouseup 1`。
- 判「点不动」前先确认点在按钮矩形内、且第一次点击只是丢焦点。
- 判据读法：不要用「`atl.log` 有 Enqueue」当唯一判据（shim 的 Enqueue 诊断是本轮才加的）；
  音频类仍以专用 sink monitor 的 RMS 三态为准。
