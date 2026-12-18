# Denial Vulkan 段错误根治：Turnip lazy-memory + VK_EXT_device_memory_report 空指针（2026-12-18）

> 设备：TB322FC / elden，SSH `root@192.168.7.1`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），
> 根 = Denial Mobile（Debian 13 trixie，`denial 0.7.4-1`，Mesa `26.1.6-1~bpo13+1`）。
> 前序：`reports/denial-vulkan-20261218.md`（core/backtrace 定位到 `tu_AllocateMemory` / `tu_device.cc:3570`）、
> `out/denial-vulkan-20261218/`（core、bt、试探日志）。

## 0. 结论（数字）

| 项 | 读数 |
|---|---|
| 根因 | Turnip `tu_memory_emit_report()` 在启用 `VK_EXT_device_memory_report` 且分配 `VK_MEMORY_PROPERTY_LAZILY_ALLOCATED_BIT` 内存时解引用 `mem->bo->unique_id`，而 lazy memory 在此时 `mem->bo == NULL` ⇒ `ldr x3,[x1,#8]`（x1=0）SIGSEGV |
| 触发条件 | Denial 的 `deniald` 启用 `VK_EXT_device_memory_report`（二进制 strings 命中） + Impeller 请求 lazily-allocated 内存类型（`has_lazy_bos`：本机 Adreno 830 暴露该 memory type） |
| 上游修复 | Mesa main 已有同源修复 `78f9b71dd7c15a5c2245ce897e4641c0a63357ff`（MR !42828，2026-10-02，标题 `anv, panvk, pvr, radv, tu, v3dv, vn: use new device memory report function`），26.1.6 未含 |
| 本机实现 | 同逻辑 backport 到 Mesa 26.1.6 `src/freedreno/vulkan/tu_device.cc`（`mem->lazy` 时用 `(uintptr_t)mem` 作 `mem_obj_id`、`mem->vk.size` 作 size；非 lazy 保持 `mem->bo->unique_id/size`），补丁 `patches/userland/mesa-turnip-lazy-memory-report-20261218/0001-tu-fix-null-deref-for-lazy-memory-in-device-memory-report.patch` |
| 产物 | `out/denial-vulkan-fix-20261218/libvulkan_freedreno.lazyfix.so` 16,508,656 B sha256 `a468fe1261182ea619c222d38e29cf33aea76904540df3bcbd1e3f2a7658c771`；原包件备份 `libvulkan_freedreno.deb-orig.so` sha `ee284e44…0b7f01` |
| 上机验证 | 设备 `/usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so` = 新件（sha 同上）；`/etc/denial/session.conf` **已去掉 `DENIAL_NO_VULKAN=1`**；`systemctl restart greetd` 后 `greetd` active/NRestarts=0、`deniald` 常驻、日志 `Using the Impeller rendering backend (Vulkan).`、`vulkan_frames=100 gles_frames=0`（100 帧全 Vulkan 渲染）、`denialctl status` `Outputs 1/1 active`、`grim` 3,499,177 B（`out/denial-vulkan-fix-20261218/vulkan-ok.png`，sha `f832d02f…5e7ef4`）、`systemctl --failed` 空、`dmesg` 无 GPU fault |
| 稳定性 | 去除 `NO_VULKAN` 后连续运行 >20 s，NRestarts=0（修复前 35 s 内 5 次 SIGSEGV，累计 7/7） |
| 回滚 | `device-ctl put out/denial-vulkan-fix-20261218/libvulkan_freedreno.deb-orig.so /usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so --mode 644 --owner root:root` + `/etc/denial/session.conf` 写回 `export DENIAL_NO_VULKAN=1` + `systemctl restart greetd`；原 conf 备份 `/root/vulkan-fix-20261218/session.conf.bak-*` |

## 1. 定位链（命令 + 结果）

1. **core/backtrace**（前序 lane）：崩溃线程 `flutter-raster`，`#0 libvulkan_freedreno.so + 0x144148`，指令 `ldr x3,[x1,#8]`、`x1=NULL`、`si_addr=0x8`。
2. **符号还原**：`debuginfod.debian.net` 按 BuildID `86ff90590adf8a8dc7ffc1f069731b36440f95b0` 取 debuginfo；`aarch64-linux-gnu-addr2line -f -i 0x144148` → `tu_AllocateMemory` / `tu_device.cc:3570`（内联 `tu_memory_emit_report()`）。
3. **源码核对**：Mesa 26.1.6 `src/freedreno/vulkan/tu_device.cc:3570` = `vk_emit_device_memory_report(..., mem->bo->unique_id, mem->bo->size, ...)`；lazy memory 路径（`_tu_init_memory()` 仅设 `mem->lazy=true` + `lazy_vma`，不建 `mem->bo`）在 `tu_AllocateMemory()` 末尾成功路径调用 `tu_memory_emit_report(device, mem, ...)` ⇒ `mem->bo == NULL`。
4. **触发确认**：`deniald` 二进制 strings 含 `VK_EXT_device_memory_report`（启用该扩展才使 `device->vk.memory_reports` 非空、进入该函数）；`libvulkan_freedreno.so` 的 `tu_GetMemoryFdPropertiesKHR()` 把 lazy memory type 排除在外部内存外，Impeller 仍可分配 `VK_MEMORY_PROPERTY_LAZILY_ALLOCATED_BIT` 类型 ⇒ 命中。
5. **上游核对**：Mesa main `tu_device.cc` 已改为 `mem->lazy ? (uintptr_t)mem : mem->bo->unique_id` + `mem->lazy ? mem->vk.size : mem->bo->size`（commit `78f9b71d`，MR !42828）；26.1.6（2026-07-30 tar 时间戳）早于该修复。
6. **自编**：按 `reports/mesa-a830-chipid-build-20261129.md` 的交叉链（trixie sysroot `~/elden-cache/sysroot/trixie/root` + aarch64 g++ 15；`meson setup ... -Dgallium-drivers=freedreno -Dvulkan-drivers=freedreno -Dplatforms=wayland -Dglx=disabled -Degl=enabled -Dgles1=disabled -Dgles2=enabled -Dgbm=disabled -Dllvm=disabled -Dbuildtype=release -Dvideo-codecs=jpegdec`；`ninja -j6 src/freedreno/vulkan/libvulkan_freedreno.so`）。产物 `GLIBC` 最高需求 **2.38**（设备 2.41 OK），`chipid bytes` 含 A830 `0xffff44050000` = 1（与设备原包 26.1.6 一致）。
7. **上机**：备份原 `.so` → `device-ctl put` 覆盖 → `session.conf` 去 `DENIAL_NO_VULKAN=1` → `systemctl restart greetd` → 12 s 后 `deniald` 存活、NRestarts=0、`vulkan_frames=100 gles_frames=0`、`Outputs 1/1 active`、`grim` 3.5 MB。

## 2. 上游后续（已发 `denialwm/denial#392`）

- **已回帖**：2026-12-18T15:55Z 在 `denialwm/denial#392` 发 root cause + Mesa main `78f9b71d`（MR !42828，带 URL）+ 本机 26.1.6 backport 实测（100 Vulkan 帧 / 0 GLES / 0 SIGSEGV / grim 3.5 MB）；链接 `https://github.com/denialwm/denial/issues/392#issuecomment-7845672539`，收据/草稿 sha 见 `patches/userland/mesa-turnip-lazy-memory-report-20261218/SENT.md`；发前 `upstream-gate check` rc=0（PASS=16/WARN=3/FAIL=0）。
- Mesa：main 已含同源修复（`78f9b71d`）；26.1.6 早于它。
- 如需给 Mesa stable 提 backport：目标 = `mesa-26.1` 分支，补丁 = 本报告 §0 的 16 行等价改动或直接 cherry-pick `78f9b71d`（后者改动面更大，含 vk_device 公共接口）；**发帖/开 MR 前必须 `upstream-gate check` 出 receipt**（全局规则 42），本轮只备料。
- Denial：`deniald` 启用 `VK_EXT_device_memory_report` 本身合法，不必改；若想绕过旧 Mesa 可在 `DENIAL_NO_VULKAN` 之外加文档/检测，但以 Mesa 修复为准。

## 3. 产物与回退

- 报告：本文件；前序取证：`reports/denial-vulkan-20261218.md`
- 补丁：`patches/userland/mesa-turnip-lazy-memory-report-20261218/0001-tu-fix-null-deref-for-lazy-memory-in-device-memory-report.patch`
- 产物：`out/denial-vulkan-fix-20261218/{libvulkan_freedreno.lazyfix.so,libvulkan_freedreno.deb-orig.so,libvulkan_freedreno.so,libvulkan_freedreno.debug,vulkan-ok.png,session.conf.no-vulkan-off}`
- 源码构建树：`build/mesa-vulkan-lazyfix-26.1.6/`（含 cross/native file 与 build log）
- 回退：见 §0 表格末行；另 `apt-mark hold libgl1-mesa-dri libegl-mesa0 libglx-mesa0 libgbm1 mesa-libgallium mesa-vulkan-drivers` 已设，防 apt 把 26.1.6 降回 25.0.7。
