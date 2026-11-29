# phoc-gesture-20261129 — U3/U4 设备窗用 phoc 0.46.0 补丁包

> 目标：给一次设备窗提供「能量化 U3（`jump_px`，phoc !828/#374 拖拽接受跳变）与
> U4（`step_px`，phoc #293 缩放步进）」的 phoc 0.46.0 件。目标树 = 设备在版
> **phoc 0.46.0**（Debian trixie，动态链接 `libwlroots-0.18.so`）。
> 本目录只含补丁与说明；交叉编脚本 = `scripts/build-phoc-cross.sh`。

## 补丁清单（按序应用）

| # | 文件 | 内容 | 来源 |
|---|---|---|---|
| 1 | `0001-layer-shell-effects-Log-drag-offsets-per-update.patch` | 每次 drag update 打一条 `g_debug`（off / pending_accept / pending_reject / state），供 jump_px/step_px 时序采集。零行为变化 | 本 lane 新写（2026-11-29） |
| 2 | `0002-layer-shell-effects-Compensate-for-offset-when-accepting-drag.patch` | **上游 !828 原样回移**（接受时从接受点起跟手，消除 ≥16 逻辑 px 的接受跳变） | upstream `!828`（guidog，head `3e432b38`，milestone 0.60.0，Closes work_items/374），diff 正文逐字未改 |

两条均对 pristine 0.46.0 过 `patch -p1 --dry-run --fuzz=0` = CLEAN（序列 1→2 亦然，2026-11-29 实测）。

## 主机侧交叉编（已验证）

```sh
cd /home/xuqianhui/y700-elden
# 基线树（0.46.0 原样，git worktree @ bee85fd，已验证 == tarball）
git -C build/phoc046-edge-swipe worktree add build/phoc-baseline-20261129 bee85fd
cd build/phoc-baseline-20261129
patch -p1 --fuzz=0 < ../../patches-userland/phoc-gesture-20261129/0001-*.patch
patch -p1 --fuzz=0 < ../../patches-userland/phoc-gesture-20261129/0002-*.patch
cd ../..
OUT=$PWD/out/phoc-cross-gesture-20261129 \
  bash scripts/build-phoc-cross.sh $PWD/build/phoc-baseline-20261129 build-cross-gesture
```

**2026-11-29 实测产物**：`out/phoc-cross-gesture-20261129/phoc`
- `file` = ELF 64-bit **aarch64**，动态链接；
- max GLIBC = **2.38** ≤ 2.41（判据过）；
- NEEDED 与 chroot 版（`out/phoc-046-edge-swipe-arm64-20261128/phoc`）**逐条一致**，sysroot 内 16/16 全有、缺失 0；
- 体积 **671304 B**（对照：chroot 版 678832 B、20261128 cross 版 672432 B —— 同量级）。

## 设备窗测量程序（U3/U4 数据采集，全部只读采集）

安装按 `patches/phoc-046-edge-swipe-20261128/BUILD.md` §3 的 divert+hold 流程（产物换成本包）。

1. **环境开日志**（只影响 phoc 进程自己的 g_debug 输出）：
   在 phoc 启动环境加 `G_MESSAGES_DEBUG=phoc-layer-shell-effects`（greetd 单元 environ 一行），
   重启会话。日志走 journald。
2. **U3（jump_px，装了 0002 后 before/after 各测一次）**：
   `tools/uinput-touch` 注入从底部 home bar 起手的匀速上划；抓 journald 里
   `phoc_draggable_layer_surface_drag_update` 行序列。
   - 判定式：`jump_px = |off 在「state 变 DRAGGING」那一行的值|`（未补偿 0.46：≥16；!828 补偿后：接受行 off≈补偿量、表面从接受点起走 ⇒ 首个 dragging 行 off≈0）。
   - 注意 off 单位 = **逻辑 px**；设备像素 = ×实际 scale（`wlr-randr` 现查，`scaling-factor=0` 时的真值就在这拿）。
3. **U4（step_px）**：同一日志序列里，相邻两行 `off` 的差分（事件侧，double）与
   `accept_drag ... margin %d` 的相邻差分（应用侧，已量化为整数逻辑 px）。
   - 判定式：`step_px(应用侧) ≡ 1 逻辑 px` 恒定 ⇒ 整数输出像素量化（by design 嫌疑）；
     随速度变化 ⇒ 事件合并/damage 问题（更值得上游）。
4. **人目视一句**（U3 门）：跳变可感/不可感 + 档位。

## 验收门（上机前必须全过）

1. `patch -p1 --dry-run --fuzz=0` 两补丁序列 CLEAN（本机已过，见上）；
2. `objdump -p` NEEDED 含 `libwlroots-0.18.so` 且与在版形态一致（已过）；
3. max GLIBC ≤ 2.41（已过：2.38）；
4. 安装走 divert + `apt-mark hold phoc`（见 `scripts/phoc-install.sh` / 上引 BUILD.md §3/§4），回滚路径同文 §3。
