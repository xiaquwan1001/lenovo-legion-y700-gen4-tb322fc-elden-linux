# T84 第一步：phosh 旋转意图状态机（suggested-transform）+ 机判脚本

> 日期：2026-12-01 ｜ 落地轮。唯一写入 = `wt/t84-rotation-suggest/**` + `scripts/rotate-suggest-test.sh` + 本文件。
> 上游依据：`archive/20261219-reports-old/phosh-touch-ux-gap-vs-ios-android-harmony-20261201.md` §2（AOSP rotate-suggestions 机制、phosh 0.58 源码事实、§2.5 分层方案）。
> 约束遵守：**未 commit**；未动 `build/phosh-src-0.58.0` 原件（源码先拷到 `wt/t84-rotation-suggest/phosh-0.58.0/` 再改）；未碰设备；未动 `TASKS/`、`INDEX.md`、`scripts/check-doctor.sh`；无二级代理；无新 Wayland 协议、无 UI 按钮（归下一 lane）。

## 0. 一页结论

1. **纯决策状态机已落地**：`src/rotation-suggest.c/.h`（0 GLib 对象依赖、阈值全部可注入）实现 AOSP 语义：倾斜 |pitch|≥40°（xz 水平分量 ≥ sin40°≈0.643 g）+ 持续 ≥300 ms + 非平放（|z|<0.85 g）⇒ 给出 suggested transform；回自然朝向 / 平放 / 超时（5 s）⇒ 清除。`PHOSH_MONITOR_TRANSFORM_NORMAL` = 「无建议」哨兵（自然朝向的建议永不产生，哨兵无歧义，见头文件注释）。
2. **`RotationManager` 只做接线**：新只读 GObject 属性 `suggested-transform`；`claim_or_release_accelerometer` 的 `orientation_locked ⇒ claim=FALSE` 分支改为 `orientation_locked && !rotation_suggestions_enabled`（**第三态「锁定+建议中」保传感器**，AOSP `needSensorRunningLp` 对齐；`match_orientation` 的锁语义与日志一字未动）；locked+suggesting 时 100 ms 轮询 iio sysfs `in_accel_{x,y,z}_raw`（÷`in_accel_scale`×9.81→g）喂纯函数。
3. **机判全绿**：`scripts/rotate-suggest-test.sh` 编译独立小测试二进制（gcc + glib，-Wall -Wextra -Werror）跑 6 个用例（基线 7 checks 全 PASS）；`--selftest` 注入三种坏配置（阈值改坏 / 平放判据去掉 / 防抖去掉），对应用例全部转红（失败注入被 harness 捕获）。
4. **编译验证**：改动文件 `rotation-manager.c` 过 `gcc -fsyntax-only`（全量头文件环境，见 §3）；`meson setup` 卡在本机缺 dev 包 `libecal-2.0`（§3.2）；测试二进制实编译运行。
5. **上游查重（本轮已实查，非「未证」）**：phosh **issue #1165（open，2025-01-03）就是 rotate-suggestion-button 功能请求**——上游有需求、无实现、无 `suggested-transform` 概念，无撞车；iio-sensor-proxy `AccelerometerRaw` PR #193 实为 **closed unmerged（2020-01-09 关）**，勘正调研报告的「open」；无 tilt/grip 相关 MR。

## 1. 改动清单（全部在 `wt/t84-rotation-suggest/phosh-0.58.0/` 拷贝内）

| 文件 | 改动 |
|---|---|
| `src/rotation-suggest.h`（新） | 纯状态机接口：`PhoshRotationSuggestConfig`（tilt_g=0.643≈sin40°、tilt_hyst_g=0.05、flat_z_g=0.85、hold_ms=300、timeout_ms=5000，全部可注入）、`PhoshRotationSuggestSample{x,y,z(g),t_ms}`、`feed()` → `{state, transform, transform_at_ms}`；NORMAL 哨兵语义写在 doc 注释；无 phosh 头时自带等值 `PhoshMonitorTransform` 兜底 typedef（守卫 `PHOSH_TYPE_MONITOR_TRANSFORM`） |
| `src/rotation-suggest.c`（新） | 三态机 NONE→PENDING→ACTIVE。映射照抄 `match_orientation()`（`rotation-manager.c:112`）：x>0（right-up）→270、x<0→90、y<0→180、y>0=NORMAL（自然朝向，永不建议）。进入用全阈值、退出用带迟滞阈值（防握持抖动使建议闪烁）；PENDING 期间倾斜方向翻转 ⇒ 整段作废（防抖）；ACTIVE 超时 / 回自然 / 平放 ⇒ 清除 |
| `src/rotation-manager.c` | ① `#include "rotation-suggest.h"` + 字段（state machine、poll id、sysfs 路径、`suggested_transform`）；② 新只读属性 `suggested-transform`（NORMAL 哨兵注释进 g_param_spec doc）；③ `claim_or_release_accelerometer`（:294 一带）第三态：`if (self->orientation_locked && !self->rotation_suggestions_enabled) claim = FALSE;`（`rotation_suggestions_enabled` 常量默认 TRUE，`ROTATION_SUGGEST_ENABLED_DEFAULT`）；④ sysfs 读点 `find_accel_sysfs`/`read_accel_axis`（`/sys/bus/iio/devices/*/in_accel_{x,y,z}_raw` + `in_accel_scale`；**未新造传感器抽象**：iio-sensor-proxy D-Bus 0.58 无 raw 接口，这里读的就是 proxy 自己读的节点，上游正道 = AccelerometerRaw，见 §4）；⑤ `rotation_suggest_maybe_start/stop` + 100 ms poll，挂点：claim 成功、`set_orientation_locked`、`set_mode`、blank 状态变化；unlock/blank/读失败 ⇒ 停轮询 + 建议复位 + 属性回 NORMAL；⑥ dispose 清理 timeout |
| `src/meson.build` | `rotation-suggest.c/.h` 加入两处源码/头列表 |
| `tests/rotation-suggest-selftest.c`（新） | 独立机判 main（不进 phosh build，由脚本编译）：6 用例 + `--selftest` 失败注入 |
| `scripts/rotate-suggest-test.sh`（新，仓根） | 编译 + 静态断言（manager 第三态 / 接线 / 属性存在）+ 基线跑 + `--selftest` |

**明确不做**（按任务边界）：UI 按钮、点击→`phosh_rotation_manager_set_transform()`（:838）的联动、gsettings 阈值键、新 Wayland 协议——全部归下一 lane。

## 2. 机判结果（实跑）

`./scripts/rotate-suggest-test.sh --selftest`（本轮实跑输出）：

- **基线：7 cases, 0 failures，RESULT: PASS**。6 用例：
  1. `positive`：倾斜 0.8 g 持续 ≥300 ms ⇒ ACTIVE + transform 270（先 PENDING 后激活，两条 check）；
  2. `timeout`：ACTIVE 后喂到 5300 ms ⇒ 清除回 NONE；
  3. `flat`：|z|=0.9 ≥ flat 阈值（叠加 pickup 瞬态 h=0.75）永不触发；
  4. `locked-sensor`：锁保持全程、纯函数无锁门 ⇒ 建议（transform 90）照常产生；manager 侧「第三态保传感器」由脚本静态断言（grep 第三态分支 / 接线 / 属性）覆盖——纯函数管不了 claim 逻辑，两层合计成完整判据；
  5. `natural`：回自然朝向（y≈0.95）⇒ 清除；
  6. `jitter`：100 ms 倾斜 / 100 ms 平放交替 1.6 s ⇒ 永不 ACTIVE（防抖）。
- **`--selftest`（失败注入，全部按预期转红）**：
  - tilt_g=5.0（阈值改坏）⇒ `positive` 2 条 + `locked-sensor` 红；
  - flat_z_g=2.0（平放判据去掉）⇒ `flat` 红；
  - hold_ms=0（防抖去掉）⇒ `jitter` 红 + `timeout` 红；
  - 3 条「mutation 使对应用例变红」的检测 check 全 PASS；基线 0 失败 ⇒ `RESULT: PASS`。

## 3. 编译验证（本机环境）

### 3.1 改动文件语法级

`rotation-manager.c`：收集齐 phosh 0.58 的生成头（`gdbus-codegen` 按 `src/dbus/meson.build` 的 30 条 proto 生成到 /tmp、`wayland-scanner` 生成 protocol 头、`phosh-config.h`/`phosh-enums.h` 等价 stub），缺系统 dev 包（`gnome-desktop-4`/`libnm-dev`/`libhandy-1-dev`/`libecal-2.0-dev`/`gmobile`/`libfeedback`）的用最小 stub 顶替（仅本验证用，不落仓）：

```
gcc -fsyntax-only -I src -I src/dbus -I <gen> $(pkg-config --cflags gtk4 glib-2.0 gio-unix-2.0) \
    -Wall -Wextra src/rotation-manager.c
⇒ SYNTAX OK；本改动引入的告警 0（修掉一处 int/size_t 符号告警；余两条符号告警是上游 prelock_transform 既有代码）
```

`rotation-suggest.c`：随测试二进制全量编译（`-Wall -Wextra -Werror -O2`），0 告警。

### 3.2 全量 meson（受阻，非本改动问题）

`meson setup` 在 `meson.build:130` 失败：`Dependency "libecal-2.0" not found`（本机只有 libecal-2.0 运行库，无 dev/.pc；libhandy-1-dev、gmobile、libfeedback-0.0 dev 同缺）。故无法 `ninja` 整包；语法级验证已覆盖改动文件（§3.1）。上机/CI 环境补 `libecal-2.0-dev libhandy-1-dev libfeedback-0.0-dev libgmobile-dev` 后可直接 setup+ninja。

## 4. 上游查重（匿名 API 实查记录）

GitLab search API（`/search?scope=issues`）匿名恒 401（登录墙，`curl --noproxy '*' "https://gitlab.gnome.org/api/v4/projects/16747/search?scope=issues&search=rotation"` ⇒ `{"message":"401 Unauthorized"}`，实测 2 条路径均 401；网页端 `/‑/search` 302 跳登录）。**改用匿名的 issues/merge_requests 列表 API 带 `search=` 参数**（此路匿名可用），项目 id 16747 = `World/Phosh/phosh`（先 `/api/v4/groups/61154/projects` 定位；`GNOME/phosh` 路径 404 是因为命名空间已迁到 World/Phosh）。

| 检索 | 结果 |
|---|---|
| issues `rotate suggestion` / `rotation suggestion` / `orientation suggestion` | 命中 #762（Lockscreen Rotation，closed）、#151（popover，closed）——**均非建议按钮语义** |
| issues/MR `suggested-transform` | 0 命中 |
| issues `USER_ROTATION` | 0 命中 |
| **issues `rotate button`** | **#1165 `Feature Request: Add a Rotate Button in Phosh Mobile Shell`（open，2025-01-03，1 评论）**：描述即 Android 式「检测到旋转时屏幕底角弹按钮，用户确认后才转」——与本项完全同构，**上游有需求记录、无实现**，上游化叙事直接挂它 |
| MR `rotate/rotation`（29+12 条全览） | 无 rotate-suggestion 实现；相关既有：!838（merged）"Don't claim accel when orientation is locked"——**正是本方案第三态要绕过的省电分支**，上游化时需说明 AOSP `needSensorRunningLp` 语义作为回改理由；!1884（lockscreen 非手机允许旋转）、!1255（prelock_transform draft）为相邻但不同面 |
| iio-sensor-proxy（GitHub hadess/iio-sensor-proxy） | **PR #193 `AccelerometerRaw` 实为 closed unmerged**（closed_at 2020-01-09，merged_at None）——勘正调研报告 §2.5 的「open」；其 fixee issue #21 也 closed。**tilt/grip 关键词无任何 PR/MR**（search issues `tilt OR grip in:title` 仅 #88 "Screen blank when tilted 90 degrees"，closed issue，非 grip 抑制） |

**结论**：本 MVP 决策层无上游撞车，且有 #1165 作为现成需求锚点；传感器 raw 层上游缺口（AccelerometerRaw）依旧开放，phosh 侧 sysfs 直读属报告 §2.5 路线 A（0 改上游的临时手段，与路线 B 并行立项不冲突）。

## 5. 已知边界 / 残余风险

1. `flat_z_g=0.85` 与 tilt 阈值 0.643 的组合：静止 1 g 下任何 h≥0.643 的姿态 z≤0.766<0.85 必过平放门；平放门实际拦的是 |accel|>1 g 的运动瞬态（测试用例 3 即建模此情形）——文档化在头文件与测试注释里。
2. `rotation_suggestions_enabled` 目前是编译期常量（无 gsettings/UI）；下一 lane 加按钮时建议一并加设置键。
3. sysfs 轮询（100 ms）在保 claim 的第三态下有常耗电（accel 已 claim）；AOSP 同语义，但上游化时可能被问省电账。
4. `suggested-transform` 属性尚无消费者（UI 归下一 lane）；纯属性 + 信号，无行为副作用。
5. 拷贝源码约含完整 phosh 0.58 树（`wt/t84-rotation-suggest/phosh-0.58.0/`，未 commit）；后续 lane 应基于同一拷贝续作。

## 6. 命令记录

```
build-slot take y700-elden:T84-rot --jobs 6   # TAKE id=192139-1319618-y700-elden_T84-rot
cp -a build/phosh-src-0.58.0/phosh-0.58.0 wt/t84-rotation-suggest/
./scripts/rotate-suggest-test.sh --selftest   # 基线 7/0 PASS + 注入全红 + 检测 3/3
gcc -fsyntax-only ... src/rotation-manager.c  # SYNTAX OK（stub 环境，见 §3.1）
meson setup _build                            # 卡 libecal-2.0（环境缺 dev 包）
curl --noproxy '*' gitlab.gnome.org api/v4/projects/16747/{issues,merge_requests}?search=...
build-slot drop 192139-1319618-y700-elden_T84-rot
```
