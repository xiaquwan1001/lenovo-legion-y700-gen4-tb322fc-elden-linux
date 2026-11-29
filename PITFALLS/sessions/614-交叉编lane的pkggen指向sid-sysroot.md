# #782 交叉编 lane 的 `_pkggen` 指向 sid sysroot ⇒ 产物 RPATH/符号要求 sid，NEEDED 计数门抓不到

- **日期**：2026-11-29（T28 P2 phoc 输入法弹窗件上机，父代理实测）
- **现象**：phoc 补丁件在设备上 `symbol lookup error: /usr/bin/phoc: undefined symbol: wl_resource_post_error_vargs`，
  greetd 会话 20 s 内起不来；同一件在 lane 的自检里「NEEDED 39 项缺失 0、GLIBC ≤2.38」全过。
- **根因**：`build/sync-phoc-20261129/_tools/pkg-config-host.sh` 的 `PKG_CONFIG_LIBDIR` 里
  `_pkggen/`（258 个 `.pc`，**全部** `prefix=…/out/sysroot-sid-arm64/usr`）排在 sysroot 之前：
  wayland-server 1.26.0（`wl_resource_post_error_vargs` / `wl_resource_get_interface` 是 1.26 API）、
  libdrm 2.4.134 等一律取 sid；设备只有 **wayland 1.23.1-3**。同时 `_opt/xlibs` 的 `-L` 让链接期能找到
  1.26 的 `.so`，于是链接成功、**上机才炸**。产物还带 `RUNPATH`/绝对路径到 sid sysroot（`libglib` 也从那儿加载）。
- **判据（上机前就能抓）**：用**设备同版 sysroot** 跑一次
  `qemu-aarch64 -L out/sysroot-trixie-arm64 <binary> --version`
  （本轮实测：坏件立刻报 `symbol lookup error` + 显示它去加载 `out/sysroot-sid-arm64/...` 的库；好件无输出）。
- **修**：为 trixie 目标重新生成 `_pkggen`（或把 trixie 的 `usr/lib/aarch64-linux-gnu/pkgconfig` 排在 `_pkggen` 之前），
  `c_link_args` 不许出现 `sysroot-sid-arm64`；把上面的 qemu 预检写进所有「自编件上机」流程。
- **附带**：`readelf -d` 的 NEEDED **条数**没有判别力 —— 要看**符号**。

- **★2026-11-29 晚更正（子代理硬事实反驳，父代理采纳）**：本条的**真实边界不是「禁链 sid 库」**，而是
  「**依赖非 trixie 库的件不许单文件装进 `/usr/bin`、`/usr/lib`**」。事实链：wlroots 0.20 的 `meson.build`
  硬性要求 `wayland-server >= 1.24`，且真用 1.24 新符号（`types/wlr_fixes.c` 的 `wl_fixes_interface`、
  `types/wlr_compositor.c` 的 `wl_resource_post_error_vargs`）⇒ trixie 的 1.23.1 **数学上**编不过，
  所以「pkg-config 全解析到 trixie」对 phoc 0.59 这条链不成立。
  **在役 phoc 从 T66 起就是私有 bundle 形态**：`/usr/bin/phoc` 是 wrapper（`exec env LD_LIBRARY_PATH=/usr/local/lib/phoc059 …`），
  真身与 sid 的 `libwayland-server.so.0`(1.26)/`libdrm.so.2` 等 2.6 MB 私有库都在 `/usr/local/lib/phoc059/`，桌面+cell 全绿。
  所以正确做法 = **新 bundle 独立目录 + wrapper + 备份在役件**（`/usr/local/lib/phoc-ime-*/`），
  上一版失败只因为把新件单文件装到 `/usr/bin/phoc` 而没带私有库。
- **判据修正**：上机前预检要**模拟设备 bundle**——
  `qemu-aarch64 -L out/sysroot-trixie-arm64 -E LD_LIBRARY_PATH=<bundle 库目录> <bin> --version` 无 `symbol lookup error`，
  且 `LD_DEBUG=libs` 显示命中 bundle 内库（出现宿主 `sysroot-sid` 路径即判红）。
