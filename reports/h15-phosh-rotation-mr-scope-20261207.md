# H15 备料：phosh#1165「旋转建议」完整 MR 的实现范围与判据（2026-12-07，零外发）

> 本件只做**备料**：不改 phosh 源码、不建 MR、不投评论。投递/建 MR 需 `TASKS/HUMAN.md` H15 放行。
> 上一版原型 = `wt/t84-rotation-suggest/phosh-0.58.0/`（2026-12-01，状态机 + 按钮几何，两组机判 7/7、23 checks）；
> 本件回答「按上游口径要改成什么样」。

## 0. 一句话

上游授权（`guidog` 2026-12-06T18:12:31Z）之后，原型的**决策层可复用、传感器面必须换**：
原型 100 ms 直读 iio sysfs `in_accel_*_raw` 的路线不可上游（`AccelerometerRaw` 在 iio-sensor-proxy 从未合入，
PR #193 closed 2020-01-09），MR 版改为「claim 加速度计 + `AccelerometerOrientation` 变化 + 自管 dwell 计时器」，
按钮层与几何纯函数原样复用，`rotation_suggestions_enabled` 常数删除（guidog 明确不要可配置）。

## 1. 上游事实面（现查，`build/phosh-fork-1156439` HEAD `1bf5c18`，与 0.58 原型同构）

| 事实 | 证据（文件:行） |
|---|---|
| 锁定时**主动释放**加速度计（省电） | `src/rotation-manager.c:302-304`（`if (self->orientation_locked) claim = FALSE;`），出自 !838 |
| 变向处理入口已存在，仅被 `match_orientation()` 的锁早退挡住 | `on_accelerometer_orientation_changed()` `:376-384` → `match_orientation()` `:112-116`（`orientation_locked` ⇒ return FALSE） |
| orientation → transform 映射可直接抄 | `match_orientation()` `:120-139`（normal→NORMAL、right-up→270、bottom-up→180、left-up→90、undefined→不改） |
| 应用 transform 的公有入口 | `phosh_rotation_manager_set_transform()` `:699` |
| 按钮基底类 | `src/layersurface.h`（`PhoshLayerSurface` derivable，signal `configured`）；既有用例 `tests/test-layer-surface.c` |
| iio-sensor-proxy D-Bus 面只有离散属性 | `src/dbus/net.hadess.SensorProxy.xml`：`AccelerometerOrientation`(s) + `ClaimAccelerometer`/`ReleaseAccelerometer`，**无 tilt / raw / 信号** |
| 测试面 | `tests/` 下**没有** sensor-proxy stub，`PhoshSensorProxyManager` 是 gdbus-codegen 生成的 **final** 类型 ⇒ 不可子类化注入 |

## 2. 设计（MR 版）

```
        iio-sensor-proxy (D-Bus)                phosh
  ┌──────────────────────────┐    Claim   ┌───────────────────────────────┐
  │ AccelerometerOrientation │◄───────────┤ PhoshRotationManager          │
  └───────────┬──────────────┘            │  claim_or_release(): 加第三态 │
              │ 属性变更通知               │  "lock=on 且建议功能在 ⇒ 仍claim"│
              └──────────────────────────►│  on_orientation_changed:      │
                                          │    ↳ PhoshRotationSuggestion  │
                                          │      (dwell 300 ms / ttl 5 s) │
                                          │  property: suggested-transform│
                                          └──────────────┬────────────────┘
                                                         │ 只读属性
                                          ┌──────────────▼────────────────┐
                                          │ PhoshRotateButton (层表面)     │
                                          │ 单点 ⇒ set_transform + 清建议  │
                                          └───────────────────────────────┘
```

- **新增物件 `PhoshRotationSuggestion`**（GObject，无 GTK 依赖）：吃「orientation 变化」事件 + 可注入的 `hold-ms`/`timeout-ms`，
  出 `suggested-transform`（`PHOSH_MONITOR_TRANSFORM_NORMAL` = 无建议哨兵，与原型同语义）。
  分离理由：① 可单测（无需 D-Bus/合成器）；② 回应 guidog 的「sensor handling buried in its own object？」这一问（回帖已提）。
- **`PhoshRotationManager` 只做接线**：`claim_or_release_accelerometer()` 增加第三态；`on_accelerometer_orientation_changed()` 在锁定时先喂
  suggestion 对象、不调 `match_orientation()`（原语义零改动）；新只读属性转发 suggestion 的值；`set_orientation_locked`/blank/`set_mode` 变化时复位。
- **`PhoshRotateButton`（`src/rotate-button.c`）**：沿用原型（四向落角几何纯函数 `rotate-button-geometry.c` 可整件搬），
  单点调 `phosh_rotation_manager_set_transform()`；5 s 未被点即隐。
- **不做**：新 gsettings 键、新 Wayland 协议、通知/音效、每应用方向偏好。

## 3. 测试计划（对应 guidog「tests for lockscreen and rotation-lock」）

| 层 | 用例 | 依赖 |
|---|---|---|
| 单元（新 `tests/test-rotation-suggestion.c`） | 置位/超时清除/抖动不回弹/自然朝向不出建议/连续两次变向取后者 | 仅 GLib，注入时钟 |
| 单元（`tests/test-rotate-button-geometry.c`，原型 23 checks 平移） | 四向落角、安全区、按钮不与 OSK 冲突 | 仅 GLib |
| 组件（可选，`tests/test-rotation-manager.c`） | lock=on 时 claim 保持、lock=off 时恢复原语义 | 需 `GTestDBus` 起私有总线 + 注册 mock `net.hadess.SensorProxy`（现无此设施，属新增成本） |
| 上机（设备，人工目视 + `grim`） | 四向各一次：建议出现→点击→transform 生效；锁屏时不出建议；5 s 超时消失 | 设备在机，需先构建 phosh（见 §5） |

## 4. 风险与要提前说清的取舍

1. **省电**：lock=on 时全程 claim 加速度计（原型同）。`!838` 正是为省电做的相反动作 ⇒ 回帖已把它作为**唯一提问点**呈给维护者，MR 里再给一句理由。
2. **锁屏语义**：`match_orientation()` 在锁屏手机上有额外早退（`:120-121`）；建议按钮必须在锁屏时隐藏（规则同 `fixup_lockscreen_orientation()`）。
3. **平板 vs 手机**：`is_phone()` 分支（`:65-72`）影响锁屏行为；建议功能只对 `PHONE`/`UNKNOWN` 生效更安全。
4. **不引入新依赖**：全部走既有 D-Bus 代理与层级 surface。

## 5. 前置与闸（本轮现查；**推翻原型轮「本机不可构建」的结论**）

| 构建面 | 现查 | 判定 |
|---|---|---|
| 宿主原生 meson | `pkg-config --modversion` 实测：`libecal-2.0` / `libhandy-1` / `libnm` / `gmobile` / `libfeedback-0.0` / `gnome-desktop-4` **全 MISSING**（gtk4 4.22.4、wayland-protocols 1.47 在） | 原生路径不可用（与原型轮一致） |
| **arm64-sid chroot** | `/opt/elden/arm64-sid`（`scripts/host-arm64-chroot.sh` 产物，3.0 G）；`usr/lib/aarch64-linux-gnu/pkgconfig/` 里 `libecal-2.0`/`libhandy-1`/`libnm`/`gmobile`/`libfeedback-0.0` **全在**；qemu-aarch64 binfmt 已注册 | **可用**（`chroot` 需 root） |
| 现成 phosh 构建 wrapper | `scripts/build-phosh-upstream-fix.sh <src>`：rsync 源树 → chroot → `meson setup -Dtests=false …` → `ninja -j8 src/phosh` → 取 aarch64 `phosh` 二进制 → `scripts/phosh-install.sh --install` | **可用但缺测试面**（硬编码 `-Dtests=false`、只取 `src/phosh`）⇒ MR 需一个带 `-Dtests=true` + `meson test` 的变体（新建，不改此脚本） |
| 死路 | `/opt/elden/arm64-sid/build-phosh-upstream/build` 的 `compile_commands.json` 记录容器内路径 `/build-phosh-upstream`；从宿主 `ninja -C` 直接跑 ⇒ `meson --internal regenerate` 报 `PermissionError: '/build-phosh-upstream'` | 不能直接驱动，必须经 chroot |

- **MR 分支策略**：在 `xuqianhui1001/phosh` fork（`build/phosh-fork-1156439` 的 origin = fork）开 `rotation-suggestion` 分支，**不**直推 `main`；`Assisted-by:` 进 commit 与 MR 描述。
- **上机验收**：`scripts/phosh-install.sh --install <bin>`（注意 `PITFALLS #654` 的 `dpkg-divert` 口径）；截图用 `grim`。
- **放行**：`TASKS/HUMAN.md` H15（回帖 + 建 MR，呈全文）。

## 6. 本轮交付

| 件 | 路径 |
|---|---|
| 回帖草稿（1034 字符 / 16 行） | `out/gitlab-20261207/phosh-1165-reply.md` |
| MR 描述草稿（1010 字符 / 20 行） | `out/gitlab-20261207/MR-DESCRIPTION.md` |
| 立项段（写入 T84） | `TASKS/next/T84.md` §2026-12-07 |
