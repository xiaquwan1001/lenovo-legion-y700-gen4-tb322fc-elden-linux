# phoc 0.59 带补丁重编（补丁 lane，2026-11-29）

> 输入：`archive/20261219-reports-old/phoc-059-device-bundle-20261129.md`（bundle 结构/依赖/syncobj 不可 apply）、`archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md`、`archive/20261219-reports-old/phoc-u3u4-device-window-20261129.md`（在役件 500e32cd…）。
> 树 = `build/sync-phoc-20261129`（v0.59.0，HEAD `caebbe4`；补丁已 commit 到本地分支 HEAD `50968fa`）。**本轮不上机**。

## 1. 结论（4 句）

1. **5/5 在役补丁按序 `git apply` 全部一次干净落地，零冲突零裁决**：① edge-swipe（upstream 面变体）② gesture 0001（插桩）③ gesture 0002（!828 回移）④ honor-any-mode ⑤ osk-versiongate。**syncobj 按 C 类跳过未投**（已知纯空白冲突 hunk3@~96，`src/desktop.c` 结构体对齐空格 5→8；wlroots 0.20.2 静态嵌后该 advertise 面价值待重估，不在本轮重做）。
2. **重编成功**：`build-slot take y700-elden:phoc059-patched --jobs 4` → `ninja -C _b-cross` → `aarch64-linux-gnu-strip` → `build-slot drop`。产物 1,775,896 B（pristine 未 strip 2,176,032 B）。
3. **产物已入 bundle**：`out/phoc059-bundle/phoc`（sha `61507bfa…`）替换 pristine；旧件留为 `phoc.pristine-059`（sha `35155a11…` 与 lane K 报告一致）；`MANIFEST.sha256` 已重生成（9 件全 OK）。
4. **验证全绿**：file = aarch64 PIE stripped；`readelf -d` NEEDED 39 项与 pristine **逐项 diff = 空**（补丁不引新库，符合预期）；`LD_LIBRARY_PATH=lib ldd phoc` 无 not found；`strings` 命中 `pending_accept`（U3 插桩）与 `../src/gesture-edge-swipe.c`（edge-swipe 源路径）、版本 `0.59.0`。

## 2. 补丁落地表

| 序 | 补丁 | apply 结果 | 冲突裁决 |
|---|---|---|---|
| 1 | `patches/phoc-edge-swipe-20261128/0001-cursor-Add-an-edge-swipe-back-gesture.patch` | OK | 无 |
| 2 | `patches-userland/phoc-gesture-20261129/0001-…Log-drag-offsets….patch` | OK | 无 |
| 3 | `patches-userland/phoc-gesture-20261129/0002-…Compensate-for-offset….patch`（上游 !828 回移） | OK | 无 |
| 4 | `patches-userland/upstream/phoc-output-honor-any-mode.patch` | OK | 无 |
| 5 | `patches/phoc-osk-versiongate-20261111/0001-input-method-relay-activate-osk-on-enable.patch` | OK | 无 |
| — | `patches/phoc-syncobj-20261111/0001-…syncobj….patch` | **跳过（C 类）** | 重申：纯空白上下文（desktop.c 结构体对齐空格 5→8），0 行代码差异；本轮不投 |

改动面：`src/{cursor,input-method-relay,layer-shell-effects,output}.c`、`src/meson.build`、新增 `src/gesture-edge-swipe.{c,h}` —— 与 bundle 报告 §2.1 连击矩阵完全一致。已 `git commit` 到该树本地分支（commit `50968fa`），树面 src 干净。

## 3. 构建要点（本轮唯一坑：wayland 链接库指向）

- 首次链接 FAIL：`wl_resource_post_error_vargs` / `wl_resource_get_interface` undefined —— wlroots 0.20.2 静态库按 wayland 1.24+ 符号编，而链接线取了 **trixie sysroot 的 libwayland-*.so.0.23.1**（`_pkggen/wayland-*.pc` 是 lane K 生成的「Version: 1.26.0」却指 trixie libdir；lane K 当时是 sid 层混合 sysroot，收口后已还原）。
- 修法（最小改动）：把 `_pkggen/` 下 `wayland-{server,client,cursor,egl}.pc`、`libdrm.pc`、`xkbcommon.pc` 的 `prefix=` 改指 `out/sysroot-sid-arm64/usr`（sid 层 = bundle 随包 7 件的同源），并 sed `_b-cross/build.ninja` 中 libwayland/libdrm/libxkbcommon 绝对路径 trixie→sid，ninja 重连即过。未重编 wlroots 对象（对象只吃头文件，且本就编过了）。
- ⚠ 该 pc/bninja 修改是 lane 本地产物（untracked），若 lane K 重生成 `_pkggen` 需重放。

## 4. 产物与校验

```
out/phoc059-bundle/
├── phoc                 1,775,896 B  sha256 61507bfafae67ffa370225f9ab8c0dd04f77df31fc6823b10fe08594fabcc5a3  ← 带补丁，部署脚本装这件
├── phoc.pristine-059    2,176,032 B  sha256 35155a11f8922d2434aed815bbca39dd3bfa6325e8af3f574e611b576b349f6e  ← lane K pristine，留档
├── MANIFEST.sha256      9 件（phoc/phoc.pristine-059/lib/7）全 OK
└── lib/                 7 件未动（sha 与 bundle 报告 §3 逐件一致）
```

命令：`file` = `ELF 64-bit LSB pie executable, ARM aarch64 … stripped`；`readelf -d | grep NEEDED | wc -l` = 39（=pristine，diff 空）；`LD_LIBRARY_PATH=out/phoc059-bundle/lib ldd phoc` 零 not found；`strings` 命中 `pending_accept` / `gesture-edge-swipe.c` / `0.59.0`。

## 5. 给父代理：上机后 3 分钟验完清单

前置：`scripts/phoc-059-deploy.sh --apply`（脚本 sha 判据须改为 `61507bfa…`——脚本写的是校验在役件 500e32cd 后备份再装新件，装完即下表）。

```sh
# ① 主件确实换上（10 s）
sha256sum /usr/local/lib/phoc059/phoc | grep -q 61507bfa && echo PATCHED-OK

# ② edge-swipe：手势补丁在件里 + lisgd 链路（20 s）
strings /usr/local/lib/phoc059/phoc | grep -m1 gesture-edge-swipe   # 应有输出
systemctl is-active lisgd-edge-swipe                                # active
# 行为：屏幕左/右缘竖向滑（±45° 档，-r 45）应触发 back（XF86Back / Alt+F4 等价链路）——人手一划即可判

# ③ U3/U4 常量真值（这次设备窗若要补数值，30 s）
G_MESSAGES_DEBUG=all journalctl -b -o cat | grep -E 'Draggable Layer|pending_accept'
# 须先真拖到 OSK 把手：setsid foot 打开 OSK（自动弹），OSK 已展开后拖顶部把手（y≈1650 @1904×3042）
# 判据：!828 生效 ⇒ accept 时不再现 16 逻辑 px（设备 px ×3=48 px）的 jump；U4 步进 = 3 px/步（1 逻辑 px×scale3）

# ④ !828 / honor-any-mode / versiongate 快判（60 s）
journalctl -b -o cat | grep -i 'honor\|any-mode'   # honor-any-mode：非首选 mode 也被接受（Output config 不再强制 preferred）
# versiongate：OSK enable 即弹（不再要求 text-input v3 ≥ SHOW_INPUT_PANEL 版本门）——打开 foot 看 OSK 自动弹出即是
# !828 行为：OSK 把手拖拽跟手、松手无 48px 跳变（对照：在役 500e32cd 件拖完会跳一格）

# ⑤ 兜底
systemctl --failed   # 应空；异常 ⇒ sh /tmp/phoc-059-deploy.sh --rollback（回 500e32cd 在役态）
```

## 6. 未闭环

1. **运行面零验证**（本轮不上机）：wlroots 0.20 静态嵌 × phosh 0.46 的 phosh-private/层壳路径仍须冒烟（bundle 报告 §6.2 的清单不变）。
2. syncobj 补丁未落（C 类）；若上机后判定需要，再走「手工落 1 行 + 重生成上下文」一轮。
3. `_pkggen` pc 指向改动是 lane 本地态，未入 git；换树/重生成需重放（§3）。
4. ~~部署脚本主件名~~：`scripts/phoc-059-deploy.sh` 引用旧名 `phoc-0.59.0`，已随 bundle 重命名同步改为 `phoc`（`sh -n` 通过；脚本 sha 判据只校验在役件 500e32cd，无需改）。

**Verify**：`sha256sum -c out/phoc059-bundle/MANIFEST.sha256`；`cd build/sync-phoc-20261129 && git log --oneline -1`（= `50968fa`）+ `git status --porcelain -- src`（空）；`diff <(readelf -d out/phoc059-bundle/phoc | grep NEEDED) <(readelf -d out/phoc059-bundle/phoc.pristine-059 | grep NEEDED)`（空）。
