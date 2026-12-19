# T55 修法 B 上机：stevia 编辑键保留 evdev 码（装件完成，行为判据待真手指）

> 2026-12-03T10:1xZ。件 = `out/stevia-t55-20261203/phosh-osk-stevia` sha `bc9f7ed0…`（2 276 728 B）。
> 前置：根因与机判 = `archive/20261219-reports-old/t55-backspace-regression-20261203.md`（vk 私有顺序码 174 vs Android `android_keycode()` 只认 1–126/139/158/159）。

## 1. 上机前复核（父代理自己跑）

| 项 | 读数 |
|---|---|
| `sh patches-userland/stevia-t55-20261203/verify.sh` | 22 项 OK / 0 FAIL（含 3 条变异 + 宿主 xkbcommon 实测） |
| 关键静态读数 | `pre`：BackSpace 在 182（= 顺序码 174+8，在役件的坏行为）→ `post`：BACKSPACE 14 / ENTER 28 / 方向键 103/106/105/108；60 个布局 keysym 段逐字未变 |
| `preinstall-soname-check.sh` | `[ok] NEEDED 21 项全部可在设备解析` |
| 与在役件关系 | 撤补丁重编 = `1cff4249…`（逐字节等于 T98 件）⇒ 差异只来自本补丁 |

## 2. 装件与恢复

```
device-ctl put out/stevia-t55-20261203/phosh-osk-stevia /tmp/t55-stevia --mode 755
ssh: cp -a /usr/bin/phosh-osk-stevia /root/phosh-osk-stevia.t98-1cff4249   # 回滚件
     install -m755 /tmp/t55-stevia /usr/bin/phosh-osk-stevia
换会话：stop greetd → 清 gnome-session/phosh/phoc/osk → start greetd（避免 DSI-1 DRM master 未释放导致起不来）
```

装后核查：`/usr/bin/phosh-osk-stevia` = `bc9f7ed0…`；phoc=1 / phosh=1 / phosh-osk-stevi=1；`systemctl --failed` = **0**；
`scripts/ime-single-stack.sh --check` = **单栈成立 FAIL=0 SKIP=1**；`adb devices` = `10.177.0.2:5555 device`（container 在跑）。

## 3. 行为判据（剩余，归真手指；宿主注入点不到 OSK 层 = `PITFALLS #753`）

| # | 操作 | 期望 |
|---|---|---|
| P2 | Android 应用（Settings 搜索框）输入 `hello` → 按 OSK `⌫` | 变 `hell`（本次修的目标） |
| P4 | 同一输入框按 OSK `Enter` | 生效（不再整条被 Android 拒） |
| P3 | 桌面原生客户端（foot）输入 `hello` → 按 OSK `⌫` | 仍删（keysym 语义未变的回归判据） |
| P5 | 桌面数字键盘 `123` → `⌫` | 仍删 |

失败即回滚：`install -m755 /root/phosh-osk-stevia.t98-1cff4249 /usr/bin/phosh-osk-stevia` + 换会话。

## 4. 已知风险（lane 记录，未上机证实）

- 符号段因新增保留 15/28 平移 +1/+2（最大码 218 < 255）⇒ 理论无关功能；若出现「打字串位」才是它。
- `src/pos-input-surface.c` 里补丁 08 的注释在本补丁后对 BackSpace 半过时；改它要动 01..13 的地盘，故意未改（建议另开 0002）。

## 5. 验收结果（2026-12-03 用户真机确认）

| 判据 | 结果 |
|---|---|
| P2 Android 搜索框按 OSK `⌫` | **通过**（删字生效） |
| P4 Android 按 OSK `Enter` | **通过**（之前同一原因被吞，现在生效） |
| P3 桌面 foot 按 OSK `⌫` | **通过**（keysym 语义未变的回归判据成立） |

⇒ T55 结项；`PITFALLS #826` 为本轮新增（vk 私有顺序码 ≠ Android evdev keycode）。
