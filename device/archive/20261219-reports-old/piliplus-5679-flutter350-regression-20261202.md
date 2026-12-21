已完成只读定位分析（未改仓库、未碰设备）。下面是报告。

---

# PiliPlus arm64 Linux「启动后不创建窗口」回归定位报告

## 0. 一句话结论

**根因不在 PiliPlus 的 Dart 代码，而在提交 `d91f630cf`（Flutter 3.47.9 → 3.50.1 pin）引入的 Flutter Linux 引擎新 Wayland 渲染器 `FlViewRendererSubsurface` 的启动死锁。**
3.50 起 Wayland 下 `FlView` 一律用 subsurface 渲染器；该实现在 wlroots 系合成器（Sway/phoc）+ Skia 下启动即冻死（上游 #196529 / #197105，3.47.9 正常、3.50.0/3.50.1 复现，条件与本机几乎逐条相同）。修复 #196945 在 `3.50.1` tag（2026-11-19）**之后**才合入，stable cherry-pick #197353 直到 **2026-12-02** 才进 `flutter-3.50-candidate`（= 未发布的 3.50.2）。因此 5679 命中的是「**Windows 引擎没有任何退路的坏版本**」。

PiliPlus 之所以表现成「**完全不出窗口**」而不是「窗口黑屏/冻帧」：本仓库 runner **只在收到 `first-frame` 信号时才 show 顶层窗口**（`linux/runner/my_application.cc:20-21`、`:96-98`）。首帧永远到不了，于是 toplevel 永不 map → `wlrctl toplevel list` 里看不到它、屏幕上没有窗口，同时 raster 线程在 `wl_display_roundtrip` 上空转 30–55% CPU。

---

## 1. 版本 ↔ 提交映射（直接证据）

`versionCode` 由 CI 的 `lib/scripts/build.ps1`（`git rev-list --count HEAD`）算出；我用 deb 内 `libapp.so` 里的 `pili.hash` 字符串反查证实：

| deb | version | commit | 引擎 |
|---|---|---|---|
| v4 | 2.2.1+5663 | （早于基线） | 3.47.9 |
| v5 | 2.2.1+5665 | 1cd8927b3 / 57189cf52 区间 | 3.47.9 |
| **v6（可用）** | **2.2.1+5666** | **13a8c9698** `fix(layout): keep horizontal video cards wide enough…` | 3.47.9 |
| v7 | 2.2.1+5667 | e004bb1a3 | 3.47.9 |
| v8 | 2.2.1+5669 | 16697206d | 3.47.9 |
| **v9（坏）** | **2.2.1+5679** | **f33ab6a83** `fix(patches): make refresh_indicator guard…` | **3.50.1** |

复现命令（只读，可复核）：
```bash
strings -a /tmp/debx/v9_f350/opt/PiliPlus/lib/libapp.so | grep -oE '\b[0-9a-f]{40}\b'
# → f33ab6a833e2e0a70d9563e7b7cfab0112564ef6
strings -a /tmp/debx/v6/opt/PiliPlus/lib/libapp.so | grep -oE '\b[0-9a-f]{40}\b'
# → 13a8c969889f147ce01efb0f3531442cef1e8041
```

**回归窗口 = `13a8c9698..f33ab6a83`，13 个提交**（版本号 5666→5679，逐一对上）：

| # | commit | version | 改动性质 |
|---|---|---|---|
| 5666 | 13a8c9698 | 基线（可用） | — |
| 5667 | e004bb1a3 | useBottomNav 重算 | 纯 Dart 布局 |
| 5668 | 75e0405fd | 侧栏 leading padding | 纯 Dart 布局 |
| 5669 | 16697206d | 跨方向 windowSize 忽略 | 纯 Dart 布局 |
| 5670 | a91212bb3 | minSize clamp | 纯 Dart |
| 5671 | 03cf228ee | update 资产匹配 OS+arch | 纯 Dart |
| 5672 | e03da2e51 | 软键盘平台判定 | 纯 Dart |
| 5673 | 8c86bef5d | Linux 平板默认布局（uiScale 1.2 / 侧栏） | 纯 Dart |
| 5674 | 6c07ea4b4 | hwdec 暴露 v4l2m2m | 纯 Dart（仅播放时生效） |
| 5675 | 14770c515 | dart format | 格式化 |
| 5676 | d91f630cf | **Flutter 3.50.1 pin（+删 editable_text patch）** | **引擎级** |
| 5677 | 405c0ff05 | nativeapi/window_manager 等依赖 bump（为 3.50/Dart 3.14） | 依赖级（3.50 的附属） |
| 5678 | 01c15c373 | 删随包 CJK 字体（依赖 3.50 引擎 fontconfig） | 资源级 |
| 5679 | f33ab6a83 | refresh_indicator patch 内容调整 | 仅 framework Dart patch |

---

## 2. 证据链：为什么是 3.50.1 的 Wayland subsurface 渲染器

### 2.1 引擎侧：3.50.1 在 Wayland 上强制走 `FlViewRendererSubsurface`，3.47.9 完全没有这段代码

`flutter/flutter@3.50.1:engine/src/flutter/shell/platform/linux/fl_view.cc:698-713`
```cpp
switch (fl_engine_get_renderer_type(self->engine)) {
  case kSoftware: ... fl_view_renderer_software_new(...)
  case kOpenGL: default:
    if (GDK_IS_WAYLAND_DISPLAY(gtk_widget_get_display(GTK_WIDGET(self)))) {
      self->renderer = FL_VIEW_RENDERER(fl_view_renderer_subsurface_new(...));  // ← 我们的路径
    } else { ... fl_view_renderer_opengl_new(...) }
}
```
- `gh api repos/flutter/flutter/contents/engine/src/flutter/shell/platform/linux?ref=3.47.9 | grep -i subsurface` → **空**；3.47.9 的 `fl_view.cc` 用单一 `fl_view_renderer_new(...)`，走 GTK/EGLImage 路径。**3.50 才引入 subsurface 渲染器**（对应 PR #188767，v6 的 3.47.9 里不存在）。

### 2.2 3.50.1 的代码正是「死锁前」版本（直接证据）

`3.50.1: fl_view_renderer_subsurface.cc:341-430`：`present_layers()` **全程持有 `frame_mutex`**（`:347` 加锁 → `:430` `g_idle_add(redraw_cb)` 之后才解锁），而 `fl_subsurface_egl_present()` 在里面做 `eglMakeCurrent`/`eglSwapBuffers`（`fl_subsurface_egl.cc:260-331`）。
同期 GTK 线程在 `size_allocate_after` 里 `wait_for_frame()` 等同一把锁，最多阻塞 100 ms 超时后 `g_warning("Timed out waiting for subsurface frame of size %zdx%zd…")`（`:93`、`:299-320`）。

对照 master（修复后同类文件 `fl_view_renderer_subsurface.cc`，613 行）：present 阶段在 `:440` 加锁、`:516` **解锁后再 present**，即 "Present without holding the mutex"。

- 修复 PR **#196945** `[Linux] Fix deadlock presenting to a Wayland subsurface`：**MERGED 2026-11-24**，正文原话 "The raster thread held frame_mutex while presenting. With a synchronized subsurface the EGL driver can block until GTK commits the parent surface, while GTK is blocked on frame_mutex." → fixes #196529。
- `3.50.1` 的 tag commit 时间 = **2026-11-19T01:01:07Z**（`gh api repos/flutter/flutter/commits/ae9b586f34a`）⇒ **3.50.1 不含此修复**。
- stable 分支 cherry-pick **#197353** `[stable] [Linux] Fix synchronization and locking with subsurfaces` **MERGED 2026-12-02T00:56:45Z**，base = `flutter-3.50-candidate.0`，merge commit `87209c9302`。⇒ 要等 **3.50.2**（目前无 tag）才带上。

### 2.3 上游同症状 issue：条件与本机逐条吻合

| issue | 状态 | 与本机对照 |
|---|---|---|
| **#196529** `[Linux][Wayland] 3.50: app intermittently freezes at startup on Raspberry Pi (labwc, Mesa V3D); raster thread spins in eglMakeCurrent / wl_display_roundtrip_queue` | CLOSED（由 #196945 修） | labwc=wlroots（phoc 同族）；arm64；**进程存活、~55% CPU 长挂**；stderr 反复 `Timed out waiting for subsurface frame…`；gdb 显示 raster 线程卡在 `wl_display_roundtrip_queue` ← **正是我们观察到的 `wl_display.sync` 空转 + 30–55% CPU** |
| **#197105** `[Linux][Wayland] Flutter 3.50.1 fullscreen app freezes at startup under Sway` | CLOSED / DUPLICATE | **复现条件几乎逐字相同**：Sway（wlroots）、1080×1920 竖屏、`fl_dart_project_set_enable_impeller(project, FALSE)`（**Skia，与 `linux/runner/my_application.cc:79` 完全一致**）、3.50.0/3.50.1 冻死、**3.47.9 正常** |
| #196862 `Recreate the Wayland subsurface after the window is shown` | **OPEN** | subsurface 依赖 toplevel 的 `wl_surface`；GTK 换 surface 后不重建 → 黑窗/无内容。说明该渲染器对「窗口外观时序」高度敏感 |
| #195822 `FlViewRendererSubsurface … GTK frame clock stops after the first paint` | **OPEN** | 3.50 的 Wayland 渲染路径仍有未修问题（含 arm/Mesa 变体） |
| #196530 `Add FLUTTER_LINUX_RENDERER=opengl-gtk to opt out of the Wayland subsurface` | CLOSED（**被拒**，robert-ancell: "We don't want to support multiple ways of rendering"） | **3.50.1 没有官方的 subsurface 关闭开关**；只剩 `FLUTTER_LINUX_RENDERER=software` |

### 2.4 为什么表现成「一个窗口都不创建」

`linux/runner/my_application.cc`（本仓库，未在回归窗口内改动）：
- `:20-21` `first_frame_cb()` → `gtk_widget_show(gtk_widget_get_toplevel(view))`
- `:90` `gtk_widget_show(GTK_WIDGET(view))`（只 show 子 widget）
- `:96-98` `g_signal_connect_swapped(view, "first-frame", …)` + `gtk_widget_realize(view)`
- `:79` `fl_dart_project_set_enable_impeller(project, FALSE)`（Skia）

⇒ **顶层窗口的可见性完全由「引擎成功渲染出首帧」决定**。3.50.1 的 raster 线程与 GTK 线程在 `frame_mutex` 上互等（或 subsurface 拿不到父 surface），首帧事件永不发出 ⇒ `gtk_widget_show(toplevel)` 永不被调用 ⇒ 没有 xdg_toplevel / 无窗口；GTK 主循环仍在跑（所以有 Gdk cursor 警告、插件已注册、SNI 无 watcher），raster 线程在 EGL/wayland roundtrip 自旋（CPU 30–55%）。

Dart 侧的 `window..focus()..show()`（`lib/main.dart:200-262`）只是**再加一道**显示路径，且同样挂在「首帧调度」上（`:260` `scheduleFrameCallback(show)` / `:262` `addPostFrameCallback`），所以 Dart 侧改动救不回来。

### 2.5 排除其他 12 个提交（含推理过程）

- 其余提交全部是 Dart 层 UI/偏好/播放/更新逻辑，**没有任何一个能改变「引擎是否产出首帧」**。CPU 30–55% + `wl_display` 空转是**渲染线程**特征，Dart 侧 await 挂死只会是低 CPU 静默。
- 5678 删 CJK 字体：只影响字体回退，最多中文豆腐块；`FontUtils.init()`（`lib/utils/font_utils.dart:60-75`）只在自定义字体时返回 Future，删字体不会引入 await 阻塞。
- 5677 依赖 bump：window_manager/ tray_manager 都是 Dart↔native 的 channel 插件，Linux 注册在 `fl_register_plugins` 阶段完成（日志里已见 media_kit/SNI 说明注册走通了），不影响 raster。
- 5679 refresh_indicator patch：只改 framework 的 painter。若它在首帧 build/paint 抛异常，会看到 Dart 异常栈且窗口会在首帧后正常出现（不是无窗口 + 高 CPU）。
- 5673 平板默认 uiScale=1.2 / useSideBar=true：理论上可造成布局抖动，但它**需要首帧 build 才会发生**，而现状是首帧根本没产出；且 `DeviceUtils.isLinuxTablet` 依赖 `platformDispatcher.views.first.devicePixelRatio`（`lib/utils/device_utils.dart:30-31`），若这里抛异常也是 Dart 异常、CPU 低。**列为次级假设（推断）**，见 §4 判别步骤。

---

## 3. 修复方案

### 方案 A（推荐，最小可用）：回退 Flutter pin 到 3.47.9

回退 3 个提交即可（都在回归窗口尾部，互相独立、无交叉冲突）：

```bash
cd /home/xuqianhui/PiliPlus-apk/PiliPlus
git switch -c fix/pin-3479 f33ab6a83
git revert --no-edit d91f630cf   # pubspec.yaml:24 flutter 3.50.1→3.47.9；workflow:31 clone 3.50.1→3.47.9；patch.ps1 恢复 editable_text.patch
git revert --no-edit 405c0ff05   # nativeapi ^0.5.2 / window_manager ^0.6.0 / screen_retriever ^0.3.0 / tray_manager ^0.8.0；删 window_controller.dart 的 WindowScaleFactorChangedEvent case；pubspec.lock
git revert --no-edit 01c15c373   # 恢复 assets/fonts/WenQuanYiMicroHei.ttf + lib/utils/platform_font.dart + theme_utils 的字体回退（3.47.9 引擎无 fontconfig，必须一起回退，否则中文空白）
```
保留 5667–5674 的全部 Linux UI 适配（它们与引擎无关）。

- 预期的 diff 面：`pubspec.yaml`（3 处）、`pubspec.lock`、`.github/workflows/linux_arm64.yml:31`、`lib/scripts/patch.ps1`、`lib/utils/desktop/window_controller.dart`(+2 行删除)、`lib/utils/theme_utils.dart`、`lib/utils/platform_font.dart`(新增)、`assets/fonts/WenQuanYiMicroHei.ttf`(新增 4.6 MB)。
- **CI 需验证**：① Linux 构建成功（尤其 22/23 个 patch 在 3.47.9 上全 apply，`editable_text.patch` 必须被恢复，否则 patch.ps1 会 throw）；② deb 大小回到 ≈16.9 MB（字体回来了）；③ `dpkg-deb -f … Version` 递增（回退提交会让 rev-list count 继续增大，得到 5680+）。

### 方案 B（零构建，先做根因确证 / 临时缓解）

用现有 v9 的 deb，**只加环境变量**跑（3.50.1 `fl_engine.cc:696-709` 支持 `software` 值，走 `FlViewRendererSoftware`，完全绕开 subsurface）：
```bash
FLUTTER_LINUX_RENDERER=software /opt/PiliPlus/piliplus 2>&1 | tee /tmp/pp_sw.log
```
- 期望：**窗口出现**，stderr 出现 `Using the software renderer. Not all features are supported.` ⇒ 直接锁定 subsurface 渲染器。
- 若不行、且设备有 XWayland：`GDK_BACKEND=x11 /opt/PiliPlus/piliplus`（走 `FlViewRendererOpenGL`）。
- 反向确证：默认启动时 stderr 若出现 `Timed out waiting for subsurface frame of size …`，即 subsurface 路径的直接指纹；配合 `WAYLAND_DEBUG=1` 观察 raster 线程的 `wl_display.sync`/`wl_surface.commit`。
- ⚠️ 两个环境变量只能做诊断/救急，不能出货：software 渲染器会让 GL 纹理（media_kit 视频）不可用；x11 需要 XWayland 且 phosh 上通常没有。

### 方案 C（不推荐，仅记录）：等 3.50.2

#197353 已 cherry-pick 到 `flutter-3.50-candidate.0`（2026-12-02 merge），理论上覆盖 #196529 的死锁；但 **#196862 / #195822 仍 OPEN**（subsurface 与窗口显示时序问题），**不能保证**我们的「首帧前死锁 → 窗口永不出现」被完全修好。若要试，把 workflow 的 clone 分支临时改成 `flutter-3.50-candidate.0` 出一版实验包，不要合入 main。

### 方案 D（可选二次实验，保留 3.50.1 的 workaround）

改 runner 让窗口**先 show 再等首帧**：在 `my_application.cc` 的 `gtk_container_add(...)` 之后直接 `gtk_widget_show(GTK_WIDGET(window));`（保留 `first-frame` 回调作幂等 show）。这样顶层 `wl_surface` 先 map，subsurface 至少有父 surface。
- 风险（推断）：如果实际机制是 §2.2 的 `frame_mutex` 互等，提前 show 只会把「没窗口」变成「黑窗口 + 高 CPU」，**不解决根因**；不建议作为出货方案，只作为验证 3.50.1 是否可挽救的探针。
- 另注：`lib/scripts/patch.ps1` 只能 patch **framework Dart**，`libflutter_linux_gtk.so` 来自官方产物，**没法在现有 CI 里给引擎打 C++ 补丁**。

---

## 4. 判别/验证步骤（按成本从低到高）

1. **免费缩窗**：装 v8（`piliplus_arm64_v8.deb` = 5669 = 16697206d）→ 预期出窗口。若 v8 好，回归必在 5670–5679，而其中唯一引擎级改动就是 5676 `d91f630cf`。
2. **零构建确证**：`FLUTTER_LINUX_RENDERER=software`（方案 B）。出窗口 ⇒ subsurface 渲染器 = 根因（**这是最硬的一条判别**）。
3. **排除次级 Dart 假设**（若第 2 步无效）：用 `WAYLAND_DEBUG=1` / `gdb -p <pid> -ex "thread apply all bt"` 看是否卡在 `eglMakeCurrent`/`wl_display_roundtrip_queue`（引擎）还是 Dart isolate 空转（CPU 低）。也可在 v9 里 grep 日志是否有 `Unhandled exception`/Dart 栈（若有，才考虑 `storage_pref.dart` 新增的 `DeviceUtils.defaultUiScale` 默认值 —— 它在 `Pref.uiScale` 里被**急切求值**，会触碰 `platformDispatcher.views.first`，`lib/utils/storage_pref.dart:701-704` + `lib/utils/device_utils.dart:30-31`；`lib/main.dart:110` 在 `runApp` 之前就读 `Pref.uiScale`）。
4. **验证修复包**（方案 A）：
```bash
cd /home/xuqianhui/PiliPlus-apk/PiliPlus
git switch -c fix/pin-3479 f33ab6a83
git revert --no-edit d91f630cf 405c0ff05 01c15c373
git push -u origin fix/pin-3479                  # origin = xiaquwan1001/PiliPlus
gh workflow run linux_arm64.yml --repo xiaquwan1001/PiliPlus --ref fix/pin-3479
gh run list --workflow=linux_arm64.yml --repo xiaquwan1001/PiliPlus --limit 3
gh run watch <run-id> --repo xiaquwan1001/PiliPlus
gh run download <run-id> --repo xiaquwan1001/PiliPlus -n Linux_deb_arm64_package -D /tmp/pp-deb
dpkg-deb -f /tmp/pp-deb/piliplus_*.deb Version Architecture   # 期望 2.2.1+568x / arm64
```
设备侧验收：① 启动即出窗口（`wlrctl toplevel list` 能看到）；② 中文不为空（字体已回退）；③ 视频能播（GL 纹理正常）；④ CPU 空闲接近 0；⑤ 侧栏/平板布局仍是 5673 的行为（未被误回退）。

---

## 5. 残留风险

- 一旦保持在 3.50.1，`#196862`/`#195822` 两个 OPEN issue 意味着**即使死锁修好，Wayland 下仍有黑窗/错尺寸风险**；建议在 3.50.2 发布并实测通过前都钉 3.47.9。
- 3.47.9 会失去 arm64 引擎的 fontconfig 修复，需要继续随包 4.6 MB WenQuanYi（方案 A 已包含）。
- 若第 2 步（`software`）不出窗口，则说明还存在第二条独立故障（Dart 侧或 runner 侧），需回到步骤 3 取 gdb/日志。

---