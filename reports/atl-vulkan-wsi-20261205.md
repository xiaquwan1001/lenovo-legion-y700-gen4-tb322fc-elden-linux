# ATL 真墙③ Vulkan WSI：定因到 file:line + `sample_unity` 跨过（2026-12-05，第十九轮 lane b）

> 性质：**主机侧**、**零设备写、零外发、零系统包安装**。ATL 源码与两个前缀（`~/.local/atl-20261204`、`~/.local/atl-wrap-20261205`）全程**只读挂载**，未改一个字节。
> 物料 = P0 产物 + `out/atl-20261204/src/atl_test_apks/`；基线 = 第十八轮 `reports/atl-gles-surface-20261205.md`。
> 夹具（本轮新建）= `scripts/atl-vulkan-wsi.sh`（351 行）；产物 = `out/atl-t109-20261205/`（53 MB，`/out/*` 在 `.gitignore:51` 里）。
> 本 lane 文件边界内：**只新增 `scripts/atl-vulkan-wsi.sh`**；`scripts/atl-run.sh` / `atl-gles-surface.sh` 一字未动。

## 0. 一句话

**A 与 B 同时成立。** A = `sample_unity_app` 从 `3-native/vulkan` 前进到 **`5-window` / `ran_ok`**（窗口标题 `My project`，`vulkan=0 signal=0`），条件是把 ATL 的 `ATL_DIRECT_EGL=1` 那一支打开；
B = 崩点定因到 ATL 源码三处 **`src/libandroid/native_window.c:299` / `:417-423` / `:458`**——**WSI 创建面把 NULL 句柄无条件喂给 ICD**，不是环境变量问题，也不是驱动问题：桩在**同一台机、同一个 X 服务器**上，`dpy=NULL/window=0` 必崩（`si_addr=0x968`，与 T105 tombstone 的 `fault addr 0x968` 逐位一致），换成真 `dpy`+真 `window` 同一个 caps 调用就 `VK_SUCCESS`。

## 1. 复现：三档最小 C 桩（`out/atl-t109-20261205/src/vk_wsi_probe.c`，只依赖宿主已有 `libvulkan`/`libX11` 头）

命令（一律 `vscreen exec lob-remake`，未碰 `:0`、未起常驻 Xvfb）：

```bash
bash scripts/atl-vulkan-wsi.sh --probe all          # 内部 = build_probe + 三个模式各一次
```

| 档 | 形状 | 读数 | 判据 |
|---|---|---|---|
| `xattr-null` | 裸调 `XGetWindowAttributes(NULL,0)`（不含 Vulkan） | `SIGNAL 11 at stage=xattr si_addr=0x968` | 崩点就在 libX11 这一层 |
| `null` | `vkCreateXlibSurfaceKHR(dpy=NULL, window=0)`（**ATL 默认档的形状**） | `vkCreateXlibSurfaceKHR → VK_SUCCESS`，随后 caps → `SIGNAL 11 at stage=caps si_addr=0x968` | 复现 T105 崩，且 fault addr 对表 |
| `valid` | 真 `dpy`+真 `window`（`ATL_DIRECT_EGL=1` 的形状） | `vkGetPhysicalDeviceSurfaceCapabilitiesKHR → VK_SUCCESS minImageCount=3 maxImageCount=8 currentExtent=320x240` | 阳性对照成立 |

原始输出全文 = `out/atl-t109-20261205/evidence/{xattr-null,null,valid}.txt`。`null` 档的调用栈原文（**本轮桩，真崩**）：

```
[vk-wsi] vkCreateXlibSurfaceKHR(dpy=NULL, window=0) → VK_SUCCESS  surface=0x606cceaff5f0
[vk-wsi] [null] 调 vkGetPhysicalDeviceSurfaceCapabilitiesKHR(surface=0x606cceaff5f0) …
[vk-wsi] SIGNAL 11 at stage=caps si_addr=0x968 (fault addr)
/usr/lib/x86_64-linux-gnu/libc.so.6(+0x45cb0)
/usr/lib/x86_64-linux-gnu/libX11.so.6(XGetWindowAttributes+0x15)
/usr/lib/x86_64-linux-gnu/libGLX_nvidia.so.0(+0x9f13b)
/usr/lib/x86_64-linux-gnu/libnvidia-glcore.so.595.99.02(+0xcf062f)
/usr/lib/x86_64-linux-gnu/libnvidia-glcore.so.595.99.02(+0xcf036c)
out/atl-t109-20261205/bin/vk_wsi_probe(+0x1d36)      ← 我的桩调 caps 那一行
```

### 1.1 失败调用栈原文（APK 侧，T105 留下的 tombstone；本轮未变，直接引用）

`out/atl-p1-20261204/sample_unity_app/raw/atl.log` 第 115–140 行（原件仍在，未删）：

```
E/CRASH   (270834): pid: 270834, tid: 272016, name: UnityMain  >>> .../bin/android-translation-layer <<<
E/CRASH   (270834): signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x968
E/CRASH   (270834): Cause: null pointer dereference
E/CRASH   (270834):     rdi 0000000000000000  rsi 0000000000000000
E/CRASH   (270834): backtrace:
E/CRASH   (270834):       #00 pc 0000000000022fd5  /usr/lib/x86_64-linux-gnu/libX11.so.6.4.0 (XGetWindowAttributes+21)
...
	at libX11.XGetWindowAttributes(XGetWindowAttributes:21)
	at libGLX_nvidia.0x9f13a(Native Method)
	at libnvidia-glcore.0xcf062e(Native Method)
	at libnvidia-glcore.0xcf036b(Native Method)
	at libandroid.bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR(bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR:46)
	at libunity.0x4f8738(Native Method)
```

`rdi=0 rsi=0` = `dpy=NULL`、`window=0`；`0x968` = libX11 读 `dpy->xdefaults` 的字节偏移 ⇒ **空指针解引用的地址指纹**。桩在**没有 Unity、没有 ATL** 的条件下拿到同一个地址，说明崩因只在这两个入参。

## 2. 归因：ATL 源码三处（`out/atl-20261204/src/android_translation_layer`，HEAD `b87f0455f` = `origin/master` 现点）

ATL 的 SurfaceView → Vulkan WSI 链上有一个**环境开关**（ATL 自己的 `doc/Envs.md` 里有 `ATL_DIRECT_EGL`）：

1. **`src/libandroid/native_window.c:299-300`** —— 默认档什么都不做：
   ```c
   299: 	if (!getenv("ATL_DIRECT_EGL")) {
   300: 		// nothing to do
   301: 	} else if (GDK_IS_WAYLAND_DISPLAY(display)) {
   ```
   ⇒ `ANativeWindow` 的 `x11_display` / `egl_window`（Wayland 档是 `wayland_display`/`wayland_surface`）**保持 `calloc` 的 0**。
   只有 `ATL_DIRECT_EGL=1` 那一支才会在 `:354-355` 取 X11 display、在 `:335-383` 建真 X11 子窗并填 `egl_window`。
2. **`src/libandroid/native_window.c:417-423`** —— `bionic_vkCreateAndroidSurfaceKHR` **不校验**就往 ICD 送：
   ```c
   417:		VkXlibSurfaceCreateInfoKHR x11_create_info = {
   418:			.sType = VK_STRUCTURE_TYPE_XLIB_SURFACE_CREATE_INFO_KHR,
   419:			.dpy = pCreateInfo->window->x11_display,   /* ← 默认档 = NULL */
   420:			.window = pCreateInfo->window->egl_window, /* ← 默认档 = 0 */
   421:		};
   423:		ret = vkCreateXlibSurfaceKHR(instance, &x11_create_info, pAllocator, pSurface);
   ```
   loader 只把这两个值存进 `VkSurfaceKHR`、**不校验**（桩已验证：`dpy=NULL` 也返回 `VK_SUCCESS`），把错误推到"第一次用"的地方。
   Wayland 分支（`:407-413`）同构。
3. **`src/libandroid/native_window.c:458-460`** —— `bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR` 直转驱动：
   ```c
   458: VkResult bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR(VkPhysicalDevice physicalDevice, VkSurfaceKHR surface, VkSurfaceCapabilitiesKHR *pSurfaceCapabilities)
   460: 	VkResult res = vkGetPhysicalDeviceSurfaceCapabilitiesKHR(physicalDevice, surface, pSurfaceCapabilities);
   ```
   ⇒ ICD（`libnvidia-glcore` → `libGLX_nvidia`）对 `dpy=NULL` 调 `XGetWindowAttributes(NULL, 0)` ⇒ SIGSEGV。函数后半段（`:461-470`）只在 `res==VK_SUCCESS` 时改 `currentExtent`/`supportedTransforms`，救不了崩。

**为什么 `Android` 上不崩**：真 Android 的 `vkCreateAndroidSurfaceKHR` 吃的是 `ANativeWindow*`，hwui/SurfaceFlinger 保证句柄有效；ATL 把它映射成 `VkXlibSurfaceCreateInfoKHR` 时**丢掉了这个不变式**。
**上游做法（ATL 自己的既有模式）**：同一个函数 `:424-427` 对"backend 既不是 Wayland 也不是 X11"就是**直接返回 `VK_ERROR_UNKNOWN`**，不做半成品 surface。修法照抄这个模式即可。

### 2.1 最小改动方案（**未应用**；ATL 树本轮只读，交父代理决定是否在 atl 分支落地）

一处补丁、两个 hunk（Wayland/X11 各一），**只加校验、不改语义**，通用代码里无平台特例：

```c
--- a/src/libandroid/native_window.c
+++ b/src/libandroid/native_window.c
@@ -406,6 +406,9 @@ VkResult bionic_vkCreateAndroidSurfaceKHR(...)
 	if (GDK_IS_WAYLAND_DISPLAY(display)) {
+		if (!pCreateInfo->window->wayland_display || !pCreateInfo->window->wayland_surface)
+			return VK_ERROR_INITIALIZATION_FAILED;   /* ANativeWindow_fromSurface() 没建子 surface */
 		VkWaylandSurfaceCreateInfoKHR wayland_create_info = {
@@ -415,6 +418,9 @@
 	} else if (GDK_IS_X11_DISPLAY(display)) {
+		if (!pCreateInfo->window->x11_display || !pCreateInfo->window->egl_window)
+			return VK_ERROR_INITIALIZATION_FAILED;   /* 同上：默认档 native_window.c:299 不建 X11 子窗 */
 		VkXlibSurfaceCreateInfoKHR x11_create_info = {
```

- **效果**：SIGSEGV → 干净的 `VK_ERROR_INITIALIZATION_FAILED`。Vulkan 应用按规范必须处理这个返回（Unity 会退回 GLES / 报错退出，不再崩），**不会**再走到驱动里崩。
- **为什么不是"默认档也建子窗"**（另一种写法）：那要动 `native_window.c:299`，即改变默认 EGL 呈现路径（第十八轮的 fake-surface 链），影响面覆盖 4 枚基线 APK —— 太大，且与"通用代码别改行为"冲突；本轮所有读数都表明那 4 枚靠默认档才是 `ran_ok`。
- 若上游要更彻底：`ANativeWindow_fromSurface()` 里把"建子窗"从 `ATL_DIRECT_EGL` 开关里拆出来（WSI 需要，EGL 不需要），但那要重排 EGL/WSI 两条链的耦合，属独立系列，不在本轮范围。

## 3. 跨过：`sample_unity_app` → `5-window` / `ran_ok`

命令（本轮矩阵里 sample_unity 那一行就是这么跑的）：

```bash
ATL_PREFIX=$HOME/.local/atl-wrap-20261205 ATL_P2_OUT=out/atl-t109-20261205 ATL_DIRECT_EGL=1 \
  timeout -k 20 105 bash scripts/atl-sandbox.sh --run out/atl-20261204/src/atl_test_apks/sample_unity_app.apk -t 45
```

读数（`out/atl-t109-20261205/sample_unity_app/verdict.txt`）：

```
stage=5-window
attribution=ran_ok
counters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0
atl_rc=124 inner_rc=124 window_hit=1
window_hits=|My project|3695798
profile=lob-remake host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:0) GDK_BACKEND=x11
```

日志侧交叉证据（`out/atl-t109-20261205/sample_unity_app/raw/atl.log`）：`SIGSEGV` 出现 **0 次**；
`I/Unity: Product Name: My project`（:170）、`I/SwappyVk: Returning refresh duration of 16666667 nsec`（:174，:189，**连续两次** = 过了首帧节拍协商）、`onWindowFocusChanged … hasFocus: true`（:162-163）。
`atl_rc=124` = 45 s 时间盒到点被 `timeout` 收尸（还活着），与第十八轮 4 枚同口径，**不是失败**。

机理：`ATL_DIRECT_EGL=1` 打开 `native_window.c:334-386` 那一支 ⇒ `x11_display` + 真 X11 子窗 `egl_window` 被填上 ⇒ §2 第 2 步送进 ICD 的句柄有效 ⇒ caps 正常（= `evidence/valid.txt`）。

## 4. 5 枚矩阵（`out/atl-t109-20261205/matrix-20261205.tsv`，产物树里唯一的 `.tsv`）

命令：`timeout -k 20 900 bash scripts/atl-vulkan-wsi.sh --matrix -t 45`（串行，单枚 `timeout -k 20 105`）。

| apk | stage | attribution | window_hit | counters | atl_rc | direct_egl |
|---|---|---|---|---|---|---|
| `demo_app.apk` | 5-window | **ran_ok** | 1 | `native=0 gl=0 vulkan=0 lifecycle=3 signal=0` | 124 | 0 |
| `gles3jni.apk` | 5-window | **ran_ok** | 1 | `native=0 gl=0 vulkan=0 lifecycle=3 signal=0` | 124 | 0 |
| `sample_sdl2_app.apk` | 5-window | **ran_ok** | 1 | `native=0 gl=0 vulkan=0 lifecycle=4 signal=0` | 124 | 0 |
| `ndk_sample_endless_tunnel.apk` | 5-window | **ran_ok** | 1 | `native=0 gl=0 vulkan=0 lifecycle=3 signal=0` | 124 | 0 |
| **`sample_unity_app.apk`** | **5-window** | **ran_ok** | 1 | `native=0 gl=0 vulkan=0 lifecycle=3 signal=0` | 124 | **1** |

- **不回归**：4 枚第十八轮基线**全部仍 `5-window/ran_ok`**，counters 与 `out/atl-t108-20261205/matrix-20261205.tsv` 逐字一致（`lifecycle` 3/3/4/3 也对得上）。
- **阴性对照（判据有牙）**：`bash scripts/atl-vulkan-wsi.sh --neg -t 40` ⇒ tunnel 去掉 OpenSLES shim =
  `stage=3-native attribution=native_symbol runner_rc=1`（`out/atl-t109-20261205/neg-noshim/`），与第十八轮 `neg-noshim` 同读数 ⇒ 本轮的 `ran_ok` 不是判据被放宽换来的。

### 4.1 一个必须写下来的口径坑（本轮踩到并修正）

首次矩阵用 `atl-sandbox.sh` 的**默认前缀** `~/.local/atl-20261204` 跑，tunnel 掉回 `3-native/native_symbol`
（`native=6 service=4 signal=1`，`atl_rc=134`，`failed to link libgame.so`）——**不是回归**，是第十八轮夹具一直用的是
`ATL_PREFIX=~/.local/atl-wrap-20261205`（wrap 表 = `pthread_*` 那条链的前提，见 `reports/atl-native-wrap-20261205.md`）。
单枚复跑验证：同一条命令换 `ATL_PREFIX=atl-wrap-20261205` ⇒ **`5-window/ran_ok` `native=0`**。新夹具因此把前缀写死成第十七/十八轮同值（`scripts/atl-vulkan-wsi.sh:63`）。
**教训**：拿 `atl-sandbox.sh` 直跑时，前缀不是"随便哪个 ATL 前缀都行"。

## 5. 夹具契约（`scripts/atl-vulkan-wsi.sh`，`sha256 30c5b8ec…6aa25`）

| 模式 | 语义 |
|---|---|
| `--help` | 用法（`gate.sh --lane b` 用它判 rc=0） |
| `--probe [xattr-null\|null\|valid\|all]` | 三档桩；判据走同一个 `probe_verdict()`，崩了也要崩在 `stage=caps` 且 `si_addr=0x968` |
| `--run <stem\|apk> [--no-direct-egl]` | 单枚，默认 `ATL_DIRECT_EGL=1` |
| `--matrix [-t N]` | 5 枚 → `matrix-20261205.tsv`；每枚跑完把 `stages.tsv` 改名 `stages.txt`（保住"树里只有一个 .tsv"这条约定） |
| `--neg [-t N]` | tunnel `--no-opensles` ⇒ 必须 `3-native/native_symbol` |
| `--self-test` | 离线，**不建窗、不起 vscreen**；本轮 `PASS=17 FAIL=0` |

自检里的 NEG（每条都实测会红，不是摆设）：

- `S4` 桩判据：fault addr 换成 `0x8` / 崩在 `stage=surface` / **没崩** / valid 档返回 `VkResult(-1)` —— 四种都必须判红。
- `S6` 矩阵判据：只有 4 枚 / `demo_app` 回归成 `3-native/gl` / **`sample_unity` 只写行不给读数（仍 `3-native/vulkan`）** —— 三种都必须判红（第三条是自检自己抓出来的真洞：第一版 `matrix_verdict()` 只查行在不在，已修）。
- `S7` 定因锚点：`native_window.c:299` 与 `:417` 的行号必须与报告引用一致；`vkCreateXlibSurfaceKHR(instance, &x11_create_info` 仍在（**上游哪天修了，自检会红并提示重写报告**）。
- `S8` 显示隔离：`atl-run.sh` 的 `env -u WAYLAND_DISPLAY` 仍在；本脚本里 `grep -cE 'Xvfb :[0-9]|DISPLAY=:[0-9]'` 必须为 0。

## 6. 改动面与回滚

本 lane **没有改任何 tracked 文件**（`git diff --stat` 对 lane b 文件边界为空；仓里其它改动属 lane a/c/d，与本 lane 无关）：

```bash
$ git status --short -- scripts/atl-vulkan-wsi.sh scripts/atl-run.sh scripts/atl-gles-surface.sh
?? scripts/atl-vulkan-wsi.sh

$ git diff --stat -- scripts/atl-vulkan-wsi.sh scripts/atl-run.sh scripts/atl-gles-surface.sh
（空）

$ git check-ignore -v out/atl-t109-20261205/matrix-20261205.tsv
.gitignore:51:/out/*	out/atl-t109-20261205/matrix-20261205.tsv
```

新增件（`files changed` 口径）：`scripts/atl-vulkan-wsi.sh`（1 个 tracked 目录内的新文件）+ `out/atl-t109-20261205/**`（未跟踪、被 `.gitignore` 挡住）+ `reports/atl-vulkan-wsi-20261205.md`（本文件）。
`out/atl-t109-20261205/src/vk_wsi_probe.c`、`bin/vk_wsi_probe` 是**上一轮次同一 lane 的遗留**（14:43-14:45），本轮沿用并复跑（`--self-test` 会重编）。

回滚（删即净，无系统路径写入）：

```bash
rm -f scripts/atl-vulkan-wsi.sh
rm -rf out/atl-t109-20261205
# 如需保留读数：只删可再生的体积（dex2oat 缓存），raw 日志/verdict/evidence 留着
rm -rf out/atl-t109-20261205/*/home out/atl-t109-20261205/neg-noshim/*/home
```

## 7. 纪律核对

| 项 | 读数 |
|---|---|
| GUI 只走 `vscreen exec lob-remake` | 桩（`vscreen exec` 包裹）×3、矩阵 5 枚（`atl-sandbox.sh` 内部 `vscreen exec`）、neg 1 枚 |
| 不碰 `:0` / 不起常驻 Xvfb | 自检 S8 机器判（本脚本 `Xvfb :N`/`DISPLAY=:N` 命中数 0）；每次运行 `host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:0)` |
| 不装系统包 | 只用 `gcc` + 已在机的 `libvulkan-dev`/`libx11-dev` 头；`dpkg` 无动作 |
| ATL 两个前缀只读 | 全部 `--ro-bind`；本 lane 无写入动作 |
| 设备零动作 | 未 ssh/adb/fastboot；本 lane 不持设备锁 |
| 零外发 | 未发邮件/issue/评论；未 `git commit`/`push` |
| 产物体量 | 跑完 1.1 GB → 清 `home/.cache/art`（dex2oat，可再生）后 **53 MB**，raw 日志全留 |

## 8. 未覆盖 / 下一步（一条）

- **未覆盖**：`ATL_DIRECT_EGL=1` 这一支在 **Wayland 后端**（`native_window.c:301-333`，`wl_egl_window`）没有等价验证 —— 本机夹具是 `GDK_BACKEND=x11`。跨过后**画面内容**只证明了窗口存在 + 标题对 + 无崩（`window_hit=1`），**没有做像素判据**（第十八轮的 `xwin_capture` 没接进本夹具）。
- **下一步（一条）**：把 §2.1 的两 hunk 校验补丁在 ATL 分支上落地 + 用 `ATL_DIRECT_EGL` 不设的默认档复跑 5 枚（预期 `sample_unity` 从 SIGSEGV 变成 `VK_ERROR_INITIALIZATION_FAILED` 的干净报错、另 4 枚不变），据此判断"默认档是否也该建 X11 子窗"这个更大的决定。

---

时间戳：**2026-12-05**（本地 15:20–15:45 段；探针 15:2x、矩阵 15:32–15:36、neg 15:4x）。
