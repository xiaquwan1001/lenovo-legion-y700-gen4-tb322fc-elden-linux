# device-regression 顶栏颜色判据改成方向自适应（假 FAIL 修正）

> 2026-12-03T09:0xZ（CST 09:00–09:05）。父代理本轮上机时撞到，当场修 + 自检 + 复跑。

## 1. 现象（原始读数）

`bash scripts/device-regression.sh --quick --json`（本轮为部署 phoc/stevia 待测件前的基线）返回 rc=1：

```
{"summary": {"pass": 8, "fail": 1, "skip": 1}}
[FAIL] topbar-color  (2400,20) 既非无窗态 (6,73,93) 也非有窗态 (0,0,0)（tol=16）
                     · device-ctl: 坐标 (2400,20) 越界，本次帧 1904x3042
```

同时 `screenshot` PASS（313 KB 真出帧）、`session` phoc/phosh/OSK 各 1、`failed-units` 0 ⇒ **桌面是好的**，
FAIL 来自判据自身的坐标前提：标定点写死成横屏 `(2400,20)`，而设备本轮是竖屏 1904×3042。

## 2. 修法（`scripts/device-regression.sh`）

- 新增 `frame_dims <png>`：从 `grab.png` 的 PNG IHDR 取宽高（验签名 `89 50 4E 47 0D 0A 1A 0A`，`od -tu4 --endian=big -j16/-j20`），不依赖 PIL。
- `c_topbar_color` 改为**按帧方向取点**：`H > W` ⇒ 竖屏，坐标 `(W/2, 20)`；否则沿用横屏 `(2400,20)`。
- 每方向各自两态标定（竖屏值本轮现测）：
  | 方向 | 无窗/壁纸态 | 有窗口态 | 测时 |
  |---|---|---|---|
  | 横屏 3040×1902 `(2400,20)` | `(6,73,93)` | `(0,0,0)` | 2026-11-30 |
  | 竖屏 1904×3042 `(W/2,20)` | `(10,112,112)` | `(0,0,0)` | 2026-12-03（overview 帧 + foot 帧各一次） |
- 读不到帧尺寸（非 PNG/文件缺）⇒ 退回横屏旧口径，并把方向写进 detail，不猜。
- 新接缝（验收用）：`TOPBAR_ORIENT=auto|off`、`TOPBAR_PIXEL_PORTRAIT`、`TOPBAR_PIXEL_PORTRAIT_ALT`。

## 3. 自检（含正反例）

`bash scripts/device-regression.sh --selftest` ⇒ **49/49 PASS**（改前 44；新增 5 条断言）：
- 竖屏 IHDR 夹具（1904×3042）⇒ 桩日志出现 `assert-color 952 20 …`、detail 含 `竖屏 1904x3042`；
- 反向证据：同一夹具交换宽高（3040×1902）⇒ 仍 `assert-color 2400 20 …`（证明不是「恒用竖屏」）；
- 原 `topbar-alt-state` 断言改成匹配新 detail 文案（`有窗口态` 子串）。

## 4. 设备复跑

```
[PASS] topbar-color  (952,20) 标定 (0,0,0) tol=16（竖屏 1904x3042 · 有窗口态）· pixel (952,20) = (0,0,0)
== 9 PASS / 0 FAIL / 1 SKIP ==
```

⇒ 假 FAIL 消失，其它项读数与修前一致（同一设备态）。入 `PITFALLS #825`。
