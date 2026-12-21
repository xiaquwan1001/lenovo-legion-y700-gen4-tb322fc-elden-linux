# ATL 真墙②（GLES/SurfaceView）：判据假阳性已修，gles3jni 前进到 5-window/ran_ok —— 2026-12-05 第十八轮 lane c

> 性质：**主机侧**跑 APK + 只读读 ATL 源码。零设备写（未 ssh/adb/scp/fastboot）、**零外发**（未发信/issue/MR/评论，未 push）、
> 不装系统包、不 commit。GUI **全程 `vscreen exec lob-remake`**（本 lane 独占），未碰 `:0`、未起 `Xvfb :N`。
> 账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/LANE-c.md` / `PLAN.md` §2 lane c；上游依据 = `TASKS/next/T105.md`、`archive/20261219-reports-old/t105-atl-p1-20261204.md`、`reports/atl-opensles-20261205.md`。
> 物料：ATL 前缀 `~/.local/atl-wrap-20261205`（**只读**，未改）、源树 `out/atl-20261204/src/android_translation_layer`（ATL `b87f0455f`，只读）、APK `out/atl-20261204/src/atl_test_apks/`。
> 新件：`scripts/atl-gles-surface.sh`、`out/atl-t108-20261205/{src,bin,egl-probe,evidence}/`、`out/atl-t108-20261205/matrix-20261205.tsv`；改件 `scripts/atl-run.sh`、`scripts/atl-sandbox.sh`（各一处 `attribute()` 的 gl 判据）。

## 0. 一句话

`gles3jni` **一直在渲染**：窗口像素抓取拿到 960×540 上 **99 989 种颜色**的四边形网格图（§2.3）。
它之所以长期停在 `3-native / gl`，是因为夹具 `attribute()` 把 GLThread 打印的 **surface 到手之前的正常等待行**
（`mHaveEglContext: false … mWaitingForSurface: true`）当成了 GL 失败 —— 与上一轮修掉的 GSK `VK_SUBOPTIMAL_KHR`
误判同类。修掉这条假阳性后 4 枚 APK **全 `5-window/ran_ok`**，且每枚都抓到真内容。
**结论 = 走 A（跨过），且「真墙②」在 gles3jni 这一枚上不是 EGL/WSI 缺口。**
同时用四支最小桩把 EGL/WSI 面钉死：`x11` / `surfaceless` / `atl-indirect` 三条 **PASS**，`gbm` **FAIL（驱动面，不是 ATL 面）**。

## 1. 结论的边界（不夸大的部分）

- 本轮证明的是「**GLES 呈现链在本机 vscreen 环境下能通，且 gles3jni 真出图**」，不是「所有 GLES APK 都能过」。
  仍未覆盖：Vulkan 面（C 档，`T105` 决策③）、`ATL_DIRECT_EGL` 的 Wayland 子面（本机 `GDK_BACKEND=x11`，走的是 X11 子窗，§2.5）、以及**帧率/撕裂**这类质量判据（本轮只判「有没有内容」，不判「多快」）。
- `sample_sdl2_app` 的判据本就不稳（`reports/atl-native-wrap-20261205.md` §6 既有登记），本轮它是 `ran_ok` + 139 色，**不当回归闸用**。
- 没有「失败调用栈」可贴：这几枚 APK 本轮**没有失败**。可贴的「原文」是**被误读的那几行日志**（§2.4）——那正是本轮的定因。

## 2. 手法与证据链

### 2.1 ATL 侧真实链路（`file:line`，只读源码读出来的）

SurfaceView → EGL surface → 屏幕，在 ATL 里是**两条**路径，由 `ATL_DIRECT_EGL` 切换：

| 环节 | 非 DIRECT（默认，间接贴图） | DIRECT（直画） |
|---|---|---|
| Java 侧 SurfaceView 挂 GTK 件 | `src/api-impl-jni/widgets/android_view_SurfaceView.c:163`（`gtk_graphics_offload_new(dummy)`） | 同左 |
| EGLDisplay 选平台 | `src/libandroid/egl.c:95` `bionic_eglGetDisplay()`：GDK 是 X11 就 `EGL_PLATFORM_X11_KHR`，Wayland 就 `EGL_PLATFORM_WAYLAND_KHR` | 同左 |
| Surface→ANativeWindow | `src/libandroid/native_window.c:299`（`if (!getenv("ATL_DIRECT_EGL"))` 什么也不做） | `native_window.c:335-383`（X11 子窗 `XReparentWindow`）/ `:307-330`（Wayland 子 surface） |
| eglCreateWindowSurface | `egl.c:255` → `:271` **伪 surface**（`ATLSurface` GObject，不是真 EGLSurface） | `egl.c:269` 真 `eglCreateWindowSurface` |
| 绘制落点 | `egl.c:349` `bionic_eglMakeCurrent` 把 App 的 FBO 绑成 back buffer；`:456` `bionic_eglSwapBuffers` 换 buffer 并 `g_idle_add(queue_texture)` | 直画，无中转 |
| 上屏 | `egl.c:420` `queue_texture()`：`gdk_surface_create_gl_context` → `glEGLImageTargetTexture2DOES`（`:437`）→ `GdkGLTexture` → `SurfaceView.c:57` `gtk_snapshot_append_texture` | `SurfaceView.c:40-50` 「挖洞」`GSK_PORTER_DUFF_CLEAR` + 子窗自己画 |

**这段里没有任何一处缺 EGL/WSI 路径** —— 也就是说，如果真有墙，它只能在这段之外（本机不自研 WSI 的判断与 `T105` 决策③一致）。

### 2.2 四支最小桩（`out/atl-t108-20261205/src/egl_probe.c`，458 行，gcc 现编与本机头文件）

每条桩只做三件事：拿 context → 画固定颜色（clear 到 rgb(0,204,25)）→ 读回像素核对。跑法 `scripts/atl-gles-surface.sh --probe all`。

| 后端 | verdict | 关键读数 | 判词 |
|---|---|---|---|
| `surfaceless`（`EGL_PLATFORM_SURFACELESS_MESA`） | **PASS** | EGL 1.5 / NVIDIA RTX 4060 / ES 3.2 / `readback_px rgba(0,204,25,255)` | 能拿 context 能画（FBO），**但没有 window，天然不能给 SurfaceView 上屏** |
| `x11`（`EGL_PLATFORM_X11_KHR`，`:3` = vscreen 的 Xwayland） | **PASS** | 同上，pbuffer 64×64 | **ATL 默认档真正走的就是这条** ⇒ 本机这条路是通的 |
| `atl-indirect`（复刻 `egl.c:271/420` 的跨 context 导入） | **PASS** | `cross_context_px rgba(0,204,25,255)`、`cross_context_match yes` | App 的 FBO/纹理 → `eglCreateImage` → **另一个** GL context 用 `glEGLImageTargetTexture2DOES` 导入，读回一致 ⇒ 呈现链的「跨 context」那段成立 |
| `gbm`（`EGL_PLATFORM_GBM_KHR` + `gbm_surface`，`/dev/dri/renderD128`） | **FAIL** | `egl_vendor_pre NVIDIA`；`eglCreateWindowSurface gbm_surface 失败 0x3003 (EGL_BAD_ALLOC)` | **驱动面**：NVIDIA EGL 不认 Mesa 的 gbm device；换 Mesa EGL 又 `eglInitialize 0x3001`（`pci id for fd 3: 10de:2882, driver (null)` = 本卡没有 Mesa DRI 驱动，这正是 ATL 日志里那条 `MESA-LOADER: failed to retrieve device information` / `egl: failed to create dri2 screen` 的来源） |

读数原文：`out/atl-t108-20261205/egl-probe/{surfaceless,x11,atl-indirect,gbm}.txt` + `probe-summary.txt`。
**结论：可行的是 `x11`（ATL 现用档）与 `surfaceless`（离屏，只能画不能上屏）；`gbm`/`wl_drm` 在本机不可用，绕过去没有收益。**
所以「把可行那条接进夹具」= **不需要改 ATL 的后端选择**，需要改的是**夹具的判据**（§2.4）。

### 2.3 呈现证据：从 X11 侧抓**窗口自身**的像素（不是窗口树）

为什么必须另写抓取工具（`out/atl-t108-20261205/src/xwin_capture.c`，134 行）：
ATL 跑在 vscreen 的 sway 里、客户端是 Xwayland 的 X11 客户，**Xwayland 是 rootless**——
顶层窗各是一块 `wl_surface`，X 根窗口上没有内容，`ffmpeg -f x11grab` 抓到的是空根窗口
（实测：空屏与跑着 gles3jni 的两帧**逐字节同大小 14567 B**）。要拿客户端真画出来的像素必须走 Composite：

```
$ vscreen exec lob-remake -- out/atl-t108-20261205/bin/xwin_capture :3 <name|@any> window.ppm
captured 0x400005 "GLES3JNI" 960x540 -> …/gles3jni/window-42.ppm
$ python3 -c "from PIL import Image; im=Image.open('…/gles3jni/window.ppm'); print(im.size, len(im.getcolors(maxcolors=300000)))"
(960, 540) 99989
```

| APK | 窗口标题（抓到的） | 全图不同颜色数 | 人读 |
|---|---|---|---|
| `demo_app` | `demo_application` | 444 | 文字页（与 P2 截图一致） |
| `gles3jni` | `GLES3JNI` | **99 989** | 满屏彩色四边形网格 = ES3 renderer 真在画（图见 `…/gles3jni/window.ppm`） |
| `sample_sdl2_app` | `Game` | 139 | SDL2 示例画面 |
| `ndk_sample_endless_tunnel` | `Endless Tunnel` | 171 | 原生菜单：Endless Tunnel / Story / Play / About |

`gles3jni` 那张图是本轮最硬的一条：**99403→99989 量级的不同颜色**只可能来自 GL 渲染（纯 GTK 空窗是 1 色）。

### 2.4 定因：P1 那句「GLThread 拿不到 EGL surface」在读什么

`out/atl-t108-20261205/gles3jni/raw/atl.log`（默认日志级，`-t 45`）原文，行号照抄：

```
122: I/GLThread(    2): starting tid=9
123: I/GLThread(    2): noticed surfaceView surface lost tid=9
124: I/GLThread(    2): waiting tid=9 mHaveEglContext: false mHaveEglSurface: false … mHasSurface: false … mWaitingForSurface: true mWidth: 0 mHeight: 0 …
134: I/GLThread(    2): surfaceCreated tid=9
135: I/GLThread(    2): noticed surfaceView surface acquired tid=9
136: I/GLThread(    2): waiting tid=9 mHaveEglContext: false mHaveEglSurface: false … mHasSurface: true … mWaitingForSurface: false …
138: W/GLThread(    2): egl createSurface
139: W/GLThread(    2): onSurfaceCreated
146: W/GLThread(    2): onSurfaceChanged(960, 493)
147: I/GLThread(    2): sending render notification tid=9
```

`mHaveEglContext: false` 这 3 行**全部出现在 138 行之前**（= `EglHelper.createSurface()` 还没被调），
之后 `egl createSurface` 没有再打任何错误、`onSurfaceCreated` / `onSurfaceChanged(960,493)` 都到了，
`eglSwapBuffers` 也没打 `failed`（那条在 `services/…/GLSurfaceView.java:1502` 之后、失败时会 `W/GLThread: eglSwapBuffers failed: EGL_…`）。
仅有的两条 EGL 噪声是 **GTK 自己**（`libEGL warning: MESA-LOADER…` / `egl: failed to create dri2 screen`，行 1/7/12，
即 §2.2 gbm/Mesa 那条驱动面读数的同源现象），之后 GTK 落到 NVIDIA EGL 就正常了。

⇒ **`attribute()` 的 gl 计数把「正常的等待态」当失败，这 3 行就是 `gl=3` 的全部来源**（旧判据：`gles3jni gl=3`）。

**修法**（`scripts/atl-run.sh` / `scripts/atl-sandbox.sh` 两处抄写的 `attribute()` 同步改）：
把 `mHaveEglContext: false` 从 gl 判据里去掉，换成**真失败信号**：

```
旧：EGL_BAD_|eglCreate[A-Za-z]* failed|eglMakeCurrent failed|gdk_gl_context_make_current\(\) failed|mHaveEglContext: false|GLESv[23]|glGetError|GLUtils
新：EGL_BAD_|eglCreate[A-Za-z]* failed|eglMakeCurrent failed|eglSwapBuffers failed|gdk_gl_context_make_current\(\) failed|mSurfaceIsBad: true|GLESv[23]|glGetError|GLUtils
```

`mSurfaceIsBad: true` 是「surface 被标坏」时 GLThread 自己打的那一列（`GLSurfaceView.java:1488` 的 waiting 行里就在打它），
`eglSwapBuffers failed` 是换面失败的专属行 ⇒ **假阴性风险由 `--self-test` 的 S6/S7 两条 NEG 正面盯住**（§3）。
其它 3 枚 APK 的旧日志在新旧判据下都是 `0`，改动对它们无影响（`grep -c` 逐条比对过）。

### 2.5 顺手量到的一条：`ATL_DIRECT_EGL=1` 在本机也能跑（不进夹具）

`ATL_DIRECT_EGL=1` 那档真走了 X11 子窗路径（`native_window.c:335-383`）：跑 gles3jni 时
`xwininfo -root -tree` 能看到 `0x40001e (has no name) 960x493+0+47` 的子窗（默认档只有一个 1×1 的输入子窗）。
原文落 `out/atl-t108-20261205/evidence/direct-egl-child-window.txt`，两档抓到的像素都是同一张四边形网格。
**不进夹具**：默认档已经 `ran_ok`，多开一档就多一个变量（P1 §6 的教训）。

## 3. 改动面（`git diff --stat`）与本脚本契约

```
$ git diff --stat -- scripts/
 scripts/atl-run.sh     | 8 +++++++-
 scripts/atl-sandbox.sh | 6 +++++-
 2 files changed, 12 insertions(+), 2 deletions(-)
$ git status --short -- scripts/
 M scripts/atl-run.sh
 M scripts/atl-sandbox.sh
?? scripts/atl-gles-surface.sh          # 386 行，新件
```

- `scripts/atl-run.sh` / `scripts/atl-sandbox.sh`：**只改 `attribute()` 的 gl 判据那一行 + 注释**。
  `:0` 隔离断言（`env -u WAYLAND_DISPLAY` ×2 + 内层 `REFUSE`）**一字未动**，gate 的 A5 与自检 S10 都盯这条。
- `scripts/atl-gles-surface.sh`（新）：`--help` / `--probe [surfaceless|x11|gbm|atl-indirect|all]` /
  `--run <apk>` / `--matrix` / `--self-test`。它**不碰显示变量**，一律 `vscreen exec <profile> -- <cmd>`；
  跑 APK 仍复用 `scripts/atl-run.sh`（`--direct`）或 `scripts/atl-sandbox.sh`（默认），归因不重算，只做编排 + 抓像素。
- `--self-test`：**PASS=12 FAIL=0**（离线，不建窗）。含 3 条 NEG：S6 `mSurfaceIsBad: true` 仍判 gl、
  S7 `eglSwapBuffers failed` 仍判 gl、S8 没抓到窗 ⇒ `ran_nowindow` 而不是 `ran_ok`；
  S9 正面盯「两份 `attribute()` 的 gl 判据一字不差」（分叉就是假账）；S11 盯像素统计自身（全黑窗必须 1 色）。
  自检不是「对我写的那份有效」：`cnt()/attribute()` 是用 `sed` 从 `scripts/atl-run.sh` **原函数**里抠出来 source 的（P1 复核同法）。
- 产物树里**只有一张 `.tsv`**（`matrix-20261205.tsv`）：逐枚的 `stages.tsv` 落成 `stages.txt`，
  原因是 `gates/c.sh` 用 `find … -name '*.tsv' | head -1` 取表，单 APK 的两行表若被取到就会让 gate 误判（本轮踩到过）。

## 4. 矩阵读数（`out/atl-t108-20261205/matrix-20261205.tsv`，bwrap 沙箱档 + 同时抓窗）

命令：`timeout -k 20 900 bash scripts/atl-gles-surface.sh --matrix -t 45`（每枚 `timeout -k 20 105` 包一层，串行）。

| apk | stage | attribution | window_hit | content | 采样色数（全图色数） | counters |
|---|---|---|---|---|---|---|
| `demo_app.apk` | **5-window** | **ran_ok** | 1 | yes | 140（444） | `java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0` |
| `gles3jni.apk` | **5-window** | **ran_ok** | 1 | yes | 16061（**99989**） | 同上，`lifecycle=3 signal=0` |
| `sample_sdl2_app.apk` | 5-window | ran_ok | 1 | yes | 40（139） | `lifecycle=4 signal=0`（该枚判据既有不稳，不当闸） |
| `ndk_sample_endless_tunnel.apk` | 5-window | ran_ok | 1 | yes | 58（171） | `lifecycle=3 signal=0` |

- **不回归**：`demo_app` 与 `ndk_sample_endless_tunnel` 仍 `ran_ok`；`gles3jni` 从 `3-native/gl` **前进**到 `5-window/ran_ok`。
- 与第十七轮矩阵的唯一差异 = `gles3jni` 那一行（`3-native/gl` → `5-window/ran_ok`）+ 新增 `content/pixels_colors` 两列；
  `demo_app`/`tunnel` 的 counters 与第十七轮逐字一致。
- **阴性对照（PLAN §4 要求的那条，已复跑）**：同一条 `atl-sandbox.sh --run … --no-opensles -t 40` 跑 tunnel ⇒
  `3-native / native_symbol`、`native=6 service=4 signal=1 lifecycle=0`、`atl_rc=134`，
  与第十七轮 `neg-noshim2` 逐字段一致（`out/atl-t108-20261205/neg-noshim/ndk_sample_endless_tunnel/stages.txt`）。
  ⇒ 本轮动的 gl 判据**没有**把「真缺符号」这类硬失败一起吞掉，判据仍有牙。
- 夹具直跑档也单独复核过一枚：`scripts/atl-run.sh -o /tmp/… -t 30 demo_app.apk` ⇒ `rc=0 / 5-window ran_ok / window_hit=1`。
- 产物体量：跑完 437 MB，其中每枚 ~85 MB 是 `home/.cache/art`（dex2oat 产物，**重跑即重建**）——已删，
  现 13 MB（raw 日志 + `window.ppm` + `stages.txt`/`verdict.txt` 全留）。删这一步写在 §6 第 2 条里。

## 5. 顺手（不阻塞）：真库 OpenSLES 经沙箱映射 + 「64 条 GL 行」归因

- **真库映射（不装系统）**：`~/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1`（真实现，NEEDED `libSDL2/libsndfile`，宿主全部可解析）
  用既有的 `ATL_OPENSLES_SHIM` 覆盖点送进沙箱（`--ro-bind` 单文件 + `--setenv LD_PRELOAD`），**零代码改动、零系统写**：
  `bash scripts/atl-gles-surface.sh --run …/ndk_sample_endless_tunnel.apk -t 45 --opensles-real`
  读数 = `stage=5-window attribution=ran_ok window_hit=1 content=yes(58 色) signal=0`，
  `bwrap-argv.txt` 第 45~49 行可核对挂的就是真库路径（不再是 t107 的 shim）。
  本次为了不往房间扬声器放声音，跑时加了 `SDL_AUDIODRIVER=dummy`（真库是 SDL2 后端）；**音频是否真的出声本轮未验**。
- **「64 条 GL 行」全归因到日志级**：那批读数出自 t107 的 `ANDROID_LOG_TAGS='*:v'` 那次
  （`out/atl-t107-20261205/evidence/tunnel-verbose/…/raw/atl.log`）。逐行看：
  命中全是 `bionic_linker` 的符号查找噪声（`SEARCH/NOT FOUND glGetError in libdl.so`、`looking up glGetError`、`opening libGLESv2.so`），
  `GLESv2` 只出现 8 次且都在 `opening/has not been prelinked` 这类装载行里 —— **没有一条是 GL 失败**。
  ⇒ 可归因剥离，方法就是**判据一律用默认日志级**（本轮矩阵即默认级：`gl=0`）。

## 6. 回滚（删即净）

```bash
# 1) 夹具判据回到旧版（两处）
git checkout -- scripts/atl-run.sh scripts/atl-sandbox.sh
# 2) 新脚本与产物（产物树整棵都是本轮新件，删了不影响任何存量）
rm -f scripts/atl-gles-surface.sh
rm -rf out/atl-t108-20261205
# 3) 只清可再生的 dex2oat 缓存、保留证据（本轮已执行，437 MB → 13 MB）
rm -rf out/atl-t108-20261205/*/home out/atl-t108-20261205/neg-noshim/*/home
```

无系统路径写入、无前缀写入（`~/.local/atl-wrap-20261205` 与 `~/.local/atl-opensles-20261205` 全程只读挂载，md5 未变）、无设备侧动作。

## 7. 纪律核对

- 零外发：无 `git send-email` / `push` / `gh` / `glab` / `curl -X POST`；本轮未 `git commit`。
- 零设备：未 `ssh`/`adb`/`scp`/`fastboot`。
- GUI：**全部** `vscreen exec lob-remake -- …`（含桩、抓窗、抓树），未碰 `:0`、未起 Xvfb；
  收尾 `ps -eo comm | grep -cx android-translation-layer` = 0（见下）。
- 不装系统包：桩用 gcc + 系统已有 `libEGL/libGLESv2/libgbm/libX11/libXcomposite` 头现编；
  中途需要的 `eglinfo`（做 vendor 交叉核对）是宿主已有件，未安装任何东西。
- 未碰 `INDEX.md` / `TASKS/**` / `INDEX`/`PROGRESS`/ledger/`versions/*`。

## 8. 后续一条

**把 `attribute()` 的 gl 判据抽成一处共享实现（`scripts/lib/atl-attribute.sh`）并让 `atl-run.sh`/`atl-sandbox.sh`
source 它** —— 本轮第二次踩到「两处抄写的判据分叉」（上一轮是 `VK_SUBOPTIMAL_KHR`，本轮是 `mHaveEglContext`），
自检 S9 只能事后抓分叉，抽成单文件后这类误判从结构上就没了。顺带把 `PrintConfigAttributes()`
（`src/libandroid/egl.c:24-82`，在 `bionic_eglCreateWindowSurface` 里无条件 `printf`）与 `native_window.c:289-293`
的 `XXXXX:` 调试打印清掉：它们只是把 stdout 缓冲塞满，`timeout` 收尸时整段丢失（本轮定因时不得不靠抓像素补证）。
后一条属**上游化候选**，按 `TASKS/README.md` §7 走，本轮未起草、未外发。

---

## 9. gate 读数（本 lane 自跑）

```
$ bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane c
== gate rc=0 ==
```
