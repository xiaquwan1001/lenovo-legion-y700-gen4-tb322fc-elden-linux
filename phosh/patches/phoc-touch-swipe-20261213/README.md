# phoc 三指下滑截图手势（r93 L2，2026-12-13）

基座：phoc 0.59.0（`git describe` 基 = `0edc953 desktop: Advertise linux-drm-syncobj-v1`）
规格：`phosh/archive/2026-12-21-decisions/touch-feature-proposal-r91-20261213.md` §3.2（正解 = 新写 `PhocGestureTouchSwipe`，动作出口 B = GDBus 调 phosh 截图）
报告：`reports/phoc-touch-swipe-20261213.md`

## 0. 件与 sha256

| 文件 | sha256 |
|---|---|
| `0001-gesture-Add-three-finger-swipe-down-touchscreen-gesture.patch` | `23ae9b723ad0c4cea2eff7ef12231728199c3280ba002c748844f7e6ba4bc0b6` |

`git apply --stat`（559 insertions / 4 files）：

```
 src/cursor.c              |  109 ++++++++++++
 src/meson.build           |    2
 src/gesture-touch-swipe.c |  393 +++++++++++++++++++++++++++++++++++++++++++++
 src/gesture-touch-swipe.h |   55 ++++++
 4 files changed, 559 insertions(+)
```

补丁**只**含这 4 个文件；**不含**工作区里别的台账的存量改动（`src/input-method-relay.{c,h}`、
`src/layer-shell-effects.c` 一行都没进去）。

## 1. 功能

三根手指从屏幕**上四分之一带内**开始向下滑 ≥ 屏高 10%（且 ≥32 px）、横向偏离 ≤30°：

1. 手势类 `PhocGestureTouchSwipe`（新件 `src/gesture-touch-swipe.{c,h}`）用基类的 `n-points` 属性数触点
   （`N_FINGERS 3`，`gesture-touch-swipe.c:29`）；三指必须 200 ms 内落齐（`:35`），第四指落指即作废（`:276-281`）。
2. 阈值：`MIN_THRESHOLD_PX 32.0`（`:39`）、`THRESHOLD_FRACTION 0.10`（`:44`）、
   `MAX_DEVIATION_DEG 30.0`（`:50`）、`START_BAND_FRACTION 0.25`（`:57`）。
3. 识别后发 `screenshot` 信号（`gesture-touch-swipe.c:367`）；`cursor.c:1299` 的
   `on_touch_swipe_screenshot()` 先 `send_touch_cancel()` 把触摸序列撤掉（客户端看不到这次滑动），
   再走 `cursor.c:1292 phoc_cursor_take_screenshot()` —— **GDBus 异步**调
   `org.gnome.Shell.Screenshot.Screenshot(false,false,"")`，保存/剪贴板/通知/缩略图全由 phosh 白拿，
   合成器主循环不阻塞。
4. 注册点：`cursor.c:1365-1368`（`phoc_cursor_init()` 内，drag → swipe → edge-swipe → touch-swipe）。
5. 源文件登记：`src/meson.build:58-59`。

**输入类型过滤（`PITFALLS #906`）**：`filter_event`（`gesture-touch-swipe.c:95-110`）对非
`PHOC_EVENT_TOUCH_*` 一律返回 `TRUE`（丢弃）；`handle_event`（`:259-268`）对非触摸 `return FALSE`。
所以鼠标/触摸板永远驱动不了它 —— 与 `gesture-edge-swipe.c` 同口径。

### 与 R91 提案的一处偏离（需设备窗裁决）

提案 §3.2 第 5 条写「起手任意位置（安卓习惯）」，实现取的是「上四分之一带内起手」
（`START_BAND_FRACTION`，`gesture-touch-swipe.c:52-57` 注释即写明这是留给设备窗的旋钮）。
好处是与通知/控制中心下拉手势的冲突面小；坏处是安卓习惯差一点。**设备窗里若判定不好用，
只改这一个常量**（其余逻辑与它无耦合）。

## 2. 两架构构建命令（复现用）

产物与日志：`out/phoc-touch-swipe/`（`x86_64.log`、`aarch64.log`、`build-x86_64/`）。

### 2.1 x86_64（本机）

源树用 `/tmp/r93-phoc-src`（worktree 的 rsync 拷贝；`subprojects/wlroots-0.20.x` 里已在 worktree 打过补丁的
3 个文件同步过去），构建目录在本仓 `out/` 下，**不污染 worktree 白名单外文件**。

```sh
# 依赖：本机 wayland-protocols 1.47 太旧（缺 text-input action / color-management windows_bt2100），
# 用 out/sysroot-sid-arm64/usr 的 1.50 做 .pc override
slots run y700-elden:r93-touch-swipe --jobs 8 --mb 4096 -- \
  env PKG_CONFIG_PATH=/tmp/r93-wp-override \
  meson setup out/phoc-touch-swipe/build-x86_64 /tmp/r93-phoc-src \
    --buildtype=debugoptimized -Dembed-wlroots=enabled -Dxwayland=disabled \
    -Dtests=false -Dgtk_doc=false -Ddtrace=disabled -Dman=false

slots run y700-elden:r93-touch-swipe --jobs 8 --mb 4096 -- \
  env PKG_CONFIG_PATH=/tmp/r93-wp-override ninja -C out/phoc-touch-swipe/build-x86_64
```

`/tmp/r93-wp-override/wayland-protocols.pc` 全文：

```
prefix=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64/usr
datarootdir=${prefix}/share
pkgdatadir=${datarootdir}/wayland-protocols
includedir=${prefix}/include
Name: wayland-protocols
Version: 1.50
Cflags: -I${includedir}
```

`-Dxwayland=disabled` 是**本机环境**限制（缺 `xcb-res` / `xcb-renderutil`），不是补丁问题；
x86_64 只作「编译通过」证据，真机用的是 aarch64 件。

### 2.2 aarch64（sid chroot）

```sh
timeout -k 10 2400 sudo -n /usr/local/sbin/elden-chroot-build /tmp/r93-phoc-src \
  --name r93-touch-swipe \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc \
  -- -Dembed-wlroots=enabled -Dxwayland=disabled -Dwlroots:renderers=gles2 \
     -Dtests=false -Dgtk_doc=false -Dman=false
```

配方抄在役 phoc 的 chroot 构建（`/opt/elden/arm64-sid/build-phoc-src0580/build/intro-buildoptions.json`）。
`-Dwlroots:renderers=gles2` 是必须的：开 vulkan 会要求 `glslang`。

产物：

| 架构 | 路径 | 大小 | sha256 |
|---|---|---|---|
| x86_64 | `out/phoc-touch-swipe/build-x86_64/src/phoc` | 3543448 B | `84da182000215104d15da1d154b9e1a15a1055e21ae030a144bf562b3ba8fc19` |
| aarch64 | `/opt/elden/arm64-sid/build-r93-touch-swipe/build/src/phoc` | 3459896 B | `7f0bc336f26d4a6c223b222962d9d39262afc1c4e4ce507bdc947a0208c66603` |

## 3. 部署 / 回退（一次性设备窗，PITFALLS #654）

**核心口径**：同名包换二进制，只 `install` 不够 —— 必须 `dpkg-divert` + `apt-mark hold`，
否则 `apt` 会**静默**换回发行版件（2026-11-13 就是这样丢掉两个补丁而全程无报错）。

### 3.1 部署前（记基线，回退基座）

```sh
# 1) 记在版 phoc 的 sha（回退要靠它）+ 包版本
sha256sum /usr/bin/phoc | tee /tmp/phoc-pre-r93.sha
sha256sum /usr/bin/phoc.dpkg-dist 2>/dev/null | tee -a /tmp/phoc-pre-r93.sha
dpkg -l phoc | tail -1
# 2) 记基线体检（divert/hold 是否已在位）
sh scripts/phoc-install.sh --check
```

### 3.2 部署

```sh
# a) 把 aarch64 件送上设备（主机侧，自己 scp/rsync）
scp /opt/elden/arm64-sid/build-r93-touch-swipe/build/src/phoc  <device>:/tmp/phoc-r93
sha256sum /tmp/phoc-r93      # 必须 = 7f0bc336f26d4a6c223b222962d9d39262afc1c4e4ce507bdc947a0208c66603
# b) 在设备上装 + 钉住（幂等；内部就做 divert + hold + 写临时名再 mv）
sh scripts/phoc-install.sh --install /tmp/phoc-r93
# c) **补一条本补丁专属判据**（phoc-install.sh 的标记表还没有本补丁，见 §5）
grep -ac 'PhocGestureTouchSwipe' /usr/bin/phoc     # 期望 3（上游件 = 0）
grep -ac 'org/gnome/Shell/Screenshot' /usr/bin/phoc   # 期望 1
# d) 重启 greetd 让新 phoc 生效（**这就是唯一的会话中断**，需要设备窗/人）
systemctl restart greetd
systemctl is-active greetd                          # active
pgrep -c phoc                                       # 1
```

设备窗内容：**一次 `systemctl restart greetd`**（会掉当前会话，所有应用重启）。
手边要有第二条通路（串口/`device-ctl`）以防 greetd 起不来。

### 3.3 回退（任一条：手势触发不了截图 / D13 侧滑回归 / 会话不稳）

```sh
# A) 最快：装回 .dpkg-dist 里的发行版原件
sh scripts/phoc-install.sh --uninstall      # 撤 divert + 撤 hold + 恢复 .dpkg-dist
systemctl restart greetd
# B) 若 .dpkg-dist 已被污染（PITFALLS #654 的第二个坑），从 apt 缓存重解
dpkg-deb -x /var/cache/apt/archives/phoc_*.deb /tmp/phoc-restore && \
  cp /tmp/phoc-restore/usr/bin/phoc /usr/bin/phoc.dpkg-dist
# C) 兜底：与 /tmp/phoc-pre-r93.sha 里记的基线 sha 对比，一致才算回到原位
dpkg -V phoc        # 无输出
```

## 4. 已知风险

1. **与 D13 侧滑返回的冲突面**：D13 的 `PhocGestureEdgeSwipe` 是**单指**、绑左右边缘带；
   本补丁是**三指**、绑上四分之一带**纵向**。理论上不相交（手指数 + 方向 + 起手区三重不同），
   但两者共用基类 `PhocGesture` 的 sequence 表，且都在 `phoc_cursor_init()` 里注册 ⇒
   **设备窗必须复验 D13 零回归**（C8 口径：单指侧滑仍只关窗、单指/双指下滑零变化）。
   若出现回归，回退到 `TASKS/next/T132.md` §P2' 的 `lisgd` 3 指过渡版。
2. **`PITFALLS #906`（手势补丁必须分输入类型）**：本件已写死 —— `filter_event`/`handle_event`
   只放行 `PHOC_EVENT_TOUCH_*`，鼠标与触摸板永远驱动不了。改动这两个函数时不许放宽，
   否则会静默改掉指针行为（`HdySwipeTracker` end-swipe 那次的教训）。
3. **注入验不了手势（`PITFALLS #760`/`#755`）**：`uinput-touch` 造的虚拟触摸屏滑动**不触发** phoc 手势
   ⇒ C7/C8 只能真手指。任何「注入触发成功」的读数一律当**未证实**。
4. **起手带 = 上 25%**（§1 偏离项）：可能吃掉本该给通知/控制中心下拉的滑动；
   设备窗若手感不对，改 `START_BAND_FRACTION` 一个常量。
5. **截图靠 phosh 在场**：GDBus 调 `org.gnome.Shell.Screenshot`，phosh 不在/未实现该方法时
   **手势会识别但不出图**（`on_screenshot_call_done` 里 `g_warning`）。这是设计上的「策略留在 phosh」代价。

## 5. 与 `scripts/phoc-install.sh` 的衔接缺口（留给主会话/下一轮）

~~`scripts/phoc-install.sh` 的标记表只有两枚、本补丁未登记~~ ⇒ **2026-12-13 r94 已补登记**：
`sh scripts/phoc-install.sh --check` 现在会打出 `补丁: PhocGestureTouchSwipe 缺失|存在`（本仓 HEAD 版；设备上 `/root/phoc-install.sh` 是旧拷贝，部署时先 `scp scripts/phoc-install.sh`）。

## 6. r95 rebase：改到**在役基座**（2026-12-13 20:4x，零设备动作）

r94 的件（`7f0bc336…`）建在 `phoc-059-rebase`（`0edc953`）⇒ 上机触发 `msm_dpu … recover_worker offending task: phoc`。
本轮把补丁改到**在役件 `acfd3d9e…` 的同一源状态**：

| 项 | 读数 |
|---|---|
| 在役基座 | worktree `~/elden-cache/wt/phoc-pointer-drag-r77` HEAD **`28370f6`** + `patches-userland/phoc-pointer-drag-20261211/0001-*.patch`（t125 指针拖拽） |
| 基座可复现 | `git worktree add --detach /tmp/phoc-r95-base 28370f6` → `git apply t125` ⇒ `src/cursor.c` sha256 **`34b6a076…e5a0`**，与在役 worktree 的 `cursor.c` **逐字节相等**（`diff -q` 空） |
| 本补丁 | `0001-on-inservice-base-28370f6-t125.patch`（4 文件 **679+/10−**；在本轮基座上 `git apply` 直接 rc=0，无冲突，cursor.c 两处上下文偏移 +53 行；含 r95c 的「真文件名 + 在途闸 + NULL 守卫」，见 §7） |
| 与 r93 补丁的差 | 只有 `src/cursor.c` 的上下文（基座多了 t125 + tap 两处改动）；`gesture-touch-swipe.{c,h}` 与 `meson.build` 逐字节相同 |
| 构建 | aarch64 sid chroot：`out/phoc-touch-swipe/aarch64-r95.log`（debug 件，不上机）与 `out/phoc-touch-swipe/aarch64-r95b-release.log`（`-Dbuildtype=release`，对齐在役件形态）；配方同 §2.2（`--name r95b-touch-swipe-release`、`--subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc`） |
| 出件（r95b，首测缺陷见 §7） | `out/phoc-touch-swipe/r95/phoc-r95b-gesture`：842 664 B、sha256 `591b8d1b78747d7a115251980939ebdf885262b9d6e750ee1868a7051e7c34a1` |
| **当前在役件（r95c）** | `out/phoc-touch-swipe/r95/phoc-r95c-gesture`：843 056 B、sha256 **`72bd283c6c87e07f939ae463606f9f613dcc7dafea42a49b71e7d5c4f993b756`**、无 `.debug_info` |
| ★**RUNPATH**（PITFALLS #923） | 主机侧必须 `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'`：chroot 产物默认是 `$ORIGIN/../subprojects/wlroots-0.20.x`，装到 `/usr/bin` 后失效 ⇒ 加载发行版 `/usr/lib/.../libwlroots-0.20.so` 而不是 `/opt/elden-phoc-059/libwlroots-0.20.so`（r94 上机件 `7f0bc336…` 就是这么跑的 ⇒ **DPU 崩溃不能直接归因给补丁**） |
| 符号判据 | `nm | grep -c phoc_gesture_touch_swipe_new` = 1；`grep -ac PhocGestureTouchSwipe` release = **2**（debug = 3）；`grep -ac 'org/gnome/Shell/Screenshot'` = 1 |

> 上机流程（r95 已跑通两次）：`scp scripts/phoc-install.sh`（设备上的 `/root/phoc-install.sh` 是旧拷贝，divert 判据会误报缺失）→
> `phoc-install.sh --install` → `systemctl stop greetd` → 等 8–10 s（`loginctl list-sessions` 里 1001 greeter 会话消失）→ `start` → `--check` 验 `rpath:` 与 `PhocGestureTouchSwipe`。
> 回滚 = `install -m0755 /root/phoc-current-r94 /usr/bin/phoc` + 一次 greetd stop/start。

## 7. r95c：真手指首测暴露的两个缺陷 + 修正（2026-12-13 21:2x–21:3x）

用户首测原话：「三指下滑没反应，划多了反而 phosh 重启」。journal 显示 **手势每次都触发了**（`Screenshot request was refused by phosh` ×7），
缺陷在「怎么调用 phosh」这一层：

| # | 缺陷 | 证据（源码 / 实测） | 修正 |
|---|---|---|---|
| 1 | `filename=""` 不是「自动文件名」，是**剪贴板模式** | phosh `src/screenshot-manager.c`：`self->frames->filename = build_dbus_filename (arg_filename);`、`copy_to_clipboard = !self->frames->filename`。设备实测 `Screenshot false false ""` ⇒ `(true,'')` 且无文件；传路径 ⇒ `(true,'/tmp/x.png')` 且落盘 | 自己拼唯一文件名 `…/Screenshot from %Y-%m-%d %H:%M:%S.png`（冲突加 `(n)`，目录 = `XDG_PICTURES_DIR`） |
| 2 | 连划被 phosh 硬拒 | `phosh_screenshot_manager_do_screenshot()`：`if (self->frames) { g_debug("Screenshot already in progress"); return FALSE; }` | 加 `s_screenshot_in_flight`：一次只允许一个请求在途（成功/失败都清） |
| 3（加固） | `send_touch_cancel()` 不查 surface | — | `point->surface` NULL 守卫 |

> 会话在 21:21:20 死过一次（phoc 先退、phosh 后见 `连接被对方重置`），无 dmesg 痕迹且当时没开 core dump
> ⇒ 根因未定；已开 `/var/lib/coredump` + greetd `LimitCORE=infinity`，再复现就有 backtrace。
