# 主机侧构建报告 — Mesa 26.1.6 + A830v1 chip-id（T70 / lane mesa-a830）

日期：2026-11-29　结论：**PASS（产物达标；未上机，上机验证归父代理）**

## ① 三条数字结论

| 项 | 值 | 指回命令 |
|---|---|---|
| 产物 | `out/mesa-a830-26.1.6/libgallium-26.1.6.so` 24,374,208 B，sha256 `e9d629bb010df05bfcca11b166093b4fcf1dcdd32949158e3592fc66250efc4f`；另附 `libvulkan_freedreno.so` 16,508,920 B，sha256 `a723c69b…984d64b`；清单 `manifest.txt` | `sha256sum` / `ls -la` |
| glibc 最高需求 | `objdump -T libgallium-26.1.6.so \| grep -o GLIBC_[0-9.]* \| sort -uV \| tail -2` → **GLIBC_2.38**（≤2.41 硬门通过；turnip 件同为 2.38） | 见报告尾 |
| 表项命中 | `strings -a libgallium-26.1.6.so \| grep -c 830v1` = **1**（`Adreno (TM) 830v1`；chip id 是编译期整型数据，无 ASCII 形态，按任务书允许用表项字符串取证）；turnip 件同为 1 | strings |

`file` 均为 `ELF 64-bit LSB shared object, ARM aarch64`。`NEEDED` 8+1 条：libdrm.so.2 / libexpat.so.1 / libz.so.1 / libzstd.so.1 / libstdc++.so.6 / libm.so.6 / libgcc_s.so.1 / libc.so.6 / ld-linux-aarch64.so.1 —— 全部是 trixie 在机基础件（mesa 在机件同样依赖，无新增）。

## ② 源码与交叉编命令链

- 源码：`deb.debian.org` 拉 `mesa_26.1.6.orig.tar.xz` + `mesa_26.1.6-1~bpo13+1.debian.tar.xz`，解到 `build/mesa-a830-26.1.6/mesa-26.1.6/`，打 `~/elden-cache/.../a830-chip-id.patch`。
- sysroot：trixie **arm64** deb（libdrm 2.4.124 / libwayland 1.23.1 / zlib / zstd / expat / libudev 257 / libelf 0.192 / glibc 2.41-12+deb13u5）解到 `build/mesa-a830-26.1.6/sysroot/`。
- 交叉 C++：宿主无 aarch64 g++，从 Ubuntu pool 解包 `g++-15 / gcc-15 / libgcc-15-dev / libstdc++-15-dev aarch64-cross` 到 `gcccross2/`（未装任何宿主包、未动 apt 配置）。
- 关键配置（`aarch64-cross.txt` + `native.txt`）：
  ```
  meson setup build-patched mesa-26.1.6 --cross-file aarch64-cross.txt --native-file native.txt \
    -Dgallium-drivers=freedreno -Dvulkan-drivers=freedreno -Dplatforms=wayland -Dglx=disabled \
    -Degl=enabled -Dgles1=disabled -Dgles2=enabled -Dgbm=disabled -Dllvm=disabled \
    -Dbuildtype=release -Dvideo-codecs=jpegdec
  ninja -j6 src/gallium/targets/dri/libgallium-26.1.6.so src/freedreno/vulkan/libvulkan_freedreno.so
  ```
- 三个必踩坑（已修，cross file 在 `build/mesa-a830-26.1.6/` 可复跑）：
  1. `cpp_args` 必须放 `[built-in options]`（放 `[binaries]` 会被静默忽略 → clang++ 产 x86_64 对象）；
  2. 链接时 g++ 驱动 LIBRARY_PATH 会把宿主 glibc **2.43** 的 lib 排在 sysroot 前 → `atan2f@GLIBC_2.43`；修法 = 把 `gcccross2/usr/aarch64-linux-gnu/lib` 改为指向 trixie sysroot；
  3. ld 校验 `/lib/aarch64-linux-gnu/*` 绝对路径不走 sysroot 符号链接 → sysroot 下建真实 `lib/aarch64-linux-gnu/` 放 libc/libm/ld 等。
- glibc 门槛成立的前提就是 sysroot glibc 2.41：宿主交叉包是 2.43，直接用宿主链接必死（上次 pixman 之坑复现并绕过）。

## ③ 阴性对照

同一构建目录、同一源码，`patch -R` 后重链 libgallium：`strings | grep -c 830v1` = **0**（且 44050001 = 0），`patch -p1` 重打后重链 = **1**。检查器能区分，非恒绿。（对照件 `/tmp/libgallium-clean.so` 因宿主 libm 链接残留在 build 前段，其 GLIBC_2.43 不影响本对照结论。）

## ④ 回滚与逃生门

见 `out/mesa-a830-26.1.6/ROLLBACK.md`：`dpkg-divert --divert <so>.orig` + `apt-mark hold mesa libgl1-mesa-dri mesa-vulkan-drivers`（PITFALLS #654 口径），换装前备份现役 3 个 .so 及 sha；逃生门 = `/etc/elden-soft-render` 触发 `LIBGL_ALWAYS_SOFTWARE=1`（llvmpipe/softpipe 或 pixman weston 路径），坏 Mesa 时 5000/5001 两内核均可软渲染起桌面，另留 ssh/VT 回滚通道。

## ⑤ 没做成的事

- **未产出可 `dpkg -i` 的 deb**：交付物为库件级（libgallium-26.1.6.so 替换 + turnip 备件）。理由：deb 打包需在设备侧行为（divert/megadriver 布局）配合，父代理装库件即可覆盖交付目标 1。
- **未上机**：按分工由父代理在设备窗验证（greetd/phoc EGL 是否恢复）。
- 未验证 `libEGL_mesa.so`/`libGLESv2_mesa.so` 未重编：本方案假设两者与 libgallium 的 ABI 在同一 26.1.6 版本内自洽（同一上游 tarball），若上机仍报符号问题需补编这两个目标（命令同上，ninja 目标换 `src/egl/libEGL_mesa.so.0.0.0` 等）。
- `video-codecs` 仅开 jpegdec（freedreno 支持集），与 Debian 包 `all` 不同——不影响 libgallium 的 GL/EGL 路径。

构建槽位 `y700-elden:mesa-a830 -j6` 已 `drop`。
