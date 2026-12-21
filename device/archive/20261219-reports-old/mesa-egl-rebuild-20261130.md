# Mesa 26.1.6 aarch64 重编（EGL 平台配全修复）— 2026-11-30

## 结论（PASS，未安装）
在 `_b-eglfix` 新目录重编 aarch64 Mesa 26.1.6（a830 `0x44050001` 补丁已含），补齐 wayland/surfaceless/drm 平台 + gbm。
设备 `/tmp/mesa-cand` 探针：**wayland eglGetPlatformDisplay 非 NULL + eglInitialize=1，stderr 干净（无 unsupported GPU id）**；**surfaceless（EGL_PLATFORM=surfaceless + eglGetDisplay(NULL)）init=1**。回归根因确认 = 现役件 `platforms=['wayland']/gbm=disabled` 且其 libEGL_mesa 与候选 libgallium 组合下 glvnd 取 display 失败。**未写入 `/usr/lib`，未动现役 libgallium。**

## 产物
| 文件 | sha256 | 大小 |
|---|---|---|
| `~/elden-cache/build/mesa-a830-26.1.6/_b-eglfix/src/gallium/targets/dri/libgallium-26.1.6-1~bpo13+1.so`（拷至 `/tmp/mesa-cand/`，同名） | `8c22510e3089da30e832e3bee5d6eb46e65a1f8641672ab21bd2cc39395ac5f4` | 24,374,416 B |
| `~/elden-cache/build/mesa-a830-26.1.6/_b-eglfix/src/egl/libEGL_mesa.so.0.0.0`（拷至设备 `/tmp/mesa-cand/libEGL_mesa.so.0`） | `d662155f80e4c039f9087aff3e7e85ed827ce8520c2d2085c55bd34d59ca0464` | 464,448 B |

对比现役件 sha `f01a463e…`（build-patched，platforms=['wayland']/gbm=disabled/glx=disabled）：新件 gbm=enabled，且新 libEGL_mesa 必须配套（旧 libEGL_mesa + 新 libgallium 组合探针仍 NULL，见踩坑）。

## meson 选项（实际生效）
```
meson setup _b-eglfix mesa-26.1.6-eglfix \
  --cross-file aarch64-cross.txt --native-file native.txt \
  -Dgallium-drivers=freedreno -Dvulkan-drivers=freedreno \
  -Dplatforms=wayland -Dgbm=enabled -Degl=enabled -Dglx=disabled \
  -Dgles1=disabled -Dgles2=enabled -Dllvm=disabled \
  -Dbuildtype=release -Dvideo-codecs=jpegdec \
  -Dlibarchive:openssl=disabled -Dlibarchive:lz4=disabled \
  -Dlibarchive:bz2lib=disabled -Dlibarchive:lzma=disabled -Dlibarchive:xml2=disabled
```
EGL 编译宏确认：`-DHAVE_WAYLAND_PLATFORM -DHAVE_SURFACELESS_PLATFORM -DHAVE_DRM_PLATFORM -DHAVE_LIBGBM -DUSE_LIBGLVND=1`。

### 退化项
1. `-Dglx=dri` → sysroot 缺 `xcb-glx` pc，退 `-Dglx=disabled`（任务允许的回退 1）。
2. `-Dplatforms=x11,wayland` → sysroot 缺 `xshmfence`，退 `-Dplatforms=wayland`（任务允许的回退 2；gbm 保持 enabled）。
3. libarchive 子项目 openssl/lz4/bz2/lzma/xml2 全 disabled（sysroot 缺对应头/库；mesa 主依赖仅用 zlib/zstd，均 enabled）。
4. sysroot 增补了 arch 无关头文件 `/usr/include/glvnd/*.h`（libglvnd-dev，拷自 x86 宿主，头文件无架构差异）——仅头文件，未引入任何 x86 二进制。

## 补丁
`~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch` 对 `mesa-26.1.6` 拷贝（`mesa-26.1.6-eglfix`）dry-run 报 "Reversed (or previously applied)"——**源树已含补丁**（`freedreno_devices.py:1385-1386` 有 `0xffff44050001` / KGSL `0x44050001`），无需重打。

## 设备探针原始输出（用户 xuqianhui1001，LD_LIBRARY_PATH=/tmp/mesa-cand）
环境：`XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0`（需先 `ssh root@192.168.7.1`）。

wayland 探针（eglGetPlatformDisplay(0x31D8, wl_display_connect(None))）：
```
===WAYLAND===
wl_display: 619059328
display_ptr: 0x24f29fe0
eglInitialize: 1 1 5
---stderr---
（空，无 unsupported GPU id）
```
surfaceless 探针（EGL_PLATFORM=surfaceless + eglGetDisplay(EGL_DEFAULT_DISPLAY)）：
```
display_ptr: 0xcbd9f30
eglInitialize: 1 1 5
```
对照（父代理实测）：现役件 wayland display=NULL；stock 件 display 非 NULL 但 stderr 报 `unsupported GPU id 0xe844050001`。候选件两者皆过 ⇒ 平台补全 + 补丁生效。

## 踩坑（复用结论）
- **libEGL_mesa 必须与新 libgallium 配套**：只放候选 libgallium（LD_LIBRARY_PATH）+ 系统（旧）libEGL_mesa ⇒ eglGetPlatformDisplay 仍 NULL；把候选 `libEGL_mesa.so.0.0.0 → libEGL_mesa.so.0` 一并放入 /tmp/mesa-cand 后即通过。
- 通过 glvnd `eglGetPlatformDisplay(0x31DC, NULL)` 直测 surfaceless 会返回 NULL（glvnd 对 EGL_DEFAULT_DISPLAY 的 vendor 选择限制）；用 `EGL_PLATFORM=surfaceless` + `eglGetDisplay(NULL)` 路径则 init=1。eglinfo 显示支持 `EGL_MESA_platform_surfaceless`。
- probe 需 XDG_RUNTIME_DIR/WAYLAND_DISPLAY，否则 `wl_display_connect` 返回 0。

## 安装步骤建议（未执行）
1. 备份现役件：`cp -a /usr/lib/aarch64-linux-gnu/libgallium-26.1.6-1~bpo13+1.so /usr/lib/aarch64-linux-gnu/libgallium-26.1.6-1~bpo13+1.so.bak-eglfix-$(date +%m%d)`（已有 `.dpkg-dist` 为 stock 对照）。
2. 同步备份 `libEGL_mesa.so.0.0.0`。
3. 从 `/tmp/mesa-cand/`（root 属主、`chmod 755`）拷入上述两个文件到 `/usr/lib/aarch64-linux-gnu/`，保持文件名/soname 不变。
4. 立即验证：`eglinfo | head`；打开 PiliPlus/Bettbox 确认 libepoxy 不再报 `No provider of eglGetPlatformDisplayEXT`。
5. **回滚点**：把 `.bak-eglfix-*` 两个文件拷回即可（现役件 sha `f01a463e…` 保留完整，未改动设备任何现役文件）。

## 复现命令
```
cd ~/elden-cache/build/mesa-a830-26.1.6 && ninja -C _b-eglfix -j12   # 已配置好，增量即可
scp _b-eglfix/src/gallium/targets/dri/libgallium-26.1.6-1~bpo13+1.so _b-eglfix/src/egl/libEGL_mesa.so.0.0.0 \
    root@192.168.7.1:/tmp/mesa-cand/    # 后者重命名为 libEGL_mesa.so.0
ssh root@192.168.7.1 'su xuqianhui1001 -c "export XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 LD_LIBRARY_PATH=/tmp/mesa-cand; python3 /tmp/mesa-cand/probe.py"'
```

## 槽位
`build-slot 085127-3563163-y700-elden_mesa-eglfix -j12`、`mem-slot 085127-3563162-y700-elden_mesa-eglfix 5.9G`，收工已双双 drop。

---

## 父代理复核 + 实装（2026-11-30，独立重跑）

### 1. 独立复跑 lane 的探针（不信自报）

- 候选件 sha 现查一致：`libgallium 8c22510e…`（24 374 416 B）、`libEGL_mesa.so.0 d662155f…`（464 448 B）。
- `LD_LIBRARY_PATH=/tmp/mesa-cand` + 用户身份 + `XDG_RUNTIME_DIR/WAYLAND_DISPLAY`：
  `eglGetPlatformDisplay(0x31D8, wl_display)` = 非 NULL、`eglInitialize = 1 (1.5)` ⇒ 与 lane 回执一致。
- **阴性对照**（父代理补做）：只换 libgallium 不换 libEGL_mesa ⇒ 仍 NULL（证实「双件必须成对」）。

### 2. 实装步骤（可回退）

```sh
D=/usr/lib/aarch64-linux-gnu; E=$D/libEGL_mesa.so.0.0.0; L=$D/libgallium-26.1.6-1~bpo13+1.so
# 备份：/root/mesa-backup-20261130/{libgallium-custom-20261129.so,libgallium-stock.so,libEGL_mesa-stock.so}
dpkg-divert --package elden-mesa-eglfix --divert $D/elden-mesa-stock.so.0.0.0 --no-rename $E
cp -a /tmp/mesa-cand/libEGL_mesa.so.0 $E.new && mv -f $E.new $E
cp -a /tmp/mesa-cand/libgallium-26.1.6-1~bpo13+1.so $L.new && mv -f $L.new $L
ln -sfn libEGL_mesa.so.0.0.0 $D/libEGL_mesa.so.0     # ← 必须放在 ldconfig 之后之前都复验
apt-mark hold libegl-mesa0; ldconfig
```

> ⚠ divert 目标**不能**叫 `libEGL_mesa.so.0.0.0.dpkg-dist`：`dpkg-divert --rename` 会把 soname 软链改指它，`ldconfig` 又会再改一次 ⇒
> 新件永不被 `dlopen`，探针仍报 NULL（本次真踩到，见 `PITFALLS #786`）。现役 divert 目标 = `elden-mesa-stock.so.0.0.0`。

### 3. 实装后验证（设备，父代理亲手）

| 判据 | 读数 |
|---|---|
| `python3 /tmp/probe.py`（无 `LD_LIBRARY_PATH`） | `disp=387940848 init=1 1.5` |
| `piliplus`（用户身份，Wayland） | 常驻 12 s 未退出（`timeout` rc=124），stderr 只剩 `Gdk-Message: Unable to load from the cursor theme` / `SNI: no StatusNotifierWatcher`（非致命） |
| `Bettbox` | 常驻；`grim` 截图 `219 361 B`，画面可见「流量统计 / 内存信息 / 启动开关 → 请先添加配置」 |
| `grim` 全屏截图 | `66 342 B`（PiliPlus 首页导航栏「首页/动态/我的」可见）⇒ 两窗都在屏上 |

### 4. 未做 / 风险

- `platforms=x11` 与 `glx=dri` **这次没配成**（sysroot 缺 `xshmfence` / `xcb-glx`）⇒ X11 客户端的 GLX 仍不可用；等 T72（xwayland 路径）一起解决时再补 sysroot 依赖重编。
- `apt-mark hold libegl-mesa0` 已加：以后 apt 升级 mesa 会**跳过**该包，需在升级轮显式复查（“自编件被 apt 静默冲刷”的预防，PITFALLS #654）。
- 回退一条命令：`cp -a /root/mesa-backup-20261130/libgallium-custom-20261129.so $L; cp -a $D/elden-mesa-stock.so.0.0.0 $E; ln -sfn libEGL_mesa.so.0.0.0 $D/libEGL_mesa.so.0; ldconfig`（回到 11-29 状态，但那版 EGL 平台是坏的）。
- 会话尚未重启：`phoc` 仍用旧件映射（运行中不影响），**Xwayland 修复要等下次会话重启才生效**（T72）。
