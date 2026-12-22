# stevia 分栏键盘 D5/D6 — 补丁目录 r116（2026-12-16）

**报告 = `reports/stevia-split-kbd-d5d6-r116-20261216.md`**（判词/读数/原始日志指针）。
上游基线 = `<build-cache>/wt/stevia-rebase-20261202`（v0.59.0 + v2/v3 本地补丁，`HEAD=810aba7`）。

## 文件

| 文件 | 说明 |
|---|---|
| `0003-osk-split-hint-field-not-longpress.patch` | **D5**（4 文件）：`PosOskKey` 加构造属性 `hint` + `pos_osk_key_get_hint()`（`pos-osk-key.{c,h}`）；`draw_key()` 先画 `hint`、无 `hint` 回退 `symbols[0]`（`pos-osk-widget.c`）；`layouts/us-split.json` 的 normal q 行 10 键改对象式 `{"symbol":"q","hint":"1"}`，e/u/i/o 保留 `"symbols":[变音…]`。`on_long_pressed()` 不改（只读 `symbols`；空则 return）。 |
| `0004-device-ctl-touch-transform-generic.patch` | **D6**（`scripts/device-ctl`）：`touch_native()` 由「只认 Transform 270」改为按 wlroots `apply_output_transform` 推导的 0/90/180/270 四支（逻辑尺寸随 transform 取，越界保护保留）；`--selftest` 增 4 支换算 + 竖屏越界，95→100 项。**未应用到仓库**，由父会话裁定。 |
| `check-split-kbd-hint.py` | **D5 静态门 A9**：布局 q 行须显式 `hint` 且 hint 不进 `symbols`；widget 渲染读 hint + 保留回退、长按只用 symbols；`pos-osk-key.{c,h}` 有 `PROP_HINT`/getter。`--selftest` 15 个 NEG 全红；`--baseline-layout` 对旧 v3 布局必红。 |
| `check-split-kbd-touch-transform.py` | **D6 离线门**：四支公式 vs wlroots 参考实现往返、r78 实测 3 点回归（阳性 5.3 px / 阴性 3961 px / 判别比 298×）、竖屏锚点与越界、单变量 stock-vs-patched `device-ctl` 对照、竖屏 v3 帧落点像素核验（5 个键面 fill 0.76–0.94 / 中缝阴性 0.00）。`--selftest` 7 个 NEG 全红。 |

## 复现（主机侧，零设备写）

```sh
W=out/stevia-d5d6-r116-20261216/work/stevia-src
P=patches-userland/stevia-split-kbd-r116-20261216

# D5 静态门 + 阴性对照 + 15 NEG（旧布局臂 = <build-cache>/wt/.../src/layouts/us-split.json）
python3 $P/check-split-kbd-hint.py --layout $W/src/layouts/us-split.json \
  --widget $W/src/pos-osk-widget.c --key $W/src/pos-osk-key.c --header $W/src/pos-osk-key.h \
  --baseline-layout <build-cache>/wt/stevia-rebase-20261202/src/layouts/us-split.json --selftest

# D5 几何门回归（既有脚本，不改）
python3 scripts/check-split-kbd-geometry.py --layout $W/src/layouts/us-split.json \
  --src $W/src/pos-osk-widget.c --measured 240 --selftest

# D6 离线门（patched device-ctl 在 out/.../work/ctlcheck 副本；stock = 仓库 scripts/device-ctl）
python3 $P/check-split-kbd-touch-transform.py --selftest \
  --device-ctl out/stevia-d5d6-r116-20261216/work/ctlcheck/scripts/device-ctl \
  --stock-device-ctl scripts/device-ctl --frame out/stevia-split-v3/port_v3_zh.png

# 补丁可打性（只读）
git -C <build-cache>/wt/stevia-rebase-20261202 apply --check $PWD/$P/0003-*.patch
git apply --check $P/0004-*.patch
```

## 未做 / 留给父会话

- **设备写零动作**：未部署新件、未改 `scripts/device-ctl`、未 `wlr-randr --transform 0`、未开 TouchPoints、未注入触点。
  设备当前 `Transform: 90`（不是 270 / 0），`device-ctl tap` 目前连横屏都 rc=1。
- D6 竖屏真机三点标定 + 逐键回放（`q`+左空格+左`v`+右空格+右`v` ⇒ `abq v v`）：待授权设备写后按报告 §D6 步骤跑；
  回放落点逻辑坐标见 `check-split-kbd-touch-transform.py --replay-plan`。
