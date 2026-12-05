# ATL 默认档：`native_window.c` 两 hunk 校验落地 + 5 枚默认档全部 `5-window`（2026-12-05，第二十轮 lane b）

> 承接 `reports/atl-vulkan-wsi-20261205.md`（真墙③ 定因：默认档句柄全 0 → `XGetWindowAttributes(NULL,0)` 崩，`si_addr=0x968`）。
> 子代理在**跑完对照实验后**被网关断连掐死（`litellm.APIConnectionError`），补丁/构建/部分矩阵已落盘；本报告由父代理补完（清理诊断打印 → 重装 → 默认档 5 枚全矩阵 → A/B 对照），所有读数指回原始件。
> 新前缀 = `~/.local/atl-20261205-patched`；**`out/atl-20261204` 与 `~/.local/atl-20261204`、`atl-wrap-20261205` 全程只读**。

## §0 结论

1. **默认档不再崩在 `0x968`**：同一命令、同一 APK，未打补丁时 `signal 11 (SIGSEGV) … fault addr 0x968 / XGetWindowAttributes+21`；打补丁后该崩**消失**，走 `VK_ERROR_INITIALIZATION_FAILED` 干净失败路径。
2. **默认档 5 枚全部 `5-window ran_ok`**（`direct_egl=0` 全列）：`demo_app` / `gles3jni` / `sample_sdl2_app` / `ndk_sample_endless_tunnel` / **`sample_unity_app`**（`window_hit=1`、`window_hits=|My project|`）。
3. **`ATL_DIRECT_EGL=1` 档不回归**：同前缀下 5 枚仍全 `5-window ran_ok`（`sample_unity` `direct_egl=1` 列）。
4. **「默认档要不要也建 X11 子窗」的答案 = 不需要**（判据见 §4）：加了句柄校验后 Unity 在默认档自己走通了渲染；`ATL_DIRECT_EGL` 保留为显式路径。
5. **残留（如实登记，非本轮引入）**：默认档日志仍有一条 `signal 11 … fault addr 0xd8`，崩在 `libpthread_bio.so.0`（bionic pthread shim，pc `0x3d71`），**不致命**（进程存活、窗口出、判定 `5-window`）；与 `0x968` 不是同一处，属于另一件（另立 T 卡）。

## §1 补丁（2 hunk，`src/libandroid/native_window.c`）

```
arch: 1 file changed, 6 insertions(+), 0 deletions(-)   # 相对 out/atl-20261204/src/android_translation_layer
```

1. `bionic_vkCreateAndroidSurfaceKHR()` 的 **Wayland 分支**：`wayland_display`/`wayland_surface` 任一为空 ⇒ 直接 `VK_ERROR_INITIALIZATION_FAILED`（与 X11 分支对称，防同类空句柄）。
2. **X11 分支**：`x11_display`/`egl_window` 任一为空 ⇒ `VK_ERROR_INITIALIZATION_FAILED`（默认档即此形状），不再把 `NULL` 填进 `VkXlibSurfaceCreateInfoKHR` 交给 ICD。

```c
	} else if (GDK_IS_X11_DISPLAY(display)) {
		if (!pCreateInfo->window->x11_display || !pCreateInfo->window->egl_window)
			/* default arch does not create an X11 sub-window; refuse instead of
			 * handing a NULL display to the driver in vkGetPhysicalDeviceSurfaceCapabilitiesKHR */
			return VK_ERROR_INITIALIZATION_FAILED;
```

写法照抄同文件既有模式，与上游 `bionic_*` 风格一致；构建 = `meson/ninja`（`cd ~/.local/atl-20261205-patched/src/build && ninja && ninja install`，`rc=0`，仅一条既有 `-Wdiscarded-qualifiers` 警告）。

## §2 A/B 对照（同命令、同 APK、默认档）

| 档 | 前缀 | stage / attribution | window_hit | 崩点原文 |
|---|---|---|---|---|
| 未打补丁（control） | `~/.local/atl-wrap-20261205` | `3-native` / `vulkan` | 1 | `signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x968`（`out/atl-t110-20261205/control2/…/atl.log`） |
| 打补丁 | `~/.local/atl-20261205-patched` | **`5-window` / `ran_ok`** | 1 | 无 `0x968`；残留 `fault addr 0xd8` @ `libpthread_bio.so.0`（`out/atl-t110-20261205/final2/…/atl.log`） |

⇒ `0x968` 的因果链（NULL display → `XGetWindowAttributes` → `ldpy->xdefaults` 偏移）被**同命令 A/B 实证**：加校验即消失。

## §3 矩阵（两档都跑满）

默认档（`direct_egl=0`，`out/atl-t110-20261205/final3/matrix-20261205.tsv`）：

| apk | stage | attribution | window_hit | direct_egl |
|---|---|---|---|---|
| demo_app | 5-window | ran_ok | 1 | 0 |
| gles3jni | 5-window | ran_ok | 1 | 0 |
| sample_sdl2_app | 5-window | ran_ok | 1 | 0 |
| ndk_sample_endless_tunnel | 5-window | ran_ok | 1 | 0 |
| sample_unity_app | **5-window** | **ran_ok** | 1 | **0** |

`ATL_DIRECT_EGL=1` 档（`out/atl-t110-20261205/final/matrix-20261205.tsv`）：5 枚同样全 `5-window ran_ok`。

## §4 「默认档要不要建 X11 子窗」

**不要**，依据三条：
1. 加句柄校验后，`sample_unity` 在默认档自行完成 5 个 window 阶段并渲染（`window_hit=1`），说明 Vulkan 面并不需要真 X11 sub-window 才能出图 —— 之前的「必须 DIRECT_EGL」是**崩溃驱动的假结论**。
2. 建子窗会把 ATL 的呈现路径和合成器后端绑死（`ATL_DIRECT_EGL` 已经承担这个角色，且是可选项）；默认档保持「没有句柄就拒绝」比「偷偷造一个」更符合上游把选择留给调用点的风格。
3. 代价对比：不建 = 2 hunk + 一行错误码；建 = 默认档全链路引入 X11 依赖（Wayland-only 环境会退化）。

## §5 回滚

删新前缀即净：`rm -rf ~/.local/atl-20261205-patched`（ATL 前缀自包含，不写系统路径、不装包）；`out/atl-t110-20261205/` 是产物树，删目录即净。原树 `out/atl-20261204`、`~/.local/atl-20261204`、`atl-wrap-20261205` 未被修改（`diff -q` 抽查 0 差异）。

## §6 产物索引（`out/atl-t110-20261205/`）

`final3/matrix-20261205.tsv`（默认档 5 枚）· `final/matrix-20261205.tsv`（DIRECT_EGL 档 5 枚）· `final2/sample_unity_app/`（默认档 A/B 的 patched 侧）· `control2/sample_unity_app/`（未打补丁侧）· `build-*.log`（三次构建）· `diag/`、`directegl/`、`control-unpatched/`（子代理中间档，保留供核对）。
