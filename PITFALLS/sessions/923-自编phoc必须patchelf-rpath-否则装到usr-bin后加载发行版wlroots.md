# #923 自编 phoc 上机前必须 `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'`；漏掉会静默加载**发行版** libwlroots（`RUNPATH` 是构建树相对路径，装到 `/usr/bin` 后失效）

**现象（2026-12-13 r94 设备窗回看）**

- 用 chroot 构建的 phoc 件直接 `scp` + `phoc-install.sh --install` 上机，`systemctl restart greetd` 后
  `greeter exited without creating a session`，dmesg = `msm_dpu … [drm:recover_worker] *ERROR* … offending task: phoc`。
- 当时判为「三指手势补丁触发 DPU 恢复」并回滚 —— **这个归因未被证实**：同次上机的件还差一件环境对齐（见下）。

**根因（可机检）**

- 在役件 `acfd3d9e…`（839 656 B）`RUNPATH = $ORIGIN:/opt/elden-phoc-059`，`NEEDED libwlroots-0.20.so`
  ⇒ 运行时从 `/opt/elden-phoc-059/libwlroots-0.20.so`（1 737 056 B、本地全量构建、含 vulkan 符号）取 wlroots。
- chroot 构建产物（r93 上机件 `7f0bc336…`）`RUNPATH = $ORIGIN/../subprojects/wlroots-0.20.x`
  —— 这是**构建树**路径，装到 `/usr/bin/phoc` 后不存在 ⇒ ld.so 回落到
  `/usr/lib/aarch64-linux-gnu/libwlroots-0.20.so`（1 448 136 B、发行版 strip 件，`0dd5d741…`）。
- 两件 wlroots 的**导出符号**除 vulkan 组 7 行外完全一致（`nm -D` 843 行 diff 仅 7 行）⇒ 不是 ABI 破坏，
  但 DRM/modeset 路径（wlroots 层）确实换了实现 ⇒ **DPU recover 嫌疑无法排除**。

**判据 / 处置**

- 装机判据（`scripts/phoc-install.sh --check` 2026-12-13 r95 起自动打印）：
  `objdump -p /usr/bin/phoc | sed -n 's/^ *RUNPATH *//p'` 必须含 `/opt/elden-phoc-059`；
  不含 ⇒ 该件加载的是发行版 wlroots，**别拿它的崩溃去给补丁定罪**。
- 处置：主机侧 `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059' <件>` 再 scp（设备上没有 patchelf）。
- 附带：`/opt/elden-phoc-059` 那份 wlroots 是本地构建件，**不要**用 `apt` 升级/清理它；它不在 ld.so 默认路径。

**指针**：`patches-userland/phoc-touch-swipe-20261213/README.md` §6 · `reports/phoc-touch-swipe-20261213.md` §5 ·
`archive/20261219-reports-old/phoc-059-rebase-device-20261203.md`（`/opt/elden-phoc-059` 落点来源）· `PITFALLS #654`（divert+hold）
