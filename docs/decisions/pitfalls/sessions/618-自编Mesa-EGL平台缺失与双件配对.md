## #786 自编 Mesa 只换 libgallium 不够：EGL 平台被砍 + `libEGL_mesa` 必须成对 + `ldconfig` 会把 soname 软链改指 `.dpkg-dist`

**日期**：2026-11-30（父代理实测；起因 = 用户报「PiliPlus / Bettbox 在 Linux 上打不开」）

### 现象

- `PiliPlus`（Flutter/GTK3）、`Bettbox`（GTK3）**一启动就 abort**（rc=134），stderr 只有一行：
  `No provider of eglGetPlatformDisplayEXT found.  Requires one of: EGL_EXT_platform_base`（libepoxy 的兜底报错）。
- `eglinfo -B` = `eglInitialize failed`；`eglGetPlatformDisplay(EGL_PLATFORM_WAYLAND=0x31D8, wl_display)` = **NULL**。
- 桌面本身**正常**（phoc/phosh 起得来、`grim` 能截图）⇒ 极易误判「应用坏了」。

### 根因（两层，都要一起修）

- **① T70 自编件的 meson 配置砍掉了 EGL 平台**：`~/elden-cache/build/mesa-a830-26.1.6/build-patched/meson-info` 现查 =
   `platforms=['wayland']` **＋ `gbm=disabled` ＋ `glx=disabled`**，只留 freedreno。
   结果：`libgallium` 里没有可用的 wayland/drm EGL 平台 ⇒ **任何走 EGL 的客户端都拿不到 display**；
   而 phoc 走的是 surfaceless 路径，所以桌面照样绿（假绿）。
- **② `libEGL_mesa.so.0.0.0` 是 EGL 的 vendor 实现，必须与 `libgallium` 成对替换**：
   只换 libgallium、留 stock libEGL_mesa（或反过来）⇒ 探针仍 NULL（lane 实测 4 组配对）。

### 判据（可复跑，别只看「窗口有没有出来」）

```sh
# 1) 配置面
python3 -c "import json;o=json.load(open('<build>/meson-info/intro-buildoptions.json'));print([(x['name'],x['value']) for x in o if x['name'] in ('platforms','gbm','glx','gallium-drivers')])"
# 2) 运行面（设备上、用户身份、需 XDG_RUNTIME_DIR + WAYLAND_DISPLAY）
python3 /tmp/probe.py   # eglGetPlatformDisplay(0x31D8, wl_display_connect(None), None) + eglInitialize
#    期望：disp 非 NULL、init=1、stderr 无 "unsupported GPU id"
# 3) 阴性对照（证探针有判别力）：临时把 stock libgallium+libEGL_mesa 换上去
#    期望：init=1 但报 unsupported GPU id 0xe844050001（stock 不认 830v1）⇒ 探针确实在看真东西
```

### 安装坑（这次真踩到，浪费了两轮）

- `dpkg-divert --rename` 会把 **soname 软链**一起改指：`libEGL_mesa.so.0 -> libEGL_mesa.so.0.0.0.dpkg-dist`
  ⇒ 新件躺在 `.so.0.0.0` 却永远不被 `dlopen`，探针**继续报 NULL**，看起来像「换了也没用」。
- 随后 `ldconfig` **又会把这条软链重新指回 `.dpkg-dist`**（按版本号排序挑「最新」）。
  **正解**：divert 目标**不要用 `lib*` 前缀**（用 `elden-mesa-stock.so.0.0.0`），再 `ln -sfn libEGL_mesa.so.0.0.0 libEGL_mesa.so.0`，最后 `ldconfig` 后**复验软链**。
- 覆盖活文件要走「同目录写临时名 + `mv`」原子替换，直接 `install`/`cp` 原地截断会让已映射的进程（phoc）踩空。

### 现役处置（2026-11-30）

- 新件：`libgallium` sha `8c22510e…`（24 374 416 B，`platforms=x11,wayland` 请求但 x11 因 sysroot 缺 `xshmfence` 退化为 wayland；`glx=dri` 因缺 `xcb-glx` 退化 disabled）、
  `libEGL_mesa.so.0.0.0` sha `d662155f…`（464 448 B）——**两件成对**，`apt-mark hold libegl-mesa0`。
- 回退件：`/root/mesa-backup-20261130/{libgallium-custom-20261129.so,libgallium-stock.so,libEGL_mesa-stock.so}`；
  divert 目标 = `/usr/lib/aarch64-linux-gnu/elden-mesa-stock.so.0.0.0`。
- 验证：`piliplus` 起窗 + `grim` 截图（Bettbox 画面「流量统计/内存信息/启动开关」在屏）+ PiliPlus 首页导航栏可见。

### 教训

- **自编图形栈只验 GPU（Vulkan/gen80000/grim）不够**：桌面用 surfaceless，应用用 wayland/drm 平台，必须**分别验 EGL 平台可用性**。
- 自编件替发行版文件 = PITFALLS **#654**（`dpkg-divert` + `apt-mark hold`）+ 本条（**softlink/ldconfig** 这一层）。
- 与 **#781**（VERSION/soname）同族：都是「文件换对了但加载路径/名字不对 ⇒ 假绿或假红」。

**指针**：`archive/20261219-reports-old/mesa-egl-rebuild-20261130.md`（lane 构建 + 探针原文）、`TASKS/next/T70.md`（5001 线）、本仓 `PITFALLS #654/#781`。
